#ifndef ADOPTED_H
#define ADOPTED_H
#include <stdint.h>
typedef struct { uint32_t low : 3; uint32_t high : 29; } Bits;
typedef struct { uint32_t tag; union { uint32_t a; uint32_t b; }; } Mixed;
typedef union { uint32_t x; uint32_t y; } Both;
typedef struct { uint32_t n; uint32_t cells[2]; } Counted;
static uint32_t counted_turn = 0;
static inline Counted counted(void) { Counted c = {0, {1, 2}}; return c; }
#define calls cells[counted_turn++ & 1]
#endif
