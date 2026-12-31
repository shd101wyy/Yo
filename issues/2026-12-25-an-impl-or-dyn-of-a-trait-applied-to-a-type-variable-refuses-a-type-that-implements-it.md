# An `Impl` or `Dyn` of a trait applied to a type variable refuses a type that implements it

**Severity:** S2: a legal call is refused. The same call of the function with its type variable written out is accepted.

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`).

## Reproducer

```yo
Get :: (fn(comptime(X) : Type) -> comptime(Trait))(trait(get : (fn(self : &Self) -> X)));
S :: struct(k : i32);
impl(S, Get(i32)(get : (fn(self : &Self) -> i32)(self.k)));
Host :: struct(k : i32);
impl(
  Host,
  use : (fn(generic(A : Type), self : &Self, x : Impl(Get(A)), s : A) -> usize)(usize(1))
);
main :: (fn() -> unit)({
  n := Host(k : i32(1)).use(S(k : i32(1)), i32(1));
  n;
});
export(main);
```

E0602: the argument for `x` does not implement the trait. Expected: accepted, with `A` = `i32`.

## The family

| The parameter | The argument | The call | Verdict |
| --- | --- | --- | --- |
| `x : Impl(Get(A)), s : A` | `S(…), i32(1)` | a function | accepted |
| `x : Impl(Get(A)), s : A` | `S(…), i32(1)` | a method | E0602 |
| `x : Impl(Get(A))` alone | `S(…)` | a function | E0602 |
| `x : &Dyn(Get(A)), s : A` | `dyn(&s), i32(1)` | a function and a method | "does not implement the trait" |
| `x : &[Tag(A)], s : A`, `Tag(T)` = `struct(n : i32)` | a `&[Tag(i32)]`, `i32(1)` | a method | E0605 |
| `x : &[Tag(A)]` alone | a `&[Tag(i32)]` | a function | E0601 |

## Root cause

The impl search compares `Get(i32)` with `Get(A)` as they stand, while `A` is still a type variable: inference reads an
associated type (`Iterator(Item := A)`) but not a trait's own argument, so nothing binds `A` from the impl found, and a method
judges the argument before a later argument solves `A`. For `&[Tag(A)]`, `A` is in no field of the type, and
nothing reads it from the type arguments under the slice, as it is read for `Tag(A)` and `&Tag(A)`.
