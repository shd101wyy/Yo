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

## Seed-gated follow-up (2026-12-21): `src/` and `std/` may spell a `comptime_int` wider than 64 bits (VERDICTS-126)

**Generation A (branch `v0292/comptime-int`):** a `comptime_int` is exact at any size on
`BigNat`, so a literal above `u64.MAX` and a fold outside -9223372036854775808..=18446744073709551615 are values.
Stage 1 is built by the seed, which refuses both with E0952, so `src/` and `std/` spell no literal above
`u64.MAX` and rely on no fold outside that window. The seed's `check ./src` and `check ./std` (Tier 1) catch a
slip. The prelude's `<<`, `>>`, `&`, `|`, `^` and `~` on untyped constants (branch `v0292/comptime-bitwise`) go
through the seed's own fold in a stage-1 build: v0.2.91's is exact inside that window and refuses a result outside
it (E0952) and a shift count of 64 or more (E1102), so the same rule covers them. Until then a docs-only PR that edits `docs/*/SYNTAX.md`'s 25-digit
example after a stage-1 cache eviction checks it with the seed and fails (`.github/workflows/test.yml`'s docs job);
rerun once develop's stage 1 is cached.

**Once `SEED_VERSION` carries v0.2.92 (or the release this lands in):** `src/` and `std/` may spell such literals
and folds. Nothing to rewrite; delete this entry.

## Seed-gated follow-up (2026-12-24): the words of `Io` and `Allocator` are spelled `_ctx` and `_vtable`

**Generation B of VERDICTS-112 (v0.2.94):** the two words are private to std, but std still spells them `ctx` and
`vtable`: the v0.2.93 seed builds stage 1 with the tree's std, and its codegen finds the fields by those labels
(`io_vtable_struct_of`, "the prelude's Io is not `{ ctx : ?*void, vtable : *IoVTable }`"). So the compiler of v0.2.94
knows the two types by name (`_is_handle_word`, `src/utils.yo`; the exemption in `_type_exposes_raw_pointer`,
`src/types/utils.yo`), and its codegen reads both spellings (`handle_word_label`, `src/codegen/utils/index.yo`).

**Once `SEED_VERSION` is v0.2.94 or later:** `std/prelude.yo` and `std/allocator.yo` rename the four fields to `_ctx`
and `_vtable` (their uses are in those two files; everyone else calls `raw_ctx()` and `raw_vtable()`), and the
compiler deletes `_is_handle_word`, `private_field_blocked` (its callers go back to `private_member_blocked`), the
by-name exemption and `handle_word_label`. No program changes.

## Seed-gated follow-up (2026-12-23): `build.TestSuite` gets a `timeout` field (SK10)

**Generation A (v0.2.93):** `__yo_build_test` reads an optional eighth argument, the suite's limit in seconds, and
`yo build` passes it to the suite's run as `yo test --timeout` (`0` = no limit; absent leaves the default of 60). A
build file that needs it calls the builtin directly (the cli case `build-test-suite-timeout`).

**Generation B (parked, once `SEED_VERSION` carries the builtin):** `std/build.yo`'s `TestSuite` gets
`(timeout : usize) ?= usize(60)`, `test` passes `config.timeout` as the eighth argument, and
`docs/{en-US,zh-CN}/TESTING.md` and `BUILD_SYSTEM.md` name the field.

## Seed-gated follow-up (2026-12-21): the artifact builtins drop the held `proved_checks` position (PROOF_KERNEL K-D7)

**Generation A (branch `v0292/k0`):** `proved_checks` and `--proved-checks` are deleted at PROOF_KERNEL K0. The
seed evaluates the tree's `std/build.yo`, and its `__yo_build_executable` still takes eight arguments and its
`__yo_build_static_library`/`__yo_build_shared_library` five, the last being `proved_checks`. So `std/build.yo`
passes the literal `"keep"` there, and the tree's builtins accept that position absent or `"keep"` and reject any
other value (`_build_check_kept_position`, `src/evaluator/builtins/build.yo`). A build that runs the seed still
fetches Z3 on a build with no solver, so the workflows' seed-run `yo build` steps keep `--offline`, and their comments
say why.

**Once `SEED_VERSION` carries K0 (v0.2.92 or later):** `std/build.yo` passes seven and four arguments, the builtins
take exactly that many, `_build_check_kept_position` is deleted, and the seed-run steps' `--offline` comments drop
the Z3 reason.

## Seed-gated follow-up (2026-12-22): `_clause_calls_in` states what it counts at a match

**Generation A (branch `v0292/k0`):** `_clause_calls_in` (`src/verifier/driver.yo`) keeps one `ensures`. Its second
clause, `!ast_expr_is_fn_call_of(e, name, Option(usize).None) || (r >= usize(1))`, is left out, because the v0.2.91
seed refuses it twice over: it resolves a clause's imported names in the caller's scope, and it binds a
`&(str, static)` parameter with its own origin
(`issues/fixed/2026-12-22-a-static-str-parameter-is-bound-with-its-own-origin-in-the-proving-pass.md`).

**Once `SEED_VERSION` carries `v0292/clause-scope` (v0.2.92 or later):** write the clause back.

## Seed-gated follow-up (2026-12-22): contract clauses in `src/` name imported constants

**Generation A (branch `v0292/clause-scope`):** a contract clause is evaluated in the scope that declares it
(issues/fixed/2026-12-22-a-contract-clause-naming-an-imported-constant-is-resolved-in-the-callers-scope.md).
The compiler's own source is checked and built by the seed. With Z3 in the solver cache, the v0.2.91 seed evaluates
a callee's clause in the caller's scope: with `BK_CONTINUE` in `expr_contains_own_continue`'s `ensures`
(`src/expr-traversal.yo`), both `yo check ./src` (21 files) and `yo build` stop with E0601 (`Expected: "str"`,
`Given: "unit"`).
The clause spells `"continue"` instead.

**Once `SEED_VERSION` carries the fix (v0.2.92 or later):** name `BK_CONTINUE` there and drop the comment that cites
this section.

## Seed-gated follow-up (2026-12-20): the std cell accessors call `get()` on the cell value (U0 parked)

**Generation A (parked, done in `v0291/cells-u0`):** `Cell._ptr`, `RefCell._slot_ptr`, `Mutex`/`RwLock`
`_value_ptr` and async `Mutex._value_ptr` spell `self._slot.*.get()` / `self._state.*._value.get()` /
`self._value.*.get()` instead of `UnsafeCell(T).raw_get(addr_of(...))`, so a cell access evaluates no
`UnsafeCell(` comptime call. It passes old-stage1 `check ./std` 207/207 and the 13 cell/sync/async test files.
The v0.2.90 seed rejects `UnsafeCell(T).get` with E0921 at `std/prelude.yo:10879` (seed `check ./std` 198/207).

**Once `SEED_VERSION` is v0.2.92 or later:** respell the five accessors and state each `ensures` as
`r == self._slot.*.get()`; `raw_get` stays in the prelude.

## Seed-gated follow-up (2026-12-25): eleven `has_index` lines in std say what the default says

The v0.2.93 seed resolves `self.has_index(&idx)`, the `requires` of `Index` and `IndexMut`, at another instance of the
trait when a type has several and leaves the member to its default
(`issues/fixed/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md`).
So the range impls of `Array(T, N)`, `[T]`, `str`, `ArrayList` and `String`, and `JsonValue` by key, write
`has_index : (…)(true)`. An `Index` impl that std adds to one of these types needs the line too: without it the seed
refuses the prelude (E0601).

**Once `SEED_VERSION` is v0.2.94 or later:** delete the lines that still say `true`.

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

## Seed-gated follow-up (2026-12-29): a local `yo build` of the compiler takes 512 C units by default

`build.yo` has `-Dunits=512` since v0.2.97 with `1` as the default, because `yo build` runs with the code of its builder: a
builder before v0.2.97 has no fallback to one C file, and fails at the link where clang has no linker that reads bitcode. In
the PR that raises `SEED_VERSION` to v0.2.97:

- `build.yo`: `default : "512"` in the option `units`, on the systems where it was measured to pay (COMPILE_TIME §7.3), and the
  comment above it.
- `-Dunits=1` where the released or the measured binary is built with `yo build`: the release workflow, and the fixpoint,
  memory-ratchet and performance jobs of CI.
- The build section of `AGENTS.md`: no `-Dunits=512` any more.

## Seed-gated follow-up (2026-12-25): one clause for each condition in `src/` and `std/` (v0.2.95)

Since #2739 a `requires`, `where` or `duck` states one thing and is repeated for the next (E0957). The v0.2.93 seed
refuses a second `requires` or `ensures` in one signature, so until `SEED_VERSION` is v0.2.94 or later, code that the
seed compiles (`src/`, `std/`, `build.yo`) writes several conditions as `requires(a && b)`, and may list them in one
`ensures(a, b)`. `yo fix --one-clause` writes the repeated form: do not run it on those trees before then.

**Generation B, once the seed is v0.2.94:** run `yo fix --one-clause` over `src/` and `std/`, split the joined
`requires(a && b)` by hand where the two conditions are separate facts (each failed check then names its own), and
end the lists still accepted in `ensures`, `invariant` and the `where` of a trait and a derive.

## Seed-gated follow-up (2026-12-29): a static binary's image of std (v0.2.98)

`yo __std-image` needs two tables that codegen writes into the compiler: its module variables and the padding of their
types (`g_module_variable_table`, `g_module_padding_table`). CI's musl leg (`build-linux-musl-static` in `test.yml`)
tests a compiler that the seed emitted, so until `SEED_VERSION` emits both, the step "Assert the static binary writes an
image of std and uses it" prints a notice and passes. The release itself is not gated on it: `release.yml` ships a
bundle without an image and says so in the job's summary and in the smoke tests.

**Once `SEED_VERSION` is v0.2.98 or later** the step fails when no image is written or used, without an edit. Then
delete its `an older one built it` branch, so that a compiler that loses a table fails too. Failure mode if forgotten:
SILENT (a notice in a green job).
