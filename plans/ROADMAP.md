# Yo Roadmap

**Updated 2026-12-29.** One line per item; the linked doc holds the detail and
the history. A PR that lands, starts, slips or adds an item updates its line
here, and puts anything longer in the linked doc.

## Positioning

Memory-safe without a collector or region lifetimes, proves contracts at
compile time and removes the checks it proved (a check it cannot prove still
runs), compiles to native code through LLVM with a C backend beside it,
designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime,
contracts and a kernel that checks their proofs
([`PROOF_KERNEL`](backlog/PROOF_KERNEL.md)). **Today** every contract that can
run is checked at run time, and `--report` says which checks the kernel proved
(step KR, v0.2.95). Builds remove those on request from v0.2.99 (KE), and by
default not before v0.3.2 (S6b). Every program
is still built through C: LLVM becomes the default on Linux and macOS in
v0.2.100 and on Windows by v0.2.101, before v0.3.0, and the C backend stays
maintained.

## Now: v0.2.97 to v0.2.100, then v0.3.0

Last published: v0.2.96 (2026-12-29), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.96>.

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
| v0.2.97 | **`async`, `gen` and `coro` bodies are printed from YIR too**, behind the knob. A type definition names every origin it holds, rules O2-e and O2-d ([`VERDICTS-135`](verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md)), in the first release after B4. A trait impl stands in the module of its trait, its type, or a type argument of either (E0643, [`TRAIT_COHERENCE`](reference/TRAIT_COHERENCE.md)), so no program's answer depends on who imports what first. CI runs the test suite from the lowered bodies, and fails when a body that does not suspend goes to the old emitter. An edit compiles only the C units it changes ([`COMPILE_TIME`](backlog/COMPILE_TIME.md) §5.6). | The compiler builds itself through YIR alone |
| v0.2.98 | **The C is printed from YIR by default**; the old emitter stays as a fallback for one release. **The loan-facts pass is the only borrow checker** and the tree checker is deleted ([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) §8.5, 2a). The LLVM printer builds the test suite and std on Linux with no function left to C. `--backend llvm` and `--emit-llvm` exist on every platform but wasm; the default stays C. The shipped compilers are compiled with a profile made in the release ([`COMPILE_TIME`](backlog/COMPILE_TIME.md) §7.4). | Gate G-b (§14.5) |
| v0.2.99 | **The old emitter is deleted.** `--proved-checks erase` removes the proved checks (step KE). The LLVM gate is counted on Linux and macOS, and the test suite runs through LLVM on Windows with the bodies that are left to C counted. | Gate G-c (§14.5). KE has its own gate, else v0.3.1 |
| v0.2.100 | **LLVM is the default backend on Linux and macOS**; `--backend c` builds through C. Windows too if its gate holds. The same release changes what the README, `INSTALL.md` (both languages) and the language pack say about C. `yo` itself is still built through C. | G-L on each platform: no function left to C, a compiler built each way that prints the same output, the sanitizers, all green on one commit |
| v0.2.101 | **LLVM is the default backend on Windows**, x64 and arm64, unless v0.2.100 did it. The release's own binaries are built through LLVM if that is ready, else in v0.3.1. | G-L on Windows. **v0.3.0 waits for it** (maintainer, 2026-12-29) |
| v0.3.0 | **The 0.3 series starts**: the notes for the whole v0.2 series and the docs pass. | LLVM is the default **on Linux, macOS and Windows**. If G-L does not hold on all three by about 2027-03-01, the maintainer chooses between waiting and a v0.3.0 whose default is C where it does not hold |

**LLVM becomes the default on Linux, macOS and Windows before v0.3.0, platform
by platform, and the C backend stays maintained** (maintainer, 2026-12-25, and
2026-12-29 for Windows;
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
become the default when one complete run of G-T is green. macOS in v0.2.98, Windows in v0.2.99 with `-gnullvm` as a
Windows host's default target, and Emscripten fetched on first use in v0.2.100.
Each stage has the gate G-T on a machine with no C compiler, and none holds a
release.

**Yo compiles faster than Rust and uses less disk, at the least** (maintainer,
2026-12-27; [`COMPILE_TIME`](backlog/COMPILE_TIME.md)). First the time of a small
program: std is evaluated once per toolchain and stored (Linux in v0.2.98, then
macOS and Windows). `yo build --watch` keeps std evaluated between its rounds in v0.2.98
(§5.7, not on Windows). Beside it the compiler's own build, from v0.2.96: v0.2.97
takes 40% fewer instructions to check the compiler's source (measured on its
branch). None holds a release.

