# A reference local lent beside a spelled holder is judged by its own place, not by what it holds

**Severity:** S2 — a valid call is refused (E0923) when one argument is a `&mut` holder of a spelled origin and another lends a reference local whose type is inferred.

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` while writing the positive rows of `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`. The v0.2.91 seed and H2's stage 1 (`66bf555783`) both refuse it.

## Reproducer

```yo ignore
S :: (fn(comptime(z) : Origin) -> comptime(Type))(struct(r : &(i32, z), n : i32));
_put :: (fn(generic(p : Origin), a : &mut S(p), b : &mut&(i32, p)) -> unit)({
  a.* = S(p)(r : b.*, n : i32(0));
});
main :: (fn() -> unit)({
  x := i32(1);
  mut(r) := &x;
  mut(o) := S(x)(r : &x, n : i32(0));
  _put(&mut o, &mut r);
});
```

```text
error[E0923]: `&mut r` carries origin `r`, outside `x`: the origin `p` is fixed to `x` by `&mut o`, and an origin reached through a `&mut` pointee or under an `UnsafeCell` is invariant: widening it would let that argument hold a reference past `r`'s scope.
```

`b : & &(i32, p)` with `&r` is refused the same way.

## Root cause

Observed only. `p` occurs under `b`'s outer reference, so the argument's `p` is what `r` holds, `x`. The check compares `r`'s own place, which is the origin of the outer reference. `issues/fixed/2026-12-22-a-call-with-two-mut-holders-over-one-origin-makes-one-borrow-itself.md` shows the same confusion of the two levels in `lend_through`'s write-back; whether one change fixes both has not been traced.

## Workaround

Spell the local's type: `(mut(r) : &(i32, x)) = &x;` is accepted.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-reference-local-lent-beside-a-spelled-holder-is-judged-by-its-own-place.yo` (`scripts/origins-unsound.sh`).
