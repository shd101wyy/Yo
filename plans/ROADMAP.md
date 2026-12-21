# Yo Roadmap

**Updated 2026-12-21.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, checks its contracts at
run time and is building a proof kernel of its own, compiles to readable C11,
designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime,
contracts on every function and a kernel that checks their proofs
([`backlog/PROOF_KERNEL.md`](backlog/PROOF_KERNEL.md): decided 2026-12-19, not built).

## Now: v0.2.91 to v0.3.0

Last published: v0.2.90 (2026-12-17), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.90>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.91 | AFA-9 Generation B (the prelude's operations take `op : *IoOp` and `std/sys` starts every operation in place: 0 mallocs per std I/O call; the four caller-less entries deleted: [`ALLOCATION_FREE_ASYNC`](backlog/ALLOCATION_FREE_ASYNC.md) §5); [`EVALUATOR_PERFORMANCE`](backlog/EVALUATOR_PERFORMANCE.md) EP14 verification prepass, ahead of S6a, and EP7's instruction ratchet and profiling tools; [`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md) D18 (the frame of a call is its `&mut` arguments; `==` on a type parameter's value is outside the subset), ahead of S6a; then S6a (built 2026-12-18, branch `v0291/s6a`; report by default; `Pragma.Verify` and `Pragma.VerifyOrAssert` deleted: 0.3 has no verification pragma; test files run, not proved; every module the tree's commands reach passes the lenient mode; D10; D11a's plumbing for every function with a body: its spec class, `runtime-checked`, the baseline file; std and `src/` gated against their baselines) if G5/G6 hold; slipped from v0.2.90: N2's U0 `UnsafeCell(T)` landed (the interior-mutability primitive; its std census gate landed: `tests/internal/std-interior-mutability-census.test.yo`, which found `BufReader`/`BufWriter` and `Thread` writing boxed state through `&Self` with no cell, fixed with it), N2's R0 landed (a raw-pointer value carries no origin; a nominal still carries its type arguments' origins, so containers and cells stay walled); N2's B1 landed (the unique `Box(T)` carries exactly `T`'s origins: N2d's `Box` half) and with it [`GENERATORS`](backlog/GENERATORS.md) G-2's borrowing recursive generator (E0944 boxes it); N2's K1 landed (N2d's cell half: an origin under an `UnsafeCell` is invariant, not walled; std's `Cell(T)` is inline over it); ZIG_STYLE_ALLOCATORS A4 if N2 landed (T `TrivialDrop` landed: the structural prelude marker `!type_contains_rc_cell_or_move_only(T)`, E0950, `trivial-drop.test.yo`; RN landed: a recursive origin-parameterized constructor's leaked recursion placeholder is replaced with its self shell, `&Node` in its own definition reports the operand's error, and the projection-borrows-no-argument error is E0951 with a `yo explain` entry; L landed: `alloc(self : &Self, v : T) -> &mut(T, self)` is accepted through a receiver holding an `UnsafeCell`, its results' loans stay shared (`ZIG_STYLE_ALLOCATORS.A4-lend`), each result also holds what the call's other arguments hold and a stored reborrow pins its handle (rules U and P, §4.3); K1-cell landed with K1: A4's cell half; A4's std half landed: `std/heap/bump.yo`'s origin `Arena` (`alloc`, `alloc_list`, `alloc_dropping` with `T <: Escapable`; `ZIG_STYLE_ALLOCATORS.A4-arena`), its tests (the typed cycle included), a cli-case and the tokenizer benchmark; the `reset`-while-a-read-out-reference-is-live row landed with H1's fix); [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md) P-3's views and lazy `split` landed (`v0291/strings`: `trim*`/`strip_*` return `&str` views, `split_once` a view pair, `split`/`splitn`/`rsplit`/`split_whitespace` are lazy iterators of views; `collect(ArrayList(&str))` landed: N2c's C1 opens `ArrayList` over an origin-carrying element, other collections stay walled, `REFERENCES_AND_ORIGINS.N2c-arraylist`), and P-5 no longer waits for N2: [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md) P4-0 landed (a bound closure's capture borrows are ordinary loans with a last-use range), P4-1 landed (a closure fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot; E0909 only where the slot carries `Escapable` or `Send`) and the P-5 flip follows; P-4 row 8 (landed: the hash-map entry API); P-3's slice half landed (branch `v0291/slices`: [STD_RUST_ALIGNMENT](backlog/STD_RUST_ALIGNMENT.md) §3.5 — [T]'s borrowing chunks/windows iterators and range views, ArrayList.extend_from_slice; to_owned and the slice_copy deletion parked behind the seed); std filler as room allows, slipped from v0.2.90 ([`RUST_ADOPTION_CANDIDATES`](backlog/RUST_ADOPTION_CANDIDATES.md) S2, #2405: `BTreeSet` landed); [`VERDICTS-123`](verdicts/VERDICTS-123-loop-clauses-in-the-head.md) (landed): a loop's clauses are written in its head (`while(c, invariant(…), decreases(…), body)`, `for(src, invariant(…), x => body)`), the body form is an error and `yo fix --loop-clauses` moves it |

| v0.2.92 | [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) K0 (Z3 leaves the product and `yo verify` is deleted with it, K-D2 and K-D7 as amended 2026-12-21: no build fetches or calls a solver, every clause that can run is asserted at run time, a clause that cannot is counted `unchecked`; `build.verify`, `--proved-checks` and `yo init`'s `spec/` scaffold go; the release pipeline stops building Z3; Z3 stays in CI as internal tests only, until K4; the assert sites' counts and sizes are published) and K1 (big naturals in std, which the kernel needs first; built 2026-12-21, branch `v0292/k1`: `std/big-nat`'s `BigNat`, gated by `scripts/big-nat-oracle.py --check` and `tests/big-nat-oracle.test.yo` against CPython's `int`), and on it an unbounded `comptime_int` ([`VERDICTS-126`](verdicts/VERDICTS-126-comptime-int-unbounded.md): every fold exact at any size, E0952 the 2^65536 size limit; built 2026-12-21, branch `v0292/comptime-int` stacked on K1; with K1, fallback v0.2.93) and then the prelude's `comptime_int` shift and bitwise operators (option B of the question doc, its own lane); AFA-9 Generation C (the cell entries deleted): AFA-9 ends; [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) UA-A ([`VERDICTS-112`](verdicts/VERDICTS-112-delete-allow-unsafe.md), Generation A: every raw operation and every call that passes a raw pointer inside `unsafe(...)`, an empty wrap an error, `yo unsafe-report` by function, RV-1's unsafe count per module; `Pragma.AllowUnsafe` accepted and ignored; the `unwrap`/`expect` ban replaced by a `requires`; `yo fix --unsafe-wraps` sweeps the tree); a `_`-prefixed enum variant or payload label is E0409 ([`VERDICTS-121`](verdicts/VERDICTS-121.md)); a compile-time `requires` is decided at the instance, E1109 (VERDICTS-121; fallback v0.2.93); the `c_include` checker census (VERDICTS-121); [`VERDICTS-122`](verdicts/VERDICTS-122.md) Q2: a receiver typed by a type parameter resolves a method at `Self = F` before the probe reads through `F`'s instantiation (the S1 `issues/2026-12-17-a-receiver-typed-by-a-type-parameter-is-probed-through-its-instantiation.md`), and `pp.*.clone()` with a non-`Clone` referent is E0610 |
| v0.2.93 | PROOF_KERNEL K2, a target and not a gate (the kernel for Lean 4's theory, `yo kernel check <export>`, which reads Lean exports and never Yo source (K-D7): every invalid proof of the Lean Kernel Arena's suite, pinned by hash, refused and every valid one accepted); UA-B (Generation B: `Pragma.AllowUnsafe` deleted, its 565 lines removed by `yo fix`; `Io` and `Allocator` fields private behind `from_raw`; MEMORY_SAFETY, the docs, the pack, `yo explain` and the CLI cases); [`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md) VF-1 as filler, not a gate (a `for` over a range or `xs.indices()` verifies with no invariant owed for its bounds, and its loop variable may be named in the leading `invariant(...)`; slips to v0.3.1 without moving the freeze); the `c_include` checker on, E0638 (VERDICTS-121); `yo test --timeout <s>` bounds each test's run, default 60 (proposed, [`SILK_ADOPTION_CANDIDATES`](backlog/SILK_ADOPTION_CANDIDATES.md) SK10; `issues/2026-12-17-yo-test-has-no-limit-on-a-tests-run-time.md`) |
| v0.2.94 | The 0.3 feature freeze (moved from v0.2.92 by VERDICTS-112): DEFAULT_ON_VERIFICATION S6c, the last item before v0.3.0, behind its eval (written specs are mandatory by default, for every function with a body, D11a; moved from v0.3.1 by D14; after PROOF_KERNEL K0 a spec is a contract checked at run time), with the spec sweep of the docs, the pack and the CLI cases before or with it (VERDICTS-104 measured 184 functions in `docs/en-US`, 11 in `pack/`, 296 in `tests/cli-cases`); beside the freeze and not part of it, PROOF_KERNEL KS (the spike: the fixtures' obligations as Lean propositions and one arithmetic pass, to measure early what the search can close) and then K3 (Lean core, then Mathlib, checked from Lean's export in a nightly job); either slips to v0.3.1 without moving the freeze |
| v0.3.0 | Cut right after S6c (maintainer, 2026-12-11; ~early January 2027): whole-series notes and the rest of the docs pass, which carries AGENT_ONLY_POSITION §5's words (PHILOSOPHY and the README slogan "Auditable by people"). The soundness claim (S) only if the open S1s are closed, and that is not a gate. 0.3 says of verification what is true of it: a contract is checked at run time; the kernel is in the release if K2 holds, and "checks Mathlib" is said only if K3 does; proofs of Yo programs arrive with K4 to K6 (PROOF_KERNEL), in `yo check` and `yo build`; 0.3 has no command that proves (K-D7) |

**v0.3.0 is the final 0.3 surface:** values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, `logic`/`lemma` (proof-only
text until the kernel path checks it: PROOF_KERNEL K4), and
generics checked against their `where` bounds (`duck(T)` opts out). `for` stays beside `while` ([`VERDICTS-120`](verdicts/VERDICTS-120-keep-for.md)): an `invariant(...)` clause in the loop's head is its invariant in both ([`VERDICTS-123`](verdicts/VERDICTS-123-loop-clauses-in-the-head.md)), and which `for` sources the verifier walks grows after 0.3 without a surface change ([`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md)). `gen` and
`coro` ship in 0.3 (maintainer, 2026-12-08); a gate miss means more repair
rounds, and a slip moves the freeze and v0.3.0, not the features. **Out of 0.3:**
[`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md), DEFAULT_ON_VERIFICATION
S6b, which after D14 is `proved_checks` defaulting to `Erase` and deletes nothing,
ZIG_STYLE_ALLOCATORS A5;
v0.4.0's theme is no libc. Erase by default (S6b) and proved by default (PROVED_BY_DEFAULT S7) wait for the kernel path to reach parity (PROOF_KERNEL K6); neither has a release.

**First after v0.3.0:** async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): `gen({ … }(io : Io) => …)` is a `Stream`; AG-1 in v0.3.1 behind its abort, benchmark and eval gates, AG-2 and AG-3 in v0.3.2. Async coroutines are not planned (COROUTINES Q7). Beside it: LH-3 (the handler literal `impl(closure)`) in v0.3.1 if its authorship eval LH-E shows a gain (it did not land by v0.2.89: LH-E has not run; [`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md) M2); PROOF_KERNEL K4 (obligations as Lean propositions; Z3's last verdicts are recorded and Z3 leaves CI there), and K2, KS or K3 if any missed v0.3.0; PROVED_BY_DEFAULT stage A keeps RV-1's counts and drops its solver measures (`rlimit_used`, `brittle`); std's contracts swept by v0.3.2, `src/`'s by v0.4.0, as contracts checked at run time. User-defined `Io` executors ([`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) EX-3): target v0.3.2 to v0.3.4, with the root `global_io` declaration and the strict check that a task waits only on its own executor in v0.3.3 (§16).

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then, after 0.3, scoped threads and lending iterators (P6, P7 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md); #2404).
  Generators ([`GENERATORS`](backlog/GENERATORS.md)): G-4 in v0.2.90. Coroutines
  ([`COROUTINES`](backlog/COROUTINES.md)): C-1 and C-3 in v0.2.89, C-2 and
  C-4 in v0.2.90. Async generators
  ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): first after v0.3.0. Lexical handlers
  ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md)): a handler is a trait
  value passed by argument and proved against its interface's contract
  (v0.2.88, with GCM-4), a resuming one is a `coro` and its driver, the
  handler literal `impl(closure)` in v0.3.1 if its eval shows a gain; no new
  control mechanism. User derivation as shape forms
  ([`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1b, v0.2.89).
- **B. Runtime.** Allocation-free async ([`ALLOCATION_FREE_ASYNC`](backlog/ALLOCATION_FREE_ASYNC.md)),
  `global_allocator`, and no libc by default
  ([`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md),
  [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md)). A direct
  WebAssembly backend ([`DIRECT_WASM_BACKEND`](backlog/DIRECT_WASM_BACKEND.md)):
  researched, unscheduled.
- **C. Performance.** Compiler memory and time
  ([`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md),
  [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md),
  [`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md)) and the generated
  code ([`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md)). The default
  verification mode's overhead on `check ./src`
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md) §4 G3, D16)
  is no longer an item: after PROOF_KERNEL K0 no build runs a solver.
