# A `derive` with a `where` on both sides of its target drops the bounds of the second one

**Severity:** S3. A valid `derive` is refused with a misleading error: the bound it asks for is written. It
needs a `where` both before and after the target; one `where` that holds every bound avoids it.
Found while every clause was made repeatable (`VERDICTS-112.one-item-per-clause`, v0.2.94).

## Reproducer

```yo
{ println } :: import("std/fmt");
Two :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
derive(generic(A : Type, B : Type), where(A <: Eq(A)), Two(A, B), where(B <: Eq(B)), Eq(Two(A, B)));
main :: (fn() -> unit)({
  x := Two(i32, i32)(a : i32(1), b : i32(2));
  y := Two(i32, i32)(a : i32(1), b : i32(3));
  println(x == y);
});
export(main);
```

```text
error[E0634]: no bound of `B` provides `==` (`B` declares no bound)
  --> auto-generated://
// === START auto-generated code ===
impl(generic(A : Type, B : Type), Two(A, B), where(A <: Eq(A)), Eq(Two(A, B))((==) : ((lhs, rhs) -> ((lhs.a == rhs.a) && (lhs.b == rhs.b))),
(!=) : ((lhs, rhs) -> not(lhs == rhs))))
// === END auto-generated code ===
```

## Root cause

`src/evaluator/builtins/derive.yo` read both positions and kept one: the `where` after the target was
stored only when no `where` stood before it, and otherwise skipped without a diagnostic.

## Fix

The clauses are collected in a list, in written order, from both positions, and the generated impl's head
carries all of them.

Test: `tests/repeated-clauses.test.yo`, "where repeats in a derive, before and after the target".
