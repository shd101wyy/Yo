#ifndef PT_H
#define PT_H
#include <stddef.h>
#include <stdint.h>
struct IPoint { int x; int y; };
typedef struct IPoint IPoint;
static inline int ipoint_sum(IPoint p) { return p.x + p.y; }

typedef struct Sample { int n; const char *name; float v[2]; int grid[2][3]; int32_t (*scale)(int32_t); } Sample;
static inline Sample sample_make(void) {
  Sample s = { 7, "seven", { 1.5f, 2.5f }, { { 1, 2, 3 }, { 4, 5, 6 } }, 0 };
  return s;
}
typedef struct Buf { char name[32]; } Buf;
static inline size_t buf_size(Buf *b) { return sizeof(b->name); }

#define BIG_LIMIT 70000
static inline int twice(int n) { return n + n; }
static inline size_t count_of(const char *s) { return s ? 3000000000u : 0u; }
static inline ptrdiff_t gap(void) { return -1; }
/* A macro whose second operand must be a constant, as an intrinsic's is. */
#define shift_left(x, n) \
  ((int32_t)(((x) << (n)) + 0 * (int32_t)sizeof(struct { int bits : (n) + 1; })))
#endif