- **D. Docs and agents.** An evals corpus
  ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS`](backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)).
  A SICP edition ([`SICP_IN_YO`](backlog/SICP_IN_YO.md), audited 2026-12-03)
  is feasible as a writing project and is **not scheduled**; its two
  prerequisites were filed as S2 bugs.
- **E. Verification.** Contracts on every function, checked at run time
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md), as
  [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) K0 amends it: Z3 leaves the product
  in v0.2.92 with `yo verify`, and stays CI's oracle, as tests only, until K4). A proof kernel for Lean 4's type theory,
  written in Yo (PROOF_KERNEL, decided 2026-12-19: K1 big naturals, K2 the Lean
  Kernel Arena's suite, KS a spike of K4 and K5 that measures the search, K3
  Mathlib checked from Lean's export, K4 obligations as
  Lean propositions and Z3 deleted, K5 the search passes, K6 parity: `yo check`, `yo compile` and `yo build` prove on the kernel path (K-D7)). After K6,
  erase by default (erasure is a build setting, D14)
  ([`SAFE_MODE`](backlog/SAFE_MODE.md),
  [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md)), then proved by default
  ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md): the flip when the tree is clean on the kernel path); every `for` walks ([`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md): ranges VF-1, then `&mut` walks, any `Iterator`, maps and sets in stage B); a proved core
  ([`PROVEN_CORE`](backlog/PROVEN_CORE.md)).
