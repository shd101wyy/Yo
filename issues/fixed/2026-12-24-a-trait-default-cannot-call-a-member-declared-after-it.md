# A trait default cannot call a member declared after it

**Severity:** S2: a valid program is rejected with a wrong message. Declaring the called member first is the workaround. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.95.

Found 2026-12-24 by lane call-ref-reads, writing `tests/trait-default-own-member.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Der :: trait(
  (all : (fn(self : &Self) -> i32)) ?= (self -> (self.late() + i32(1))),
  late : (fn(self : &Self) -> i32)
);
C :: struct(n : i32);
impl(C, Der(late : (fn(self : &Self) -> i32)(i32(2))));
main :: (fn() -> unit)({
  c := C(n : i32(1));
  println(c.all());
});
export(main);
```

```text
error[E0634]: no bound of `Self` provides `late` (the bounds of `Self`: `-`)
 --> e2.yo:3:55
```

Expected: it prints `3`. With `late` declared above `all` it does.

## Root cause

`evaluate_trait_type` (`src/evaluator/types/trait.yo`) evaluates each default in the field loop, when the trait holds only the fields before it. The generic-bounds check (`gbc_member_site`, `src/evaluator/utils.yo`) judges `self.late()` against that unfinished trait and defers an E0634.

## Fix

A function default is evaluated once the trait has all its members and its `where` constraints (`_evaluate_member_default`). Its position among the members no longer matters. An associated type that a member's own signature names is still declared before that member.

An `impl` that leaves two defaults out had the same order: it evaluated and registered them one at a time, so a default that calls a later default was E0610 there. It now registers every default it takes (`_take_trait_default`, `src/evaluator/values/impl.yo`) before it evaluates the first.

## Test

`tests/trait-default-order.test.yo`.
