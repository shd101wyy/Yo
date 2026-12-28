# `yo build --watch` fails for good after one error in a function body

**Severity:** S2 — after a typo in a body, every later round fails with the old error, although the typo is repaired and a clean build succeeds; only a restart of the watch helps.

**Status:** fixed. Test: `tests/cli-cases/build-watch-recovers-from-an-error`.

Found 2026-12-28 by `yo build --watch` over a list of trees, each compared with a clean build. Before the repair
of `issues/fixed/2026-12-02-build-watch-passes-compile-twice-to-every-in-process-artifact-compile.md` no second
round of a watch built anything, so no release from v0.2.80 to v0.2.95 could show it.

## Reproducer

```yo ignore
// shape.yo, imported by main.yo
Shape :: enum(Dot, Line(n : i32));
size :: (fn(s : &Shape) -> i32)(match(s, .Dot => i32(0), .Line(n) => missing));
```

1. `yo build --watch` with `n.*` in place of `missing`: builds.
2. `missing`: `error[E0401]: Variable "missing" not found.`, as a clean build says.
3. `n.*` again: the round fails.

```
  load     fn@src/shape.yo:2 [verify+] — the body did not load, so nothing runs it: body's definition-time evaluation failed (swallowed at load): error[E0401]: Variable "missing" not found.
```

A `match` without one of its cases (E0607) does the same, and so does an error in the root module.

## Root cause

`g_verify_def_eval_failures` (`src/evaluator/builtins/contracts.yo`) holds, by file and row of the function, why
a body did not evaluate. `_run_contract_verification` (`src/cli.yo`) fails the build of each function that is in
it. Entries were added and never removed: right in a process that compiles once, wrong in a watch. The tasks of a
round that ended before it drained them (`g_verify_tasks`, `g_spec_only_fns`) stayed as well, so an error in a
module that the program no longer imported still failed it.

Two more faults of the same kind were found with it, both in rounds that build after an edit:

- The artifact's stamp (`app.deps`) named only the files that the round had read, not those behind a cached module.
  An edit of such a file later gave `(cached: inputs unchanged, skipping compile)` and left the old program, and a
  plain `yo build` after it did too.
- The C differed from a clean build's in 6 rounds of 10 of a test project; one of them did not compile.

## Fix

A round is a `yo build` process of its own (`_run_watch_round`, `src/cli.yo`), with the arguments of the watch. Nothing
of an earlier round is left in it, so it is a clean build, its stamp included. The rounds in one process come back
when they give what a clean build gives, for every step that is compared.
