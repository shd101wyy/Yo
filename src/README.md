# The Yo compiler

The compiler is written in Yo and compiles itself. It reads Yo and writes LLVM IR with a little C beside it, or C11
alone (`backend.yo` says which); the bundled toolchain or a C compiler of the system turns that into a binary. How to build, test and gate a change is in [`AGENTS.md`](../AGENTS.md) and
[`testing.instructions.md`](../.github/instructions/testing.instructions.md); how it was bootstrapped is in
[`BOOTSTRAPPING.md`](../plans/archive/BOOTSTRAPPING.md).

## Core

| Path | Role |
| --- | --- |
| `main.yo` | The root: the compiler's heap (`global_allocator`, per target) and `main` |
| `main-system.yo` | The root on the C library's heap; the portable `yo.c` is emitted from it |
| `cli.yo` | CLI entry point and subcommand dispatch (`cli_main`) |
| `lexer.yo`, `token.yo`, `parser.yo`, `expr.yo` | Tokens → AST; `expr.yo` holds the node types and builtin keyword constants |
| `expr-info.yo` | `ExprInfo`: the per-expression side table the evaluator fills and codegen reads |
| `lowering-records.yo` | The concrete type of a function's opaque result, which the evaluation of its body tells and the C prototype needs |
| `expr-traversal.yo` | Read-only walks over the AST |
| `env.yo` | The evaluator's scopes: `Environment`, `Frame`, `Variable` |
| `value.yo`, `function-value.yo` | `EvalValue`, the compile-time values |
| `func-id.yo` | `FuncId`: a function's id, one text that its value and every table keyed by a function share |
| `pattern.yo` | The pattern IR behind `match` |
| `types/` | Type values: creation, substitution, compatibility, flow, interning |
| `fork.yo` | A copy of the process with everything it has evaluated, for `yo build --watch` and `YO_TEST_FORK` |
| `std-image.yo`, `image-heap.yo`, `image-region.yo`, `image-padding.yo` | The image of the evaluated std (`YO_IMAGE`): writing, checking and mapping it; clearing the padding in it; the compiler's heap on Linux, which puts every block in one region while an image is written |
| `module-variables.tsv` | The class of every module variable of `src/` and `std/`, which the image reads (`scripts/check-module-variables.py`) |
| `constant-object.yo` | Which object of the program a compile-time constant is |
| `debug-info.yo` | Whether the compile was asked for debug information (`-g`) |
| `module-manager.yo` | Demand loader, cached prelude env, shared codegen `ExprInfoTable`, std-path resolution |
| `error.yo`, `diagnostics.yo`, `diagnostics-registry.yo` | Structured errors, their renderers, and the `yo explain` texts (en, zh-CN) |
| `utils.yo`, `logger.yo`, `naming-checker.yo` | Shared helpers |
| `source-display.yo` | The path of a source file as a program prints it |
| `asm-registers.yo` | The registers an `asm` operand may name, per architecture: read by the evaluator's checks and by the C printer |

## Evaluator, verifier, codegen

