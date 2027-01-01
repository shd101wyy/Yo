#include <stdint.h>
static uint32_t ticks_so_far = 0;
static inline uint32_t tick(void) { return ++ticks_so_far; }
#define TICK (tick())
