// The C half of tests/llvm/program.yo: it defines what the IR calls, calls
// each function of the IR, and prints one line per wrong answer.
#include <math.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#endif

typedef struct { int64_t a; int32_t b; int64_t c; } S24;
typedef struct { int64_t a; int32_t b; } S12;
typedef struct { float x, y; } F2;

int yo_test_count = 40;
static int wrong = 0;
// Set before the one call that must panic: a panic before it is a wrong answer.
static int finished = 0;
#define EXPECT(c) do { if (!(c)) { printf("wrong: %s\n", #c); wrong++; } } while (0)

int64_t yo_sum(const int64_t *data, int64_t n);
S24 yo_make(int64_t a, int8_t b);
int32_t yo_classify(int32_t v);
void yo_ops_i32(int32_t a, int32_t b, int32_t *out);
void yo_ops_f64(double x, double y, double *out);
int32_t yo_to_i32(double v);
uint32_t yo_to_u32(float v);
double yo_from_i64(int64_t v);
uint64_t yo_mul_high(uint64_t a, uint64_t b);
char *yo_next_byte(char *p);
_Bool yo_less(int16_t a, int16_t b);
int64_t yo_apply(int64_t (*f)(int64_t), int64_t x);
_Bool (*yo_less_address(void))(int16_t, int16_t);
int32_t yo_print(char *out, int64_t n, int32_t x, double y);

__attribute__((noreturn)) void yo_test_panic(const char *message, int32_t line) {
  printf("panic: %s at %d\n", message, line);
  exit(finished && wrong == 0 ? 7 : 1);
}
int32_t yo_test_print(char *out, int64_t n, const char *format, ...) {
  va_list ap;
  va_start(ap, format);
  int r = vsnprintf(out, (size_t)n, format, ap);
  va_end(ap);
  return r;
}
static int64_t triple(int64_t x) { return 3 * x; }

#ifdef SYSTEM_V
int64_t yo_total(S24 s);
S12 yo_pair(int64_t v);
F2 yo_swap_floats(F2 v);
S12 yo_test_pair(int64_t v) { S12 s = {v + 1, (int32_t)v + 2}; return s; }
#endif

static void operators(int32_t a, int32_t b) {
  int32_t r[31];
  yo_ops_i32(a, b, r);
  uint32_t ua = (uint32_t)a, ub = (uint32_t)b;
  int32_t t;
  uint32_t u;
  int32_t want[31] = {
      (int32_t)(ua + ub), (int32_t)(ua - ub), (int32_t)(ua * ub),
      (int32_t)(ua / ub), a / b, (int32_t)(ua % ub), a % b,
      (int32_t)(ua << ub), (int32_t)(ua >> ub), a >> b,
      a & b, a | b, a ^ b, (int32_t)(0u - ua), ~a,
      a == b, a != b, ua < ub, ua <= ub, ua > ub, ua >= ub,
      a < b, a <= b, a > b, a >= b,
      __builtin_add_overflow(a, b, &t), !__builtin_add_overflow(ua, ub, &u),
      __builtin_sub_overflow(a, b, &t), !__builtin_sub_overflow(ua, ub, &u),
      __builtin_mul_overflow(a, b, &t), !__builtin_mul_overflow(ua, ub, &u)};
  for (int i = 0; i < 31; i++)
    if (r[i] != want[i]) {
      printf("wrong: operator %d of (%d, %d) is %d, not %d\n", i, a, b, r[i], want[i]);
      wrong++;
    }
}
static void floats(double x, double y) {
  double r[20];
  yo_ops_f64(x, y, r);
  double want[20] = {x + y, x - y, x * y, x / y, fmod(x, y), -x,
                     x == y, x != y, x < y, x <= y, x > y, x >= y,
                     (float)x, 0.1f, 0.1, -0.0, 5e-324, 1e-310, INFINITY, 1.7976931348623157e308};
  for (int i = 0; i < 20; i++)
    // The bits, so that -0.0 is not 0.0; every NaN is one.
    if (memcmp(&r[i], &want[i], 8) != 0 && !(r[i] != r[i] && want[i] != want[i])) {
      printf("wrong: float %d of (%g, %g) is %a, not %a\n", i, x, y, r[i], want[i]);
      wrong++;
    }
}

// llvm.trap is SIGILL on x86-64 and SIGTRAP on arm64, and an exception on
// Windows, whose C library has no SIGTRAP. Leaving from the handler dumps no core.
#ifdef _WIN32
static LONG WINAPI trapped(EXCEPTION_POINTERS *what) {
  (void)what;
  _Exit(9);
}
#else
static void trapped(int sig) {
  (void)sig;
  _Exit(9);
}
#endif

int main(int argc, char **argv) {
  (void)argv;
  setvbuf(stdout, NULL, _IONBF, 0);
  if (argc > 1) {  // the trap: yo_classify(99) does not return
#ifdef _WIN32
    // Before the frames are searched: the functions of the program have no unwind tables.
    AddVectoredExceptionHandler(1, trapped);
#else
    signal(SIGILL, trapped);
    signal(SIGTRAP, trapped);
#endif
    printf("returned %d\n", yo_classify(99));
    return 0;
  }
  int64_t data[4] = {1, -2, 30, INT64_MAX};
  EXPECT(yo_sum(data, 3) == 29);
  EXPECT(yo_sum(data, 0) == 0);
  S24 s = yo_make(1000, -100);
  EXPECT(s.a == 1000 && s.b == -100 && s.c == 900);
  EXPECT(yo_classify(7) == 1 && yo_classify(-1) == 2 && yo_classify(8) == 0);
  operators(17, 5);
  operators(-17, 5);
  operators(INT32_MAX, 1);
  operators(INT32_MIN, 3);
  operators(5, 5);
  floats(7.5, 2.0);
  floats(-7.5, 2.0);
  floats(0.0, 0.0);
  floats(NAN, 1.0);
  EXPECT(yo_to_i32(-3.9) == -3 && yo_to_i32(1e300) == INT32_MAX && yo_to_i32(-1e300) == INT32_MIN && yo_to_i32(NAN) == 0);
  EXPECT(yo_to_u32(3.9f) == 3 && yo_to_u32(-1.0f) == 0 && yo_to_u32(1e30f) == UINT32_MAX && yo_to_u32(NAN) == 0);
  EXPECT(yo_from_i64(-9) == -9.0);
  EXPECT(yo_mul_high(UINT64_MAX, UINT64_MAX) == UINT64_MAX - 2);
  char text[3] = "ab";
  EXPECT(yo_next_byte(text) == text + 1 && yo_next_byte(NULL) == NULL);
  EXPECT(yo_less(-300, 2) && !yo_less(2, -300));
  EXPECT(yo_less_address() == yo_less);
  EXPECT(yo_apply(triple, 5) == 45 && yo_test_count == 42);
  char out[32];
  EXPECT(yo_print(out, sizeof out, -12, 0.125) == 11 && strcmp(out, "-12|0.12|%\n") == 0);
#ifdef SYSTEM_V
  EXPECT(yo_total(s) == 1900);
  S12 p = yo_pair(41);
  EXPECT(p.a == -42 && p.b == 43);
  F2 f = yo_swap_floats((F2){1.5f, 2.5f});
  EXPECT(f.x == 2.5f && f.y == 1.5f);
#endif
  finished = 1;
  yo_sum(data, 4);
  printf("wrong: the sum did not panic\n");
  return 1;
}
