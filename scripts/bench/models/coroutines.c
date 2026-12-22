// The C model of the coroutine lowering (plans/reference/COROUTINES.md §5; C-0b). A model
// written by hand, not compiler output: VERDICTS-98 §4.1's m3_coro.c, moved here by C-0b
// so that its table is a benchmark.
//
// Workload P (a push parser): a stream of frames, each a 2-byte little-endian length L and
// L payload bytes, fed in chunks of BENCH_CHUNK bytes. The decoder adds every payload byte
// into a sum and reports each frame to a sink the caller lends for one step.
//   hw - the hand-written state machine: a state tag, fields, a switch per byte run
//   co - the `coro` lowering: one struct, one resume function; the chunk and the sink are
//        this resume's C parameters (no slot in the frame), one label per `yield`
//   gq - what a generator-only language needs for the same job: the consumer copies each
//        chunk into a shared byte queue, the generator pulls from it and yields NeedMore or
//        Frame(sum)
// Workload M (per-resume overhead): a running mean, resume(x) -> Yielded(mean).
//   hw - a struct and a step function; co - the `coro` lowering
//
// Run with BENCH_MODE=P-hw|P-co|P-gq|M-hw|M-co and BENCH_COUNT (stream bytes for P, steps
// for M): the setup (the stream), then, unless BENCH_CONSUME=0, the consumption. It prints
// the units consumed and the allocations the consumption made.
// scripts/bench-generator-models.sh counts user-space instructions of the two runs and
// divides the difference by the units. BENCH_MODE=sizes prints the frame sizes.
// Build with -DNOINL to force each step out of line.
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef NOINL
#define STEP __attribute__((noinline)) static
#else
#define STEP static inline
#endif
static int64_t allocations;
static volatile uint64_t sink_guard;

typedef struct { uint64_t total; uint64_t frames; } sink_t;

// ---------------------------------------------------------------- hw: hand-written
typedef struct { uint32_t st; uint32_t need; uint32_t b0; uint64_t sum; } hw_t;
STEP void hw_feed(hw_t* s, const uint8_t* p, size_t n, sink_t* out) {
  size_t i = 0;
  while (i < n) {
    switch (s->st) {
      case 0: s->b0 = p[i++]; s->st = 1; break;
      case 1:
        s->need = s->b0 | ((uint32_t)p[i++] << 8);
        s->sum = 0;
        if (s->need == 0) { out->frames++; s->st = 0; } else { s->st = 2; }
        break;
      default: {
        size_t take = n - i; if (take > s->need) take = s->need;
        uint64_t sum = s->sum;
        for (size_t j = 0; j < take; j++) sum += p[i + j];
        s->sum = sum; i += take; s->need -= (uint32_t)take;
        if (s->need == 0) { out->total += s->sum; out->frames++; s->st = 0; }
      }
    }
  }
}

// ---------------------------------------------------------------- co: the coro lowering
// The Yo body this models (VERDICTS-98 §3.2):
//   coro((first : Feed) => {            // Feed :: struct(input : &[u8], out : &mut Sink)
//     mut(feed) := first; mut(i) := usize(0);
//     while(true, {
//       while(i == feed.input.len(), { feed = yield(()); i = usize(0); });
//       b0 := u32(feed.input(i)); i = (i + usize(1));
//       while(i == feed.input.len(), { feed = yield(()); i = usize(0); });
//       mut(need) := (b0 | (u32(feed.input(i)) << u32(8))); i = (i + usize(1));
//       mut(sum) := u64(0);
//       while(need > u32(0), {
//         while(i == feed.input.len(), { feed = yield(()); i = usize(0); });
//         ... take a run of bytes ...
//       });
//       feed.out.total = (feed.out.total + sum); feed.out.frames = (feed.out.frames + u64(1));
//     });
//   })
// Live across a yield: b0, need, sum. NOT live across one: feed (reassigned from the yield's
// value before any use) and i (reset). So the frame has no field for the argument.
typedef struct { uint32_t state; uint32_t need; uint32_t b0; uint64_t sum; } co_t;
enum { CO_YIELDED = 0, CO_COMPLETE = 1 };
STEP int co_resume(co_t* c, const uint8_t* p, size_t n, sink_t* out) {
  size_t i = 0;
  switch (c->state) {
    case 0: goto start;
    case 1: goto yield_1;
    case 2: goto yield_2;
    case 3: goto yield_3;
    default: abort();                       /* resumed after completion */
  }
start:
  for (;;) {
    while (i == n) { c->state = 1; return CO_YIELDED; yield_1: i = 0; }
    c->b0 = p[i++];
    while (i == n) { c->state = 2; return CO_YIELDED; yield_2: i = 0; }
    c->need = c->b0 | ((uint32_t)p[i++] << 8);
    c->sum = 0;
    while (c->need > 0) {
      while (i == n) { c->state = 3; return CO_YIELDED; yield_3: i = 0; }
      size_t take = n - i; if (take > c->need) take = c->need;
      uint64_t sum = c->sum;
      for (size_t j = 0; j < take; j++) sum += p[i + j];
      c->sum = sum; i += take; c->need -= (uint32_t)take;
    }
    out->total += c->sum; out->frames++;
  }
}

