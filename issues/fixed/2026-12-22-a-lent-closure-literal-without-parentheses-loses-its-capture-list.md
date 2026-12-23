# `&mut { &mut z }(x) => …` loses its capture list: the closure captures implicitly and a write to `z` is dropped

**Severity:** S1 — a program compiles without a diagnostic and computes the wrong value: a `&mut` capture written in the source is replaced by an implicit copy.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
ap :: (fn(f : &mut Impl(FnMut(x : i32) -> i32), k : i32) -> i32)(f(k));
main :: (fn() -> unit)({
  mut(z) := i32(4);
  r := ap(&mut { &mut z }(x) => {
    z = (z + x);
    z
  }, i32(1));
  println(&r);
  println(&z);
});
export(main);
```

It prints `5` and `4`. The capture list borrows `z`, so the write must reach it (`5`, `5`), or the literal must be rejected.

An entry that names nothing is accepted as well, and prints `5` over `z := i32(4)`:

```yo ignore
println(&ap(& { nosuch }(x) => (x + z), i32(1)));
```

With parentheses, `&mut ({ &mut z }(x) => { z.* = (z.* + x); z.* })`, the list is read: `z` is the reference (the body needs `z.*`), `nosuch` is E0401, and the write reaches `z`.

A labelled entry shows the loss as a misleading error: `&mut { t : s.clone() }(x) => … t.len()` is E0401, `Variable "t" not found`.

## Cause

A prefix operator takes one postfix operand (`plans/reference/PREFIX_OPERATOR_OPERAND_RULE.md`), so the source parses as `(&mut ({ &mut z }(x))) => body`: the arrow's left side is a call of `&mut`, not of the record literal. `ast_expr_is_capture_list_params` (`src/expr.yo`) is false for it, so `evaluate_anonymous_function_implementation` (`src/evaluator/values/anonymous-function.yo`) takes the literal to have no capture list, takes the whole left side as its one parameter, reads the name `x` out of it, and never looks at the entries. The same reading made `&() => b` and `&(x, y) => b` wrong-arity errors, and dropped the marker of `f(&x => b)` at a by-value slot.

The help of `reject_implicit_capture_write` (`src/evaluator/utils.yo`: borrow the place in a capture list, `{ &mut z }(...) => ...`, at a `&mut Impl(FnMut(...))` slot) leads a reader to this spelling.

## Fix

The desugar pass lends the literal: `(&L) => b` becomes `&(L => b)`, for `&` and `&mut`, `=>` and `->` (`_regroup_marked_arrow_literal`, `src/expr.yo`). The arms of `cond` and `match`, the handle of `for` and a function type keep their reading. `f(&x => b)` at a by-value slot is now E0914, as `f(&(x => b))` was.

Tests: `tests/closure-capture-list.test.yo`, the five "lent literal: …" tests; `tests/internal/formatter_fixtures/95_keeps_the_parentheses_of_a_lent_literal`.
