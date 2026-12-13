# A callee judged by its names is E0637 for an enum its own signature does not name

**Severity:** S2: a valid program is rejected. An observer whose implementation calls a helper of another module fails with E0637 when the helper builds a variant of an enum its own signature does not name (`Color.Red` where `Color` is a module-level enum and no parameter or result mentions it), while the same helper in the observer's own module loads.

Found on `d6654ea35` (the `v0288/lh2rss` fix for the observer memory ratchet) on 2026-12-13, while the lane re-tested the E0637 walk after LH-2 part B. This is the residual limitation of the walk by name: the same class as `issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-conversion.md`, but for names that only the evaluator's records resolve, not the function's signature.

## Reproducer

`tmp/lh2rss-probe/residual/color-mod.yo`:

```yo
// A module-level enum with a payload; `code` returns an i64, so its signature
// does not name `Color`, though its body builds a variant of it.
Color :: enum(Red(v : i64), Green);
code :: (fn(x : bool) -> i64)(
  tag(cond(x => Color.Red(v : i64(1)), true => Color.Green))
);
tag :: (fn(c : Color) -> i64)(
  match(
    c,
    .Red(v) => v,
    .Green => i64(0)
  )
);
export(Color, code);
```

`tmp/lh2rss-probe/residual/by-name-variant-module.yo`:

```yo
// The observer calls a helper of another module that builds a variant of an
// enum its own signature does not name.
{ code } :: import("./color-mod.yo");

Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

Bag :: struct(n : i64);
impl(
  Bag,
  Counter(
    count : (fn(self : &Self) -> i64)((code(true) + self.n) - self.n),
    tick : (fn(self : &mut Self) -> unit)({
      self.n = (self.n + i64(1));
    })
  )
);

main :: (fn() -> unit)({
  (mut(b) : Bag) = Bag(n : i64(1));
  b.tick();
});
export(main);
```

`check` on `d6654ea35`:

```text
error[E0637]: Type "Bag" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'code', which calls '(Color.Red)', which is not resolved here
help: run `yo explain E0637` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

The same helper `code` in the observer's own module (`tmp/lh2rss-probe/residual/same-module.yo`, the observer's body spelled `(code(true) + self.n) - self.n` over a module-level `Color`) loads: `check` rc=0, `— evaluator OK`. The walk reads its ExprInfo there.

An associated function reaches the same "not resolved" report (`String.from`, `ArrayList(i64).new`), but those two are rejected on the same-module path as well — for a `return` in the evaluated body, and for a contract — so they are not by themselves valid-program rejections; this doc does not claim them.

## Root cause

Under `check` a callee of another module has no ExprInfo left to read, so `reject_observer_member_form` (`src/evaluator/builtins/contracts.yo`) walks its body by its names. What a name can tell is decided from `_observer_fn_of`, which collects the function's own parameters and the enum types its signature names.

`Color.Red` is `E.member(..)` with `E` bound to no variable. `_observer_is_a_variant` recognises it only when `Color` is one of the enums the callee's own signature names (`_observer_note_enums` over the parameter and result slots). `code`'s result is `i64` and its only parameter is `bool`, so `Color` is not in that list, and the walk fails closed with "not resolved here". In an evaluated body the call resolves through the enum's record; a name-only walk has no record of the module's enum unless the signature mentions it.

A walk by name can know only what the function's signature and the module's environment hold. The enum's identity is a record the evaluator writes at evaluation time, which a module whose table `check` dropped no longer has.

## Fix direction (not done)

Carry a small per-module export table from evaluation (the names a module's finished walk could resolve: its enums with their variants) so the by-name walk can resolve `E.member` without the full ExprInfo table, or judge a callee of another module where its body is evaluated and keep the by-name walk only for bodies that were never evaluated (a generic `impl`'s member).

The design needs the maintainer: whether the by-name walk may resolve `E.member` against the walked module's exports (a table it would keep), or whether E0637 must evaluate the callee before judging it (a cost the memory ratchet constrains).
