# A shared reborrow through a reference field is held to the holder's origin

**Severity:** S2 — a valid program is refused (E0923): `&s.r.*` through `s : &(S(p))` cannot be stored or returned as `&(T, p)`, although `s.r` can.

**Still there** (2026-12-31, yo-b1d, C backend and `--backend llvm`). The program is `repros/2026-12-22-a-shared-reborrow-through-a-reference-field-is-held-to-the-holders-origin.yo` (E0923).

**Found:** 2026-12-22, by lane `v91-fix-k1-origins`, as the positive twin of a probe for `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`. The v0.2.90 seed and H2's stage 1 (`66bf555783`) both refuse it.

## Reproducer

```yo ignore
S :: (fn(comptime(z) : Origin) -> comptime(Type))(struct(r : &(i32, z), n : i32));
_put :: (fn(generic(p : Origin), a : &mut&(i32, p), s : &(S(p))) -> unit)({
  a.* = &s.r.*;
});
```

```text
error[E0923]: Cannot store `&(((s.r).(*)))` through `a`: the value holds the origin of `s`, and `a` points only into origin `p`; each elided `&` in a parameter type is its own origin, which nothing relates to the others, so the stored reference could outlive what it points into.
```

The result form, `-> &(i32, p)` with the body `&s.r.*`, is E0923 as well ("This projection's result is declared `&(T, p)`, and this place is what a ref…"). `a.* = s.r` is accepted.

## Root cause

Observed only: the checker gives `&s.r.*` the root `s`. The place `s.r.*` is not in `s`'s storage. It is what the shared reference `s.r` points into, which lives as long as `p`, so a shared reborrow of it may be an `&(i32, p)`. Which rule of `origin_of` (`src/evaluator/utils.yo`) adds `s` has not been traced.

Two neighbours must stay refused:
- `&mut s.m.*` through `s : &mut(M(p))`, because an exclusive reborrow is bounded by the borrow of `s`;
- `&s.r.*` where `s`'s field is over another origin.

## Workaround

Copy the reference: `a.* = s.r`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-shared-reborrow-through-a-reference-field-is-held-to-the-holders-origin.yo` (`scripts/origins-unsound.sh`).
