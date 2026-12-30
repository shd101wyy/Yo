#ifndef BITS_H
#define BITS_H
typedef struct Flags { unsigned int low : 3; unsigned int high : 5; int plain; } Flags;
static inline Flags make_flags(void) { Flags f = { 5, 17, 42 }; return f; }
static inline int flags_sum(Flags f) { return (int)f.low + (int)f.high + f.plain; }
#endif
