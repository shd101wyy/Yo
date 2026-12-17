// The C model of the async generator lowering (plans/backlog/ASYNC_GENERATORS.md §4 and §8's
// gate A; AG-0b). Each workload twice: as the `Stream` a Yo user writes by hand today
// (`hand`: a struct and a `next` that returns a future, which is an `io.async` frame
// { state; captures; Io; one union of the awaited child's frames }) and as the proposed lowering
// (`gen`: ONE struct S { state; abort-walk progress; Io; captures; locals live across a yield or
// an await; one union of the awaited child's frames }, a step function that is a switch on the
// state, and a `next` future that is the 24 bytes { self, io } whose resume stores the Io and calls
// the step), with the drop glue and the AG16 abort walk a compiler would emit. A model written by
// hand, not compiler output: scripts/bench/models/generators.c's shape, with `await` as a second
// suspension kind.
//
// What it models, and what it leaves out:
//   - A suspension returns PENDING from the step, through the next future's resume, to the
//     consumer; the executor (exec_turn, never inlined) completes the one pending operation and the
//     consumer resumes the same future. An operation is an in-place child of the frame (AFA-8):
//     `Op`, started by op_init and polled by reading `done`. Hand and gen pay for it alike.
//   - The consumer is a C loop that holds the `next` future in a stack slot and resumes it until it
//     is READY, which is what `while(true, match(io.await(s.next(io)), ...))` lowers to without the
//     consumer's own suspension (the same in both arms). Await-site fusion is not modelled: each
//     await runs the future's resume, which the C compiler may inline.
//   - Nothing is allocated per item or per generator beyond the workload's own buffer (A5). The
//     counter `allocations` counts every malloc of the program, the buffer included.
//
// Build with -DNOINL to force every `next` future's resume (and the sources' `next`) out of line.
// Run with BENCH_MODE=<workload> BENCH_COUNT=<items>: the workload's setup, then (unless
// BENCH_CONSUME=0) its consumption; it prints the sum, the units (items yielded) and the
// allocations. scripts/bench-async-generator-models.sh counts user-space instructions of the two
// and divides the difference by the units. BENCH_MODE=sizes prints sizeof each struct and frame;
// the A5-abort modes check AG16.
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef NOINL
#define FN static __attribute__((noinline))
#else
#define FN static inline
#endif
#define INL static inline

typedef struct { int tag; int64_t v; } Opt;
#define SOME(x) ((Opt){1, (x)})
#define NONE ((Opt){0, 0})
enum { PENDING = 0, READY = 1 };
enum { S_START = 0, S_YIELD = 1, S_AWAIT = 2, S_DONE = 3, S_ABORTED = 4 };  // a generator's states
typedef struct { void* data; const void* vt; } Io;                          // a fat pointer: 16 bytes
typedef struct { int unused; } Task;                                         // the consumer's task header
static Io g_io = {&g_io, &g_io};
static Task g_task;

static volatile int64_t sink_guard;
static int64_t allocations, frees;
static void* xmalloc(size_t n) { allocations++; return malloc(n); }
static void xfree(void* p) { frees++; free(p); }

// ---------------- the executor and the operations ----------------
// An operation (a timer, a read): a child of the awaiting frame, completed by the executor.
typedef struct { int done; } Op;
typedef struct {                       // Channel(i64): a 64-slot ring a producer task refills
  int64_t buf[64];
  int head, len, closed, parked;
  int64_t produced, total;
} Chan;
static Op* pending_op;
static Chan* g_chan;
static int64_t awaits;                 // suspensions: operations started and parks on the channel
INL void op_init(Op* op, Io io) { (void)io; op->done = 0; pending_op = op; awaits++; }
INL int op_cancel(Op* op) { if (pending_op == op) pending_op = 0; op->done = 2; return 0; }
static __attribute__((noinline)) void exec_turn(void) {  // one turn of the event loop
  if (pending_op) { pending_op->done = 1; pending_op = 0; }
  Chan* c = g_chan;
  if (c && c->parked) {                // the producer task: refill the ring, close it after `total`
    while (c->len < 64 && c->produced < c->total) { c->buf[(c->head + c->len) & 63] = c->produced++; c->len++; }
    if (c->produced == c->total) c->closed = 1;
    c->parked = 0;
  }
}
static __attribute__((noinline, noreturn)) void panic_aborted_next(void) { fprintf(stderr, "panic: `next` on an async generator whose earlier `next` was aborted at an await\n"); abort(); }

