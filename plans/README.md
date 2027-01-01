# plans/ — design and planning documents

One markdown file per feature design, migration plan or campaign. New design
and plan documents go here (see `AGENTS.md`). Every doc states its status in
its first lines, so this index does not repeat status or history — open the
doc.

## Layout

| Location     | Meaning                                                                                       |
| ------------ | --------------------------------------------------------------------------------------------- |
| `./*.md`     | The roadmap, this index, the old names, and the plan of the CI battery.                       |
| `reference/` | **Landed designs and decisions**: shipped, still true, authoritative.                         |
| `backlog/`   | **Backlog**: not finished: being built, parked, or not started.                               |
| `archive/`   | **Closed**: finished campaigns, rejected proposals, superseded handovers, each with a banner. |
| `handover/`  | **Handovers**: what the next agent on a paused campaign needs beside its plan; each names the plan.           |
| `verdicts/`  | **Rulings**: the binding design verdicts `VERDICTS-<n>`, published as written; each file's H1 is its index. The fact-base paths they cite under `~/Workspace/Yo-wt/` are not in the repo. |

The binding decisions are rows of [`DECISIONS.tsv`](DECISIONS.tsv). A proposal (a plan or an `issues/questions/` doc) first runs `scripts/decisions-for.sh <subject>…` on its subjects, and names the rows it would change in a `Touches: <id>, <id>` line, which `scripts/check-decisions.sh` checks.

A plan or verdict written before 2026-12-25 may say "the 0.3 freeze", "before the freeze" or "after the freeze". There is no freeze, at any release ([`DECISIONS.tsv`](DECISIONS.tsv), `AGENTS.never-freeze`): read such a slot as the order the work was planned in.

## In the root

What is worked on, and in which order, is in [`ROADMAP.md`](ROADMAP.md); the plans it names are in `backlog/`.

- [`ROADMAP.md`](ROADMAP.md) — the language and product roadmap, one line per
  item. [`backlog/SERIES_0_3.md`](backlog/SERIES_0_3.md) lists the items of each
  release and theme after v0.3.0.
- [`OLD_NAMES.md`](OLD_NAMES.md) — names that records use and the tree no longer has, with what each is today.
- [`CI_ONE_HOUR.md`](CI_ONE_HOUR.md) — the battery's critical path, how it was
  split into `test.yml` and `native.yml` with a compiler build cache, and the
  decisions that remain.

## Reference (`reference/`)

