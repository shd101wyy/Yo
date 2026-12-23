# A nested `cond`, `if` or `match` over string literals is typed `str`, and only `impl(str, Copy())` hides it

**Severity:** S3 — nothing is miscompiled or rejected today. `str` is unsized, so its `Copy` and `Clone` impls in
`std/prelude.yo` should not exist, and `Type.impls(str, Copy)` answers `true` for a type no value has. They cannot be
deleted while this is open: ordinary programs would stop compiling.

- Filed: 2026-12-23, from the seed-gated clean-up of `plans/backlog/SEED_VERSION_AUTOMATION.md` (seed v0.2.91).
- Status: open.

## Reproducer

With `impl(str, Clone(...))` and `impl(str, Copy())` deleted from `std/prelude.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

f :: (fn(p : bool, q : bool) -> String)(
  String.from(cond(p => cond(q => "a", true => "b"), true => "c"))
);

main :: (fn() -> unit)({
  println(f(true, false));
});
export(main);
```

`yo check` (v0.2.91, with the tree's std):

```text
error[E0901]: use of moved value: cannot copy `cond(q => "a", true => "b")`, whose type `str` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
```

The inner branch may be an `if` or a `match` arm's `cond`, may sit in a block, and its values may be named `::`
constants: all fail alike. One level (`cond(p => "a", true => "b")`) is accepted, and so is the nested form bound to a
local first (`s := cond(...); String.from(s)`).

The compiler itself holds such a call (`src/expr.yo`, `_projection_read_tail`:
`String.from(cond(value => cond(is_mut => ..., true => ...), ...))`), which is how this was found.

## Root cause

Not isolated. A string constant at a branch's tail is a `str` place that a `&str` slot lends. The outer branch gets
that treatment at an argument slot; the inner branch's value is judged as a moved or copied value of type `str`
instead, and passes only because `str` claims to be `Copy`.

## Fix

Judge an inner branch's string constant as the outer one's (a lend of a static `str`), then delete the two impls and
turn the two `Type.impls(str, ...)` rows of `tests/copy-trait.test.yo` to `false`.
