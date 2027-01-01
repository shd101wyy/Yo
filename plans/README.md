# plans/ — design and planning documents

One markdown file per feature design, migration plan or campaign. New design
and plan documents go here (see `AGENTS.md`). Every doc states its status in
its first lines, so this index does not repeat status or history — open the
doc.

## Layout

| Location     | Meaning                                                                                       |
| ------------ | --------------------------------------------------------------------------------------------- |
| `./*.md`     | **Active**: plans driving work right now, and nothing else.                                   |
| `reference/` | **Landed designs and decisions**: shipped, still true, authoritative.                         |
| `backlog/`   | **Backlog**: written but not started, or explicitly parked.                                   |
| `archive/`   | **Closed**: finished campaigns, rejected proposals, superseded handovers, each with a banner. |
| `verdicts/`  | **Rulings**: the binding design verdicts `VERDICTS-1`…`VERDICTS-104`, published as written; each file's H1 is its index. The fact-base paths they cite under `~/Workspace/Yo-wt/` are not in the repo. |

The binding decisions are rows of [`DECISIONS.tsv`](DECISIONS.tsv). A proposal (a plan or an `issues/questions/` doc) first runs `scripts/decisions-for.sh <subject>…` on its subjects, and names the rows it would change in a `Touches: <id>, <id>` line, which `scripts/check-decisions.sh` checks.

A plan or verdict written before 2026-12-25 may say "the 0.3 freeze", "before the freeze" or "after the freeze". There is no freeze, at any release ([`DECISIONS.tsv`](DECISIONS.tsv), `AGENTS.never-freeze`): read such a slot as the order the work was planned in.

## Active

CI_ONE_HOUR's phases are the active plan. Everything else is in `backlog/`,
in the order of [`ROADMAP.md`](ROADMAP.md).

- [`ROADMAP.md`](ROADMAP.md) — the language and product roadmap, one line per
  item. [`backlog/SERIES_0_3.md`](backlog/SERIES_0_3.md) lists the items of each
  release and theme after v0.3.0.
- [`OLD_NAMES.md`](OLD_NAMES.md) — names that records use and the tree no longer has, with what each is today.
- [`CI_ONE_HOUR.md`](CI_ONE_HOUR.md) — the battery's measured critical path,
  phase 1 (identical coverage), phase 2 with the adopted decisions D1 and D2
  (the native legs in `native.yml`, a compiler build cache), and the
  remaining decisions.

VALUES_BY_DEFAULT closed at v0.2.82. Its decisions (1–50, A1–A6) are
[`reference/VALUES_AND_OWNERSHIP.md`](reference/VALUES_AND_OWNERSHIP.md); the
rulings behind them are in `verdicts/`; the campaign record and its handovers
are in `archive/` (below).

## Reference (`reference/`)

