# Yo Roadmap

**Updated 2026-12-26.** One line per item; the linked doc holds the detail and
the history. A PR that lands, starts, slips or adds an item updates its line
here, and puts anything longer in the linked doc.

## Positioning

Memory-safe without a collector or region lifetimes, proves contracts at
compile time and removes the checks it proved (a check it cannot prove still
runs), compiles to native code through LLVM with a C backend beside it,
designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime,
contracts on every function and a kernel that checks their proofs
([`PROOF_KERNEL`](backlog/PROOF_KERNEL.md)). **Today** every contract that can
run is checked at run time, and `--report` says which checks the kernel proved
(step KR, v0.2.95). Builds remove those on request from v0.2.99 (KE), and by
default not before v0.3.2 (S6b). Every program
is still built through C: LLVM becomes the default on Linux and macOS in
v0.2.100, and the C backend stays maintained.

## Now: v0.2.95 to v0.2.100, then v0.3.0

Last published: v0.2.94 (2026-12-26), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.94>.

A row is a target, not a gate. A release that only bumps the seed or carries
S1 fixes takes the next number and the rows below move. After v0.2.99 comes
v0.2.100.

YIR is the lowered form of a function body, one explicit list of steps that the
borrow checker, the C printer and the prover all read. Its plan is
[`LOWERED_IR`](backlog/LOWERED_IR.md) §14. "B3" and "B4" are steps of the new
borrow checker, the loan-facts pass
([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md)). The LLVM backend is a second
printer of YIR, written beside these steps and holding none of them before
v0.2.100; "G-L" is its gate for one platform
([`LLVM_BACKEND`](backlog/LLVM_BACKEND.md) §7.2).

| Release | What it delivers | What it waits for |
| --- | --- | --- |
| v0.2.95 | **Function bodies are lowered to YIR, those that suspend too**, with none refused in std and the compiler, and the loan-facts pass runs beside the borrow checker on every develop battery (B3). Neither changes a result yet. `--report` on `yo check`, `yo compile` and `yo build` says which checks are proved (step KR); every check still runs. `Pragma.AllowUnsafe` is deleted. A list in an `ensures`, an `invariant`, or the `where` of a `trait` or a `derive` is refused (E0957), and so is an argument of an `impl` that gives it nothing (E0640). A loop's `invariant` is checked when the program runs. | Checkpoint CK1 (§14.4). It also decides whether the printer goes on, or waits and v0.3.0 is cut after B4 |
| v0.2.96 | **The loan-facts pass becomes the borrow checker** (B4) and closes the S1s that wait for it. The C of a body that does not suspend can be printed from YIR, behind a knob; so can its LLVM IR, with C for each function the LLVM printer lacks. | B4's gate ([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) §8.3); a late B4 holds v0.3.0 and not the printer |
| v0.2.97 | **`async`, `gen` and `coro` bodies are printed from YIR too**, behind the knob. A type definition names every origin it holds, rules O2-e and O2-d ([`VERDICTS-135`](verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md)), in the first release after B4. The LLVM printer builds the test suite and std on Linux with no function left to C. | The compiler builds itself through YIR alone |
| v0.2.98 | **The C is printed from YIR by default**; the old emitter stays as a fallback for one release. `--backend llvm` and `--emit-llvm` exist on every platform but wasm; the default stays C. | Gate G-b (§14.5) |
| v0.2.99 | **The old emitter is deleted.** `--proved-checks erase` removes the proved checks (step KE). The LLVM gate is counted on Linux and macOS. | Gate G-c (§14.5). KE has its own gate, else v0.3.1 |
| v0.2.100 | **LLVM is the default backend on Linux and macOS**; `--backend c` builds through C. Windows too if its gate holds. The same release changes what the README, `INSTALL.md` (both languages) and the language pack say about C. `yo` itself is still built through C. | G-L on each platform: no function left to C, a compiler built each way that prints the same output, the sanitizers, 20 develop batteries over 4 days |
| v0.2.101 | Only if needed: **Windows flips**, and the release's own binaries are built through LLVM. | G-L on Windows. Holds v0.3.0 for neither: else v0.3.1 |
| v0.3.0 | **The 0.3 series starts**: the notes for the whole v0.2 series and the docs pass. | LLVM has been the default for 4 days and 15 batteries. Between about 2027-02-01 and 2027-03-11 (a judgment, LLVM_BACKEND §8; two weeks later than without the backend). If G-L does not hold by about 2027-03-01, the maintainer chooses between waiting and a v0.3.0 whose default is C |

