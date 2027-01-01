/* Fixture for tests/c-include-yo-types.test.yo: objects, macros and fields
 * whose C type or spelling is not the one the test declares them with. It lies
 * beside the test because the generated C is written there. */
#ifndef YO_TEST_C_INCLUDE_YO_TYPES_H
#define YO_TEST_C_INCLUDE_YO_TYPES_H

#define yo_ct_total 200 - 1
#define yo_ct_count 100000
#define yo_ct_choice yo_ct_mode ? 3 : 4
#define yo_ct_half 1
#define yo_ct_second 1 + 1
static int yo_ct_mode = 2;
static unsigned yo_ct_flags = 7;
static signed char yo_ct_minus = -1;
static unsigned char yo_ct_byte = 200;
static volatile int yo_ct_seen = 3;
static _Atomic unsigned yo_ct_shared = 7;
enum { yo_ct_cold = 1, yo_ct_hot = 300 };

typedef struct YoCtInner {
  unsigned char deep;
} YoCtInner;
typedef struct YoCtState {
  int on;
  unsigned char level;
  unsigned bits;
  float scale;
  const char *name;
  int (*next)(int);
  YoCtInner inner;
} YoCtState;

static int yo_ct_step(int n) { return n + 1; }
static YoCtState yo_ct_states[2] = {
    {0, 1, 1, 0.5f, "zero", 0, {1}},
    {2, 200, 4000000000u, 0.5f, "one", yo_ct_step, {255}},
};
#define yo_ct_current yo_ct_states[1]
#define yo_ct_chosen yo_ct_states + 1
static const char *yo_ct_text = "abc";
static const char yo_ct_letters[] = "bcd";
static int (*yo_ct_next)(int) = yo_ct_step;

static inline YoCtState yo_ct_state(void) { return yo_ct_states[1]; }
#define yo_ct_sum(a, b) a + b
#define yo_ct_widen(a) a

#endif
