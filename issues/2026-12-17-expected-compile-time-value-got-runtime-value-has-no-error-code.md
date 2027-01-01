# "Expected compile-time value for … Got runtime value." has no error code

**Severity:** S3 — a common mistake (`::` over a runtime expression) is reported with no `E`-code, so `yo explain` has nothing to say and the machine-readable diagnostic has an empty `code`.

- Filed: 2026-12-17 from the Roc study (`plans/backlog/ROC_ADOPTION_CANDIDATES.md` §9, F2).
- Status: open for the `comptime-list` messages and for the echoed text. The `::` binding of the title has the code E1111 since v0.2.99, with a page in `yo explain`.
- Reproduced 2026-12-17 on the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`).

## Reproducer

`tmp/fixme.yo`:

```yo
{ Regex } :: import("std/regex");
ok :: Regex.new("a+b").is_ok();
comptime_assert(ok, "the pattern parses at compile time");
main :: (fn() -> unit)({});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (probe file `roc_f2.yo`):

```text
error: Expected compile-time value for "ok".
Got runtime value. Please consider using ":=" instead of "::":
((Regex.new)("a+b").is_ok)()
  --> tmp/roc_f2.yo:2:1
  |
2 | ok :: Regex.new("a+b").is_ok();
  | ^^
yo: error: check: 1 file(s) failed evaluator coverage
```

There is no `error[E....]` and no `help: run yo explain` line. The echoed expression is also the evaluator's re-printed form (`((Regex.new)("a+b").is_ok)()`), not the source text.

## Root cause

The message is built by `format_error_message` with no code at `src/evaluator/exprs/initialization-assignment.yo:3370` (the `rhs_has_no_ct_value && effective_is_compile_time_only` branch of a `::` binding). Sibling messages in `src/evaluator/builtins/comptime-list-fns.yo:504`, `:556`, `:683` ("Expected compile-time value for …") are uncoded in the same way.

## Fix direction

Give the `::`-over-runtime-value refusal its own code with an `yo explain` page that shows the `:=` repair and says which expressions are compile-time (a literal, a comptime function of compile-time arguments), and print the source text of the right-hand side. Sweep the comptime-list siblings in the same change.

## Test

Lands with the fix: a `tests/cli-cases/` case whose fixture is the program above, with a golden carrying the code, and an `yo explain` case for the new page.
