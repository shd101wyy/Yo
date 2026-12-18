# An `io.await` with the wrong effect bundle passes `check`

**Severity:** S3: a check/compile divergence. `yo compile` rejects the program with a correct diagnostic, but `yo check` accepts it, so an agent that gates on `check` meets the error only at the later codegen gate.

**Retired 2026-12-08** with the effect row at E-6c (v0.2.86) of [`plans/reference/ERRORS_AS_VALUES.md`](../../plans/reference/ERRORS_AS_VALUES.md) (VERDICTS-96 §5; decided in `issues/fixed/2026-11-28-does-future-keep-an-effect-row.md`). Not fixed: the program cannot be written any more. A future's type has no row, `Future(T, E)` is an error (its second argument is an origin), and `io.await(f, e)` / `io.spawn(f, e)` are argument-count errors; a task runs under the `Io` that starts it.

**Status: RETIRED (E-6c).** Found 2026-10-03 while fixing the async-effects recipes' worklist example (agent-knowledge consolidation K0). **Measured on:** yo 0.2.49, `--std-path ./std`. Related, but a different shape: `issues/fixed/io-async-variant-inference-passes-check-but-fails-compile.md`.

## Symptom

Inside an `io.async` body whose bundle is `WalkCtx :: struct(io : Io, exn : Exception)`, a `read_dir` future is awaited with `ctx.io` instead of its own `{ io, exn }` bundle:

```rust
entries := ctx.io.await(read_dir(cur, ctx.io), ctx.io);
```

- `yo check`: evaluator OK.
- `yo compile --skip-c-compiler`: `error: Effect argument does not match the future's effect bundle:`.

## Expected

`check` reports the same "Effect argument does not match the future's effect bundle" error that `compile` does.
