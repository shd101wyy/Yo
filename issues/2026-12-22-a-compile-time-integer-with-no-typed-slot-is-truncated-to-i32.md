# A compile-time integer bound with no annotation is truncated to `i32`: `x := 5000000000;` is 705032704

**Severity:** S1 — a program that type-checks prints a wrong number, with no Yo diagnostic. The only sign is a C compiler warning (`-Wconstant-conversion`) in the build output.

- Filed: 2026-12-22 (lane `v92-comptime-int`, a probe of every slot a wide `comptime_int` can reach). An old defect of the 64-bit domain, present in v0.2.91.
- Status: open.

## Symptom

The reproducer is [`issues/repros/2026-12-22-a-compile-time-integer-with-no-typed-slot-is-truncated-to-i32.yo`](repros/2026-12-22-a-compile-time-integer-with-no-typed-slot-is-truncated-to-i32.yo):

```yo
{ println } :: import("std/fmt");
K :: 5000000000;
main :: (fn() -> unit)({
  x := 5000000000;
  y := K;
  println(`${x} ${y}`);
});
export(main);
```

Run on 2026-12-22, one binding per program, with a compiler built from `b5b18569a8` and the `std/` of `b7038e8747` (the v0.2.91 cut; the two commits differ in `src/` only in `exprs/assignment.yo` and the place-write origin audit of `evaluator/utils.yo`, neither on this path). Each compiles with rc 0 and each prints:

```text
705032704
```

and the build output holds only C's warning:

```text
 2445 |   int32_t __yo_v_x = 5000000000;
```

The same default truncates in `runtime(K)`, `yield(K)`, a `cond` or `match` whose arms are all constants (`x := cond(c => K, true => K)`; against an annotation too, `(x : u8) = cond(c => K8, true => K8)` with `K8 :: 300` is 44), and an element of a tuple literal (`(K, true)`).

`(x : i32) = 5000000000` is rejected with E1102, as it should be.

A value wider than 64 bits (`x := 18446744073709551619;`) was E0952 in v0.2.91. With an unbounded `comptime_int` ([`VERDICTS-126`](../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md)) it reaches the same unchecked path and fails in the C compiler.

## Root cause

A binding with no annotation takes its type from `convert_comptime_type_to_runtime_type` (`src/evaluator/exprs/initialization-assignment.yo`), which maps `comptime_int` to `i32` from the type alone. The annotated branch beside it calls `check_comptime_int_value_fits`; the default branch never looks at the value. The other sites convert the same way: `exprs/runtime.yo`, `builtins/gen.yo`, `values/tuple.yo`, and the result type of `exprs/cond.yo` and `exprs/match.yo`, which checked the arms against the type they join at and not against the type the expression then takes.

## Fix shape

Check the value against the default type, as the annotated branch does. The error names `i32`, and the program writes `(x : i64) = 5000000000`. The default does not widen by value: `i32` is the documented type of an unannotated integer.

## Test

Rows in `tests/comptime-overflow.test.yo` for a literal and a constant, each failing before the fix.
