# The thread-reach walk trusts a user's projection whose body is its result node alone

**Severity:** S1: safe code that `yo check` accepts reads a module-level `Cell` from one thread while another writes it, a data race.

- **Status:** fixed 2026-12-22 (`v0292/thread-reach`).
- **Found:** 2026-12-22 by PROVED_BY_DEFAULT UA-A's sweep, while it changed what the walk trusts. Measured on the
  published v0.2.91.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ Cell } :: import("std/sync/cell");
{ Thread } :: import("std/thread");
{ println } :: import("std/fmt");
(g_at : Cell(usize)) = Cell(usize).new(usize(0));
Holder :: struct(xs : ArrayList(i32));
current :: (fn(h : &Holder) -> &i32)(&h.xs(g_at.get()));
main :: (fn(io : Io) -> unit)({
  h := Holder(xs : ArrayList(i32).new());
  t := Thread(unit).spawn({ h }(e : Io) => {
    _n := current(&h).*;
    ()
  });
  g_at.set(usize(1));
  t.join();
});
export(main);
```

`yo check` of v0.2.91 accepts it (the evaluator reports no error). The same function with its body in a block,
`({ i := g_at.get(); return(&h.xs(i)); })`, is E0602: "This closure runs on another thread ... but calls 'current',
which references the module-level global 'g_at' (type Cell(usize)), which is not Sync".

Eight spellings of the body escape the same way, each measured with v0.2.91's `yo check`: `&place`, `&mut place`, a call
of another projection (`pick(h, g_at.get())`), the same for `&mut`, a lent call (`&pick(...)`), a generic function's, a
method's, and an unsized view's (`&s.*(g_at.get() .. n)`). A body that is a block, a `cond`, an `if`, a `match`, a `return` or a
contracted function's was already rejected, and so was a value result (`Option(&T)`, a record holding a reference).

## Root cause

D1's walk (`src/evaluator/effects/mutation-summary.yo`) does not judge the globals a body names when the body is the audited
base, which it read off the body's own token: a file with `pragma(Pragma.AllowUnsafe)`, or `auto-generated://` code. A
projection whose body is its result node alone (`(fn(...) -> &T)(&place)`) carries the marker's `auto-generated://` path
on that token (`rewrite_projection_tails`), so every such function was trusted, whoever wrote it.

## Fix

`_is_audited_body` judges such a body by its head's token, which keeps the program's path. Only a body whose head is
synthesized too, which names no global, stays trusted. The three places that asked the question share it.

Tests: `tests/parallelism-soundness.test.yo`, the eight spellings (they fail before the fix) and a canary: an atomic, a
`Mutex`, a `::` constant and std's own projections stay usable on a thread.