// ---------------------------------------------------------------- gq: generator + shared queue
typedef struct { uint8_t* buf; size_t head; size_t tail; size_t cap; } queue_t;
static void q_push(queue_t* q, const uint8_t* p, size_t n) {
  if (q->head == q->tail) { q->head = q->tail = 0; }
  if (q->tail + n > q->cap) {
    size_t live = q->tail - q->head;
    memmove(q->buf, q->buf + q->head, live);
    q->head = 0; q->tail = live;
    if (q->tail + n > q->cap) { q->cap = (q->tail + n) * 2; q->buf = realloc(q->buf, q->cap); allocations++; }
  }
  memcpy(q->buf + q->tail, p, n); q->tail += n;
}
typedef struct { uint32_t state; uint32_t need; uint32_t b0; uint64_t sum; queue_t* q; } gq_t;
typedef struct { int tag; uint64_t sum; } gq_item;   /* 0 = None, 1 = NeedMore, 2 = Frame(sum) */
STEP gq_item gq_next(gq_t* g) {
  queue_t* q = g->q;
  switch (g->state) {
    case 0: goto start;
    case 1: goto yield_1;
    case 2: goto yield_2;
    case 3: goto yield_3;
    case 4: goto yield_4;
    default: return (gq_item){ 0, 0 };
  }
start:
  for (;;) {
    while (q->head == q->tail) { g->state = 1; return (gq_item){ 1, 0 }; yield_1:; }
    g->b0 = q->buf[q->head++];
    while (q->head == q->tail) { g->state = 2; return (gq_item){ 1, 0 }; yield_2:; }
    g->need = g->b0 | ((uint32_t)q->buf[q->head++] << 8);
    g->sum = 0;
    while (g->need > 0) {
      while (q->head == q->tail) { g->state = 3; return (gq_item){ 1, 0 }; yield_3:; }
      size_t take = q->tail - q->head; if (take > g->need) take = g->need;
      uint64_t sum = g->sum;
      for (size_t j = 0; j < take; j++) sum += q->buf[q->head + j];
      g->sum = sum; q->head += take; g->need -= (uint32_t)take;
    }
    g->state = 4; return (gq_item){ 2, g->sum }; yield_4:;
  }
}

// ---------------------------------------------------------------- M: running mean
typedef struct { int64_t sum; int64_t n; } hwm_t;
STEP int64_t hwm_step(hwm_t* s, int64_t x) { s->sum += x; s->n += 1; return s->sum / s->n; }
typedef struct { uint32_t state; int64_t sum; int64_t n; } com_t;
typedef struct { int tag; int64_t v; } com_state;
STEP com_state com_resume(com_t* c, int64_t arg) {
  switch (c->state) { case 0: goto start; case 1: goto yield_1; default: abort(); }
start:
  c->sum = arg; c->n = 1;
  for (;;) {
    c->state = 1; return (com_state){ CO_YIELDED, c->sum / c->n };
yield_1:;
    int64_t x = arg;                         /* the value of yield(...) is this resume's argument */
    c->sum += x; c->n += 1;
  }
}