| Area                   | Docs                                                                                                                                                                                                                                                                                                           |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Language policy        | [`DEPENDENT_TYPES_POSITION`](reference/DEPENDENT_TYPES_POSITION.md), [`FUNCTION_OVERLOADING_POLICY`](reference/FUNCTION_OVERLOADING_POLICY.md), [`OPERATOR_SET_AND_PRECEDENCE`](reference/OPERATOR_SET_AND_PRECEDENCE.md), [`PREFIX_OPERATOR_OPERAND_RULE`](reference/PREFIX_OPERATOR_OPERAND_RULE.md), [`LAZY_TOPLEVEL_BINDINGS`](reference/LAZY_TOPLEVEL_BINDINGS.md), [`MEMBER_VISIBILITY`](reference/MEMBER_VISIBILITY.md), [`REMOVE_OPEN_BUILTIN`](reference/REMOVE_OPEN_BUILTIN.md), [`MATCH_PATTERN_MATCHING`](reference/MATCH_PATTERN_MATCHING.md), [`BRACE_BLOCKS`](reference/BRACE_BLOCKS.md), [`SOURCE_TEXT`](reference/SOURCE_TEXT.md), [`REMOVE_MACROS`](reference/REMOVE_MACROS.md), [`ERRORS_AS_VALUES`](reference/ERRORS_AS_VALUES.md), [`GENERATORS`](reference/GENERATORS.md), [`COROUTINES`](reference/COROUTINES.md) |
| Types and traits       | [`ASSOCIATED_TYPES`](reference/ASSOCIATED_TYPES.md), [`HIGHER_KINDED_TYPES`](reference/HIGHER_KINDED_TYPES.md), [`GADTS`](reference/GADTS.md), [`DERIVE_TRAITS`](reference/DERIVE_TRAITS.md), [`INDEX_TRAIT`](reference/INDEX_TRAIT.md), [`COMPTIME_INDEX`](reference/COMPTIME_INDEX.md), [`TYPE_REFLECTION`](reference/TYPE_REFLECTION.md), [`TYPE_IDENTITY`](reference/TYPE_IDENTITY.md), [`ERROR_TRAIT_AND_TYPEID`](reference/ERROR_TRAIT_AND_TYPEID.md), [`FUNCTOR_APPLICATIVE_MONAD`](reference/FUNCTOR_APPLICATIVE_MONAD.md), [`GENERIC_CONTRACT_MODEL`](reference/GENERIC_CONTRACT_MODEL.md) |
| Memory and ownership   | [`VALUES_AND_OWNERSHIP`](reference/VALUES_AND_OWNERSHIP.md), [`MEMORY_SAFETY`](reference/MEMORY_SAFETY.md), [`THREAD_LOCAL_STORAGE`](reference/THREAD_LOCAL_STORAGE.md), [`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE`](reference/THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md), [`FIXED_REGION_ALLOCATOR`](reference/FIXED_REGION_ALLOCATOR.md), [`EXPLICIT_ALLOCATORS`](reference/EXPLICIT_ALLOCATORS.md), [`ALLOCATOR_PLACEMENT`](reference/ALLOCATOR_PLACEMENT.md), [`WINDOWS_ALLOCATOR_DECISION`](reference/WINDOWS_ALLOCATOR_DECISION.md) |
| std                    | [`STRING_DESIGN`](reference/STRING_DESIGN.md), [`IO_INTERFACE_AND_STD_RUNTIME`](reference/IO_INTERFACE_AND_STD_RUNTIME.md), [`HASHER_REDESIGN`](reference/HASHER_REDESIGN.md), [`REGEX_ENGINE`](reference/REGEX_ENGINE.md), [`ASYNC_ITERATION_STREAM`](reference/ASYNC_ITERATION_STREAM.md), [`ALLOCATION_FREE_ASYNC`](reference/ALLOCATION_FREE_ASYNC.md) |
| Verification           | [`SPEC_AND_PROOF`](reference/SPEC_AND_PROOF.md), [`VERIFICATION_COVERAGE`](reference/VERIFICATION_COVERAGE.md) (what can be proved, what cannot, and why) |
| Licences | [`THIRD_PARTY_LICENCES`](reference/THIRD_PARTY_LICENCES.md) (work by others in the tree and the downloads, and how each licence is met) |
| Compiler               | [`ERROR_DIAGNOSTICS_OVERHAUL`](reference/ERROR_DIAGNOSTICS_OVERHAUL.md), [`INCREMENTAL_COMPILATION`](reference/INCREMENTAL_COMPILATION.md), [`INCREMENTAL_COMPILATION_ZIG_LESSONS`](reference/INCREMENTAL_COMPILATION_ZIG_LESSONS.md), [`CHUNKED_C_EMISSION`](reference/CHUNKED_C_EMISSION.md), [`ASYNC_AWAIT_SITE_FUSION`](reference/ASYNC_AWAIT_SITE_FUSION.md), [`CIRCULAR_DEPENDENCIES`](reference/CIRCULAR_DEPENDENCIES.md), [`C_INCLUDE_EXTERN_MODULE_VALUE`](reference/C_INCLUDE_EXTERN_MODULE_VALUE.md), [`WASM_SUPPORT`](reference/WASM_SUPPORT.md), [`MATCHING_LOGIC_RESEARCH`](reference/MATCHING_LOGIC_RESEARCH.md) |
| Build and distribution | [`BUILD_SYSTEM`](reference/BUILD_SYSTEM.md), [`STEP_API_AND_GLOBAL_CACHE`](reference/STEP_API_AND_GLOBAL_CACHE.md), [`DEPENDENCY_MANAGEMENT`](reference/DEPENDENCY_MANAGEMENT.md), [`VERSION_MANAGEMENT`](reference/VERSION_MANAGEMENT.md), [`TARGET_TRIPLES`](reference/TARGET_TRIPLES.md), [`RELEASE_ASSET_TRIPLES`](reference/RELEASE_ASSET_TRIPLES.md), [`PORTABLE_C_DISTRIBUTION`](reference/PORTABLE_C_DISTRIBUTION.md), [`DROP_LIBURING`](reference/DROP_LIBURING.md), [`LINUX_ASYNC_IO_PERFORMANCE`](reference/LINUX_ASYNC_IO_PERFORMANCE.md), [`MACOS_ASYNC_IO_PERFORMANCE`](reference/MACOS_ASYNC_IO_PERFORMANCE.md) |
| Tooling                | [`YO_CONTEXT`](reference/YO_CONTEXT.md), [`AGENT_KNOWLEDGE_CONSOLIDATION`](reference/AGENT_KNOWLEDGE_CONSOLIDATION.md), [`INIT_AGENT_SCAFFOLD`](reference/INIT_AGENT_SCAFFOLD.md), [`DOCUMENTATION_GENERATION`](reference/DOCUMENTATION_GENERATION.md), [`DOC_TAGS_AND_IDE`](reference/DOC_TAGS_AND_IDE.md), [`FMT_CALLEE_PREFIX_CANONICALIZATION`](reference/FMT_CALLEE_PREFIX_CANONICALIZATION.md) |

