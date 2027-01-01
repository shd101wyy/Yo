# `&&T` cannot be written as a type, and the message says that no such type exists

**Severity:** S3: the program is refused, and `&(&T)` is accepted.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/OWNERSHIP_AND_BORROWING.md`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo ignore
f :: (fn(x : &&i32) -> i32)(x.*.*);
```

```text
error: `&&` is logical and, and a borrow of a borrow does not exist: a borrow is a mode a slot spells (`x : &T`, `y := &place`), not a type another `&` could wrap.
```

`(fn(x : &(&i32)) -> i32)(x.*.*)` and `& &i32` are accepted, and the compiler's own diagnostics print the type as `&&i32` (`Receiver slot types probed: &str, &&str`).

## Root cause

The parser's message for `&&` in prefix position is older than reference types, which nest.

## Fix direction

Say `write &(&T)`, and give the message a code. Or read a prefix `&&` as two `&`, as Rust does; `&&` has no prefix meaning of its own.
