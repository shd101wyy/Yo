#include <setjmp.h>
#include <stdlib.h>
static inline void* room(void) { return calloc(1, sizeof(jmp_buf)); }
#define mark(p) setjmp(*(jmp_buf*)(p))
static inline void leap(void* p, int v) { longjmp(*(jmp_buf*)p, v); }
