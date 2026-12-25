# What a local list over a spelled origin gives back counts as holding the list

**Severity:** S2

**Status:** open until a test covers it; the programs below are accepted again. A right program that v0.2.93 accepts and develop refused since #2723 (dbdf5e259b).

Checked 2026-12-25 on ca5ff5db39: the reproducer, `it.next()`, `w.pop()` and the returned `w.pop()` pass `yo check` and run clean under AddressSanitizer, and a `l.pop()` or `it.next()` that gives back a reference to a local of the function is still E0912. A lane build with develop up to #2765 (9dda76a7b4) refuses all four, so the change is in #2766 to #2768. It is most likely #2767 (a37c3428cc), which reads an element's origin behind the raw pointer of an `ArrayList`; no build separates the three. No test holds a list over a spelled origin that gives its element back: the `pop()` of `tests/origins/unsound/by-value-param-place-pos.yo` is over a type parameter and over an elided origin. The reproducer as an accepting row there closes this.

```yo
f :: (fn(generic(p : Origin), t : &mut Option(&(i32, p)), x : &(i32, p)) -> unit)({
  mut(l) := ArrayList(&(i32, p)).new();
  l.push(x);
  t.* = l.pop();
});
```

> error[E0912]: Cannot store a reference to the local `l` through `t`: `t`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.

Refused the same way: `t.* = it.next()` with `it := v.into_iter()`, `t.* = w.pop()` with `w := v` for a by-value `v : ArrayList(&(i32, p))`, and the result `w.pop()` of a function `-> Option(&(i32, p))`. With an elided element (`ArrayList(&i32).new()`) v0.2.93 refuses it too.

Until it is fixed, index the list: `t.* = .Some(l(i))`.

Reproducer: `issues/repros/value-popped-from-a-local-list-at-a-spelled-origin.yo`.

## Root cause

v0.2.93 recorded nothing here: the push of `x` did not register in `l`, and `l.pop()` held `[]`. Since #2723 the push registers (`YO_DEBUG_N2B=1`: `write-back l: roots=[x(imm)]`), and the result holds `[l(mut), x(imm)]`. `x` is right. `l` is not: `pop` returns `Option(T)`, a value the list held and no place in it.

The rule that a result written with a type parameter holds only what that parameter stands for is `REFERENCES_AND_ORIGINS.O3-tv`, on the parked branch `v0292/deref-store-root`. The loan-facts pass (v0.2.96) replaces this check.
