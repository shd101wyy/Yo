# The observer-callee memo raised `check src/main.yo`'s RSS past the ratchet

**Severity:** S3: no wrong result. The evaluator memory ratchet (`scripts/bootstrap/memory_ratchet.sh`) failed on develop, and the v0.2.88 cut waits for a green battery.

Found by develop's "Evaluator memory ratchet (rss)" job on `913dfa6b2` (test.yml run 48997670963): stage-2 `check src/main.yo` reached a max RSS of 2,733,328 kB. The limit is 2,692,109 kB (the baseline 2,447,372 kB + 10%). The job measured 2,664,272 kB on `5fa8c8fd3` (GCM-4), the commit before LH-2 part B (#2456).

## Reproducer

```sh
# CI's bootstrap-stage2 binary of each run, mimalloc-linked; a worktree at each commit
/usr/bin/time -v <stage-2> check src/main.yo --std-path ./std
```

CI's own stage-2 binaries of the two runs, on the lane's Linux box:

| Commit | Max RSS | Wall |
| --- | --- | --- |
| `5fa8c8fd3` (GCM-4) | 2,755,232 kB | 18:07 |
| `913dfa6b2` (#2456 LH-2 part B, #2457) | 2,844,440 kB | 17:38 |

One locally built stage-2 binary of `913dfa6b2` with the hook switched off by a temporary environment variable: 2,743,348 kB. The same binary with the hook on: 2,825,068 kB. The hook costs 82 MB.

## Root cause

LH-2 part B (VERDICTS-114 F2) added `note_observer_function_verdict` to `summarize_function_bodies` (`src/evaluator/effects/mutation-summary.yo`). E0637 checks what an observer's implementation calls, transitively; under `check` a callee of another module has no ExprInfo left to read (each module's table dies with it), so the hook judged every function a module offers to the summaries, while the module's table was alive, and kept the verdict for the rest of the run. That is every definition, every `impl` member and every specialization each of the several hundred modules of `src/` and `std/` mints. No member of a std trait is an observer, so none of those verdicts is ever read.

The first attempt kept the hook and made each memo entry one short step. It recovered 15 MB of the 82 (2,829,576 kB), so the cost is the number of entries, not only the length of the reason strings. How the 82 MB splits between the entries and the walk's own allocations was not measured.

## Fix

An observer's callee is judged when E0637 reaches it, and only then (`46c33ad7c`, `ca519980e`):

- `summarize_function_bodies` takes no observer verdict. It still takes the two summaries the later walks read, the D1 reach verdict and the parameter mutation mask.
- `reject_observer_member_form` walks the observer's implementation as before. For each callee it meets, `_observer_function_verdict` judges the callee's body: through its ExprInfo when the body was evaluated into the table at hand, otherwise through its names. The names resolve in the environment the callee's module keeps for its finished walk (`finished_walk_for`, `module_walk_force_env`) or, for a generic `impl`'s member, in the `impl`'s, and the callee's own type binders and parameters are locals of the body.
- A walk by name resolves what a name can tell, as an evaluated body's walk does: a builtin type name applied to a value is a conversion, a leading-dot path is an enum variant, the list model's reads are known by the receiver's type or by the callee's own `self` slot, and a called parameter is judged by its declared slot (`issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-conversion.md`). Two later rounds closed what the names still missed: a variant qualified by its enum or by a generic enum's type constructor, and a type applied to its type arguments (`issues/fixed/2026-12-13-a-callee-judged-by-its-names-is-e0637-for-a-type-qualified-variant.md`). A name that still resolves to nothing is an error, as before.
- Each verdict is memoized by function id and body as one step: whether the body is allowed, its own reason, and the callee whose verdict continues the reason. `_observer_why_text` assembles the whole reason from the memo when E0637 is reported.

E0637's verdicts and messages are those of the hook for every body the walk evaluates. A body it judges by name can know less than an evaluation: the type of a `:=` local or of a field read is not available to it, and such a callee fails closed.

## Tests

- The memory ratchet: stage-2 `check src/main.yo`, before and after (the numbers are in the PR that closes this).
- `tests/cli-cases/an-observer-calling-an-impure-function-is-e0637` keeps its golden for the impure observer and runs, before it, the programs that exercise the walk by name: a helper of another module that converts, reads a list, builds an enum value (non-generic, generic by its type constructor, a `Result`, a user generic enum), applies a type constructor, or has a parameter spelled like a module-level mutable loads; a pure closure through `map_or` loads. The checks that must fail are each their own case, whose only command is that check: a function value (`an-observer-callee-passing-a-function-value-is-e0637`), an impure chain across two modules (`an-observers-impure-chain-across-modules-is-e0637`), an impure closure through `map_or` (`an-observer-callee-passing-an-impure-closure-to-a-generic-method-is-e0637`), and an impure closure through `map(..).unwrap_or(..)` (`an-observer-callee-chaining-a-map-then-unwrap-or-to-an-impure-closure-is-e0637`).
- `tests/cli-cases/observers-form-and-run-time` keeps its golden.
- `tests/internal/verifier-trait-variance.test.yo`'s E0637 tests.
