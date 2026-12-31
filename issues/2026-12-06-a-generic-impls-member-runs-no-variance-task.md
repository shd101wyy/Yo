# A generic `impl` whose member declares its own contract runs no variance task

**Severity:** S2: an implementation that breaks its trait's contract is accepted. `impl(generic(T : Type), T, ClampBound(get : get_weaker))`, whose member promises only `result >= i - 1` where the trait promises `result >= i`, passes `yo verify`; the same member on a concrete receiver is `refuted`.

**2026-12-31:** changed. No command proves a variance task now. with yo-b1c (961fe83f18) `yo check --report` lists the concrete impl's as "variance: cannot run" and counts it unchecked; the generic impl's is neither listed nor counted.

Found 2026-12-06 by lane v85-fixes, while probing what
`issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md`
left open. It reproduces with the tree compiler at `5a657887b` (a stage-1 build with the v0.2.84
seed) and with the published seed v0.2.84 itself, so it is older than that fix.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);
ClampBound :: trait(
  get : (fn(self : &Self, i : i32, requires(i >= i32(0)), ensures(result >= i)) -> (result : i32))
);
get_weaker :: (
  fn(generic(T : Type), self : &T, i : i32, requires(i >= i32(0)), ensures(result >= (i - i32(1)))) -> (result : i32)
)(i - i32(1));
impl(generic(T : Type), T, ClampBound(get : get_weaker));
```

The member promises one less than the trait does.

```text
$ yo verify tmp/fixme.yo; echo $?
  ok       fn@tmp/fixme.yo:5 [verify] — 1 obligation(s) proved
verify: 1 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous) — 1 queries, 1 cached (100%), 0 folded, 0 probe queries (0 cached), 0 ms
verify: harness OK
0
```

The one report is the member's own task: its body proves its own, weaker, `ensures`. No
`impl-variance@tmp/fixme.yo:7:get` task exists.

The concrete twin, the same member with the receiver spelled `i32`:

```yo
get_weaker :: (
  fn(self : i32, i : i32, requires(i >= i32(0)), ensures(result >= (i - i32(1)))) -> (result : i32)
)(i - i32(1));
impl(i32, ClampBound(get : get_weaker));
```

```text
$ yo verify tmp/fixme.yo; echo $?
  ok       fn@tmp/fixme.yo:5 [verify] — 1 obligation(s) proved
  refuted  impl-variance@tmp/fixme.yo:7:get [verify]
    impl-variance@tmp/fixme.yo:7:get/assert~2: REFUTED  counter-example: i = #x783bb44c, result = #x783bb44b (cached)
yo: error: verify: 1 function(s) not verified (1 refuted) — see the report above
1
```

The split is the same in the other direction and for a literal. A member whose `requires` is
`i >= i32(1)` against the trait's `i >= i32(0)` is `refuted` with `i = #x00000000` on
`impl(i32, …)` and passes on `impl(generic(T : Type), T, …)`. A member written as a literal
that declares the weaker `ensures` is `refuted` on the concrete `impl` and passes on the
generic one: only a literal that declares no clause inherits the trait's.

## What was not shown

A false proof of a caller. Two callers of the generic impl above were tried with the tree
compiler at `5a657887b`:

- A concrete caller, `(fn(w : &i32) -> i32)`, that divides by `((x - i32(5)) + i32(1))` after `x := w.get(i32(5))`, is `refuted` on its divisor, with `__ret_0 = #x00000004`: the caller is not given the trait's `result >= i` for that call.
- A generic caller, `(fn(generic(T : Type), w : &T, where(T <: ClampBound)) -> i32)`, with the same body gets no report line at all.

So the measured defect is the lost obligation, not a caller proved from a promise the
implementation breaks. Should a shape be found where a caller is proved from the trait's
contract while a generic impl breaks it, this is S1.

## Root cause

`register_impl_variance_task` (`src/evaluator/builtins/contracts.yo`) has one call site:
`_c3_eval_colon_pair` (`src/evaluator/values/impl.yo`), the member of an `impl` whose
receiver is a concrete type. `_c2_eval_inner_field`, the member of a generic `impl`, registers
the method (`register_type_trait_method`) and rejects a clause-less named function, but never
registers the variance task. Nothing else checks a generic impl's member against its trait
member.

## Fix direction

Register the variance task from `_c2_eval_inner_field` as well. The task is a synthetic body
of asserts over the member's own parameters and return label
(`docs/en-US/FORMAL_VERIFICATION.md`, "Trait contracts (variance + inheritance)"); nothing in
it reads the receiver, so it does not need the receiver to be concrete. The gate's skip for a
literal that inherits the trait's clauses already applies on that path.

## Test when fixed

`tests/spec/fixtures/negative/trait-variance-generic-false.yo` holding the generic twin of
`trait-variance-false.yo` (`impl(generic(T : Type), T, ClampBound(get : get_impl))`), and a
test beside "trait variance: STRENGTHENED requires REFUTES at i == 0" in
`tests/internal/verifier-trait-variance.test.yo` asserting that `_variance_report(&reports)` is
`Some` with the outcome `refuted`. Today that load yields the member's one `ok` report and no
variance task.