| Area                   | Docs                                                                                                                                                                                                                                                                                                           |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Language policy        | [`DEPENDENT_TYPES_POSITION`](reference/DEPENDENT_TYPES_POSITION.md), [`FUNCTION_OVERLOADING_POLICY`](reference/FUNCTION_OVERLOADING_POLICY.md), [`OPERATOR_SET_AND_PRECEDENCE`](reference/OPERATOR_SET_AND_PRECEDENCE.md), [`PREFIX_OPERATOR_OPERAND_RULE`](reference/PREFIX_OPERATOR_OPERAND_RULE.md), [`LAZY_TOPLEVEL_BINDINGS`](reference/LAZY_TOPLEVEL_BINDINGS.md), [`MEMBER_VISIBILITY`](reference/MEMBER_VISIBILITY.md), [`REMOVE_OPEN_BUILTIN`](reference/REMOVE_OPEN_BUILTIN.md), [`MATCH_PATTERN_MATCHING`](reference/MATCH_PATTERN_MATCHING.md), [`BRACE_BLOCKS`](reference/BRACE_BLOCKS.md), [`SOURCE_TEXT`](reference/SOURCE_TEXT.md), [`REMOVE_MACROS`](reference/REMOVE_MACROS.md), [`ERRORS_AS_VALUES`](reference/ERRORS_AS_VALUES.md), [`GENERATORS`](reference/GENERATORS.md), [`COROUTINES`](reference/COROUTINES.md), [`PARALLELISM_RULES`](reference/PARALLELISM_RULES.md) |
| Types and traits       | [`ASSOCIATED_TYPES`](reference/ASSOCIATED_TYPES.md), [`HIGHER_KINDED_TYPES`](reference/HIGHER_KINDED_TYPES.md), [`GADTS`](reference/GADTS.md), [`DERIVE_TRAITS`](reference/DERIVE_TRAITS.md), [`INDEX_TRAIT`](reference/INDEX_TRAIT.md), [`COMPTIME_INDEX`](reference/COMPTIME_INDEX.md), [`TYPE_REFLECTION`](reference/TYPE_REFLECTION.md), [`TYPE_IDENTITY`](reference/TYPE_IDENTITY.md), [`ERROR_TRAIT_AND_TYPEID`](reference/ERROR_TRAIT_AND_TYPEID.md), [`FUNCTOR_APPLICATIVE_MONAD`](reference/FUNCTOR_APPLICATIVE_MONAD.md), [`GENERIC_CONTRACT_MODEL`](reference/GENERIC_CONTRACT_MODEL.md), [`TRAIT_COHERENCE`](reference/TRAIT_COHERENCE.md) |
| Memory and ownership   | [`VALUES_AND_OWNERSHIP`](reference/VALUES_AND_OWNERSHIP.md), [`MEMORY_SAFETY`](reference/MEMORY_SAFETY.md), [`THREAD_LOCAL_STORAGE`](reference/THREAD_LOCAL_STORAGE.md), [`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE`](reference/THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md), [`FIXED_REGION_ALLOCATOR`](reference/FIXED_REGION_ALLOCATOR.md), [`EXPLICIT_ALLOCATORS`](reference/EXPLICIT_ALLOCATORS.md), [`ALLOCATOR_PLACEMENT`](reference/ALLOCATOR_PLACEMENT.md), [`WINDOWS_ALLOCATOR_DECISION`](reference/WINDOWS_ALLOCATOR_DECISION.md) |
| std                    | [`STRING_DESIGN`](reference/STRING_DESIGN.md), [`IO_INTERFACE_AND_STD_RUNTIME`](reference/IO_INTERFACE_AND_STD_RUNTIME.md), [`HASHER_REDESIGN`](reference/HASHER_REDESIGN.md), [`REGEX_ENGINE`](reference/REGEX_ENGINE.md), [`ASYNC_ITERATION_STREAM`](reference/ASYNC_ITERATION_STREAM.md), [`ALLOCATION_FREE_ASYNC`](reference/ALLOCATION_FREE_ASYNC.md) |
| Verification           | [`SPEC_AND_PROOF`](reference/SPEC_AND_PROOF.md), [`VERIFICATION_COVERAGE`](reference/VERIFICATION_COVERAGE.md) (what can be proved, what cannot, and why) |
| Licences | [`THIRD_PARTY_LICENCES`](reference/THIRD_PARTY_LICENCES.md) (work by others in the tree and the downloads, and how each licence is met) |
| Compiler               | [`ERROR_DIAGNOSTICS_OVERHAUL`](reference/ERROR_DIAGNOSTICS_OVERHAUL.md), [`INCREMENTAL_COMPILATION`](reference/INCREMENTAL_COMPILATION.md), [`INCREMENTAL_COMPILATION_ZIG_LESSONS`](reference/INCREMENTAL_COMPILATION_ZIG_LESSONS.md), [`CHUNKED_C_EMISSION`](reference/CHUNKED_C_EMISSION.md), [`LINE_DIRECTIVES`](reference/LINE_DIRECTIVES.md), [`ASYNC_AWAIT_SITE_FUSION`](reference/ASYNC_AWAIT_SITE_FUSION.md), [`CIRCULAR_DEPENDENCIES`](reference/CIRCULAR_DEPENDENCIES.md), [`C_INCLUDE_EXTERN_MODULE_VALUE`](reference/C_INCLUDE_EXTERN_MODULE_VALUE.md), [`WASM_SUPPORT`](reference/WASM_SUPPORT.md), [`MATCHING_LOGIC_RESEARCH`](reference/MATCHING_LOGIC_RESEARCH.md) |
| Build and distribution | [`BUILD_SYSTEM`](reference/BUILD_SYSTEM.md), [`STEP_API_AND_GLOBAL_CACHE`](reference/STEP_API_AND_GLOBAL_CACHE.md), [`DEPENDENCY_MANAGEMENT`](reference/DEPENDENCY_MANAGEMENT.md), [`VERSION_MANAGEMENT`](reference/VERSION_MANAGEMENT.md), [`TARGET_TRIPLES`](reference/TARGET_TRIPLES.md), [`RELEASE_ASSET_TRIPLES`](reference/RELEASE_ASSET_TRIPLES.md), [`PORTABLE_C_DISTRIBUTION`](reference/PORTABLE_C_DISTRIBUTION.md), [`DROP_LIBURING`](reference/DROP_LIBURING.md), [`LINUX_ASYNC_IO_PERFORMANCE`](reference/LINUX_ASYNC_IO_PERFORMANCE.md), [`MACOS_ASYNC_IO_PERFORMANCE`](reference/MACOS_ASYNC_IO_PERFORMANCE.md) |
| Tooling                | [`YO_CONTEXT`](reference/YO_CONTEXT.md), [`AGENT_KNOWLEDGE_CONSOLIDATION`](reference/AGENT_KNOWLEDGE_CONSOLIDATION.md), [`INIT_AGENT_SCAFFOLD`](reference/INIT_AGENT_SCAFFOLD.md), [`DOCUMENTATION_GENERATION`](reference/DOCUMENTATION_GENERATION.md), [`DOC_TAGS_AND_IDE`](reference/DOC_TAGS_AND_IDE.md), [`FMT_CALLEE_PREFIX_CANONICALIZATION`](reference/FMT_CALLEE_PREFIX_CANONICALIZATION.md) |

