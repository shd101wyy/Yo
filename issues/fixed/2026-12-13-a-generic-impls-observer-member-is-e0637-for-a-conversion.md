# A generic `impl`'s observer member is E0637 for a conversion

**Severity:** S2: a valid program is rejected. Every command stops with E0637 on a generic `impl` whose observer member converts a field with a builtin type name (`i64(self.n)`), so no program can define one.

Found on `develop` `913dfa6b2` on 2026-12-13, while `v0288/lh2rss` was checked against develop's own CI stage-2 binary. LH-2 part B shipped it (#2456, VERDICTS-114 F2).

## Reproducer

`tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/generic-impl.yo`:

```yo
widen :: (fn(x : i64) -> i64)(x + i64(0));

Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

Holder :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : i64, v : T));
impl(
  generic(T : Type),
  Holder(T),
  Counter(
    count : (fn(self : &Self) -> i64)((i64(self.n) + widen(self.n)) - i64(0)),
    tick : (fn(self : &mut Self) -> unit)({
      self.n = (self.n + i64(1));
    })
  )
);

main :: (fn() -> unit)({
  (mut(h) : Holder(bool)) = Holder(bool)(n : i64(1), v : true);
  h.tick();
});
export(main);
```

`yo check tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/generic-impl.yo --std-path ./std` from the worktree root on DEVELOP `913dfa6b2` (rc=1; FIXED `c9884171b` is rc=0 on the same file; both in `~/Workspace/Yo-wt/v88-lh2rss-final-logs/repro/generic-impl-on-develop.txt`):

```text
error[E0637]: Type "Holder(T)" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'i64', which is not resolved here
   --> tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/generic-impl.yo:17:40
help: compute the value as one expression (`cond`, `match`, `:=` bindings in a block) that calls only operators, field reads, `logic` functions, the list reads `len`/`is_empty`/`get`, observers, and functions without a contract whose bodies have the same form; or keep the state the clause needs in a field the observer returns
help: run `yo explain E0637` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

## Root cause

A generic `impl`'s member is evaluated at its specializations, so when E0637 checks it, at the `impl`'s definition, its body has no ExprInfo. `reject_observer_member_form` (`src/evaluator/builtins/contracts.yo`) then walks the body by its names, and a name that is not a head the walk knows structurally is looked up in the `impl`'s environment (`_observer_named`).

`i64` is no binding. `evaluate_identifier_and_operator` resolves a builtin type name before any lookup (`builtin_type_keyword`, `src/types/creators.yo`), to a type, and the walk of an evaluated body judges a call of a type as a value former, which is allowed. The walk by name found nothing under the name and reported "which is not resolved here".

The same lookup gave a parameter of the member a module-level binding's meaning when both were spelled alike.

## Status

Fixed on `v0288/lh2rss` by the lane's own `ca519980e` — the same change that made the ratchet fix (the on-demand observer verdict and its walk by name), not one of the coordinator's two later rounds. `ca519980e` added `_observer_names_a_type`: a name no binding holds that the evaluator resolves to a type is a value former. `generic-impl.yo` loads on `d6654ea35` (`check` rc=0; `fixtures-unfixed.txt`), and it was E0637 on develop `913dfa6b2` (`fixtures-develop.txt`). Fixed by the final head's FIXED binary — see the Tests table.

## Fix

A walk by name resolves what a name can tell (`ca519980e`):

- A name no binding holds, that the evaluator resolves to a type (a builtin type name, `Self`, `SelfTrait`), is a type applied to a value. It is allowed, as it is in an evaluated body.
- The function's own type binders and parameters, read off its registered function type, are locals. They are never looked up in the environment, and a called one is judged by its declared slot: a function type is an error, as a call of a function value is; anything else is allowed, as an index of a slice parameter is.

## Tests

- The cli case's `generic-impl.yo` converts with `i64(self.n)`. It is E0637 on `913dfa6b2` (`fixtures-develop.txt`) and rc=0 on `d6654ea35` and on the final head's FIXED binary (`fixtures-unfixed.txt`, `fixtures-after.txt`).
- `by-name-shadow.yo` and `by-name-function-value.yo` pin the two parameter rules for a callee of another module, which the same walk judges.
