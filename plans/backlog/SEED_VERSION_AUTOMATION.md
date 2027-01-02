# SEED_VERSION: consistency guard + release-time auto-bump PR

**Status:** LIVING LEDGER. The automation (the consistency guard and the release-time seed bump) landed in #200
(2026-08-22). Below it, each section is one step that waits for a seed: Generation A is in the tree, and Generation B
runs once `SEED_VERSION` carries it.

**A section is deleted in the PR that lands its Generation B** (`git log -p` on this file keeps it). On 2026-12-23
every section was checked against the tree with seed v0.2.91: the closed ones went, and what is below is open.

## Problem

`SEED_VERSION` (the previous-release bootstrap root) is hand-duplicated in
FOUR workflows — `test.yml`, `release.yml`, `fixpoint-arm64.yml`, `ubsan.yml` (added 2026-09-28) — each
with a copy of the same justification comment. Divergence would silently
split the trust chain (PRs validated against one seed, release artifacts
built from another). Bumping is manual and lags: v0.2.14 is published but
the seed still says v0.2.13.

(Third question from the same discussion — "deploy Pages only after
artifacts attach" — is ALREADY implemented: `deploy-site` needs
`publish-release`, which needs every artifact job; see the deliberate
comment at release.yml:1166.)

## Plan

1. **Consistency guard** (a STEP in an existing early `test.yml` job, not
   a new job — the branch-protection required-checks list is manual and a
   new job would need a hand-edit there): grep the three workflows'
   `SEED_VERSION:` lines, fail on mismatch. Consolidate the 15-line
   justification comment into one file (test.yml), point the others at it.
2. **Release-time direct bump push** (maintainer decision 2026-08-21,
   revising the earlier bot-PR draft): `publish-release` ends by pushing a
   commit to `develop` with `RELEASE_PAT` that bumps `SEED_VERSION` to the
   just-published tag in all three files — the same mechanism and trust
   level as the existing `chore: bump version ... [skip ci]` pushes.
   Rationale: the bump runs only after the ENTIRE release pipeline
   succeeded (every artifact job green), so the marginal protection of a
   human-merged PR was small, and the bot-PR flow adds PAT/trigger
   friction. Two safeguards: the bump commit must NOT carry `[skip ci]`
   (the push immediately exercises the new seed on develop; a bad seed is
   a visible red + a one-line revert), and it pushes only from
   `publish-release`'s success path. Rejected alternatives: a bot PR
   (friction without much added safety — the v0.2.9 memory-cliff class
   would pass a PR gate anyway); an Actions repo variable (seed changes
   would bypass review entirely).
3. **First payload**: the bump v0.2.13 → v0.2.14 rides this branch if
   v0.2.14's bundle matrix checks out.

## Choreography note

The seed bump commit is the natural scheduling point for the
generation-gated follow-ups recorded elsewhere: deleting the prelude `if`
macro + its export, std self-declaring `pragma(Pragma.AllowMacroDef)` and
dropping the std exemption (`plans/archive/MACRO_POLICY.md`), and allowing
paren-less prefix calls inside `src/`/`std/`
(`plans/reference/PREFIX_OPERATOR_OPERAND_RULE.md`) — each unlocks only once a
release CONTAINING those features becomes the seed, i.e. typically the
bump after next.

