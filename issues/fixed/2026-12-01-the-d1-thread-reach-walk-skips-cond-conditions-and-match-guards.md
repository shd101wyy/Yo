# The D1 thread reach walk skips `cond` conditions and `match` guards

**Severity:** S1. A thread closure whose `if` condition (a `cond` arm's condition) or `match`
guard calls a function that writes a `mut(G)` global is accepted, and the call races with the
main thread's writes. The same call in an arm's body is rule D1's error. Pre-existing: develop
`99011e747` accepts the reproducer.

Found 2026-12-01 while fixing
`issues/fixed/2026-11-11-the-d1-thread-reach-walk-trusts-every-std-body-including-the-user-impls-a-std-generic-calls.md`:
once the walk followed `ArrayList.contains` into std, it still did not reach `K`'s `Eq`,
because `contains` compares in a `cond` condition.

## Reproducer

`issues/repros/2026-12-01-the-d1-thread-reach-walk-skips-cond-conditions-and-match-guards.yo`:

```yo ignore
(mut(G) : i64) = i64(0);
K :: struct(n : i64);
derive(K, Copy, Clone);
impl(K, Eq(K)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)({
  G = (G + i64(1));
  lhs.n == rhs.n
})));
main :: (fn() -> unit)({
  a := K(n : i64(1));
  t := Thread(unit).spawn({ a }(io : Io) => {
    cond(
      (a == K(n : i64(2))) => (),
      true => ()
    );
    ()
  });
  t.join();
});
```

```text
$ yo check repro.yo        # develop 99011e747: accepted
check: repro.yo — evaluator OK
```

## Root cause

`_gr_walk` (`src/evaluator/effects/mutation-summary.yo`) treats every `=>` node as a closure
literal and walks only its right-hand side, the body. A `cond` arm is a `=>` node too, and its
left-hand side is the condition, which runs; a guarded `match` arm `(p && (g)) => body` runs
its guard `g`. Neither was walked. An `if` expands to a `cond`, so every `if` condition was
invisible to rule D1.

## Fix

At a `cond` node the walk now walks each arm's condition, and at a `match` node each arm's
guard, before the arms themselves (`_gr_arm_test`). A closure literal's parameter list is still
not walked.

## Test

`tests/parallelism-soundness.test.yo`: the `comptime_expect_error` blocks
`_d1_if_condition_calls_user_eq` and `_d1_match_guard_calls_user_eq`.
