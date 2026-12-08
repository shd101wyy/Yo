# An array or tuple literal whose element holds a runtime field emits invalid C

**Severity:** S2 — a valid program fails to compile: an array or tuple literal whose element is a struct or enum literal with a runtime field (`[P(x : mk(i32(1)), y : i32(2)), …]`, `[.Some(mk(i32(1))), .None]`, `(P(x : mk(i32(1)), y : i32(2)), i32(5))`) emits `/* skip generating value */` inside the C initializer.

**Status:** FIXED (2026-12-08) by lane v86-bugs (branch `v0286/fix-literal-nested-runtime-field`):
both literals ask whether an element CONTAINS a runtime hole (`## Fix` below). Found 2026-10-20 by the review of `fix/fixed-array-literal-runtime-strings`
(`issues/fixed/2026-10-17-a-fixed-array-literal-of-runtime-strings-emits-invalid-c.md`), which fixed
the same hole one level up: an element that is ITSELF a runtime value. Pre-existing: every shape
below fails identically with the v0.2.66 seed and with that branch's tree binary.

## Reproducers

```yo
{ println } :: import("std/fmt");
P :: struct(x : i32, y : i32);
mk :: (fn(k : i32) -> i32)(k + i32(1));
main :: (fn() -> unit)({
  (ps : [P ; 2]) = [P(x : mk(i32(1)), y : i32(2)), P(x : i32(3), y : i32(4))];
  println(&ps(usize(0)).x);
});
export(main);
```

```text
error: expected expression
  … (__yo_t_…){ .__yo_v_x = /* skip generating value */, .__yo_v_y = 2 } …
```

The same failure, measured 2026-10-20 on macOS with Apple clang:

- an enum payload: `(os : [Option(i32) ; 2]) = [.Some(mk(i32(1))), .None];` renders
  `.__yo_v_Some = { .__yo_v_value = /* skip generating value */ }`;
- a tuple element: `t := (P(x : mk(i32(1)), y : i32(2)), i32(5));`;
- a struct element with a `String` field: `[H(s : String.from("a"), n : i32(1)), …]` for
  `H :: struct(s : String, n : i32)`.

The struct literal alone, `(p : P) = P(x : mk(i32(1)), y : i32(2))`, compiles and runs, so the
failure belongs to the enclosing array or tuple literal.

A `ref(enum)` variant shape, measured 2026-10-22 on Linux with the tree binary of
develop `b0987d86f`: an array literal whose elements are variants of a `ref(enum(...))` built
from runtime values (`[Node.Return(e),]`, `[Node.Borrow(false, x),]`) emits each variant's
constructor call with its arguments dropped (`{ .data = { __yo_new_…_Return() } }`, clang: "too few arguments to
function call"). It surfaced when `tests/origins/model_corpus.test.yo` was migrated off the
deleted `array_list(...)` literal (macro plan B3); that file builds its lists by pushes until
this is fixed.

## Root cause

A struct or enum literal with a runtime field evaluates to a `StructVal` / `EnumVal` SHELL whose
field holds an `UnknownVal`. `evaluate_array_value` (`src/evaluator/values/array.yo`) and the tuple
literal (`src/evaluator/values/tuple.yo`) decide "every element is known at compile time" by looking
only at each element's TOP-LEVEL value: `None` and `Some(UnknownVal)` count as unknown, a shell does
not. The literal therefore carries a compile-time `ArrayVal` / `TupleVal`, and codegen's comptime
short-cut renders each nested hole as `/* skip generating value */`.

## Fix direction

Make both literals ask whether an element value CONTAINS an `UnknownVal` at any depth, not whether
it IS one. `_value_contains_unknown` (`src/evaluator/exprs/begin.yo`) already does this for
`EnumVal` and `StructVal`. Move it to `src/value.yo`, extend it to `TupleVal` and `ArrayVal`
elements, and use it in `values/array.yo` and `values/tuple.yo`. The literal then goes through the
runtime construction path (`generate_anonymous_array` for arrays), which already emits the struct
literal correctly on its own. Gate with an emit diff over the language suite: a nested-hole value
that some emitter renders correctly today would switch to the runtime path.

## Test

The four shapes above, as a local, a struct field and a module-level global, added to
`tests/array.test.yo` (the array shapes) and `tests/basic.test.yo` (the tuple shape). Before the
fix the batch fails in the C compiler with `expected expression`.

V5 part B (2026-11-05) met the tuple shape once `ref` constructors became calls:
`tests/rc.test.yo`'s "a ref with Drop nested 40 struct and tuple levels deep is dropped once" binds
its `Rc.new(...)` cell to a local before the literal. The fix writes it inline again.

## Fix

As the fix direction says, minus the move: `value_contains_unknown` already lives in `src/value.yo`
and recurses through `EnumVal`, `StructVal`, `TupleVal` and `ArrayVal`. `evaluate_array_value`
(`src/evaluator/values/array.yo`) and the tuple literal (`src/evaluator/values/tuple.yo`) call it
instead of `is_unknown_val`, so a literal with a hole at any depth carries no compile-time value and
goes through the runtime construction path, which emits the element literal as it does on its own.

The `ref(enum)` variant shape is gone with `ref` (V5): a `Node` is an `Rc` of an enum, built by
`Rc.new(...)`, a call.

Tests: `tests/array.test.yo` "An array literal whose element holds a runtime field builds it at run
time" (a struct element, an enum payload, a `String` field, a struct field's array literal and a
module-level global), `tests/basic.test.yo` "a tuple literal whose element holds a runtime field
builds it at run time", and `tests/rc.test.yo`'s 40-level case writes its `Rc.new(...)` inline
again, as this doc asked.

## Verification

Rebased on develop `e02b4b9b1`; stage 1 of the head built by the v0.2.85 seed (`--cc clang`, rc 0).

- The reproducers (the doc's struct, enum-payload, tuple and `String`-field shapes) under
  `--sanitize address --allocator system`: correct output, no report. The v0.2.85 seed still fails
  in the C compiler (`expected expression` at `.__yo_v_value = /* skip generating value */`).
- Stage 1, one call each: `tests/array.test.yo` 29, `basic` 61, `rc` 168, `match-tuples` 9,
  `tuple-field-copy-dup` 5, `global-lend` 11, `enum-literal-inout-receiver` 1, `comptime` 48,
  `move-only` 99 passed.
- Stage 1 `yo check ./src --std-path ./std` 270/270, `yo check ./std --std-path ./std` 197/197,
  `yo compile src/main.yo --skip-c-compiler` rc 0; seed `yo check ./src --std-path ./std` 270/270.
- `tests/internal/compile.test.yo` 6 passed (stage 1).
- Tree `yo fmt --check`, `scripts/check-issue-refs.sh`, `scripts/check-embedded-yo.sh` (12 sites,
  0 failures).
- `scripts/cli-diff-test.sh` (stage 1): PASS 554, GOLDEN-DIFF 0, SKIP 1 (network).

Rebased again on develop `0635d07a0` (after E-5b), with a stage 1 of this branch merged with
`v0286/fix-final-arm-return-leak` and `v0286/fix-lambda-member-ensures` (a local merge, clean):
`yo check ./src` 269/269, `./std` 197/197, `yo compile src/main.yo --skip-c-compiler` rc 0, seed
`yo check ./src` 269/269; `array` 29, `basic` 61, `rc` 168, `match-tuples` 9, `tuple-field-copy-dup` 5,
`global-lend` 11, `enum-literal-inout-receiver` 1, `comptime` 48, `move-only` 99 passed; both reproducers
clean under ASan; fmt, issue refs and embedded programs (12 sites, 0 failures) clean.
