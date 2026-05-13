#include "message.h"

#include "../../include/cwp.h"
#include "byte_order.h"

int cwp_writer_init(struct cwp_buf_writer *writer, uint8_t *buf, size_t capacity)
{
    if (writer == CWP_NULL || buf == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    writer->buf = buf;
    writer->capacity = capacity;
    writer->len = 0u;

    return CWP_OK;
}

int cwp_write_bytes(struct cwp_buf_writer *writer, const uint8_t *bytes, size_t len)
{
    if (writer == CWP_NULL || (len > 0u && bytes == CWP_NULL)) {
        return CWP_ERR_INTERNAL;
    }

    if (writer->capacity - writer->len < len) {
        return CWP_ERR_SHORT_BUFFER;
    }

    for (size_t i = 0; i < len; i++) {
        writer->buf[writer->len + i] = bytes[i];
    }

    writer->len += len;
    return CWP_OK;
}

int cwp_write_string(struct cwp_buf_writer *writer, const char *value, size_t len)
{
    int result;

    if (len > 65535u) {
        return CWP_ERR_PAYLOAD_TOO_LARGE;
    }

    result = cwp_write_uint16(writer, (uint16_t)len);
    if (result != CWP_OK) {
        return result;
    }

    return cwp_write_bytes(writer, (const uint8_t *)value, len);
}

int cwp_write_uint16(struct cwp_buf_writer *writer, uint16_t value)
{
    uint8_t bytes[2];
    cwp_write_u16(bytes, value);
    return cwp_write_bytes(writer, bytes, 2u);
}

int cwp_write_uint32(struct cwp_buf_writer *writer, uint32_t value)
{
    uint8_t bytes[4];
    cwp_write_u32(bytes, value);
    return cwp_write_bytes(writer, bytes, 4u);
}

int cwp_write_uint64(struct cwp_buf_writer *writer, uint64_t value)
{
    uint8_t bytes[8];
    cwp_write_u64(bytes, value);
    return cwp_write_bytes(writer, bytes, 8u);
}

int cwp_build_handshake_init(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    const uint8_t server_id[16],
    const uint8_t team_id[16],
    uint64_t nonce,
    const char *agent_version_required,
    size_t agent_version_required_len)
{
    struct cwp_buf_writer writer;
    int result;

    result = cwp_writer_init(&writer, out, out_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint16(&writer, CWP_VERSION);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_bytes(&writer, server_id, 16u);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_bytes(&writer, team_id, 16u);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint64(&writer, nonce);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_string(&writer, agent_version_required, agent_version_required_len);
    if (result != CWP_OK) {
        return result;
    }

    *written = writer.len;
    return CWP_OK;
}

int cwp_build_cmd_exec_request(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    const char *command,
    size_t command_len,
    const char *working_directory,
    size_t working_directory_len,
    uint32_t timeout_seconds)
{
    struct cwp_buf_writer writer;
    int result;

    result = cwp_writer_init(&writer, out, out_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_string(&writer, command, command_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_string(&writer, working_directory, working_directory_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint32(&writer, timeout_seconds);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint16(&writer, 0u);
    if (result != CWP_OK) {
        return result;
    }

    *written = writer.len;
    return CWP_OK;
}

int cwp_build_error_payload(
    uint8_t *out,
    size_t out_len,
    size_t *written,
    uint32_t error_code,
    const char *message,
    size_t message_len,
    uint32_t ref_stream_id,
    uint32_t ref_sequence)
{
    struct cwp_buf_writer writer;
    int result;

    result = cwp_writer_init(&writer, out, out_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint32(&writer, error_code);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_string(&writer, message, message_len);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint32(&writer, ref_stream_id);
    if (result != CWP_OK) {
        return result;
    }

    result = cwp_write_uint32(&writer, ref_sequence);
    if (result != CWP_OK) {
        return result;
    }

    *written = writer.len;
    return CWP_OK;
}