**All three DONE.** The prelude `if` macro and its export were deleted in
#374 (2026-08). Paren-less prefix calls in `src/`/`std/` have been allowed
since v0.2.21 became the seed (`PREFIX_OPERATOR_OPERAND_RULE.md`, "Seed
constraint: LIFTED 2026-09-02"). The `AllowMacroDef` std exemption was
deleted 2026-10-20 on the v0.2.66 seed: `std/prelude.yo` and
`std/collections/array_list.yo`, `hash_map.yo` and `hash_set.yo` now declare
`pragma(Pragma.AllowMacroDef);` like `std/async/stream.yo` and
`std/encoding/json.yo`, and `is_macro_def_capable_file` has no std branch. `yo build --std-path ./std`
with the installed v0.2.66 seed (`yo 0.2.66`) builds the tree (rc=0, 417.8 s,
max RSS 4.0 GB, Mac Mini M4), and `yo check ./std` with the result passes.

**Added 2026-08-25, DONE 2026-08-28** (collapsed once v0.2.18 became the seed;
verified by compiling a probe AND building the whole tree with the real v0.2.18
bundle, both rc=0, and `tests/time/sleep.test.yo` 4/4): collapse
`std/time/sleep.yo`'s `sleep_blocking` to its
natural one-expression body,
`__yo_ms_sleep(usize(duration.as_millis()))`. It is written as a two-statement
body only because the seed predates the codegen fix in
`issues/fixed/inline-builtin-alias-drops-body-arguments.md` and miscompiles the
one-expression form. Unlike the three above, this one fails LOUDLY if attempted
early — the seed's output makes clang report `invalid operands to binary
expression ('__yo_t1035' (aka Duration) and 'int')` — so it is safe to just try
it at each bump. Only `std/` and `src/` are gated; `tests/` are compiled by the
stage-1 built from the tree, which already carries the fix.

## Status addendum (2026-08-22)

Landed in #200; guard live in test.yml's `changes` job. The auto-bump's
FIRST live firing (v0.2.15 release) was rejected — GH013: `RELEASE_PAT`
lacked the fine-grained "Workflows: read and write" permission, which any
push touching `.github/workflows/` requires — and, because the bump ran as
a tail step of `publish-release`, the failure also skipped `deploy-site`.
Full record: `issues/fixed/release-seed-bump-needs-workflow-scope-pat.md`.
Hardening (branch `ci/release-tail-hardening`): bump moved to its own
`seed-bump` job, Publish made rerun-idempotent, manual `deploy-site.yml`
lever added, v0.2.14→v0.2.15 pins bumped manually via PR. Remaining USER
ACTION: add the Workflows permission to `RELEASE_PAT`.

## Follow-up (2026-12-20): the std cell accessors call `get()` on the cell value (U0 parked, waits for a repair)

`Cell._ptr`, `RefCell._slot_ptr`, `Mutex`/`RwLock` `_value_ptr` and async `Mutex._value_ptr` can spell
`self._slot.get()` / `self._state.*._value.get()` / `self._value.*.get()` instead of
`UnsafeCell(T).raw_get(addr_of(...))`, so a cell access evaluates no `UnsafeCell(` comptime call, and each `ensures` is
`r == self._slot.get()`. The seed takes it since v0.2.92, and `check ./std` passes.

**Tried and reverted on 2026-12-31** (batch 2 of v0.2.98): `tests/sync/refcell.test.yo` then gives C that names a type
nobody declares (`issues/fixed/2026-12-31-a-method-that-returns-a-pointer-from-a-cells-get-names-an-undeclared-c-type.md`),
with every printer and with v0.2.97. The fix is in v0.2.99. **Once `SEED_VERSION` carries it:** respell the five
accessors, and drop the three `_value_ptr` lines of `std/spec-baseline.tsv`; `raw_get` stays in the prelude.

## Seed-gated follow-up (2026-12-30): `proved_checks` in the configs of `std/build.yo` (PROOF_KERNEL KE)

**Generation A (v0.2.98):** the artifact builtins take a last argument `"keep"` or `"erase"`
(`_build_erases_proved_checks`, `src/evaluator/builtins/build.yo`), and `std/build.yo` passes none. A build file that
wants `"erase"` calls the builtin directly (the cli case `build-erases-proved-checks`).

**The library builtins (v0.2.99):** those of v0.2.98 count at most four arguments and refuse the fifth, which is this one
(`issues/fixed/2026-12-31-a-library-of-a-build-file-cannot-be-told-to-erase-its-proved-checks.md`).

**Generation B (parked, v0.2.100; the setting itself is public):** `Executable`, `StaticLibrary` and `SharedLibrary` in
`std/build.yo` get `(proved_checks : ProvedChecks) ?= .Keep` (`Keep`, `Erase`) and pass it, and
`docs/{en-US,zh-CN}/BUILD_SYSTEM.md` name it. All three get it together, once `SEED_VERSION` is v0.2.99: the builtins of
v0.2.98 refuse it for the two libraries, the seed evaluates `std/build.yo`, and one refused call fails the whole module.

## Seed-gated follow-up (2027-01-01): the C libraries of `std/build.yo` get builtins of their own (VERDICTS-142 A1)

`build.c_library`, `build.framework` and `build.target`/`platform_of` go through older builtins with more arguments, and
three `comptime_assert`s in `std/build.yo` tell a `yo` that does not know them what to do. **Generation A, once
`SEED_VERSION` carries the release that has them:** `__yo_build_c_library`, `__yo_build_framework` and
`__yo_build_platform_of` in `src/evaluator/builtins/build.yo`, beside the long forms. **Generation B, a seed later:** the
wrappers call those, and the long forms and the asserts go.

## Seed-gated follow-up (2027-01-02): an allocator's `impl` is written inside `unsafe(...)` (v0.3.1)

**Generation A (v0.2.100):** the compiler accepts `unsafe(impl(T, AllocOps(...)))` and `unsafe(impl(T, GlobalAlloc(...)))`;
v0.2.99 refuses the wrap with E1002. **Generation B, once `SEED_VERSION` is v0.2.100:** the wrap is required in every
module, and std, `src/image-heap.yo`, the tests, the manuals and the embedded programs write it. The files are listed in
`issues/2027-01-02-an-allocator-written-without-unsafe-can-hand-out-any-memory.md`.

## Seed-gated follow-up (2026-12-31): the heap reports' label is a `cond` value (v0.2.99)

`std/heap/debug.yo` and `std/heap/tlsf.yo` write the label of their report line into a local buffer with `snprintf`.
**Once `SEED_VERSION` is v0.2.99 or later:** `(label : *char) = cond(at_exit => "live at exit", true => "live");`
(issues/fixed/2026-12-31-a-branch-over-string-literals-under-a-char-pointer-annotation-emits-c-that-does-not-compile.md).

## Seed-gated follow-up (2026-12-23): `match(&xs(i).f, …)` reads the element directly again

The v0.2.92 seed takes `match(&xs(i).f, …)` in place only for a type with exactly one `index` method. `ArrayList` and
`[T]` have three since a range of them is a view, so eleven reads in `src/` bind `x := xs.index(i)` first. The
compiler in the tree picks the method by the argument, and user code needs no binding.

**Once `SEED_VERSION` is v0.2.93 or later:** write them as `match(&xs(i).f, …)` where that reads better. New code in
`src/` and `std/` needs the binding until then.

## Seed-gated follow-up (2026-11-06): the `with` fillers go back to closure literals

The v0.2.75 seed spilled a capture-free closure literal at a generic `&mut Impl(FnMut(...))` slot (`RefCell.with`'s
`R`) into a `void*` temp
(`issues/fixed/2026-11-06-a-closure-literal-at-a-generic-fnmut-ref-slot-spills-void.md`). Until a seed carried the
fix, the compiler's own reads at those slots named a function instead: `cell_*` in `std/sync/refcell.yo`, `_ch_*` in
`std/async/channel.yo`, and the file-local `_c_*` and `_vh_*` helpers in `src/`. `git grep -n "(seed window)"` lists the
blocks.

**The seed gate is open** (every seed since v0.2.76 carries the fix). **Deferred (coordinator, 2026-12-22):** the
inlining edits the evaluator files the v0.2.92 lanes are changing, so it starts once those lanes are merged.

## Seed-gated follow-up (2026-09-12): `__yo_build_doc`'s dead `include_deps` slot (B13)

`DocConfig.include_deps` is gone from `std/build.yo`, but the call still passes a literal `false` in argument slot 5,
because the builtin requires ten arguments (`__yo_build_doc expects 10 arguments`, `evaluate_yo_build_functions`).

**Generation A (not built):** the builtin accepts nine arguments beside ten. **Generation B (once `SEED_VERSION`
carries it):** `std/build.yo` drops the literal and the builtin takes exactly nine. Failure mode if early: LOUD
(`build.doc` reports too few arguments while the seed evaluates the build file).

## Open follow-up (2026-12-31): a structural pattern still looks through `Box(T)` implicitly

`src/evaluator/exprs/pattern-compile.yo` compiles a structural pattern at a unique `Box(T)` position against `T`.
`Box(p)` spells that (decision 31), and every seed since it carries the spelling. **The gate is open**: sweep
`src/`, `std/` and `tests/` to `Box(p)`, then reject the implicit form (a breaking change).

## Open follow-up (2026-12-31): `src/` is exempt from the rule for `mut` below module level

`is_global_mut_rule_exempt` (`src/evaluator/memory-safety.yo`, decision 47 step 2) still leaves the trees that the
seed builds out. **The gate is open** (since the v0.2.72 seed): mark every written binding of `src/` `mut` and delete
the exemption.

## Open follow-up (2026-12-31): `black_box` takes scalars only

Both faults that kept `std/testing/bench`'s `black_box` from passing an aggregate by address are fixed
(issues/fixed/address-of-a-parameter-in-a-generic-fn-emits-a-placeholder.md,
issues/fixed/rc-value-copied-address-taken-and-returned-is-double-dropped.md). **The gate is open**: widening it is a
change of its own, with its sanitizer tests.

## Open follow-up (2026-12-31): `sm_lowering_restore_scope` copies the logs back

`src/codegen/functions/context.yo` clones the three logs out of the consumed `Option(SmLoweringScope)`, written when a
binding of it was a borrow under the seed. Move them once the file is next edited, unless the deletion of the tree
emitter takes it first.
