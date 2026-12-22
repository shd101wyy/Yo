// The C model of the generator lowering (plans/reference/GENERATORS.md §6 and §9.2; G-0c).
// Each workload twice: as the Iterator a Yo user writes by hand today (`hand`) and as the
// proposed lowering (`gen`: a struct { state; captures; locals live across a yield; embedded
// children } and a next() that is a switch on the state), with the drop glue a compiler
// emits at the end of the generator's scope. A model written by hand, not compiler output:
// VERDICTS-97 §5.3's m2_gen.c, moved here by G-0c and extended with the drops.
//
// Build with -DNOINL to force every next() out of line (an opaque call: a Dyn(Iterator) or a
// next() in another unit). Run with BENCH_MODE=<workload> BENCH_COUNT=<items>: the
// workload's setup, then (unless BENCH_CONSUME=0) its consumption; it prints the sum and the
// allocations the consumption made. scripts/bench-generator-models.sh counts user-space
// instructions of the two and divides the difference by the items. BENCH_MODE=sizes prints
// sizeof each hand-written iterator and each frame.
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
typedef struct { int tag; int64_t v; } Opt;
#define SOME(x) ((Opt){1, (x)})
#define NONE ((Opt){0, 0})
static volatile int64_t sink_guard;
static int64_t allocations;
static void* xmalloc(size_t n) { allocations++; return malloc(n); }
static void xfree(void* p) { free(p); }

// ---------------- W1: count 0..n ----------------
typedef struct { int64_t i, n; } HCount;
FN Opt hcount_next(HCount* s) { if (s->i < s->n) { int64_t v = s->i; s->i++; return SOME(v); } return NONE; }

typedef struct { int state; int64_t n; int64_t i; } GCount;        // captures: n; local across yield: i
FN Opt gcount_next(GCount* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0: f->i = 0;
  while (f->i < f->n) { f->state = 1; return SOME(f->i); s1: f->i++; }
  f->state = 2; return NONE;
}

// ---------------- W2: filter(odd) then map(*3) over count ----------------
typedef struct { HCount in; } HFilt;
FN Opt hfilt_next(HFilt* s) { for (;;) { Opt o = hcount_next(&s->in); if (!o.tag) return NONE; if (o.v & 1) return o; } }
typedef struct { HFilt in; } HMap;
FN Opt hmap_next(HMap* s) { Opt o = hfilt_next(&s->in); if (!o.tag) return NONE; return SOME(o.v * 3); }

// gen: filter is `for(src, x => cond(odd(x) => yield(x)))`, map is `for(src, x => yield(x * 3))`
typedef struct { int state; GCount src; } GFilt;                   // the for's hidden iterator is a frame field
FN Opt gfilt_next(GFilt* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0:
  for (;;) { Opt o = gcount_next(&f->src); if (!o.tag) break; if (o.v & 1) { f->state = 1; return o; } s1:; }
  f->state = 2; return NONE;
}
typedef struct { int state; GFilt src; } GMap;
FN Opt gmap_next(GMap* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0:
  for (;;) { Opt o = gfilt_next(&f->src); if (!o.tag) break; f->state = 1; return SOME(o.v * 3); s1:; }
  f->state = 2; return NONE;
}

// ---------------- W3: flatten rows x cols (two nested loops, one yield) ----------------
typedef struct { const int64_t* data; int64_t rows, cols, r, c; } HFlat;
FN Opt hflat_next(HFlat* s) {
  for (;;) {
    if (s->r >= s->rows) return NONE;
    if (s->c < s->cols) { int64_t v = s->data[s->r * s->cols + s->c]; s->c++; return SOME(v); }
    s->r++; s->c = 0;
  }
}
typedef struct { int state; const int64_t* data; int64_t rows, cols; int64_t r, c; } GFlat;
FN Opt gflat_next(GFlat* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0:
  for (f->r = 0; f->r < f->rows; f->r++) {
    for (f->c = 0; f->c < f->cols; f->c++) { f->state = 1; return SOME(f->data[f->r * f->cols + f->c]); s1:; }
  }
  f->state = 2; return NONE;
}

