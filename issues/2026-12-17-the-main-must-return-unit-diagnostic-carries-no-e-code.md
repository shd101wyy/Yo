# The `"main" must return unit` diagnostic carries no E-code

**Severity:** S3 — the one diagnostic a program meets when it writes `main` the way every other function with `try` is written has no code, so `yo explain` cannot expand it, `--format json` consumers cannot key on it, and an agent has only the sentence to match.

**Status:** OPEN. Found 2026-12-17 while probing Silk's `main` (`plans/backlog/SILK_ADOPTION_CANDIDATES.md` §8, F1, probe `p8`). Whether `main` should be allowed to return a `Result` is a separate question (that study's SK5); this doc is only about the diagnostic as it is today.

## Reproducer

`issues/repros/2026-12-17-the-main-must-return-unit-diagnostic-carries-no-e-code.yo`:

```yo
{ println } :: import("std/fmt");

ConfigError :: enum(Missing, Bad(code : i32));

load :: (fn(x : i32) -> Result(i32, ConfigError))(
  cond((x == i32(0)) => .Err(.Missing), true => .Ok(x))
);

main :: (fn() -> Result(unit, ConfigError))({
  v := try(load(i32(0)));
  println(`${v}`);
  .Ok(())
});
export(main);
```

```
$ yo check tmp/fixme.yo --std-path ./std
error: "main" must return unit, but this one returns Result(unit, ConfigError). The entry point's result is discarded — it can never become the process exit status. Write `-> unit` and call `exit(code)` from "std/process" to set a status.
  --> fixme.yo:9:45
  |
9 | main :: (fn() -> Result(unit, ConfigError))({
  |                                             ^^^^^
yo: error: check: 1 file(s) failed evaluator coverage
```

The heading is `error:` where a coded diagnostic reads `error[E0xxx]:`. The same file with `try` in a `-> unit` body is coded (E0934, probe `p8b`), so the omission is this site's alone.

## Root cause

`src/module-manager.yo:2824` builds the error with `format_error_message(...)` and returns it as `.Err(dyn(Box.new(...)))`. Its neighbour in the same file (`src/module-manager.yo:2760`, the E0936 cycle error) wraps the message in `with_code(..., E_…)` with a constant from `src/diagnostics.yo`; this site has no constant to wrap it in (the registry ends at `E0966` and none names the entry point's result).

## Fix direction

- Add `E_MAIN_RESULT_NOT_UNIT` to `src/diagnostics.yo` (the next unused `E09xx`), wrap the message in `with_code`, and add the `yo explain` entry in both languages.
- The `tests/cli-cases/explain-list` golden gains the code.
- If SK5 is adopted (`main` may return `Result(unit, E)`), this diagnostic is relaxed for that shape, not deleted: `-> i32` and the rest stay rejected, and the code is still needed.

## Test

Lands with the fix:

- the repro above under `issues/repros/` is the failing case: it must print `error[E0xxx]` and not the bare `error:`;
- `tests/cli-cases/check-main-must-return-unit` already pins the sentence (`must return unit`, rc 1); the fix re-records its golden with the code and extends it with `yo explain E0xxx`.
