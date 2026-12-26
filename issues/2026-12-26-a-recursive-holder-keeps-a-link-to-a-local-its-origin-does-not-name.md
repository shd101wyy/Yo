# A recursive holder keeps a link to a local that its origin does not name

**Severity:** S3 (an accept against the rule; no use-after-free was found)

A holder points only into the places its origin lists. For a recursive holder the tree checker holds that rule at an
assignment and not at the constructor call that declares the binding:

```yo
Ref :: (fn(comptime(p) : Origin) -> comptime(Type))(enum(End(r : &(i32, p)), More(next : &(Ref(p), p))));
main :: (fn() -> unit)({
  x := i32(5);
  e := Ref(x).End(r : &x);
  h := Ref(x).More(next : &e); // accepted: `next` borrows `e`, and the type is declared over `x` alone
  _ := h;
});
export(main);
```

`mut(h) := Ref(x).End(r : &x); h = Ref(x).More(next : &e);` is refused as it should be:

```text
error[E0923]: Cannot assign a value holding origin `e` to `h`: its type is declared over `Ref(origin(x))`, whose origin does not name `e`, and a holder points only into the places its origin lists.
```

The loan of `e` is still recorded, so the holder cannot leave `e`'s block or be returned (E0911, E0912), and that is
why no unsound program was found (tried 2026-12-26 with v0.2.95's lane compiler: a block, a return).

## Root cause

Not traced in the code: B4 deletes the tree checker. What the two programs show is that the constructor call binds its
loan of `e` to the new holder without comparing it with the holder's origin, and that the comparison
("Cannot assign a value holding origin") runs at an assignment.

## Fix

The loan-facts pass refuses it (E0923, rule N4) and accepts the holder that names both, `Ref((x, e))`. It goes with
the switch of B4 (`plans/backlog/LOAN_FACTS_PASS.md` §8.5). Tests:
`tests/origins/facts/review/recursive-link-outside-its-origin.yo` and its accepted twin `-pos`. Two programs of
`tests/recursive-enum.test.yo` were written this way and name both places now.
