# A projection through a reference field, bound to a local, is rooted in `self` and cannot be returned

**Severity:** S2 — a sound hand-written borrowing iterator is rejected (E0923, or E0912 one level deeper), and the
diagnostics lead into it: E0927's help for `&rows(i)(j)` recommends the projection `r := xs.index(i)`, whose local is
then refused as the result.

- Filed: 2026-12-16 by lane v90-scope-run, found by GENERATORS §9.3's scope run (arm H, task `flatten_strs`, which
  yields `&String` from `rows : &(ArrayList(ArrayList(String)), p)`): four rounds, E0926, E0927, E0912, E0923, and no
  pass.
- Status: open. The same family as
  [`2026-12-11-a-method-call-through-a-copied-reference-roots-its-result-in-the-local.md`](2026-12-11-a-method-call-through-a-copied-reference-roots-its-result-in-the-local.md)
  (a call through a copied reference is rooted in the local) and
  [`2026-11-30-the-reference-is-copy-read-rule-is-complete-only-for-str.md`](2026-11-30-the-reference-is-copy-read-rule-is-complete-only-for-str.md)
  (`rows := self.rows` is E0926, the round-0 failure of the same task).

## Reproducer

[`repros/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field.yo`](repros/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field.yo):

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
