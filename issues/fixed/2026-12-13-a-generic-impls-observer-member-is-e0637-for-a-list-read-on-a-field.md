# A generic `impl`'s observer member is E0637 for a list read on a field

**Severity:** S2: a valid program is rejected. A generic `impl` whose observer member reads an `ArrayList` held in a field (`self.xs.len()`) fails with E0637 in every mode, while the same member of a concrete `impl` is accepted.

Found on `develop` `913dfa6b2` on 2026-12-13, while `v0288/lh2rss` was gated against develop's own binary. LH-2 part B shipped it (#2456, VERDICTS-114 F2). Still OPEN at the final head of `v0288/lh2rss-final` after the coordinator's two rounds: `check` on FIXED (`s1fix2-c9884171b`) is rc=1 with the text below (log `~/Workspace/Yo-wt/v88-lh2rss-final-logs/repro/in-repo-repro-shown.txt`), and UNFIXED `s1-d6654ea35` and DEVELOP `yo-stage2-bin` of `913dfa6b2` give the same text. It needs a type: the receiver `self.xs` is a field of `Self`, a type variable, so a walk by name can know neither the field's type nor which `len` the call reaches. The conversion case (`issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-conversion.md`) is fixed; this one is not.

**Workaround (both controls measured rc=0 under FIXED, `in-repo-repros.txt`):** the same list read is accepted when the receiver's type is known to the walk — implement the observer on a concrete `impl` (`Bag :: struct(xs : ArrayList(i64))`, `issues/repros/2026-12-13-a-generic-observer-member-reads-a-field-list-concrete-impl-control.yo`), or read the list through a helper that takes it as a typed parameter (`read_len(&self.xs)` where `read_len :: (fn(xs : &ArrayList(i64)) -> usize)(xs.len())`, `issues/repros/2026-12-13-a-generic-observer-member-reads-a-field-list-param-read-control.yo`). What fails is specifically a method call on a field whose type is a type variable.

## Reproducer

`issues/repros/2026-12-13-a-generic-observer-member-reads-a-field-list.yo`:

```yo
{ ArrayList } :: import("std/collections");

Counter :: trait(
  count : (fn(self : &Self) -> usize),
  tick : (fn(self : &mut Self, requires(self.count() < usize(1000)), ensures(self.count() == (old(self.count()) + usize(1)))) -> unit)
);

Bag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(xs : ArrayList(T)));
impl(
  generic(T : Type),
  Bag(T),
  Counter(
    count : (fn(self : &Self) -> usize)(self.xs.len()),
    tick : (fn(self : &mut Self) -> unit)({
      self.xs.push(self.xs.get(usize(0)).copied());
    })
  )
);

main :: (fn() -> unit)({
  (mut(xs) : ArrayList(i64)) = ArrayList(i64).new();
  xs.push(i64(4));
  (mut(b) : Bag(i64)) = Bag(i64)(xs : xs);
  b.tick();
});
export(main);
```

`yo check issues/repros/2026-12-13-a-generic-observer-member-reads-a-field-list.yo --std-path ./std` from the worktree root on FIXED `c9884171b` (rc=1; the same text on DEVELOP `913dfa6b2` and UNFIXED `d6654ea35`; log `~/Workspace/Yo-wt/v88-lh2rss-final-logs/repro/in-repo-repro-shown.txt`):

```text
error[E0637]: Type "Bag(T)" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls '((self.xs).len)', which is not resolved here
   --> issues/repros/2026-12-13-a-generic-observer-member-reads-a-field-list.yo:13:45
   |
13 |     count : (fn(self : &Self) -> usize)(self.xs.len()),
   |                                             ^
help: compute the value as one expression (`cond`, `match`, `:=` bindings in a block) that calls only operators, field reads, `logic` functions, the list reads `len`/`is_empty`/`get`, observers, and functions without a contract whose bodies have the same form; or keep the state the clause needs in a field the observer returns
help: run `yo explain E0637` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

The member is a function of the receiver, and `len` is one of the reads a specification may make.

## Root cause

E0637 checks an observer's implementation where the `impl` is defined (`reject_observer_member_form`, `src/evaluator/builtins/contracts.yo`). A generic `impl`'s member is evaluated only at its specializations, so at that point its body has no ExprInfo, and `_observer_body_violation` walks it by its names.

A method call is resolved through three records: the method-callee registry (`lookup_method_callee_value`), the bound-member table, and the callee node's recorded type. A read of the list model is recognised through the receiver's recorded type. None of these exists for a body that was never evaluated, and the receiver `self.xs` is a field of `Self`, a type variable: the walk can know neither the type of the field nor which `len` the call reaches. It fails closed and reports the call as unresolved.

A read through a parameter is not affected, before or after `v0288/lh2rss`: `v0288/lh2rss` reads the parameter's declared slot, and before it the hook had judged the helper's body where it was evaluated.

## Fix direction (not done)

Check a generic `impl`'s observer member where its body is evaluated, at each specialization, where the walk has what a concrete `impl`'s member has. Keep a check at the `impl`'s definition for what names alone tell (a loop, an assignment, `unsafe(...)`, a call of a module-level function), so that an `impl` no program instantiates is still reported.

## Fix

Fixed 2026-12-16 on `v0291/s2-origins` (lane `v91-s2-origins`, base `integ/v0290` `06323fc7f`). The reproducer was
E0637 on that base's stage 1; with the lane's it checks clean. (Its `tick` pushed `get(0).copied()`, an
`Option(T)`, into an `ArrayList(T)`: a type error of the reproducer's own once E0637 no longer stops it first. The
reproducer now pushes the copied element through a `match`.)

**Root cause, refined.** The walk by names could not type the receiver `self.xs`, but what it needs is at hand: the
parameter `self`'s declared slot (`&Self`, the `impl`'s `Bag(T)`) is a struct that declares `xs : ArrayList(T)`. The
evaluated path recognises a list read by the receiver's type and the method's name (`_observer_callee_violation`'s
`is_list_read`), never by which `len` the call reaches, so the same test applies by name.

**The change** (`src/evaluator/builtins/contracts.yo`): `_observer_value_type` types a field read `r.f` of a body
judged by name by the field type that `r`'s struct declares, read through `r`'s references
(`_observer_field_type`); a method call that has no record (`_observer_opaque_callee`) and is `len`, `is_empty` or
`get` on a receiver so typed as an `ArrayList` is the list model's read (`_observer_is_list_read_by_type`). Anything
else the names do not resolve still fails closed (the definition-site check stays, so an `impl` no program
instantiates is still reported).

**Test.** `tests/contracts-inherited.test.yo`, "a generic impl's observer reads a list held in a field" (the
reproducer's shape: two `tick`s, then `count() == 3`). On the base stage 1 the file fails with this doc's E0637 (0
of 7 ran); with the lane's stage 1 all 7 pass. The rejections stay covered by `tests/spec/fixtures/invalid/observer-*.yo`
(`tests/internal/verifier-trait-variance.test.yo`).
