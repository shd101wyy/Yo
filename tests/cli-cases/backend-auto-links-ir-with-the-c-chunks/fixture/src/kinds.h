/* Structs that main.yo adopts or names, one of each kind C passes its own way. */
#include <stdint.h>
typedef struct { double x, y; } Pair;
/* The program declares `tag` and `n`; `seen` it does not know. */
typedef struct { char tag; int64_t seen; int32_t n; } Partly;
/* Never declared: 12 bytes, and more than any register. */
typedef struct { int32_t a, b, c; } Three;
typedef struct { int64_t room[9]; } Large;
enum kind { KIND_LOW = -3, KIND_HIGH = 7 };
static inline Pair pair_swapped(Pair p) { Pair r = { p.y, p.x }; return r; }
static inline int64_t partly_seen(Partly p) { return p.seen; }
static inline Partly partly_next(Partly p) { p.seen += 5; p.n += 1; return p; }
static inline Three three_of(int32_t n) { Three t = { n, n + 1, n + 2 }; return t; }
static inline int32_t three_sum(Three t) { return t.a + t.b + t.c; }
static inline Large large_of(int64_t n) { Large l = { { n, 0, 0, 0, 0, 0, 0, 0, n } }; return l; }
static inline int64_t large_sum(Large l) { return l.room[0] + l.room[8]; }
static inline enum kind kind_of(int32_t n) { return n < 0 ? KIND_LOW : KIND_HIGH; }
static inline int64_t kind_wide(enum kind k) { return k; }
static inline const char* kind_name(enum kind k) { return k == KIND_LOW ? "low" : 0; }
