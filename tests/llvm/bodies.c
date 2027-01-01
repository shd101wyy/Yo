// The C half of tests/llvm/bodies.yo: it calls each function the LLVM printer
// made and compares it with answers that are written out here. No answer is
// computed by the operator it is the answer of; where one depends on the
// type's width it is stated by the type's MIN and MAX.
#include <float.h>
#include <limits.h>
#include <math.h>
#ifndef __wasm__  // no signals and no way back from a panic there
#include <setjmp.h>
#include <signal.h>
#endif
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

typedef int8_t i8;
typedef int16_t i16;
typedef int32_t i32;
typedef int64_t i64;
typedef intptr_t isize;
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef uint64_t u64;
typedef uintptr_t usize;
typedef char cchar;
typedef long clong;
typedef float f32;
typedef double f64;

static int wrong = 0;
static int asked = 0;
// What a program that stops by itself was doing.
static const char *doing = "";
#ifdef _WIN32  // said before it is done: not every end of a program comes to a handler
#define DO(what) (doing = what, fprintf(stderr, "%s\n", doing))
#else
#define DO(what) (doing = what)
#endif
#define RUN(f) (DO(#f), f())
#define EXPECT(c) do { asked++; if (!(c)) { printf("wrong: %s:%d: %s\n", __func__, __LINE__, #c); wrong++; } } while (0)

static u64 bits64(f64 v) { u64 b; memcpy(&b, &v, 8); return b; }
static u32 bits32(f32 v) { u32 b; memcpy(&b, &v, 4); return b; }
static f64 of64(u64 b) { f64 v; memcpy(&v, &b, 8); return v; }
static f32 of32(u32 b) { f32 v; memcpy(&v, &b, 4); return v; }

// ---------------------------------------------------------------------------
// Operators on integers
// ---------------------------------------------------------------------------
#define DECLARE_INT(T) \
  T add_##T(T, T); T sub_##T(T, T); T mul_##T(T, T); T div_##T(T, T); T rem_##T(T, T); \
  T and_##T(T, T); T or_##T(T, T); T xor_##T(T, T); T neg_##T(T); T not_##T(T); \
  _Bool addfits_##T(T, T); _Bool subfits_##T(T, T); _Bool mulfits_##T(T, T); \
  _Bool eq_##T(T, T); _Bool ne_##T(T, T); _Bool lt_##T(T, T); _Bool le_##T(T, T); _Bool gt_##T(T, T); _Bool ge_##T(T, T); \
  T shl_##T(T, T); T shr_##T(T, T); T shl_##T##_u8(T, u8); T shr_##T##_u8(T, u8); T shl_##T##_i64(T, i64); T shr_##T##_i64(T, i64);