// The consumer's await of `s.next(io)`: the future is built in a stack slot (the consumer's await
// slot), resumed until it is READY; every PENDING is one executor turn.
#define NEXT(FRAME_T, INIT, RESUME, SELF, OUT)                                    \
  do {                                                                            \
    FRAME_T fr_;                                                                  \
    INIT(&fr_, (SELF), g_io);                                                     \
    int st_ = RESUME(&fr_, &(OUT), &g_task);                                      \
    while (st_ == PENDING) { exec_turn(); st_ = RESUME(&fr_, &(OUT), &g_task); }  \
  } while (0)
#define DRIVE(FRAME_T, INIT, RESUME, SELF)                                        \
  for (;;) {                                                                      \
    NEXT(FRAME_T, INIT, RESUME, SELF, o);                                         \
    if (!o.tag) break;                                                            \
    sum += o.v & 1023;                                                            \
    units++;                                                                      \
  }

// ---------------- the sources: hand-written Streams both arms read ----------------
// Channel(i64).next: a ready item pops, an empty ring parks the future until the producer refills.
typedef struct { uint32_t state; Chan* ch; Io io; } ChRecv;
INL void chrecv_init(ChRecv* f, Chan* c, Io io) { f->state = 0; f->ch = c; f->io = io; }
FN int chrecv_resume(ChRecv* f, Opt* res, Task* t) {
  (void)t;
  Chan* c = f->ch;
  if (c->len) { int64_t v = c->buf[c->head]; c->head = (c->head + 1) & 63; c->len--; *res = SOME(v); return READY; }
  if (c->closed) { *res = NONE; return READY; }
  c->parked = 1; awaits++; f->state = 1; return PENDING;
}
// A countdown n, n-1, ..., 1: a source that never suspends. next's future is { state; self; io }.
typedef struct { int64_t i; } HCd;
typedef struct { uint32_t state; HCd* self; Io io; } HCdNext;
INL void hcd_next_init(HCdNext* f, HCd* s, Io io) { f->state = 0; f->self = s; f->io = io; }
FN int hcd_next_resume(HCdNext* f, Opt* res, Task* t) {
  (void)t;
  HCd* s = f->self;
  if (s->i > 0) { int64_t v = s->i; s->i--; *res = SOME(v); } else *res = NONE;
  f->state = 1; return READY;
}

// ---------------- A1: countdown (the wrapper's cost: no await at all) ----------------
//   gen:  i := n; while(i > 0, { yield(i); i = i - 1 })        hand: HCd, above
typedef struct { uint32_t fs; int walk; Io io; int64_t n; int64_t i; } GCd;       // capture n; local across a yield: i
typedef struct { GCd* self; Io io; } GCdNext;
INL int gcd_step(GCd* sm, Opt* res, Task* t) {
  (void)t;
  switch (sm->fs) { case S_START: goto s0; case S_YIELD: goto s1; case S_ABORTED: panic_aborted_next(); default: *res = NONE; return READY; }
s0: sm->i = sm->n;
  while (sm->i > 0) { sm->fs = S_YIELD; *res = SOME(sm->i); return READY; s1: sm->i--; }
  sm->fs = S_DONE; *res = NONE; return READY;
}
INL void gcd_next_init(GCdNext* f, GCd* s, Io io) { f->self = s; f->io = io; }
FN int gcd_next_resume(GCdNext* f, Opt* res, Task* t) { f->self->io = f->io; return gcd_step(f->self, res, t); }
INL void gcd_drop(GCd* sm) { switch (sm->fs) { case S_YIELD: break; default: break; } sm->fs = S_DONE; }

