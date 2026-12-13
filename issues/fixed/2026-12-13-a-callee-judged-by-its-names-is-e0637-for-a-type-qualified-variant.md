# A callee judged by its names is E0637 for a type-qualified variant

**Severity:** S2: a valid program would have been rejected. An observer whose implementation calls a helper of another module that builds `Option(A).Some(x)` — the form `Option<&T>::copied` itself compiles to — failed with E0637.

Introduced on `v0288/lh2rss` by `ca519980e` (the walk E0637 makes by name resolves what a name can tell) and fixed by `990eb69ac` before either commit reached `develop`. No published or merged commit ever carried it. Found by the lane's differential check of the first build (`~/Workspace/Yo-wt/v88-lh2rss-logs/diff-ca519980e.txt`, `same=69 diff=5`): `p13-variant.yo`, `corpus/xp-07.yo` and `corpus/xp-14.yo` were the `DIFF` lines beyond the intended `p2` and `p3`, all the same `Option(A).Some` shape.

## Reproducer

`tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-variant.yo`, with `names-helpers.yo` in the same directory:

```yo
// An observer's implementation calls a helper of another module that builds
// an enum value with an argument (`.Some(..)`): a value former, not a call
// of a function whose body the walk would have to know.
{ ArrayList } :: import("std/collections");
{ peek } :: import("./names-helpers.yo");

Counter :: trait(
  count : (fn(self : &Self) -> Option(i64)),
  tick : (fn(self : &mut Self, requires(self.count() == self.count()), ensures(self.count() == self.count())) -> unit)
);

Bag :: struct(xs : ArrayList(i64));
impl(
  Bag,
  Counter(
    count : (fn(self : &Self) -> Option(i64))(peek(&self.xs)),
    tick : (fn(self : &mut Self) -> unit)({
      self.xs.push(i64(1));
    })
  )
);

main :: (fn() -> unit)({
  (mut(xs) : ArrayList(i64)) = ArrayList(i64).new();
  xs.push(i64(4));
  (mut(b) : Bag) = Bag(xs : xs);
  b.tick();
});
export(main);
```

`names-helpers.yo`'s `peek` is the callee of another module; its body reaches `Option(i64).Some(..)` through `first`:

```yo
// An enum variant built with an argument.
peek :: (fn(xs : &ArrayList(i64)) -> Option(i64))(.Some(first(xs)));
```

`yo check` with the `ca519980e` stage-1 binary (`s1-ca519980e check ... --std-path ./std`):

```text
error[E0637]: Type "Bag" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'peek', which calls 'first', which calls '((xs.get)(usize(0)).copied)', which calls '(Option(A).Some)', which is not resolved here
   --> tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-variant.yo:16:47
   |
16 |     count : (fn(self : &Self) -> Option(i64))(peek(&self.xs)),
   |                                               ^^^^
help: compute the value as one expression (`cond`, `match`, `:=` bindings in a block) that calls only operators, field reads, `logic` functions, the list reads `len`/`is_empty`/`get`, observers, and functions without a contract whose bodies have the same form; or keep the state the clause needs in a field the observer returns
help: run `yo explain E0637` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

## Root cause

Under `check` a callee of another module has no ExprInfo left to read, so `reject_observer_member_form` walks its body by its names (`src/evaluator/builtins/contracts.yo`). A call the walk does not know structurally reaches `_observer_opaque_callee`; with no record for the callee, the only value former `ca519980e` recognized was a leading-dot path (`_observer_is_leading_dot`).

`Option(&A).copied`'s body spells its variant with the enum named explicitly — `Option(A).Some(r.*)` (`std/prelude.yo`), which is also what any call site writes when inference does not pick the enum. `Option(A).Some` arrives at the walk as an `E.member(args)` call whose enum `E` is not a binding in the module's environment, so it was neither structural nor a leading dot, and the walk failed closed with "not resolved here".

## Fix

`990eb69ac` adds `_observer_is_a_variant`: a callee with no record is a value former when it is a leading-dot path, or when it is `E.member(..)` with `member` one of the variants of an enum `E` that the walked function's own signature names. `_observer_fn_of` collects those enums from the parameter and result slots (`_observer_note_enums`), and `_observer_enums_have_variant` checks the name and the variant.

`cb9493320` corrects the commit the restart saved: the result slot's enums are noted from the result `TypeValue` (`t_slot_pointee(&res)`), not from the node under it, which the seed v0.2.87 rejected with E0601.

## Tests

The fixture above is in the cli case's `cmd`: it is E0637 on `ca519980e` and loads on `990eb69ac` and on `d6654ea35` (the branch's final tip). `by-name-variant.yo` stays in the case to pin the rule for a callee of another module; `corpus/xp-07.yo` and `corpus/xp-14.yo` exercised the same shape through `Option(&A).copied` and `Option(i64)::checked_add`.
