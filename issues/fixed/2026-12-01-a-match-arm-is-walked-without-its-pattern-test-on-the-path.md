# A `match` arm is walked without its pattern test on the path

**Severity:** S2 — `yo verify` refutes a true obligation inside a `match` arm with a counter-example the arm can never see (the scrutinee's other variant), so a correct contracted function that calls a contracted callee on a pattern-bound value fails to verify (in `verify+` the refutation is a compile error).

- Filed: 2026-12-01, found by lane `e1v` (ERRORS_AS_VALUES E-1v) while making `try`'s shape, `match(f(x), .Ok(v) => v, .Err(e) => return(.Err(e)))`, provable: the `return` in the `.Err` arm owes the `ensures`, which needs the arm's test.
- Status: fixed by E-1v.

## Reproducer

```yo
pos :: (fn(x : i32, requires(x > i32(0)), ensures(r == x)) -> (r : i32))(x);

mk :: (fn(x : i32, ensures(match(r, .Some(q) => (q > i32(0)), .None => true))) -> (r : Option(i32)))(
  cond((x > i32(0)) => .Some(x), true => .None)
);

f :: (fn(x : i32, ensures(r >= i32(0))) -> (r : i32))(
  match(
    mk(x),
    .Some(v) => pos(v),
    .None => i32(1)
  )
);

main :: (fn() -> unit)(());
export(main);
```

`yo verify` (v0.2.81 tree binary, Z3 5.1.0):

```text
  refuted  fn@tmp/m2.yo:6 [verify]
    fn@tmp/m2.yo:6/requires#0: REFUTED  counter-example: __ret_0 = __yo_denum_std__prelude_Call_s2_r7568c2_n166_None
```

The counter-example is the `.None` that the `.Some(v)` arm never runs on. The
same holds with the arms swapped (the last arm runs only where the earlier
arm's test is false).

## Root cause

`src/verifier/vc.yo`: `_match_arm_conditioned_ir` and `_match_last_arm_ir`
bind the arm's pattern and walk its body, but push nothing on `ctx.path`: the
pattern test is used only to build the `ite` of the match's value. Every
obligation in the body (a callee's `requires`, an index, a divisor, and since
E-1v the `ensures` a `return` owes) is emitted under the path before the
`match`. `cond` pushes its arm's guard (`_cond_ite`); `match` did not.

## Fix

`_match_arm_tests` walks every arm's pattern test over the scrutinee before
the arms are walked (the arms walk last first), and `_push_arm_path` puts on
the path, while an arm's body walks, its own test (with its guard) and the
negated test of every earlier arm without a guard. `_unwind_path_guards` pops
them after the body and keeps what the body learned under them, as a `cond`
arm does.

## Test

`tests/spec/fixtures/valid/match-arm-path.yo` (the reproducer, the swapped
arms, and a guarded arm) proves in both modes
(`scripts/verify-both-modes.py`); before the fix the first two functions were
refuted.