// ---------------- A2: map over a channel ----------------
//   gen:  mut(s) := ch; while(true, match(io.await(s.next(io)), .Some(v) => yield(v * 3), .None => break))
typedef struct { Chan* src; } HMap;
typedef struct { uint32_t state; HMap* self; Io io; union { ChRecv r; } slot; } HMapNext;
INL void hmap_next_init(HMapNext* f, HMap* s, Io io) { f->state = 0; f->self = s; f->io = io; }
FN int hmap_next_resume(HMapNext* f, Opt* res, Task* t) {
  switch (f->state) { case 0: goto s0; default: goto s1; }
s0: chrecv_init(&f->slot.r, f->self->src, f->io); f->state = 1;
s1: { Opt o; if (chrecv_resume(&f->slot.r, &o, t) == PENDING) return PENDING;
      *res = o.tag ? SOME(o.v * 3) : NONE; f->state = 2; return READY; }
}
typedef struct { uint32_t fs; int walk; Io io; Chan* ch; Chan* s; union { ChRecv r; } slot; } GMap;
typedef struct { GMap* self; Io io; } GMapNext;
INL int gmap_step(GMap* sm, Opt* res, Task* t) {
  switch (sm->fs) { case S_START: goto s0; case S_YIELD: goto s1; case S_AWAIT: goto s2; case S_ABORTED: panic_aborted_next(); default: *res = NONE; return READY; }
s0: sm->s = sm->ch;
  for (;;) {
    chrecv_init(&sm->slot.r, sm->s, sm->io); sm->fs = S_AWAIT;
  s2: { Opt o; if (chrecv_resume(&sm->slot.r, &o, t) == PENDING) return PENDING;
        if (!o.tag) break;
        sm->fs = S_YIELD; *res = SOME(o.v * 3); return READY; }
  s1:;
  }
  sm->fs = S_DONE; *res = NONE; return READY;
}
INL void gmap_next_init(GMapNext* f, GMap* s, Io io) { f->self = s; f->io = io; }
FN int gmap_next_resume(GMapNext* f, Opt* res, Task* t) { f->self->io = f->io; return gmap_step(f->self, res, t); }
INL void gmap_drop(GMap* sm) { switch (sm->fs) { case S_START: case S_YIELD: break; default: break; } sm->fs = S_DONE; }

// ---------------- A3: a filter loop over a stream ----------------
//   gen:  mut(s) := src; while(true, match(io.await(s.next(io)), .Some(v) => cond((v & 1) == 1 => yield(v)), .None => break))
typedef struct { HCd src; } HFilt;
typedef struct { uint32_t state; HFilt* self; Io io; union { HCdNext n; } slot; } HFiltNext;
INL void hfilt_next_init(HFiltNext* f, HFilt* s, Io io) { f->state = 0; f->self = s; f->io = io; }
FN int hfilt_next_resume(HFiltNext* f, Opt* res, Task* t) {
  switch (f->state) { case 0: goto s0; default: goto s1; }
s0:
  for (;;) {
    hcd_next_init(&f->slot.n, &f->self->src, f->io); f->state = 1;
  s1: { Opt o; if (hcd_next_resume(&f->slot.n, &o, t) == PENDING) return PENDING;
        if (!o.tag) { *res = NONE; f->state = 2; return READY; }
        if (o.v & 1) { *res = o; f->state = 2; return READY; } }
  }
}
typedef struct { uint32_t fs; int walk; Io io; HCd src; HCd s; union { HCdNext n; } slot; } GFilt;   // the capture, and the local it moves into
typedef struct { GFilt* self; Io io; } GFiltNext;
INL int gfilt_step(GFilt* sm, Opt* res, Task* t) {
  switch (sm->fs) { case S_START: goto s0; case S_YIELD: goto s1; case S_AWAIT: goto s2; case S_ABORTED: panic_aborted_next(); default: *res = NONE; return READY; }
s0: sm->s = sm->src;
  for (;;) {
    hcd_next_init(&sm->slot.n, &sm->s, sm->io); sm->fs = S_AWAIT;
  s2: { Opt o; if (hcd_next_resume(&sm->slot.n, &o, t) == PENDING) return PENDING;
        if (!o.tag) break;
        if (o.v & 1) { sm->fs = S_YIELD; *res = o; return READY; } }
  s1:;
  }
  sm->fs = S_DONE; *res = NONE; return READY;
}
INL void gfilt_next_init(GFiltNext* f, GFilt* s, Io io) { f->self = s; f->io = io; }
FN int gfilt_next_resume(GFiltNext* f, Opt* res, Task* t) { f->self->io = f->io; return gfilt_step(f->self, res, t); }
INL void gfilt_drop(GFilt* sm) { switch (sm->fs) { case S_START: case S_YIELD: break; default: break; } sm->fs = S_DONE; }

