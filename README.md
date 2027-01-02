# Yo

<img src="./docs/assets/yo-logo.svg" alt="Yo logo" width=96 height=96 />

**English** | [简体中文](./docs/zh-CN/README.md)

https://shd101wyy.github.io/Yo

**Written by models. Checked by the compiler. Auditable by people.**

Yo is a compiled systems language designed for LLMs to write safe, correct and
fast programs, and for people to read them. It compiles through LLVM or C to
native code and WebAssembly. The compiler is written in Yo and builds itself.

<img src="./docs/assets/yo-mascot.svg" alt="Youyou, the Yo panda" width=120 align="right" />

The name comes from `柚` (yòu), the pomelo, and is my daughter's nickname. The
mascot is Youyou (柚柚), a panda hugging a halved pomelo.

<br clear="right" />

## Features

- [Ownership and borrowing](./docs/en-US/OWNERSHIP_AND_BORROWING.md) — values by default: one owner, a move at the last use, an explicit `.clone()`; `&T`/`&mut T` references whose types carry their origin, checked at compile time like Rust's borrow checker; `Rc`/`Arc` for explicit sharing.
- [Memory safety by default](./docs/en-US/MEMORY_SAFETY.md) — every use of a raw pointer, C call and inline assembly goes inside `unsafe(...)`; `yo unsafe-report` lists the unsafe surface.
- [Explicit allocators](./docs/en-US/EXPLICIT_ALLOCATORS.md) — a global allocator by default, or one argument at the creation site.
- [Formal verification](./docs/en-US/FORMAL_VERIFICATION.md) — `requires`/`ensures` contracts, checked at run time; `--report` shows which are proved, and a clause that cannot run is counted `unchecked`.
- [A proof kernel](./docs/en-US/FORMAL_VERIFICATION.md#checking-a-lean-proof-yo-kernel-check) — a checker for the type theory of Lean 4, written in Yo and part of `yo`; it accepts all of [Mathlib](https://github.com/leanprover-community/mathlib4), 573,487 theorems, and it checks every proof that `--report` counts.
- [Enums and pattern matching](./docs/en-US/PATTERN_MATCHING.md) — enums with fields, a `match` that must cover every case, and `Option`/`Result` with [`try`](./docs/en-US/ERROR_HANDLING.md) for failures.
- [Traits and generics](./docs/en-US/TRAITS.md) — one trait system for interfaces, operators and iteration; `derive` writes `Clone`, `Eq`, `Hash`, `Debug` and three more.
- [Compile-time evaluation](./docs/en-US/CTFE.md) — first-class types, and functions with `comptime` parameters run in the compiler.
- [Explicit capabilities](./docs/en-US/CAPABILITIES.md) — a signature says what a function asks for: I/O is an `io : Io` parameter, a chosen allocator an argument, a failure a `Result`; `yo effects` lists them, and [what every function may do](./docs/en-US/CAPABILITIES.md#what-every-function-may-do) is a closed list.
- [Async/await](./docs/en-US/ASYNC_AWAIT.md) — a compiler transform over `Io`, on a single-threaded event loop.
- [Generators and coroutines](./docs/en-US/GENERATORS.md) — functions that hand out values one at a time and go on where they stopped.
- [Parallelism](./docs/en-US/PARALLELISM.md) — threads and an owned worker pool, each thread with its own event loop, separate from async.
- [C interop](./docs/en-US/FFI.md) — `c_include(...)` and `extern(...)` bind C headers and symbols.
- [One way to write each thing](./docs/en-US/GRAMMAR.md) — no operator precedence, no function overloading, no macros.
- [Two backends, one toolchain](./docs/en-US/INSTALL.md#the-c-toolchain) — LLVM on Linux, macOS and Windows, C for [WebAssembly](./docs/en-US/WASM.md) and wherever you ask for it; Yo brings its own clang and linker, which also build for other Linux and Windows machines.
- [Build system and packages](./docs/en-US/BUILD_SYSTEM.md) — `yo init`, `yo build`, [`yo test`](./docs/en-US/TESTING.md), dependencies in `yo.toml`.
- [Tooling for agents](./docs/en-US/CONTEXT.md) — `yo context` (the language guide for the installed version), coded [diagnostics](./docs/en-US/ERROR_DIAGNOSTICS.md) with `yo explain` and `yo fix`.
- [Language server](./docs/en-US/LSP.md) — `yo lsp`, used by the [VS Code extension](https://marketplace.visualstudio.com/items?itemName=shd101wyy.yolang).

<img width="855" alt="A compile-time factorial in Yo; the editor hover on result shows comptime_int = 120" src="./docs/assets/readme-code-example.png" />

## Installation

```bash
# macOS / Linux
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://shd101wyy.github.io/Yo/install.ps1 | iex
```

The script installs a prebuilt compiler (under `~/.local`, or
`%LOCALAPPDATA%\Yo` on Windows) and
[Yo's own C toolchain](./docs/en-US/INSTALL.md#yos-own-c-toolchain), so no C
compiler has to be there. It installs git if it is missing; on macOS it says how
to get Apple's Command Line Tools, whose SDK a program for macOS needs.
`curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --help` lists
its options: a specific `--version`, a `--prefix`, or `--from-source` to compile
`yo` with your own C compiler. Manual setup of the C
toolchain, upgrading and WebAssembly: [INSTALL.md](./docs/en-US/INSTALL.md).

### Install with an agent

Paste this into Claude Code, Codex, Cursor or another coding agent:

```text
Install the Yo programming language (https://github.com/shd101wyy/Yo) with its official installer:
  macOS/Linux:          curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
  Windows (PowerShell): irm https://shd101wyy.github.io/Yo/install.ps1 | iex
If it needs sudo to install system packages, ask me. Then make sure `yo` is on my PATH and `yo --version` works.
Before writing any Yo code, run `yo context` and read all of it: it is the language guide for the installed version.
```

The agent installs Yo and loads the language guide that matches the installed
compiler, which it needs because Yo is not in its training data.

## Quick start

```bash
yo init my-project
cd my-project
yo build run          # prints: Hello, world!
```

`yo init` writes a manifest (`yo.toml`), a `build.yo`, sources, tests, and an
`AGENTS.md`/`CLAUDE.md` that point coding agents at `yo context`. The entry
point, `src/main.yo`:

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println("Hello, world!");
});

export(main);
```

`yo build test` runs the tests, `yo fmt` formats, `yo --help` lists every
command. `yo --lang zh-CN` (or `YO_LANG=zh-CN`) switches the CLI to Simplified
Chinese.

## Documentation

- [Learn Yo in one page](./pack/context.md): the whole language with runnable examples, written for agents and Rust/C++ programmers; `yo context` prints the copy for your installed version
- [Manuals](./docs/en-US/INDEX.md): every page by topic, and which tool answers what
- [Standard library reference](https://shd101wyy.github.io/Yo/std)
- [Version pinning](./docs/en-US/VERSION_MANAGEMENT.md) with `.yo-version`
- Editors: [LSP setup](./docs/en-US/LSP.md); Vim/Neovim syntax in [vscode-extension/syntaxes](./vscode-extension/syntaxes/README.md)
- Examples: [raylib-yo](https://github.com/shd101wyy/raylib-yo), [tetris-yo](https://github.com/shd101wyy/tetris-yo) ([play](https://shd101wyy.github.io/tetris-yo/)), [http-server-demo-yo](https://github.com/shd101wyy/http-server-demo-yo), [markdown-it-yo](https://github.com/shd101wyy/markdown-it-yo), [markdown-yo](https://github.com/shd101wyy/markdown-yo) ([try it](https://shd101wyy.github.io/markdown-yo/))
- [Philosophy and inspiration](./docs/about/en-US/PHILOSOPHY.md)
- [My story with programming languages](https://shd101wyy.github.io/blog/my-story-with-programming-languages/)

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md) for the dev environment, the build
loop and the test suites. LLM-assisted contributions are welcome.

## License

[Apache License 2.0 with LLVM Exceptions](./LICENSE.md). [THIRD-PARTY-NOTICES.txt](./THIRD-PARTY-NOTICES.txt) has the notices of the work by others in it.
