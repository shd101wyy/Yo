# A function named through a bounded type parameter reaches the type's own

**Severity:** S1: another function runs, without a word, and which one depends on the type argument.

**Fixed:** v0.2.100, with `tests/bound-member.test.yo`.

**Found:** 2027-01-02, by `tests/fs/file.test.yo` (`S.seek(s, by, &SeekFrom.Current)` with `where(S <: Seek(SeekFrom))`), where the two signatures differ.

```yo
{ println } :: import("std/fmt");
Say :: trait(say : (fn(self : &Self) -> i32));
Dog :: struct(age : i32);
impl(Dog, say : (fn(self : &Self) -> i32)(i32(100)));
impl(Dog, Say(say : (fn(self : &Self) -> i32)(i32(1))));
by_type :: (fn(generic(S : Type), s : &S, where(S <: Say)) -> i32)(S.say(s));
main :: (fn() -> unit)(println(`${by_type(&Dog(age : i32(0)))}`));
export(main);
```

It prints 1. Between two merges of v0.2.100 it printed 100, and so did `Self.say(self)` in a default of the trait. No release had that.

A part of it is older, v0.2.98 has it: with `Sub :: trait(…, where(Self <: Say))` and `where(S <: Sub)`, `(S.say(s) * i32(10)) + s.say()` printed 110, not 11.

## Root cause

A generic body is evaluated again for each instance, where `S` is `Dog`. The check of the body with `S` open notes what each name means. The trait of `S.say` was noted for a constant and an associated type alone; a function was left to the call, and a change of v0.2.100 that prefers the type's own member answered before the call was asked.

The older part: `S.say`, with `say` in a supertrait of the bound, had no type in the check. The operator around it had no operands then, so the check left the rest of the expression, and nothing was noted for `s.say()`.

## Fix

`note_trait_member_site` notes functions too, and `_function_of_bound` takes the noted trait's member before any other lookup. `T.f` has the type of the supertrait's function.
