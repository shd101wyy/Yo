# A compile with `--report` prints no function from its lowered body

**Severity:** S3 — `yo compile --report` and `yo build --report` under `YO_EMIT_VIA=yir` or `auto` say nothing and build the program by
the old emitter. It becomes a wrong build the day that emitter is gone (v0.2.99).

Found 2026-12-30 by reading, then run on Linux x86_64 with a compiler of v0.2.97's fourth batch.

## Reproducer

```bash
YO_EMIT_VIA=yir yo compile a.yo --report -o a
```

```text
[emit] yir: printed 0 of 0
[emit] yir: no body names 86 functions without a lowered form
```

Without `--report` every function of the same file is printed from its lowered body. Under `yir` a function that is left must be an
error, and here none was reported.

## Root cause

`_prove_kept_bodies` (`src/cli.yo`) took the kept bodies out of the table that codegen prints from and dropped them. For codegen
each function then had no entry, which reads as a body that nothing evaluated, and under `yir` such a function is an error only when a
lowered body names it. With no lowered body there was nobody to name it.

A second fault behind it: with a printer of lowered bodies on, an entry keeps a hash in the place of the instance's text, so
the report did not say the types of a generic function and its proved set had another name.

## Fix

The report gives the entries back (`yir_give_back`, `src/evaluator/yir-build/build.yo`), and a run that proves keeps the instance's
text. Test: `tests/cli-cases/compile-report-prints-from-the-lowered-bodies`.
