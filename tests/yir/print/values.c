// Written by tests/internal/yir-printer.test.yo (YO_YIR_RECORD=1).
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#define __yo_abort abort
typedef struct { void* ptr; size_t len; } __yo_slice_t;
typedef struct { const uint8_t* ptr; size_t len; } __yo_str;
typedef struct { int32_t _0; double _1; } tup_int32_t_double;
typedef struct { double _0; int32_t _1; } tup_double_int32_t;
typedef struct { int32_t _0; tup_int32_t_double _1; } tup_int32_t_tup_int32_t_double;
typedef struct { int32_t data[4]; } arr4_int32_t;
int64_t __yo_sat_i64(double v, int64_t lo, int64_t hi) { return v != v ? 0 : v <= (double)lo ? lo : v >= (double)hi ? hi : (int64_t)v; }
_Noreturn void check_failed(const uint8_t* message, size_t message_len, const uint8_t* detail, size_t detail_len, const uint8_t* file, size_t file_len, uint32_t line, uint32_t column, uint32_t shown, uint64_t found, uint64_t limit) { exit(3); }
typedef struct { const uint8_t* message; size_t message_len; const uint8_t* detail; size_t detail_len; const uint8_t* file; size_t file_len; uint32_t line; uint32_t column; uint32_t shown; } __yo_ir_report;
_Noreturn void check_failed_with(const __yo_ir_report* report, uint64_t found, uint64_t limit) { exit(3); }
#define unsigned_difference(a, b, to) (*(to) = (a) - (b), (a) >= (b))
tup_double_int32_t swap(tup_int32_t_double p0) {
  tup_double_int32_t __yo_l0;
  tup_int32_t_double __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((tup_double_int32_t){ ._0 = __yo_l1._1, ._1 = __yo_l1._0 }); // 2
  return __yo_l0; // 3
}
double deep(tup_int32_t_tup_int32_t_double p0) {
  double __yo_l0;
  tup_int32_t_tup_int32_t_double const * __yo_l1;
  __yo_l1 = &p0;
  __yo_l0 = (*__yo_l1)._1._1; // 2
  return __yo_l0; // 3
}
int32_t element(__yo_slice_t p0, size_t p1) {
  int32_t __yo_l0;
  __yo_slice_t __yo_l1;
  size_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((int32_t*)__yo_l1.ptr)[(size_t)__yo_l2]; // 2
  return __yo_l0; // 3
}
int32_t* borrow_element(arr4_int32_t* p0, size_t p1) {
  int32_t* __yo_l0;
  arr4_int32_t* __yo_l1;
  size_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((int32_t*)&(*__yo_l1).data[(size_t)__yo_l2]); // 2
  return __yo_l0; // 3
}
size_t count(__yo_slice_t p0) {
  size_t __yo_l0;
  __yo_slice_t __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = __yo_l1.len; // 2
  return __yo_l0; // 3
}
arr4_int32_t filled(int32_t p0) {
  arr4_int32_t __yo_l0;
  int32_t __yo_l1;
  __yo_l1 = p0;
  int32_t __yo_t0; // 2
  __yo_t0 = __yo_l1; // 2
  for (size_t __yo_i = 0; __yo_i < 4; __yo_i++) __yo_l0.data[__yo_i] = __yo_t0; // 2
  return __yo_l0; // 3
}
arr4_int32_t listed(int32_t p0) {
  arr4_int32_t __yo_l0;
  int32_t __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((arr4_int32_t){ .data = { __yo_l1, ((int32_t)2ULL), ((int32_t)2ULL), __yo_l1 } }); // 2
  return __yo_l0; // 3
}
__yo_slice_t view(arr4_int32_t* p0) {
  __yo_slice_t __yo_l0;
  arr4_int32_t const * __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((__yo_slice_t){ .ptr = (void*)__yo_l1, .len = 4 }); // 2
  return __yo_l0; // 3
}
__yo_str greeting() {
  __yo_str __yo_l0;
  __yo_l0 = ((__yo_str){ .ptr = (const uint8_t*)"hi\n", .len = 3 }); // 2
  return __yo_l0; // 3
}
uint8_t add_u8(uint8_t p0, uint8_t p1) {
  uint8_t __yo_l0;
  uint8_t __yo_l1;
  uint8_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((uint8_t)(__yo_l1 + __yo_l2)); // 2
  return __yo_l0; // 3
}
bool fits_i64(int64_t p0, int64_t p1) {
  bool __yo_l0;
  int64_t __yo_l1;
  int64_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  int64_t __yo_t0; // 2
  __yo_l0 = (!__builtin_mul_overflow(__yo_l1, __yo_l2, &__yo_t0)); // 2
  return __yo_l0; // 3
}
bool fits_u8(uint8_t p0, uint8_t p1) {
  bool __yo_l0;
  uint8_t __yo_l1;
  uint8_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  uint8_t __yo_t0; // 2
  __yo_l0 = unsigned_difference(__yo_l1, __yo_l2, &__yo_t0); // 2
  return __yo_l0; // 3
}
int32_t rem_i32(int32_t p0, int32_t p1) {
  int32_t __yo_l0;
  int32_t __yo_l1;
  int32_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((int32_t)(__yo_l1 % __yo_l2)); // 2
  return __yo_l0; // 3
}
float rem_f32(float p0, float p1) {
  float __yo_l0;
  float __yo_l1;
  float __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = fmodf(__yo_l1, __yo_l2); // 2
  return __yo_l0; // 3
}
int64_t shr_i64(int64_t p0, int64_t p1) {
  int64_t __yo_l0;
  int64_t __yo_l1;
  int64_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((int64_t)(__yo_l1 >> __yo_l2)); // 2
  return __yo_l0; // 3
}
uint16_t shl_u16(uint16_t p0, uint16_t p1) {
  uint16_t __yo_l0;
  uint16_t __yo_l1;
  uint16_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((uint16_t)(__yo_l1 << __yo_l2)); // 2
  return __yo_l0; // 3
}
bool below(int32_t* p0, int32_t* p1) {
  bool __yo_l0;
  int32_t* __yo_l1;
  int32_t* __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((uintptr_t)__yo_l1 < (uintptr_t)__yo_l2); // 2
  return __yo_l0; // 3
}
ptrdiff_t apart(int32_t* p0, int32_t* p1) {
  ptrdiff_t __yo_l0;
  int32_t* __yo_l1;
  int32_t* __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = ((ptrdiff_t)(__yo_l1 - __yo_l2)); // 2
  return __yo_l0; // 3
}
double neg_f64(double p0) {
  double __yo_l0;
  double __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((double)(-__yo_l1)); // 2
  return __yo_l0; // 3
}
uint8_t flip_u8(uint8_t p0) {
  uint8_t __yo_l0;
  uint8_t __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((uint8_t)(~__yo_l1)); // 2
  return __yo_l0; // 3
}
int32_t* next(int32_t* p0, size_t p1) {
  int32_t* __yo_l0;
  int32_t* __yo_l1;
  size_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = (__yo_l1 + __yo_l2); // 2
  return __yo_l0; // 3
}
void* next_unit(void* p0, size_t p1) {
  void* __yo_l0;
  void* __yo_l1;
  size_t __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l0 = __yo_l1; // 2
  return __yo_l0; // 3
}
uint8_t low(int64_t p0) {
  uint8_t __yo_l0;
  int64_t __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((uint8_t)__yo_l1); // 2
  return __yo_l0; // 3
}
int32_t saturate(double p0) {
  int32_t __yo_l0;
  double __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((int32_t)__yo_sat_i64((double)__yo_l1, (-2147483647 - 1), 2147483647)); // 2
  return __yo_l0; // 3
}
size_t address(int32_t* p0) {
  size_t __yo_l0;
  int32_t* __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((size_t)(uintptr_t)__yo_l1); // 2
  return __yo_l0; // 3
}
int32_t guarded(__yo_slice_t p0, size_t p1, void* p2) {
  int32_t __yo_l0;
  __yo_slice_t __yo_l1;
  size_t __yo_l2;
  void* __yo_l3;
  size_t __yo_l4;
  bool __yo_l5;
  __yo_l1 = p0;
  __yo_l2 = p1;
  __yo_l3 = (void*)p2;
  __yo_l4 = __yo_l1.len; // 2
  __yo_l5 = ((bool)(__yo_l2 < __yo_l4)); // 2
  if (!__yo_l5) { static const __yo_ir_report __yo_report = { (const uint8_t*)"index out of bounds", 19, NULL, 0, (const uint8_t*)"spine.yo", 8, 2, 1, 1 }; check_failed_with(&__yo_report, (uint64_t)__yo_l2, (uint64_t)__yo_l4); } // 2
  if (!__yo_l5) { static const __yo_ir_report __yo_report = { (const uint8_t*)"requires failed: i < a.len()", 28, (const uint8_t*)"no such element", 15, (const uint8_t*)"spine.yo", 8, 2, 1, 0 }; check_failed_with(&__yo_report, 0, 0); } // 2
  __yo_l0 = ((int32_t (*)(int32_t))__yo_l3)(((int32_t*)__yo_l1.ptr)[(size_t)__yo_l2]); // 3
  return __yo_l0; // 4
}
int32_t twice(int32_t x) { return 2 * x; }
int main(void) {
  arr4_int32_t four = listed(7);
  arr4_int32_t same = filled(5);
  *borrow_element(&four, 1) = 40;
  tup_double_int32_t back = swap((tup_int32_t_double){ 3, 1.5 });
  tup_int32_t_tup_int32_t_double nested = { 1, { 2, 2.5 } };
  __yo_slice_t all = view(&four);
  printf("%g %d %g %d %zu %d %zu\n", back._0, back._1, deep(nested), element(all, 1), count(all), same.data[3], greeting().len);
  printf("%d %d %d %d %g %lld %d\n", add_u8(200, 100), fits_i64(INT64_MAX, 2), fits_u8(1, 2), rem_i32(-7, 3), rem_f32(5.5f, 2.0f), (long long)shr_i64(-8, 1), shl_u16(0xff00, 4));
  printf("%d %td %g %d %d %d\n", below(four.data, four.data + 1), apart(four.data + 3, four.data), neg_f64(1.0), flip_u8(1), *next(four.data, 1), next_unit(&four, 3) == &four);
  printf("%d %d %d %d\n", low(-1), saturate(1e30), address(four.data) == (size_t)four.data, guarded(all, 1, twice));
  guarded(all, 4, twice);
  return 0;
}