## Backlog and archive

`backlog/` holds everything that is written but not in progress. Each doc's
first lines carry a dated status: every doc was trued against the tree on
2026-11-07, and those notes start with "Trued 2026-11-07". The 2026-12-16
audit re-checked each one; a status it found stale carries a note that
starts with "Trued 2026-12-16". The 2026-12-22 cleanup checked every backlog
doc against `origin/develop` `3a4b8df9ab` item by item; its notes start with
"Trued 2026-12-22" and say what is built, what is not, and which sentences
below them are no longer true. The notes were read again on 2026-12-23 against
v0.2.92, and what that release changed is in them. The order of work is
[`ROADMAP.md`](ROADMAP.md) and [`SERIES_0_3`](backlog/SERIES_0_3.md). The lanes
below only group the backlog by subject; they order nothing:

| Lane | Docs |
| --- | --- |
| A. Soundness and language | [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md), [`COMPTIME_METAPROGRAMMING_AUDIT`](backlog/COMPTIME_METAPROGRAMMING_AUDIT.md), [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md), [`LOWERED_IR`](backlog/LOWERED_IR.md) (decided 2026-12-23; L1 is the loan-facts pass's builder; scheduled v0.2.95 to v0.2.99 by its §14), [`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) (the design of VERDICTS-130's pass; built in v0.2.95, the checker from v0.2.96), [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md), [`OWNERSHIP_BORROWING_ORIGINS_AUDIT`](backlog/OWNERSHIP_BORROWING_ORIGINS_AUDIT.md), [`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md), [`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md), [`COMPOSABLE_EFFECTS`](backlog/COMPOSABLE_EFFECTS.md), [`COALESCING_OPERATOR`](backlog/COALESCING_OPERATOR.md) (PAUSED 2026-12-24 by the maintainer: `a ?? b` on an `Option`) |
| B. Runtime and platform | [`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md), [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md), [`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md) (ruled 2027-01-01, VERDICTS-141: Linux without a C library is a target asked for by its triple, never the default; its phases are in FREESTANDING §8), [`FREESTANDING`](backlog/FREESTANDING.md) (decided 2027-01-01, VERDICTS-140: one floor for every target with no operating system, `wasm32-unknown-unknown` first), [`DIRECT_WASM_BACKEND`](backlog/DIRECT_WASM_BACKEND.md) (ruled 2027-01-01, VERDICTS-140: WebAssembly without Emscripten, phases in its §9), [`BUNDLED_TOOLCHAIN`](backlog/BUNDLED_TOOLCHAIN.md) (decided 2026-12-25, VERDICTS-138: Yo's own clang and lld with the C library of every target, staged by host), [`LLVM_BACKEND`](backlog/LLVM_BACKEND.md) (decided 2026-12-25, VERDICTS-137: the default before v0.3.0, per target by gate, with the C backend kept; written beside the YIR campaign in v0.2.95 to v0.2.99, the flip in v0.2.100) |
| C. Performance | [`COMPILE_TIME`](backlog/COMPILE_TIME.md) (the goal of 2026-12-27, faster and smaller than Rust; it orders the docs after it), [`INSTANCES_BY_SUBSTITUTION`](backlog/INSTANCES_BY_SUBSTITUTION.md) (measured, not adopted), [`EVALUATOR_PERFORMANCE`](backlog/EVALUATOR_PERFORMANCE.md) (adopted 2026-12-17; EP14 in v0.2.91), [`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md), [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md), [`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md), [`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md) |
| D. Docs and the agent loop | [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) (adopted 2026-12-09; A1 from v0.2.87), [`PROPERTY_TESTS`](backlog/PROPERTY_TESTS.md) (adopted 2027-01-01, parked, v0.3.1), [`UNUSED_CODE_WARNINGS`](backlog/UNUSED_CODE_WARNINGS.md) (adopted 2026-12-30) |
| E. Verification | [`SAFE_MODE`](backlog/SAFE_MODE.md), [`SAFE_MODE_5B_VERIFIED_GUARD_ELISION`](backlog/SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md), [`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md), [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md), [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md), [`KERNEL_LEAN_CORE_TRIAL`](backlog/KERNEL_LEAN_CORE_TRIAL.md) (measured 2026-12-30), [`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md), [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md), [`PROVEN_CORE`](backlog/PROVEN_CORE.md), [`FORMAL_VERIFICATION`](backlog/FORMAL_VERIFICATION.md) |
| F. std and reach | [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md), [`ASYNC_DEADLINE_COMBINATOR`](backlog/ASYNC_DEADLINE_COMBINATOR.md), [`RAW_AND_FENCED_STRING_LITERALS`](backlog/RAW_AND_FENCED_STRING_LITERALS.md), [`MODULE_PREFIX_STUTTER_REMAINDER`](backlog/MODULE_PREFIX_STUTTER_REMAINDER.md), [`LANGUAGE_FEATURE_CANDIDATES`](backlog/LANGUAGE_FEATURE_CANDIDATES.md), [`PACKAGE_MANAGER_DISTRIBUTION`](backlog/PACKAGE_MANAGER_DISTRIBUTION.md), [`PACKAGE_SOURCES_AND_MIRRORS`](backlog/PACKAGE_SOURCES_AND_MIRRORS.md), [`SEED_VERSION_AUTOMATION`](backlog/SEED_VERSION_AUTOMATION.md), [`GITHUB_LINGUIST_SUPPORT`](backlog/GITHUB_LINGUIST_SUPPORT.md), [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md) |
| User derivation (after [`REMOVE_MACROS`](reference/REMOVE_MACROS.md)) | [`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) (RF-J open); [`RF2_USER_DERIVE`](backlog/RF2_USER_DERIVE.md) is a parked design record, not scheduled |
| Candidate catalogues (pull-only: an item enters a release when a release needs it) | [`KOTLIN_ADOPTION_CANDIDATES`](backlog/KOTLIN_ADOPTION_CANDIDATES.md), [`EFFECT_TS_ADOPTION_CANDIDATES`](backlog/EFFECT_TS_ADOPTION_CANDIDATES.md), [`AENEAS_VERUS_ADOPTION_CANDIDATES`](backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md), [`ANNEAL_ADOPTION_CANDIDATES`](backlog/ANNEAL_ADOPTION_CANDIDATES.md), [`DAFNY_ADOPTION_CANDIDATES`](backlog/DAFNY_ADOPTION_CANDIDATES.md), [`WHILEY_WHY3_ADOPTION_CANDIDATES`](backlog/WHILEY_WHY3_ADOPTION_CANDIDATES.md), [`HYLO_ADOPTION_CANDIDATES`](backlog/HYLO_ADOPTION_CANDIDATES.md), [`ROC_ADOPTION_CANDIDATES`](backlog/ROC_ADOPTION_CANDIDATES.md), [`AUSTRAL_ADOPTION_CANDIDATES`](backlog/AUSTRAL_ADOPTION_CANDIDATES.md), [`MOJO_ADOPTION_CANDIDATES`](backlog/MOJO_ADOPTION_CANDIDATES.md), [`UNISON_ADOPTION_CANDIDATES`](backlog/UNISON_ADOPTION_CANDIDATES.md), [`SILK_ADOPTION_CANDIDATES`](backlog/SILK_ADOPTION_CANDIDATES.md), [`RATTLE_ADOPTION_CANDIDATES`](backlog/RATTLE_ADOPTION_CANDIDATES.md), [`BLOOD_ADOPTION_CANDIDATES`](backlog/BLOOD_ADOPTION_CANDIDATES.md) |

`archive/` holds closed records: landed campaigns, refuted or superseded
proposals, and finished audits, each with a banner. Its numbers are frozen at
their writing dates. The 2026-11-07 audit archived these, among others:
- landed: `ASYNC_IO_API_AUDIT`, `ASYNC_STATE_MACHINE_GENERATION`,
  `STRING_VALUE_SEMANTICS`, `WEAK_AND_UNCOLLECTED_RC`,
  `STATIC_ARGUMENT_INFERENCE`, `ATS_STYLE_INDEXED_TYPES`,
  `ATS_LESSONS_BEYOND_INDEXED_TYPES`, `OVERLOADING_REDESIGN`;
- superseded by later decisions: `ARENA_ALLOCATOR_FEASIBILITY`,
  `LIFETIME_REPLACEMENT_PATTERNS`, `NODEJS_API_IMPLEMENTATION_PLAN`,
  `TYPEVALUE_HASH_CONSING`, `UNSAFE_SCOPING_AND_POINTER_ITERATORS`;
- 2023 scratch: `IDEA`, `IN_DESIGN`.

`THEOREM_PROVING_DIRECTION` and `THEOREM_PROVING_NEXT` were archived on
2026-12-19, superseded by [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md), whose §9
lists what carries over from them.

`SELF_VERIFICATION` as written for the Z3 path was archived on 2026-12-21
(`archive/SELF_VERIFICATION.md`): the sweep, the levers' encodings, the milestone
estimates and D1 to D5. [`backlog/SELF_VERIFICATION.md`](backlog/SELF_VERIFICATION.md)
is its successor, the claim ladder suspended until PROOF_KERNEL K6.

The VALUES_BY_DEFAULT campaign was archived at v0.2.82: the plan
(`VALUES_BY_DEFAULT`, whose decisions live on in
`reference/VALUES_AND_OWNERSHIP.md`), its seventeen handover records (the
release schedule, the v0.2.79 retirements ledger, the dated `VBD_HANDOVER_*`
files, `VBD_LOOKAHEAD_2026-10-23`, `D43_STEP3_N2_DESIGN`,
`V5_PART_B_CLASSIFICATION` and the B1/B3/B8 listings), and the reference docs
it superseded: `RC_OWNERSHIP_IMPLEMENTATION`, `REF_REFERENCE_SEMANTICS`,
`ARC_TYPE` (folded into `VALUES_AND_OWNERSHIP`) and the first
`MEMORY_SAFETY`.

`KEBAB_CASE_NAMES` (done: the last snake_case std module was renamed in
v0.2.82) and the v0.2.51 release handover `V0251_RELEASE_HANDOVER` were
archived with it.

The 2026-12-16 backlog audit moved three finished plans to `reference/`
(`ERRORS_AS_VALUES`, `REMOVE_MACROS`, `SPEC_AND_PROOF`) and archived
`MACRO_AND_ISO_REMOVAL` and `MACRO_POLICY` (both superseded by
`REMOVE_MACROS`, its RM-5) and `AGENT_ONLY_A1_RESULTS` (stage A1's results).

`ERROR_ENUM_EVAL` (2026-12-28) is the result of COMPOSABLE_EFFECTS' eval of how
models combine failures. `PROVED_ARM_PILOT` (2026-12-31) is the result of
PROVED_BY_DEFAULT's pilot (PD6): whether a model can write what the prover accepts.

`AGENT_LOOP_NEXT` was folded into `BEND_LAWS_AND_AGENT_LOOP_LESSONS`, and the
backlog copy of `ASYNC_ITERATION_STREAM` was deleted in favour of the
`reference/` copy.

`POST_VBD_PLAN`, the order of work from v0.2.80, was archived on 2026-12-25.
[`ROADMAP.md`](ROADMAP.md) has the schedule and
[`SERIES_0_3`](backlog/SERIES_0_3.md) the items after v0.3.0.

The 2026-12-22 backlog cleanup moved four landed designs to `reference/`
(`GENERIC_CONTRACT_MODEL`, `GENERATORS`, `COROUTINES`, `ALLOCATION_FREE_ASYNC`;
each banner names what is still open) and archived six catalogues whose text
had fallen behind the tree: `RUST_ADOPTION_CANDIDATES`,
`ZIG_ADOPTION_CANDIDATES`, `JAI_ADOPTION_CANDIDATES`,
`GOOSE_ADOPTION_CANDIDATES`, `SICP_IN_YO` and `RUST_REFERENCE_PATTERNS`. Their
open candidates are one table,
[`LANGUAGE_FEATURE_CANDIDATES`](backlog/LANGUAGE_FEATURE_CANDIDATES.md) §9.

With the 0.3.x plan ([`VERDICTS-128`](verdicts/VERDICTS-128-the-0-3-x-series.md)) six
verification studies were archived the same day, their solver programme
having no premise since [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md):
`ADA_SPARK_LESSONS`, `FSTAR_ADOPTION_CANDIDATES`, `LEAN_ADOPTION_CANDIDATES`,
`K_FRAMEWORK_ENGINEERING_LESSONS`, `LOGIC_PROGRAMMING_ADOPTION_CANDIDATES` and
`BEND_LAWS_AND_AGENT_LOOP_LESSONS`. Their open items are the last section of
[`FORMAL_VERIFICATION`](backlog/FORMAL_VERIFICATION.md) and §10 of
[`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md).

## Conventions

- When a plan completes, is refuted or is superseded, add a closing banner at
  the top (the outcome, plus the commit or run that proved it), then `git mv`
  it into `archive/` — or into `reference/` if it is a landed design that
  stays authoritative — and update every living reference
  (`grep -rn "plans/<NAME>.md"`). Records (`issues/**`, `plans/archive/**`,
  `plans/verdicts/**`) keep the path they were written with;
  [`OLD_NAMES.md`](OLD_NAMES.md) maps it. Add or remove its line here.
- A doc that is written but not started goes to `backlog/`; move it to the
  root when work starts.
- Numbers inside archived docs are frozen at their writing dates. Do not
  update them; the banner is the authoritative summary.
