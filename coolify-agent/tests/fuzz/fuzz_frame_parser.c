#include "../../src/protocol/frame.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    struct cwp_frame frame;
    size_t consumed = 0u;

    (void)cwp_frame_parse(data, size, &frame, &consumed);
    return 0;
}
