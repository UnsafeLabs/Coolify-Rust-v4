/*
 * coolify-agent — reference C daemon for the Coolify Wire Protocol (CWP) v1.
 *
 * This is the server (agent) side of the control-plane <-> agent transport that
 * replaces per-command `ssh` invocations. It listens on a TCP port, performs a
 * token-authenticated handshake, then executes a single command per connection
 * and streams stdout/stderr/exit back as CWP frames.
 *
 * Frame layout (24-byte header, all integers big-endian):
 *
 *   0   4  MAGIC      "CWP1"
 *   4   1  VERSION    1
 *   5   1  TYPE       opcode
 *   6   2  FLAGS      reserved
 *   8   8  STREAM_ID  request correlation id
 *   16  4  LENGTH     payload length
 *   20  4  CRC32      crc32 of payload (zlib crc32 == PHP crc32b)
 *   24  N  PAYLOAD
 *
 * Build: make            (links against zlib for crc32)
 * Run:   COOLIFY_AGENT_TOKEN=secret ./coolify-agent --port 9000
 */

#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <zlib.h>

#define CWP_MAGIC "CWP1"
#define CWP_VERSION 1
#define CWP_HEADER_SIZE 24
#define CWP_MAX_PAYLOAD (16u * 1024u * 1024u)

#define T_HELLO 0x01
#define T_WELCOME 0x02
#define T_EXEC 0x10
#define T_STDOUT 0x11
#define T_STDERR 0x12
#define T_EXIT 0x13
#define T_PING 0x20
#define T_PONG 0x21
#define T_ERROR 0x7F

