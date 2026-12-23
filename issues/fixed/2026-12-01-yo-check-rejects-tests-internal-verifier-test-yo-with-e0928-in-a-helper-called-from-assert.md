# `yo check` rejects `tests/internal/verifier.test.yo` with E0928 in a helper called from `assert`

**Severity:** S3 — `yo check` of one compiler test file fails while `yo test` of the same file passes in CI, so a lane cannot use `check` as the cheap pre-test gate for that file.

Filed 2026-12-01 by the v0.2.83 lane `s4` (DEFAULT_ON_VERIFICATION S4), found
while seed-checking a test added to the file. Pre-existing: it reproduces on
the unchanged file at develop `a4083b16a`.

## Reproducer

```sh
yo check tests/internal/verifier.test.yo --std-path ./std
```

with the seed (`yo 0.2.81`) and with the tree binary built from `a4083b16a`;
both exit 1 (16 to 20 minutes on the shared box):

```text
error[E0928]: '(ArrayList(VerifyFnObligation).new)' has a contract, so its body is not its meaning, and a specification cannot call it: the contract holds only for runs that return, and nothing runs a specification. Use a ghost_fn, or remove the contract; a law can state claims about '(ArrayList(VerifyFnObligation).new)'
    --> tests/internal/verifier.test.yo:631:45
    |
631 |   mut(obls) := ArrayList(VerifyFnObligation).new();
    |                                             ^
```

CI runs the same file with `yo test` (the formal-verification job's
harness leg) and it passes.

## What is known

- The error is `check_spec_context_call`'s `Spec` arm
  (`src/evaluator/builtins/contracts.yo`): the call is evaluated in a
  specification context. Line 631 is in `_rp`, an ordinary helper that
  builds a `VerifyFnReport`; nothing about it is ghost.
- `_rp` is called only inside `assert(...)` arguments (lines 669–694).
  `assert` in a verification target is a proof site, and its arguments are
  evaluated with `ctx.spec_context = SpecContext.Spec`
  (`src/evaluator/exprs/dispatch.yo`, the bracket at about line 555);
  `yo check <file>` arms its file as a target. The working hypothesis is that
  `_rp`'s body is evaluated on demand from inside that bracket and inherits
  the context.
- Two reductions do **not** reproduce (both `check` with rc 0): a `main`
  whose `assert(mk() == usize(0), …)` calls a helper that builds an
  `ArrayList(i32)`, and a `*.test.yo` whose `test(...)` body asserts on a
  helper that pushes into an `ArrayList(i32)` in a `while` loop. So the
  trigger needs something more of the real file (its imports of
  `src/verifier/driver.yo`, the element type, or the order in which the file's
  top-level definitions are first evaluated).

## Fix

An `assert(...)` in the file a command names runs, so its arguments are now
evaluated in `SpecContext.Clause` and no longer in `Spec`
(`src/evaluator/exprs/dispatch.yo`, VERDICTS-129 item 5). A contracted call made
while they are evaluated, in a helper's body evaluated on demand too, is
allowed there; it is E0928 only when the assert itself cannot run.
`yo check tests/internal/verifier.test.yo --std-path ./std` exits 0 with the
tree's compiler (2026-12-23, macOS arm64). The reduced form, an `assert` on a
contracted function, is row 20 of
`tests/cli-cases/a-clause-that-never-runs-cannot-call-a-contracted-function`.
