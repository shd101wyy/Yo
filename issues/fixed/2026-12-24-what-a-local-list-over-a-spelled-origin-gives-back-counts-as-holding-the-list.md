# What a local list over a spelled origin gives back counts as holding the list

**Severity:** S2

**Status:** fixed in v0.2.94. A right program that v0.2.93 accepts, and that develop refused from #2723 (dbdf5e259b) on.

Checked 2026-12-25 with compilers at hand: builds with develop up to #2763 and up to #2765 (e3018e2d8d, 9dda76a7b4) refuse the programs below, and ca5ff5db39 accepts them. So the fix is in #2766 to #2768. It is most likely #2767 (a37c3428cc), which reads an element's origin behind the raw pointer of an `ArrayList`; no build separates the three.

```yo
f :: (fn(generic(p : Origin), t : &mut Option(&(i32, p)), x : &(i32, p)) -> unit)({
  mut(l) := ArrayList(&(i32, p)).new();
  l.push(x);
  t.* = l.pop();
});
```

> error[E0912]: Cannot store a reference to the local `l` through `t`: `t`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.

Refused the same way: `t.* = it.next()` with `it := v.into_iter()`, `t.* = w.pop()` with `w := v` for a by-value `v : ArrayList(&(i32, p))`, and the result `w.pop()` of a function `-> Option(&(i32, p))`. With an elided element (`ArrayList(&i32).new()`) v0.2.93 refuses it too.

## Test

`tests/origins/unsound/given-back-by-a-spelled-list-pos.yo` and `given-back-by-a-by-value-list-pos.yo` (accepted, and run under AddressSanitizer), with three wrong twins: `given-back-by-a-spelled-list-popped.yo` and `-iterated.yo`, where the list gives back a reference to a local (E0912), and `-at-the-call.yo`, where the caller keeps it too long (E0911).

## Root cause

v0.2.93 recorded nothing here: the push of `x` did not register in `l`, and `l.pop()` held `[]`. Since #2723 the push registers (`YO_DEBUG_N2B=1`: `write-back l: roots=[x(imm)]`), and the result holds `[l(mut), x(imm)]`. `x` is right. `l` is not: `pop` returns `Option(T)`, a value the list held and no place in it. This describes the tree before the fix.

The rule that a result written with a type parameter holds only what that parameter stands for is `REFERENCES_AND_ORIGINS.O3-tv`, on the parked branch `v0292/deref-store-root`. The loan-facts pass (v0.2.96) replaces this check.