**LLVM becomes the default before v0.3.0, platform by platform, and the C
backend stays maintained** (maintainer, 2026-12-25;
[`VERDICTS-137`](verdicts/VERDICTS-137-llvm-is-the-default-backend-and-c-stays.md)).
`yo` writes LLVM IR as text and clang compiles it. No LLVM is linked into `yo`,
so `yo.c` still builds with any C compiler. The two wasm targets stay on C until
after v0.3.0, and nothing that needs the borrow checker to be right to make a
program faster (`noalias`) is switched on before it.

**Yo brings its own C toolchain, so nobody installs a C compiler** (maintainer,
2026-12-25; [`VERDICTS-138`](verdicts/VERDICTS-138-the-bundled-toolchain.md),
[`BUNDLED_TOOLCHAIN`](backlog/BUNDLED_TOOLCHAIN.md)): one executable of our own
with clang and lld, and the C library of every bundled target, as a separate
download that the installer fetches. The two Linux hosts are built and proved (32
and 30 MB) and `--cc bundled` uses them; they are published for v0.2.97 and
become the default after ten develop batteries with G-T green. macOS in v0.2.98, Windows in v0.2.99 with `-gnullvm` as a
Windows host's default target, and Emscripten fetched on first use in v0.2.100.
Each stage has the gate G-T on a machine with no C compiler, and none holds a
release.

**Yo compiles faster than Rust and uses less disk, at the least** (maintainer,
2026-12-27; [`COMPILE_TIME`](backlog/COMPILE_TIME.md)). First the time of a small
program: std is evaluated once per toolchain and stored (Linux in v0.2.97, macOS
and Windows in v0.2.98). Beside it the compiler's own build, from v0.2.96. None
holds a release.

### v0.2.95, piece by piece

Merged:

- `Pragma.AllowUnsafe` is deleted, with its lines in std and the compiler: step UA-B, part 2 ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) §3).
- `yo upgrade` and the other downloads go through the proxy the environment names; `std/http` takes one with `FetchOptions.with_proxy`.
- `yo fix --rest-patterns` writes `.V(..)` for `.V(_, _)`, and the tree is swept with it.

Open:

- The few test bodies that YIR still refuses, the parts of constants that hold addresses, and the pass's rules for the programs it still judges wrongly ([`LOWERED_IR`](backlog/LOWERED_IR.md) §14, [`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md)).
- The build of Yo's own clang and lld for Linux x86_64 ([`BUNDLED_TOOLCHAIN`](backlog/BUNDLED_TOOLCHAIN.md), stage S0).

Open fixes, each an S1:

- An `Impl(Trait)` value keeps its type through every generic call.
- Two `::` constants with equal initializers are two objects, and the address of a part of a constant points into it.
- The address of an argument is taken before the later arguments run.
- A function fills an `Fn(…)` slot only with the slot's signature, and an `impl` takes its receiver by value only where the trait does or the type is `Copy`.
- Two generic impls that match one type are refused, and a type that differs in a value parameter alone has members of its own.

Beside these, and holding nothing: the proof steps. KS is merged: Yo's own kernel accepts a proof of 332 of the 333 linear obligations in the fixtures and of 62% of std's, in tests only. KL is merged: that kernel opens its slice of Lean core in 0.2 s instead of 12 (K-D15). KY (obligations from YIR) and KR (`--report`: what a build proved) are merged; the kernel proves 2,240 of std's 3,923 checks (Linux, 2026-12-27; 29 more have nothing to prove). What separates that from erasing (KE) is listed in PROOF_KERNEL §11.2.

