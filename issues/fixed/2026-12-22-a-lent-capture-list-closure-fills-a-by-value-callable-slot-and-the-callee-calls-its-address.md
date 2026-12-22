# A lent capture-list closure (`&mut g`) fills a by-value callable slot, and the callee calls its address

**Severity:** S1 — safe code that checks clean jumps to a data address: `each(4, &mut g)` at a generic `f : F` slot with `F <: FnMut(...)`, or at an `Impl(FnOnce(...))` slot, is accepted when `g` has a capture list, and the emitted callee casts the pointer to `g`'s captures to a C function pointer and calls it.

Filed 2026-12-22 by the `v93-p5` lane (STD_RUST_ALIGNMENT P-5), on develop `0416648ea3` with the v0.2.91 compiler.
P-5 made it reachable from the old spelling of a std call: `opt.inspect(&mut g)` was right while the
`Option`/`Result` combinators lent their callback, and it jumped wild once they took it by value.

## Reproducer

```yo
{ println } :: import("std/fmt");
each :: (fn(generic(F : Type), n : i32, f : F, where(F <: (FnMut(a : i32) -> unit))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    f(i);
    i = (i + i32(1));
  });
});
main :: (fn() -> unit)({
  mut(t) := i32(0);
  (mut(g) : Impl(FnMut(v : i32) -> unit)) = ({ &mut t }(v) => {
    t.* = (t.* + v);
  });
  each(i32(4), &mut g);
  println(`${t}`);
});
export(main);
```

`yo compile r.yo --optimize 0 --sanitize address`, then the binary:

```text
AddressSanitizer: SEGV on unknown address 0x7bffb36ff030 (pc 0x7bffb36ff030 ...)
Hint: PC is at a non-executable region. Maybe a wild jump?
```

The emitted callee is `(((void (*)(int32_t))__yo_v_f)((int32_t)(__yo_v_i)))`, with `__yo_v_f` a pointer to `g`'s capture
struct. The same call with a closure that has no capture list was already rejected (E0606, "not callable").

## Root cause

A lend at a parameter typed by a binder solves the binder to the reference type (VERDICTS-90 R1/R2), and the callable
check of the argument (`check_argument_for_parameter`, `src/evaluator/calls/helper.yo`) then judged `&C`. It accepts an
argument whose `ExprInfo` carries a capture record, and a lent argument's info is its place's: the record of `g`, not of
`&mut g`. No reference to a closure implements a call trait, which is the written rule
(`.github/instructions/yo-syntax.instructions.md`, "Closures and capture lists").

## Fix

- `judge_lend_at_solved_slot` rejects a lent closure or function at a slot whose bound is a call trait: E0914, "pass `g`",
  with the repair `yo fix` applies, where the call is the last use of `g`. Elsewhere (a later use, a loop, a parameter) `g`
  would only become E0901 there, so the message names the closure that calls it, `{ &mut g }(v) => g.*(v)`, with no repair.
- The callable check reads the capture record only for an argument that is no reference.

Tests: "FnMut: a lent closure does not fill a by-value callable slot" in `tests/fn-mut.test.yo`;
`tests/cli-cases/fix-passes-a-lent-closure-by-value`.
