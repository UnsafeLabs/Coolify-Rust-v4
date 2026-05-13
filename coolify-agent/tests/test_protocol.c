#include <assert.h>
#include <stdio.h>

#include "../src/protocol/handshake.h"
#include "../src/protocol/stream.h"

int main(void)
{
    struct cwp_handshake handshake;
    struct cwp_stream_table streams;
    uint32_t sequence = 0u;

    cwp_handshake_init(&handshake, 0xDEADBEEFCAFE0001ULL);
    assert(handshake.state == CWP_HANDSHAKE_STATE_INIT_SENT);
    assert(cwp_handshake_mark_response(&handshake) == CWP_OK);
    assert(cwp_handshake_complete(&handshake, 0x0102030405060708ULL) == CWP_OK);
    assert(handshake.state == CWP_HANDSHAKE_STATE_ESTABLISHED);

    cwp_stream_table_init(&streams);
    assert(cwp_stream_find(&streams, CWP_CONTROL_STREAM_ID) != CWP_NULL);
    assert(cwp_stream_open(&streams, 1u) == CWP_OK);
    assert(cwp_stream_next_sequence(&streams, 1u, &sequence) == CWP_OK);
    assert(sequence == 1u);
    assert(cwp_stream_close(&streams, 1u) == CWP_OK);

    printf("test_protocol passed\n");
    return 0;
}
