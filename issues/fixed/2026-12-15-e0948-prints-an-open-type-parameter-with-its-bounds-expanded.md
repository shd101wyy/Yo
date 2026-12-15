# E0948 prints an open type parameter with its bounds expanded

**Severity:** S3 — the diagnostic is right and fires where it should. Its text names the type as the bound's member list rather than `T`, and its help suggests `old(a.len())` for a type that has no `len`.

Found by the coro3 lane's second reader on 2026-12-15 (v0.2.89, CV-1a), after the fix that makes a clause reading a generic resume argument directly an E0948.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
same :: (fn(generic(T : Type), _k : &T, where(T <: Eq(T)), ensures(completes(c, (a, r) => (a == a)))) -> (c : Impl(Coroutine(T)(Yield := unit, Return := T))))(
  coro((first : T) => {
    x := yield(());
    drop(x);
    first
  })
);
main :: (fn() -> unit)({
  k := String.from("k");
  mut(c) := same(&k);
  _a := c.resume(String.from("ab"));
  _b := c.resume(String.from("abc"));
  println("done");
});
export(main);
```

`yo check` (stage 1 of `integ/v0289` at `f06953731`):

```text
error[E0948]: `a` is the resume's argument, a `T : ((== : fn(lhs : &Self, rhs : &T) -> bool, != : fn(lhs : &Self, rhs : &T) -> bool))` the body takes ownership of: a clause can read only its state when the resume began.
  --> s1c.yo:3:92
  |
3 | same :: (fn(generic(T : Type), _k : &T, where(T <: Eq(T)), ensures(completes(c, (a, r) => (a == a)))) -> (c : Impl(Coroutine(T)(Yield := unit, Return := T))))(
  |                                                                                            ^
help: read it inside `old(...)`, `old(a.len())`, a value taken when the resume began
```

## Root cause

`src/evaluator/builtins/gen.yo`, the resume-argument branch of the per-step clause rules, formats the resume type with `type_to_string(&resume)`. For a `SomeT` that prints the bound's member list, not the parameter's name. The help line's example `old(a.len())` is fixed text and does not depend on the type.

## Fix direction

Print an open parameter by its declared name (as the other generic diagnostics do). Make the help's example independent of the type, for example `old(a.clone())` under a `Clone` bound, or only `old(...)`. Test: a cli golden or a `tests/coroutines.test.yo` compile-error case that pins the message text.

## Fix

Fixed in v0.2.90 (lane `diag`). `src/evaluator/builtins/gen.yo` names the resume's type through `_resume_type_name`, which prints an open type parameter by its declared name (`T`) and every other type as `type_to_string` does. The help no longer carries `old(a.len())`: it reads "read it inside `old(...)`, a value taken when the resume began", for every type. The `yo explain E0948` example is unchanged (it reads a `&mut` parameter, not a resume argument).

Tests: the cli case `tests/cli-cases/check-a-yields-clause-reading-an-open-type-parameter-is-e0948` records the message and the help; `tests/coroutines.test.yo` ("a generic coroutine reads an open argument type only inside old(...)") pins the text with `` a `T` ``.