// ---------------- A4: one await per 64 items ----------------
//   gen:  i := 0; while(i < n, { cond((i % 64) == 0 => io.await(tick(io))); yield(i); i = i + 1 })
typedef struct { int64_t i, n; } HTick;
typedef struct { uint32_t state; HTick* self; Io io; union { Op op; } slot; } HTickNext;
INL void htick_next_init(HTickNext* f, HTick* s, Io io) { f->state = 0; f->self = s; f->io = io; }
FN int htick_next_resume(HTickNext* f, Opt* res, Task* t) {
  (void)t;
  HTick* s = f->self;
  switch (f->state) { case 0: goto s0; default: goto s1; }
s0: if (s->i >= s->n) { *res = NONE; f->state = 2; return READY; }
  if ((s->i & 63) == 0) { op_init(&f->slot.op, f->io); f->state = 1; s1: if (!f->slot.op.done) return PENDING; }
  { int64_t v = s->i; s->i++; *res = SOME(v); f->state = 2; return READY; }
}
typedef struct { uint32_t fs; int walk; Io io; int64_t n; int64_t i; union { Op op; } slot; } GTick;
typedef struct { GTick* self; Io io; } GTickNext;
INL int gtick_step(GTick* sm, Opt* res, Task* t) {
  (void)t;
  switch (sm->fs) { case S_START: goto s0; case S_YIELD: goto s1; case S_AWAIT: goto s2; case S_ABORTED: panic_aborted_next(); default: *res = NONE; return READY; }
s0: sm->i = 0;
  while (sm->i < sm->n) {
    if ((sm->i & 63) == 0) { op_init(&sm->slot.op, sm->io); sm->fs = S_AWAIT; s2: if (!sm->slot.op.done) return PENDING; }
    sm->fs = S_YIELD; *res = SOME(sm->i); return READY;
  s1: sm->i++;
  }
  sm->fs = S_DONE; *res = NONE; return READY;
}
INL void gtick_next_init(GTickNext* f, GTick* s, Io io) { f->self = s; f->io = io; }
FN int gtick_next_resume(GTickNext* f, Opt* res, Task* t) { f->self->io = f->io; return gtick_step(f->self, res, t); }
INL void gtick_drop(GTick* sm) { switch (sm->fs) { case S_YIELD: break; default: break; } sm->fs = S_DONE; }

// ---------------- A5: an owned buffer across an await and a yield ----------------
//   gen:  buf := Buffer.new(k); i := 0; while(i < n, { cond((i % 64) == 0 => io.await(tick(io)));
//           buf(i % k) = i; yield(buf((i + 1) % k)); i = i + 1 })           (Drop: free the buffer)
typedef struct { int64_t n, k, i; int64_t* buf; } HOwn;
typedef struct { uint32_t state; HOwn* self; Io io; union { Op op; } slot; } HOwnNext;
INL void hown_next_init(HOwnNext* f, HOwn* s, Io io) { f->state = 0; f->self = s; f->io = io; }
FN int hown_next_resume(HOwnNext* f, Opt* res, Task* t) {
  (void)t;
  HOwn* s = f->self;
  switch (f->state) { case 0: goto s0; default: goto s1; }
s0: if (s->i >= s->n) { *res = NONE; f->state = 2; return READY; }
  if ((s->i & 63) == 0) { op_init(&f->slot.op, f->io); f->state = 1; s1: if (!f->slot.op.done) return PENDING; }
  s->buf[s->i % s->k] = s->i;
  { int64_t v = s->buf[(s->i + 1) % s->k]; s->i++; *res = SOME(v); f->state = 2; return READY; }
}
INL void hown_drop(HOwn* s) { if (s->buf) xfree(s->buf); s->buf = 0; }
typedef struct { uint32_t fs; int walk; Io io; int64_t n, k; int64_t i; int64_t* buf; union { Op op; } slot; } GOwn;
typedef struct { GOwn* self; Io io; } GOwnNext;
INL int gown_step(GOwn* sm, Opt* res, Task* t) {
  (void)t;
  switch (sm->fs) { case S_START: goto s0; case S_YIELD: goto s1; case S_AWAIT: goto s2; case S_ABORTED: panic_aborted_next(); default: *res = NONE; return READY; }
s0: sm->buf = xmalloc(sizeof(int64_t) * (size_t)sm->k); memset(sm->buf, 0, sizeof(int64_t) * (size_t)sm->k);
  for (sm->i = 0; sm->i < sm->n; sm->i++) {
    if ((sm->i & 63) == 0) { op_init(&sm->slot.op, sm->io); sm->fs = S_AWAIT; s2: if (!sm->slot.op.done) return PENDING; }
    sm->buf[sm->i % sm->k] = sm->i;
    sm->fs = S_YIELD; *res = SOME(sm->buf[(sm->i + 1) % sm->k]); return READY;
  s1:;
  }
  xfree(sm->buf); sm->buf = 0; sm->fs = S_DONE; *res = NONE; return READY;
}
INL void gown_next_init(GOwnNext* f, GOwn* s, Io io) { f->self = s; f->io = io; }
FN int gown_next_resume(GOwnNext* f, Opt* res, Task* t) { f->self->io = f->io; return gown_step(f->self, res, t); }
// AG9: the generator's Drop, at a yield state, before the first next and after the end; never at an await state.
INL void gown_drop(GOwn* sm) { switch (sm->fs) { case S_YIELD: xfree(sm->buf); sm->buf = 0; break; default: break; } if (sm->fs != S_ABORTED) sm->fs = S_DONE; }
// AG16: the abort walk, entered from the started next future's walk through f->self while the
// body is at an await: cancel the child operation, drop every initialised slot newest first, and
// end in the aborted state (a later next panics). A walk at any other state is a straight drop.
INL void gown_abort_walk(GOwn* sm) {
  switch (sm->fs) { case S_AWAIT: op_cancel(&sm->slot.op); xfree(sm->buf); sm->buf = 0; break; default: break; }
  sm->fs = S_ABORTED;
}

