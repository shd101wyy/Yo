# A failed `requires` at run time prints the clause's location, not the call that violated it

**Severity:** S3 — the trap message points at the callee's signature, which is the same line for every caller, so the reader must find the violating call by other means.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F6).
- Status: open. Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`, compiled and run.

## Reproducer

`tmp/fixme.yo` (probe `m2.yo`):

```yo
half :: (fn(x : i32, requires(x > i32(0))) -> i32)(x / i32(2));
main :: (fn() -> unit)({
  _ := half(i32(-4));
});
export(main);
```

`yo check` accepts it (the constant violates the clause, which is the verifier's to prove, and the question about deciding such a clause at the call is `issues/questions/2026-12-17-should-a-requires-over-compile-time-values-be-decided-at-the-call.md`). `yo compile tmp/fixme.yo --std-path ./std -o fixme && ./fixme`:

```text
requires failed: x > i32(0) (at tmp/mojo/m2.yo:2:33)
run rc=134
```

Line 2 column 33 is the `requires(...)` clause in `half`'s signature; the call is at line 4.

## Root cause

The entry assert is spliced into the callee's body (`src/evaluator/builtins/contracts.yo:5429`, `_build_assert_call(..., "requires failed", ...)`) with the clause's own token as its location, and the assert's message formatter reports that token. A callee body has no handle on its caller's location.

## Fix direction

Pass the call site to the assert: either as a hidden location parameter of a function that has a `requires` (the way `SourceLocation` is threaded elsewhere, VERDICTS-108 §4), or by reporting the caller's frame in the trap message (`requires failed: x > i32(0), called at m2.yo:4:8`). The clause's own location stays as a second line.

## Test

Lands with the fix: a `tests/cli-cases/` case for the program above whose golden carries both locations and rc 134.