// ---------------- W4: words of a byte buffer (a 3-state scanner): yields each word's length ----------------
typedef struct { const char* p; const char* end; } HWords;
FN Opt hwords_next(HWords* s) {
  while (s->p < s->end && *s->p == ' ') s->p++;
  if (s->p >= s->end) return NONE;
  const char* b = s->p;
  while (s->p < s->end && *s->p != ' ') s->p++;
  return SOME((int64_t)(s->p - b));
}
// `b` is not live across the yield, so it is a C local, not a field (GENERATORS.md §6;
// VERDICTS-97's model kept it in the frame).
typedef struct { int state; const char* p; const char* end; } GWords;
FN Opt gwords_next(GWords* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0:
  for (;;) {
    while (f->p < f->end && *f->p == ' ') f->p++;
    if (f->p >= f->end) break;
    const char* b = f->p;
    while (f->p < f->end && *f->p != ' ') f->p++;
    f->state = 1; return SOME((int64_t)(f->p - b));
  s1:;
  }
  f->state = 2; return NONE;
}

// ---------------- W5: in-order walk of a binary tree ----------------
typedef struct Node { struct Node *l, *r; int64_t v; } Node;
// A tree of exactly `hi - lo` nodes, in-order values lo..hi-1.
static Node* build_range(int64_t lo, int64_t hi) { if (lo >= hi) return 0; int64_t mid = lo + (hi - lo) / 2; Node* n = xmalloc(sizeof *n); n->l = build_range(lo, mid); n->v = mid; n->r = build_range(mid + 1, hi); return n; }
static Node* build(int depth, int64_t* next) { if (depth == 0) return 0; Node* n = xmalloc(sizeof *n); n->l = build(depth - 1, next); n->v = (*next)++; n->r = build(depth - 1, next); return n; }
// hand: explicit stack
typedef struct { Node* stack[64]; int top; } HTree;  /* depth <= 64: build_range is balanced */
static inline void htree_push_left(HTree* s, Node* n) { while (n) { s->stack[s->top++] = n; n = n->l; } }
FN Opt htree_next(HTree* s) { if (!s->top) return NONE; Node* n = s->stack[--s->top]; htree_push_left(s, n->r); return SOME(n->v); }
// gen-a: ONE generator that keeps the explicit stack as a local (no recursion):
//   stack := ...; cur := root;
//   while(cur != null || !stack.is_empty(), { while(cur != null, { push(cur); cur = cur.l }); n := pop(); yield(n.v); cur = n.r })
typedef struct { int state; Node* root; Node* stack[64]; int top; Node* cur; Node* n; } GTreeA;
FN Opt gtreea_next(GTreeA* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0: f->top = 0; f->cur = f->root;
  while (f->cur || f->top) {
    while (f->cur) { f->stack[f->top++] = f->cur; f->cur = f->cur->l; }
    f->n = f->stack[--f->top];
    f->state = 1; return SOME(f->n->v);
  s1: f->cur = f->n->r;
  }
  f->state = 2; return NONE;
}
// gen-b: the recursive generator, each recursive call boxed (a frame cannot contain itself):
//   walk(n) = gen { if n == null return; for(Box.new(walk(n.l)), v => yield(v)); yield(n.v); for(Box.new(walk(n.r)), v => yield(v)) }
typedef struct GTreeB { int state; Node* n; struct GTreeB* child; } GTreeB;
static GTreeB* poolb;
static inline GTreeB* gtb_new(Node* n) { allocations++; GTreeB* f = poolb; if (f) poolb = f->child; else f = malloc(sizeof *f); f->state = 0; f->n = n; f->child = 0; return f; }
static inline void gtb_free(GTreeB* f) { f->child = poolb; poolb = f; }
static __attribute__((noinline)) Opt gtreeb_next(GTreeB* f) {
  Opt o;
  switch (f->state) { case 0: goto s0; case 1: goto s1; case 2: goto s2; case 3: goto s3; default: return NONE; }
s0: if (!f->n) { f->state = 4; return NONE; }
  f->child = gtb_new(f->n->l);
s1: o = gtreeb_next(f->child); if (o.tag) { f->state = 1; return o; }
  gtb_free(f->child);
  f->state = 2; return SOME(f->n->v);
s2: f->child = gtb_new(f->n->r);
s3: o = gtreeb_next(f->child); if (o.tag) { f->state = 3; return o; }
  gtb_free(f->child);
  f->state = 4; return NONE;
}
// gen-c: the same recursive generator, but a null child is tested before the box is made
//   (what a user writes once told that a box costs: `match(n.l, .Some(l) => for(Box.new(walk(l)), ...))`)
typedef struct GTreeC { int state; Node* n; struct GTreeC* child; } GTreeC;
static GTreeC* poolc;
static inline GTreeC* gtc_new(Node* n) { GTreeC* f = poolc; if (f) poolc = f->child; else f = malloc(sizeof *f); f->state = 0; f->n = n; f->child = 0; return f; }
static inline void gtc_free(GTreeC* f) { f->child = poolc; poolc = f; }
static __attribute__((noinline)) Opt gtreec_next(GTreeC* f) {
  Opt o;
  switch (f->state) { case 0: goto s0; case 1: goto s1; case 2: goto s2; case 3: goto s3; default: return NONE; }
s0: if (f->n->l) { f->child = gtc_new(f->n->l);
s1:   o = gtreec_next(f->child); if (o.tag) { f->state = 1; return o; }
      gtc_free(f->child); }
  f->state = 2; return SOME(f->n->v);
s2: if (f->n->r) { f->child = gtc_new(f->n->r);
s3:   o = gtreec_next(f->child); if (o.tag) { f->state = 3; return o; }
      gtc_free(f->child); }
  f->state = 4; return NONE;
}