// ---------------- the harness ----------------
static int64_t env_int(const char* name, int64_t dflt) { const char* s = getenv(name); return s ? atoll(s) : dflt; }
static int is(const char* mode, const char* want) { return strcmp(mode, want) == 0; }
static void chan_init(Chan* c, int64_t total) { memset(c, 0, sizeof *c); c->total = total; g_chan = c; }

int main(void) {
  const char* mode = getenv("BENCH_MODE");
  if (!mode) { fprintf(stderr, "set BENCH_MODE (see scripts/bench-async-generator-models.sh)\n"); return 2; }
  if (is(mode, "sizes")) {
    // hand struct, hand next-future frame, S, next future; AG-1's bound: S <= hand + frame + 32
#define SZ(tag, label, H, HN, G, GN) printf("%s %s hand %zu frame %zu gen %zu next %zu bound %zu\n", tag, label, sizeof(H), sizeof(HN), sizeof(G), sizeof(GN), sizeof(H) + sizeof(HN) + 32)
    SZ("A1", "countdown", HCd, HCdNext, GCd, GCdNext);
    SZ("A2", "map-channel", HMap, HMapNext, GMap, GMapNext);
    SZ("A3", "filter", HFilt, HFiltNext, GFilt, GFiltNext);
    SZ("A4", "tick-64", HTick, HTickNext, GTick, GTickNext);
    SZ("A5", "owned-buffer", HOwn, HOwnNext, GOwn, GOwnNext);
    return 0;
  }
  const int64_t count = env_int("BENCH_COUNT", 0);
  const int consume = env_int("BENCH_CONSUME", 1) != 0;
  int64_t sum = 0, units = 0;
  Opt o;
  Chan chan;
  if (strncmp(mode, "A2", 2) == 0) chan_init(&chan, count);
  // The hand arm's buffer is made by its constructor, the generator's by its first next: both are
  // counted in `allocations`, which starts at the process's first malloc.
  HOwn hown = {count, 64, 0, 0};
  if (is(mode, "A5-hand") || is(mode, "A5-abort-hand")) { hown.buf = xmalloc(sizeof(int64_t) * 64); memset(hown.buf, 0, sizeof(int64_t) * 64); }
  if (consume) {
    if (is(mode, "A1-hand")) { HCd s = {count}; DRIVE(HCdNext, hcd_next_init, hcd_next_resume, &s) }
    else if (is(mode, "A1-gen")) { GCd f; memset(&f, 0, sizeof f); f.n = count; DRIVE(GCdNext, gcd_next_init, gcd_next_resume, &f) gcd_drop(&f); }
    else if (is(mode, "A2-hand")) { HMap s = {&chan}; DRIVE(HMapNext, hmap_next_init, hmap_next_resume, &s) }
    else if (is(mode, "A2-gen")) { GMap f; memset(&f, 0, sizeof f); f.ch = &chan; DRIVE(GMapNext, gmap_next_init, gmap_next_resume, &f) gmap_drop(&f); }
    else if (is(mode, "A3-hand")) { HFilt s = {{2 * count}}; DRIVE(HFiltNext, hfilt_next_init, hfilt_next_resume, &s) }
    else if (is(mode, "A3-gen")) { GFilt f; memset(&f, 0, sizeof f); f.src.i = 2 * count; DRIVE(GFiltNext, gfilt_next_init, gfilt_next_resume, &f) gfilt_drop(&f); }
    else if (is(mode, "A4-hand")) { HTick s = {0, count}; DRIVE(HTickNext, htick_next_init, htick_next_resume, &s) }
    else if (is(mode, "A4-gen")) { GTick f; memset(&f, 0, sizeof f); f.n = count; DRIVE(GTickNext, gtick_next_init, gtick_next_resume, &f) gtick_drop(&f); }
    else if (is(mode, "A5-hand")) { DRIVE(HOwnNext, hown_next_init, hown_next_resume, &hown) hown_drop(&hown); }
    else if (is(mode, "A5-gen")) { GOwn f; memset(&f, 0, sizeof f); f.n = count; f.k = 64; DRIVE(GOwnNext, gown_next_init, gown_next_resume, &f) gown_drop(&f); }
    // AG16 (§2): the consumer's `next` is aborted while the body is at an await (the third
    // suspension, as a `timeout` that fires would). The generator ends in the aborted state with its
    // buffer freed; the hand-written stream survives and its next item is the one the abort cut.
    else if (is(mode, "A5-abort") || is(mode, "A5-abort-trap")) {
      GOwn f; memset(&f, 0, sizeof f); f.n = count; f.k = 64;
      int pend = 0;
      for (;;) {
        GOwnNext fr; gown_next_init(&fr, &f, g_io);
        int st = gown_next_resume(&fr, &o, &g_task);
        while (st == PENDING) {
          if (++pend == 3) { gown_abort_walk(&f); goto aborted; }
          exec_turn(); st = gown_next_resume(&fr, &o, &g_task);
        }
        if (!o.tag) break;
        sum += o.v & 1023; units++;
      }
    aborted:
      printf("%s state %d (aborted is %d) buffer %s live allocations %lld after %lld items\n", mode, f.fs, S_ABORTED,
             f.buf ? "kept" : "freed", (long long)(allocations - frees), (long long)units);
      fflush(stdout);
      if (is(mode, "A5-abort-trap")) { GOwnNext fr; gown_next_init(&fr, &f, g_io); (void)gown_next_resume(&fr, &o, &g_task); }
      gown_drop(&f);   // dropping an aborted generator drops nothing
      printf("after the drop: live allocations %lld\n", (long long)(allocations - frees));
      return (allocations - frees) == 0 && f.fs == S_ABORTED ? 0 : 1;
    }
    else if (is(mode, "A5-abort-hand")) {
      int pend = 0, aborted_once = 0;
      for (;;) {
        HOwnNext fr; hown_next_init(&fr, &hown, g_io);
        int st = hown_next_resume(&fr, &o, &g_task);
        while (st == PENDING) {
          if (++pend == 3 && !aborted_once) { op_cancel(&fr.slot.op); aborted_once = 1; break; }   // the frame is dropped; the stream is not
          exec_turn(); st = hown_next_resume(&fr, &o, &g_task);
        }
        if (st == PENDING) continue;   // a new next future, the same stream
        if (!o.tag) break;
        sum += o.v & 1023; units++;
      }
      hown_drop(&hown);
      printf("A5-abort-hand survived: %lld items, sum %lld, live allocations %lld\n", (long long)units, (long long)sum, (long long)(allocations - frees));
      return 0;
    }
    else { fprintf(stderr, "unknown BENCH_MODE %s\n", mode); return 2; }
  }
  sink_guard = sum;
  printf("%s %lld units %lld sum %lld awaits %lld allocations %lld\n", mode, (long long)count, (long long)units, (long long)sum, (long long)awaits, (long long)allocations);
  return 0;
}
