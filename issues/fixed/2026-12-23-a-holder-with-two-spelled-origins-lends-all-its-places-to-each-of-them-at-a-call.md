# At a call, a holder with two spelled origins gives all its places to each of them

**Severity:** S2 — a valid program is refused (E0911): the slot over `p` is taken to hold what the holder has at `q`.

**Found:** 2026-12-23, by lane `deref-store-root`; lane `array-origins` measured it on a row of that lane. The v0.2.91 seed and develop before that lane's change have it.

## Reproducer

`tests/origins/accepted/a-holder-with-two-spelled-origins-lends-all-its-places-to-each-of-them-at-a-call.yo`:

```yo
{ println } :: import("std/fmt");
Two :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(i32, p), b : &(i32, q)));
keep :: (fn(generic(p : Origin, q : Origin), out : &mut Option(&(i32, p)), t : Two(p, q)) -> unit)({
  out.* = .None;
});
main :: (fn() -> unit)({
  x := i32(1);
  mut(slot) := Option(&(i32, x)).None;
  {
    y := i32(2);
    t := Two(x, y)(a : &x, b : &y);
    keep(&mut slot, t);
  };
  match(slot, .Some(r) => println(`${r.*}`), .None => println("none"));
});
export(main);
```

```text
error[E0911]: Cannot store a reference to `y` in `slot` here: `y`'s scope ends with its block, while `slot` is live to its last use, so the reference would outlive the storage it points into.
```

`slot` is over `p` and `keep` can store only a `&(i32, p)` into it, which is `t.a`, a reference to `x`. The same call written with the constructor in the argument (`Two(x, y)(a : &x, b : &y)`) is refused too.

## Cause

`YO_DEBUG_N2B=1` prints `lend-through solve Two(x, y)(a : &(x), b : &(y)): roots=[x(imm), y(imm)]`: the solver (`_lend_through_solve`, `src/evaluator/calls/function.yo`) takes every root of the argument for each origin its slot names. The argument's own type, `Two(x, y)`, says which place belongs to which origin.

## Fix direction

Pair the slot's origin arguments with those of the argument's type, position by position, and give each origin only the roots its position names. An argument whose type leaves a position elided keeps every root, as now. The types can be trusted only once a holder whose field under `p` was given a reference of the other origin is refused where it is built (`issues/fixed/2026-12-23-a-constructor-that-crosses-the-two-origins-of-a-holder-is-accepted.md`).

## With one spelled origin, the holder's own place

The same over-count refuses a holder that dies before the reference taken out of it, for a struct over an origin, a struct over a type parameter and a `Box` alike:

```yo ignore
put :: (fn(generic(p : Origin), a : &mut&(i32, p), s : &S(p)) -> unit)({ a.* = s.r; });
// n, m : i32 outside the block; k := &n
{ b := S(m)(r : &m, n : i32(0)); put(&mut k, &b); };
k.*; // E0911: Cannot store a reference to `b` in `k` here
```

`put`'s type lets `a` take the origin `p` alone, which is `m`; the elided `&` of `s`, the place of `b`, is not `p`. Seen on develop and on the branch of lane `deref-store-root`. Until it is fixed: declare the holder outside the block.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-holder-with-two-spelled-origins-lends-all-its-places-to-each-of-them-at-a-call.yo` (`scripts/origins-unsound.sh`).
