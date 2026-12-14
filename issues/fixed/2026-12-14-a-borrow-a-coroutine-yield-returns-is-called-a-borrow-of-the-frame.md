# A reference a coroutine's `yield` returns is called a borrow of the frame (G6), so valid bodies are E0942

**Severity:** S2 — valid programs are rejected: `w := yield(…); yield(w.load);`, two fresh bindings in one scope, and `w := yield(…); world = w;` followed by a `yield` are E0942, and the true positive names the wrong reason.

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found while adding VERDICTS-117's rows (`coro-arg-two-fresh-in-one-scope`, `coro-arg-fresh-then-repoint`) on `v0289/coro` at `824cfc4e3`.

## Symptom

`tmp/fixme.yo`:

```yo
World :: struct(load : i64);
c_two :: (fn() -> Impl(Coroutine(&World)(Yield := i64, Return := unit)))(
  coro((first : &World) => {
    w1 := yield(i64(0));
    a := w1.load;
    w2 := yield(a);
    yield(w2.load);
  })
);
```

```text
error[E0942]: `yield(a)` is borrowed across this `yield`: `w2` borrows it and is used after the `yield`, and a suspended coroutine is a value that can move, so it cannot hold a borrow of its own local.
```

`w2` is read in the last `yield`'s own operand, before the body suspends. The same message rejects `w := yield(i64(0)); yield(w.load);` and the straight-line re-point `mut(world) := first; w := yield(world.load); world = w; yield(world.load);`, while `w := yield(…); yield(i64(1)); yield(w.load);`, which is wrong, gets this message instead of C16's.

## Root cause

`w := yield(e)` at a reference `R` is bound as a projection whose place is rooted at `yield#<id>`, declared at the `coro` literal. G6's `_is_frame_place` (`src/evaluator/builtins/gen.yo`) finds the root declared inside the literal, finds no binding of that name, and falls through to `true`: the argument's place was called a place of the frame. G6's liveness counts a use in the `yield`'s own operand as live across it, so every read of `w` in a later `yield` fired.

## Fix

`_is_frame_place` answers `false` for a `yield#` root: the place is the consumer's, outside the frame. C16's liveness walk (which reads a `yield`'s operand before its suspension) and C2's exits judge it.

## Tests

`tests/coroutines.test.yo`: "two arguments bound afresh in one scope" and "a fresh argument re-points a binding, and a fresh `&mut` argument is written" (both rejected before the fix; they run); "a borrowed argument a yield returns lives for one resume (C16, E0942)" matches C16's text. Corpus rows `coro-arg-two-fresh-in-one-scope`, `coro-arg-fresh-then-repoint`, `coro-arg-fresh-binding`.
