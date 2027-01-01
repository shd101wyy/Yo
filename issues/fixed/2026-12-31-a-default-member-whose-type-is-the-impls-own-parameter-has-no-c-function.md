# A default member whose type is the parameter of an impl for every argument is a call of an undeclared C function

**Severity:** S1 (`size_of(I)` in such a member is wrong without a message; filed as S2, for the C that does not compile)

**Fixed:** v0.2.99, with `tests/trait-default-over-an-impl-parameter.test.yo`.

**Found:** 2026-12-31.

**Since:** v0.2.97 at the latest; older releases were not tried.

```yo
{ println } :: import("std/fmt");
St :: (fn(comptime(I) : Type) -> comptime(Trait))(
  trait(first : (fn(self : &Self) -> I), (again : (fn(self : &Self) -> I)) ?= (self -> self.first()))
);
Pk :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(generic(T : Type), where(T <: Copy), Pk(T), St(T)(first : (self -> self.value)));
main :: (fn() -> unit)({
  p := Pk(i32)(value : i32(9));
  println(`${p.again()}`);
});
export(main);
```

```text
error: call to undeclared function 'fn_yo_id_9937…_rtparam0_gs_yo_id_1326…_i32_ret_0tv0'; ISO C99 and later do not support implicit function declarations
```

With `YO_EMIT_VIA=yir`: `__yo_user_main is not printed from its lowered body:
reach: again has no C definition`.

It compiled when the impl named its variable `I` as the trait does, when it gave
`St(i32)`, when `again` returned an `i32` whatever `I` is, and when the impl
wrote `again` itself. A call through a bound (`X <: St(i32)`) had the same error.

## Cause

A member of a generic impl gets the types of the receiver as captures
(`_inject_forall_captures`, `src/evaluator/values/impl.yo`): `T := i32`. A type
variable takes the last binding of its name only where the scope also binds the
variable itself, so that a variable of another scope with the same name is not
taken for it (`_was_self_bound`, `src/types/env-lookup.yo`). The scope of a member
that the impl writes has `T`. A default member comes from the trait's scope,
which has no `T`, so its result type `T` stayed open, and the instance was one
that nothing defines.

## The silent half

The body names the trait's parameter `I`, and the member captured `I := T`, which
nothing replaced:

- `(size : (fn(self : &Self) -> usize)) ?= (self -> size_of(I))` gave `8` for
  `Pk(i32)` and for `Pk(u8)`. `size_of(Array(u8, K))` over a number `K` of the trait
  gave `0`, and `K` itself was refused (E0604, "Function body has type `Type`").
- Where the impl names its variable as the trait does and gives another type
  (`impl(generic(I : Type), Pk(I), St(Option(I))(…))`), the body read the impl's
  variable: `4` for `size_of(Option(i32))`. `impl(generic(A : Type, B : Type), …,
  Both(B, A)(…))` read the two the other way round.

- One type with two traits of one constructor (`Marked(u8)` and `Marked(i64)`, two
  generic impls for `Boxed(T)`): the default of the first called the member of the
  second. The text of a trait's default is evaluated for each argument of the
  constructor, and what a call in it found was kept under its place in the text, so
  the last trait made was read for all of them. Where only the result types differ,
  v0.2.97 was right and v0.2.98 ends with E1301.

## Fix

For a default member, `_inject_forall_captures` adds each variable of the impl before
its binding, and captures again, with the receiver's types in them, what the member
captured over the impl's variables. Each of these handles records which type variable
it is for (`variable_bound_some_id`), so the two meanings of one name are kept apart.

A call or a member read in a default is recorded under its trait as well
(`site_in_default`, `src/evaluator/values/type-trait-methods.yo`), and a body reads the
record of the trait whose default it is (`trait_of_default_in_progress`,
`src/evaluator/context.yo`).
