#ifndef ARR_H
#define ARR_H
#include <stdint.h>
typedef struct { uint8_t pad; float v[2]; int n; uint8_t name[4]; int16_t grid[2][3]; uint64_t hidden; } Arr;
static inline Arr arr_make(float a, float b) {
  Arr r = {1, {a, b}, 2, {'a', 'b', 'c', 0}, {{1, 2, 3}, {4, 5, 6}}, 77};
  return r;
}
static inline float arr_sum(Arr a) { return a.v[0] + a.v[1]; }
static inline int arr_grid(const Arr *a) { return a->grid[0][0] * 100 + a->grid[1][2]; }
static inline uint64_t arr_hidden(Arr a) { return a.hidden; }
#endif
