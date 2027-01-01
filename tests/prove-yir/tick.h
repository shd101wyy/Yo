#ifndef TICK_H
#define TICK_H
#include <stddef.h>
#include <stdint.h>
static size_t *tick_at = 0;
static size_t tick_n = 0;
static inline void tick_set(void *p) { tick_at = (size_t *)p; }
static inline size_t tick_next(void) { if (tick_at) *tick_at = 9; return ++tick_n; }
#define TICK (tick_next())
#endif
