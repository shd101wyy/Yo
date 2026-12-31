# A struct pattern in a `match` reads a private field of another module's type

**Severity:** S2 — E0405 is due and the program is accepted: any module reads a `_` field, and a by-value `match` takes it out.

- Filed: 2026-12-24 by UA-B (VERDICTS-112), probing the doors of `Io` and `Allocator`.
- Status: fixed in v0.2.94 (UA-B). Test: `tests/member-visibility.test.yo` ("a private field is not named in a struct pattern from another directory").

## Reproducer

`lib.yo`:

```yo
S :: struct(_x : i32, y : i32);
derive(S, Copy, Clone);
make :: (fn() -> S)(S(_x : i32(1), y : i32(2)));
export(S, make);
```

`tmp/fixme.yo`, in another directory:

```yo
{ S, make } :: import("./sub/lib.yo");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  match(make(), S(_x : q, y : _) => println(&q));
});
export(main);
```

`yo check` of v0.2.93 accepts it. `make()._x` and `{ _x } := make()` are E0405.

## Root cause

`_compile_struct` (`src/evaluator/exprs/pattern-compile.yo`) resolves a label to a field with no visibility check. A destructuring binding has one (`reject_private_destructure`), a field access has one, and the construction has one.

## Fix

A struct pattern calls the binding's check for each label it names. A pattern that names only public fields stands, since a struct pattern is partial.
