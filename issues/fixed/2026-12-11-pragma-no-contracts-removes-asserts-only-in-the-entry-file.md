# `Pragma.NoContracts` removes asserts only in the entry file

**Severity:** S3 — `pragma(Pragma.NoContracts);` is documented to erase a module's contract clauses, but it does so only in the file passed to `yo compile`: in an imported module, and in every file under `--no-verify` (which `yo test` uses), the asserts stay and fire (`ensures failed`, rc 134). The program is never less safe than written; the pragma just does not do what it says outside the entry file.

- Filed: 2026-12-11, from probe B of [`VERDICTS-110`](../../plans/verdicts/VERDICTS-110-verify-surface-before-0-3.md) ("What was measured").
- Status: fixed 2026-12-12 by deletion, DEFAULT_ON_VERIFICATION step SE Generation A (branch `v0289/se`, v0.2.89). Reproduced with `yo 0.2.86` on `origin/develop` `10b987a4d`.

## Reproducer

Three files under `issues/repros/`.

`2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file-entry.yo` (the pragma in the entry file):

```yo
pragma(Pragma.NoContracts);
{ println } :: import("std/fmt");

h :: (fn(x : i32, ensures(r == i32(7))) -> (r : i32))(x);

main :: (fn() -> unit)({
  v := h(i32(1));
  println(`h(1) = ${v}`);
});
export(main);
```

`2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file-lib.yo` (the pragma in an imported module):

```yo
pragma(Pragma.NoContracts);

h :: (fn(x : i32, ensures(r == i32(7))) -> (r : i32))(x);
export(h);
```

`2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file-main.yo` imports `h` from the `-lib.yo` file and has the same `main`.

`yo compile <file> -o /tmp/v110x && /tmp/v110x` (`yo 0.2.86`; the outputs name the probe's original file names):

| Compiled | Output | rc |
| --- | --- | --- |
| `-entry.yo` | `h(1) = 1` | 0 |
| `-main.yo` (pragma in the imported `-lib.yo`) | `ensures failed: r == i32(7) (at file:///tmp/v110p/lib_nc.yo:3:29)` | 134 |
| `-entry.yo` with `--no-verify` | `ensures failed: r == i32(7) (at b_entry.yo:4:29)` | 134 |

## Root cause

The mode dispatch that reads the pragma runs only for a verify target. `resolve_verify_mode` maps `Pragma.NoContracts` to `ignore` (`src/evaluator/builtins/contracts.yo:2259`), but `wrap_function_body_with_contracts` asks for the mode only inside `if(_is_verify_target(...), …)` (`contracts.yo:4242`). `yo compile` arms the entry file alone as a verify target (`src/main.yo:5719–5723`), and arms nothing under `--no-verify`. Every other module takes the runtime path and keeps its asserts. VERDICTS-105 measured the same entry-file-only reach for the two proving pragmas on `std/collections/array-list.yo`.

## Fix

Closed by deletion in DEFAULT_ON_VERIFICATION step SE Generation A (D14, v0.2.89): `Pragma.NoContracts` is gone from `std/prelude.yo` and `src/evaluator/builtins/pragma.yo`, with its `ignore` mode in `resolve_verify_mode` and the splice arm of `wrap_function_body_with_contracts` (`src/evaluator/builtins/contracts.yo`), and `tests/spec/pragma-no-contracts.test.yo` is deleted. Nothing replaces it: erasure is the build's (`yo compile --proved-checks keep|erase`), and no setting removes the assert of an unproved clause.

Regression test: the CLI case `tests/cli-cases/check-pragma-no-contracts-is-not-a-pragma` runs `yo check` on a file that starts with `pragma(Pragma.NoContracts);` and expects rc 1. Before the deletion the pragma was accepted and the check passed.