### Rules until v0.3.0

- **The language is never frozen**, at v0.3.0 or at any other release (maintainer, 2026-12-25; `AGENTS.never-freeze`). A change to the syntax, a type, std or a rule lands in the release it is ready for, under "Changing the language" below. Nothing is rushed into a release, or dropped from the plan, because a later one would be too late.
- **What must be written in both emitters waits for v0.2.99**, when the old one is deleted: a new emitted form, a new builtin head, a change to where a drop runs that fixes no S1. It is a limit on double work, and an item worth the cost is let through ([`LOWERED_IR`](backlog/LOWERED_IR.md) §14.8).
- **No new accepted origin surface until B3** ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5): the old borrow checker is being replaced, and a rule added to it is thrown away.
- **An S1 whose fix would be a new rule in the old borrow checker waits for the pass** and is a known issue in each release's notes ([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) §12).
- **When lanes or build slots are short**: first the step the YIR campaign is on, then the S1s that are fixed now, then the kernel track, then the LLVM lanes, then the rest. Once the frames step (v0.2.97) is merged, the LLVM lanes go before the kernel track except KR and KE, because v0.3.0 then waits for them (LOWERED_IR §14.8, §16.1).

## v0.3.0

**The language it ships with:** values and origins; errors as values with
`try`; `Io` as a value; a static `Impl(Future)` plus `BoxFuture`; `gen` and
`coro`; `global_allocator`; `for` beside `while`, each with its
`invariant(...)` in the head; `logic` and `lemma`, which nothing checks until
the kernel path does; generics checked against their `where` bounds (`duck(T)`
opts out).

- **Its docs pass** changes the words of PHILOSOPHY and the README slogan ([`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) §5).
- **Of memory safety** its notes make the soundness claim (S) only if no S1 is open. That does not gate the cut.
- **Of verification** its notes say: a contract is checked at run time; the kernel is in the release; "checks Mathlib" only if K3 is done; that builds prove, or erase, only if KR or KE shipped.
- **Not in it:** no libc by default, erase by default, written specs by default, proved by default (below).

## After v0.3.0: the 0.3.x series

There is no v0.4.x: every future item is in a 0.3.x release, in a theme, on an
unscheduled list or closed
([`VERDICTS-128`](verdicts/VERDICTS-128-the-0-3-x-series.md)).
[`SERIES_0_3`](backlog/SERIES_0_3.md) is the item list of each row below, with
its gates, and counts as part of this roadmap.

**The main theme is the correctness of a program that a model wrote.** A
contract is an assert, and an assert checks only the inputs some run supplies.
So each firm release adds one check that the author model did not write.

| Release | The check it adds | Beside it | What its notes may then say |
| --- | --- | --- | --- |
| v0.3.1 | **Sound, and nothing assumed silently.** Every open S1 is closed, a nightly job compiles generated programs, and `yo audit` keeps a committed list of what a package assumes. | `x.narrow(T)` and `x.truncate(T)`, async generators (AG-1), number formatting without libc, a new performance baseline | "Safe code that the checker accepts has no memory-safety hole", if `scripts/test7.sh` passes and no S1 is open; [one more condition is undecided](../issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md) |
| v0.3.2 | **Checked on inputs nobody chose.** `yo test --props` generates inputs for every contracted function, and every clause runs in a test build. | Fewer repair rounds for a model: better diagnostics, `yo gate`, `todo()`; async generators (AG-2, AG-3); the async DNS resolver | "Every clause that can run is run, on inputs its author did not choose" |
| v0.3.3 | **A weak contract is named.** `yo test --strength` tries wrong bodies against each contract, and `yo context --spec` prints the page a person reads. | A fast `yo check`: std on demand, forked checking, less memory | "A weak contract on an exported function is named" |

A release cut without its check drops the sentence and not the date. No release
calls a program "correct": that needs a person who read its spec (SERIES_0_3
§1).

**The kernel track** runs beside every release: a call whose `requires` is
proved skips the check (KE2, v0.3.1), erase by default (S6b, not before
v0.3.2), then parity (K6), and after it written specs by default (S6d) and
proved by default (S7). K6, S6d and S7 have no date
([`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) §11.2, SERIES_0_3 §5).

