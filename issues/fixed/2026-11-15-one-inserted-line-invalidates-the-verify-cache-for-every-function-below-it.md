# One inserted line invalidates the verify cache for every function below it

**Severity:** S3 — a performance observation: after any edit that shifts lines, every obligation of every function further down the file is solved again, so the "warm" cost of verification is the cold cost for the file being edited.

Filed 2026-11-15 while estimating the cost of
[`plans/backlog/DEFAULT_ON_VERIFICATION.md`](../plans/backlog/DEFAULT_ON_VERIFICATION.md)
(§2.2). Measured with `yo 0.2.77`, Z3 5.1.0.

## Measurement

A module of 70 small contracted functions under `pragma(Pragma.Verify);`,
verified three times with `yo verify <file> --format json`; the summary's
`queries`, `cached` and `elapsed_ms`:

| Run | Queries | Cached | Solver time |
| --- | --- | --- | --- |
| first | 140 | 0 | 2,737 ms |
| second, file unchanged | 140 | 140 | 14 ms |
| third, after adding one comment line at line 2 | 140 | 0 | 3,253 ms |

Nothing a proof depends on changed between the second and third runs.

## Cause

The cache key is the sha256 of the query's SMT text (`verify_cache_key`,
`src/verifier/driver.yo`). The text names every variable through
`mangle_vc_name(ctx.fn_name, …)` (`src/verifier/vc.yo`), and `fn_name` is the
function id `fn@<path>:<row>`, so a variable is spelled
`__yo_vfn_std_encoding_json_yo_551_b`: the module path and the function's row
are part of every name. A function that moves down one line gets a different
query text and a different key.

The path has the same effect across machines: an entry file given by an
absolute path puts that path in the names (`fn@/tmp/…`), so a cache directory
copied to another checkout location misses.

## Fix

Name the variables of a query independently of where the function sits: by
the function's name within its module, or by an index local to the query,
with the `fn@<path>:<row>` id kept for the report only. The fix belongs to
DEFAULT_ON_VERIFICATION's S4, which also adds a per-function key (§5 item 6
there); a per-function key built from the same position-bearing text would
have this defect too.

## Test

The three-run sequence above as a `tests/internal` case, or a cli-case, over
a fixture of a few contracted functions: the third run must report every
obligation as cached.

## Resolution (2026-12-01, DEFAULT_ON_VERIFICATION S4-1)

The names were not only the variables'. A log of every script the solver
received over `tests/spec/fixtures/valid` (82 fixtures, 712 queries) found
five kinds of generated name with a position, a path or a process-wide
counter in it: the function id in variable names (`fn@<path>:<row>`, and
`law@<path>:<row>:<col>` for laws), enum datatypes named by their
declaration's module and position (`__yo_d…_Color_r0c9`), AST ids
(`__yo_for_idx_<id>`), generic sorts numbered by a run-wide counter
(`__yo_T_T_4290`) and ghost-function symbols. Renaming only the variables
would have left the other four.

So the fix renames by kind of token, not by kind of name:
`canonicalize_smt_names` (`src/verifier/encode.yo`) replaces every
`[A-Za-z0-9_]` run that contains `__yo_` with `__yo_c<k>`, `k` counting
names in order of first occurrence (a datatype tester `is-<ctor>` renames
with its constructor). The driver (`canonical_query`, `run_vc_query` in
`src/verifier/driver.yo`) hashes the renamed content for the key and sends
the solver the renamed script, with or without the cache, so a verdict is
a function of its key's text (G5); `restore_smt_names` gives a
counter-example, an unsat core or a solver message its own names back. The
report's `goal` and obligation names keep the `fn@<path>:<row>` id.

The same log found a second, related defect, filed and fixed alongside:
`issues/fixed/2026-12-01-a-verify-query-declares-every-generic-sort-and-list-datatype-the-run-walked-before-it.md`.

The test is `tests/internal/verifier-cache-keys.test.yo`: a module's keys,
computed solver-free from its walked obligations, are unchanged when a copy
with two lines inserted at the top is loaded from an absolute temp path
after a module that registers run-wide sorts.

Measured 2026-12-01 on the same 70-function module (the stage-1 binary of
`v0283/s4-1` against the v0.2.82 tree binary, Z3 5.1.0, fresh caches):

| Run | Before | After |
| --- | --- | --- |
| first | 140 queries, 0 cached, 8,968 ms | 140, 69 cached, 7,303 ms |
| second, unchanged | 140, 140, 26 ms | 140, 140, 21 ms |
| third, one comment line at line 2 | 140, 0, 9,458 ms | 140, 140, 20 ms |