| Path | Role |
| --- | --- |
| `evaluator/exprs/` | Evaluation and type checking, one file per kind of expression; `dispatch.yo` routes |
| `evaluator/calls/` | Calls: overloads, specialization, trait dispatch |
| `evaluator/builtins/` | Compiler builtins (`derive`, `gen`, `consume`, …) |
| `evaluator/types/`, `evaluator/values/` | Type constructors and unification (`synthesizer.yo`); values and `impl` |
| `evaluator/trait-checking.yo` | Whether a type implements a trait |
| `evaluator/utils.yo` | Moves, borrows, origins, branch joins |
| `evaluator/memory-safety.yo` | The unsafe gate |
| `evaluator/error-enum.yo` | The declared error enum that E0935 and E0642 print |
| `evaluator/effects/`, `ctfe/`, `async/`, `shared/` | Mutation summaries, compile-time execution, the graph of awaits, what the body of a generator holds |
| `evaluator/yir-build/` | The lowering of an evaluated body to YIR ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md)), run from `evaluate_begin_expression`; `YO_YIR=dump\|dump:<name>` prints it: `kinds.yo`, what it makes of each builtin call head (`scripts/check-yir-kinds.sh`); `walk.yo`, the lowering context every family imports; `places.yo` and `drops.yo`, places, blocks and where a local dies; `static-data.yo`, what a body's statics hold; `build.yo`, the hook, the knob, the dispatch and the checks of a built body; one file per family of forms |
| `evaluator/context.yo`, `index.yo`, `module-loader.yo` | The evaluation context, the entry point, the module cache for `check` |
| `yir/` | YIR itself ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md)): `body.yo`, the tables of a body; `graph.yo` and `liveness.yo`, its control flow and where a place is still used; `dump.yo`, its text; `validate.yo`, the rules V1 to V13; `erase.yo`, a body without some of its checks; `unseen.yo`, what a statement does in C that the body does not show |
| `verifier/` | The count of clauses nothing checks (`unchecked_clause_ids`, `driver.yo`), and contract proofs, which only `tests/internal/verifier*.test.yo` reach (PROOF_KERNEL K0): `terms.yo` (VC IR), `vc.yo`, `encode.yo` (SMT-LIB 2), `z3.yo`, `driver.yo` ([`FORMAL_VERIFICATION.md`](../plans/backlog/FORMAL_VERIFICATION.md)); `prove.yo` and `yir/`, the proofs that `--report` prints, from obligations read off YIR; `erasable.yo`, which proved checks a build may leave out |
| `verifier/lean/` | An obligation proved by `kernel/`, for `verifier/prove.yo` and `tests/internal/verifier-lean*.test.yo`: `graph.yo` and `data.yo` (a query as nodes over integers and truth values), `search.yo`, `simplex.yo`, `num.yo` (linear integer arithmetic; its answer is a certificate), `nat.yo` (natural numbers, without heap below 2^128), `model.yo` (the value of each node for given numbers, by which the search stops at a counterexample), `emit.yo` (the proposition over Lean core and the proof term), `prove.yo` (`Prover.shipped`, `Prover.prove`), `slice.yo` (the sha256 of `std/spec/lean-slice.ndjson`, which it proves on, and the theorems that file states). The certificate's checker and its soundness proof are `scripts/lean-slice/Yo/Lia.lean` ([`PROOF_KERNEL.md`](../plans/backlog/PROOF_KERNEL.md), KS) |
| `kernel/`, `kernel-command.yo` | `yo kernel check`: a proof kernel for Lean 4's type theory, over Lean's exports: `json.yo` and `reader.yo` (the export format), `store.yo`, `level.yo`, `subst.yo` (hash-consed terms), `env.yo`, `check.yo` (types, reduction, conversion), `numeral.yo` and `native.yo` (the operations on naturals, and what must hold before they are computed), `inductive.yo`, `nested.yo` and `block.yo` (inductive types and the recursors derived from them), `quot.yo`, `driver.yo`, `compare.yo` (whether one checked export is part of another) ([`PROOF_KERNEL.md`](../plans/backlog/PROOF_KERNEL.md), K2) |
| `emitter.yo` | The header, declaration and code buffers |
| `layout/` | What each type holds in memory, as data (`shape.yo`, which the C printer prints its declarations from), and its size, alignment and offsets on a target (`layout.yo`); where its padding and its owned blocks lie (`padding.yo`). `YO_LAYOUT_CHECK=1` asserts them in the emitted C; `scripts/check-layout.sh` checks every target |
| `codegen/codegen-c.yo` | The C program around the bodies: `functions/` (which functions there are, prototypes, vtables, drop glue), `types/` (declarations), `exprs/` (what C needs beside a body: futures and generators, spawn wrappers, the end of a value, compile-time values), `utils/` (the C spelling of a type, a name and a member), `constants.yo` (the builtins that are written inline). `functions/ffi-checkers.yo` checks each `c_include` declaration against its header; `types/layout-check.yo` and `functions/abi-check.yo` are the knobs `YO_LAYOUT_CHECK` and `YO_ABI_CHECK` |
| `codegen/async/` | An await's suspension, a task's resume and abort, and the per-platform I/O runtimes |
| `codegen/parallelism/` | The thread runtime |
| `codegen/c/allocator-debug.yo` | The heap behind `yo test --allocator debug` |
| `codegen/chunk-assembly.yo`, `unit-declarations.yo`, `unit-locals.yo` | The C in several units: which function goes where, the declarations a unit carries, the names of its hidden locals |
| `codegen/yir/` | The C printer of a lowered body, one function at a time ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md) §14.4 step 2): `core.yo` (the rules of the directory and what a printed value, place and local are), `names.yo` (`CNames`, all it asks of the C program; `context.yo` answers from the codegen context), `printer.yo` (locals, regions, statements), `places.yo`, `constants.yo`, `values.yo`, `ops.yo`, `casts.yo`, `calls.yo`, `starts.yo` (the literal, the start and the waits of a future in an ordinary body; `future-names.yo` answers what it asks of the program), `asm.yo`, `collect.yo` (what a body reaches), `agree.yo` (each value has the type of its place, by the C names of the types: E1511), `steps.yo` (what the step of a body that suspends has: its places, the dispatch on its state, a suspension, the end), `switch.yo` (each function's body, by this printer or the LLVM one, and the counts) |
| `codegen/shared/` | What the two printers of lowered bodies both read, as data and no text: `prototype.yo` (a function's C parameters), `unprinted.yo` (the reasons a body is left to another printer), `const-text.yo` (what a constant's text says), `c-text.yo` (C text that needs no type), `step.yo` (the frame of a suspended body: its fields, the numbers of its states, what each holds) |
| `backend.yo`, `backend-options.yo` | Which backend a program gets (`--backend`, else `YO_BACKEND`, else the default of the target: LLVM for Linux, macOS and Windows, C elsewhere); what `--backend llvm` does not go with (E1507 to E1509), and the C compiler that reads its IR |
| `codegen/llvm/` | The LLVM backend ([`LLVM_BACKEND.md`](../plans/backlog/LLVM_BACKEND.md)) (`../backend.yo` says which backend a program gets; `driver.yo`: the module, and what the C unit defines for it; `units.yo`: the module as several files; `debug.yo`: what `-g` adds): `writer.yo` (the interface a printer builds a module through; it refuses a misuse), `text.yo` (the module as IR text, and the spellings by clang version), `places.yo` (where a body's values are, by the numbers of `layout/`), `data.yo` (the bytes of a static), `ops.yo` (constants, operators, conversions, aggregates, checks), `calls.yo` (how a value crosses a call), `boundary.yo` (what only C can say, as functions of the C unit), `probe.yo` (what only a header says of a type, asked of the C compiler), `asm.yo` (an `asm` as LLVM's inline assembly), `control.yo` (one body as one function), `suspend.yo` (the frame of a generator or a coroutine, its step, `next` or `resume`, and `drop`; the step of a task), `abi.yo` (the C signature of a function, with the rules of a family in `abi-x86-64.yo`, `abi-aarch64.yo`, `abi-windows.yo` and `abi-wasm.yo`, and what they share in `abi-parts.yo`; `scripts/abi-oracle.sh` checks them with `abi-unit.yo`) |

## Subcommands and tools

| Path | Role |
| --- | --- |
| `build-runner.yo`, `input-record.yo` | `yo build`: the build DAG, its scheduler, and what a compile read |
| `c-library.yo` | What a `build.c_library` is made from, and which words of `--cflags` name files; `run_c_library_cmd` in `cli.yo` compiles it (`yo __c-library`) |
| `manifest.yo`, `resolver.yo`, `fetch.yo`, `lock-file.yo`, `cache.yo`, `install-command.yo`, `toml-edit.yo`, `rewrite-file.yo` | `yo.toml`, `yo.lock` v3, the content-addressed store; `yo add`, `remove`, `install`, `update`, `cache`; replacing a file of the user's without losing it |
| `check-watch.yo` | `yo check --watch` |
| `build-copies.yo`, `shared-cache.yo` | The rounds of `yo build --watch`; the objects and finished builds that all checkouts of a machine share |
| `test-harness.yo` | The program `yo test` compiles: a batch of a file's tests, or several files in one binary (`--together`) |
| `formatter.yo` | `yo fmt` |
| `lsp/` | `yo lsp` |
| `doc/`, `doc-command.yo`, `context-command.yo` | `yo doc`; `yo context` |
| `fix-generic-bounds.yo` | `yo fix --generic-bounds` (the other migrations are in `cli.yo`) |
| `unused-imports.yo` | The `unused import` warning and `yo fix --unused-imports` |
| `unsafe-report.yo`, `public-safe-report.yo` | `yo unsafe-report`, `yo public-safe-report` |
| `toolchain.yo`, `xz.yo` | The bundled C toolchain ([`BUNDLED_TOOLCHAIN.md`](../plans/backlog/BUNDLED_TOOLCHAIN.md)): where it is, its flags for a target, the fetch and its check, `yo toolchain`; a decoder for its `.tar.xz` |
| `cc-answers.yo` | What a C compiler says of itself: version, linker, library directories; each asked once |
| `gcc-fault.yo` | The warning for a gcc that can make wrong code of the C |
| `init.yo`, `cli-lang.yo`, `version.yo`, `version-cache.yo`, `pkg-config.yo`, `target.yo`, `sanitizer.yo` | `yo init`, `--lang`/`YO_LANG`, `.yo-version`, the release-bundle cache, pkg-config, target triples, `--sanitize` |

The compiler's own tests are in `tests/internal/`. Each file compiles the compiler, so put the files you need in one
binary: `yo test <file> <file> … --together`.