static uint16_t rd_u16(const unsigned char *p) { return (uint16_t)((p[0] << 8) | p[1]); }
static uint32_t rd_u32(const unsigned char *p)
{
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static uint64_t rd_u64(const unsigned char *p)
{
    uint64_t v = 0;
    for (int i = 0; i < 8; i++) {
        v = (v << 8) | p[i];
    }
    return v;
}
static void wr_u16(unsigned char *p, uint16_t v) { p[0] = v >> 8; p[1] = v & 0xFF; }
static void wr_u32(unsigned char *p, uint32_t v)
{
    p[0] = v >> 24; p[1] = (v >> 16) & 0xFF; p[2] = (v >> 8) & 0xFF; p[3] = v & 0xFF;
}
static void wr_u64(unsigned char *p, uint64_t v)
{
    for (int i = 7; i >= 0; i--) { p[i] = v & 0xFF; v >>= 8; }
}

/* Read exactly n bytes; returns 0 on success, -1 on EOF/error. */
static int read_full(int fd, unsigned char *buf, size_t n)
{
    size_t off = 0;
    while (off < n) {
        ssize_t r = read(fd, buf + off, n - off);
        if (r == 0) return -1;
        if (r < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        off += (size_t)r;
    }
    return 0;
}

/* Write exactly n bytes; returns 0 on success, -1 on error. */
static int write_full(int fd, const unsigned char *buf, size_t n)
{
    size_t off = 0;
    while (off < n) {
        ssize_t w = write(fd, buf + off, n - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        off += (size_t)w;
    }
    return 0;
}

/* Send a single frame. payload may be NULL when len == 0. */
static int send_frame(int fd, uint8_t type, uint64_t stream_id, const unsigned char *payload, uint32_t len)
{
    unsigned char header[CWP_HEADER_SIZE];
    memcpy(header, CWP_MAGIC, 4);
    header[4] = CWP_VERSION;
    header[5] = type;
    wr_u16(header + 6, 0);
    wr_u64(header + 8, stream_id);
    wr_u32(header + 16, len);

    uLong crc = crc32(0L, Z_NULL, 0);
    if (len > 0) crc = crc32(crc, payload, len);
    wr_u32(header + 20, (uint32_t)crc);

    if (write_full(fd, header, CWP_HEADER_SIZE) != 0) return -1;
    if (len > 0 && write_full(fd, payload, len) != 0) return -1;
    return 0;
}

static int send_json(int fd, uint8_t type, uint64_t stream_id, const char *json)
{
    return send_frame(fd, type, stream_id, (const unsigned char *)json, (uint32_t)strlen(json));
}

/*
 * Read one frame. Allocates *payload (caller frees) when len > 0. Returns 0 on
 * success, -1 on connection close, -2 on a protocol violation.
 */
static int recv_frame(int fd, uint8_t *type, uint64_t *stream_id, unsigned char **payload, uint32_t *len)
{
    unsigned char header[CWP_HEADER_SIZE];
    if (read_full(fd, header, CWP_HEADER_SIZE) != 0) return -1;

    if (memcmp(header, CWP_MAGIC, 4) != 0) return -2;
    if (header[4] != CWP_VERSION) return -2;

    *type = header[5];
    *stream_id = rd_u64(header + 8);
    uint32_t plen = rd_u32(header + 16);
    uint32_t crc = rd_u32(header + 20);

    if (plen > CWP_MAX_PAYLOAD) return -2;

    unsigned char *buf = NULL;
    if (plen > 0) {
        buf = malloc(plen);
        if (!buf) return -2;
        if (read_full(fd, buf, plen) != 0) { free(buf); return -1; }
        uLong got = crc32(crc32(0L, Z_NULL, 0), buf, plen);
        if ((uint32_t)got != crc) { free(buf); return -2; }
    }

    *payload = buf;
    *len = plen;
    return 0;
}

/* Append a UTF-8 encoding of codepoint cp to out at *pos. */
static void utf8_append(char *out, size_t *pos, unsigned int cp)
{
    if (cp < 0x80) {
        out[(*pos)++] = (char)cp;
    } else if (cp < 0x800) {
        out[(*pos)++] = (char)(0xC0 | (cp >> 6));
        out[(*pos)++] = (char)(0x80 | (cp & 0x3F));
    } else {
        out[(*pos)++] = (char)(0xE0 | (cp >> 12));
        out[(*pos)++] = (char)(0x80 | ((cp >> 6) & 0x3F));
        out[(*pos)++] = (char)(0x80 | (cp & 0x3F));
    }
}

/*
 * Extract the string value for "key" from a flat JSON object payload, decoding
 * standard escapes. Writes a NUL-terminated result into out (capacity outcap).
 * Returns 0 on success, -1 if the key is absent or the buffer is too small.
 */
static int json_string(const unsigned char *payload, uint32_t len, const char *key, char *out, size_t outcap)
{
    char needle[64];
    int nl = snprintf(needle, sizeof(needle), "\"%s\"", key);
    if (nl < 0 || (size_t)nl >= sizeof(needle)) return -1;

    const char *hay = (const char *)payload;
    const char *p = NULL;
    for (uint32_t i = 0; i + (uint32_t)nl <= len; i++) {
        if (memcmp(hay + i, needle, (size_t)nl) == 0) { p = hay + i + nl; break; }
    }
    if (!p) return -1;

    const char *end = hay + len;
    while (p < end && (*p == ' ' || *p == ':' || *p == '\t' || *p == '\n' || *p == '\r')) p++;
    if (p >= end || *p != '"') return -1;
    p++;

    size_t pos = 0;
    while (p < end && *p != '"') {
        if (pos + 4 >= outcap) return -1; /* leave room for multibyte + NUL */
        if (*p == '\\' && p + 1 < end) {
            p++;
            switch (*p) {
                case 'n': out[pos++] = '\n'; break;
                case 't': out[pos++] = '\t'; break;
                case 'r': out[pos++] = '\r'; break;
                case 'b': out[pos++] = '\b'; break;
                case 'f': out[pos++] = '\f'; break;
                case '/': out[pos++] = '/'; break;
                case '\\': out[pos++] = '\\'; break;
                case '"': out[pos++] = '"'; break;
                case 'u': {
                    if (p + 4 >= end) return -1;
                    char hex[5] = {p[1], p[2], p[3], p[4], 0};
                    unsigned int cp = (unsigned int)strtoul(hex, NULL, 16);
                    utf8_append(out, &pos, cp);
                    p += 4;
                    break;
                }
                default: out[pos++] = *p; break;
            }
            p++;
        } else {
            out[pos++] = *p++;
        }
    }
    if (p >= end) return -1;
    out[pos] = '\0';
    return 0;
}

/* Run the command, streaming stdout/stderr frames, then an EXIT frame. */
static void run_command(int fd, uint64_t stream_id, const char *command)
{
    int outp[2], errp[2];
    if (pipe(outp) != 0 || pipe(errp) != 0) {
        send_json(fd, T_ERROR, stream_id, "{\"code\":1,\"message\":\"pipe failed\"}");
        return;
    }

    pid_t pid = fork();
    if (pid < 0) {
        send_json(fd, T_ERROR, stream_id, "{\"code\":1,\"message\":\"fork failed\"}");
        return;
    }

    if (pid == 0) {
        dup2(outp[1], STDOUT_FILENO);
        dup2(errp[1], STDERR_FILENO);
        close(outp[0]); close(outp[1]);
        close(errp[0]); close(errp[1]);
        execl("/bin/sh", "sh", "-c", command, (char *)NULL);
        _exit(127);
    }

    close(outp[1]);
    close(errp[1]);

    int open_fds = 2;
    unsigned char chunk[65536];
    while (open_fds > 0) {
        fd_set rfds;
        FD_ZERO(&rfds);
        int maxfd = -1;
        if (outp[0] >= 0) { FD_SET(outp[0], &rfds); if (outp[0] > maxfd) maxfd = outp[0]; }
        if (errp[0] >= 0) { FD_SET(errp[0], &rfds); if (errp[0] > maxfd) maxfd = errp[0]; }
        if (maxfd < 0) break;

        int ready = select(maxfd + 1, &rfds, NULL, NULL, NULL);
        if (ready < 0) {
            if (errno == EINTR) continue;
            break;
        }

        if (outp[0] >= 0 && FD_ISSET(outp[0], &rfds)) {
            ssize_t r = read(outp[0], chunk, sizeof(chunk));
            if (r > 0) {
                send_frame(fd, T_STDOUT, stream_id, chunk, (uint32_t)r);
            } else {
                close(outp[0]); outp[0] = -1; open_fds--;
            }
        }
        if (errp[0] >= 0 && FD_ISSET(errp[0], &rfds)) {
            ssize_t r = read(errp[0], chunk, sizeof(chunk));
            if (r > 0) {
                send_frame(fd, T_STDERR, stream_id, chunk, (uint32_t)r);
            } else {
                close(errp[0]); errp[0] = -1; open_fds--;
            }
        }
    }

    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    int code = WIFEXITED(status) ? WEXITSTATUS(status) : (WIFSIGNALED(status) ? 128 + WTERMSIG(status) : 1);

    char exit_payload[32];
    snprintf(exit_payload, sizeof(exit_payload), "{\"code\":%d}", code);
    send_json(fd, T_EXIT, stream_id, exit_payload);
}

/* Handle a single client connection through its full lifecycle. */
static void handle_connection(int fd, const char *expected_token)
{
    uint8_t type;
    uint64_t stream_id;
    unsigned char *payload = NULL;
    uint32_t len = 0;

    if (recv_frame(fd, &type, &stream_id, &payload, &len) != 0) return;
    if (type != T_HELLO) {
        send_json(fd, T_ERROR, stream_id, "{\"code\":1,\"message\":\"expected HELLO\"}");
        free(payload);
        return;
    }

    char token[1024] = "";
    json_string(payload, len, "token", token, sizeof(token));
    free(payload);
    payload = NULL;

    if (expected_token && expected_token[0] != '\0' && strcmp(token, expected_token) != 0) {
        send_json(fd, T_ERROR, stream_id, "{\"code\":401,\"message\":\"invalid token\"}");
        return;
    }

    send_json(fd, T_WELCOME, stream_id, "{\"version\":1,\"agent\":\"coolify-agent\",\"features\":[\"exec\"]}");

    /* Service requests until the peer disconnects. */
    while (recv_frame(fd, &type, &stream_id, &payload, &len) == 0) {
        if (type == T_PING) {
            send_frame(fd, T_PONG, stream_id, NULL, 0);
        } else if (type == T_EXEC) {
            char *command = malloc(len + 1 > 4096 ? len + 1 : 4096);
            if (!command) { free(payload); break; }
            if (json_string(payload, len, "command", command, len + 1 > 4096 ? len + 1 : 4096) == 0) {
                run_command(fd, stream_id, command);
            } else {
                send_json(fd, T_ERROR, stream_id, "{\"code\":1,\"message\":\"missing command\"}");
            }
            free(command);
        } else {
            send_json(fd, T_ERROR, stream_id, "{\"code\":1,\"message\":\"unexpected frame\"}");
        }
        free(payload);
        payload = NULL;
    }
}

static void reap_children(int sig)
{
    (void)sig;
    while (waitpid(-1, NULL, WNOHANG) > 0) {}
}

int main(int argc, char **argv)
{
    int port = 9000;
    const char *token = getenv("COOLIFY_AGENT_TOKEN");

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--port") == 0 && i + 1 < argc) {
            port = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--token") == 0 && i + 1 < argc) {
            token = argv[++i];
        }
    }

    signal(SIGPIPE, SIG_IGN);
    signal(SIGCHLD, reap_children);

    int srv = socket(AF_INET, SOCK_STREAM, 0);
    if (srv < 0) { perror("socket"); return 1; }

    int yes = 1;
    setsockopt(srv, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = INADDR_ANY;
    addr.sin_port = htons((uint16_t)port);

    if (bind(srv, (struct sockaddr *)&addr, sizeof(addr)) != 0) { perror("bind"); return 1; }
    if (listen(srv, 64) != 0) { perror("listen"); return 1; }

    fprintf(stderr, "coolify-agent listening on port %d (CWP v%d)\n", port, CWP_VERSION);

    for (;;) {
        int client = accept(srv, NULL, NULL);
        if (client < 0) {
            if (errno == EINTR) continue;
            perror("accept");
            continue;
        }

        pid_t pid = fork();
        if (pid == 0) {
            close(srv);
            handle_connection(client, token);
            close(client);
            _exit(0);
        }
        close(client);
    }
}
