# A function that is generic over an origin cannot fill a function slot of a generic callee: the instance is refused with E0923

**Severity:** S2 — a right program is refused, and it is the only spelling of its function that a signature rule can accept: the same function with its origin hidden compiles and is the unsound one.

- Filed: 2026-12-25. Found by the solve lane of the loans pass while writing the accepted twin of
  `tests/origins/facts/review/fn-slot-hidden-lend.yo`.
- Present on develop `8bb4715883` and on the tree at `996e1a06e8` (the checker half of the combined tree
  `9122147601`).

## Reproducer

`tests/origins/facts/review/fn-slot-named-copy-pos.yo`:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(own : Box(i32), r : &(i32, p)));
copy :: (fn(generic(p : Origin), x : &H(p)) -> H(p))(H(p)(own : Box.new(x.own.*), r : x.r));
apply :: (fn(generic(T : Type), t : &T, f : Impl(Fn(x : &T) -> T)) -> T)(f(t));
main :: (fn() -> unit)({
  n := i32(3);
  mut(keep) := H(n)(own : Box.new(i32(2)), r : &n);
  {
    h := H(n)(own : Box.new(i32(7)), r : &n);
    keep = apply(&h, copy);
  };
  println(&keep.r.*);
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `t`: the result is declared `H(origin(n))`, whose origin does not name `t`, and a result points only into the places its origin lists.
   --> fn-slot-named-copy-pos.yo:6:74
   |
 6 | apply :: (fn(generic(T : Type), t : &T, f : Impl(Fn(x : &T) -> T)) -> T)(f(t));
   |                                                                          ^
```

The program is right. `copy` builds its result from a new box and from `x.r`, a `&(i32, p)`, and its signature says
so: the result is `H(p)`, which names the origin of what `x` holds and not the reference `x`. At `T := H(n)` the
slot `Fn(x : &T) -> T` asks for exactly that.

## Root cause

The error stands in the instance of `apply`, whose key names the slot's type as
`fn(x : &H(origin(p))) -> H(origin(p))`: `copy` reaches the slot as a value that still has its own binder `p`, not
`n`. The call `f(t)` in the instance then has a result over an origin that is bound to nothing there, and the tree
checker reads such a result as it reads an elided one, as holding every argument's place, so the returned value
"holds `t`". The line that does it was not traced: the rule is the tree checker's and goes with it at B4
(`plans/backlog/LOAN_FACTS_PASS.md` §8.3, §12).

The loans pass accepts all three bodies on the combined tree `9122147601`: in the instance of `apply` the call is
read from `copy`'s own signature, where the result holds the origin `p` of the argument's holder and nothing of the
reference (`s1 _3.1 -> s1?0`, `s1 s1?0 -> 'T.0`).

## Fix

None in the tree checker (`VERDICTS-130.no-new-origin-surface-until-b3`): the pass decides from B4 on, and it
accepts the program.

## Test

`tests/origins/facts/review/fn-slot-named-copy-pos.yo` with its `precision` row in
`tests/origins/facts/DISAGREEMENTS.tsv`: the comparison fails if the pass refuses it, and the row closes when the
tree checker is gone.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-function-generic-over-an-origin-in-a-function-slot-is-refused-in-the-instance-of-the-generic-callee.yo` (`scripts/origins-unsound.sh`).
