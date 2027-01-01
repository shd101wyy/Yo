#ifndef REC_H
#define REC_H
#include <stdint.h>
typedef struct {
  uint32_t low : 3;
  uint32_t high : 29;
  int on;
  float ratio;
  uint64_t hidden;
} Rec;
typedef struct {
  uint8_t pad;
  Rec first;
  int32_t n;
  uint64_t hidden;
} Pair;
typedef enum { COLD = 1, WARM = 7 } Heat;
static inline Rec rec(uint32_t high, int on, uint64_t hidden) {
  Rec r = {1, high, on, 0.5f, hidden};
  return r;
}
static inline Pair pair(Rec first, int32_t n, uint64_t hidden) {
  Pair p = {9, first, n, hidden};
  return p;
}
static inline uint64_t hidden_of(Rec r) { return r.hidden; }
static inline uint64_t hidden_of_pair(Pair p) { return p.hidden; }
#endif
