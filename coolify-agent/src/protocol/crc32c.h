#ifndef CWP_CRC32C_H
#define CWP_CRC32C_H

#include "../types.h"

uint32_t cwp_crc32c(uint32_t crc, const uint8_t *buf, size_t len);
uint32_t cwp_crc32c_sw(uint32_t crc, const uint8_t *buf, size_t len);
uint32_t cwp_crc32c_hw(uint32_t crc, const uint8_t *buf, size_t len);
int cwp_crc32c_hw_available(void);

#endif
