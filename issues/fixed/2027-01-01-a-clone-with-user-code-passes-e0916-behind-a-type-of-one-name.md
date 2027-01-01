# A `clone()` of a `mut` global that runs user code passes E0916 behind a type of the same name

**Severity:** S1 (a check is skipped without a message: the user code may free what the clone reads)

**Fixed:** v0.2.100, with `tests/global-lend-of-one-name.test.yo`.

**Since:** v0.2.97 at the latest; older releases were not tried.

```yo
{ String : Text } :: import("std/string");
String :: struct(n : i64);
impl(String, Clone(clone : (fn(self : &Self) -> Self)(String(n : self.n))));
Both :: struct(text : Text, loud : String);
derive(Both, Clone);
mut(both) := Both(text : Text.from("text"), loud : String(n : i64(1)));
main :: (fn() -> unit)({
  _c := both.clone();
});
export(main);
```

This compiles. With the second struct under any other name it is E0916: a `clone()` may
lend a `mut` global only when every `Clone` in it is derived or std's.

## Cause

`_clone_runs_no_user_code_inner` (`src/evaluator/trait-checking.yo`) remembered the types
that it had looked at by their printed names, and took the second `String` for the first.

## Repair

It remembers them by `type_key`.
