#include "string.h"

void *cwp_memcpy(void *dest, const void *src, size_t len)
{
    uint8_t *out = (uint8_t *)dest;
    const uint8_t *in = (const uint8_t *)src;

    for (size_t i = 0; i < len; i++) {
        out[i] = in[i];
    }

    return dest;
}

void *cwp_memset(void *dest, int value, size_t len)
{
    uint8_t *out = (uint8_t *)dest;

    for (size_t i = 0; i < len; i++) {
        out[i] = (uint8_t)value;
    }

    return dest;
}

int cwp_memcmp(const void *left, const void *right, size_t len)
{
    const uint8_t *left_bytes = (const uint8_t *)left;
    const uint8_t *right_bytes = (const uint8_t *)right;

    for (size_t i = 0; i < len; i++) {
        if (left_bytes[i] != right_bytes[i]) {
            return (int)left_bytes[i] - (int)right_bytes[i];
        }
    }

    return 0;
}

size_t cwp_strlen(const char *value)
{
    size_t len = 0;

    while (value[len] != 0) {
        len++;
    }

    return len;
}
