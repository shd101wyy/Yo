# A clause that calls a contract-free method is refused as a "recursive logic function without a resolvable body"

**Severity:** S3: the diagnostic names the wrong cause. Nothing unsound happens: the function is reported `subset` (not verified), and `verify` fails the build.

Found by the Fable probe `v03` (`plans/backlog/LEXICAL_HANDLERS.md` §8, "Found while probing"). LH-2 (observers) replaces the rule this shape hits.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);

Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

twice :: (fn(c : &mut i64, requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});
```

`yo verify tmp/fixme.yo` (v0.2.83):

```text
  ok       fn@v03_stateful.yo:11 [verify] — no obligations
  subset   fn@v03_stateful.yo:12 [verify] — cannot verify: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (recursive logic function without a resolvable body))
           (self.count)()
  subset   impl-variance@v03_stateful.yo:12:tick [verify] — cannot verify: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (recursive logic function without a resolvable body))
           (self.count)()
  subset   fn@v03_stateful.yo:18 [verify] — cannot verify: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (recursive logic function without a resolvable body))
           (c.count)()
yo: error: verify: 3 function(s) not verified (0 refuted) — see the report above
```

`count` is neither recursive nor a `logic` function: its body `self.*` is one read.

## Root cause

A call to an uncontracted callee goes through the A3 definitional encoding (`_transparent_call_term`, `src/verifier/vc.yo`), which calls `_logic_fn_app_term` to read the callee's body. That helper finds the body through the FuncVal on the call's callee ATOM. A method call's callee is the member access `self.count`, which carries no FuncVal, so the lookup fails. The failure message is the one R2 wrote for a `logic` function with `decreases` whose body cannot be found, and `_transparent_call_term` passes it on as the reason the callee is not spec-transparent.

## Fix direction

Resolve a method callee's FuncVal the way the call itself was resolved (the evaluator records the selected method for the call node), and give a member call that still cannot be resolved its own reason (for example "a method call's body is not resolved here"). LH-2's observers (§7.4: a contract-free `&Self` member is an uninterpreted function of its receiver, and its body on a concrete receiver) supersede this path for trait members.

## Fix

LH-2 (`plans/backlog/LEXICAL_HANDLERS.md` §7.4). `_logic_fn_app_term` (`src/verifier/vc.yo`) resolves an instance method call's callee through the method-callee table, keyed by the call node, as `_callee_call_term` already did, and binds the receiver to the callee's `self` (`_method_effective_args`). `count` is then spec-transparent on `i64`, and its call means `self.*`. A method call whose callee is still not resolved is reported as "a method call whose callee is not resolved here", not as a recursive `logic` function.

`count` is also an observer of `Counter`: a `&Self` member with no contract that `tick`'s clauses read. Each `impl` of an observer is checked to have a `logic` function's form (E0637).

## Tests

- `tests/spec/fixtures/valid/observer-concrete.yo`: the reproducer (the `impl` repeating `tick`'s clauses), an `impl` that inherits them and `twice`; every task proves (`tests/internal/verifier-trait-variance.test.yo`). Before the fix each task that read `count` was `subset`.
- `tests/spec/fixtures/negative/observer-tick-adds-two.yo`: a `tick` that adds two is refuted.