### v0.2.97, piece by piece

It is not cut without these:

- No safe program found so far reads freed memory where v0.2.95 refused it: a future that nothing awaits is dropped after the value its `Drop` reads.
- `map` over items that hold a borrow is accepted again, together with its root: an `impl` keeps the function bound of its `where`, and says which of its parameters may take values of another (S1).
- A `match` on a text view of a temporary reads the text before the temporary is released (S1); a variable written with the type `str` is an error (S1).
- No check is called `proved` because of a write that the prover did not see.

Open, in the order they land:

- The evaluator does less of the same work twice (40% fewer instructions for `check ./src`), and the names in the emitted C no longer depend on the order in which things are compiled ([`COMPILE_TIME`](backlog/COMPILE_TIME.md)).
- The loan-facts pass gives a verdict on nine more forms of function. While one form is left it does not decide alone ([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) §8.5).
- `async`, `gen` and `coro` through the C printer that reads YIR ([`LOWERED_IR`](backlog/LOWERED_IR.md) §14), and `gen` and `coro` through the LLVM printer ([`LLVM_BACKEND`](backlog/LLVM_BACKEND.md)).
- The bundled C toolchain on Linux is published and opt-in. Before it is the default, G-T runs on every develop push and is green ten times ([`BUNDLED_TOOLCHAIN`](backlog/BUNDLED_TOOLCHAIN.md) §10).

Beside these, and holding nothing: the proof steps. What separates `--report` from erasing (KE) is listed in PROOF_KERNEL §11.2; its ten batteries count once the raw-pointer fix is on develop.

### Rules until v0.3.0

- **No gate waits for time to pass** (maintainer, 2026-12-30; `AGENTS.no-soak-time`). A gate is a state of one commit: when every check it names is green in one complete run, the next step lands. Work on the later rows goes on beside the earlier ones.
- **The language is never frozen**, at v0.3.0 or at any other release (maintainer, 2026-12-25; `AGENTS.never-freeze`). A change to the syntax, a type, std or a rule lands in the release it is ready for, under "Changing the language" below. Nothing is rushed into a release, or dropped from the plan, because a later one would be too late.
- **What must be written in both emitters waits for v0.2.99**, when the old one is deleted: a new emitted form, a new builtin head, a change to where a drop runs that fixes no S1. It is a limit on double work, and an item worth the cost is let through ([`LOWERED_IR`](backlog/LOWERED_IR.md) §14.8).
- **No new accepted origin surface until B3** ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5): the old borrow checker is being replaced, and a rule added to it is thrown away.
- **An S1 whose fix would be a new rule in the old borrow checker waits for the pass** and is a known issue in each release's notes ([`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) §12).
- **When lanes or build slots are short**, until v0.3.0 is cut (after it proofs go first): first the step the YIR campaign is on, then the S1s that are fixed now, then the kernel track, then the LLVM lanes, then the rest. Once the frames step (v0.2.97) is merged, the LLVM lanes go before the kernel track except KR and KE, because v0.3.0 then waits for them (LOWERED_IR §14.8, §16.1).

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

**The order: proofs, then the compiler's speed, then correctness and everything
else** (maintainer, 2026-12-29; `SERIES_0_3.order`). When lanes or build slots
are short, a higher rank is staffed first. The goal under it has not changed: a
program that a model wrote is right. A contract is an assert, and an assert
checks only the inputs some run supplies; a proof covers them all. So what a
proof stands on is proof work too: an S1 that breaks what a proof assumes, and
the tests that look for a false one.

