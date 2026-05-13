#include <assert.h>
#include <stdio.h>

#include "../src/protocol/byte_order.h"
#include "../src/protocol/frame.h"
#include "../src/protocol/message.h"

static void test_ping_frame(void)
{
    uint8_t wire[64];
    size_t written = 0u;
    size_t consumed = 0u;
    struct cwp_frame parsed;
    struct cwp_frame frame = {
        .frame_type = CWP_PING,
        .stream_id = CWP_CONTROL_STREAM_ID,
        .payload_length = 0u,
        .sequence_number = 1u,
        .timestamp_us = 1u,
        .payload = CWP_NULL,
    };

    assert(cwp_frame_serialize(&frame, wire, sizeof(wire), &written) == CWP_OK);
    assert(written == CWP_HEADER_LEN);
    assert(wire[0] == CWP_MAGIC);
    assert(wire[1] == CWP_VERSION);
    assert(cwp_read_u16(wire + 2) == CWP_PING);

    assert(cwp_frame_parse(wire, written, &parsed, &consumed) == CWP_OK);
    assert(consumed == written);
    assert(parsed.frame_type == CWP_PING);
    assert(parsed.stream_id == CWP_CONTROL_STREAM_ID);
    assert(parsed.payload_length == 0u);
    assert(parsed.sequence_number == 1u);
    assert(parsed.timestamp_us == 1u);
}

static void test_handshake_frame_roundtrip(void)
{
    uint8_t payload[128];
    uint8_t wire[256];
    size_t payload_len = 0u;
    size_t written = 0u;
    size_t consumed = 0u;
    struct cwp_frame parsed;
    static const uint8_t server_id[16] = {
        0x63, 0x6c, 0x78, 0x78, 0x78, 0x78, 0x78, 0x78,
        0x78, 0x78, 0x78, 0x78, 0x30, 0x30, 0x30, 0x31,
    };
    static const uint8_t team_id[16] = {
        0x63, 0x6c, 0x78, 0x78, 0x78, 0x78, 0x78, 0x78,
        0x78, 0x78, 0x78, 0x78, 0x30, 0x30, 0x30, 0x32,
    };

    assert(cwp_build_handshake_init(
               payload,
               sizeof(payload),
               &payload_len,
               server_id,
               team_id,
               0xDEADBEEFCAFE0001ULL,
               "1.0.0",
               5u) == CWP_OK);

    struct cwp_frame frame = {
        .frame_type = CWP_HANDSHAKE_INIT,
        .stream_id = CWP_CONTROL_STREAM_ID,
        .payload_length = (uint32_t)payload_len,
        .sequence_number = 1u,
        .timestamp_us = 0x00062B5E8F3CA000ULL,
        .payload = payload,
    };

    assert(cwp_frame_serialize(&frame, wire, sizeof(wire), &written) == CWP_OK);
    assert(written == CWP_HEADER_LEN + payload_len + CWP_PAYLOAD_CRC_LEN);
    assert(cwp_frame_parse(wire, written, &parsed, &consumed) == CWP_OK);
    assert(consumed == written);
    assert(parsed.frame_type == CWP_HANDSHAKE_INIT);
    assert(parsed.payload_length == payload_len);
    assert(cwp_read_u16(parsed.payload) == CWP_VERSION);
}

static void test_crc_rejection(void)
{
    uint8_t wire[64];
    size_t written = 0u;
    size_t consumed = 0u;
    struct cwp_frame parsed;
    struct cwp_frame frame = {
        .frame_type = CWP_PONG,
        .stream_id = CWP_CONTROL_STREAM_ID,
        .payload_length = 0u,
        .sequence_number = 2u,
        .timestamp_us = 2u,
        .payload = CWP_NULL,
    };

    assert(cwp_frame_serialize(&frame, wire, sizeof(wire), &written) == CWP_OK);
    wire[3] ^= 0x01u;
    assert(cwp_frame_parse(wire, written, &parsed, &consumed) == CWP_ERR_CRC_MISMATCH);
}

int main(void)
{
    test_ping_frame();
    test_handshake_frame_roundtrip();
    test_crc_rejection();

    printf("test_frame passed\n");
    return 0;
}