## Backlog and archive

`backlog/` holds the plans that are not finished: being built, parked or not
started. Each doc's first lines carry a dated status. A note that starts with
"Trued <date>" was checked against the tree of that day, and says which sentences
below it are no longer true. The order of work is
[`ROADMAP.md`](ROADMAP.md) and [`SERIES_0_3`](backlog/SERIES_0_3.md). The lanes
below only group the backlog by subject; they order nothing:

| Lane | Docs |
| --- | --- |
| A. Soundness and language | [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md), [`COMPTIME_METAPROGRAMMING_AUDIT`](backlog/COMPTIME_METAPROGRAMMING_AUDIT.md), [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md), [`LOWERED_IR`](backlog/LOWERED_IR.md) (built: every body is lowered, and C and LLVM IR are printed from it), [`LOAN_FACTS_PASS`](backlog/LOAN_FACTS_PASS.md) (built: the borrow checker), [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md), [`OWNERSHIP_BORROWING_ORIGINS_AUDIT`](backlog/OWNERSHIP_BORROWING_ORIGINS_AUDIT.md), [`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md), [`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md), [`COMPOSABLE_EFFECTS`](backlog/COMPOSABLE_EFFECTS.md), [`COALESCING_OPERATOR`](backlog/COALESCING_OPERATOR.md) (PAUSED 2026-12-24 by the maintainer: `a ?? b` on an `Option`) |
| B. Runtime and platform | [`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md), [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md), [`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md) (ruled 2027-01-01, VERDICTS-141: Linux without a C library is a target asked for by its triple, never the default; its phases are in FREESTANDING §8), [`FREESTANDING`](backlog/FREESTANDING.md) (decided 2027-01-01, VERDICTS-140: one floor for every target with no operating system, `wasm32-unknown-unknown` first), [`DIRECT_WASM_BACKEND`](backlog/DIRECT_WASM_BACKEND.md) (ruled 2027-01-01, VERDICTS-140: WebAssembly without Emscripten, phases in its §9), [`BUNDLED_TOOLCHAIN`](backlog/BUNDLED_TOOLCHAIN.md) (VERDICTS-138: Yo's own clang and lld with the C library of every target, staged by host), [`LLVM_BACKEND`](backlog/LLVM_BACKEND.md) (VERDICTS-137: the default on Linux, macOS and Windows, with the C backend kept) |
| C. Performance | [`COMPILE_TIME`](backlog/COMPILE_TIME.md) (the goal of 2026-12-27, faster and smaller than Rust; it orders the docs after it), [`INSTANCES_BY_SUBSTITUTION`](backlog/INSTANCES_BY_SUBSTITUTION.md) (measured, not adopted), [`EVALUATOR_PERFORMANCE`](backlog/EVALUATOR_PERFORMANCE.md) (adopted 2026-12-17; EP14 in v0.2.91), [`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md), [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md), [`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md), [`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md) |
| D. Docs and the agent loop | [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) (adopted 2026-12-09; A1 from v0.2.87), [`UNUSED_CODE_WARNINGS`](backlog/UNUSED_CODE_WARNINGS.md) (adopted 2026-12-30) |
| E. Verification | [`SAFE_MODE`](backlog/SAFE_MODE.md), [`SAFE_MODE_5B_VERIFIED_GUARD_ELISION`](backlog/SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md), [`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md), [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md), [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md), [`KERNEL_LEAN_CORE_TRIAL`](backlog/KERNEL_LEAN_CORE_TRIAL.md) (measured 2026-12-30), [`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md), [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md), [`PROVEN_CORE`](backlog/PROVEN_CORE.md), [`FORMAL_VERIFICATION`](backlog/FORMAL_VERIFICATION.md) |
| F. std and reach | [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md), [`ASYNC_DEADLINE_COMBINATOR`](backlog/ASYNC_DEADLINE_COMBINATOR.md), [`RAW_AND_FENCED_STRING_LITERALS`](backlog/RAW_AND_FENCED_STRING_LITERALS.md), [`MODULE_PREFIX_STUTTER_REMAINDER`](backlog/MODULE_PREFIX_STUTTER_REMAINDER.md), [`LANGUAGE_FEATURE_CANDIDATES`](backlog/LANGUAGE_FEATURE_CANDIDATES.md), [`PACKAGE_MANAGER_DISTRIBUTION`](backlog/PACKAGE_MANAGER_DISTRIBUTION.md), [`PACKAGE_SOURCES_AND_MIRRORS`](backlog/PACKAGE_SOURCES_AND_MIRRORS.md), [`SEED_VERSION_AUTOMATION`](backlog/SEED_VERSION_AUTOMATION.md), [`GITHUB_LINGUIST_SUPPORT`](backlog/GITHUB_LINGUIST_SUPPORT.md), [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md) |
| User derivation (after [`REMOVE_MACROS`](reference/REMOVE_MACROS.md)) | [`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) (RF-J open); [`RF2_USER_DERIVE`](backlog/RF2_USER_DERIVE.md) is a parked design record, not scheduled |
| Candidate catalogues (pull-only: an item enters a release when a release needs it) | [`KOTLIN_ADOPTION_CANDIDATES`](backlog/KOTLIN_ADOPTION_CANDIDATES.md), [`EFFECT_TS_ADOPTION_CANDIDATES`](backlog/EFFECT_TS_ADOPTION_CANDIDATES.md), [`AENEAS_VERUS_ADOPTION_CANDIDATES`](backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md), [`ANNEAL_ADOPTION_CANDIDATES`](backlog/ANNEAL_ADOPTION_CANDIDATES.md), [`DAFNY_ADOPTION_CANDIDATES`](backlog/DAFNY_ADOPTION_CANDIDATES.md), [`WHILEY_WHY3_ADOPTION_CANDIDATES`](backlog/WHILEY_WHY3_ADOPTION_CANDIDATES.md), [`HYLO_ADOPTION_CANDIDATES`](backlog/HYLO_ADOPTION_CANDIDATES.md), [`ROC_ADOPTION_CANDIDATES`](backlog/ROC_ADOPTION_CANDIDATES.md), [`AUSTRAL_ADOPTION_CANDIDATES`](backlog/AUSTRAL_ADOPTION_CANDIDATES.md), [`MOJO_ADOPTION_CANDIDATES`](backlog/MOJO_ADOPTION_CANDIDATES.md), [`UNISON_ADOPTION_CANDIDATES`](backlog/UNISON_ADOPTION_CANDIDATES.md), [`SILK_ADOPTION_CANDIDATES`](backlog/SILK_ADOPTION_CANDIDATES.md), [`RATTLE_ADOPTION_CANDIDATES`](backlog/RATTLE_ADOPTION_CANDIDATES.md), [`BLOOD_ADOPTION_CANDIDATES`](backlog/BLOOD_ADOPTION_CANDIDATES.md) |

`archive/` holds closed records: landed campaigns, refuted or superseded
proposals, and finished audits. Each has a banner that says what became of it.
Its numbers are frozen at their writing dates. Where the live part of some went:

| Archived | Live part |
| --- | --- |
| `VALUES_BY_DEFAULT` and its handovers, `RC_OWNERSHIP_IMPLEMENTATION`, `REF_REFERENCE_SEMANTICS`, `ARC_TYPE` | decisions 1–50 and A1–A6 in [`VALUES_AND_OWNERSHIP`](reference/VALUES_AND_OWNERSHIP.md) |
| `MACRO_AND_ISO_REMOVAL`, `MACRO_POLICY` | [`REMOVE_MACROS`](reference/REMOVE_MACROS.md) |
| `THEOREM_PROVING_DIRECTION`, `THEOREM_PROVING_NEXT` | [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) §9 |
| `SELF_VERIFICATION` (the Z3 path) | [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md) |
| `RUST_`, `ZIG_`, `JAI_` and `GOOSE_ADOPTION_CANDIDATES`, `SICP_IN_YO`, `RUST_REFERENCE_PATTERNS` | [`LANGUAGE_FEATURE_CANDIDATES`](backlog/LANGUAGE_FEATURE_CANDIDATES.md) §9 |
| `ADA_SPARK_LESSONS`, `K_FRAMEWORK_ENGINEERING_LESSONS`, `BEND_LAWS_AND_AGENT_LOOP_LESSONS`, `FSTAR_`, `LEAN_` and `LOGIC_PROGRAMMING_ADOPTION_CANDIDATES` | the last section of [`FORMAL_VERIFICATION`](backlog/FORMAL_VERIFICATION.md), §10 of [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) |
| `POST_VBD_PLAN` | [`ROADMAP.md`](ROADMAP.md), [`SERIES_0_3`](backlog/SERIES_0_3.md) |
| `ERROR_ENUM_EVAL`, `PROVED_ARM_PILOT` | results of evals, for [`COMPOSABLE_EFFECTS`](backlog/COMPOSABLE_EFFECTS.md) and [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) |

## Conventions

- When a plan completes, is refuted or is superseded, add a closing banner at
  the top (the outcome, plus the commit or run that proved it), then `git mv`
  it into `archive/` — or into `reference/` if it is a landed design that
  stays authoritative — and update every living reference
  (`grep -rn "plans/<NAME>.md"`). Records (`issues/**`, `plans/archive/**`,
  `plans/verdicts/**`) keep the path they were written with;
  [`OLD_NAMES.md`](OLD_NAMES.md) maps it. Add or remove its line here.
- A new plan goes to `backlog/` and stays there until it is finished.
- Numbers inside archived docs are frozen at their writing dates. Do not
  update them; the banner is the authoritative summary.
