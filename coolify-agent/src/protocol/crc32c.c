#include "crc32c.h"

#define CWP_CRC32C_POLY_REFLECTED 0x82F63B78u

uint32_t cwp_crc32c(uint32_t crc, const uint8_t *buf, size_t len)
{
    if (cwp_crc32c_hw_available()) {
        return cwp_crc32c_hw(crc, buf, len);
    }

    return cwp_crc32c_sw(crc, buf, len);
}

uint32_t cwp_crc32c_sw(uint32_t crc, const uint8_t *buf, size_t len)
{
    crc = ~crc;

    for (size_t i = 0; i < len; i++) {
        crc ^= (uint32_t)buf[i];

        for (uint8_t bit = 0; bit < 8; bit++) {
            uint32_t mask = 0u - (crc & 1u);
            crc = (crc >> 1) ^ (CWP_CRC32C_POLY_REFLECTED & mask);
        }
    }

    return ~crc;
}

int cwp_crc32c_hw_available(void)
{
#if defined(__x86_64__) || defined(__i386__)
    uint32_t eax;
    uint32_t ebx;
    uint32_t ecx;
    uint32_t edx;

    eax = 1u;

#if defined(__x86_64__)
    __asm__ volatile(
        "cpuid"
        : "+a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx));
#else
    __asm__ volatile(
        "pushl %%ebx\n\t"
        "cpuid\n\t"
        "movl %%ebx, %1\n\t"
        "popl %%ebx"
        : "+a"(eax), "=r"(ebx), "=c"(ecx), "=d"(edx));
#endif

    (void)ebx;
    (void)edx;

    return (ecx & (1u << 20)) != 0u;
#else
    return 0;
#endif
}

uint32_t cwp_crc32c_hw(uint32_t crc, const uint8_t *buf, size_t len)
{
#if defined(__x86_64__)
    crc = ~crc;

    while (len >= 8u) {
        uint64_t value =
            ((uint64_t)buf[0]) |
            ((uint64_t)buf[1] << 8) |
            ((uint64_t)buf[2] << 16) |
            ((uint64_t)buf[3] << 24) |
            ((uint64_t)buf[4] << 32) |
            ((uint64_t)buf[5] << 40) |
            ((uint64_t)buf[6] << 48) |
            ((uint64_t)buf[7] << 56);
        __asm__ volatile("crc32q %1, %0" : "+r"(crc) : "r"(value));
        buf += 8;
        len -= 8;
    }

    while (len > 0u) {
        uint8_t value = *buf;
        __asm__ volatile("crc32b %1, %0" : "+r"(crc) : "rm"(value));
        buf++;
        len--;
    }

    return ~crc;
#elif defined(__i386__)
    crc = ~crc;

    while (len >= 4u) {
        uint32_t value =
            ((uint32_t)buf[0]) |
            ((uint32_t)buf[1] << 8) |
            ((uint32_t)buf[2] << 16) |
            ((uint32_t)buf[3] << 24);
        __asm__ volatile("crc32l %1, %0" : "+r"(crc) : "r"(value));
        buf += 4;
        len -= 4;
    }

    while (len > 0u) {
        uint8_t value = *buf;
        __asm__ volatile("crc32b %1, %0" : "+r"(crc) : "rm"(value));
        buf++;
        len--;
    }

    return ~crc;
#else
    return cwp_crc32c_sw(crc, buf, len);
#endif
}
