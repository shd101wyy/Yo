#ifndef STATE_H
#define STATE_H
#define TOTAL 200 - 1
#define COUNT 100000
static unsigned flags = 7;
static int mode = 2;
typedef struct { unsigned char odd; } Inner;
typedef struct { int on; int n; unsigned char low; Inner in; } State;
static inline State state(void) { State s = {256, 5, 2, {7}}; return s; }
static inline int on_of(State s) { return s.on + s.low; }
#define sum(a, b) a + b
#endif
