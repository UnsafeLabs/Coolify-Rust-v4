#ifndef CWP_STRING_H
#define CWP_STRING_H

#include "types.h"

void *cwp_memcpy(void *dest, const void *src, size_t len);
void *cwp_memset(void *dest, int value, size_t len);
int cwp_memcmp(const void *left, const void *right, size_t len);
size_t cwp_strlen(const char *value);

#endif
