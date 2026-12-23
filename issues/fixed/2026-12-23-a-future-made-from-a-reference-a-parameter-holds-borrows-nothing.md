# A future made from a reference that a parameter holds borrows nothing at the caller

**Severity:** S1 (a use after free that `yo check` accepts)

Found 2026-12-23, by lane `deref-store-root`, while judging the sites that drop held origins on purpose (VERDICTS-134 section 3). Older than that lane: the v0.2.91 seed and a compiler built from develop accept both shapes.

Reproducer: `tests/origins/unsound/param-origin-future-forwarded.yo`.

```yo ignore
_fwd :: (fn(b : &(&String), io : Io) -> Impl(Future(unit)))(_work(b.*, io));
// main
fut := {
  y := String.from("...");
  r = &y;
  _fwd(&r, io)
};
io.await(fut);
```

With the seed and `--sanitize address`: `heap-use-after-free` at the `await`, on the text of `y`.

The by-value form does the same: `_fwd(h : H, io)` returning `_work(h.r, io)`, called with `H(r : &y)`.

## Root cause

Two halves.

1. In `_fwd`, the call `_work(b.*, io)` keeps the places its future borrows as `FutureRoot`s (`_future_call_lends_into`, `src/evaluator/calls/function.yo`). A reference read out of a parameter has no place in this body, so none was recorded, and the result of `_fwd` named no parameter (`_note_fn_future_result_roots`). The same loss let a future over `q` be returned as `Impl(Future(T, p))`.
2. At the call, a lent argument (`&r`) gives the future the place `r`, not what `r` holds. A future that holds `*r` needs both.

## Fix

Fixed in v0.2.94 (`REFERENCES_AND_ORIGINS.param-held-origin`): what is read out of a parameter keeps its origin in the callee, and at the call the argument gives what it holds beside its own place. The block above is E0909. The by-value form is `param-origin-future-forwarded-by-value.yo`.
