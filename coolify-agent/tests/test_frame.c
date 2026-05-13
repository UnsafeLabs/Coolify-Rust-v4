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

static void test_payload_crc_rejection(void)
{
    uint8_t payload[8] = {0xdeu, 0xadu, 0xbeu, 0xefu, 0xcau, 0xfeu, 0x00u, 0x01u};
    uint8_t wire[64];
    size_t written = 0u;
    size_t consumed = 0u;
    struct cwp_frame parsed;
    struct cwp_frame frame = {
        .frame_type = CWP_ERROR,
        .stream_id = 1u,
        .payload_length = sizeof(payload),
        .sequence_number = 3u,
        .timestamp_us = 3u,
        .payload = payload,
    };

    assert(cwp_frame_serialize(&frame, wire, sizeof(wire), &written) == CWP_OK);
    wire[written - 1u] ^= 0x01u;
    assert(cwp_frame_parse(wire, written, &parsed, &consumed) == CWP_ERR_CRC_MISMATCH);
}

static void test_all_known_frame_types_roundtrip(void)
{
    static const uint16_t frame_types[] = {
        CWP_HANDSHAKE_INIT,
        CWP_HANDSHAKE_RESPONSE,
        CWP_HANDSHAKE_COMPLETE,
        CWP_PING,
        CWP_PONG,
        CWP_ACK,
        CWP_ERROR,
        CWP_STREAM_OPEN,
        CWP_STREAM_CLOSE,
        CWP_STREAM_RESET,
        CWP_CMD_EXEC_REQUEST,
        CWP_CMD_EXEC_STDOUT,
        CWP_CMD_EXEC_STDERR,
        CWP_CMD_EXEC_EXIT,
        CWP_FILE_UPLOAD_START,
        CWP_FILE_UPLOAD_CHUNK,
        CWP_FILE_UPLOAD_COMPLETE,
        CWP_FILE_DOWNLOAD_REQUEST,
        CWP_FILE_DOWNLOAD_CHUNK,
        CWP_FILE_DOWNLOAD_COMPLETE,
        CWP_CONTAINER_LIST,
        CWP_CONTAINER_LIST_RESPONSE,
        CWP_CONTAINER_INSPECT,
        CWP_CONTAINER_INSPECT_RESPONSE,
        CWP_CONTAINER_START,
        CWP_CONTAINER_STOP,
        CWP_CONTAINER_REMOVE,
        CWP_CONTAINER_LOGS_START,
        CWP_CONTAINER_LOGS_DATA,
        CWP_CONTAINER_LOGS_STOP,
        CWP_CONTAINER_EVENT,
        CWP_DEPLOY_START,
        CWP_DEPLOY_PROGRESS,
        CWP_DEPLOY_LOG,
        CWP_DEPLOY_COMPLETE,
        CWP_SERVER_STATS,
        CWP_SERVER_HEALTH,
        CWP_SERVER_ALERT,
        CWP_PROXY_CONFIG_PUSH,
        CWP_PROXY_CONFIG_ACK,
        CWP_PROXY_RELOAD,
        CWP_EXTENSION,
    };

    for (size_t i = 0u; i < sizeof(frame_types) / sizeof(frame_types[0]); i++) {
        uint8_t wire[64];
        size_t written = 0u;
        size_t consumed = 0u;
        struct cwp_frame parsed;
        struct cwp_frame frame = {
            .frame_type = frame_types[i],
            .stream_id = CWP_CONTROL_STREAM_ID,
            .payload_length = 0u,
            .sequence_number = (uint32_t)(i + 1u),
            .timestamp_us = (uint64_t)(i + 1u),
            .payload = CWP_NULL,
        };

        assert(cwp_frame_type_known(frame_types[i]));
        assert(cwp_frame_serialize(&frame, wire, sizeof(wire), &written) == CWP_OK);
        assert(cwp_frame_parse(wire, written, &parsed, &consumed) == CWP_OK);
        assert(consumed == written);
        assert(parsed.frame_type == frame_types[i]);
        assert(parsed.sequence_number == (uint32_t)(i + 1u));
    }

    assert(!cwp_frame_type_known(CWP_RESERVED));
}

int main(void)
{
    test_ping_frame();
    test_handshake_frame_roundtrip();
    test_crc_rejection();
    test_payload_crc_rejection();
    test_all_known_frame_types_roundtrip();

    printf("test_frame passed\n");
    return 0;
}