// gen-d: the recursive generator with LEAF-DIRECT resume (C++23 std::generator's elements_of):
//   every frame is a box with a parent link, the root handle points at the running leaf, a delegation
//   makes the child the leaf and a finished child hands back to its parent. O(1) per item, a box per call.
//   NOT in the day-one design: it needs an erased generator type with a third resume status ("delegate").
typedef struct GTreeD { int state; Node* n; struct GTreeD* parent; } GTreeD;
static GTreeD* poold;
static inline GTreeD* gtd_new(Node* n, GTreeD* parent) { allocations++; GTreeD* f = poold; if (f) poold = f->parent; else f = malloc(sizeof *f); f->state = 0; f->n = n; f->parent = parent; return f; }
static inline void gtd_free(GTreeD* f) { f->parent = poold; poold = f; }
typedef struct { GTreeD* leaf; } GTreeDRoot;
FN Opt gtreed_next(GTreeDRoot* r) {
  for (;;) {
    GTreeD* f = r->leaf; if (!f) return NONE;
    switch (f->state) {
      case 0: if (f->n->l) { f->state = 1; r->leaf = gtd_new(f->n->l, f); continue; }
      /* fallthrough */
      case 1: f->state = 2; return SOME(f->n->v);
      case 2: if (f->n->r) { f->state = 3; r->leaf = gtd_new(f->n->r, f); continue; }
      /* fallthrough */
      default: r->leaf = f->parent; gtd_free(f); continue;
    }
  }
}
// push: plain recursion with the consumer inlined at the yield (the floor)
static void push_walk(Node* n, int64_t* sum) { if (!n) return; push_walk(n->l, sum); *sum += n->v & 1023; push_walk(n->r, sum); }

// ---------------- drops: a generator that owns a heap buffer live across its yields ----------------
// gen: buf := alloc(k); for i in 0..n { buf[i % k] = i; yield(buf[i % k]) }; xfree(buf)   (drop glue: switch on state)
typedef struct { int state; int64_t n, k; int64_t i; int64_t* buf; } GOwn;
FN Opt gown_next(GOwn* f) {
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0: f->buf = xmalloc(sizeof(int64_t) * (size_t)f->k); memset(f->buf, 0, sizeof(int64_t) * (size_t)f->k);
  for (f->i = 0; f->i < f->n; f->i++) { f->buf[f->i % f->k] = f->i; f->state = 1; return SOME(f->buf[(f->i + 1) % f->k]); s1:; }
  xfree(f->buf); f->state = 2; return NONE;
}
// The same frame, lowered with its crossing locals held in C locals for the length of one
// next() and stored back at the yield ("spill at the suspension"): the heap writes through
// `buf` can no longer alias the frame's own fields, which the field form makes the compiler
// assume (an int64_t store may write f->i).
FN Opt gown_spill_next(GOwn* f) {
  int64_t n = f->n, k = f->k, i = f->i; int64_t* buf = f->buf;
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0: buf = xmalloc(sizeof(int64_t) * (size_t)k); memset(buf, 0, sizeof(int64_t) * (size_t)k);
  for (i = 0; i < n; i++) { buf[i % k] = i; f->state = 1; f->i = i; f->buf = buf; return SOME(buf[(i + 1) % k]); s1:; }
  xfree(buf); f->state = 2; return NONE;
}
FN Opt gcount_spill_next(GCount* f) {
  int64_t n = f->n, i = f->i;
  switch (f->state) { case 0: goto s0; case 1: goto s1; default: return NONE; }
s0: i = 0;
  while (i < n) { f->state = 1; f->i = i; return SOME(i); s1: i++; }
  f->state = 2; return NONE;
}
static inline void gown_drop(GOwn* f) { switch (f->state) { case 1: xfree(f->buf); break; default: break; } f->state = 2; }
typedef struct { int64_t n, k, i; int64_t* buf; } HOwn;
FN Opt hown_next(HOwn* s) { if (s->i < s->n) { s->buf[s->i % s->k] = s->i; int64_t v = s->buf[(s->i + 1) % s->k]; s->i++; return SOME(v); } return NONE; }


