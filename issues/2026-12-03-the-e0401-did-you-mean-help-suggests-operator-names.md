# The E0401 "did you mean" help suggests operator names for an identifier

**Severity:** S3 — a misleading help line, no wrong accept or reject: an undefined identifier `k` gets `help: did you mean "?"?` and an undefined `fact` gets `did you mean "not"?`. The suggestion is never a repair and sends the reader to the wrong place; the error itself is correct.

- Filed: 2026-12-03, side finding of the design ruling on the SICP audit's local-definition issue (`2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.md`), which quotes the output. E0408 removes it from that one case only.
- Status: open.
- No duplicate: the only mention in `issues/` is the quoted output in the issue above.

## Reproducer

`issues/repros/2026-12-03-e0401-help-suggests-operator-names-for-an-identifier.yo`:

```yo
main :: (fn() -> i32)(k + i32(1));
export(main);
```

Expected: no suggestion, or one that is itself an identifier in scope within a small edit distance.

## Output

v0.2.82, 2026-12-03:

```text
error[E0401]: Variable "k" not found.
  --> issues/repros/2026-12-03-e0401-help-suggests-operator-names-for-an-identifier.yo:3:23
  |
3 | main :: (fn() -> i32)(k + i32(1));
  |                       ^
help: did you mean "?"?
help: run `yo explain E0401` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

With `fact` undefined (`2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.md`) the help reads `did you mean "not"?`.

## Root cause

`suggest_name` is fed `env_candidate_names(env)` unfiltered, so the operator and keyword bindings of the prelude (`?`, `not`, …) are candidates for any short identifier. The fix filters the candidate list to names that start like an identifier before the edit-distance ranking.

## Test

A cli-case (`tests/cli-cases/`) pinning the E0401 help for an undefined short identifier with no `did you mean` operator line; it fails before the fix.