**The LLVM backend after v0.3.0**, in any release whose gate holds: Windows if it
missed v0.2.101, and the two wasm targets (LLVM_BACKEND §3.10). A stage of the
bundled toolchain that missed v0.3.0 lands the same way (BUNDLED_TOOLCHAIN §10).

**Then, in this order.** A theme has no number and no date, and takes the
releases its gate needs (SERIES_0_3 §6).

1. **Rust-parity borrows**: scoped threads, lending iterators, `Rc(&T)`, the container walls ([`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md)).
2. **One lowering**: the last analyses that walk the tree read YIR ([`LOWERED_IR`](backlog/LOWERED_IR.md) L8).
3. **The agent loop**: a resident checker, `yo diff`, `yo rename`, an ambient report ([`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md)).
4. **Executors**: `io.spawn_send`, `std/async/executor`, a simulation executor, `global_io` ([`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md)).
5. **Fast programs**: counters, then a range pass over the overflow and index guards ([`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md)); then what LLVM can use and C cannot say (`noalias` on `&mut`), each behind its own gate (LLVM_BACKEND §3.7).
6. **No libc on Linux** by default ([`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md)).
7. **Packages**: a package boundary, an orphan rule, a capability allow list, tarballs and mirrors ([`PACKAGE_SOURCES_AND_MIRRORS`](backlog/PACKAGE_SOURCES_AND_MIRRORS.md)).

Small std and tool items fill any release, and six breaking changes wait for a
verdict (SERIES_0_3 §7).

### Changing the language

The language is never frozen, so this holds for every release, v0.2.x included.
A breaking change needs a
row in [`DECISIONS.tsv`](DECISIONS.tsv), a `yo fix` migration or a coded
diagnostic that names the repair, the docs in the same PR, and a bullet under
`### Breaking changes`; the fix of an S1 needs only the bullet. The full rule is
[`VERDICTS-128`](verdicts/VERDICTS-128-the-0-3-x-series.md). An addition answers
the three admission questions of
[`AUSTRAL_ADOPTION_CANDIDATES`](backlog/AUSTRAL_ADOPTION_CANDIDATES.md) §5.3.

### Not in 0.3.x

The reasons and the triggers are in SERIES_0_3 §8.

- **Claims and gates:** calling a program "correct" with no reader; proofs about interleavings; validating the C of each compilation; a contract sweep of `src/`; a gate that only asks whether a spec exists.
- **Reach, each on a trigger:** a public mirror, an index and `yo publish`; Homebrew, Scoop, deb, rpm and nix channels; a stable C ABI; GitHub Linguist; Windows without the CRT and freestanding targets.
- **Surface with no evidence yet:** must-consume types, `defer`, error return traces, half-open ranges, `Secret(T)`, lock ranks, a static stack bound, a restricted `Io`, user-defined derives, `a ?? b` (paused).
- **Research:** a direct WebAssembly backend, a threaded evaluator, an executor that migrates tasks, the async runtime in Yo, async coroutines, composable effects beyond the error channel, a SICP edition.
- **The candidate catalogues** ([`README`](README.md)) are pull-only: an item enters a release when a release needs it.

## Non-goals

- Out-competing Rust's zero-overhead abstractions or C's manual control.
- Region lifetimes in the surface language: an origin is a set of places
  ([`backlog/REFERENCES_AND_ORIGINS.md`](backlog/REFERENCES_AND_ORIGINS.md)).
- Runtime dependent types ([`reference/DEPENDENT_TYPES_POSITION.md`](reference/DEPENDENT_TYPES_POSITION.md)).
- A machine-code backend of our own.
- An SMT solver in the product, a tactic language, or a logic of Yo's own for
  proofs: a proof is a term of Lean 4's theory, checked by a kernel written in
  Yo ([`backlog/PROOF_KERNEL.md`](backlog/PROOF_KERNEL.md)).
- Moving a started async task between threads.
