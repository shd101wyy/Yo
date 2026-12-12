# Yo Roadmap

**Updated 2026-12-12.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, verifies gradually,
compiles to readable C11, designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime and a
built-in verifier.

## Now: v0.2.88 to v0.3.0

Last published: v0.2.87 (2026-12-11), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.87>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.88 | AFA-8 Generation B (built: std starts `sleep`, `park`, `yield_now` and the join wait in place: 0 cells per channel round trip, `Mutex.lock`, `yield_now` and `timeout`; with G-1's Generation B); AFA-9 if adopted; G-2 (landed: a recursive generator boxes its recursive call, `Box(I) <: Iterator`, E0944's `yo fix` repair; a borrowing one waits for N2d), G-3 (G14, `try` in a `gen` body, landed with G-2; G15 stage 1 next), G-1's Generation B (built: the IoVTable entry is `yield_now`), the eval's eight-task scope run, and beside G-2 the `Box(C) <: Coroutine(R)` matcher fix (landed); C0 Generation B, part 1 (the compiler declares its heap: `src/main.yo` per target, `src/main-system.yo`), A3 (`ArenaAllocator` and `TlsfAllocator`, `std/heap/arena` and `std/heap/tlsf`); P-1 end (built: decision 20's `with(i, body)` deleted; an element is written with `xs(i).f = v` or `xs.index_mut(i)`) and P-4 rows 13 and 14 (row 14 built: `Error.source` lends `Option(&Dyn(Error))`, `AnyError` is `Box(Dyn(Error))` with no `Clone`, `root_cause` and `error_chain` lend; row 13 waits for `[T]`'s `IndexMut` and a `&mut [u8]` view of a list's spare capacity; row 8 waits for [a consumed holder returning its origin](../issues/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md)); P-3 and P-5 if N2 landed (std done); S4 ends (G3's bounds set and re-derived in CI), strings in the verifier's subset (SELF_VERIFICATION L1); DEFAULT_ON_VERIFICATION SF (D13: `yo verify --strict` and `--deny` deleted; in a module with the strict pragma every function is `ok` or the build fails; an unproved `law` fails in `verify+` too; Generation A built and parked on `v0288/sf`), then S2b (a trivial `ensures` is flagged, by probe and by shape; the `unprobed` and `restated` counts; a contract on an `extern` declaration is an error; D11a; built and parked on `v0288/s2b`); GCM-3 Generation B landed (the prelude's identity impls take their bounds; the seed bridge deleted; E0634 spells a parameterized trait as written); GCM-4: abstract verification of a generic body covers its bounds' members; LH-1 (a handler is a trait value, and a performer is proved against the interface's contract, inside GCM-4), LH-2 (observers: on a concrete receiver and OB3 landed; OB2, through a bound, with GCM-4); [`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1a (built: the shape forms `Type.fold_fields`, `Type.variant_index`, `Type.variant_name`; E0602 for an unmet bound at the call); [`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) JH-A (built: the compiler accepts `h.await()`, a handle's wait runs on its task's own `Io`, and `yo fix --handle-await` drops the argument; §16); [`COMPTIME_METAPROGRAMMING_AUDIT`](backlog/COMPTIME_METAPROGRAMMING_AUDIT.md) C6 Generation A (`source_location()`, `caller_location()`, `SourceLocation`; #2403); record spread removed (`...` in a record value is E0012; #2401) |
| v0.2.89 | AFA-8 Generation C (the cell entries of `sleep`, `park` and `yield` deleted); AFA-9 ends; G-4 (shaped by the scope run); ASYNC_GENERATORS AG-0b as filler (the model and corpus); [`COROUTINES`](backlog/COROUTINES.md) C-1 (with the coroutine benchmarks as its gate), C-3; ZIG_STYLE_ALLOCATORS C0 Generation B ends (`heap.Tlsf`, `heap.Debug`; `--allocator` on compile and build, `--heap-size`, `--debug-heap` and `AllocatorKind` deleted; a declared heap that links a Yo library is E0966; built on `v0289/c0end`, [`VERDICTS-115`](verdicts/VERDICTS-115-c0end-heap-tlsf-debug.md)), A4 if N2 landed; LH-3 (the handler literal `impl(closure)`) if its authorship eval LH-E shows a gain, else v0.3.1; EXTENSIBLE_DERIVE RF-1b (`fold_fields2`, `map_fields`, `build`); DEFAULT_ON_VERIFICATION SF Generation B (`build.verify` takes a name and a root; `--verify-mode` deleted; needs the v0.2.88 seed); SE Generation A (D14, [`VERDICTS-110`](verdicts/VERDICTS-110-verify-surface-before-0-3.md): `--proved-checks keep\|erase` decides both erasures by one rule; `Pragma.NoContracts` deleted); EFFECT_TS FX1-b (the blanket `AnyError` impl, on the seed that carries the matcher fix); USER_DEFINED_IO_EXECUTORS JH-B (`JoinHandle.await` takes no `io`: the prelude, std, tests and docs swept, 333 sites); C6 Generation B (std's `panic`, `assert` and `unwrap` take `loc` and report the caller, closing the [panic-site S3](../issues/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md); #2403); [`RUST_ADOPTION_CANDIDATES`](backlog/RUST_ADOPTION_CANDIDATES.md) `[T].split_at_mut`/`split_at` (#2405; [the slice-reborrow bug](../issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md) fixed in v0.2.88) |
| v0.2.90 | C-2, C-4; LH-4 (the resuming tier on `coro`), LH-5b (docs); DEFAULT_ON_VERIFICATION SE Generation B (`proved_checks` in `std/build.yo`; a `lemma` or a clause that cannot run fails unless proved), and G3's numbers measured on `check ./src` in the default mode; std filler as room allows (RUST_ADOPTION_CANDIDATES S1, S2, #2405: `min_by`/`max_by`, `unzip`, `dedup_by_key`/`dedup_by`, `is_sorted`, `HashMap.drain`; `BTreeSet` in v0.2.90 or v0.3.1) |
| v0.2.91 | DEFAULT_ON_VERIFICATION S6a (report by default; `Pragma.Verify` and `Pragma.VerifyOrAssert` deleted: 0.3 has no verification pragma; test files run, not proved; every module the tree's commands reach passes the lenient mode; D10; D11a's plumbing for every function with a body: its spec class, `runtime-checked`, the baseline file; std and `src/` gated against their baselines) if G3/G5/G6 hold (in v0.2.90 if they hold by then) |
| v0.2.92 | [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) UA-A ([`VERDICTS-112`](verdicts/VERDICTS-112-delete-allow-unsafe.md), Generation A: every raw operation and every call that passes a raw pointer inside `unsafe(...)`, an empty wrap an error, `yo unsafe-report` by function, RV-1's unsafe count per module; `Pragma.AllowUnsafe` accepted and ignored; the `unwrap`/`expect` ban replaced by a `requires`; `yo fix --unsafe-wraps` sweeps the tree) |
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
ZIG_STYLE_ALLOCATORS A5, and AFA-9 if its numbers do not justify it;
v0.4.0's theme is no libc and erase by default; proved by default (PROVED_BY_DEFAULT S7) targets about v0.6.0.

**First after v0.3.0:** async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): `gen({ … }(io : Io) => …)` is a `Stream`; AG-1 in v0.3.1 behind its abort, benchmark and eval gates, AG-2 and AG-3 in v0.3.2. Async coroutines are not planned (COROUTINES Q7). Beside it: PROVED_BY_DEFAULT stage A (measure: `rlimit_used`, `brittle`, RV-1's count of functions that are not `ok`) in v0.3.1 to v0.3.2; std's contracts swept by v0.3.2, `src/`'s by v0.4.0. User-defined `Io` executors ([`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) EX-3): target v0.3.2 to v0.3.4, with the root `global_io` declaration and the strict check that a task waits only on its own executor in v0.3.3 (§16).

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then, after 0.3, scoped threads and lending iterators (P6, P7 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md); #2404) (the D1 thread-reach holes A41/A42 closed in v0.2.83).
  `ctl`/`unwind` deleted, errors are values
  ([`ERRORS_AS_VALUES`](backlog/ERRORS_AS_VALUES.md)): `try` in v0.2.83 (E-1, landed;
  E-2's `yo fix --errors-as-values` landed, its pilot parked), std in v0.2.84,
  the compiler in v0.2.84–85, the mechanism out in v0.2.86 (E-5, built).
  Generators ([`GENERATORS`](backlog/GENERATORS.md)): design landed; G-0c's
  evidence built in v0.2.83 (§9.5); adopted 2026-12-08 (the model sound, AFA's
  frame code shareable); G-1 (v0.2.87) built the general suspendable body and
  `gen`, merged on the compiler benchmarks (round 1′) and the eval's gate run. Coroutines
  ([`COROUTINES`](backlog/COROUTINES.md)): `coro` adopted; C-1 in v0.2.89,
  gated on the typing model and on `gen` working. Async generators
  ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): designed 2026-12-08, first after v0.3.0; G-1a carries their constraints. Lexical handlers
  ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md)): adopted 2026-12-05; a handler is a trait
  value passed by argument and proved against its interface's contract
  (v0.2.88, with GCM-4), a resuming one is a `coro` and its driver, the
  handler literal `impl(closure)` in v0.2.89 if its eval shows a gain; no new
  control mechanism. No macros ([`REMOVE_MACROS`](backlog/REMOVE_MACROS.md), adopted
  2026-12-06): macro definitions deleted in v0.2.85 (RM-1), `derive` a compiler
  builtin over seven traits in v0.2.86 (RM-2), `quote`, `Expr` and `derive_rule`
  deleted in v0.2.87 (RM-3), the lowering channel renamed (RM-4); supersedes MACRO_AND_ISO_REMOVAL Part C; user
  derivation returns as shape forms
  ([`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1, v0.2.88–89).
- **B. Runtime.** Allocation-free async ([`ALLOCATION_FREE_ASYNC`](backlog/ALLOCATION_FREE_ASYNC.md);
  AFA-1 and AFA-2 in v0.2.83: future parameters specialized, the await graph
  recorded; a future is its captures until it starts, so one dropped cold
  costs no cell),
  `global_allocator`, and no libc by default
  ([`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md),
  [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md)).
- **C. Performance.** Compiler memory and time
  ([`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md),
  [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md),
  [`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md)) and the generated
  code ([`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md)).
- **D. Docs and agents.** One source of truth for agents (complete in
  v0.2.83: the docs gate is blocking and the pack cap enforced,
  [`AGENT_KNOWLEDGE_CONSOLIDATION`](reference/AGENT_KNOWLEDGE_CONSOLIDATION.md))
  and an evals corpus
  ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS`](backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)).
  A SICP edition ([`SICP_IN_YO`](backlog/SICP_IN_YO.md), audited 2026-12-03)
  is feasible as a writing project and is **not scheduled**; its two
  prerequisites were filed as S2 bugs.
- **E. Verification.** Soundness first (SPEC_AND_PROOF PR 1a/1b and
  DEFAULT_ON_VERIFICATION S2, v0.2.81); an early `return`, and so `try`, is an
  exit the verifier proves (ERRORS_AS_VALUES E-1v, v0.2.83, landed); then in parallel `logic` and `lemma`
  replace `ghost_fn` ([`SPEC_AND_PROOF`](backlog/SPEC_AND_PROOF.md): Generation A
  in v0.2.83, Generation B in v0.2.84, done)
  and verification on by default
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md) §3.1: the
  solver shipped (SD, v0.2.83) and incremental verification, then report by default); verified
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

