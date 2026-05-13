#ifndef CWP_MESSAGE_H
#define CWP_MESSAGE_H

#include "../types.h"

struct cwp_buf_writer {
    uint8_t *buf;
    size_t capacity;
    size_t len;
};

int cwp_writer_init(struct cwp_buf_writer *writer, uint8_t *buf, size_t capacity);
int cwp_write_bytes(struct cwp_buf_writer *writer, const uint8_t *bytes, size_t len);
int cwp_write_string(struct cwp_buf_writer *writer, const char *value, size_t len);
int cwp_write_uint16(struct cwp_buf_writer *writer, uint16_t value);
int cwp_write_uint32(struct cwp_buf_writer *writer, uint32_t value);
int cwp_write_uint64(struct cwp_buf_writer *writer, uint64_t value);
int cwp_build_handshake_init(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    const uint8_t server_id[16],
    const uint8_t team_id[16],
    uint64_t nonce,
    const char *agent_version_required,
    size_t agent_version_required_len);
int cwp_build_cmd_exec_request(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    const char *command,
    size_t command_len,
    const char *working_directory,
    size_t working_directory_len,
    uint32_t timeout_seconds);
int cwp_build_error_payload(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    uint32_t error_code,
    const char *message,
    size_t message_len,
    uint32_t ref_stream_id,
    uint32_t ref_sequence);

#endif
