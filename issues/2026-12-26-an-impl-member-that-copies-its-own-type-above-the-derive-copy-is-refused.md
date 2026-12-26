# An impl member that copies a value of its own type is refused when the `derive(T, Copy, Clone)` stands below the impl

**Severity:** S2: a valid program is refused with E0901, depending on the order of an impl and a derive.

- Filed: 2026-12-26, found beside `issues/fixed/2026-12-26-a-copy-type-is-refused-a-copy-after-an-impl-above-its-derive.md`.
- Seen on a compiler of `develop` ca5ff5db39 with the `Fn(...)` slot fix. Open.

## Reproducer

```yo
P :: struct(x : usize);
impl(
  P,
  get : (fn(self : &Self) -> usize)({
    s := self.*;
    s.x
  })
);
derive(P, Copy, Clone);
```

```text
error[E0901]: use of moved value: cannot copy `self.*`, whose type `P` is move-only (it is neither `Copy` nor `Clone`): ...
```

With the `derive` above the `impl` it is accepted. `impl` and `derive` registration is order-independent within a module
(`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`).

## Root cause

`force_pending_copy_kind_impls_of` (`src/evaluator/context.yo`) forces no derive of a type while an impl of that type is being
registered, and a member's body is evaluated during the registration. It declines because a derive list may be running:
forcing a later `derive(T, Copy)` before the running `derive(T, Eq(T), Hash, Clone)` has registered `Clone` fails the
`Copy: Clone` check.

## Fix direction

Decline only while the running registration is one a `derive` wrote (`ImplInFlight.is_derived`). Not tried.

## Workaround

Write the `derive` above the impl.
