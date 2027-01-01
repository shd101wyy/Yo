# `f(&x.unwrap_or(d))` is a false E0910: the lent temporary is read as a lend of the receiver it consumed

**Severity:** S3 — a correct program is rejected; binding the result to a name first is a workaround

Filed 2026-12-23 by the v0.2.94 lane `s6c`, which met it in `src/cli.yo`. It
reproduces with v0.2.91 and with the tree at develop `3b38fc1834`.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
show :: (fn(s : &String) -> usize)(s.len());
main :: (fn() -> unit)({
  a := Option(String).Some(String.from("abc"));
  println(show(&a.unwrap_or(String.new())).to_string());
});
export(main);
```

```text
error[E0910]: This argument moves `a`, which an earlier argument of the same call lends to it (`&((a.unwrap_or)((String.new)()))`): the arguments are evaluated in order, so the callee would read and write a place whose value was already moved out and dropped.
  --> src/lend.yo:6:17
  |
6 |   println(show(&a.unwrap_or(String.new())).to_string());
  |                 ^
help: move a copy instead (`a.clone()`), or split the call so the move comes after it
```

Expected: `3`. `show` has one argument, a borrow of the temporary that
`unwrap_or` returns by value. The call that made the temporary consumed `a`, so
nothing lends `a`.

## Root cause

Not traced in the code. The message shows that the argument is recorded as a
lend of the place `a`, the receiver at the root of the expression under `&`,
and that the move of `a` inside that same argument is then judged against it.
A by-value result borrows nothing of a receiver that the method consumed.

## Workaround

```yo ignore
text := a.unwrap_or(String.new());
println(show(&text).to_string());
```

## Fix

Fixed in v0.2.100: the rule was the tree borrow checker's, which is deleted. The loan-facts pass reads the lowered body, where the result of the call is a local of its own.

Test: `tests/local-borrows.test.yo`, "a lend of what a consuming call returns".
