#ifndef BIG_H
#define BIG_H
#include <stdint.h>
typedef struct { uint32_t a; uint64_t b; uint64_t c; } Big;
typedef enum { COLD = 1, WARM = 7 } Heat;
static inline Heat heat_now(void) { return WARM; }
static inline uint64_t last_of(Big b) { return b.c; }
#endif
