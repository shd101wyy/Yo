# A trait's `where` on its own type parameter hides the argument: its impls are not checked

**Severity:** S1 (a check is skipped without a word; a wrong result in a generic function)

**Found:** 2026-12-31, from
`issues/fixed/2026-12-31-a-clause-that-calls-a-default-of-a-trait-with-a-type-parameter-is-an-undeclared-c-function.md`,
which has the same cause. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
Lim :: (fn(comptime(I) : Type) -> comptime(Trait))(trait(lim : (fn(self : &Self) -> I), where(I <: Copy)));
S :: struct(a : usize);
impl(S, Lim(u8)(lim : (fn(self : &Self) -> i32)(i32(300))));
show :: (fn(generic(T : Type), t : &T, where(T <: Lim(u8))) -> unit)({
  x := t.lim();
  println(`${x}`);
});
main :: (fn() -> unit)({
  s := S(a : usize(1));
  show(&s);
});
export(main);
```

It printed 300, a `u8`. Without the `where`, the impl is E0602. Also:

- the bound was never judged: `Lim(H)` with an `H` that is not `Copy` was accepted;
- `impl(S, L(u32)(get : ((self, i) -> (i == u32(5)))))` was a false E0401, `Variable "i" not found`;
- a clause or a member that calls a default member of the trait had a C error, a call of an undeclared function;
- a call through `&Dyn(Lim(i64))` had a C error.

With the bound at the parameter, `(fn(comptime(I) : Type, where(I <: Copy)) -> comptime(Trait))(…)`, all of it was right. std writes it so.

## Cause

`Lim(u8)` evaluates the `trait(…)` with `I` bound to `u8`.
`_get_or_create_some_ty_for_trait` (`src/evaluator/types/trait.yo`) looked for a
type variable under the name `I`, found a type, and made a new type variable
`I` in the trait's own scope. The members' signatures then spoke of that
variable, which every type fits.

A bound on something that is no name (`where(Option(I) <: Copy)`) was put off to
a second pass, whose errors were dropped, those about a bound that names no
trait (`where(Self.Output <: Coppy)`) too.

## Repair

A name that an argument gave a type keeps it, and the bound is judged for that
type at once, by the function that judges a function's bound
(`validate_concrete_type_constraints`). A new variable is made for the trait's
own associated types alone. The second pass reports its errors.

**Tests:** `tests/trait-where-on-a-parameter.test.yo`.