// a < b, by the type's order.
#define ORDER(T, a, b) \
  EXPECT(lt_##T(a, b) && le_##T(a, b) && ne_##T(a, b) && !eq_##T(a, b) && !gt_##T(a, b) && !ge_##T(a, b)); \
  EXPECT(!lt_##T(b, a) && !le_##T(b, a) && ne_##T(b, a) && !eq_##T(b, a) && gt_##T(b, a) && ge_##T(b, a));
#define SAME(T, a) \
  EXPECT(eq_##T(a, a) && le_##T(a, a) && ge_##T(a, a) && !ne_##T(a, a) && !lt_##T(a, a) && !gt_##T(a, a));
// Each of the three functions of a shift, the count of three types.
#define SHIFT(op, T, a, n, r) \
  EXPECT(op##_##T(a, (T)(n)) == (T)(r)); EXPECT(op##_##T##_u8(a, (u8)(n)) == (T)(r)); EXPECT(op##_##T##_i64(a, n) == (T)(r));

// MIN and MAX are the type's, W its width.
#define SIGNED(T, MIN, MAX, W) \
  DECLARE_INT(T) \
  static void signed_##T(void) { \
    EXPECT(add_##T(MAX, 1) == MIN); EXPECT(add_##T(MIN, -1) == MAX); EXPECT(add_##T(MAX, MAX) == -2); EXPECT(add_##T(-1, 1) == 0); EXPECT(add_##T(MIN, MIN) == 0); \
    EXPECT(sub_##T(MIN, 1) == MAX); EXPECT(sub_##T(0, MIN) == MIN); EXPECT(sub_##T(-1, MIN) == MAX); EXPECT(sub_##T(5, 7) == -2); EXPECT(sub_##T(MAX, -1) == MIN); \
    EXPECT(mul_##T(MIN, -1) == MIN); EXPECT(mul_##T(MAX, MAX) == 1); EXPECT(mul_##T(MAX, 2) == -2); EXPECT(mul_##T(MIN, MIN) == 0); EXPECT(mul_##T(-3, 7) == -21); \
    EXPECT(div_##T(-7, 2) == -3); EXPECT(div_##T(7, -2) == -3); EXPECT(div_##T(-7, -2) == 3); EXPECT(div_##T(MIN, 1) == MIN); EXPECT(div_##T(MIN, MIN) == 1); EXPECT(div_##T(MAX, MIN) == 0); EXPECT(div_##T(MIN, MAX) == -1); EXPECT(div_##T(MAX, -1) == -MAX); \
    EXPECT(rem_##T(-7, 2) == -1); EXPECT(rem_##T(7, -2) == 1); EXPECT(rem_##T(-7, -2) == -1); EXPECT(rem_##T(MIN, 1) == 0); EXPECT(rem_##T(MIN, MAX) == -1); EXPECT(rem_##T(MAX, MIN) == MAX); EXPECT(rem_##T(MIN, 10) == -8); \
    EXPECT(neg_##T(MIN) == MIN); EXPECT(neg_##T(MAX) == -MAX); EXPECT(neg_##T(0) == 0); EXPECT(neg_##T(-1) == 1); \
    EXPECT(not_##T(0) == -1); EXPECT(not_##T(-1) == 0); EXPECT(not_##T(MIN) == MAX); EXPECT(not_##T(5) == -6); \
    EXPECT(and_##T(-1, MAX) == MAX); EXPECT(and_##T(MIN, MAX) == 0); EXPECT(and_##T(12, 10) == 8); \
    EXPECT(or_##T(MIN, MAX) == -1); EXPECT(or_##T(12, 10) == 14); EXPECT(or_##T(MIN, 1) == MIN + 1); \
    EXPECT(xor_##T(-1, MAX) == MIN); EXPECT(xor_##T(12, 10) == 6); EXPECT(xor_##T(MIN, MIN) == 0); \
    EXPECT(!addfits_##T(MAX, 1)); EXPECT(addfits_##T(MAX, 0)); EXPECT(!addfits_##T(MIN, -1)); EXPECT(addfits_##T(MIN, MAX)); EXPECT(!addfits_##T(MIN, MIN)); EXPECT(addfits_##T(-1, -1)); \
    EXPECT(!subfits_##T(MIN, 1)); EXPECT(!subfits_##T(0, MIN)); EXPECT(subfits_##T(-1, MIN)); EXPECT(!subfits_##T(MAX, -1)); EXPECT(subfits_##T(MIN, 0)); EXPECT(subfits_##T(3, 5)); \
    EXPECT(!mulfits_##T(MIN, -1)); EXPECT(!mulfits_##T(-1, MIN)); EXPECT(mulfits_##T(MIN, 1)); EXPECT(mulfits_##T(MAX, -1)); EXPECT(!mulfits_##T(MAX, 2)); EXPECT(mulfits_##T(0, MIN)); EXPECT(mulfits_##T(-1, -1)); EXPECT(!mulfits_##T(MIN, 2)); \
    ORDER(T, -1, 0) ORDER(T, MIN, MAX) ORDER(T, MIN, -1) ORDER(T, 0, MAX) ORDER(T, 1, 2) SAME(T, MIN) SAME(T, MAX) SAME(T, 0) SAME(T, -1) \
    SHIFT(shl, T, 1, W - 1, MIN) SHIFT(shl, T, -1, 0, -1) SHIFT(shl, T, MAX, 1, -2) SHIFT(shl, T, 3, W - 1, MIN) SHIFT(shl, T, -1, W - 1, MIN) SHIFT(shl, T, 5, 2, 20) \
    SHIFT(shr, T, MIN, W - 1, -1) SHIFT(shr, T, MAX, W - 1, 0) SHIFT(shr, T, MIN, 0, MIN) SHIFT(shr, T, -5, 1, -3) SHIFT(shr, T, MAX, W - 2, 1) SHIFT(shr, T, 20, 2, 5) \
  }
#define UNSIGNED(T, MAX, W) \
  DECLARE_INT(T) \
  static void unsigned_##T(void) { \
    const T HALF = (T)((T)1 << (W - 1)); \
    EXPECT(add_##T(MAX, 1) == 0); EXPECT(add_##T(MAX, MAX) == MAX - 1); EXPECT(add_##T(HALF, HALF) == 0); EXPECT(add_##T(2, 3) == 5); \
    EXPECT(sub_##T(0, 1) == MAX); EXPECT(sub_##T(0, MAX) == 1); EXPECT(sub_##T(5, 7) == MAX - 1); EXPECT(sub_##T(MAX, MAX) == 0); \
    EXPECT(mul_##T(MAX, MAX) == 1); EXPECT(mul_##T(HALF, 2) == 0); EXPECT(mul_##T(MAX, 2) == MAX - 1); EXPECT(mul_##T(3, 7) == 21); \
    EXPECT(div_##T(MAX, 1) == MAX); EXPECT(div_##T(MAX, 2) == HALF - 1); EXPECT(div_##T(MAX, HALF) == 1); EXPECT(div_##T(7, 2) == 3); EXPECT(div_##T(HALF, MAX) == 0); \
    EXPECT(rem_##T(MAX, 2) == 1); EXPECT(rem_##T(MAX, HALF) == HALF - 1); EXPECT(rem_##T(7, 2) == 1); EXPECT(rem_##T(HALF, MAX) == HALF); EXPECT(rem_##T(MAX, 10) == 5); \
    EXPECT(neg_##T(0) == 0); EXPECT(neg_##T(1) == MAX); EXPECT(neg_##T(MAX) == 1); EXPECT(neg_##T(HALF) == HALF); \
    EXPECT(not_##T(0) == MAX); EXPECT(not_##T(MAX) == 0); EXPECT(not_##T(5) == MAX - 5); \
    EXPECT(and_##T(MAX, HALF) == HALF); EXPECT(and_##T(12, 10) == 8); EXPECT(or_##T(HALF, HALF - 1) == MAX); EXPECT(or_##T(12, 10) == 14); EXPECT(xor_##T(MAX, HALF) == HALF - 1); EXPECT(xor_##T(12, 10) == 6); \
    EXPECT(!addfits_##T(MAX, 1)); EXPECT(addfits_##T(MAX, 0)); EXPECT(!addfits_##T(HALF, HALF)); EXPECT(addfits_##T(HALF, HALF - 1)); \
    EXPECT(!subfits_##T(0, 1)); EXPECT(subfits_##T(MAX, MAX)); EXPECT(subfits_##T(MAX, 0)); EXPECT(!subfits_##T(HALF - 1, HALF)); \
    EXPECT(!mulfits_##T(HALF, 2)); EXPECT(mulfits_##T(HALF - 1, 2)); EXPECT(mulfits_##T(MAX, 1)); EXPECT(mulfits_##T(0, MAX)); EXPECT(!mulfits_##T(MAX, MAX)); \
    ORDER(T, 0, MAX) ORDER(T, HALF - 1, HALF) ORDER(T, 1, HALF) ORDER(T, MAX - 1, MAX) SAME(T, 0) SAME(T, MAX) SAME(T, HALF) \
    SHIFT(shl, T, 1, W - 1, HALF) SHIFT(shl, T, MAX, 0, MAX) SHIFT(shl, T, MAX, 1, MAX - 1) SHIFT(shl, T, 3, W - 1, HALF) SHIFT(shl, T, 5, 2, 20) \
    SHIFT(shr, T, HALF, W - 1, 1) SHIFT(shr, T, MAX, W - 1, 1) SHIFT(shr, T, MAX, 0, MAX) SHIFT(shr, T, MAX, 1, HALF - 1) SHIFT(shr, T, 20, 2, 5) \
  }
#define POINTER_BITS ((int)(sizeof(void *) * 8))
SIGNED(i8, INT8_MIN, INT8_MAX, 8)
SIGNED(i16, INT16_MIN, INT16_MAX, 16)
SIGNED(i32, INT32_MIN, INT32_MAX, 32)
SIGNED(i64, INT64_MIN, INT64_MAX, 64)
SIGNED(isize, INTPTR_MIN, INTPTR_MAX, POINTER_BITS)
SIGNED(clong, LONG_MIN, LONG_MAX, ((int)(sizeof(long) * 8)))
UNSIGNED(u8, UINT8_MAX, 8)
UNSIGNED(u16, UINT16_MAX, 16)
UNSIGNED(u32, UINT32_MAX, 32)
UNSIGNED(u64, UINT64_MAX, 64)
UNSIGNED(usize, UINTPTR_MAX, POINTER_BITS)
#if CHAR_MIN < 0
SIGNED(cchar, CHAR_MIN, CHAR_MAX, 8)
#define PLAIN_CHAR signed_cchar
#else
UNSIGNED(cchar, CHAR_MAX, 8)
#define PLAIN_CHAR unsigned_cchar
#endif

_Bool and_bool(_Bool, _Bool); _Bool or_bool(_Bool, _Bool); _Bool xor_bool(_Bool, _Bool); _Bool not_bool(_Bool);
_Bool eq_bool(_Bool, _Bool); _Bool ne_bool(_Bool, _Bool); _Bool lt_bool(_Bool, _Bool); _Bool le_bool(_Bool, _Bool); _Bool gt_bool(_Bool, _Bool); _Bool ge_bool(_Bool, _Bool);
static void bools(void) {
  EXPECT(and_bool(1, 1) && !and_bool(1, 0) && !and_bool(0, 1) && !and_bool(0, 0));
  EXPECT(or_bool(1, 1) && or_bool(1, 0) && or_bool(0, 1) && !or_bool(0, 0));
  EXPECT(!xor_bool(1, 1) && xor_bool(1, 0) && xor_bool(0, 1) && !xor_bool(0, 0));
  EXPECT(not_bool(0) && !not_bool(1));
  ORDER(bool, 0, 1) SAME(bool, 0) SAME(bool, 1)
}

// ---------------------------------------------------------------------------
// Operators on floats
// ---------------------------------------------------------------------------
#define DECLARE_FLOAT(T) \
  T add_##T(T, T); T sub_##T(T, T); T mul_##T(T, T); T div_##T(T, T); T rem_##T(T, T); T neg_##T(T); \
  _Bool eq_##T(T, T); _Bool ne_##T(T, T); _Bool lt_##T(T, T); _Bool le_##T(T, T); _Bool gt_##T(T, T); _Bool ge_##T(T, T);
DECLARE_FLOAT(f32)
DECLARE_FLOAT(f64)
#define UNORDERED(T, a, b) \
  EXPECT(ne_##T(a, b) && !eq_##T(a, b) && !lt_##T(a, b) && !le_##T(a, b) && !gt_##T(a, b) && !ge_##T(a, b));
#define COMPARES(T, INF, NOT) \
  ORDER(T, -INF, INF) ORDER(T, (T)-1.5, (T)1.5) ORDER(T, (T)1.5, INF) SAME(T, INF) SAME(T, (T)0.0) \
  EXPECT(eq_##T((T)0.0, (T)-0.0) && !ne_##T((T)0.0, (T)-0.0) && !lt_##T((T)-0.0, (T)0.0) && le_##T((T)0.0, (T)-0.0)); \
  UNORDERED(T, NOT, NOT) UNORDERED(T, NOT, (T)1.0) UNORDERED(T, (T)1.0, NOT) UNORDERED(T, NOT, INF)
static void floats(void) {
  const f64 inf = HUGE_VAL, not = of64(0x7ff8000000000000);
  const f32 inff = HUGE_VALF, notf = of32(0x7fc00000);
  EXPECT(bits64(add_f64(0.1, 0.2)) == 0x3fd3333333333334);
  EXPECT(bits32(add_f32(0.1f, 0.2f)) == 0x3e99999a);
  EXPECT(bits32(add_f32(16777216.0f, 1.0f)) == 0x4b800000); // a tie, to even
  EXPECT(bits32(add_f32(16777216.0f, 3.0f)) == 0x4b800002);
  EXPECT(bits64(add_f64(1.7976931348623157e308, 1.7976931348623157e308)) == 0x7ff0000000000000);
  EXPECT(isnan(add_f64(inf, -inf)) && isnan(add_f32(inff, -inff)));
  EXPECT(bits64(add_f64(-0.0, -0.0)) == 0x8000000000000000 && bits64(add_f64(-0.0, 0.0)) == 0);
  EXPECT(bits64(sub_f64(1.0, 0.9)) == 0x3fb9999999999998);
  EXPECT(isnan(sub_f64(inf, inf)) && sub_f32(1.0f, 3.0f) == -2.0f);
  EXPECT(bits64(mul_f64(0.1, 10.0)) == 0x3ff0000000000000);
  EXPECT(isnan(mul_f64(inf, 0.0)) && bits64(mul_f64(-1.0, 0.0)) == 0x8000000000000000);
  EXPECT(bits64(mul_f64(of64(1), 0.5)) == 0 && bits64(mul_f64(of64(3), 0.5)) == 2); // subnormals, ties to even
  EXPECT(bits32(mul_f32(of32(1), 2.0f)) == 2);
  EXPECT(bits64(div_f64(1.0, 3.0)) == 0x3fd5555555555555 && bits32(div_f32(1.0f, 3.0f)) == 0x3eaaaaab);
  EXPECT(div_f64(1.0, 0.0) == inf && div_f64(1.0, -0.0) == -inf && isnan(div_f64(0.0, 0.0)) && div_f32(-1.0f, 0.0f) == -inff);
  EXPECT(rem_f64(5.5, 2.0) == 1.5 && rem_f64(-5.5, 2.0) == -1.5 && rem_f64(5.5, -2.0) == 1.5 && rem_f32(-7.0f, 2.0f) == -1.0f);
  EXPECT(isnan(rem_f64(1.0, 0.0)) && isnan(rem_f64(inf, 2.0)) && rem_f64(2.5, inf) == 2.5 && bits64(rem_f64(-4.0, 2.0)) == 0x8000000000000000);
  EXPECT(bits64(neg_f64(0.0)) == 0x8000000000000000 && neg_f64(-1.5) == 1.5 && bits32(neg_f32(0.0f)) == 0x80000000 && neg_f32(inff) == -inff);
  EXPECT(bits64(neg_f64(not)) == 0xfff8000000000000);
  COMPARES(f64, inf, not)
  COMPARES(f32, inff, notf)
}

// ---------------------------------------------------------------------------
// Conversions
// ---------------------------------------------------------------------------
#define EACH_INT(X, A) X(A, i8) X(A, i16) X(A, i32) X(A, i64) X(A, isize) X(A, u8) X(A, u16) X(A, u32) X(A, u64) X(A, usize) X(A, cchar) X(A, clong)
#define EACH_INT_2(X, A) X(A, i8) X(A, i16) X(A, i32) X(A, i64) X(A, isize) X(A, u8) X(A, u16) X(A, u32) X(A, u64) X(A, usize) X(A, cchar) X(A, clong)
// The low bits of the 64 in `w`, as many as `to` has.
#define LOW(to, w) ((w) & (sizeof(to) == 8 ? UINT64_MAX : (((u64)1 << (sizeof(to) * 8 % 64)) - 1)))
#define CAST_ROW(from, to) \
  to cast_##from##_##to(from); \
  static void cast_one_##from##_##to(from v, u64 wide) { \
    to got = cast_##from##_##to(v); u64 low = 0; memcpy(&low, &got, sizeof got); \
    asked++; if (low != LOW(to, wide)) { printf("wrong: cast_" #from "_" #to ": %llx, not %llx\n", (unsigned long long)low, (unsigned long long)LOW(to, wide)); wrong++; } }
#define CAST_ROWS(_, from) EACH_INT_2(CAST_ROW, from)
EACH_INT(CAST_ROWS, _)
// Each conversion of `v`, whose 64 bits as its source type widens it are `w`.
#define CAST_CALL(from, to) cast_one_##from##_##to(v, w);
#define WIDENS(from, value, wide) { from v = (from)(value); u64 w = (wide); EACH_INT(CAST_CALL, from) }
static void int_to_int(void) {
  WIDENS(i8, -128, 0xffffffffffffff80) WIDENS(i8, 127, 0x7f) WIDENS(i8, -1, 0xffffffffffffffff) WIDENS(i8, 0, 0)
  WIDENS(i16, -32768, 0xffffffffffff8000) WIDENS(i16, 32767, 0x7fff) WIDENS(i16, -1, 0xffffffffffffffff) WIDENS(i16, 0x1234, 0x1234)
  WIDENS(i32, INT32_MIN, 0xffffffff80000000) WIDENS(i32, INT32_MAX, 0x7fffffff) WIDENS(i32, -1, 0xffffffffffffffff) WIDENS(i32, 0x12345678, 0x12345678)
  WIDENS(i64, INT64_MIN, 0x8000000000000000) WIDENS(i64, INT64_MAX, 0x7fffffffffffffff) WIDENS(i64, -1, 0xffffffffffffffff) WIDENS(i64, 0x123456789abcdef0, 0x123456789abcdef0)
  WIDENS(isize, -2, 0xfffffffffffffffe) WIDENS(clong, -2, 0xfffffffffffffffe) WIDENS(isize, 0x71234567, 0x71234567)
  WIDENS(u8, 255, 0xff) WIDENS(u8, 128, 0x80) WIDENS(u8, 0, 0)
  WIDENS(u16, 65535, 0xffff) WIDENS(u16, 32768, 0x8000)
  WIDENS(u32, UINT32_MAX, 0xffffffff) WIDENS(u32, 0x80000000, 0x80000000)
  WIDENS(u64, UINT64_MAX, 0xffffffffffffffff) WIDENS(u64, 0x8000000000000000, 0x8000000000000000)
  WIDENS(usize, 0x80000001, 0x80000001)
  WIDENS(cchar, 0x7f, 0x7f) WIDENS(cchar, 0xff, CHAR_MIN < 0 ? 0xffffffffffffffff : 0xff)
}
#define FROM_BOOL(_, to) to cast_bool_##to(_Bool);
EACH_INT(FROM_BOOL, _)
#define FROM_FLOAT(from, to) to cast_##from##_##to(from);
EACH_INT(FROM_FLOAT, f32)
EACH_INT(FROM_FLOAT, f64)
#define TO_FLOAT(to, from) to cast_##from##_##to(from);
EACH_INT(TO_FLOAT, f32)
EACH_INT(TO_FLOAT, f64)
f32 cast_f32_f32(f32); f64 cast_f32_f64(f32); f32 cast_f64_f32(f64); f64 cast_f64_f64(f64);
#define SATURATES(to, MIN, MAX) \
  EXPECT(cast_f64_##to(HUGE_VAL) == MAX && cast_f64_##to(-HUGE_VAL) == MIN && cast_f64_##to(1e300) == MAX && cast_f64_##to(-1e300) == MIN); \
  EXPECT(cast_f64_##to(of64(0x7ff8000000000000)) == 0 && cast_f64_##to(of64(0xfff8000000000000)) == 0 && cast_f32_##to(of32(0x7fc00000)) == 0); \
  EXPECT(cast_f32_##to(HUGE_VALF) == MAX && cast_f32_##to(-HUGE_VALF) == MIN && cast_f32_##to(1e38f) == MAX && cast_f32_##to(-1e38f) == MIN); \
  EXPECT(cast_f64_##to(-0.9) == 0 && cast_f64_##to(0.9) == 0 && cast_f64_##to(1.9) == 1 && cast_f32_##to(2.5f) == 2 && cast_f64_##to(-0.0) == 0); \
  EXPECT(cast_f64_##to(100.99) == 100 && cast_f64_##to(5e-324) == 0); \
  EXPECT(cast_bool_##to(1) == 1 && cast_bool_##to(0) == 0);
static void numeric(void) {
  SATURATES(i8, INT8_MIN, INT8_MAX) SATURATES(i16, INT16_MIN, INT16_MAX) SATURATES(i32, INT32_MIN, INT32_MAX) SATURATES(i64, INT64_MIN, INT64_MAX)
  SATURATES(isize, INTPTR_MIN, INTPTR_MAX) SATURATES(clong, LONG_MIN, LONG_MAX) SATURATES(cchar, CHAR_MIN, CHAR_MAX)
  SATURATES(u8, 0, UINT8_MAX) SATURATES(u16, 0, UINT16_MAX) SATURATES(u32, 0, UINT32_MAX) SATURATES(u64, 0, UINT64_MAX) SATURATES(usize, 0, UINTPTR_MAX)
  // Around each bound.
  EXPECT(cast_f64_i8(127.9) == 127 && cast_f64_i8(128.0) == 127 && cast_f64_i8(-128.9) == -128 && cast_f64_i8(-129.0) == -128 && cast_f64_i8(-1.9) == -1);
  EXPECT(cast_f64_u8(255.9) == 255 && cast_f64_u8(256.0) == 255 && cast_f64_u8(-1.0) == 0);
  EXPECT(cast_f64_i32(2147483647.0) == INT32_MAX && cast_f64_i32(2147483646.5) == 2147483646 && cast_f64_i32(-2147483648.5) == INT32_MIN);
  EXPECT(cast_f64_u32(4294967295.0) == UINT32_MAX && cast_f64_u32(4294967294.9) == 4294967294u && cast_f32_u32(4294967296.0f) == UINT32_MAX);
  EXPECT(cast_f64_i64(9223372036854774784.0) == 9223372036854774784 && cast_f64_i64(9223372036854775808.0) == INT64_MAX);
  EXPECT(cast_f64_u64(18446744073709549568.0) == 18446744073709549568u && cast_f64_u64(9223372036854775808.0) == 9223372036854775808u);
  EXPECT(cast_f32_i64(-9223372036854775808.0f) == INT64_MIN && cast_f32_i32(-16777217.0f) == -16777216);
  // To a float: the nearest, a tie to even, and rounded once.
  EXPECT(cast_i64_f64(9007199254740993) == 9007199254740992.0 && cast_i64_f64(9007199254740995) == 9007199254740996.0);
  EXPECT(cast_u64_f64(UINT64_MAX) == 18446744073709551616.0 && cast_i64_f64(INT64_MIN) == -9223372036854775808.0 && cast_u64_f64(9223372036854775808u) == 9223372036854775808.0);
  EXPECT(cast_i64_f32(1152921573326323713) == of32(0x5d800001) && cast_u32_f32(UINT32_MAX) == 4294967296.0f && cast_i32_f32(16777217) == 16777216.0f);
  EXPECT(cast_i32_f32(-16777219) == -16777220.0f && cast_u32_f64(UINT32_MAX) == 4294967295.0 && cast_i32_f64(-1) == -1.0);
  EXPECT(cast_i8_f32(-128) == -128.0f && cast_u8_f32(255) == 255.0f && cast_i16_f64(-32768) == -32768.0 && cast_u16_f64(65535) == 65535.0);
  EXPECT(cast_usize_f64(3) == 3.0 && cast_isize_f64(-3) == -3.0 && cast_clong_f64(-3) == -3.0 && cast_cchar_f64('A') == 65.0);
  EXPECT(cast_cchar_i32((char)-1) == (CHAR_MIN < 0 ? -1 : 255));
  EXPECT(bits32(cast_f64_f32(0.1)) == 0x3dcccccd && cast_f64_f32(1e300) == HUGE_VALF && cast_f64_f32(-1e300) == -HUGE_VALF && isnan(cast_f64_f32(of64(0x7ff8000000000000))));
  EXPECT(bits32(cast_f64_f32(16777217.0)) == 0x4b800000 && bits32(cast_f64_f32(-0.0)) == 0x80000000 && bits32(cast_f64_f32(1e-50)) == 0);
  EXPECT(bits64(cast_f32_f64(0.1f)) == 0x3fb99999a0000000 && cast_f32_f64(HUGE_VALF) == HUGE_VAL && isnan(cast_f32_f64(of32(0x7fc00000))) && cast_f32_f64(of32(1)) == 1.401298464324817e-45);
  EXPECT(cast_f64_f64(0.1) == 0.1 && cast_f32_f32(0.1f) == 0.1f);
}
i8 cast_long_i8(const long double *); i32 cast_long_i32(const long double *); i64 cast_long_i64(const long double *); u64 cast_long_u64(const long double *); f64 cast_long_f64(const long double *);
void cast_i64_long(long double *, i64); void cast_u64_long(long double *, u64); void cast_f64_long(long double *, f64);
static void long_doubles(void) {
  long double v = 1.9L;
  EXPECT(cast_long_i64(&v) == 1 && cast_long_f64(&v) == 1.9);
  v = -1.9L;
  EXPECT(cast_long_i64(&v) == -1 && cast_long_u64(&v) == 0);
  v = HUGE_VALL;
  EXPECT(cast_long_i64(&v) == INT64_MAX && cast_long_u64(&v) == UINT64_MAX && cast_long_f64(&v) == HUGE_VAL);
  v = NAN;
  EXPECT(cast_long_i64(&v) == 0 && cast_long_u64(&v) == 0);
  cast_f64_long(&v, 0.1);
  EXPECT(v == (long double)0.1);
  cast_i64_long(&v, -3);
  EXPECT(v == -3.0L);
  cast_u64_long(&v, UINT64_MAX);
  EXPECT(v >= 18446744073709549568.0L);
  if (sizeof(long double) > 8 && LDBL_MANT_DIG >= 64) {
    // Every i64 and u64 is a long double: the conversion is exact.
    v = 9007199254740993.0L;
    EXPECT(cast_long_i32(&v) == INT32_MAX && cast_long_i8(&v) == INT8_MAX);
    EXPECT(cast_long_i64(&v) == 9007199254740993 && cast_long_u64(&v) == 9007199254740993u);
    v = 1.0L - 0x1p-60L; // a double has no such number and rounds it to 1
    EXPECT(cast_long_i8(&v) == 0 && cast_long_i32(&v) == 0 && cast_long_i64(&v) == 0 && cast_long_u64(&v) == 0);
    cast_u64_long(&v, UINT64_MAX);
    EXPECT(v == 18446744073709551615.0L && cast_long_u64(&v) == UINT64_MAX);
  }
}

// ---------------------------------------------------------------------------
// Places
// ---------------------------------------------------------------------------
typedef struct { u8 f0; i64 f1; _Bool f3; i16 f4; f32 f5; } Mixed;
typedef struct { Mixed data[3]; } Mixed3;
typedef struct { Mixed data[100]; } Mixed100;
typedef struct { u8 f0; Mixed f1; Mixed3 f2; } Outer;
typedef struct { const void *ptr; usize len; } Fat;
typedef struct { u64 f0; u8 f1; u16 f2[]; } Tailed;

_Bool eq_ptr(void *, void *); _Bool ne_ptr(void *, void *); _Bool lt_ptr(void *, void *); _Bool le_ptr(void *, void *); _Bool gt_ptr(void *, void *); _Bool ge_ptr(void *, void *);
Mixed *ptr_add(Mixed *, usize); Mixed *ptr_sub(Mixed *, usize); isize ptr_diff(Mixed *, Mixed *); void *unit_add(void *, usize); isize unit_diff(void *, void *);
usize cast_ptr_usize(void *); u8 cast_ptr_u8(void *); u64 cast_ptr_u64(void *); void *cast_usize_ptr(usize); void *cast_i32_ptr(i32); void *cast_u32_ptr(u32);
u8 *cast_ptr_ptr(i32 *); i32 *cast_ref_ptr(i32 *); f64 cast_meters_f64(f64);
static void pointers(void) {
  Mixed m[4];
  void *high = (void *)(UINTPTR_MAX - 15), *low = (void *)(usize)16;
  ORDER(ptr, low, high) ORDER(ptr, (void *)0, low) ORDER(ptr, (void *)&m[0], (void *)&m[1]) SAME(ptr, high)
  EXPECT(ptr_add(m, 3) == &m[3] && ptr_sub(&m[3], 2) == &m[1] && ptr_add(m, 0) == m);
  EXPECT(unit_add(m, 9) == m && unit_diff(&m[1], m) == 0);
  EXPECT(ptr_diff(&m[3], &m[0]) == 3 && ptr_diff(&m[1], &m[3]) == -2 && ptr_diff(m, m) == 0);
  EXPECT(cast_ptr_usize((void *)(usize)0xf1234567) == 0xf1234567 && cast_ptr_u8((void *)(usize)0x1234) == 0x34 && cast_ptr_u64((void *)(usize)0xf0000000) == 0xf0000000);
  EXPECT(cast_usize_ptr(0xf1234567) == (void *)(usize)0xf1234567 && cast_i32_ptr(-1) == (void *)UINTPTR_MAX && cast_u32_ptr(0xffffffff) == (void *)(usize)0xffffffff);
  i32 x = 5;
  EXPECT(cast_ptr_ptr(&x) == (u8 *)&x && cast_ref_ptr(&x) == &x && cast_meters_f64(2.5) == 2.5);
}
u8 mixed_get_0(Mixed *); i64 mixed_get_1(Mixed *); _Bool mixed_get_3(Mixed *); i16 mixed_get_4(Mixed *); f32 mixed_get_5(Mixed *);
void mixed_set_0(Mixed *, u8); void mixed_set_1(Mixed *, i64); void mixed_set_3(Mixed *, _Bool); void mixed_set_4(Mixed *, i16); void mixed_set_5(Mixed *, f32);
i16 *mixed_field_address(Mixed *);
void outer_set(Outer *, usize, Mixed *);
#define EACH_YO_INT(X, A) X(A, i8) X(A, i16) X(A, i32) X(A, i64) X(A, isize) X(A, u8) X(A, u16) X(A, u32) X(A, u64) X(A, usize)
#define AT_ROW(_, T) i64 outer_at_##T(Outer *, T); u8 bytes_at_##T(u8 *, T);
EACH_YO_INT(AT_ROW, _)
i64 slice_at(Fat *, usize); u8 str_at(Fat *, u8); usize slice_len(Fat *); usize str_len(Fat *); void slice_again(Fat *, Fat *); void str_again(Fat *, Fat *);
usize array_len(Mixed3 *);
#define FAT_ROW(t) const void *t##_data(Fat *); usize t##_size(Fat *); usize t##_align(Fat *);
FAT_ROW(slice) FAT_ROW(str) FAT_ROW(tailed)
void slice_from_parts(Fat *, void *, usize); void unsize_array(Fat *, void *);
#define COPY_ROW(n) void copy_##n(void *, void *);
COPY_ROW(0) COPY_ROW(1) COPY_ROW(3) COPY_ROW(8) COPY_ROW(16) COPY_ROW(17) COPY_ROW(4096)
static u8 from[4100], into[4100];
// An array of `n` bytes is copied and the byte after it is not. One of none
// takes 4 bytes on the MSVC ABI.
#define COPIES(n) { size_t size = sizeof(struct { u8 data[n]; }); memset(into, 0xee, sizeof into); copy_##n(into, from); EXPECT(memcmp(into, from, size) == 0 && into[size] == 0xee); }
i32 box_get(void *); u8 rc_get_u8(void *); i64 rc_get_mixed(void *);
static void places(void) {
  Mixed m = {11, -22, 1, -44, 5.5f};
  EXPECT(mixed_get_0(&m) == 11 && mixed_get_1(&m) == -22 && mixed_get_3(&m) == 1 && mixed_get_4(&m) == -44 && mixed_get_5(&m) == 5.5f);
  memset(&m, 0xff, sizeof m);
  mixed_set_0(&m, 1); mixed_set_1(&m, 2); mixed_set_3(&m, 1); mixed_set_4(&m, 4); mixed_set_5(&m, 5);
  EXPECT(m.f0 == 1 && m.f1 == 2 && *(u8 *)&m.f3 == 1 && m.f4 == 4 && m.f5 == 5);
  mixed_set_3(&m, 0);
  EXPECT(*(u8 *)&m.f3 == 0 && m.f1 == 2 && m.f4 == 4 && mixed_field_address(&m) == &m.f4);
  Outer o = {9, {1, 10, 0, 0, 0}, {{{1, 100, 0, 0, 0}, {2, 200, 0, 0, 0}, {3, 300, 0, 0, 0}}}};
#define OUTER_AT(_, T) EXPECT(outer_at_##T(&o, 0) == 100 && outer_at_##T(&o, 2) == 300);
  EACH_YO_INT(OUTER_AT, _)
  u8 bytes[256];
  for (int i = 0; i < 256; i++) bytes[i] = (u8)(255 - i);
#define BYTES_AT(_, T) EXPECT(bytes_at_##T(bytes, 0) == 255 && bytes_at_##T(bytes, 127) == 128);
  EACH_YO_INT(BYTES_AT, _)
  // An unsigned index above the signed range, and a negative one.
  EXPECT(bytes_at_u8(bytes, 200) == 55 && bytes_at_u8(bytes, 255) == 0 && bytes_at_i8(bytes + 128, -128) == 255 && bytes_at_i32(bytes + 2, -1) == 254);
  outer_set(&o, 1, &m);
  EXPECT(memcmp(&o.f2.data[1], &m, sizeof m) == 0 && o.f2.data[0].f1 == 100 && o.f2.data[2].f0 == 3 && o.f1.f1 == 10 && o.f0 == 9);
  for (int i = 0; i < 4100; i++) from[i] = (u8)(i * 7 + 1);
  COPIES(0) COPIES(1) COPIES(3) COPIES(8) COPIES(16) COPIES(17) COPIES(4096)
  Fat s = {o.f2.data, 3}, t = {bytes, 256}, d = {0, 0};
  EXPECT(slice_at(&s, 0) == 100 && slice_at(&s, 2) == 300 && str_at(&t, 200) == 55);
  EXPECT(slice_len(&s) == 3 && str_len(&t) == 256 && array_len(&o.f2) == 3);
  slice_again(&d, &s);
  EXPECT(d.ptr == s.ptr && d.len == 3);
  str_again(&d, &t);
  EXPECT(d.ptr == t.ptr && d.len == 256);
  EXPECT(slice_data(&s) == s.ptr && str_data(&t) == t.ptr && slice_size(&s) == 3 * sizeof(Mixed) && slice_align(&s) == _Alignof(Mixed) && str_size(&t) == 256 && str_align(&t) == 1);
  // The tail starts at 10 and has 2 bytes an element; the whole is a multiple of 8.
  for (usize n = 0; n < 9; n++) {
    Fat x = {bytes, n};
    EXPECT(tailed_size(&x) == (n <= 3 ? 16 : n <= 7 ? 24 : 32) && tailed_align(&x) == _Alignof(Tailed));
  }
  i32 five[5] = {1, 2, 3, 4, 5};
  slice_from_parts(&d, five, 4);
  EXPECT(d.ptr == five && d.len == 4);
  unsize_array(&d, five);
  EXPECT(d.ptr == five && d.len == 5);
  struct { u32 count; u16 type; u16 borrows; u8 value; } small = {1, 2, 3, 77};
  struct { u32 count; u16 type; u16 borrows; Mixed value; } large = {1, 2, 3, {1, -99, 0, 0, 0}};
  EXPECT(box_get(&five[3]) == 4 && rc_get_u8(&small) == 77 && rc_get_mixed(&large) == -99);
}

// ---------------------------------------------------------------------------
// Aggregates and enums
// ---------------------------------------------------------------------------
typedef struct { i32 a; i64 b; } Pair;
typedef union { i64 f0; u8 f1; } Either;
typedef struct { int tag; union { struct { u8 f0; } small; struct { u8 f0; i64 f2; } wide; } data; } Shape;
typedef struct { i64 tag; union { struct { u8 f0; } low; } data; } Big;
void make_mixed(Mixed *, u8, i64, _Bool, i16, f32); void make_pair(Pair *, i32, i64); void make_array(i16 *, i16, i16, i16);
void make_either_0(Either *, i64); void make_either_1(Either *, u8); u8 either_1(Either *); void make_meters(f64 *, f64); void swap(i32 *); void fill(Mixed100 *, Mixed *);
void make_shape_0(Shape *); void make_shape_1(Shape *); void make_shape_2(Shape *, u8); void make_shape_3(Shape *, u8, i64);
usize shape_index(Shape *); u8 shape_small(Shape *); u8 shape_wide_0(Shape *); i64 shape_wide_2(Shape *);
void make_color_0(int *); void make_color_1(int *); void make_color_2(int *); usize color_index(int *);
void make_big_0(Big *, u8); void make_big_1(Big *); usize big_index(Big *); u8 big_low(Big *);
void make_maybe_none(i32 **); void make_maybe_some(i32 **, i32 *); usize maybe_index(i32 **); i32 maybe_value(i32 *);
void make_last_none(i32 **); void make_last_some(i32 **, i32 *); usize last_index(i32 **); i32 last_value(i32 *);
static void aggregates(void) {
  Mixed m;
  make_mixed(&m, 200, INT64_MIN, 1, -5, 0.5f);
  EXPECT(m.f0 == 200 && m.f1 == INT64_MIN && m.f3 == 1 && m.f4 == -5 && m.f5 == 0.5f);
  Pair p;
  make_pair(&p, -1, 1ll << 40);
  EXPECT(p.a == -1 && p.b == 1099511627776);
  i16 a[4] = {0, 0, 0, 9};
  make_array(a, 1, -2, 3);
  EXPECT(a[0] == 1 && a[1] == -2 && a[2] == 3 && a[3] == 9);
  Either e;
  make_either_0(&e, -7);
  EXPECT(e.f0 == -7);
  make_either_1(&e, 250);
  EXPECT(e.f1 == 250 && either_1(&e) == 250);
  f64 meters = 0;
  make_meters(&meters, 1.25);
  EXPECT(meters == 1.25);
  i32 two[2] = {1, 2};
  swap(two);
  EXPECT(two[0] == 2 && two[1] == 1);
  static Mixed100 all;
  fill(&all, &m);
  int same = 0;
  for (int i = 0; i < 100; i++) same += all.data[i].f1 == INT64_MIN && all.data[i].f4 == -5 && all.data[i].f0 == 200;
  EXPECT(same == 100);
  Shape s;
  make_shape_0(&s);
  EXPECT(s.tag == 0 && shape_index(&s) == 0);
  make_shape_1(&s);
  EXPECT(s.tag == 1 && shape_index(&s) == 1);
  make_shape_2(&s, 201);
  EXPECT(s.tag == 2 && s.data.small.f0 == 201 && shape_index(&s) == 2 && shape_small(&s) == 201);
  make_shape_3(&s, 202, -9);
  EXPECT(s.tag == 3 && s.data.wide.f0 == 202 && s.data.wide.f2 == -9 && shape_index(&s) == 3 && shape_wide_0(&s) == 202 && shape_wide_2(&s) == -9);
  int c;
  make_color_0(&c);
  EXPECT(c == 7 && color_index(&c) == 0);
  make_color_1(&c);
  EXPECT(c == -1 && color_index(&c) == 1);
  make_color_2(&c);
  EXPECT(c == 3 && color_index(&c) == 2);
#ifndef _MSC_VER  // no 64-bit enum there
  Big b;
  make_big_0(&b, 9);
  EXPECT(b.tag == 5 && b.data.low.f0 == 9 && big_index(&b) == 0 && big_low(&b) == 9);
  make_big_1(&b);
  EXPECT(b.tag == 8589934592 && big_index(&b) == 1);
#endif
  i32 x = 31, *q = &x;
  make_maybe_none(&q);
  EXPECT(q == 0 && maybe_index(&q) == 0);
  make_maybe_some(&q, &x);
  EXPECT(q == &x && maybe_index(&q) == 1 && maybe_value(q) == 31);
  make_last_none(&q);
  EXPECT(q == 0 && last_index(&q) == 1);
  make_last_some(&q, &x);
  EXPECT(q == &x && last_index(&q) == 0 && last_value(q) == 31);
}

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------
_Bool const_true(void); _Bool const_false(void); i8 const_i8_min(void); u8 const_u8_max(void); i64 const_i64_min(void); u64 const_u64_max(void); u64 const_u64_hex(void);
i32 const_i32_binary(void); i32 const_minus_zero(void); f64 const_f64_tenth(void); f64 const_f64_whole(void); f64 const_f64_exponent(void); f64 const_f64_infinity(void);
f64 const_f64_minus_infinity(void); f64 const_f64_minus_zero(void); f64 const_f64_nan(void); f32 const_f32_tenth(void); f32 const_f32_literal(void); int const_color_green(void);
i32 *const_maybe_none(void); void const_str(Fat *); void const_str_empty(Fat *); void const_shape_empty(Shape *); usize size_of_outer(void); usize align_of_outer(void);
void zero_bool(_Bool *); void zero_i64(i64 *); void zero_f64(f64 *); void zero_ptr(void **); void zero_mixed(Mixed *); void zero_str(Fat *);
static void constants(void) {
  EXPECT(const_true() == 1 && const_false() == 0 && const_i8_min() == -128 && const_u8_max() == 255 && const_i64_min() == INT64_MIN);
  EXPECT(const_u64_max() == UINT64_MAX && const_u64_hex() == UINT64_MAX - 1 && const_i32_binary() == 10 && const_minus_zero() == 0);
  EXPECT(bits64(const_f64_tenth()) == 0x3fb999999999999a && const_f64_whole() == 3.0 && bits64(const_f64_exponent()) == 0x7e37e43c8800759c);
  EXPECT(const_f64_infinity() == HUGE_VAL && const_f64_minus_infinity() == -HUGE_VAL && bits64(const_f64_minus_zero()) == 0x8000000000000000 && isnan(const_f64_nan()));
  EXPECT(bits32(const_f32_tenth()) == 0x3dcccccd && bits32(const_f32_literal()) == 0x3dcccccd && const_color_green() == -1 && const_maybe_none() == 0);
  Fat s = {0, 9};
  const_str(&s);
  EXPECT(s.len == 4 && memcmp(s.ptr, "a\"\nb", 4) == 0);
  const_str_empty(&s);
  EXPECT(s.len == 0 && s.ptr != 0);
  Shape shape = {5};
  const_shape_empty(&shape);
  EXPECT(shape.tag == 0);
  EXPECT(size_of_outer() == sizeof(Outer) && align_of_outer() == _Alignof(Outer));
  _Bool b = 1; i64 n = 1; f64 f = 1; void *p = &n; Mixed m; Mixed none = {0};
  memset(&m, 0xff, sizeof m); memset(&none, 0, sizeof none);
  zero_bool(&b); zero_i64(&n); zero_f64(&f); zero_ptr(&p); zero_mixed(&m); zero_str(&s);
  EXPECT(b == 0 && n == 0 && bits64(f) == 0 && p == 0 && memcmp(&m, &none, sizeof m) == 0 && s.ptr == 0 && s.len == 0);
}

// ---------------------------------------------------------------------------
// Checks and control flow
// ---------------------------------------------------------------------------
static char panic_text[256];
#ifdef __wasm__
#define LEAVE() (printf("panic: %s\n", panic_text), exit(1))
#define PANICS(call, text)
#else
static jmp_buf back;
#define LEAVE() longjmp(back, 1)
// `call` panics with exactly `text`.
#define PANICS(call, text) { panic_text[0] = 0; DO(#call); if (setjmp(back) == 0) { call; EXPECT(!"no panic: " #call); } else { if (strcmp(panic_text, text)) printf("says: %s\n", panic_text); EXPECT(!strcmp(panic_text, text)); } }
#endif
_Noreturn void __yo_ll_check_failed(const u8 *message, size_t message_len, const u8 *file, size_t file_len, u32 line, u32 column, u32 shown, u64 found, u64 limit) {
  int n = snprintf(panic_text, sizeof panic_text, "%.*s", (int)message_len, (const char *)message);
  if (shown == 1) n += snprintf(panic_text + n, sizeof panic_text - n, ": %llu not in [0, %llu)", (unsigned long long)found, (unsigned long long)limit);
  if (shown == 2) n += snprintf(panic_text + n, sizeof panic_text - n, ": %lld not in [0, %lld)", (long long)found, (long long)limit);
  snprintf(panic_text + n, sizeof panic_text - n, " (at %.*s:%u:%u)", (int)file_len, (const char *)file, line, column);
  LEAVE();
}
// A report that is known when the program is built (src/codegen/shared/report.yo).
_Noreturn void __yo_ll_check_failed_with(const char *report, u32 site, u64 found, u64 limit) {
  unsigned file, message, detail, shown; int at;
  sscanf(report, "%u %u %u %u %n", &file, &message, &detail, &shown, &at);
  const char *text = report + at + file + 1;
  int n = snprintf(panic_text, sizeof panic_text, "%.*s", (int)message, text);
  if (detail) n += snprintf(panic_text + n, sizeof panic_text - n, ": %.*s", (int)detail - 1, text + message + 1);
  if (shown == 1) n += snprintf(panic_text + n, sizeof panic_text - n, ": %llu not in [0, %llu)", (unsigned long long)found, (unsigned long long)limit);
  if (shown == 2) n += snprintf(panic_text + n, sizeof panic_text - n, ": %lld not in [0, %lld)", (long long)found, (long long)limit);
  snprintf(panic_text + n, sizeof panic_text - n, " (at %.*s:%u:%u)", (int)file, report + at, site >> 12, site & 4095);
  LEAVE();
}
_Noreturn void __yo_ll_check_failed_at(const char *report, u32 site) { __yo_ll_check_failed_with(report, site, 0, 0); }
_Noreturn void __yo_ll_panicked(const u8 *message, size_t message_len, const u8 *file, size_t file_len, u32 line, u32 column, u32 shown, const u8 *detail, size_t detail_len) {
  int n = snprintf(panic_text, sizeof panic_text, "%.*s", (int)message_len, (const char *)message);
  if (shown == 2) n += snprintf(panic_text + n, sizeof panic_text - n, ": %.*s", (int)detail_len, (const char *)detail);
  snprintf(panic_text + n, sizeof panic_text - n, " (at %.*s:%u:%u)", (int)file_len, (const char *)file, line, column);
  LEAVE();
}
typedef struct { Fat file; u32 line, column; } SourceLocation;
i32 checked_add(i32, i32); void checked_below_usize(usize, usize); void checked_below_i8(i8, i8); void checked_at(_Bool, SourceLocation *); void checked_said(_Bool);
i32 color_number(int); u64 sum_to(u32); void count_down(u32 *);
static void checks(void) {
  EXPECT(checked_add(2, 3) == 5 && checked_add(INT32_MAX, 0) == INT32_MAX && checked_add(INT32_MIN, INT32_MAX) == -1);
  PANICS(checked_add(INT32_MAX, 1), "integer addition overflow (at bodies.yo:41:7)")
  PANICS(checked_add(INT32_MIN, -1), "integer addition overflow (at bodies.yo:41:7)")
  checked_below_usize(2, 3);
  PANICS(checked_below_usize(3, 3), "index out of bounds: 3 not in [0, 3) (at bodies.yo:41:7)")
  if (sizeof(usize) == 8) PANICS(checked_below_usize((usize)UINT64_MAX, 1), "index out of bounds: 18446744073709551615 not in [0, 1) (at bodies.yo:41:7)")
  checked_below_i8(-1, 0);
  PANICS(checked_below_i8(-1, -2), "index out of bounds: -1 not in [0, -2) (at bodies.yo:41:7)")
  SourceLocation here = {{"caller.yo!", 9}, 12, 34};
  checked_at(1, 0); // the site is not read when the check holds
  PANICS(checked_at(0, &here), "requires failed (at caller.yo:12:34)")
  checked_said(1);
  PANICS(checked_said(0), "ensures failed: must hold (at src/bodies.yo:41:7)")
  EXPECT(color_number(7) == 10 && color_number(-1) == 20 && color_number(3) == 30);
  EXPECT(sum_to(0) == 0 && sum_to(1) == 0 && sum_to(100000) == 4999950000);
  u32 n = 12;
  count_down(&n);
  EXPECT(n == 0);
}

typedef struct { u8 f0; Fat f1, f2; const i32 *f3, *f4, *f5; union { i64 f0; f32 f1; } f6; i32 f7; i16 f8[3]; _Bool f9; } Known;
typedef struct { const i16 *deep; Fat all; } Inside;
const i32 *known_seven(void), *known_other(void); void known_all(Known *); void known_wide(Shape *); void known_some(const i32 **); void known_text(Fat *); void known_inside(Inside *);
static void statics(void) {
  Known k;
  memset(&k, 0xEE, sizeof k);
  known_all(&k);
  EXPECT(k.f0 == 255 && *(u8 *)&k.f9 == 1);
  EXPECT(k.f1.len == 5 && !memcmp(k.f1.ptr, "a\"\\0b", 5));
  const i32 *list = k.f2.ptr;
  EXPECT(k.f2.len == 3 && list[0] == -1 && list[1] == 2 && list[2] == INT32_MAX);
  // One static is one object, whichever body names it.
  EXPECT(*k.f3 == 7 && k.f3 == k.f4 && k.f3 == known_seven() && k.f5 == NULL);
  // A program may write a static: every body sees it, and a static that
  // started as the same bytes keeps its own.
  *(i32 *)known_seven() = 8;
  EXPECT(*k.f3 == 8 && *known_seven() == 8 && *known_other() == 7);
  *(i32 *)known_seven() = 7;
  // The bytes of the union past the float are 0.
  EXPECT(k.f6.f1 == 0.5f && k.f6.f0 == 0x3F000000 && k.f7 == -1);
  Shape s;
  const i32 *some = NULL;
  Fat text = {NULL, 0};
  known_wide(&s); known_some(&some); known_text(&text);
  EXPECT(s.tag == 3 && s.data.wide.f0 == 250 && s.data.wide.f2 == -2);
  EXPECT(some == k.f3 && text.len == 5 && !memcmp(text.ptr, "five.", 5));
  Inside in;
  known_inside(&in);
  const Mixed *all = in.all.ptr;
  EXPECT(*in.deep == 20 && in.all.len == 3 && in.deep == &all[1].f4 && all[2].f1 == 30 && all[0].f5 == 1.5f);
  EXPECT(k.f8[0] == 0 && k.f8[1] == 0 && k.f8[2] == 0);
}

#ifndef __wasm__
#ifdef _WIN32
// A trap is an exception there, and one that nobody handles ends a program without a word.
static LONG WINAPI stopped(EXCEPTION_POINTERS *what) {
  if (*doing) printf("%s: exception %08lx\n", doing, what->ExceptionRecord->ExceptionCode);
  _Exit(*doing ? 8 : 9);
}
#else
static void stopped(int signal_number) { (void)signal_number; _Exit(9); }
#endif
#endif

int main(int argc, char **argv) {
  (void)argv;
  setvbuf(stdout, NULL, _IONBF, 0);
#ifdef _WIN32
  SetUnhandledExceptionFilter(stopped);
#endif
  if (argc > 1) {
    // A tag that is no variant's stops the process.
#if !defined(__wasm__) && !defined(_WIN32)
    signal(SIGILL, stopped);
#ifdef SIGTRAP
    signal(SIGTRAP, stopped);
#endif
#endif
    return color_number(99);
  }
#define RUN_SIGNED(T) RUN(signed_##T);
#define RUN_UNSIGNED(T) RUN(unsigned_##T);
  RUN_SIGNED(i8) RUN_SIGNED(i16) RUN_SIGNED(i32) RUN_SIGNED(i64) RUN_SIGNED(isize) RUN_SIGNED(clong)
  RUN_UNSIGNED(u8) RUN_UNSIGNED(u16) RUN_UNSIGNED(u32) RUN_UNSIGNED(u64) RUN_UNSIGNED(usize)
  RUN(PLAIN_CHAR);
  RUN(bools); RUN(floats); RUN(int_to_int); RUN(numeric); RUN(long_doubles); RUN(pointers); RUN(places); RUN(aggregates); RUN(constants); RUN(statics); RUN(checks);
  printf("%d wrong of %d\n", wrong, asked);
  return wrong != 0;
}