// ---------------------------------------------------------------- harness
static uint8_t* make_stream(size_t want, size_t* out_n, uint64_t* total, uint64_t* frames) {
  uint8_t* s = malloc(want + 70000); size_t n = 0; uint64_t x = 88172645463325252ull; *total = 0; *frames = 0;
  while (n < want) {
    x ^= x << 13; x ^= x >> 7; x ^= x << 17;
    uint32_t len = (uint32_t)(x % 600);
    s[n++] = (uint8_t)(len & 255); s[n++] = (uint8_t)(len >> 8);
    for (uint32_t j = 0; j < len; j++) { uint8_t b = (uint8_t)((x >> (j % 56)) + j); s[n++] = b; *total += b; }
    (*frames)++;
  }
  *out_n = n; return s;
}
static int64_t env_int(const char* name, int64_t dflt) { const char* s = getenv(name); return s ? atoll(s) : dflt; }
static int is(const char* mode, const char* want) { return strcmp(mode, want) == 0; }

int main(void) {
  const char* mode = getenv("BENCH_MODE");
  if (!mode) { fprintf(stderr, "set BENCH_MODE (see scripts/bench-generator-models.sh)\n"); return 2; }
  if (is(mode, "sizes")) {
    printf("P decoder    hw %zu co %zu gq %zu (+ the heap queue)\n", sizeof(hw_t), sizeof(co_t), sizeof(gq_t));
    printf("M mean       hw %zu co %zu\n", sizeof(hwm_t), sizeof(com_t));
    return 0;
  }
  const int64_t count = env_int("BENCH_COUNT", 0);
  const size_t k = (size_t)env_int("BENCH_CHUNK", 4096);
  const int consume = env_int("BENCH_CONSUME", 1) != 0;
  if (mode[0] == 'P') {
    size_t n = 0; uint64_t want_total = 0, want_frames = 0;
    uint8_t* s = count > 0 ? make_stream((size_t)count, &n, &want_total, &want_frames) : malloc(1);
    int64_t before = allocations;
    sink_t out = { 0, 0 };
    if (consume) {
      if (is(mode, "P-hw")) { hw_t h = { 0 }; for (size_t i = 0; i < n; i += k) hw_feed(&h, s + i, (n - i < k) ? n - i : k, &out); }
      else if (is(mode, "P-co")) { co_t h = { 0 }; for (size_t i = 0; i < n; i += k) (void)co_resume(&h, s + i, (n - i < k) ? n - i : k, &out); }
      else if (is(mode, "P-gq")) {
        queue_t q = { malloc(1 << 12), 0, 0, 1 << 12 }; allocations++; gq_t g = { 0, 0, 0, 0, &q };
        for (size_t i = 0; i < n; i += k) {
          q_push(&q, s + i, (n - i < k) ? n - i : k);
          for (;;) { gq_item it = gq_next(&g); if (it.tag != 2) break; out.total += it.sum; out.frames++; }
        }
        free(q.buf);
      } else { fprintf(stderr, "unknown BENCH_MODE %s\n", mode); return 2; }
      if (out.total != want_total || out.frames != want_frames) { fprintf(stderr, "MISMATCH %s k=%zu\n", mode, k); return 1; }
    }
    sink_guard = out.total;
    printf("%s units %zu chunk %zu frames %llu allocations %lld\n", mode, n, k, (unsigned long long)out.frames, (long long)(allocations - before));
    free(s);
    return 0;
  }
  int64_t acc = 0;
  if (consume) {
    if (is(mode, "M-hw")) { hwm_t h = { 0, 0 }; for (int64_t i = 1; i <= count; i++) acc += hwm_step(&h, i ^ (acc & 7)); }
    else if (is(mode, "M-co")) { com_t h = { 0 }; for (int64_t i = 1; i <= count; i++) acc += com_resume(&h, i ^ (acc & 7)).v; }
    else { fprintf(stderr, "unknown BENCH_MODE %s\n", mode); return 2; }
  }
  sink_guard = (uint64_t)acc;
  printf("%s units %lld sum %lld allocations 0\n", mode, (long long)count, (long long)acc);
  return 0;
}
