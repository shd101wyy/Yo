# A projection through a reference field, bound to a local, is rooted in `self` and cannot be returned

**Severity:** S2 — a sound hand-written borrowing iterator is rejected (E0923, or E0912 one level deeper), and the
diagnostics lead into it: E0927's help for `&rows(i)(j)` recommends the projection `r := xs.index(i)`, whose local is
then refused as the result.

- Filed: 2026-12-16 by lane v90-scope-run, found by GENERATORS §9.3's scope run (arm H, task `flatten_strs`, which
  yields `&String` from `rows : &(ArrayList(ArrayList(String)), p)`): four rounds, E0926, E0927, E0912, E0923, and no
  pass.
- Status: fixed (below). The same family as
  [`2026-12-11-a-method-call-through-a-copied-reference-roots-its-result-in-the-local.md`](2026-12-11-a-method-call-through-a-copied-reference-roots-its-result-in-the-local.md)
  (a call through a copied reference is rooted in the local) and
  [`2026-11-30-the-reference-is-copy-read-rule-is-complete-only-for-str.md`](../2026-11-30-the-reference-is-copy-read-rule-is-complete-only-for-str.md)
  (`rows := self.rows` is E0926, the round-0 failure of the same task).

## Reproducer

[`repros/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field.yo`](../repros/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field.yo):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");

Strs :: (fn(comptime(p) : Origin) -> comptime(Type))(
  struct(xs : &(ArrayList(String), p), i : usize)
);
impl(
  generic(p : Origin),
  Strs(p),
  Iterator(
    Item : &(String, p),
    next : (fn(self : &mut Self) -> Option(&(String, p)))({
      if(self.i >= self.xs.len(), return(.None));
      at := self.i;
      self.i = (at + usize(1));
      s := self.xs.index(at); // `.Some(self.xs.index(at))` with no local is accepted
      .Some(s)
    })
  )
);

main :: (fn() -> unit)({
  mut(xs) := ArrayList(String).new();
  xs.push(`a`);
  mut(n) := usize(0);
  for(Strs(xs)(xs : &xs, i : usize(0)), s => {
    n = (n + s.len());
  });
});
export(main);
```

```text
$ yo check r.yo        # v0.2.89
error[E0923]: Cannot return a value holding `self.xs`: the result is declared `Option(&String)`, whose origin does not name `self`, and a result points only into the places its origin lists.
   --> r.yo:17:7
help: build the result over a place the declared origin names, or name `self` in the result's origin
```

Returning `.Some(self.xs.index(at))` directly is accepted, and so is std's `ArrayListIter.next`, which does exactly
that. Two levels deep (`row := self.rows.index(r); .Some(row.index(c))`) the local `row` is the root instead: E0912,
"the origin names a local of this function".

## Root cause

Not traced. `self.xs` is a `&(ArrayList(String), p)` field, so a projection through it is rooted at `p`, and the
direct return computes that. The local's binding records its root as the place `self.xs` (a field of `self`), not as
the origin the field's type carries, so the return rule (E0923) sees `self`.

## Fix sketch

When a local is bound from a projection (or a method call) whose receiver is a reference-typed place, record the
origin of the reference's type as the local's root, as the direct return does. Test: the reproducer as a language test
(a hand-written iterator yielding `&String`, both the one- and two-level forms), failing with E0923/E0912 before the
fix.

## Fix

Fixed 2026-12-16 on `v0291/s2-origins` (lane `v91-s2-origins`, base `integ/v0290` `06323fc7f`). The reproducer was
E0923 on that base's stage 1 and checks clean with the lane's, and so does the two-level form.

**Root cause.** The direct return is judged by `origin_of`'s R-CALL, which reads the receiver `self.xs` as the
reference it is (`_origin_of_reference_arg_into` → R-FIELD: the field type's origin `p`, an origin parameter, no
place of the function). The binding `s := self.xs.index(at)` goes through `_bind_projection_result`
(`src/evaluator/exprs/initialization-assignment.yo`), whose holder step found `origin_of(self.xs)` empty and fell back
to the argument's own place, `self.xs`, rooted at `self`. One level deeper, `row.index(c)` on such a `row`
(`_origin_carrying_roots_shallow`'s receiver step) pushed the place `row` itself: E0912.

**The change.**

- `reference_value_root_held` (`src/evaluator/utils.yo`): a root argument that is a SHARED reference value the call
  reads through (a `&` reference field read, `self.xs` or `self.xs.*`; or a shared reference binding with a recorded
  held set) gives the call's roots as where that reference points (`origin_of`), never the place storing it. A `&`
  reference is copied by the read, so this is what R-CALL already computes. A `&mut` reference is not taken: a
  reborrow through it keeps the place it is stored in.
- `_bind_projection_result` takes those roots for a shared result. When none is a place of this function, the
  binding is recorded as the `&` reference the call returned, as a `&` payload of a `match` is: an empty held set
  (`note_ref_payload_held`), which R-READ reads instead of the binding's own place; its source call
  (`note_ref_payload_source`), by which decision 24's root rule judges a projection that yields it; and a borrow
  record with no place, so a write through it is still E0908 and no access conflicts with it.
- `_origin_carrying_roots_shallow`'s receiver step takes the same roots for a `&Self` receiver.

**Tests.** `tests/origins/reference-read-rule.test.yo`, "a projection bound through a & reference field is rooted
at the field's origin": the reproducer's iterator (the local returned, `self.i` written while it lives), a two-level
grid iterator over `&(ArrayList(ArrayList(String)), p)`, and `h.xs.*.index(0)` bound and returned by a projection.
On the base stage 1 the file fails with this doc's E0923 (0 of 46 ran); with the lane's stage 1 all pass.
`tests/origins/unsound/ref-field-projection-local-write.yo` (`expect: E0908`): a write through such a local stays
rejected.

**Found on the way.** Binding the result of a projection whose origin a holder argument's pointee carries
(`f := first(&h)` with `h : &Strs(p)`) is "the projection borrows no argument" on the base too:
`issues/2026-12-16-binding-a-projection-result-whose-origin-a-holder-argument-carries-borrows-no-argument.md`.
