#include <assert.h>
#include <stdio.h>

#include "../src/protocol/crc32c.h"

int main(void)
{
    static const uint8_t empty[] = "";
    static const uint8_t digits[] = "123456789";
    static const uint8_t sentence[] = "Coolify Wire Protocol";

    assert(cwp_crc32c_sw(0u, empty, 0u) == 0x00000000u);
    assert(cwp_crc32c_sw(0u, digits, 9u) == 0xE3069283u);
    assert(cwp_crc32c(0u, digits, 9u) == 0xE3069283u);
    assert(cwp_crc32c_sw(0u, sentence, 21u) == 0x83373DC5u);

    printf("test_crc32c passed\n");
    return 0;
}
