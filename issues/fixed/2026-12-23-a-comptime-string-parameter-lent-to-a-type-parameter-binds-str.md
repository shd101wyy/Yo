# A `comptime` string parameter lent to a type parameter binds `str`

**Severity:** S2. A valid program is refused.

Found 2026-12-23 while fixing `tests/constant-lend.test.yo` on the branch of `issues/fixed/2026-12-23-a-str-reference-name-at-a-generic-reference-slot-emits-an-instance-that-takes-a-pointer.md`.

## Reproducer

```yo
{ println, Display } :: import("std/fmt");
len_gen :: (fn(generic(T : Type), s : &T, where(T <: Display)) -> usize)(s.to_string().len());
par :: (fn(comptime(s) : &str) -> usize)(len_gen(&s));
main :: (fn() -> unit)(println(par("constant")));
export(main);
```

```text
error[E0619]: `str` is not `Sized`: `len_gen`'s type binder `T` needs a size, and an unsized type lives only behind a pointer (`&T`, `&mut T`, `*T`).
```

`&s` lends the place that holds the `&str`, so `T` is `&str`, as it is for a typed constant (`&NAMED.name`) and for a run-time `s`. With `len_ref(&s)`, a `&&str` slot, evaluated before it in the same expression, the program compiled.

## Root cause

Two readings of the argument were wrong.

- When the body is checked at its definition, the value of `s` is not known, and such a parameter reads as a bare `str`. A run-time `s` reads as the reference at a written `&s`. The call bound `T := str` from it.
- With a known value the argument's type is `comptime_string`. A bare `&str` value or string literal at a `&T` slot stands for the `str` it refers to (`T := str`, decision 49 S2), and a written lend `&s` does not. `check_if_function_parameter_matches_argument` asked that of a `&str` value only.

The specialization was then minted from the argument's own type, which says neither.

## Fix

`note_comptime_string_lend` (`src/evaluator/calls/helper.yo`) gives `&s` its `&str` type at a type variable's slot, and the written lend is asked of both kinds of string. The specialization takes the type the call bound the variable to (`_string_at_binder_type`, `src/evaluator/calls/function.yo`), one rule for literals and `&str` values, where there was one for each. Test: `tests/constant-lend.test.yo`, "a constant string at a `&&str` or `&T` slot is a static object".
