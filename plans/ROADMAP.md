# Yo Roadmap

**Updated 2026-12-10.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, verifies gradually,
compiles to readable C11, designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime and a
built-in verifier.

## Now: v0.2.87 to v0.3.0

Last published: v0.2.86 (2026-12-09), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.86>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.87 | ERRORS_AS_VALUES E-6c-2 (the future's effect row deleted; built and parked, needs the v0.2.86 seed); AFA-8 Generation A (the compiler places an executor operation in the frame that starts it; the runtime's in-place `sleep`, `park`, `yield` and join wait on every backend; std/sys operations are cold futures, submitted when awaited, which fixes the pending-`IoFuture` S1; std's Generation B built and parked on `v0287/afa8-genb`); G-1 (the general suspendable body: G-1a the suspension-kind parameter (built: the kind on each point, one numbering, per-kind liveness, one stack of suspendable bodies; ASYNC_GENERATORS §5's K1–K3 and K8), G-1b gen behind the benchmark and eval gates of GENERATORS §9; after E-6c-2); LH-5a (`yo effects` complete: handler parameters, lazy and suspending results, methods); P-2 (fs/path: `ToPath` and the path facades, VERDICTS-102) and P-1 end; P-4 rows 13 and 14 (row 8 waits for [a consumed holder returning its origin](../issues/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md)); ZIG_STYLE_ALLOCATORS C0 Generation A (built: the root `global_allocator` with `GlobalAlloc` and `System`, E0960–E0965, `link_bundled`; the library-heap question is open, due before Generation B); GCM-3 (Generation B): an operation no bound provides is an error at the definition; docs state the contract model; REMOVE_MACROS RM-3 (built: Generation B, `quote`, `Expr`, `derive_rule` and std's ten rules deleted, the `Error` and JSON derivations written as impls, a `derive` of any other trait is E0635; "No macros" in PHILOSOPHY), RM-4 (built: `ExprInfo.macro_expansion` becomes `lowered_to`, `g_macro_expansions` becomes `g_lowerings`, the per-consumer audit recorded; an identical emitted C); [default parameter values](../issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md) D-2 (the prelude's `spawn` and `BoxFuture.new` declare `alloc`); [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) A1 begins (DC-1 the decision registry and DC-3 landed; the RV-4 and RV-6 audits; TD-1's surface audit has run: [results](backlog/AGENT_ONLY_A1_RESULTS.md), with the pack loaded no surface form crosses TD-3's thresholds and without it function definition does); [EFFECT_TS](backlog/EFFECT_TS_ADOPTION_CANDIDATES.md) FX6 step 1 (the ambient set in `CAPABILITIES.md`; the `yo effects` report after 0.3) and FX1 (E0935 prints the conversion; the docs teach one error enum over several; no derive, [VERDICTS-103](verdicts/VERDICTS-103.md)); VCACHE (the verify cache lives in the project's `yo-out/verify-cache/e<EPOCH>/`, `yo cache gc` and `clean` collect the global one; CI restores it between runs) |
||||||| parent of 1c485f9a8 (refactor(lowering): RM-4 — the lowering channel is renamed (ExprInfo.lowered_to, g_lowerings, record_lowering/lookup_lowering, desugar_site) and audited per consumer)
| v0.2.87 | ERRORS_AS_VALUES E-6c-2 (the future's effect row deleted; built and parked, needs the v0.2.86 seed); AFA-8 Generation A (the compiler places an executor operation in the frame that starts it; the runtime's in-place `sleep`, `park`, `yield` and join wait on every backend; std/sys operations are cold futures, submitted when awaited, which fixes the pending-`IoFuture` S1; std's Generation B built and parked on `v0287/afa8-genb`); G-1 (the general suspendable body: G-1a the suspension-kind parameter (built: the kind on each point, one numbering, per-kind liveness, one stack of suspendable bodies; ASYNC_GENERATORS §5's K1–K3 and K8), G-1b gen behind the benchmark and eval gates of GENERATORS §9; after E-6c-2); LH-5a (`yo effects` complete: handler parameters, lazy and suspending results, methods); P-2 (fs/path: `ToPath` and the path facades, VERDICTS-102) and P-1 end; P-4 rows 13 and 14 (row 8 waits for [a consumed holder returning its origin](../issues/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md)); ZIG_STYLE_ALLOCATORS C0 Generation A (built: the root `global_allocator` with `GlobalAlloc` and `System`, E0960–E0965, `link_bundled`; the library-heap question is open, due before Generation B); GCM-3 (Generation B): an operation no bound provides is an error at the definition; docs state the contract model; REMOVE_MACROS RM-3 (built: Generation B, `quote`, `Expr`, `derive_rule` and std's ten rules deleted, the `Error` and JSON derivations written as impls, a `derive` of any other trait is E0635; "No macros" in PHILOSOPHY), RM-4 (the channel rename); [default parameter values](../issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md) D-2 (the prelude's `spawn` and `BoxFuture.new` declare `alloc`); [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) A1 begins (DC-1 the decision registry and DC-3 landed; the RV-4 and RV-6 audits, TD-1's surface audit); [EFFECT_TS](backlog/EFFECT_TS_ADOPTION_CANDIDATES.md) FX6 step 1 (the ambient set in `CAPABILITIES.md`; the `yo effects` report after 0.3) and FX1 (E0935 prints the conversion; the docs teach one error enum over several; no derive, [VERDICTS-103](verdicts/VERDICTS-103.md)); VCACHE (the verify cache lives in the project's `yo-out/verify-cache/e<EPOCH>/`, `yo cache gc` and `clean` collect the global one; CI restores it between runs) |
| v0.2.88 | AFA-8 Generation B (std starts `sleep`, `park`, `yield` and the join wait in place: 0 cells per channel round trip, `Mutex.lock` and `yield`; beside G-1b's `yield` rename); AFA-9 if adopted; G-2, G-3, G-1's Generation B (the IoVTable entry yield renamed), the eval's eight-task scope run, and beside G-2 the `Box(C) <: Coroutine(R)` matcher fix; C0 Generation B, A3; the extended prelude (VERDICTS-78 Q3); P-3 and P-5 if N2 landed (std done); S4 ends, strings in the verifier's subset; DEFAULT_ON_VERIFICATION SF (D13: `yo verify --strict` and `--deny` deleted; in a module with the strict pragma every function is `ok` or the build fails; an unproved `law` fails in `verify+` too), then S2b (a trivial `ensures` is flagged, by probe and by shape; the `unprobed` and `restated` counts; a contract on an `extern` declaration is an error; D11a); GCM-4: abstract verification of a generic body covers its bounds' members; LH-1 (a handler is a trait value, and a performer is proved against the interface's contract, inside GCM-4), LH-2 (observers; yields to G-3, CV-1 and S4); [`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1a (shape forms: `Type.fold_fields`, variant index and name); [`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) JH-A (the compiler accepts `h.await()`: a handle's wait runs on its task's own `Io`; §16) |
| v0.2.89 | AFA-8 Generation C (the cell entries of `sleep`, `park` and `yield` deleted); AFA-9 ends; G-4 (shaped by the scope run); ASYNC_GENERATORS AG-0b as filler (the model and corpus); [`COROUTINES`](backlog/COROUTINES.md) C-1 (with the coroutine benchmarks as its gate), C-3; ZIG_STYLE_ALLOCATORS A4 if N2 landed; LH-3 (the handler literal `impl(closure)`) if its authorship eval LH-E shows a gain, else v0.3.1; EXTENSIBLE_DERIVE RF-1b (`fold_fields2`, `map_fields`, `build`); DEFAULT_ON_VERIFICATION SF Generation B (`__yo_build_verify` takes three arguments; needs the v0.2.88 seed); EFFECT_TS FX1-b (the blanket `AnyError` impl, on the seed that carries the matcher fix); USER_DEFINED_IO_EXECUTORS JH-B (`JoinHandle.await` takes no `io`: the prelude, std, tests and docs swept, 333 sites) |
| v0.2.90 | C-2, C-4; LH-4 (the resuming tier on `coro`), LH-5b (docs); the 0.3 feature freeze; DEFAULT_ON_VERIFICATION S6a (report by default; D11a's plumbing for every function with a body: its spec class, `runtime-checked`, the baseline file; std and `src/` gated against their baselines) if G3/G5/G6 hold |
| v0.3.0 | A label release after the freeze (~early January 2027): whole-series notes and a docs pass, which carries AGENT_ONLY_POSITION §5's words (PHILOSOPHY and the README slogan "Auditable by people") and specifies the docs' and the pack's examples for D11a. The soundness claim (S) only if the open S1s are closed, and that is not a gate |

**v0.3.0 is the final 0.3 surface:** values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, `logic`/`lemma`, and
generics checked against their `where` bounds (`duck(T)` opts out). `gen` and
`coro` ship in 0.3 (maintainer, 2026-12-08); a gate miss means more repair
rounds, and a slip moves the freeze and v0.3.0, not the features. **Out of 0.3:**
[`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md), DEFAULT_ON_VERIFICATION
S6b, ZIG_STYLE_ALLOCATORS A5, and AFA-9 if its numbers do not justify it;
v0.4.0's theme is no libc and erase by default.

**First after v0.3.0:** async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): `gen({ … }(io : Io) => …)` is a `Stream`; AG-1 in v0.3.1 behind its abort, benchmark and eval gates, AG-2 and AG-3 in v0.3.2. Async coroutines are not planned (COROUTINES Q7). Beside it: DEFAULT_ON_VERIFICATION S6c in v0.3.1 (written specs are mandatory by default, for every function with a body, D11a); std's contracts swept by v0.3.2, `src/`'s by v0.4.0. User-defined `Io` executors ([`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) EX-3): target v0.3.2 to v0.3.4, with the root `global_io` declaration and the strict check that a task waits only on its own executor in v0.3.3 (§16).

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then scoped threads and lending iterators (the D1 thread-reach holes A41/A42 closed in v0.2.83).
  `ctl`/`unwind` deleted, errors are values
  ([`ERRORS_AS_VALUES`](backlog/ERRORS_AS_VALUES.md)): `try` in v0.2.83 (E-1, landed;
  E-2's `yo fix --errors-as-values` landed, its pilot parked), std in v0.2.84,
  the compiler in v0.2.84–85, the mechanism out in v0.2.86 (E-5, built).
  Generators ([`GENERATORS`](backlog/GENERATORS.md)): design landed; G-0c's
  evidence built in v0.2.83 (§9.5); adopted 2026-12-08 (the model sound, AFA's
  frame code shareable); G-1 (v0.2.87) builds the general suspendable body and
  merges on the compiler benchmarks and the eval's gate run, repaired until
  both are met. Coroutines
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
  std bodies after the split, then erase by default
  ([`SAFE_MODE`](backlog/SAFE_MODE.md),
  [`THEOREM_PROVING_DIRECTION`](backlog/THEOREM_PROVING_DIRECTION.md),
  [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md)); a proved core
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