// ---------------- drop glue: the per-state walk a compiler emits for every generator ----------------
// GENERATORS.md §6: "The drop glue is a switch on the state (G9)". A frame with no owned
// local drops nothing in any state, but the call and the switch are emitted; a frame that
// embeds a child drops the child (children before parents).
static inline void gcount_drop(GCount* f) { switch (f->state) { case 1: break; default: break; } f->state = 2; }
static inline void gfilt_drop(GFilt* f) { switch (f->state) { case 0: case 1: gcount_drop(&f->src); break; default: break; } f->state = 2; }
static inline void gmap_drop(GMap* f) { switch (f->state) { case 0: case 1: gfilt_drop(&f->src); break; default: break; } f->state = 2; }
static inline void gflat_drop(GFlat* f) { switch (f->state) { case 1: break; default: break; } f->state = 2; }
static inline void gwords_drop(GWords* f) { switch (f->state) { case 1: break; default: break; } f->state = 2; }
static inline void gtreea_drop(GTreeA* f) { switch (f->state) { case 1: break; default: break; } f->state = 2; }

// ---------------- the harness ----------------
static int64_t env_int(const char* name, int64_t dflt) { const char* s = getenv(name); return s ? atoll(s) : dflt; }
static int is(const char* mode, const char* want) { return strcmp(mode, want) == 0; }