| Release | 1. Proofs | 2. The compiler's speed | 3. Correctness and the rest | What its notes may then say |
| --- | --- | --- | --- | --- |
| v0.3.1 | **Every build says what is proved**: a budget and a cache make the report cheap enough to need no flag. A call whose `requires` is proved skips the check (KE2). `yo test --props` generates inputs, which erasing by default waits for. The report names a contract that contradicts itself or says nothing. Two measurements choose the order of the later passes. Loops, calls and function values stop hiding what a program says: they are most of the 1,947 checks of std that are not proved (2,614 are) | A new baseline; the stored std on every host; a build with nothing to do under 1 s | Every open S1; a nightly job of generated programs; `yo audit`; `x.narrow(T)`; async generators (AG-1); number formatting without libc | "Every build says which of its checks are proved" |
| v0.3.2 | **Proved checks are erased by default** (S6b). Products, bit operations, and clauses that call a contracted function (K5). The encoder's other sorts start (K4) | **An edit costs what it changes**: 5 s for one line of markdown-yo (232 s in v0.2.94). std on demand | Every clause runs in a test build; fewer repair rounds (better diagnostics, `yo gate`, `todo()`); AG-2, AG-3; the async DNS resolver | "A proved check of your package is not in the program" |
| v0.3.3 | **Facts about every element**: sorted, a `for` over a list, `lemma` by induction, termination (K4, K5). `assert_by` and `calc` let an author help the search. The parity count is published | Forked checking, less memory, a faster self-build | `yo test --strength` names a weak contract; `yo context --spec` prints the page a person reads | "A weak contract on an exported function is named" |

A release cut without its item drops the sentence and not the date. No release
calls a program "correct": that needs a person who read its spec (SERIES_0_3
§1). "Safe code that the checker accepts has no memory-safety hole" may be said
by the first release with no open S1 whose candidate passes `scripts/test7.sh`
([one more condition is undecided](../issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md)).

**From v0.3.4 the proofs set the releases** (maintainer, 2026-12-29: K6, S6d and S7 are planned in 0.3.x). Each row
needs the one above it, so the order is fixed; the number is a target. A row lands when its gate holds, and if a release
is needed before that, the rows move down by one. The compiler's speed (what v0.3.3 leaves) and the themes below fill
the rest of each release, in that order ([`SERIES_0_3`](backlog/SERIES_0_3.md) §5).

| Release | Proofs | It lands when | What its notes may then say |
| --- | --- | --- | --- |
| v0.3.4 | **Parity (K6).** A clause that cannot run is proved or the build fails; `unchecked` ends; Z3 leaves CI. Mathlib is checked nightly (K3) | Yo's kernel proves every row of Z3's record; an author has a way out; what replaces Z3 is there (PROOF_KERNEL §11.6) | "No clause of a contract goes unchecked: it is proved, or it runs" |
| v0.3.5 | **Written specs by default (S6d)**, in every package with a `yo.toml` | at most 15% of std's exported functions are waived; the eval has run and passed (its cost, about 100 USD, is not approved yet) | "Every function says what it promises, or is listed as one that does not" |
| v0.3.6 | **std is proved**: closures, `Dyn`, globals, floats and bodies that suspend can be proved (PROVED_BY_DEFAULT stages B and C) | every function of std is proved or contains `unsafe(...)` | "Outside `unsafe`, every index, division, shift and `requires` in std is proved, and every contract it states" |
| v0.3.7 | **The compiler is proved** (stage D) | the same for every function of `src/` | The same sentence, of the compiler. Neither says that a function has a contract, or that an addition cannot trap |
| v0.3.8 | **Proved by default (S7)**: a function is proved, or contains `unsafe(...)`, or the build fails. No list exempts one | PD1 to PD9 of [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) | "What is not proved does not build" |

v0.3.6 and v0.3.7 are the large ones: the only estimate, older than Yo's own prover, puts S7 in 2028. It is made again
from the count of v0.3.3.

**The LLVM backend after v0.3.0**, in any release whose gate holds: the two wasm
targets (LLVM_BACKEND §3.10). A stage of the
bundled toolchain that missed v0.3.0 lands the same way (BUNDLED_TOOLCHAIN §10).

**Then, below the proofs and the compiler's speed, in this order.** A theme has no number and no date, and takes the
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
