# E0403 with a single near-name candidate carries `"repair": null` and a span at the first character of the import

**Severity:** S3 — the diagnostic already knows the one name the author most likely meant, but `yo fix` reports "no machine-applicable repair" and the span is the whole import statement's first column, not the misspelled name.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §9, F2). The repair tier is `candidate` of FL-4 (`plans/backlog/AGENT_ONLY_POSITION.md`). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open.

## Reproducer

`lib.yo`:

```yo
/// The sum of `a` and `b`.
total :: (fn(a : i32, b : i32) -> i32)(a + b);
export(total);
```

`main.yo`:

```yo
{ println } :: import("std/fmt");
{ totl } :: import("./lib.yo");

main :: (fn() -> unit)({
  println(totl(i32(1), i32(2)));
});
export(main);
```

`yo check main.yo --std-path ./std` (the human form):

```text
error[E0403]: No member "totl" in the module. Its members: total.
Did you mean "total"?
  --> tmp/uni/p1/main.yo:2:1
  |
2 | { totl } :: import("./lib.yo");
  | ^
help: run `yo explain E0403` for more information
```

With `--error-format json`:

```text
{"code":"E0403","severity":"error","message":"No member \"totl\" in the module. Its members: total.\nDid you mean \"total\"?","span":{"file":"tmp/uni/p1/main.yo","row":1,"col":0,"end_col":1},"labels":[],"notes":[],"repair":null,"help":null,"rendered":"…"}
```

`yo fix --dry-run main.yo`:

```text
fix: tmp/uni/p1/main.yo has errors, but no machine-applicable repair was available — run `yo check tmp/uni/p1/main.yo` for the diagnostics
fix: dry run — nothing written
```

## Root cause

The message is built by `unknown_field_message` (`src/types/utils.yo:5405`), which computes the suggestion (`suggest_name`) and embeds it in text; the diagnostic's `repair` field is never set from it, and the error is positioned at the import expression's first token (`col` 0, `end_col` 1) rather than the member name inside the braces.

## Fix direction

When `suggest_name` returns one name, attach it as a `candidate`-tier repair that replaces the member name's span, and report the span of the name. `yo fix` applies `unique` repairs only (FL-4), so the JSON carries the candidate and `yo fix` still writes nothing without being told to; the repair is for the agent that reads the JSON.

## Test

Lands with the fix: a `tests/cli-cases/` case for the program above whose golden JSON has the `repair` object and the name's span, and an `yo fix --dry-run` golden stating the candidate.
