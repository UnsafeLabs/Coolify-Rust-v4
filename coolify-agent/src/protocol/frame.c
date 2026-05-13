#include "frame.h"

#include "byte_order.h"
#include "crc32c.h"

size_t cwp_frame_wire_len(uint32_t payload_length)
{
    size_t len = CWP_HEADER_LEN + (size_t)payload_length;

    if (payload_length > 0u) {
        len += CWP_PAYLOAD_CRC_LEN;
    }

    return len;
}

int cwp_frame_serialize(const struct cwp_frame *frame, uint8_t *out, size_t out_len, size_t *written)
{
    uint32_t header_crc;
    size_t needed;

    if (frame == CWP_NULL || out == CWP_NULL || written == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (frame->payload_length > CWP_MAX_PAYLOAD_LEN) {
        return CWP_ERR_PAYLOAD_TOO_LARGE;
    }

    if (!cwp_frame_type_known(frame->frame_type)) {
        return CWP_ERR_INVALID_FRAME_TYPE;
    }

    if (frame->payload_length > 0u && frame->payload == CWP_NULL) {
        return CWP_ERR_PROTOCOL;
    }

    needed = cwp_frame_wire_len(frame->payload_length);
    if (out_len < needed) {
        return CWP_ERR_SHORT_BUFFER;
    }

    out[0] = CWP_MAGIC;
    out[1] = CWP_VERSION;
    cwp_write_u16(out + 2, frame->frame_type);
    cwp_write_u32(out + 4, frame->stream_id);
    cwp_write_u32(out + 8, frame->payload_length);
    cwp_write_u32(out + 12, frame->sequence_number);
    cwp_write_u64(out + 16, frame->timestamp_us);

    header_crc = cwp_crc32c(0u, out, 24u);
    cwp_write_u32(out + 24, header_crc);

    for (uint32_t i = 0; i < frame->payload_length; i++) {
        out[CWP_HEADER_LEN + i] = frame->payload[i];
    }

    if (frame->payload_length > 0u) {
        uint32_t payload_crc = cwp_crc32c(0u, frame->payload, frame->payload_length);
        cwp_write_u32(out + CWP_HEADER_LEN + frame->payload_length, payload_crc);
    }

    *written = needed;
    return CWP_OK;
}

int cwp_frame_parse(const uint8_t *wire, size_t wire_len, struct cwp_frame *frame, size_t *consumed)
{
    uint32_t payload_length;
    size_t needed;
    uint32_t expected_header_crc;
    uint32_t actual_header_crc;

    if (wire == CWP_NULL || frame == CWP_NULL || consumed == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (wire_len < CWP_HEADER_LEN) {
        return CWP_ERR_SHORT_BUFFER;
    }

    if (wire[0] != CWP_MAGIC || wire[1] != CWP_VERSION) {
        return CWP_ERR_PROTOCOL;
    }

    frame->frame_type = cwp_read_u16(wire + 2);
    if (!cwp_frame_type_known(frame->frame_type)) {
        return CWP_ERR_INVALID_FRAME_TYPE;
    }

    payload_length = cwp_read_u32(wire + 8);
    if (payload_length > CWP_MAX_PAYLOAD_LEN) {
        return CWP_ERR_PAYLOAD_TOO_LARGE;
    }

    needed = cwp_frame_wire_len(payload_length);
    if (wire_len < needed) {
        return CWP_ERR_SHORT_BUFFER;
    }

    expected_header_crc = cwp_read_u32(wire + 24);
    actual_header_crc = cwp_crc32c(0u, wire, 24u);
    if (expected_header_crc != actual_header_crc) {
        return CWP_ERR_CRC_MISMATCH;
    }

    if (payload_length > 0u) {
        uint32_t expected_payload_crc = cwp_read_u32(wire + CWP_HEADER_LEN + payload_length);
        uint32_t actual_payload_crc = cwp_crc32c(0u, wire + CWP_HEADER_LEN, payload_length);

        if (expected_payload_crc != actual_payload_crc) {
            return CWP_ERR_CRC_MISMATCH;
        }
    }

    frame->stream_id = cwp_read_u32(wire + 4);
    frame->payload_length = payload_length;
    frame->sequence_number = cwp_read_u32(wire + 12);
    frame->timestamp_us = cwp_read_u64(wire + 16);
    frame->payload = payload_length > 0u ? wire + CWP_HEADER_LEN : CWP_NULL;
    *consumed = needed;

    return CWP_OK;
}

int cwp_frame_type_known(uint16_t frame_type)
{
    if (frame_type >= CWP_HANDSHAKE_INIT && frame_type <= CWP_STREAM_RESET) {
        return 1;
    }

    if (frame_type >= CWP_CMD_EXEC_REQUEST && frame_type <= CWP_CMD_EXEC_EXIT) {
        return 1;
    }

    if (frame_type >= CWP_FILE_UPLOAD_START && frame_type <= CWP_FILE_DOWNLOAD_COMPLETE) {
        return 1;
    }

    if (frame_type >= CWP_CONTAINER_LIST && frame_type <= CWP_CONTAINER_EVENT) {
        return 1;
    }

    if (frame_type >= CWP_DEPLOY_START && frame_type <= CWP_DEPLOY_COMPLETE) {
        return 1;
    }

    if (frame_type >= CWP_SERVER_STATS && frame_type <= CWP_SERVER_ALERT) {
        return 1;
    }

    if (frame_type >= CWP_PROXY_CONFIG_PUSH && frame_type <= CWP_PROXY_RELOAD) {
        return 1;
    }

    return frame_type == CWP_EXTENSION;
}
