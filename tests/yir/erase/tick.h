#ifndef YO_TICK_H
#define YO_TICK_H
#include <stdatomic.h>
#include <stdint.h>
static uint32_t ticks = 0;
static inline uint32_t tick(void) { return ++ticks; }
/* A name that counts each time it is read. */
#define TICK (tick())
/* One that takes an argument. */
#define TICK_BY(n) (ticks += (n))
static uint32_t c_count = 0;
typedef struct { volatile uint32_t seen; _Atomic uint32_t done; } Port;
#endif
