# E0901 at a projection call in a reference result's tail does not name `&f(x)`

**Severity:** S3 — a diagnostic gap with no wrong output: the program is rejected as it should be, but the help
does not name the one-character repair.

**Fixed (2026-12-31):** a call that returns a reference is now accepted as the result of a function that returns one, so the program is no longer rejected and needs no help line; the repairing commit was not identified. Pinned in `tests/ref-payload-binding.test.yo`.

- Filed: 2026-12-11 by the `v88-p14` lane, while writing STD_RUST_ALIGNMENT P-4 row 14's `root_cause` walk.
- Reproduces with the v0.2.87 seed over the tree std.

## Reproducer

`tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
id :: (fn(a : &String) -> &String)(a);
pass :: (fn(a : &String) -> &String)(id(a));
main :: (fn() -> unit)({
  s := String.from("a");
  _ := pass(&s);
  ()
});
export(main);
```

```text
$ yo check tmp/fixme.yo
error[E0901]: use of moved value: cannot copy `id(a)`, whose type `String` is move-only, and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
help: `String` is move-only: a value of it is moved, never copied. Lend it to a `&T` or `&mut T` parameter, move its whole owner, or share it: ...
```

## Root cause

Not a checker defect. A call of a `-> &T` function is a projection (decision 24): `id(a)` is the place of `String`
it reaches, so returning it by value reads the place, and the copy is rightly E0901. The reference is `&id(a)`
(accepted), or a binding `r := id(a)` returned as `r` (accepted). The help names the generic move-only repairs
and not that one, which is what a reader of the tail wants; the same gap shows in a tail `match` arm
(`.Some(next) => last(next)` in a recursive walk over `Option(&Dyn(T))`).

## Fix

When the copied place is a projection call in the tail of a function (or a tail arm) whose result is a reference of
the same referent type, add the help "return the reference: `&id(a)`". A test in `tests/` checks the help text with
`comptime_expect_error(..., "&id(a)")`.
