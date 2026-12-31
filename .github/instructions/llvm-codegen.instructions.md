---
applyTo: "src/codegen/llvm/**,src/backend*.yo"
description: "Use when working on the LLVM backend: the IR printer, the C ABI lowering, the boundary with the C unit, and the tools that check them against the C backend."
---

# LLVM Codegen Conventions

The design is `plans/backlog/LLVM_BACKEND.md`; `src/README.md` maps the files of `src/codegen/llvm/`.

## Which backend a program gets

`--backend c|llvm`, else `YO_BACKEND=c|auto|llvm`, else the target's: LLVM for Linux and macOS, C for every other
target (`src/backend.yo`). `auto` leaves a function that the printer cannot write to C; a build that a user asked for
never falls back (E1510). `debugging.instructions.md` has the reports of `YO_EMIT_REPORT=1`.

## Rules

- **The unit is one function body.** A function printed as IR has the symbol, the C signature and the layouts that the
  C backend gives it, so both mix in one program. The shared header and chunk 0 are C.
- **What only C can say stays C**: the runtime, mimalloc, every name of a `c_include`, a varargs body, `main`
  (`boundary.yo`, `probe.yo`).
- **No flag, attribute or `unreachable` whose condition the printer has not established** (§3.6 of the plan).
- **The text must be read by clang 18 and newer, Apple clang 17 and newer, and `zig cc`** (`text.yo` has the
  spellings that differ by version).
- **A new form of YIR lands with both printers.**
- The printers build a module through `writer.yo` alone.

## Checks

| To check | Run |
| --- | --- |
| The C ABI against clang, for every target | `scripts/abi-oracle.sh <yo>` |
| `yo` built through LLVM and through C writes the same output | `scripts/backend-twins.sh <yo> <dir>` |
| Generated programs, through C and through IR | `python3 -I scripts/backend-programs.py <yo>` |
| Which function is wrong as IR | `scripts/backend-bisect.sh <command that compiles and runs>` |
| What the printer leaves to C, by reason | `scripts/count-llvm-left.sh <yo> <dir>` (about half an hour) |

`YO_IR_CHECK=1` makes the writer check what it is asked for. `backend-llvm.yml`, dispatched by hand, runs the suites through LLVM on every
platform (`testing.instructions.md`); the C backend's own battery is `backend-c.yml`.
