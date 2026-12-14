# A `yield` in an `if` condition skips a coroutine's per-step checks, and later checks read a stale argument

**Severity:** S1 — a resume that enters at a `yield` written in an `if` (or `cond`) condition runs no `accepts` check, and the argument binding and `old(...)` snapshots that every later check reads are not set there: the next `yields` or `completes` check reads the previous resume's argument. A violating program runs to the end with exit 0, and a valid one can fail a check it satisfies.

## Reproducer

`issues/repros/2026-12-14-a-yield-in-an-if-condition-skips-the-coro-clause-checks.yo`: `accepts(c, a => (a >= i64(0)))`, and the second resume passes `-1` into a `yield` in an `if` condition. Measured with the stage 1 of `af3b55683` inside `nix develop` (clang):

```text
$ yo compile cond-yield.yo -o cond-yield && ./cond-yield; echo rc=$?
yielded 2
yielded 3
not reached
rc=0
```

Designed: `accepts failed` at the second resume, and an abort.

## Root cause

The CV-1a splice walks a `coro` body for its `yield`s and `return`s (`_check_yields_in` and `_check_returns_in`, `src/evaluator/builtins/gen.yo`). For a `match` or `cond` it walked only each arm's body, `arm(1)`, never its head. A `match` arm's head is a pattern, but a `cond` arm's head is a condition evaluated like any operand, and `if(c, a, b)` is `cond(c => a, true => b)` after the parse. A `yield` in it kept its plain form: no `yields` check before it, and no entry work after it (the `accepts` checks, the re-binding of `__yo_cv_oarg` and the `__yo_cv_o<k>` snapshots, which are step locals set at each resume entry, VERDICTS-118 hand-over 5). G15a's walker had the same gap for a `gen` body's `yields` check.

## Fix

Both walkers recur into a `cond` arm's head as well as its body; a `match` arm's head stays a pattern.

`_body_children` (the C-1 body walk in the same file, `v0289/coro`) skips a `cond` head the same way; it is the parent lane's code and is reported to it, not changed here.

## Tests

- `tests/coroutines.test.yo`, "a yield in an if condition is checked where it resumes (CV-1a)": the arm's `yields(c, (a, v) => (v == a))` check reads the argument that entered at the condition's `yield`. Before the fix it reads the previous one and aborts; after, it passes.
- `tests/cli-cases/contracts-runtime-coro-accepts-fails-at-a-resume`, `cond.yo`: `accepts failed` at the resume that enters at the condition.
