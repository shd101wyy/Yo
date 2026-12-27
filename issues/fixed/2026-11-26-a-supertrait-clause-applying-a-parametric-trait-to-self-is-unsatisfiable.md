# A supertrait clause that applies a parametric trait to `Self` (`trait(where(Self <: A(Self)))`) is unsatisfiable: E0602 at every impl

**Severity:** S2 — a valid trait declaration cannot be implemented by any type, so Rust's `Eq : PartialEq<Self>` shape cannot be written; no workaround inside the clause.

**Found:** 2026-11-26, VERDICTS-87, probes `m1`, `m2`, `s1`.
**Measured:** `yo 0.2.79` built from develop (`~/Workspace/Yo-wt/v0280-p12/yo-out/x86_64-unknown-linux-gnu/bin/yo`), `--std-path` of develop `030d63040`.

## Symptom

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

A :: (fn(comptime(Rhs) : Type) -> comptime(Trait))(trait(same : (fn(lhs : &Self, rhs : &Rhs) -> bool)));
B :: trait(where(Self <: A(Self)));
P :: struct(x : i32);
impl(P, A(P)(same : (fn(lhs : &Self, rhs : &Self) -> bool)(lhs.x == rhs.x)));
impl(P, B());

main :: (fn() -> unit)({
  println("ok");
});
export(main);
```

```text
error[E0602]: Type "P" does not implement required constraint "(same : fn(lhs : &Self, rhs : &Self : (<trait:trait____m1_supertrait_param_self_A_r0c51_n1>)) -> bool)" from trait "B"'s where clause.
  --> ./m1-supertrait-param-self.yo:7:1
  |
7 | impl(P, B());
  | ^^^^
help: run `yo explain E0602` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

`P` does implement `A(P)`. The same failure with the prelude's own `Eq`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

B :: trait(where(Self <: Eq(Self)));
P :: struct(x : i32);
derive(P, Eq(P));
impl(P, B());
both :: (fn(generic(T : Type), a : &T, b : &T, where(T <: B)) -> bool)(a == b);

main :: (fn() -> unit)({
  p := P(x : i32(1));
  println(`${both(&p, &p)}`);
});
export(main);
```

```text
error[E0602]: Type "P" does not implement required constraint "(== : fn(lhs : &Self, rhs : &Self : (<trait:trait_std__prelude_Call_s2_r31c4_n66>)) -> bool, != : fn(lhs : &Self, rhs : &Self) -> bool)" from trait "B"'s where clause.
  --> ./m2-supertrait-eq-self.yo:6:1
  |
6 | impl(P, B());
  | ^^^^
help: run `yo explain E0602` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

Rust's four comparison traits written as user traits (`Eq : PartialEq<Self>`, probe `s1`) stop at this error.

## Root cause

The printed constraint shows `rhs : &Self : (<trait:…>)`. A trait's
`where(Self <: A(Self))` is evaluated once, with the trait's own `Self`
binder (a `SomeT`), so the trait's `self_constraints` hold the instantiation
`A(Self)`: a trait minted for that binder, with its own id. The impl-site
check (`check_self_constraints_violation_msg` in
`src/evaluator/trait-checking.yo`, reached from `evaluate_module_value` in
`src/evaluator/values/impl.yo`) asked `type_implements_trait(P, A(Self))`
as stored, and `P`'s impl is of `A(P)`, a different id, so no type could
satisfy the clause. The clause `where(Self <: A)` with a non-parametric trait
worked because that trait names no `Self`. The same held for an
associated-type constraint naming `Self` (`Neg(Output := Self)`): it was
checked against the binder, which unifies with anything, so it never
rejected a wrong `Output`.

## Fix

`_trait_at_receiver` / `_self_constraint_at_receiver`
(`src/evaluator/values/impl.yo`) read each `where(Self <: …)` constraint at
the impl's receiver before the check. A parameterized trait's instantiation
is its constructor applied to its type arguments (`lookup_trait_ctor_fid`,
`lookup_trait_type_args`, `lookup_type_ctor_value`), so a constraint whose
arguments name `Self` is that constructor applied again with `Self`
replaced by the receiver, which gives the memoized `A(P)` every impl of
`A(P)` is registered under. The types of an associated-type constraint
(`Add(Self)(Output := Self)`, `Shl(u32)(Output := Self)`) are read at the
receiver the same way. The check then runs on a copy of the trait with
those constraints (same id and members).

An impl written above the impl of its supertrait is still E0602 in either
form; that is a different cause (the in-flight force guard),
`issues/fixed/2026-12-05-an-impl-above-the-impl-of-its-supertrait-is-e0602.md`.

## Test

`tests/where-clause-fn-inference.test.yo`, "a supertrait clause over a
parameterized trait applied to Self": a user trait `where(Self <:
_SsSame(Self))` implemented by a struct and by `i64`; `Eq(Self)`,
`Ord(Self)`, `Add(Self)(Output := Self)` as supertraits implemented by a
struct and by `i32`; `Neg(Output := Self)` and `Shl(u32)(Output := Self)`;
generic functions bounded by each subtrait calling the supertraits'
members; and three rejections (E0602) of a type that implements the
constraint only at another type or with another `Output`, each naming the
subtrait. The section fails with the reported E0602 on develop (`yo 0.2.83`).
