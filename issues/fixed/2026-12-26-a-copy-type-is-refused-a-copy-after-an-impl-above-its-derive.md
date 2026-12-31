# A `Copy` type is refused a copy after an impl that stands above its `derive(T, Copy, Clone)`

**Severity:** S2: a valid program is refused with E0901, depending on the order of an impl and a derive.

- Filed: 2026-12-26, found while the by-value receivers of impl members were judged
  (`issues/fixed/2026-12-26-an-impl-member-that-takes-its-receiver-by-value-where-the-trait-lends-it-is-accepted.md`).
- Seen on a compiler of `develop` ca5ff5db39 with the `Fn(...)` slot fix. Fixed the same day (v0.2.95).

## Reproducer

```yo
Point :: struct(x : i32);
impl(Point, take : (fn(self : Self) -> i32)(self.x));
(p0 : Point) = Point(x : i32(5));
(p1 : Point) = p0;
derive(Point, Copy, Clone);
```

```text
error[E0901]: use of moved value: cannot copy `p0`, whose type `Point` is copied only explicitly (`.clone()`), ...
```

Without the impl, or with a member that takes `self : &Self`, the same copy is accepted.

## Root cause

The question whether a type is `Copy` forces its pending `derive` first (`force_pending_copy_kind_impls_of`,
`src/evaluator/context.yo`). While an impl of the type is being registered that is declined, on purpose. The answer given then,
"not `Copy`", was remembered by `type_lacks_copy_for_flip` (`src/evaluator/trait-checking.yo`) and read again after the impl,
before anything was forced.

## Fix

An answer given while a forcing was declined, for the type or a part of it, is not remembered.

A second loss had the same effect: `force_pending_copy_kind_impls_of` took the type out of its table of pending heads before it
found that the impl statement was still running, and nothing forced the derive afterwards. It declines before that now
(`_impl_is_forcing`).

## Test

`tests/copy-derive-below-impl.test.yo`.
