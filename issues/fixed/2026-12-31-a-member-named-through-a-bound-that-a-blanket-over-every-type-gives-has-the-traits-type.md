# A member named through a bound is typed by the trait where a blanket over every type gives it

**Severity:** S2 — a right program is refused, at a number too.

**Status:** FIXED in v0.2.99. Found 2026-12-31 with a compiler of e298e7ce56 (Linux x86_64, clang).

## Reproducer

```yo
D :: trait(dup : (fn(self : Self) -> Self));
impl(generic(T : Type), T, D(dup : (fn(self : Self) -> Self)(self)));
g :: (fn(generic(T : Type), x : T, where(T <: D)) -> T)((T <: D).dup(x));
main :: (fn() -> unit)({
  _r := g(i32(1));
});
export(main);
```

E0604: the body has the type `D`, not `i32`. With a `where` on the impl it is accepted.

## Root cause

`(T <: D)` as a value is the trait, holding the type whose impl it names. A member read of it looked for generic impls that cover the trait itself, and `impl(generic(T : Type), T, …)` with no bound covers every type. The member read leaves such a value to the arm that asks the held type (`_names_the_impl_of_a_type`, `src/evaluator/exprs/property-access.yo`).

Test: `tests/reference-type-arguments-nested.test.yo`, "a member of a bare blanket named through its bound".
