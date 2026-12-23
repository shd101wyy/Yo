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

A bare `&str` value or string literal at a `&T` slot stands for the `str` it refers to (`T := str`, decision 49 S2), and a written lend `&s` does not. `check_if_function_parameter_matches_argument` asked that of a `&str` value and not of an argument whose type is still `comptime_string`. The specialization was then minted from the argument's own type, `comptime_string`, which says neither.

## Fix

The written lend is asked of both. The mint takes the type the call bound the variable to (`_lent_argument_type`, `src/evaluator/calls/helper.yo`), in one place for literals and `&str` values, which replaces two rules that repeated half of it each. Test: `tests/constant-lend.test.yo`, "a constant string at a `&&str` or `&T` slot is a static object".
