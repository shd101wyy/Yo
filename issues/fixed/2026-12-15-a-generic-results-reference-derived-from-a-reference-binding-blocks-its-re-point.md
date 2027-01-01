# A `&T` VALUE derived from a reference binding blocks re-pointing that binding (`t := ident(r); r = t;` is E0911)

**Severity:** S3 — a valid program is rejected with a decision 38 A E0911; the projection-call spelling of the same
shape (`t := pick(r, r); r = t;`) is accepted, as Rust accepts both.

Found 2026-12-15 by lane `v0290/p1b1b` (BORROW_CHECKER_COMPLETENESS P1b-1b): R-ASSIGN now takes `r = t` for a binding
`t` that holds a reference value, so the shape is reachable (before, `r = t` there was E0926 "not taken"). The fused
`r = ident(r)` and the two-statement spelling agree (both E0911), as R-ASSIGN requires; the over-rejection is the
decision 38 A check on a value holder.

## Reproducer

```yo
World :: struct(tick : u64, load : i64);
ident :: (fn(generic(T : Type), x : T) -> T)(x);
pick :: (fn(a : &World, b : &World) -> &World)(a);
main :: (fn() -> unit)({
  x := World(tick : u64(0), load : i64(1));
  mut(r) := &x;
  t := ident(r);
  r = t;
  _n := r.load;
});
export(main);
```

```text
error[E0911]: Cannot re-point `r` here: `t` borrows from `r`'s current target and is still live, and re-pointing would leave `t` borrowing a place `r` no longer holds.
```

| Spelling | Verdict on `v0290/p1b1b` |
| --- | --- |
| `t := ident(r); r = t;` | E0911 (above) |
| `r = ident(r);` | E0911, "Cannot re-point `r` to `ident(r)`" |
| `t := pick(r, r); r = t;` | accepted |
| `r = pick(r, r);` | accepted |

## Root cause (partial)

`t := ident(r)` registers `t` as a holder whose loan's first parent is `r` (a borrow derived from `r`'s target), and
`local_borrow_require_no_live_derived` / `reject_repoint_to_derived_result` reject a re-point of `r` while such a
derived borrow is live. A projection call's binding (`_bind_projection_result`) takes `r`'s places over as its own
roots instead, so the same check finds no derived child. Decision 38 A's rule exists for a `&mut` cursor (`m = f(m)`,
P1b-2); for a `&` reference the value `t` is a copy of a pointer to the same target, and re-pointing `r` leaves it
valid (VERDICTS-117 F16: the `&` twin of `t := stepm(m); m = t;` is accepted).

## Direction

Register a `&` value holder made from a reference binding the way a projection call's binding is (roots = the
binding's places, no parent link), or exempt a `&` derived child from decision 38 A's re-point check. Test: the table's
first two rows accepted and run, in `tests/borrow-spelling.test.yo`, with a G-B row pair; the `&mut` twins stay E0911.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-generic-results-reference-derived-from-a-reference-binding-blocks-its-re-point.yo` (`scripts/origins-unsound.sh`).
