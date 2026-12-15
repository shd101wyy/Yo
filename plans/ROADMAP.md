# Yo Roadmap

**Updated 2026-12-14.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, verifies gradually,
compiles to readable C11, designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime and a
built-in verifier.

## Now: v0.2.89 to v0.3.0

Last published: v0.2.88 (2026-12-14), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.88>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.89 | AFA-9a (the timer node and the park token stop allocating: 0 mallocs per channel round trip, `Mutex.lock` and `timeout`; VERDICTS-119, adopted 2026-12-13); [`GENERATORS`](backlog/GENERATORS.md) G-2's borrowing recursive generator (waits for N2d); G-3's G15b (the verifier proves `yields`: §9.4's four proof fixtures); the eval's eight-task scope run (runs on the v0.2.88 release build; shapes G-4); G-4 (shaped by the scope run); ASYNC_GENERATORS AG-0b's rest as filler (the C model of §8's benchmarks; the eval's tasks and guides); [`COROUTINES`](backlog/COROUTINES.md) C-1 (built: `coro`, `Coroutine(R)`, C1–C13 and C16; the benchmarks in its PR), C-3 (built: C14; CV-1a, the three per-step clauses checked at run time, [`VERDICTS-118`](verdicts/VERDICTS-118-cv1-coroutine-contracts.md)); [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md) P1b-1a (R-ASSIGN: `r = f(..)` re-points, VERDICTS-117); ZIG_STYLE_ALLOCATORS C0 Generation B ends (`heap.Tlsf`, `heap.Debug`; `--allocator` on compile and build, `--heap-size`, `--debug-heap` and `AllocatorKind` deleted; a declared heap that links a Yo library is E0966; built on `v0289/c0end`, [`VERDICTS-115`](verdicts/VERDICTS-115-c0end-heap-tlsf-debug.md)), A4 if N2 landed; [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md) P-4 rows 13 and 8 (row 13 waits for `[T]`'s `IndexMut` and a `&mut [u8]` view of a list's spare capacity; row 8 waits for [a consumed holder returning its origin](../issues/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md)); P-3 and P-5 if N2 landed (std done); LH-3 (the handler literal `impl(closure)`) if its authorship eval LH-E shows a gain, else v0.3.1; EXTENSIBLE_DERIVE RF-1b landed (`fold_fields2`, `map_fields`, `build`, `try_build`; [VERDICTS-116](verdicts/VERDICTS-116-rf1b-shape-forms.md); RF-1 gates run; [binding a fold's reference result with `:=`](../issues/2026-12-13-binding-a-shape-forms-reference-result-with-colon-equals-is-e0901.md)); DEFAULT_ON_VERIFICATION SF Generation B (`build.verify` takes a name and a root; `--verify-mode` deleted; needs the v0.2.88 seed; built and parked on `v0289/sfb`); SE Generation A (D14, [`VERDICTS-110`](verdicts/VERDICTS-110-verify-surface-before-0-3.md): `--proved-checks keep\|erase` decides both erasures by one rule; `Pragma.NoContracts` deleted; built and parked on `v0289/se`); EFFECT_TS FX1-b (the blanket `AnyError` impl beside the six per-enum `From` impls, with the `<:` witness member call fix; E0935's `AnyError` repair names the `Error` + `Clone` bounds; on the v0.2.88 seed that carries the generic-impl matcher fix); USER_DEFINED_IO_EXECUTORS JH-B (built: `JoinHandle.await` takes no `io`; the prelude, std, tests, benches, docs, the pack and the instruction files swept, and the pass-`io` lowering and `yo fix --handle-await` deleted); C6 Generation B (std's `panic`, `assert` and `unwrap` take `loc` and report the caller, closing the [panic-site S3](../issues/fixed/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md); #2403; lane `v0289/c6b`); [`RUST_ADOPTION_CANDIDATES`](backlog/RUST_ADOPTION_CANDIDATES.md) `[T].split_at_mut`/`split_at` landed (#2405; over [the slice-reborrow fix](../issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md) of v0.2.88) |
| v0.2.90 | first, the evaluator allocation regression of v0.2.89 fixed ([issue](../issues/2026-12-15-coro3-step-clause-splice-raises-the-evaluator-allocation-count-for-every-function.md); blocks the cut); AFA-9 Generation A (every backend operation has an in-place entry on every backend); C-2, C-4; COROUTINES CV-1b after G15b (the proofs of `accepts`, `yields`, `completes`); BORROW_CHECKER_COMPLETENESS P1b-1b (R-ASSIGN for any `&T` value: `r = t`, `r = h.r`); LH-4 (the resuming tier on `coro`), LH-5b (docs); DEFAULT_ON_VERIFICATION SE Generation B (`proved_checks` in `std/build.yo`; a `lemma` or a clause that cannot run fails unless proved), and G3's numbers measured on `check ./src` in the default mode; the six per-enum `AnyError` impls deleted (FX1-b's second half, on the seed that carries the witness fix); std filler as room allows (RUST_ADOPTION_CANDIDATES S1, S2, #2405: `min_by`/`max_by`, `unzip`, `dedup_by_key`/`dedup_by`, `is_sorted`, `HashMap.drain`; `BTreeSet` in v0.2.90 or v0.3.1) |
| v0.2.91 | AFA-9 Generation B (the prelude's operations take `op : *IoOp` and `std/sys` starts every operation in place: 0 mallocs per std I/O call; the four caller-less entries deleted); DEFAULT_ON_VERIFICATION S6a (report by default; `Pragma.Verify` and `Pragma.VerifyOrAssert` deleted: 0.3 has no verification pragma; test files run, not proved; every module the tree's commands reach passes the lenient mode; D10; D11a's plumbing for every function with a body: its spec class, `runtime-checked`, the baseline file; std and `src/` gated against their baselines) if G3/G5/G6 hold (in v0.2.90 if they hold by then) |
| v0.2.92 | AFA-9 Generation C (the cell entries deleted): AFA-9 ends; [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) UA-A ([`VERDICTS-112`](verdicts/VERDICTS-112-delete-allow-unsafe.md), Generation A: every raw operation and every call that passes a raw pointer inside `unsafe(...)`, an empty wrap an error, `yo unsafe-report` by function, RV-1's unsafe count per module; `Pragma.AllowUnsafe` accepted and ignored; the `unwrap`/`expect` ban replaced by a `requires`; `yo fix --unsafe-wraps` sweeps the tree) |
| v0.2.93 | UA-B (Generation B: `Pragma.AllowUnsafe` deleted, its 565 lines removed by `yo fix`; `Io` and `Allocator` fields private behind `from_raw`; MEMORY_SAFETY, the docs, the pack, `yo explain` and the CLI cases) |
| v0.2.94 | The 0.3 feature freeze (moved from v0.2.92 by VERDICTS-112): DEFAULT_ON_VERIFICATION S6c, the last item before v0.3.0, behind its eval (written specs are mandatory by default, for every function with a body, D11a; moved from v0.3.1 by D14), with the spec sweep of the docs, the pack and the CLI cases before or with it (VERDICTS-104 measured 184 functions in `docs/en-US`, 11 in `pack/`, 296 in `tests/cli-cases`) |
| v0.3.0 | Cut right after S6c (maintainer, 2026-12-11; ~early January 2027): whole-series notes and the rest of the docs pass, which carries AGENT_ONLY_POSITION §5's words (PHILOSOPHY and the README slogan "Auditable by people"). The soundness claim (S) only if the open S1s are closed, and that is not a gate |

**v0.3.0 is the final 0.3 surface:** values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, `logic`/`lemma`, and
generics checked against their `where` bounds (`duck(T)` opts out). `gen` and
`coro` ship in 0.3 (maintainer, 2026-12-08); a gate miss means more repair
rounds, and a slip moves the freeze and v0.3.0, not the features. **Out of 0.3:**
[`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md), DEFAULT_ON_VERIFICATION
S6b, which after D14 is `proved_checks` defaulting to `Erase` and deletes nothing,
ZIG_STYLE_ALLOCATORS A5;
v0.4.0's theme is no libc and erase by default; proved by default (PROVED_BY_DEFAULT S7) targets about v0.6.0.

**First after v0.3.0:** async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): `gen({ … }(io : Io) => …)` is a `Stream`; AG-1 in v0.3.1 behind its abort, benchmark and eval gates, AG-2 and AG-3 in v0.3.2. Async coroutines are not planned (COROUTINES Q7). Beside it: PROVED_BY_DEFAULT stage A (measure: `rlimit_used`, `brittle`, RV-1's count of functions that are not `ok`) in v0.3.1 to v0.3.2; std's contracts swept by v0.3.2, `src/`'s by v0.4.0. User-defined `Io` executors ([`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) EX-3): target v0.3.2 to v0.3.4, with the root `global_io` declaration and the strict check that a task waits only on its own executor in v0.3.3 (§16).

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then, after 0.3, scoped threads and lending iterators (P6, P7 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md); #2404).
  Generators ([`GENERATORS`](backlog/GENERATORS.md)): G-4 in v0.2.89. Coroutines
  ([`COROUTINES`](backlog/COROUTINES.md)): C-1 in v0.2.89,
  gated on the typing model and on `gen` working. Async generators
  ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): first after v0.3.0. Lexical handlers
  ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md)): a handler is a trait
  value passed by argument and proved against its interface's contract
  (v0.2.88, with GCM-4), a resuming one is a `coro` and its driver, the
  handler literal `impl(closure)` in v0.2.89 if its eval shows a gain; no new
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
  code ([`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md)).
- **D. Docs and agents.** An evals corpus
  ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS`](backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)).
  A SICP edition ([`SICP_IN_YO`](backlog/SICP_IN_YO.md), audited 2026-12-03)
  is feasible as a writing project and is **not scheduled**; its two
  prerequisites were filed as S2 bugs.
- **E. Verification.** Report by default
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md)); verified
  std bodies after the split, then erase by default (erasure is a build setting, D14)
  ([`SAFE_MODE`](backlog/SAFE_MODE.md),
  [`THEOREM_PROVING_DIRECTION`](backlog/THEOREM_PROVING_DIRECTION.md),
  [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md)), then proved by default
  ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md): measured from v0.3.1; the flip when the tree is clean, not before v0.6.0); a proved core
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
- A self-hosted prover: SMT solvers are the backend.
- Moving a started async task between threads.
