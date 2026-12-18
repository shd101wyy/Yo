# A failed `comptime_assert` inside a comptime function reports the assert's own line and names no call site

**Severity:** S3 — a rejected program names the line of the check but not the call whose argument failed it, so a caller (a model reading `yo check` output) must search the program for every use of the function.

- Filed: 2026-12-17 from the Roc study (`plans/backlog/ROC_ADOPTION_CANDIDATES.md` §9, F1; RO14 literals checked at compile time).
- Status: open. Reproduced 2026-12-17 on the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
Method :: enum(Get, Post);
method :: (fn(comptime(s) : comptime_str) -> comptime(Method))(
  cond(
    (s == "GET") => Method.Get,
    (s == "POST") => Method.Post,
    true => {
      comptime_assert(false, "expected GET or POST");
      Method.Get
    }
  )
);
main :: (fn() -> unit)({
  m := method("PATCH");
  assert(match(m, .Post => true, .Get => false), "checked at compile time");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (probe file `roc_f1.yo`; the kebab-case module-name warning for that file name is left out):

```text
error[E0002]: expected GET or POST
  --> tmp/roc_f1.yo:8:7
  |
8 |       comptime_assert(false, "expected GET or POST");
  |       ^^^^^^^^^^^^^^^
help: run `yo explain E0002` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

Nothing names line 13, `method("PATCH")`, the call that passed the argument that failed the assertion. With `--format json` the diagnostic carries `"notes": []`.

Two smaller defects ride on the same report: the code is `E0002` (an expected-token parse code, `src/diagnostics.yo:168`), which `yo explain E0002` describes as a syntax error, and the primary text is the user's message alone.

## Root cause

`_throw_assert_failed` (`src/evaluator/builtins/comptime-assert.yo:42`) builds the error from the assert's own token and its message and returns it; the evaluator frame that is running the specialization (the call to `method` with `s = "PATCH"`) is not consulted. The JSON schema reserves `notes` ("`labels`/`notes`/`help` exist (empty for now) so the schema is stable when P3 fills them", `src/diagnostics.yo:1252`), so there is no note channel yet to carry a call site.

## Fix direction

A failed `comptime_assert` reached while specializing a comptime function adds a note at the outermost call whose arguments are all compile-time values ("in this call: `method("PATCH")`"), through the same `notes` channel P3 plans for every "instantiated here" case. The error gets its own code, so `yo explain` describes it.

## Test

Lands with the fix: a `tests/cli-cases/` case beside `compile-comptime-assert-in-fn-body` whose fixture is the program above, with a golden that shows the call-site line and the new code, and a `--format json` golden whose `notes` entry names line 13.
