# The Yo compiler

The compiler is written in Yo and compiles itself. It reads Yo and emits C11, which a system C compiler turns into a
binary. How to build, test and gate a change is in [`AGENTS.md`](../AGENTS.md) and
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
| `lowering-records.yo` | What only the C emitter knew, written by the evaluator for the lowering: a temporary's node, a function's concrete opaque result. `YO_CHECK_RECORDS` compares both with the emitter |
| `expr-traversal.yo` | Read-only walks over the AST |
| `env.yo` | The evaluator's scopes: `Environment`, `Frame`, `Variable` |
| `value.yo`, `function-value.yo` | `EvalValue`, the compile-time values |
| `func-id.yo` | `FuncId`: a function's id, one text that its value and every table keyed by a function share |
| `pattern.yo` | The pattern IR behind `match` |
| `types/` | Type values: creation, substitution, compatibility, flow, interning |
| `module-manager.yo` | Demand loader, cached prelude env, shared codegen `ExprInfoTable`, std-path resolution |
| `error.yo`, `diagnostics.yo`, `diagnostics-registry.yo` | Structured errors, their renderers, and the `yo explain` texts (en, zh-CN) |
| `utils.yo`, `logger.yo`, `naming-checker.yo` | Shared helpers |
| `asm-registers.yo` | The registers an `asm` operand may name, per architecture: read by the evaluator's checks and by both C printers |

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
| `evaluator/effects/`, `ctfe/`, `async/`, `shared/` | Mutation summaries, compile-time execution, suspension analyses |
| `evaluator/yir-build/` | The lowering of an evaluated body to YIR ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md)), run from `evaluate_begin_expression` under `YO_YIR=loans\|all\|dump\|dump:<name>`: `kinds.yo`, what it makes of each builtin call head (`scripts/check-yir-kinds.sh`); `walk.yo`, the lowering context every family imports; `places.yo` and `drops.yo`, places, blocks and where a local dies; `static-data.yo`, what a body's statics hold; `build.yo`, the hook, the knob, the dispatch and the checks of a built body; one file per family of forms |
| `evaluator/context.yo`, `index.yo`, `module-loader.yo` | The evaluation context, the entry point, the module cache for `check` |
| `verifier/` | The count of clauses nothing checks (`unchecked_clause_ids`, `driver.yo`), and contract proofs, which only `tests/internal/verifier*.test.yo` reach (PROOF_KERNEL K0): `terms.yo` (VC IR), `vc.yo`, `encode.yo` (SMT-LIB 2), `z3.yo`, `driver.yo` ([`FORMAL_VERIFICATION.md`](../plans/backlog/FORMAL_VERIFICATION.md)) |
| `verifier/lean/` | An obligation proved by `kernel/`, reached by `tests/internal/verifier-lean*.test.yo` alone: `graph.yo` and `data.yo` (a query as nodes over integers and truth values), `search.yo`, `simplex.yo`, `num.yo` (linear integer arithmetic; its answer is a certificate), `emit.yo` (the proposition over Lean core and the proof term), `prove.yo` (`Prover.shipped`, `Prover.prove`), `slice.yo` (the sha256 of `std/spec/lean-slice.ndjson`, which it proves on, and the theorems that file states). The certificate's checker and its soundness proof are `scripts/lean-slice/Yo/Lia.lean` ([`PROOF_KERNEL.md`](../plans/backlog/PROOF_KERNEL.md), KS) |
| `kernel/`, `kernel-command.yo` | `yo kernel check`: a proof kernel for Lean 4's type theory, over Lean's exports: `json.yo` and `reader.yo` (the export format), `store.yo`, `level.yo`, `subst.yo` (hash-consed terms), `env.yo`, `check.yo` (types, reduction, conversion), `numeral.yo` and `native.yo` (the operations on naturals, and what must hold before they are computed), `inductive.yo`, `nested.yo` and `block.yo` (inductive types and the recursors derived from them), `quot.yo`, `driver.yo`, `compare.yo` (whether one checked export is part of another) ([`PROOF_KERNEL.md`](../plans/backlog/PROOF_KERNEL.md), K2) |
| `emitter.yo` | The header, declaration and code buffers |
| `layout/` | What each type holds in memory, as data (`shape.yo`, which the C printer prints its declarations from), and its size, alignment and offsets on a target (`layout.yo`). `YO_LAYOUT_CHECK=1` asserts them in the emitted C; `scripts/check-layout.sh` checks every target |
| `codegen/codegen-c.yo` | C11 emission from a checked module; `exprs/`, `functions/`, `types/` by construct |
| `codegen/async/` | State machines and the per-platform I/O runtimes |
| `codegen/parallelism/` | The thread runtime |
| `codegen/c/allocator-debug.yo` | The heap behind `yo test --allocator debug` |
| `codegen/chunk-assembly.yo` | Chunked C output |
<<<<<<< HEAD
| `codegen/yir/` | The C printer of a lowered body, one function at a time, behind `YO_EMIT_VIA=auto\|yir` ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md) §14.4 step 2): `core.yo` (the rules of the directory and what a printed value, place and local are), `names.yo` (`CNames`, all it asks of the C program; `context.yo` answers from the codegen context), `printer.yo` (locals, regions, statements), `places.yo`, `constants.yo`, `values.yo`, `ops.yo`, `casts.yo`, `calls.yo`, `asm.yo`, `collect.yo` (what a body reaches), `steps.yo` (what the step of a `gen` or a `coro` has: its places, the dispatch on its state, a suspension, the end), `switch.yo` (which printer writes a function, and the counts) |
| `codegen/shared/` | What the two printers of lowered bodies both read, as data and no text: `prototype.yo` (a function's C parameters), `unprinted.yo` (the reasons a body is left to another printer), `const-text.yo` (what a constant's text says), `step.yo` (the frame of a suspended body: its fields, the numbers of its states, what each holds) |
| `codegen/llvm/` | The LLVM backend ([`LLVM_BACKEND.md`](../plans/backlog/LLVM_BACKEND.md)), reached by `tests/internal/llvm-*.test.yo`, and its `abi*.yo` by the knob `YO_ABI_CHECK`: `writer.yo` (the interface a printer builds a module through; it refuses a misuse), `text.yo` (the module as IR text, and the spellings by clang version), `places.yo` (where a body's values are, by the numbers of `layout/`), `data.yo` (the bytes of a static), `ops.yo` (constants, operators, conversions, aggregates, checks), `control.yo` (one body as one function), `abi.yo` (the C signature of a function, with the rules of a family in `abi-x86-64.yo`, `abi-aarch64.yo`, `abi-windows.yo` and `abi-wasm.yo`; `scripts/abi-oracle.sh` checks them) |
||||||| 3641250d81
| `codegen/yir/` | The C printer of a lowered body, one function at a time, behind `YO_EMIT_VIA=auto\|yir` ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md) §14.4 step 2): `core.yo` (the rules of the directory and what a printed value, place and local are), `names.yo` (`CNames`, all it asks of the C program; `context.yo` answers from the codegen context), `printer.yo` (locals, regions, statements), `places.yo`, `constants.yo`, `values.yo`, `ops.yo`, `casts.yo`, `calls.yo`, `asm.yo`, `collect.yo` (what a body reaches), `switch.yo` (which printer writes a function, and the counts) |
| `codegen/shared/` | What the two printers of lowered bodies both read, as data and no text: `prototype.yo` (a function's C parameters), `unprinted.yo` (the reasons a body is left to another printer), `const-text.yo` (what a constant's text says) |
| `codegen/llvm/` | The LLVM backend ([`LLVM_BACKEND.md`](../plans/backlog/LLVM_BACKEND.md)), reached by `tests/internal/llvm-*.test.yo`, and its `abi*.yo` by the knob `YO_ABI_CHECK`: `writer.yo` (the interface a printer builds a module through; it refuses a misuse), `text.yo` (the module as IR text, and the spellings by clang version), `places.yo` (where a body's values are, by the numbers of `layout/`), `data.yo` (the bytes of a static), `ops.yo` (constants, operators, conversions, aggregates, checks), `control.yo` (one body as one function), `abi.yo` (the C signature of a function, with the rules of a family in `abi-x86-64.yo`, `abi-aarch64.yo`, `abi-windows.yo` and `abi-wasm.yo`; `scripts/abi-oracle.sh` checks them) |
=======
| `codegen/yir/` | The C printer of a lowered body, one function at a time, behind `YO_EMIT_VIA=auto\|yir` ([`LOWERED_IR.md`](../plans/backlog/LOWERED_IR.md) §14.4 step 2): `core.yo` (the rules of the directory and what a printed value, place and local are), `names.yo` (`CNames`, all it asks of the C program; `context.yo` answers from the codegen context), `printer.yo` (locals, regions, statements), `places.yo`, `constants.yo`, `values.yo`, `ops.yo`, `casts.yo`, `calls.yo`, `asm.yo`, `collect.yo` (what a body reaches), `switch.yo` (which printer writes a function, and the counts) |
| `codegen/shared/` | What the two printers of lowered bodies both read, as data and no text: `prototype.yo` (a function's C parameters), `unprinted.yo` (the reasons a body is left to another printer), `const-text.yo` (what a constant's text says) |
| `codegen/llvm/` | The LLVM backend ([`LLVM_BACKEND.md`](../plans/backlog/LLVM_BACKEND.md)), behind `YO_BACKEND=auto\|llvm` (`driver.yo`: which backend writes a function, the module, and what the C unit defines for it): `writer.yo` (the interface a printer builds a module through; it refuses a misuse), `text.yo` (the module as IR text, and the spellings by clang version), `places.yo` (where a body's values are, by the numbers of `layout/`), `data.yo` (the bytes of a static), `ops.yo` (constants, operators, conversions, aggregates, checks), `calls.yo` (how a value crosses a call), `boundary.yo` (what only C can say, as functions of the C unit), `control.yo` (one body as one function), `abi.yo` (the C signature of a function, with the rules of a family in `abi-x86-64.yo`, `abi-aarch64.yo`, `abi-windows.yo` and `abi-wasm.yo`; `scripts/abi-oracle.sh` checks them) |
>>>>>>> origin/develop

## Subcommands and tools

| Path | Role |
| --- | --- |
| `build-runner.yo`, `input-record.yo` | `yo build`: the build DAG, its scheduler, and what a compile read |
| `manifest.yo`, `resolver.yo`, `fetch.yo`, `lock-file.yo`, `cache.yo`, `install-command.yo`, `toml-edit.yo`, `rewrite-file.yo` | `yo.toml`, `yo.lock` v3, the content-addressed store; `yo add`, `remove`, `install`, `update`, `cache`; replacing a file of the user's without losing it |
| `check-watch.yo` | `yo check --watch` |
| `formatter.yo` | `yo fmt` |
| `lsp/` | `yo lsp` |
| `doc/`, `doc-command.yo`, `context-command.yo` | `yo doc`; `yo context` |
| `fix-generic-bounds.yo` | `yo fix --generic-bounds` (the other migrations are in `cli.yo`) |
| `unsafe-report.yo`, `public-safe-report.yo` | `yo unsafe-report`, `yo public-safe-report` |
| `toolchain.yo`, `xz.yo` | The bundled C toolchain ([`BUNDLED_TOOLCHAIN.md`](../plans/backlog/BUNDLED_TOOLCHAIN.md)): where it is, its flags for a target, the fetch and its check, `yo toolchain`; a decoder for its `.tar.xz` |
| `init.yo`, `cli-lang.yo`, `version.yo`, `version-cache.yo`, `pkg-config.yo`, `target.yo` | `yo init`, `--lang`/`YO_LANG`, `.yo-version`, the release-bundle cache, pkg-config, target triples |

The compiler's own tests are in `tests/internal/`. Each file compiles the compiler, so run one at a time.