## Done

- Self-hosting, from the previous release ([`archive/BOOTSTRAPPING.md`](archive/BOOTSTRAPPING.md)).
- Formal verification V1–V7 with Z3 ([`backlog/FORMAL_VERIFICATION.md`](backlog/FORMAL_VERIFICATION.md)).
- Incremental and chunked compilation ([`reference/INCREMENTAL_COMPILATION.md`](reference/INCREMENTAL_COMPILATION.md)).
- Coded diagnostics, `yo explain`, `yo fix` ([`reference/ERROR_DIAGNOSTICS_OVERHAUL.md`](reference/ERROR_DIAGNOSTICS_OVERHAUL.md)).
- `yo.toml`, `yo.lock` and `yo build` ([`reference/BUILD_SYSTEM.md`](reference/BUILD_SYSTEM.md)).
- macOS, Linux, Windows, wasm and a portable `yo.c` ([`reference/WASM_SUPPORT.md`](reference/WASM_SUPPORT.md)).
- `yo context` and agent scaffolding ([`reference/YO_CONTEXT.md`](reference/YO_CONTEXT.md)).
- Parallelism rules D1–D10 ([`reference/PARALLELISM_RULES.md`](reference/PARALLELISM_RULES.md)); no D1 hole is open (A41/A42 closed in v0.2.83).
- Pattern matching ([`reference/MATCH_PATTERN_MATCHING.md`](reference/MATCH_PATTERN_MATCHING.md)).
- Async state machines ([`reference/ASYNC_AWAIT_SITE_FUSION.md`](reference/ASYNC_AWAIT_SITE_FUSION.md)).
- Safe mode phases 0a–5b.2 ([`backlog/SAFE_MODE.md`](backlog/SAFE_MODE.md)).
- `Io` is an interface value and the emitted C runtime its native implementation: IO-1a–IO-1c, done (IO-1c ships in v0.2.83) ([`reference/IO_INTERFACE_AND_STD_RUNTIME.md`](reference/IO_INTERFACE_AND_STD_RUNTIME.md)).
- VALUES_BY_DEFAULT, closed at v0.2.82: every type a value, `Rc`/`Arc`/`Weak` without a collector, references with origins, no compile-time reference counting ([`reference/VALUES_AND_OWNERSHIP.md`](reference/VALUES_AND_OWNERSHIP.md); the campaign record and each release's scope: [`archive/VALUES_BY_DEFAULT.md`](archive/VALUES_BY_DEFAULT.md), [`archive/VBD_RELEASE_SCHEDULE.md`](archive/VBD_RELEASE_SCHEDULE.md)). Claim (L) is made: the language migration is complete. Claim (S) is not: test 7 passes, but known S1s remain open in safe code (lane A).

## Non-goals

- Out-competing Rust's zero-overhead abstractions or C's manual control.
- Region lifetimes in the surface language: an origin is a set of places
  ([`backlog/REFERENCES_AND_ORIGINS.md`](backlog/REFERENCES_AND_ORIGINS.md)).
- Runtime dependent types ([`reference/DEPENDENT_TYPES_POSITION.md`](reference/DEPENDENT_TYPES_POSITION.md)).
- A native or LLVM backend.
- A self-hosted prover: SMT solvers are the backend.
- Moving a started async task between threads.
