// Written by tests/internal/yir-printer.test.yo (YO_YIR_RECORD=1).
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#define __yo_abort abort
void poke(int32_t* p) { *p += 1; }
int32_t pick(bool p0, int32_t p1, int32_t p2) {
  int32_t __yo_l0;
  bool __yo_l1;
  int32_t __yo_l2;
  int32_t __yo_l3;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l3 = p2;
  {
    if (!__yo_l1) goto __yo_s3; // 2
    {
      __yo_l0 = __yo_l2; // 3
      goto __yo_s4; // 3
    }
    __yo_s3: ;
    {
      __yo_l0 = __yo_l3; // 4
    }
  }
  __yo_s4: ;
  return __yo_l0; // 5
}
uint16_t count_to(uint16_t p0) {
  uint16_t __yo_l0;
  uint16_t __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((uint16_t)0ULL); // 2
  {
    __yo_s1: ;
    {
      bool __yo_l2;
      __yo_l2 = ((bool)(__yo_l0 < __yo_l1)); // 3
      if (!__yo_l2) goto __yo_s8; // 3
      {
        uint16_t __yo_l3;
        __yo_l3 = ((uint16_t)(__yo_l0 + ((uint16_t)1ULL))); // 4
        __yo_l0 = __yo_l3; // 5
      }
      goto __yo_s1; // 3
      __yo_s8: ;
      {
      }
    }
  }
  return __yo_l0; // 6
}
int32_t old_value(int32_t* p0) {
  int32_t __yo_l0;
  int32_t* __yo_l1;
  int32_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = (*__yo_l1); // 2
  (*__yo_l1) = ((int32_t)1ULL); // 3
  __yo_l0 = __yo_l2; // 4
  return __yo_l0; // 4
}
int64_t lent(int32_t p0, uint8_t p1) {
  int64_t __yo_l0;
  int32_t const * __yo_l1;
  bool __yo_l3;
  __yo_l1 = &p0;
  __yo_l3 = ((bool)((*__yo_l1) == ((int32_t)0ULL))); // 2
  __yo_l0 = ((int64_t)-9223372036854775808ULL); // 3
  return __yo_l0; // 3
}
int64_t calls(int32_t p0) {
  int64_t __yo_l0;
  int32_t __yo_l1;
  int32_t* __yo_l2;
  int32_t const * __yo_l3;
  __yo_l1 = p0;
  __yo_l2 = ((int32_t*)&__yo_l1); // 2
  poke(__yo_l2); // 2
  __yo_l3 = ((int32_t*)&__yo_l1); // 3
  __yo_l0 = lent((*__yo_l3), 0); // 3
  return __yo_l0; // 4
}
int32_t* same(int32_t* p0) {
  int32_t const * __yo_l0;
  int32_t const * __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = __yo_l1; // 2
  return ((int32_t*)__yo_l0); // 2
}
int32_t through(int32_t p0) {
  int32_t __yo_l0;
  int32_t const * __yo_l1;
  int32_t const * __yo_l2;
  __yo_l1 = &p0;
  __yo_l2 = same(((int32_t*)__yo_l1)); // 2
  __yo_l0 = (*__yo_l2); // 2
  return __yo_l0; // 2
}
int main(void) {
  int32_t x = 41;
  int32_t old = old_value(&x);
  printf("%d %d %u %d %d %d %d\n", pick(true, 3, 4), pick(false, 3, 4), count_to(300), old, x, calls(5) == INT64_MIN, through(x));
  return 0;
}
