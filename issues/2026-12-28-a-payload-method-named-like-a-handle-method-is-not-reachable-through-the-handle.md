# A payload method named like an `Rc` or `Arc` door is not reachable as `h.name()`

**Severity:** S3 — the prelude and the manual promise a spelling the compiler does not have.

**Status:** OPEN

**Found:** 2026-12-28, while adding `Rc.ptr_eq`.

## Reproducer

```yo
{ assert } :: import("std/assert");
P :: struct(n : i32);
impl(P, strong_count : (fn(self : &Self) -> bool)(true));
main :: (fn() -> unit)({
  x := Rc.new(P(n : i32(0)));
  assert(x.strong_count(), "the payload's");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "usize" and "bool"
```

`x.downgrade()` likewise answers a `Weak`, not the payload's result. `x.*.strong_count()` is
the payload's.

## Root cause

Not traced. The doors (`strong_count`, `weak_count`, `ptr_eq`, `downgrade`, `try_unwrap`,
`get_mut`, `make_mut`, …) are `impl` methods of `Rc(T)` with a `self` parameter, and a method
of the handle wins over one reached by auto-dereference. `std/prelude.yo`,
`docs/en-US/SHARED_OWNERSHIP.md` and `docs/en-US/WEAK.md` (and zh-CN) say a payload method of
the same name "stays reachable as `h.name()`". In Rust it does because these are associated
functions without `self`.

## Recommendation

Either the compiler stops offering a handle's doors to method-call syntax (Rust's rule), or
the four sentences say `h.*.name()`.