int main(void) {
  const char* mode = getenv("BENCH_MODE");
  if (!mode) { fprintf(stderr, "set BENCH_MODE (see scripts/bench-generator-models.sh)\n"); return 2; }
  if (is(mode, "sizes")) {
    printf("W1 count     hand %zu gen %zu\n", sizeof(HCount), sizeof(GCount));
    printf("W2 filter.map hand %zu gen %zu\n", sizeof(HMap), sizeof(GMap));
    printf("W3 flatten   hand %zu gen %zu\n", sizeof(HFlat), sizeof(GFlat));
    printf("W4 words     hand %zu gen %zu\n", sizeof(HWords), sizeof(GWords));
    printf("W5 tree      hand %zu gen %zu (stack as a local), %zu per boxed level\n", sizeof(HTree), sizeof(GTreeA), sizeof(GTreeB));
    printf("W6 owned     hand %zu gen %zu\n", sizeof(HOwn), sizeof(GOwn));
    return 0;
  }
  const int64_t count = env_int("BENCH_COUNT", 0);
  const int consume = env_int("BENCH_CONSUME", 1) != 0;
  int64_t sum = 0;
  Opt o;
  // Setup: whatever the workload needs that the hand and gen forms share.
  int64_t* data = 0; char* buf = 0; size_t len = 0; Node* root = 0;
  const int64_t cols = 1000;
  if (strncmp(mode, "W3", 2) == 0) {
    data = xmalloc(sizeof(int64_t) * (size_t)(count + 1));
    for (int64_t i = 0; i < count; i++) data[i] = i * 7;
  }
  if (strncmp(mode, "W4", 2) == 0) {
    // `count` words of 1 to 8 letters, one space after each.
    len = (size_t)count * 9 + 1; buf = xmalloc(len); size_t p = 0; uint32_t x = 12345;
    for (int64_t w = 0; w < count; w++) { x = x * 1664525u + 1013904223u; int l = 1 + (int)((x >> 24) % 8); for (int j = 0; j < l; j++) buf[p++] = 'a'; buf[p++] = ' '; }
    len = p;
  }
  if (strncmp(mode, "W5", 2) == 0) root = build_range(0, count);
  int64_t before = allocations;
  if (consume) {
    if (is(mode, "W1-hand")) { HCount s = {0, count}; while ((o = hcount_next(&s)).tag) sum += o.v & 1023; }
    else if (is(mode, "W1-gen")) { GCount f = {0}; f.n = count; while ((o = gcount_next(&f)).tag) sum += o.v & 1023; gcount_drop(&f); }
    else if (is(mode, "W2-hand")) { HMap s = {{{0, 2 * count}}}; while ((o = hmap_next(&s)).tag) sum += o.v & 1023; }
    else if (is(mode, "W2-gen")) { GMap f; memset(&f, 0, sizeof f); f.src.src.n = 2 * count; while ((o = gmap_next(&f)).tag) sum += o.v & 1023; gmap_drop(&f); }
    else if (is(mode, "W3-hand")) { HFlat s = {data, count / cols, cols, 0, 0}; while ((o = hflat_next(&s)).tag) sum += o.v & 1023; }
    else if (is(mode, "W3-gen")) { GFlat f = {0}; f.data = data; f.rows = count / cols; f.cols = cols; while ((o = gflat_next(&f)).tag) sum += o.v & 1023; gflat_drop(&f); }
    else if (is(mode, "W4-hand")) { HWords s = {buf, buf + len}; while ((o = hwords_next(&s)).tag) sum += o.v; }
    else if (is(mode, "W4-gen")) { GWords f = {0}; f.p = buf; f.end = buf + len; while ((o = gwords_next(&f)).tag) sum += o.v; gwords_drop(&f); }
    else if (is(mode, "W5-hand")) { HTree s; s.top = 0; htree_push_left(&s, root); while ((o = htree_next(&s)).tag) sum += o.v & 1023; }
    else if (is(mode, "W5-gen")) { GTreeA f; f.state = 0; f.root = root; while ((o = gtreea_next(&f)).tag) sum += o.v & 1023; gtreea_drop(&f); }
    else if (is(mode, "W5-boxed")) { GTreeB* f = gtb_new(root); while ((o = gtreeb_next(f)).tag) sum += o.v & 1023; gtb_free(f); }
    else if (is(mode, "W5-leaf")) { GTreeDRoot r = { gtd_new(root, 0) }; while ((o = gtreed_next(&r)).tag) sum += o.v & 1023; }
    else if (is(mode, "W6-hand")) { HOwn s = {count, 64, 0, xmalloc(sizeof(int64_t) * 64)}; memset(s.buf, 0, sizeof(int64_t) * 64); while ((o = hown_next(&s)).tag) sum += o.v & 1023; xfree(s.buf); }
    else if (is(mode, "W6-gen")) { GOwn f = {0}; f.n = count; f.k = 64; while ((o = gown_next(&f)).tag) sum += o.v & 1023; gown_drop(&f); }
    else if (is(mode, "W6-spill")) { GOwn f = {0}; f.n = count; f.k = 64; while ((o = gown_spill_next(&f)).tag) sum += o.v & 1023; gown_drop(&f); }
    else if (is(mode, "W1-spill")) { GCount f = {0}; f.n = count; while ((o = gcount_spill_next(&f)).tag) sum += o.v & 1023; gcount_drop(&f); }
    else if (is(mode, "W7-spill")) { for (int64_t r = 0; r < count; r++) { GCount f = {0}; f.n = 1000; for (int j = 0; j < 3; j++) sum += (gcount_spill_next(&f).v + r) & 1023; gcount_drop(&f); } }
    else if (is(mode, "W7-hand")) { for (int64_t r = 0; r < count; r++) { HCount s = {r, r + 1000}; for (int j = 0; j < 3; j++) sum += hcount_next(&s).v & 1023; } }
    else if (is(mode, "W7-gen")) { for (int64_t r = 0; r < count; r++) { GCount f = {0}; f.n = 1000; for (int j = 0; j < 3; j++) sum += (gcount_next(&f).v + r) & 1023; gcount_drop(&f); } }
    else { fprintf(stderr, "unknown BENCH_MODE %s\n", mode); return 2; }
  }
  sink_guard = sum;
  printf("%s %lld sum %lld allocations %lld\n", mode, (long long)count, (long long)sum, (long long)(allocations - before));
  return 0;
}
