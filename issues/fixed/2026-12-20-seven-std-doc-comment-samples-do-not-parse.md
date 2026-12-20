# Seven std doc-comment samples do not parse (`scripts/check-doc-blocks.py` on develop)

**Severity:** S3 — the code samples `yo doc` renders from these `///` and `//!` comments are programs the compiler rejects, and no workflow or script runs the checker that reports them.

- Filed: 2026-12-20 while gating the develop fix #2570. Measured with each head's own CI-built stage 1: `1a2776f72a` (run 50528759392) and the head before it, `e23841df09` (run 50508325753). Both report the same seven.
- Status: fixed 2026-12-20 (`v0291/docsamples`, v0.2.91).

## Symptom

On develop, in a checkout with a stage 1 built from it:

```bash
python3 scripts/check-doc-blocks.py --yo <stage-1 binary>
```

```text
doc blocks checked: 172
  PARSE  std/build.yo:8  does not parse (E0007)
  PARSE  std/build.yo:411  does not parse (E0007)
  PARSE  std/build.yo:467  does not parse (E0007)
  PARSE  std/build.yo:518  does not parse (E0007)
  PARSE  std/encoding/error.yo:7  does not parse (E0003)
  PARSE  std/http/client.yo:989  does not parse (E0007)
  PARSE  std/http/client.yo:1012  does not parse (E0007)
parens nits: 0   parse failures: 7
```

Exit code 1. The checker runs `yo check` once per block (943 s on this box).

Each block, checked alone with the same compiler:

| Blocks | What the sample writes | The diagnostic |
| --- | --- | --- |
| `std/build.yo` 8, 411, 467, 518 | a record as a bare `{ name : "strip", … }` | `error[E0007]: `{ ... }` is a block, and a block separates statements with `;`. A record literal is written `.{ a, b }` |
| `std/http/client.yo` 989, 1012 | `io.await(fetch("http://example.com", io), { io, exn })` | the same E0007, at `{ io, exn }` |
| `std/encoding/error.yo` 7 | `err : Result(unit, EncodingError) = .Err(EncodingError.OddLength(len : usize(5)));` | `error[E0003]: Adjacent different operators need parentheses to clarify grouping (near :). Parenthesize the annotated binding: (name : Type) = value.` |

The first one, as its comment writes it:

```yo ignore
build :: import("std/build");

mod :: build.module({ name : "default" }); // a [modules] entry of yo.toml
exe :: build.executable({ name : "my-app", root : "./src/main.yo" });
```

## Cause

Each sample was written for a syntax that a later decision removed, and nothing re-checks the samples: `scripts/check-doc-blocks.py` is named by no workflow and no script (`issues/fixed/2026-12-17-scripts-check-doc-blocks-py-is-run-by-nothing.md`), and `yo fmt --check` passes over `std/` with these comments in place, so it does not parse a sample inside a doc comment.

- A bare `{ ... }` value is a block since the brace-groups decision (`plans/reference/BRACE_BLOCKS.md`); a record is `.{ ... }`. `docs/en-US/BUILD_SYSTEM.md` already shows `build.executable(.{ ... })`.
- The handler record `{ io, exn }` went with effects (`plans/backlog/ERRORS_AS_VALUES.md`, E-5): a failure is a `Result` passed on with `try`.
- An annotated binding followed by `=` is parenthesized: `(name : Type) = value`.

## Fix

The seven samples were rewritten in place, comment lines only:

- The four build-file samples (`std/build.yo`) spell the record `.{ ... }`; the `build.doc` one names its format enum through the import (`build.DocFormat.Markdown`), as `docs/en-US/BUILD_SYSTEM.md` already does.
- The two `fetch` samples pass the `Result` on with `try`, the module's own spelling (`resp := try(io.await(fetch_with("http://example.com/api", &opts, io)));`), and match the declared signatures (`&opts`, the template body's `.as_str()`).
- The `EncodingError` sample parenthesizes the annotated binder: `(err : Result(unit, EncodingError)) = .Err(EncodingError.OddLength(len : usize(5)));`.

Each rewritten shape was verified to type-check against the tree's `std` with a stage 2 built from develop (the `fetch` statements inside a `Result`-returning body, as `try` requires), and `yo fmt --check` passes over the three files (a doc comment's blocks are formatted with the file). The checker itself is now a gate: one step of test.yml's `test` job runs `python3 scripts/check-doc-blocks.py --yo "$S1" --jobs 4` over the stage-2 candidate (`issues/fixed/2026-12-17-scripts-check-doc-blocks-py-is-run-by-nothing.md`).

## Test

`python3 scripts/check-doc-blocks.py --yo <stage 1>` printed `parse failures: 0` (173 blocks) and exited 0 on the branch, where the pre-fix tree reported the seven above; the CI step runs it on every PR, and a block that does not parse fails it (verified locally: a scratch block with E0007/E0008 makes the script exit 1).
