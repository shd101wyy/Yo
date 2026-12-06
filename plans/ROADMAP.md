# Yo Roadmap

**Updated 2026-12-06.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, verifies gradually,
compiles to readable C11, designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime and a
built-in verifier.

## Now: v0.2.85 to v0.3.0

Last published: v0.2.84 (2026-12-06), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.84>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.85 | E-4c/d, E-6b; AFA-5, AFA-6; STD_RUST_ALIGNMENT P-2 starts; [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md) A1 and A6; DEFAULT_ON_VERIFICATION S4 starts; [`GENERATORS`](backlog/GENERATORS.md) G-0d; PACKAGE_SOURCES_AND_MIRRORS stage 1 (lock v3 hash, token + retry, CI store cache); GCM-1: the bound check behind a census knob, counted over std, src and tests; `Integer` declares its operations; the verifier folds `from_int_literal`; [`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md) LH-0a (plan adopted) and LH-0b (an inherited trait contract is asserted at run time; the S1 fix, landing v0.2.85); [`REMOVE_MACROS`](backlog/REMOVE_MACROS.md) RM-1 (macro definitions and `Pragma.AllowMacroDef` deleted; a macro signature is a coded error; no seed gate) |
| v0.2.86 | E-5 (errors as values done: `ctl`/`unwind` deleted), E-6c (the row deleted); AFA-7; the generators decision; P-1 and P-4; GCM-2: std and src clean; the missing-bound warning on by default; `duck` enforced and contagious; `yo fix --generic-bounds`; REMOVE_MACROS RM-2 (`derive` a compiler builtin over ten traits, Generation A: the rules stay for the seed; a `derive` outside the module of a type with a private field is E0405) |
| v0.2.87 | AFA-8; G-1 (the general suspendable body); P-2 and P-1 end; ZIG_STYLE_ALLOCATORS C0 Generation A; GCM-3 (Generation B): an operation no bound provides is an error at the definition; docs state the contract model; REMOVE_MACROS RM-3 (Generation B: `quote`, `Expr`, `derive_rule` deleted; "No macros" enters PHILOSOPHY), RM-4 (the channel rename) |
| v0.2.88 | AFA-9 if adopted; G-2, G-3, and beside G-2 the `Box(C) <: Coroutine(R)` matcher fix; C0 Generation B, A3; the extended prelude (VERDICTS-78 Q3); P-3 and P-5 if N2 landed (std done); S4 ends, strings in the verifier's subset; GCM-4: abstract verification of a generic body covers its bounds' members; LH-1 (a handler is a trait value, and a performer is proved against the interface's contract, inside GCM-4), LH-2 (observers; yields to G-3, CV-1 and S4); [`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1a (shape forms: `Type.fold_fields`, variant index and name) if a lane is free |
| v0.2.89 | AFA-9 ends; G-4; [`COROUTINES`](backlog/COROUTINES.md) C-1 (with the coroutine benchmarks as its gate), C-3; ZIG_STYLE_ALLOCATORS A4 if N2 landed; LH-3 (the handler literal `impl(closure)`) if its authorship eval LH-E shows a gain, else v0.3.1; EXTENSIBLE_DERIVE RF-1b (`fold_fields2`, `map_fields`, `build`) if a lane is free |
| v0.2.90 | C-2, C-4; LH-4 (the resuming tier on `coro`), LH-5 (docs); the 0.3 feature freeze; DEFAULT_ON_VERIFICATION S6a (report by default) if G3/G5/G6 hold |
| v0.3.0 | A label release after the freeze (~early January 2027): whole-series notes and a docs pass. The soundness claim (S) only if the open S1s are closed, and that is not a gate |

**v0.3.0 is the final 0.3 surface:** values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, `logic`/`lemma`, and
generics checked against their `where` bounds (`duck(T)` opts out). If the
generators decision at v0.2.86 says no, v0.3.0 ships errors as values and
allocation-free async, and `gen` and `coro` move to v0.3.x. **Out of 0.3:**
[`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md), DEFAULT_ON_VERIFICATION
S6b, ZIG_STYLE_ALLOCATORS A5, and AFA-9 if its numbers do not justify it;
v0.4.0's theme is no libc and erase by default.

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then scoped threads and lending iterators (the D1 thread-reach holes A41/A42 closed in v0.2.83).
  `ctl`/`unwind` deleted, errors are values
  ([`ERRORS_AS_VALUES`](backlog/ERRORS_AS_VALUES.md)): `try` in v0.2.83 (E-1, landed;
  E-2's `yo fix --errors-as-values` landed, its pilot parked), std in v0.2.84,
  the compiler in v0.2.84–85, the mechanism out in v0.2.86.
  Generators ([`GENERATORS`](backlog/GENERATORS.md)): design landed; G-0c's
  evidence built in v0.2.83 (§9.5); decision at v0.2.86, after AFA-7/E-5,
  gated on the model, the benchmarks and the eval; G-1 (v0.2.87) builds the
  general suspendable body. Coroutines
  ([`COROUTINES`](backlog/COROUTINES.md)): `coro` adopted; C-1 in v0.2.89,
  gated on the typing model and on `gen` working. Lexical handlers
  ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md)): adopted 2026-12-05; a handler is a trait
  value passed by argument and proved against its interface's contract
  (v0.2.88, with GCM-4), a resuming one is a `coro` and its driver, the
  handler literal `impl(closure)` in v0.2.89 if its eval shows a gain; no new
  control mechanism. No macros ([`REMOVE_MACROS`](backlog/REMOVE_MACROS.md), adopted
  2026-12-06): macro definitions deleted in v0.2.85 (RM-1), `derive` a compiler
  builtin over ten traits in v0.2.86 (RM-2), `quote`, `Expr` and `derive_rule`
  deleted in v0.2.87 (RM-3); user derivation returns as shape forms
  ([`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1, v0.2.88–89) and then the
  one-word `derive(T, MyTrait)` (RF-2, [`RF2_USER_DERIVE`](backlog/RF2_USER_DERIVE.md), adopted
  2026-12-06: a `derive(T)` impl beside the trait over the `Fields(B)` bound,
  v0.3.1–v0.3.2; neither gates the freeze); supersedes
  MACRO_AND_ISO_REMOVAL Part C.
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
- VALUES_BY_DEFAULT, closed at v0.2.82: every type a value, `Rc`/`Arc`/`Weak` without a collector, references with origins, no compile-time reference counting ([`reference/VALUES_AND_OWNERSHIP.md`](reference/VALUES_AND_OWNERSHIP.md)). Claim (L) is made: the language migration is complete. Claim (S) is not: test 7 passes, but known S1s remain open in safe code (lane A).

The last three VALUES_BY_DEFAULT releases; the campaign record is
[`archive/VALUES_BY_DEFAULT.md`](archive/VALUES_BY_DEFAULT.md); each release's full scope is in
[`archive/VBD_RELEASE_SCHEDULE.md`](archive/VBD_RELEASE_SCHEDULE.md).

| Release | Content |
| --- | --- |
| v0.2.80 | Published 2026-11-26. The language migration is complete except for the value `str` alias: its deletion (S3b-`str` PR B) is a late rider of this release and is not in v0.2.81. The soundness claim is not made while known S1s stay open |
| v0.2.81 | Published 2026-11-30. Implicit dup deleted (VERDICTS-70 rows 7–14) and `Rc.strong_count`/`Arc.strong_count` replace the `ref_count` builtin (row 6); owned destructuring consumes its source; `Deref` forwarding deleted; `Display`/`Debug` replace `ToString`, with `${x:spec}` on every `Display` type and a template's literal spec checked at compile time (VERDICTS-78 Q2, Q3 PR 2, to-file item 5); std's Rust alignment S-1–S-4 and S-6; IO-1b and the `wasm32-wasip1` fix; variant patterns (VERDICTS-88); the spec/proof soundness rules ([`SPEC_AND_PROOF`](backlog/SPEC_AND_PROOF.md) PR 0, 1a, 1b); the async allocation baseline ([`ALLOCATION_FREE_ASYNC`](backlog/ALLOCATION_FREE_ASYNC.md) AFA-0); errors as values adopted ([`ERRORS_AS_VALUES`](backlog/ERRORS_AS_VALUES.md) E-0a); reserved binder names (VERDICTS-72 rule (b)). Not in this release: S3b-`str` PR B, the derive `Deref` arms and comptime-proj B (they wait for the v0.2.81 seed), VERDICTS-78 Q3 PR 3, S-5 |
| v0.2.82 | Published 2026-12-01. Implicit drop deleted (VERDICTS-70 row 15); VBD closes; a run-time `ensures` checked on every `return` (ERRORS_AS_VALUES E-0b, landed); the dead effect code deleted (E-0c, landed); the pieces that waited for the v0.2.81 seed (the derive `Deref` arms, comptime-proj B); VERDICTS-78 Q3 PR 3 (`append_to` and `Format` deleted, landed); S3b-`str` PR B, the value `str` alias deleted and `str`'s `slice_copy` replaced by the `&str` range projection (claim (L), landed). S-5 slipped to v0.2.84 |

## Non-goals

- Out-competing Rust's zero-overhead abstractions or C's manual control.
- Region lifetimes in the surface language: an origin is a set of places
  ([`backlog/REFERENCES_AND_ORIGINS.md`](backlog/REFERENCES_AND_ORIGINS.md)).
- Runtime dependent types ([`reference/DEPENDENT_TYPES_POSITION.md`](reference/DEPENDENT_TYPES_POSITION.md)).
- A native or LLVM backend.
- A self-hosted prover: SMT solvers are the backend.
- Moving a started async task between threads.