- **F. std and reach.** [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md),
  [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md),
  [`GITHUB_LINGUIST_SUPPORT`](backlog/GITHUB_LINGUIST_SUPPORT.md), a package
  registry ([`PACKAGE_MANAGER_DISTRIBUTION`](backlog/PACKAGE_MANAGER_DISTRIBUTION.md)),
  [`SEED_VERSION_AUTOMATION`](backlog/SEED_VERSION_AUTOMATION.md).

## Non-goals

- Out-competing Rust's zero-overhead abstractions or C's manual control.
- Region lifetimes in the surface language: an origin is a set of places
  ([`backlog/REFERENCES_AND_ORIGINS.md`](backlog/REFERENCES_AND_ORIGINS.md)).
- Runtime dependent types ([`reference/DEPENDENT_TYPES_POSITION.md`](reference/DEPENDENT_TYPES_POSITION.md)).
- A native or LLVM backend.
- An SMT solver in the product, a tactic language, or a logic of Yo's own for
  proofs: a proof is a term of Lean 4's theory, checked by a kernel written in
  Yo ([`backlog/PROOF_KERNEL.md`](backlog/PROOF_KERNEL.md), which reverses the
  non-goal this line held until 2026-12-19, "A self-hosted prover").
- Moving a started async task between threads.
