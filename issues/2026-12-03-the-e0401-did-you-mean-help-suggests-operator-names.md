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

## Second occurrence (2026-12-16, language-feature gap audit G8)

`_` in expression position, the spelling a reader expects for a hole (`add(i32(1), _)`), is the same E0401 with the same wrong help, reproduced on the tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`:

```yo
{ assert } :: import("std/assert");
add :: (fn(a : i32, b : i32) -> i32)(a + b);
main :: (fn() -> unit)({
  x := add(i32(1), _);
  assert(x == i32(1), "hole");
});
export(main);
```

```text
error[E0401]: Variable "_" not found.
   --> tmp/fixme.yo:10:20
   |
10 |   x := add(i32(1), _);
   |                    ^
help: did you mean "?"?
help: run `yo explain E0401` for more information
```

The `_` case needs its own help line, not only the candidate filter above: `_` is a pattern wildcard and a binder, never an expression, so the help should say "`_` is not an expression; name a binding" (a typed hole, N4 in `plans/backlog/LANGUAGE_FEATURE_CANDIDATES.md` "2026-12-16 gap audit", replaces the message once `todo()` exists). The cli-case of the Test section above gains a row for `_`.
