# SEED_VERSION: consistency guard + release-time auto-bump PR

> **Trued 2026-11-07 (plans audit after VBD):** Status: LIVING LEDGER (2026-11-07). The automation (consistency guard and release-time seed bump) landed in #200 (2026-08-22). This file now records seed-gated follow-ups: each section is Generation A (landed), then Generation B (runs once SEED_VERSION carries it). Sections whose Generation B landed move to an archive record. As of v0.2.75: json insert, box alignment and the twice-awaited consuming match are actionable; the FnMut slots are G1; the fused-await rename waits for v0.2.76.

**Status:** BACKLOG (agreed with maintainer 2026-08-21). Scheduled as the
follow-up branch after the closed-operator-set / prefix-operand-rule PR
lands.

**Audit 2026-10-20 (SEED_VERSION v0.2.66):** every entry below was checked
against the tree and the seed. Each one whose Generation A shipped in a
release up to v0.2.66 is either DONE (marked in its section, with the PR or
the branch) or says why it is not actionable. The only entries still open
are the decision 36 `Copy`-flip leftovers, which are tracked in
`plans/reference/VALUES_AND_OWNERSHIP.md`, and `__yo_build_doc`'s dead slot, whose
Generation A never landed.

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

## Seed-gated follow-up (2026-12-21): contract clauses go back to `&&`/`||` once the seed drops their temporaries once

**Generation A (landed, branch `v0291/fix-sc-drop`):** the code generator no longer drops a short-circuit
right operand's temporaries twice inside a block condition. A run-time `ensures`/`requires` is such a
condition (issues/fixed/2026-12-21-a-run-time-ensures-drops-the-temporaries-of-a-short-circuit-right-operand-twice.md).
The compiler's own contracts still run in a stage 1 that the seed emits, so a clause in `src/` or `std/` whose
`&&`/`||` right operand makes an owning temporary keeps its `cond` form until the seed carries the fix. Today
that is K1's `local_shared_borrow_of_holder` (`src/evaluator/utils.yo`) and the five clauses the H3 census
rewrote (the issue's "Census" section): `type_has_unresolved_impl` (`src/types/utils.yo`),
`_wall_reference_arg_roots` (`src/evaluator/calls/function.yo`), `while_code_args` (`src/expr.yo`),
`_chunk_lto_arg` and `_lc_clause_open` (`src/cli.yo`).

**Once `SEED_VERSION` carries the fix (v0.2.91 or later, if this lands in v0.2.91):** state each of those
clauses with `&&`/`||` again and drop the comment that cites the issue.

## Seed-gated follow-up (2026-12-21): `try_to_call_function_with_arguments` moves `ptype` again once the seed drops a keeping arm's value once

**Generation A (landed, branch `v0291/fix-arm-early-return-drop`):** the code generator no longer drops a value
twice at an exit inside a `match`/`cond` arm that keeps it while a sibling arm moves it
(issues/fixed/2026-12-21-an-early-return-in-a-match-arm-that-keeps-a-value-a-sibling-arm-moves-drops-it-twice.md).
The compiler runs in a stage 1 that the seed emits, so `try_to_call_function_with_arguments`
(`src/evaluator/calls/helper.yo`) keeps `arg_type : Rc.clone(ptype)` in its omitted-default `ArgEntry`.

**Once `SEED_VERSION` carries the fix:** move `ptype` there again and drop the comment that cites the issue.

## Seed-gated follow-up (2026-12-19): `to_owned` on `[T]` and the `slice`/`slice_copy*` deletion (STD_RUST_ALIGNMENT §3.5)

The v0291/slices branch landed the parts of §3.5 the v0.2.90 seed loads: `[T]`'s borrowing `Chunks(T, p)` /
`Windows(T, p)` iterators, `ArrayList.extend_from_slice(&[T])` (for `extend_cloned(&ArrayList)`), and `[T]`'s
`Index(Range(usize))` / `Index(RangeInclusive(usize))` views (`&s(a .. b)`, `str`'s clamping policy).
`to_owned` on `[T]` — the `xs(a .. b).to_owned()` shape the `slice` / `slice_copy*` deletion waits for — is
parked: the seed def-time-evaluates a `[T]`-receiver method body (it is judged concrete — the bug
`6b5b36f5ec` fixes), and every way its body can obtain an `ArrayList(T)` fails there
(`ArrayList(T).new()` is E0610 "No method new on ArrayList(T : (Clone))", a deferred helper fn is E0610 at its
own definition, direct record construction is E0405 — the fields are private). Probes: the branch's
`tmp/sl-town.yo` / `tmp/sl-own.yo`.

**Once `SEED_VERSION` is v0.2.91 or later (a seed carrying `6b5b36f5ec`):** add `[T]`'s `to_owned ->
ArrayList(T)` (`where(T <: Clone)`, built by cloning through the view), delete `ArrayList`'s `slice`,
`slice_copy`, `slice_copy_inclusive` and `Array`'s `slice_copy`, `slice_copy_inclusive`, retire
`_try_rewrite_range_index_to_slice_copy` (`src/evaluator/calls/function.yo`) so `xs(a .. b)` becomes the `[T]`
range view, and update the "Range operations COPY" bullet of `docs/en-US/DATA_TYPES.md` (and its zh-CN twin).

## Seed-gated follow-up (2026-12-20): the std cell accessors call `get()` on the cell value (U0 parked)

**Generation A (parked, done in `v0291/cells-u0`):** `Cell._ptr`, `RefCell._slot_ptr`, `Mutex`/`RwLock`
`_value_ptr` and async `Mutex._value_ptr` spell `self._slot.*.get()` / `self._state.*._value.get()` /
`self._value.*.get()` instead of `UnsafeCell(T).raw_get(addr_of(...))`, so a cell access evaluates no
`UnsafeCell(` comptime call. It passes old-stage1 `check ./std` 207/207 and the 13 cell/sync/async test files.
The v0.2.90 seed rejects `UnsafeCell(T).get` with E0921 at `std/prelude.yo:10879` (seed `check ./std` 198/207).

**Once `SEED_VERSION` is v0.2.92 or later:** respell the five accessors and state each `ensures` as
`r == self._slot.*.get()`; `raw_get` stays in the prelude.

## Seed-gated follow-up (2026-12-16): the framer's refills bind the received bytes (COROUTINES C-4)

`std/http/wire.yo` is in the compiler's own build graph (`src/version-cache.yo` → `std/http/client` →
`wire.yo`), so the seed compiles `message_framer`. Three `coro` bugs fixed in v0.2.91 (lane `v0291/coro-s2`) made
its body take shapes the v0.2.89 seed accepts: each refill is `data = _appended(data, yield(()))`, binding no
received argument, and the resume type is `&ArrayList(u8)`. With the v0.2.89 seed, the natural refill
`bytes := yield(()); n_in = _append(&mut data, bytes);` (an `_append` that lends `data` `&mut`) is E0942 at the
`yield`.

**Once `SEED_VERSION` is v0.2.91 or later:** the four refills bind the received bytes and append through a `&mut`
lend (`issues/fixed/2026-12-16-a-coro-resume-binding-in-a-loop-is-called-live-across-every-later-yield.md`,
`issues/fixed/2026-12-16-a-coro-local-lent-mut-beside-a-borrowed-resume-argument-is-e0942.md`); the comment above
the first refill goes. The resume type may become `&[u8]`
(`issues/fixed/2026-12-16-a-coro-whose-resume-type-is-a-slice-reference-emits-invalid-c.md`), which also needs an
append from a slice (`ArrayList` has `extend_from_ptr`, no slice form) and the driver lending
`buf_store.as_slice()`; that is a design choice for the framer's API, not a repair. `tests/http/wire.test.yo` covers
both.

## Seed-gated follow-up (2026-12-11): std's panics report the caller (C6 Generation B, VERDICTS-108 §4)

**Generation A (v0.2.88):** the compiler has `source_location()`, `caller_location()` (legal only as the whole `?=`
default of a runtime `SourceLocation` parameter, E1108 elsewhere) and the two-argument `__yo_panic(msg, loc)`; the
prelude declares `SourceLocation` (a plain struct, which the v0.2.86 seed reads) and `std/fmt/display.yo` its
`Display` and `Debug`. The v0.2.86 seed knows neither builtin, so no std function may call them yet (E0401 in
`check ./std` and the stage-1 build).

**Generation B (v0.2.89, once `SEED_VERSION` is v0.2.88):**
- `std/assert.yo`: `panic`, `assert`, `assert_eq`, `assert_ne` and `assert_approx` take
  `(loc : SourceLocation) ?= caller_location()` and forward it; `panic` ends in `__yo_panic(p, loc)`. The prelude's
  `Option` and `Result` `unwrap`/`expect` and their `_err` forms the same way; `std/testing` and `std/log` where
  they print a site.
- The cli-case `issues/fixed/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md` specifies (golden
  `(at <repro>:5:3)`) and a forwarding case; every `scripts/cli-diff-test.sh` golden that quotes a panic site is
  re-read, since each one changes.
- That issue moves to `issues/fixed/`.

**Done in v0.2.89 (lane `v0289/c6b`):** all of the above. The five `std/assert.yo` functions, the prelude's
`Option`/`Result` `unwrap`/`expect` (`unwrap_err`, `expect_err` included) and `std/testing`'s `bench`/`bench_auto`
take and forward `(loc : SourceLocation) ?= caller_location()`; `std/log` prints no site, so it is unchanged. The
S3 is `issues/fixed/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md`; the cli-case is
`tests/cli-cases/std-panics-report-the-callers-site` (its repro program is the issue's reproducer, golden
`(at repro.yo:5:3)`).

## Seed-gated follow-up (2026-12-10): the prelude's identity impls take their bounds (GENERIC_CONTRACT_MODEL GCM-3)

**Generation A (v0.2.87):** the evaluator judges a blanket impl's parameterized `where` clause over its own binder
(`_param_clause_holds`; `where(T <: Eq(T))` was never met,
`issues/fixed/2026-12-07-a-blanket-impl-whose-where-names-a-parameterized-trait-of-its-binder-is-never-met.md`). The
prelude's `Equivalent` and `Comparable` identity impls stay `duck(T)`: under the v0.2.86 seed the bounded identity
is never met, so every `HashMap`/`BTreeMap` lookup in `src/` fails E0602. A `duck` blanket impl provides nothing to a
checked body, except one declared in the prelude (the seed bridge,
[VERDICTS-107](../verdicts/VERDICTS-107-gcm3-duck-blanket.md)), so `HashMap`'s `K`-keyed lookups entail
`K <: Equivalent(K)`.

**Generation B (v0.2.88, once `SEED_VERSION` is v0.2.87):** the first GCM PR of v0.2.88, merged before GCM-4, and a
blocker for the v0.2.88 cut. Done by lane v88-gcm (`plans/backlog/GENERIC_CONTRACT_MODEL.md`, "Generation B"):

1. the identities take `where(T <: Eq(T))` and `where(T <: Ord(T))` in place of `duck(T)` (`std/prelude.yo`); their
   comments lose the seed note;
2. the bridge is deleted: `g_gbc_duck_bridge` and its use in `_gbc_blanket_is_duck` (`src/evaluator/utils.yo`),
   `gbc_note_duck_impl`'s `bridge` parameter and `_impl_in_prelude` (`src/evaluator/values/impl.yo`);
3. `git grep -n 'duck(' -- std` prints nothing;
4. stage-1 `check ./std` and `check ./src` are green, and `instructions:u` is recorded against the PR's base
   (`_param_clause_holds` then runs on every identity match), with the attribution profile VERDICTS-107 §6 owes;
5. `issues/fixed/2026-12-10-e0634-names-a-trait-constructors-bound-by-its-member-set.md` is fixed in or before this PR.

## Seed-gated follow-up (2026-12-10): `__yo_build_verify` takes three arguments (DEFAULT_ON_VERIFICATION SF, D13)

**Generation A (v0.2.88):** `build.verify`'s `strict` field is deleted, and the builtin takes three arguments
(`name, root, mode`). It still accepts a fourth, which must be `false` (`true` is an error naming the strict pragma),
because the seed evaluates the tree's `std/build.yo` and the seed's builtin requires four: `std/build.yo`'s `verify`
passes the literal `false` as the fourth argument.

**Generation B (built 2026-12-13, branch `v0289/sfb`, parked for v0.2.89; D14):** `build.verify` takes `name` and
`root` (`VerifyConfig.mode` and `build.VerifyMode` deleted), and `std/build.yo`'s `verify` passes the literal
`"verify+"` as a third argument — the v0.2.88 seed's builtin still requires three — while the tree's builtin accepts
two or three (a third argument that is not `"verify+"`, and any fourth, are errors naming the pragma rule).
`plans/backlog/DEFAULT_ON_VERIFICATION.md`'s SF row and `plans/verdicts/VERDICTS-105.md` ("Release and seed split")
are the record.

**Done in SE Generation B (v0.2.90, on the v0.2.89 seed):** the wrapper passes exactly two arguments and the builtin
takes exactly two; any other count is `__yo_build_verify expects 2 arguments (name, root), got N`
(`plans/backlog/DEFAULT_ON_VERIFICATION.md`'s SE row; the cli case `build-verify-takes-two-arguments`).

## Seed-gated follow-up (2026-12-09): the verify cache lives in the project (VCACHE-1, v0.2.87)

**Generation A (v0.2.87):** `test.yml`'s `verify` job (`harness` leg) restores and saves the verify cache at two paths:
`yo-out/verify-cache` (the tree-built binaries) and `~/.cache/yo/verify-cache`, because its `yo verify` steps run the seed,
and a seed from before VCACHE-1 still writes the flat per-user directory.

**Generation B (once `SEED_VERSION` is v0.2.87):** drop `~/.cache/yo/verify-cache` from that job's `Restore` /
`Prune` / `Save the verify cache` steps; the seed's `yo verify` then writes `yo-out/verify-cache` like the rest.

**Moot at PROOF_KERNEL K0 (branch `v0292/k0`):** the `yo verify` steps and the verify cache's `Restore`, `Prune` and
`Save` steps are deleted with the command.

## Seed-gated follow-up (2026-12-09): the executor operations start in place (ALLOCATION_FREE_ASYNC AFA-8)

**Generation A (v0.2.87):** the compiler places an operation in the frame that starts it (`__yo_io_op_new()` in an
`io.async` body lowers to `__yo_io_op_place(sm->__yo_op, task)`), the runtime carries the in-place entries
(`__yo_async_sleep_op`, `_park_op`, `_yield_op`, `__yo_join_wait_op`, the park token `__yo_waker_park_*`) on every
backend beside the cell entries, and the native `IoVTable` fill takes either shape of `sleep`, `park` and `yield`
by the field's signature (`(ctx, op : *IoOp, ...) -> unit` is the in-place one). The prelude declares `IoOp` but
keeps the cell signatures: the v0.2.85 seed fills the native table by the field's label from its own runtime, so a
changed signature or a std call of a new runtime extern breaks the stage-1 build.

**Generation B (v0.2.88, once `SEED_VERSION` is v0.2.87):** rebase the parked branch `v0287/afa8-genb` on develop
and gate it. The prelude's `sleep`, `park` and `yield` take `op : *IoOp` and return `unit`; `std/sys/future.yo`'s
`park`, `yield` and `join_wait` and `std/sys/timer.yo`'s `sleep` start their operation in place; `std/async/waker`'s
`Park` holds a park token; `JoinHandle.join` and the combinators wait in place. G-1b renames the entry `yield` in
the same release, so only one of the two PRs edits that field: whichever merges second rebases its spelling.
Acceptance: channel ping-pong, `Mutex.lock` and a `yield` loop cost 0 cells per operation (`YO_ASYNC_STATS`).
**Done in v0.2.88 (`v0288/afa8b`)**, together with G-1's Generation B: the field is `yield_now`, and
`native_io_entry_c_name` no longer reads the label `yield` (GENERATORS G-1).

**Generation C (v0.2.89, once `SEED_VERSION` is v0.2.88):** delete the cell entries `__yo_async_sleep_start`,
`_park_start` and `_yield_start`, the cell park's waker `__yo_waker_new`, `native_io_entry_c_name`'s cell branch, and the `std/sys/externs` declaration of
`__yo_async_sleep_start` that Generation B keeps for the raw-timer cases of `tests/async/join-handle.test.yo` and
`tests/sys/timer.test.yo`.
**Done in v0.2.89 (`v0289/afa8c`)**: the deleted set also covers the dead `__yo_async_yield` value and the waker
token's `future` field and `park` flag (every token is a park token); the two raw-timer tests spawn `sleep`'s own
future and arm `__yo_io_op_new()`'s cell through the table's in-place entry.

## Seed-gated follow-up (2026-12-09): C0 Generation B — the root `global_allocator` replaces `--allocator` (ZIG_STYLE_ALLOCATORS C0)

**Generation A (v0.2.87, `plans/backlog/ZIG_STYLE_ALLOCATORS.md` §7.1 *As built*):** the compiler reads the root's
`global_allocator :: <value>;`, emits it and calls its `GlobalAlloc` methods from the six entry points; the
`link_bundled("mimalloc")` builtin; every arm's `__yo_aligned_free` takes one argument or two;
`__yo_build_executable` takes nine arguments or seven; `__yo_atomic_fetch_add/sub_size_t` exist. The v0.2.85 seed
has none of these: `link_bundled` is an unknown name to it (E0401 in `check ./std`), its `__yo_aligned_free` is an
object-like macro over a one-argument function, and it reads `__yo_build_executable`'s slot 4 as the allocator.

**Generation B (once `SEED_VERSION` carries Generation A, v0.2.87 or later), in three pieces
(`plans/verdicts/VERDICTS-113-c0-genb-roots.md` Q4; `ZIG_STYLE_ALLOCATORS.md` §7.1). c0b-1 (v0.2.88) carries the first
two items below and the last clause of the third (`src/main.yo` declares its heap, `build.yo` drops
`host_allocator`); c0b-2 and c0b-3 (v0.2.89) the rest. None of it waits for a newer
seed: v0.2.87 accepts the seven-argument `__yo_build_executable`. All of it built by 2026-12-12 (c0b-2 and c0b-3:
branch `v0289/c0end`, `plans/verdicts/VERDICTS-115-c0end-heap-tlsf-debug.md`).**
- `std/heap/mimalloc.yo` (`MimallocAlloc`, `Mimalloc`) with `link_bundled("mimalloc");` at its top.
- The prelude's `__yo_aligned_free` takes `align`; `std/allocator.yo` and the prelude's `Box` pass it; the declared
  arm drops `__YO_GA_ALIGNED` and the one-argument form goes (§7.3 C3).
- `std/build.yo` calls the seven-argument `__yo_build_executable`; `build.AllocatorKind`, `heap_size` and the
  nine-argument reading go; `src/main.yo` declares its heap (the per-target choice, decided by VERDICTS-113) and `build.yo`
  drops `host_allocator`.
- `--allocator` on compile and build, `--heap-size` and `--debug-heap` are deleted (E0964 with them); `yo test
  --allocator debug` stays. Before that, `heap.Tlsf` (error 5) and `heap.Debug` land in std, and
  `issues/retired/2026-12-09-does-a-yo-library-share-the-heap-of-the-program-that-links-it.md` is decided (option
  (b), VERDICTS-113 Q3).
- The sweep of §7.1 (workflows, cli-cases, docs, instruction files, skills).

## Seed-gated follow-up (2026-12-08): the future's effect row is deleted (ERRORS_AS_VALUES E-6c-2)

**Generation A (E-6c-1, v0.2.86):** codegen reads a future type's vtable `io_offset` from the body's parameter
slot, not from the future's row, and the flowability check pairs an io builtin's arguments in dispatch order. The
v0.2.85 seed reads `io_offset` from the row: built by it against a row-less prelude, every `io.async` block's
`io_offset` is `(size_t)-1` and a spawned or awaited task runs with a zeroed `Io`.

**Generation B (E-6c-2, once `SEED_VERSION` is v0.2.86):** rebase the parked deletion (branch `v0286/e6c-full`,
commit `ee72cd9e6`) on develop and gate it: the row leaves `FutureTraitT` and the prelude, `io.await(f, e)` is an
argument-count error, and `yo fix --future-io-row` goes.

## Seed-gated follow-up (2026-12-07): `env.var`'s name becomes `&str` (STD_RUST_ALIGNMENT P-2, process/env)

**Generation A (v0.2.86):** `yo test` writes `env.var("YO_TEST_INDEX")` into each batch (`src/main.yo`, the batch
`main`), where every released `yo` writes the backtick literal, a `String`. Every released `yo test` compiles that
batch against the std it is pointed at, so `env.var` keeps `generic(K : ?Sized), name : &K, where(K <: Display)` while
`set_var` and `remove_var` already take `&str`; std, `src/` and the tests call it with a literal or `s.as_str()`.

**Generation B (once `SEED_VERSION` writes the literal, v0.2.86 or later):** `env.var :: (fn(name : &str) -> …)`, the
body's `name.to_string()` becomes `name.to_owned()`, and the doc line naming this section goes.

## Seed-gated follow-up (2026-12-07): the prelude declares `alloc` on `spawn` and `BoxFuture.new` (D-2)

**Generation A (the default-parameter ruling's D-1, v0.2.86):** an `extern` declaration's `?=` is honored
(`issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`), and the
`io.spawn` / `__yo_box_future_new` lowerings bind a DECLARED `alloc` parameter as any other
(`calls/function.yo`, `g_io_alloc_dispatching`); the tree's prelude still declares neither, so the label
match `_io_call_without_alloc` stays for it. The seed (v0.2.85) honors no `extern` default.

**Generation B DONE (v0.2.87, with `SEED_VERSION` at v0.2.86):** `std/prelude.yo` declares
`(alloc : Option(Allocator)) ?= .None` on `__yo_io_spawn` and `__yo_box_future_new`; `_io_call_without_alloc`,
`note_io_call_alloc`, `io_call_alloc_arg` and `g_io_call_allocs` go, codegen reads the bound argument;
ALLOCATOR_PLACEMENT rule 2 and ALLOCATION_FREE_ASYNC §2 lose their "the declaration does not list it"
sentences; the question doc moves to `issues/fixed/`. AFA-6's numbers must not move. A mistyped `alloc`
(`alloc : i32(1)`) then fails as any argument does (`Cannot unify incompatible types: "Option(Allocator)" and
"i32"`), so `tests/async/join-handle.test.yo`'s `comptime_expect_error` expecting "is an `Option(Allocator)`"
changes its text. D-1 ran this generation against a copy of the prelude: join-handle and box-future pass.
As built (on E-6c-2's future without an effect row): `io.spawn(f, alloc : a)` is
`__yo_io_spawn(f, io, alloc : a)` (the receiver is inserted as the second argument), and the mistyped
`alloc` reads as any argument does.

**Generation A of a new gate (v0.2.87, D-2):** the flowability rule R3 reads an omitted defaulted
argument from the call's bound arguments, and a payload-less variant (`.None`) is flowable
(`issues/fixed/2026-12-10-an-omitted-default-argument-is-not-flowable-so-a-spawned-handle-cannot-be-stored.md`).
The v0.2.86 seed does not, and it rejects `handles.push(e.spawn(f))` against the D-2 prelude. Writing the
default does not help once the future has no effect row (E-6c-2): the seed gives the receiver only to a
one-argument call, and the tree gives it to every call, so no spelling with a written `alloc` passes both. So
`src/resolver.yo` (`_resolve_round`, with the file's `pragma(Pragma.AllowUnsafe)`) and `src/build-runner.yo`
(the batch's spawns) write `handles.push(unsafe(e.spawn(f)))`, `unsafe(expr)` being flowable.

**Generation B (once `SEED_VERSION` carries D-2):** those two calls drop `unsafe(...)`, and `src/resolver.yo`
its `pragma(Pragma.AllowUnsafe)`.

## Seed-gated follow-up (2026-12-04): the repository's `yo.lock` moves to format 3 and the v2 reading goes

**Generation A (PACKAGE_SOURCES_AND_MIRRORS stage 1 item 1, v0.2.85):** the tree writes `yo.lock` format 3
(`yo1-sha256-…` hashes and a `size`). CI runs the seed's `yo install --locked` (`.github/actions/install-deps`)
on the repository's own `yo.lock`, and the seed reads format 2 only, so that file stays format 2, and the tree
still reads a format 2 lock: `src/cache.yo` `V2_INTEGRITY_PREFIX` / `is_v2_integrity`, `src/fetch.yo`
`compute_v2_content_hash` / `normalize_line_endings` / `_tree_hash_like`, `src/lock-file.yo` `LOCK_VERSION_V2` /
`lock_format_version`, `src/resolver.yo` `ResolveOptions.rewrite_v2_lock`.

**Generation B (once `SEED_VERSION` writes format 3):** run `yo install` at the repository root to rewrite
`yo.lock` as format 3, then delete the v2 reading listed above (a format 2 lock becomes "regenerated by `yo
install`", as v1 is), its tests (`tests/internal/lock-file.test.yo` "a v2 lock is still read", `lock_format_version`;
`tests/internal/cache.test.yo` "a lock v2 sha256-<64 hex>"), and the format 2 sentence in `docs/*/BUILD_SYSTEM.md`. The example repositories' format 2 locks (markdown-yo
first: `yo doc` builds it with `yo install --locked`) are rewritten before the release that drops the reading.

## Seed-gated follow-up (2026-11-30): `str`'s `Clone`/`Copy` impls and the `str` range in `src/`

**Generation A (S3b-`str` PR B):** the value-`str` alias is deleted and `str` is unsized, so
`impl(str, Clone)` and `impl(str, Copy())` in `std/prelude.yo` never run (a `&str` copies as every `&T`
does). The v0.2.81 seed still types a string constant as a value `str` and asks for both, so they stay.
The seed also cannot emit `str`'s new `Index(Range(usize))` projection (it passes `&recv` to the index
method), so neither `src/` nor the std code a stage 1 compiles slices a `str` with `s(a .. b)`.

**Generation B (once `SEED_VERSION` carries PR B):** delete the two impls and their comment, and
`tests/copy-trait.test.yo`'s `Type.impls(str, Copy)` / `Type.impls(str, Clone)` rows flip to `false`.

## Seed-gated follow-up (2026-11-28): `derive(Clone)` and `derive(Hash)` drop their four `Deref` arms (VERDICTS-73 §4)

Measured on a branch rebased onto develop d014c8bdd (F2, #2132): `yo build --std-path ./std` with the v0.2.80 seed fails with E0616 deriving `Clone` on `Regex` (`std/regex/index.yo:67`, a `self._group_names.clone()` on an `Rc(ArrayList(GroupNameEntry))` field). The error is raised by stage 1, which the seed compiles while it evaluates the tree's prelude, and the seed still carries decision 32's wrapper/payload clash rule; the tree compiler no longer does (`_reject_wrapper_payload_clash` has no caller after F2).

- **Generation A (F2, #2132, v0.2.81):** the clash rule is not called; a `Deref` wrapper's members are not forwarded to its payload.
- **Generation B DONE (v0.2.82, with `SEED_VERSION` at v0.2.81):** the four `Type.impls(..., Deref)` arms are gone from `__derive_clone` and `__derive_hash` in `std/prelude.yo` (+2/-16); a `Deref`-owner field is cloned and hashed as `self.f.clone()` / `self.f.hash(hasher)` like any other field.

## Seed-gated follow-up (2026-11-13): decision 49 S2's two prelude spellings the v0.2.77 seed cannot read

Measured on the S2 draft (`vbd/d49-s2`) with the installed v0.2.77 seed,
`yo check --std-path ./std` on a probe:

- **A `where` on a `?Sized` type-constructor binder.** `Rc :: (fn(comptime(V)
  : ?Sized, where(V <: Escapable)) -> comptime(Type))` fails in the prelude
  with "Expected type for left-hand side of where clause constraint, got
  variable "V"": the signature's comptime pre-scan evaluated the kind `?Sized`
  as `Option(Sized)` and bound `V` to an unknown value, not to its SomeT.
  **Generation A (S2, v0.2.78):** the pre-scan reads the `?Sized` kind as the
  parameter pass does (`src/evaluator/types/function.yo`, Pass 3). Until the
  seed carries it, `Rc`, `Arc` and `ArcWeak` declare `comptime(V) : ?Sized`
  with no `where`: `Rc.new`'s own signature carries `where(V <: Escapable)` and
  `Arc.new`'s `where(V <: (Send, Sync, Escapable))` (their binder is named `V`, so
  E0909's text does not change; an impl-level bound reports a different message), and every other `Arc`/`ArcWeak` impl already states
  `where(T <: (Send, Sync))`. A type spelled `Rc(&T)` is accepted until then;
  no safe constructor builds one. **Generation B DONE (v0.2.79, with `SEED_VERSION` at v0.2.78):** the three bounds are back on the declarations, from the `where` clauses of `Rc.new` and `Arc.new`, and the constructor-level copies are dropped; `Rc(&T)`, `Arc(NonSend)` and `ArcWeak(NonSend)` are E0909 as types again (`issues/fixed/2026-11-14-rc-of-a-reference-and-arc-of-a-non-send-type-check-as-types.md`).
- **`Deref` outside the prelude.** `impl(generic(T : Type), ArrayList(T),
  Deref(Target : [T]))` in `std/collections/array_list.yo` (and `String`'s
  `Deref(Target : str)`) is rejected: "Cannot implement Deref here: only the
  prelude's Box, Rc and Arc implement it" (`_throw_if_deref_impl_outside_prelude`,
  `src/evaluator/values/impl.yo`), and `deref_target_type` forwards only
  through cells. **Generation A:** the compiler admits the std collections'
  impls and lowers their `.*` (a `deref`
  projection, VERDICTS-63; Generation A v0.2.79).
  **Generation B:** the std impls, at `SEED_VERSION` >= v0.2.79 (v0.2.80). `Array(T, N)`'s impl
  lives in the prelude and is not seed-gated.

## Seed-gated follow-up (2026-11-26): the prelude's comptime `(-)` and `(~)` dispatchers return `comptime(_Self.Output)` — DONE 2026-11-30

Measured with the v0.2.80 seed as stage 0 on a std with the flip: the stage-1 C compile fails (`std/math.yo`'s `f64(-1.0e400)` is emitted as `double.__yo_v_NEG_INFINITY`; clang: "expected expression"), because the seed's evaluator returns a generic function's `comptime(T.Output)` as the bare `Output` (`issues/fixed/2026-11-26-a-generic-comptime-associated-type-return-is-left-unresolved.md`).

- **Generation A (#2116, v0.2.81):** the CTFE call arm re-evaluates the declared return-type expression (`_rre_reevaluate_return_type`, `src/evaluator/calls/function.yo`); the comptime dispatchers keep `comptime(_Self)`.
- **Generation B DONE (v0.2.82, with `SEED_VERSION` at v0.2.81):** `comptime_neg` and `comptime_bit_not` in `std/prelude.yo` return `comptime(_Self.Output)`, as the runtime `neg` and `bit_not` do; a `ComptimeNeg`/`ComptimeBitNot` impl whose `Output` is not `Self` works (`tests/comptime-projection-return.test.yo`).

## Seed-gated follow-up (2026-11-02): the json `insert` moves its old value out

The element-borrow sibling rule stopped rejecting a value sibling that only OWNS a list of the
container's type (VERDICTS-12 B8-Q2,
`issues/fixed/2026-10-31-the-element-borrow-sibling-rule-still-rejects-a-value-collection-that-cannot-alias.md`).
`std/encoding/json.yo`'s `insert` can then replace the entry in place:
`return(Option(JsonValue).Some(replace(&mut values(i), value)));` with
`{ replace } :: import("../mem");`, in place of `old := values(i).clone(); values(i) = value;`,
which deep-copies the old entry on every key overwrite. The compiler calls `JsonValue.insert`
(`src/context_command.yo` and others), so stage 1 evaluates the body with the seed. The v0.2.73
seed rejects that spelling ("could hold a handle", measured 2026-11-02), so the switch waits until
`SEED_VERSION` is a release that carries the loosened rule (v0.2.74 or later). Gate: `yo build`
the tree with the actual seed bundle, then a test that overwrites a key (`JsonValue.insert`
twice on one key).

## ~~Seed-gated follow-up (2026-08-27): migrate the compiler off `std/sys/bufio`~~ **DONE 2026-08-28**

Landed once v0.2.18 became the seed — that release carries #299 (the
nullable-ptr match shadow-registration fix), so `yo build` no longer mis-emits
`std/io/bufio`'s match bindings. **Verify the gate before assuming it, the way
this one was**: download the actual seed bundle and compile the module with it
(`yo compile` a two-line probe importing `std/io/bufio`) — the pre-#299 seed
fails with `use of undeclared identifier '_..._priv_temp_N'`.

`src/lsp/transport.yo`, `src/lsp/server.yo` and `src/check_watch.yo` now read
stdin through `BufReader(Stdin)`; `std/sys/bufio` and its 25-test file are
deleted. Note the API shape changed with the move: the fd reader returned
`Result(Option(T), Error)` and the generic one throws through `IoExn`, so the
consumers shed their `.Ok/.Err` arms — and `BufWriter(W)` regained
`write_string`/`write_bytes`, which only the deleted fd writer had.

## Seed-gated follow-up (2026-09-05): forward references in `std/`/`src/` — P5 of LAZY_TOPLEVEL_BINDINGS

Order-independent `::` definitions and `impl` registrations landed in develop on
2026-09-05 (#427 P1/P2, #435 P3). `std/` and `src/` may use them only once a
release carrying those PRs is `SEED_VERSION` — a pre-feature seed fails the build
with `Variable "X" not found` / `forward reference to "X"`. The P5 PR
(`feat/lazy-bindings-p5-lift-seed-gate`) lifts the rule text and makes the first
two uses in `src/` (`module_manager.yo`'s demand-loader slot and
`evaluator/types/synthesizer.yo`'s global function pointer become direct
references); it is verified locally with a stage-1 built by a feature-carrying
compiler + `fixpoint_only.sh`, and merges after the bump. **Verify the gate the
usual way before merging**: `yo build` the tree with the actual seed bundle.

**DONE 2026-09-05** (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`: "P0–P5
LANDED"). Forward references are ordinary in `std/` and `src/`.

## DONE (2026-10-01): delete `ArrayList.set_len`

`issues/fixed/safe-code-reaches-freed-memory-through-arraylist-set-len.md` (S1).
This turned out NOT to be seed-gated. `markdown_yo` v0.0.9 removed its
`set_len` calls by switching to `extend_from_ptr` and `truncate`, not to the
token API. So the compiler bumped the dependency to `^0.0.9` and deleted
`set_len` in the same change that added `spare_capacity` + `assume_init`.

## Seed-gated follow-up (2026-10-05): `Box.clone(w)` and the wrapper/payload clash error

`plans/reference/VALUES_AND_OWNERSHIP.md` decision 32. The spelling of a wrapper's own
member is `Box.clone(w)` (`Rc.clone(w)` after V1 step 1): a method called
through an unapplied generic type constructor, its arguments inferred from
the receiver. A seed without the feature reports it as E0610, so `src/` and
`std/` may not use it until `SEED_VERSION` carries it.

**Generation A DONE 2026-10-05** (#1241):
- `_infer_unapplied_ctor_receiver` (`src/evaluator/calls/function.yo`)
  infers `G(A, ...)` from the first argument's type.
- Tests use it (`tests/unapplied_constructor_method.test.yo`); `src/` and
  `std/` do not.

**Generation B DONE 2026-10-08** (#1268; as built in the
plan's decision 32). It needed only the v0.2.54 seed: `src/` and `std/` had no
clashing site, and the derive rule's new spelling is one the seed already
evaluates. As planned:
- `w.m` where both the wrapper and its payload have `m` becomes an error
  naming `Box.clone(w)` and `w.*.clone()`, in `evaluate_property_access`
  and `_try_find_receiver_method`.
- The sweep rewrites the clashing sites in `src/`, `std/` and `tests/` to one
  of the two spellings; the count is in the plan's V1 section.
- **Verify the gate the usual way before merging**: `yo build --std-path ./std`
  with the actual seed bundle.

## Seed-gated follow-up (2026-10-04): `Allocator`/`AllocatorVTable` move into the prelude

`plans/archive/VALUES_BY_DEFAULT.md` §3.11, V1 std Generation A first bullet. The move
is NOT plain std code to the seed:

- The borrow-mask analysis recognises an allocator vtable call by the
  struct's declaring module: `_msp_allocator_slot`
  (`src/evaluator/effects/mutation_summary.yo`) matched only ids starting
  `struct_decl_std__allocator_`.
- With `AllocatorVTable` declared in the prelude, the v0.2.50 seed reads
  every `self.vtable.*.alloc(...)` as an unresolved call ("mutates
  everything"). `ArrayList.extend_from_ptr` and `String.clone` then write
  their receiver, so `seg.clone()` on a `match` binding is E0908.
- Measured 2026-10-04 with the seed and the moved std: `std/path.yo:787`, so
  `yo build --std-path ./std` fails (the issue
  `issues/fixed/an-allocator-vtable-call-counts-as-mutating-everything.md`
  fixed, reintroduced by the move).

**Generation A DONE 2026-10-04** (`feat/vbd-v1-rc-marker`):
- `_msp_allocator_slot` also accepts `struct_decl_std__prelude_`.
- The build option enum is renamed `build.AllocatorKind`, because a prelude
  `Allocator` would collide with it.
- std still declares both structs in `std/allocator.yo`.

**Generation B DONE 2026-10-05** on a v0.2.52 seed (which carries
Generation A, #1188).
- The two structs and `impl(Allocator, Send())` move into `std/prelude.yo`.
- `std/allocator.yo` keeps the inherent impl, the owner prefix, the global
  vtable, `with_allocator` and `current_allocator`, and no longer exports the
  two names. A prelude name cannot be rebound by an importer's destructure.
- Every `{ Allocator }`/`{ AllocatorVTable }` import is dropped (9 std
  modules, `tests/arena.test.yo`, `tests/explicit_allocators.test.yo`, the
  `a-default-parameter-resolves-names-in-the-defining-module` fixture).
- `docs/*/EXPLICIT_ALLOCATORS.md` says where the types live.


## Seed-gated follow-up (2026-10-06): closure capture lists in `std/` and `src/`

`plans/reference/VALUES_AND_OWNERSHIP.md` decision 35 (V3b, capture lists, branch
`feat/vbd-capture-lists`). The compiler parses and checks
`{ x, imm(y), mut(z) : &mut w }(params) => body`; a seed without it rejects
`{ imm(y) }` as "a struct literal, not a block" and has no meaning for a record
called with parameters. Nothing in `std/` or `src/` uses the form.

- **Waits for:** `SEED_VERSION` at a release that carries the capture-list PR.
- **Then:** std's non-escaping callbacks whose bodies count through an `Rc`
  (`for_each`/`with_lock` call sites in `std/` and the compiler) may switch to a
  `mut` capture, and the docs' and skills' examples may use the form; the
  skill-tree cli goldens move with any skill edit.
- **Gate open since v0.2.54** (it carries #1259, the capture-list Generation
  A). Nothing flips: `std/` already writes capture lists
  (`io.async({ handle, ms }(io : Io) => ...)` in `std/async/index.yo`,
  `std/net/tcp.yo`, `std/thread.yo`), and further adoption is ordinary
  editing, not a seed-gated step.

## Seed-gated follow-up (2026-10-06): the `Send`/`Sync` split's std bounds

`plans/archive/VALUES_BY_DEFAULT.md` §3.8 and decision 38 E. The tree compiler derives
`Sync` (today's `Send`) and the narrower `Send`; the v0.2.52 seed knows only
`Send`, and to it `Sync` is a plain trait with no impls. So a std bound that
names `Sync` makes every instantiation fail under the seed (`Arc(i32)` would
miss `Sync`).

**Generation A DONE 2026-10-06** (feat/vbd-send-sync):
- The prelude declares `Sync` with the primitive impls beside each `Send` one,
  `Io` and `JoinHandle` add `!(Sync())`, and the blanket
  `impl(generic(T), where(T <: Send), *(T), Send())` is gone (the seed still
  derives a pointer's `Send` structurally, so it is unaffected).
- Raw-pointer types opt in explicitly, which the seed accepts as ordinary
  pragma'd impls: `Channel`, `Mutex`, `Waker`, `ImmString`, `imm.Vec`,
  `MapBranch`, `MapCollision`.

**Generation B DONE 2026-10-08** (#1268):
- `Arc :: where(V <: (Send, Sync, Acyclic))` and the same bound on `arc`,
  per the 2026-10-07 amendment (this entry first said `(Sync, Acyclic)`):
  `Send` because the last handle may be dropped, and the payload disposed,
  on any thread. `Arc(T)`'s `Send` and `Sync` impls stay explicit under that
  bound: derivation cannot see a closure payload's captures.
- `RwLock(T)` needs `T <: (Send, Sync, Acyclic)` (concurrent read guards).
- Every `std/imm` element, key and value bound is `(Send, Sync, Acyclic)`
  (their nodes are shared by every version).
- Unchanged: `Mutex`/`Channel`/`Sender`/`Receiver` keep `T <: (Send, Acyclic)`;
  `Thread(T)`/`Thread.spawn`/`spawn_blocking`/`spawn(pool, …)` keep
  `Impl(Fn, Send)` and their result `T <: Send`. Moving a move-only capture
  into them is DONE - the externs take `own(cb)` and the lowering moves
  (`issues/fixed/a-move-only-value-cannot-be-moved-into-thread-spawn.md`).
- Docs updated in both languages (`ARC.md`, `THREAD_SAFETY.md`,
  `IMMUTABLE_COLLECTIONS.md`, `DESIGN.md`; `CYCLE_COLLECTION.md` in en-US,
  whose zh-CN text states no bound). `PARALLELISM.md` names no
  `Arc`/`RwLock`/`std/imm` bound and is unchanged.
- Tests: `tests/send_sync.test.yo` rejects a `Send`-but-not-`Sync` type in
  `arc`, `RwLock` and `imm.Vec`, and accepts it in `Mutex` and `Channel`.

## Seed-gated follow-up (2026-10-06): decision 36's `Copy` flip

`plans/reference/VALUES_AND_OWNERSHIP.md` decision 36 (its phase section, "Decision 36:
the `Copy` trait"). The prelude `Copy` trait, its `where(Self <: Clone)`
supertrait and its impls are plain std code to the v0.2.52 seed (an
ordinary marker trait with a `Self` constraint), so they landed in
Generation A. What the seed cannot do is check a `Copy` impl's parts,
register a derive's `Clone` before its `Copy`, answer `Copy` structurally
for a tuple or closure, or treat a type without `Copy` as move-on-copy.

**Generation A DONE 2026-10-06** (PR #1253): the trait and its
supertrait, the prelude impls (each beside its `Clone`, with new `Clone`
impls for `str`, `*(T)` and tuples of arity 1 to 12), `derive(T, Copy)`,
the impl check with its `Copy: Clone` error, the hand-written-`Clone` rule,
structural `Copy` and `Clone`, the raw-pointer clone clash, and the
`YO_AUDIT_COPY_TRAIT` audit.

**Generation B (once `SEED_VERSION` >= the release carrying Generation A):**
- The `yo fix` sweep: `derive(T, Copy, Clone)` on every type the audit
  lists. Until then `std/` and `src/` write `Copy` only as
  `derive(T, Clone, Copy)` (`Clone` first): the seed processes a derive's
  traits in order, so its supertrait check at `Copy` needs the `Clone` impl
  registered already.
- **DONE 2026-10-08 (#1269): the sweep and structural
  `clone()`.** See the plan's "Generation B as built, part 1".
- **Next seed (once `SEED_VERSION` carries the sweep PR):** add
  `derive(Io, Copy, Clone)` to the prelude. `Io`'s derived `Clone` calls
  `.clone()` on its `fn` fields, which only the structural `clone()` resolves.
  **DONE** (`std/prelude.yo`, `derive(Io, Copy, Clone)`).
- The flip: `type_requires_explicit_copy(T)` becomes `!(T <: Copy)`, with
  control-bound records, C opaque types and compile-time-only types outside
  it; after the function-body `derive` fix and `markdown_yo`'s upstream
  derives. **The flip itself DONE in #1280** (v0.2.56: a plain type without
  `Copy` copies only explicitly). What is left of it is tracked by
  `plans/reference/VALUES_AND_OWNERSHIP.md` decision 36 and V2b, not by a seed gate.
- Delete `MoveOnly`. **DONE in #1281** (v0.2.56).
## Seed-gated follow-up (2026-10-05): rename the shared cell `Box` to `Rc`

`plans/archive/VALUES_BY_DEFAULT.md` §6 V1 step 1. The rename is NOT plain std code
to the seed:

- The compiler recognises the shared cell by name. The CTFE instance-name
  stamp (`comptime_fn.yo`) names only a `Box`/`Arc` call's result, and
  `is_box_type`/`is_boxed_type` (`src/types/guards.yo`) test that name for a
  `Box(` prefix. The `dyn(box(<closure>))` recognition and the `dyn(v)`
  auto-box (`values/dyn.yo`) spell `box`.
- The v0.2.52 seed has the same hard-coding. A std that spelled the cell
  `Rc` would therefore get a seed-built stage-1 that cannot look through it:
  every pattern on an `Rc` payload is E0609, and a `dyn` over one fails
  ("does not implement the trait"). Measured 2026-10-05 with
  `tests/rc_cell.test.yo` under the seed and the tree's std.

**Generation A DONE 2026-10-05** (#1232):
- Every name check reads one list, `shared_cell_names_at` (`Box`, `Rc`).
- The canonical spelling the compiler synthesizes stays `Box`/`box`
  (`shared_cell_canonical_names`).
- The prelude defines `Rc(V)` beside `Box(V)` with the same impls, and
  `rc(v)` returns `Rc(V)`. The seed lowers both, since no std or src code
  constructs or matches an `Rc`.

**Generation B, split in two (amended 2026-10-07).** Deleting the prelude
`Box`/`box` in the same change as the rename is not seed-safe. The seed
compiles `src/` against the tree's `std/`, and the v0.2.54 seed's canonical
cell is still `Box`/`box`. Every `dyn(<non-object>)` it lowers (`std/` and
`src/` have about 1,600 `dyn(` sites) synthesizes a `box(...)` call that has
to resolve in the tree's prelude.

- **Part 1 (#1267, on the v0.2.54 seed):**
  - the mechanical rename of every `Box(`/`box(`/`Box.` site in `src/`,
    `std/` and `tests/` (1,173 sites in 141 files), plus docs and skills;
  - `Rc`/`rc` canonical (`shared_cell_canonical_names`), with `Box` as the
    second row of `shared_cell_names_at`;
  - the prelude `Box`/`box` kept, documented as the legacy spelling held for
    the seed.
- **Part 2 (once `SEED_VERSION` ≥ the release carrying part 1):**
  - delete the prelude `Box`/`box`;
  - delete the `Box` row from `shared_cell_names_at`.
- **Part 2 DONE in #1273** (v0.2.56). `shared_cell_names_at` has the `Rc` row
  only. The prelude `Box(V)` defined today is V1 step 2's unique cell, a
  different type (see "`src/` moves back to the unique `Box`" below).

## Seed-gated follow-up (2026-10-13): rename `Dispose` to `Drop` (VALUES_BY_DEFAULT decision 45)

The compiler finds the destructor trait by its name string (`id :=
"Dispose"` in `std/prelude.yo`; the move-only declaration, the impl-site
receiver gate, the synthesized `___dispose` and the lazy-impl forcing in
`src/` read the name or the method label `dispose`). Develop CI builds `src/`
with the released seed against the tree's `std/`. A std that spelled the
trait `Drop` before the seed knew it would get a seed-built stage 1 that no
longer sees destructors: every resource type would turn copyable and its
drops would stop, silently.

**Generation A (feat/vbd-drop-trait-gena, for v0.2.62):**
- `is_drop_trait_name` / `is_drop_method_name` (`src/types/utils.yo`): the
  compiler treats a trait with id `"Drop"` exactly as `"Dispose"` (move-only,
  the impl gate, the synthesized `___dispose` calling
  `(Self <: Drop).drop(self)`, `Rc`/`Box` payload drops, the Dyn vtable's
  reserved labels, the mutation summary's decrement heads);
- the prelude defines `Drop` (`drop : (fn(self : &mut Self) -> unit)`,
  Rust's receiver) beside `Dispose` (`self : &Self`, kept for the seed), and
  `drop(x)`; the seed compiles both (it sees an ordinary trait and an
  ordinary function). The synthesized `___dispose` over a `Drop` impl takes
  `&mut Self`, and its C callers pass the storage's address;
- E0915 rejects an explicit destructor call in both spellings;
- `yo fix <path> --migrate drop-trait`;
- std, src, tests and docs keep spelling `Dispose`.

**Generation B (once `SEED_VERSION` ≥ the release carrying Generation A).**
Done in vbd-d45-genb with seed v0.2.62 (decision 45's "as built,
Generation B"; the repair keeps a migration-only `Dispose` for user code):
- run `yo fix ./std ./src ./tests --migrate drop-trait`; it also rewrites
  each written `dispose : (fn(self : &Self)` to `drop : (fn(self : &mut
  Self)`, so a body that wrote through a reference type's `self` keeps
  working (the prelude's own `Dispose :: trait(...)` definition is deleted
  by hand, since the migrated copy would duplicate `Drop`);
- delete the prelude `Dispose` trait, the `"Dispose"`/`"dispose"` rows of
  `is_drop_trait_name`/`is_drop_method_name`, and the `dispose` branch of
  `_destructor_method_name` / `_destructor_call_code`
  (`src/codegen/functions/collection.yo`);
- rename the docs (`docs/en-US`, `docs/zh-CN`), the skills and the
  instruction files to `Drop`; keep E0915's text naming `dispose` only as
  the migrated spelling.

## Seed-gated follow-up (2026-11-08): `OnceCell.get_or_init` spells its result origin (VERDICTS-35) — DONE 2026-11-11

**Done** (`std/oncecell-borrowing-init`, v0.2.77; VERDICTS-53): the seed gate was
#1801, and v0.2.76 carries it, so the change needed no compiler or seed work.
The rows named below are in `tests/sync/once.test.yo` and
`tests/borrow_spelling.test.yo`, and the `issues/questions/` doc is deleted.
Kept as the record of the shape: `OnceCell.get_or_init`
(`std/sync/once.yo`) becomes

```yo ignore
get_or_init : (fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))({
  self._init(f);
  match(
    &self._cell.*._value,
    .Some(v) => &v,
    .None => __yo_panic("OnceCell: initialized flag published without a value")
  )
}),
```

— VERDICTS-28 Q1's uniform slot, with the receiver the only result origin
by declaration. Every `tests/sync/once.test.yo` call shape and the
`once-reentrant-call-panics` cli fixture are accepted unchanged on
post-#1801 binaries. The v0.2.75 seed rejects the BODY under the spelled
check (E0912 at `.Some(v) => &v`: its root walk does not follow a `&`
match's binding into the scrutinee, #1801), and no seed-acceptable body
exists, so v0.2.76 ships `f : Impl(FnMut() -> T)` by value (no `sink`).
The switch added the named borrowing initializer row and the `{ &mut hits }`
literal row to `tests/sync/once.test.yo`, and the `&mut Impl(FnMut)` slot
beside `-> &(T, self)` positive and E0923 negative to
`tests/borrow_spelling.test.yo`.

## Seed-gated follow-up (2026-11-03): std's call-repeatedly slots take `FnMut` (decision 43 N3) — DONE 2026-11-06

**Done** (`vbd/g1-fnmut-slots`, v0.2.76): every non-escaping std callback
slot — the call-repeatedly list below AND the call-once family (the
`Option`/`Result` combinators, `HashMap.get_or_insert_with`,
`HashMapEntry.or_insert_with`, `RefCell.with`/`replace_with`, `Once.call`,
`OnceCell.get_or_init`, the `*_lazy` loggers; VERDICTS-28 Q1 option B) —
takes `f : &mut Impl(FnMut(...))` (`OnceCell.get_or_init` followed on
2026-11-11, the section above); `fn_slot_admits_capture_fnmut` and the
`YO_AUDIT_FNMUT` knob are deleted (E0913 pinned in `tests/fn_mut.test.yo`),
and the three corpus rows are rewritten. `Fn` stays only at
`thread.spawn_blocking`'s `sink(cb)` and the http `handler`.

**Seed-gated residue (delete when `SEED_VERSION` carries the ref-spill
fix):** the switch exposed that a capture-free closure LITERAL at an
`&mut Impl(FnMut(...))` slot whose trait signature mentions a type variable
the callee's generics solve (`RefCell.with`'s `R`, `Option.map`'s `B`) keeps
an abstract `Impl` ExprInfo type, and the caller-side ref-spill temp lowers
to `void*` where the specialization's capture-struct pointer is expected —
ill-typed C under a seed with the old codegen
(`issues/fixed/2026-11-06-a-closure-literal-at-a-generic-fnmut-ref-slot-spills-void.md`;
the fix rides in the same PR, but a seed cannot fix itself). Until the
published seed carries it, the compiler's own ~300 empty-env reads at those
slots spell a NAMED function value instead: the exported `cell_*` filler
family in `std/sync/refcell.yo`, `_ch_*` in `std/async/channel.yo`, and a
few file-local concrete helpers (`_mm_count_keys`, `_ttm_keys`,
`_finished_walk_values`, `_pending_heads_has_empty`, the `_c_*` per-payload
fillers, …). The `Rc(RefCell(Data))` getters that V5 part B introduced
(`Variable`, `Frame`, `Environment`, `ExprInfo`, `PendingDef`, `ModuleWalk`
and their rare groups) read through file-local `_vh_*` helpers the same way
(`_vh_<payload>_<getter>`, beside each type's impl or getter). Inline the
literals back and delete the fillers in the release after the fix ships.

Decision 43's N1f (v0.2.75) added the closure trait `FnMut(...)`
(`plans/reference/VALUES_AND_OWNERSHIP.md` decision 37, its 2026-11-03 as-built note;
VERDICTS-15). std could not name `FnMut` while the seed that compiled it did
not parse it, so its call-repeatedly callbacks (`for_each`, the Iterator and
stream adapters, `sort_by`/`sort_by_key`/`binary_search_by`, `retain`,
`HashMap.retain`/`update_with`/`and_modify`, the `with_lock` bodies, regex
`replace_with`, bench; about 35 slots) kept `f : &Impl(Fn(...))`, and a
closure holding a `&mut` capture whose trait came from an `Fn(...)` slot was
still admitted, as before `FnMut` existed (VERDICTS-1 Q10): the one
predicate `fn_slot_admits_capture_fnmut` (`src/evaluator/utils.yo`), with the
rejection it suppressed written beside it in
`judge_capture_fnmut_at_fn_slot`. `YO_AUDIT_FNMUT=1` listed the sites it
admitted.

## Seed-gated follow-up (2026-11-02): std spells `where(V <: Escapable)` on `Rc` and `Arc` (decision 43 N3)

Decision 43 step 2's N1d (v0.2.74) adds the prelude marker `Escapable`
(`plans/backlog/REFERENCES_AND_ORIGINS.md` O10), derived from a type's
structure by the compiler, and makes a failed `where(T <: Escapable)` error
E0909. `Rc(V)` and `Arc(V)` take only an `Escapable` payload (O9), but the
prelude cannot spell that bound while the seed that compiles std does not
derive the marker: under the v0.2.73 seed every `Rc(T)` would fail. Until
then the compiler checks it itself, at the type constructor, with the text
the spelled bound reports (`_check_counted_cell_payload`,
`src/evaluator/calls/comptime_fn.yo`, over
`counted_cell_payload_not_escapable` and `escapable_bound_error`,
`src/types/utils.yo`; step-2 consultation Q6: one predicate, one message).

**Generation B (N3, once `SEED_VERSION` carries N1d, v0.2.74):** write
`where(V <: Escapable)` on `Rc`, `Arc`, `__yo_rc_cell` and `__yo_arc_cell` in
`std/prelude.yo`, then delete `_check_counted_cell_payload` and
`counted_cell_payload_not_escapable`. The diagnostics do not change: the
cli-cases and tests that pin the message keep passing. W6b's amendment of
O9/O10 (the collector's removal) is not pre-empted by either half.

**Generation B built on `vbd/v5-cells-gen-b` (v0.2.75, 2026-11-03)**, as the
last commit of V5 cells Generation B, whose edit owns the same four prelude
lines: `Rc` and `__yo_rc_cell` carry `where(V <: Escapable)`, `Arc` and
`__yo_arc_cell` carry it after their `where(V <: (Send, Sync))`, and the
compiler's check is deleted. The bound stays after W6b, which amends O9/O10
for `Rc`/`Arc` payloads and rewrites only the prose (Fable consultation #16
Q2): whichever of the two merges second writes the bound's comment, "kept
until origin propagation through counted cells; its collector reason went
with W6b (O9)".

## Seed-gated follow-up (2026-11-02): std and src read references with `.*` (decision 43 N3)

Decision 43 step 2's N1e-1 (v0.2.74, VERDICTS-13 §11 and §14) makes a
reference binding outside std and the compiler's own source read and write
its referent with `.*` (E0926 for a bare whole-value use; `yo fix
--migrate deref`), with `r.*` lowered to the C a bare `r` read was. std,
src, `scripts/`, `build.yo` and a fetched dependency keep the old reading
(`is_deref_rule_exempt`, `src/evaluator/memory_safety.yo`) because the
v0.2.73 seed that compiles them rejects `.*` on a borrow (E0920).

**Generation B (N3, once `SEED_VERSION` carries N1e-1, v0.2.74):** run
`yo fix std src scripts build.yo --migrate deref` (`YO_AUDIT_DEREF=1` sizes
it first; std's prelude alone records several hundred sites), then delete
`is_deref_rule_exempt` and the old-reading branches it guards: the
`deref_rule_applies` exemption, E0920 in `property_access.yo`, and the
recording mode's `v.*` → `v.*.*` rewrite once no exempt tree is left.

**Amended 2026-11-08 (schedule §5f decision 36):** the premise above was
wrong. A seed carrying N1e-1 still applies its own exemption, so inside std
and src the v0.2.75 seed rejects a migrated `r.*` with E0920; the branch
`vbd/deref-adoption` (migration plus deletion) cannot be built by it. v0.2.76
ships **Generation A**: inside the exempt trees a written `r.*` whose referent
is not itself dereferenceable reads the referent (a bare read keeps the old
reading; a `Deref` referent keeps the payload reading). **Generation B moves
to `SEED_VERSION` ≥ v0.2.76** (v0.2.77, first in order): the sweep, the
deletion, and the deref-through sites respelled by auto-deref member access
or an `as_ref` accessor on `Rc`/`Box`/`Arc`, never `r.*.*`. Gate for
Generation B: seed `check ./std` and `check ./src` with the v0.2.76 seed,
then the fixpoint.

**Amended again 2026-11-08 (schedule §5f decision 36, Fable consultation
#38):** Generation A decides the reading on the SPECIALIZED referent type, so
a written `a.*` on `a : &T` inside a generic std/src body reads the old way
whenever a caller makes `T` read through (`Box`/`Rc`/`Arc`, a raw pointer, a
`*` field). The v0.2.76 seed therefore cannot build Generation B's text.
**Generation B moves to `SEED_VERSION` ≥ v0.2.77** (v0.2.78, first in
order). v0.2.77 carries **PR-R** (every written `r.*` in std/src on a
read-through or type-parameter referent respelled into a form both readings
lower identically, plus `as_ref` on `Rc`/`Arc`/`Box`; oracle: the deref census
at zero with the v0.2.76 seed) and then **Generation A'**
(`deref_spelling_applies` without its referent argument: a written `r.*` in
std/src is always the reference's own deref). `--migrate deref` retires in
v0.2.79, so v0.2.77's retirement PR keeps it.

**Amended 2026-11-14 (VERDICTS-60): text v0.2.78; flip at `SEED_VERSION` ≥ v0.2.78 (v0.2.79); riders:
capture path, alias rule.** The v0.2.77 seed rejects two swept spellings that no other spelling can bridge:
`{ p : &p.* }` in an `io.async` capture list (A2, `issues/fixed/2026-11-13-the-v0277-seed-rejects-the-deref-swept-io-async-captures-of-a-reference-parameter.md`)
and `MaybeUninit.as_ptr`'s `addr_of(self.*)`, which emits invalid C. The **text** sweep lands in v0.2.78. It is
`yo fix std src scripts build.yo --migrate deref`, run with a local deletion binary as the tool, minus those
93 lines in 21 files, with the exemption kept. v0.2.78 also carries the two **riders**: the capture path
strips a written `.*` under `deref_spelling_applies`, and the inline-builtin alias rule reads `p.*` of a `&T`
parameter as `p`. The **flip** is the first PR of v0.2.79. It sweeps the held-back lines, deletes
`is_deref_rule_exempt` and its old-reading branches, and re-runs the migration over whatever was written in
between. `--migrate deref` therefore retires in v0.2.80.

**Landed (v0.2.79, the flip; `SEED_VERSION` v0.2.78).** The held-back lines are swept (the `io.async` capture
lists borrow a `&` parameter whole as `{ p : &p.* }`, `MaybeUninit.as_ptr` reads `addr_of(self.*)`, the `*T`
`Clone` returns `self.*`), the code written in std and src between the text PR and the flip is migrated with the
deletion binary, and `is_deref_rule_exempt` is deleted: `deref_spelling_applies` folds into `deref_rule_applies`,
which keeps the old reading only for compiler-synthesized code and a desugared `for`'s machinery. A fetched
dependency is judged from v0.2.79 on. The recorder keeps `is_deref_swept_tree` (a written `.*` in std, src,
`scripts/` and `build.yo` is never old source).

## Seed-gated follow-up (2026-11-02): V5 cells — `Rc`/`Arc` become views over `__yo_cell`

V5 Generation A completion (`plans/archive/VALUES_BY_DEFAULT.md` §V5 and §3.5 "Left to V5") retypes the two counted
handles and moves their constructors onto the cell, which takes the allocator itself:

```yo ignore
Rc :: (fn(comptime(V) : Type) -> comptime(Type))(newtype(_cell : __yo_cell(V)));
Arc :: (fn(comptime(V) : Type, where(V <: (Send, Sync))) -> comptime(Type))(newtype(_cell : __yo_atomic_cell(V)));
// Rc.new, and likewise Arc.new, __yo_rc_cell and __yo_arc_cell:
cell := Rc(T)(__yo_cell(T)(value, alloc));
```

The v0.2.73 seed lowers almost everything about the view; the exceptions are four gaps
(`issues/fixed/2026-11-02-a-retyped-rc-surfaces-cell-handle-view-gaps.md`):

- `dyn(...)`'s auto-box keeps only a `ref` object as the box type, so every value `dyn(...)` in src and std
  fails in the C compiler.
- A `Dyn(..., Clone)` clone calls the cell constructor without its scope argument.
- Borrow marks land on a cell header whose bits are the weak count.
- A struct with a `*Option(Rc(T))` field (an `ArrayList(Option(Rc(T)))`) is emitted before the `Rc` typedef.

**Generation A (v0.2.74, `vbd/v5-gen-a-completion`):** the compiler fixes all four. A tree-binary probe over the
retyped std is recorded in the PR.

**Generation B (v0.2.75, once `SEED_VERSION` carries Generation A):** the parked branch `vbd/v5-cells-gen-b`
(`std/prelude.yo` only; regenerate it on the tip, since the edit is the two type definitions plus the four
constructor bodies).

- Delete the scope swap in `Rc.new`, `Arc.new`, `__yo_rc_cell` and `__yo_arc_cell`, and delete the three
  `__yo_scope_ctx`/`__yo_scope_vtable`/`__yo_scope_set` externs. B2b (`plans/reference/ALLOCATOR_PLACEMENT.md` §6)
  follows.
- Migrate the tests' direct constructions `Rc(T)(v)`/`Arc(T)(v)`, which become E0405 (the field is private), to
  `Rc.new(v)`/`Arc.new(v)`.
- Add the dyn auto-box reuse test: a `dyn` over a placed `Rc` reuses the wrapper's cell.
- Correct the doc comments that say "until V5 builds cells through `__yo_cell`" (`std/prelude.yo` above
  `__yo_rc_cell`, `src/evaluator/values/dyn.yo` `_prelude_cell_constructor`, the H1 note in
  `plans/archive/STATIC_ARGUMENT_INFERENCE.md` §5).
- Re-baseline the allocation ratchet.
- The make_mut owner entry below declares its two hooks "beside `__yo_scope_ctx`"; it keeps them in that
  `extern` block after the three scope externs leave.

**Generation B built on `vbd/v5-cells-gen-b` (v0.2.75, 2026-11-03)**, regenerated on the flip frontier: the prelude
retype, the three externs, `migrate_rc_ctor.py` (205 direct constructions), the reuse row in
`tests/explicit_allocators.test.yo`. Its gate is "the v0.2.74 seed builds this tree"; the branch's STATE
(`vbd-logs/v5-cells-gen-b/STATE.md`) records the seed emulation.

## Seed-gated follow-up (2026-10-30): make_mut reuses the owner (Rc/Arc.allocator)

`Rc.make_mut` and `Arc.make_mut` place their fresh cell (another strong
handle shares the cell: a clone; only weak handles share it: a move) with
the default allocator, so a cell placed with `alloc : .Some(a)` moves to the
global heap
(`issues/questions/2026-10-29-make-mut-places-its-fresh-cell-with-the-default-allocator-not-the-old-cells.md`).
The decision (Fable consultation #7, Q2, 2026-10-30) is Rust's
`this.alloc.clone()`: the fresh cell reuses the old cell's allocator, on
both paths of both handle kinds. `Box.clone` already places through
`Box.allocator(self)`. The allocator is recorded in the cell's owner prefix,
whose layout codegen owns, so the prelude reads it through runtime hooks.
`src/env.yo` instantiates `Rc.make_mut`, so the prelude may call them only
once the seed emits them.

**Generation A (v0.2.74, `fix/rc-owner-hooks-gen-a`):** two `extern("Yo")`
scalar hooks beside `__yo_scope_of_object` in
`src/codegen/types/generation.yo`, emitted under both allocator interface
versions: `__yo_rc_owner_ctx(cell : *void) -> ?*void` and
`__yo_rc_owner_vtable(cell : *void) -> ?*void`. They return the owner
prefix's `ctx` and `vtable`, or NULL for a global cell (a NULL vtable means
the global allocator, the shape of `__yo_scope_ctx`/`__yo_scope_vtable`).
They read the `__YO_RC_TAG` bit with a relaxed atomic load: an `Arc` cell's
count is updated through `_Atomic` casts while other threads hold handles,
so a plain read on the clone path is a data race under TSan. The mutation
summary reads both as non-mutating (`_msp_extern_is_owner_read`,
`src/evaluator/effects/mutation_summary.yo`), so reading a lent handle's
owner does not count as mutating the handle.

**Generation B (v0.2.75, once `SEED_VERSION` carries Generation A):** in
`std/prelude.yo`:

- Declare the two hooks in the `extern("Yo", ...)` block beside
  `__yo_scope_ctx`/`__yo_scope_vtable`, and delete the test-local
  `extern("Yo", ...)` block that declares them in
  `tests/for_macro_borrow_user_collection.test.yo`: user code cannot
  redeclare a prelude extern.
- Add a public `allocator` to `Rc(T)` and to `Arc(T)` that mirrors
  `Box.allocator`, including its doc comment: it is spelled `Rc.allocator(h)`
  because a payload with its own `allocator` makes `h.allocator()`
  ambiguous (E0616). Rust has `Rc::allocator(&this)`. A sketch:

  ```yo ignore
  allocator : (fn(self : &Self) -> Option(Allocator))({
    // SAFETY: an `Rc` handle is the address of its live cell.
    cell := (*void)(unsafe(unsafe.cast(self, *T)));
    match(
      __yo_rc_owner_vtable(cell),
      .Some(v) => .Some(Allocator(ctx : __yo_rc_owner_ctx(cell), vtable : (*AllocatorVTable)(v))),
      .None => .None
    )
  })
  ```

- Read `owner := Rc.allocator(self)` / `Arc.allocator(self)` at the entry
  of each `make_mut`, before `__yo_rc_forget_payload`,
  `__yo_arc_release_locked` or the assignment that releases the old cell.
  The prefix does not change after construction, so no further atomics are
  needed. Pass `alloc : owner` at all four fresh-cell sites. `make_mut`
  takes no allocator parameter of its own (no `make_mut_in`).
- Tests: four counting-allocator rows (per kind × per path) in
  `tests/rc.test.yo` and `tests/arc.test.yo`. Each asserts that
  `Rc/Arc.allocator(h)` is `.Some` and the same allocator after
  `make_mut`, that two cells are live while the old handle or `Weak` lives,
  and that the count goes back to zero once both are gone. Add one row per
  kind showing that a global handle stays `.None`, and put the `Arc` rows in
  the TSan thread corpus. The two "moves the payload, not a clone, to a
  fresh cell" rows flip their expectation.
- Docs, in both languages: `EXPLICIT_ALLOCATORS.md` gains the `Rc`/`Arc`
  accessor rows beside `Box`'s and one sentence saying that `make_mut`
  keeps the allocator. `WEAK.md` and `ARC.md` get one sentence each.
- Move the question doc per `issues/README.md`'s taxonomy.

Generation B does not wait on V5: if V5 Generation A has moved `make_mut`
onto `__yo_cell` by then, the diff is the same `alloc : owner` on whatever
spelling `make_mut` has (V5 keeps the owner prefix in `__yo_cell`'s block).

## Seed-gated follow-up (2026-10-29): `Arc.make_mut` and `Arc.try_unwrap` take the uniqueness lock

`Arc.make_mut` and `Arc.try_unwrap` decide that `self` is the cell's only
handle with plain loads of the counts, so an `ArcWeak.upgrade` on another
thread can take a strong count between the check and the write or the
move-out
(`issues/fixed/2026-10-28-arc-make-mut-and-try-unwrap-race-an-arcweak-upgrade-on-another-thread.md`,
S1). The fix is Rust's: a CAS of the strong count from 1 to 0, which a
concurrent `upgrade` refuses. That CAS is a runtime primitive. `src/` does
not instantiate `Arc.make_mut` or `Arc.try_unwrap` (only `Rc.make_mut`, in
`src/env.yo` and `comptime_expect_error.yo`), but the prelude's `extern`
block names symbols that a pre-v0.2.73 seed does not emit, so the prelude
may declare and call them only once the seed emits them.

**Generation A DONE 2026-10-29 (`fix/arc-unique-lock-gen-a`):** four
primitives in `_weak_count_primitives` (`src/codegen/functions/gc_runtime.yo`),
emitted by both runtimes: `__yo_arc_lock_unique(cell) -> bool` (CAS strong
1 → 0, acquire), `__yo_arc_unlock_unique(cell)` (the count of 1 back,
release), `__yo_arc_weak_count_raw(cell) -> usize` (the weak word itself:
`__yo_arc_weak_weak_count` answers 0 for the zero strong count a lock
leaves) and `__yo_arc_release_locked(slot)` (the end of a locked cell whose
payload was moved out: the dead bit in one `fetch_or`, the free when no
`ArcWeak` is left, and the holder's handle, at `slot`, cleared to NULL so
that its own release is a no-op; an `Arc` is a copyable handle, so the
prelude cannot forget it). `tests/arc.test.yo` drives them through an
`extern("Yo", ...)` block; `tests/internal/gc_runtime_atomics.test.yo` pins
their orderings.

**Generation B (once `SEED_VERSION` carries Generation A, v0.2.73 or
later):** in `std/prelude.yo`, declare the four primitives in an
`extern("Yo", ...)` block beside `__yo_arc_weak_*`'s, and replace the two
bodies:

```yo ignore
  try_unwrap : (fn(sink(self) : Self) -> Result(T, Self))({
    // SAFETY: an `Arc` handle is the address of its live cell.
    cell := (*void)(unsafe(unsafe.cast(&self, *T)));
    cond(
      __yo_arc_lock_unique(cell) => {
        // SAFETY: the lock left a strong count of 0, so `self` is the cell's
        // only strong handle on every thread and no `ArcWeak` upgrades: the
        // payload is moved out bitwise, and the cell goes to the `ArcWeak`
        // handles as dead (freed now if there is none) without dropping it.
        payload := __yo_ptr_read(addr_of(self.*));
        __yo_arc_release_locked((*void)(addr_of(self)));
        .Ok(payload)
      },
      true => .Err(self)
    )
  })
```

```yo ignore
  make_mut : (fn(self : &mut Self) -> &mut T)({
    // SAFETY: an `Arc` handle is the address of its live cell.
    cell := (*void)(unsafe(unsafe.cast(self, *T)));
    cond(
      __yo_arc_lock_unique(cell) => {
        // The weak count is read while no upgrade can succeed. Zero stays
        // zero after the unlock: a new `ArcWeak` takes a strong handle
        // (only `self`) or another `ArcWeak`.
        cond(
          (__yo_arc_weak_count_raw(cell) == usize(0)) => __yo_arc_unlock_unique(cell),
          true => {
            // The payload moves out under the lock, the cell goes to the
            // `ArcWeak` handles as dead, and the cleared slot takes the
            // fresh cell.
            payload := __yo_ptr_read(addr_of(self.*));
            __yo_arc_release_locked((*void)(addr_of(self)));
            self = arc(payload);
          }
        );
      },
      true => {
        self = arc(self.*.clone());
      }
    );
    // SAFETY: `self` is now the cell's only handle on every thread, so the
    // write the caller makes through the projection is exclusive.
    addr_of(self.*)
  })
```

`make_mut` moves the payload out, as Rust's does, when only `ArcWeak`
handles share the cell, and clones it when the lock fails (Fable
consultation #2, verdict A3). `Rc.make_mut` moves too in the weak-only
case: `__yo_ptr_read`, `__yo_rc_forget_payload(self)`, `self = rc(payload)`.
The assignment's release takes the weak-held path with the payload's drop
cleared. Amend WEAK_AND_UNCOLLECTED_RC §3.3 to match, and drop the race sentence from
`make_mut`'s doc comment, add the issue's stress loop
(`issues/repros/2026-10-28-arc-make-mut-races-an-arcweak-upgrade.yo`) as a
row of `tests/arc.test.yo` for the TSan job, and move the issue to
`issues/fixed/`. Gate: `yo build --std-path ./std` on the new seed, `check
./src`/`./std`, `tests/arc.test.yo`, `tests/rc.test.yo`,
`tests/send_sync.test.yo`, `tests/thread.test.yo`, the TSan corpus and the
stress repro under `--sanitize thread`.

**Generation B DONE (`fix/arc-unique-lock-gen-b`, on the v0.2.73 seed):**
the two bodies above, `Rc.make_mut`'s move, the `extern` block, the stress
row, a no-clone move row per handle kind, and the issue moved to
`issues/fixed/`.

## Seed-gated follow-up (2026-11-07): a match binding named like the fused wrapper's parameter

**Generation A (this PR):** a fused await leaves the caller's match arms while
it emits the wrapper and its block
(`issues/fixed/2026-11-07-a-fused-await-reads-the-callers-match-binding-of-the-wrappers-name.md`).
The v0.2.75 seed lacks the fix, and a seed-built stage 1 is its own codegen's
output, so the tree cannot rely on it: `execute_node`'s `.Test` arm in
`src/build_runner.yo` binds `test_suite`, not `suite`, the parameter of the
`run_test_suite` it awaits.

**Generation B (once `SEED_VERSION` carries this fix):** the arm may take the
name back; delete its seed comment.

## Seed-gated follow-up (2026-11-03): no consuming match in a wrapper the compiler awaits twice

**Generation A (#1695, on the B8 value flip):** a general-lowered `match`
fused at two awaits of one task gets fresh C labels per emission
(`issues/fixed/2026-10-31-a-wrapper-whose-match-is-fused-at-two-awaits-redefines-its-c-labels.md`).
The v0.2.73 seed lacks the fix. Once `ArrayList`/`String` are values, a
consuming match over them lowers with labels, and the seed redefines those
labels wherever a wrapper holding one is awaited twice in the compiler's own
task bodies. The tree build hit two such wrappers, `remove_dir`
(`std/fs/dir.yo`, awaited twice by `remove_dir_all`) and `_read_depfile`
(`src/build_runner.yo`, awaited twice by `artifact_input_stamp`). Both now avoid
the match: `is_err()` + `unwrap_or(...)`, and `unwrap_or(...)` + `for(&lines, ...)`.

**Generation B (once `SEED_VERSION` carries #1695, v0.2.74 or later):**
restore the two `match` forms and delete their seed comments.

## Seed-gated follow-up (2026-10-28): `box` asks for its payload's alignment

**Generation A (allocator v2 Generation B, `vbd/alloc-v2-gen-b-r2`):**
codegen gains `generate_alignof`, so `align_of(T)` of a type holding an
`extern` type lowers to `_Alignof(T)`
(`issues/fixed/2026-10-28-align-of-a-type-holding-an-extern-type-never-transpiles.md`).
Under a seed without it the call stays untranspiled: `Box(T).new` asking for
`max(16, align_of(T))` poisoned the `Box(_ThreadState(unit))` specialization
`std/thread.yo` makes, and every program spawning a thread failed its C
compile (measured 2026-10-28 with v0.2.71). Until the seed carries the fix,
a std generic that the compiler's own `src/` instantiates over such a type
must not call `align_of` on it. `Box(_ThreadState(unit))` is one, so `box`
asks its allocator for alignment 16. The containers' `align_of(T)` is safe:
`src/` holds no container of such a type, which the seed build proves.

**Generation B (once `SEED_VERSION` carries the fix, v0.2.73 or later):**
`Box`'s layout PR (`plans/reference/ALLOCATOR_PLACEMENT.md` "Related: `Box`'s
layout") already asks for the payload's alignment, reading it without
`align_of`: `Box(T)._align()` is `size_of(_BoxAlignProbe(T)) - size_of(T)`.
Once the seed carries the fix, `_align()` becomes `align_of(T)` and
`_BoxAlignProbe` goes.

## Seed-gated follow-up (2026-10-24): a cli-case for the borrow-spelling migration over a lexer error

`_raw_parse_or_none` (`src/main.yo`) calls `Parser.new(src, file, local_exn)`,
a type-qualified method call. Until the fix in
`issues/fixed/2026-10-23-an-unwind-through-a-method-call-is-not-caught-by-the-frame-that-installed-the-handler.md`,
codegen did not catch a lexer error's throw there, so `yo fix <dir>
--migrate borrow-spelling` exited rc=0 with no output and skipped every later
file. The fix reaches the compiler's own C one generation later: CI's
`gates_fast.sh` scores the cli-cases with the seed-built stage-1, which still
shows the no-op. Measured 2026-10-24 with v0.2.68.

**Generation B (once `SEED_VERSION` carries the fix, v0.2.69 or later):** add
`tests/cli-cases/fix-migrate-borrow-spelling-lexer-error`: a fixture
directory with one well-formed file and one holding `x := "abc;`, and the cmd
`fix . --migrate borrow-spelling --dry-run`. The golden is rc=1,
`fix: <file> does not parse; skipped` and the summary line ending in
`1 file(s) did not parse`.

## Seed-gated follow-up (2026-10-22): `drop_in_place` at std's raw-slot sites

`drop_in_place(p : *(T))` (`std/prelude.yo`, Rust's `ptr::drop_in_place`;
maintainer decision 2026-10-21) is a function, so a destructor that destroys
its elements through it makes a call. A call's deferred drops ran between the
call and its unwind check, and a destructor's own call cleared
`__yo_effect_escaped` there, losing the unwind
(`issues/fixed/2026-10-22-an-unwind-is-lost-when-a-temporary-dropped-after-the-call-runs-a-destructor-that-calls-a-function.md`).
The tree's codegen saves the flag before those drops and merges it back after
them (`flag | saved`, `generate_call_deferred_drops`), but the seed compiles the compiler: with
`ArrayList._free_elements` calling `drop_in_place`, the v0.2.67-seed-built
compiler lost unwinds in its own parser (`yo fmt --check
src/evaluator/context.yo` crashed on a null `AstExpr`; `tests/async_await.test.yo`
and `tests/deref_auto.test.yo` lost expected diagnostics). Measured 2026-10-22.

**Generation A DONE 2026-10-22 (`feat/drop-in-place`):** the codegen fix,
`drop_in_place` in the prelude, and `Box`'s `Drop` moved to it (that
destructor already called `_box_owner_of`, so it gains no first call).

**Generation B (once `SEED_VERSION` carries Generation A):** move the ten
remaining `___drop(ptr.*)` raw-slot sites to `drop_in_place(ptr)`:
`std/collections/array_list.yo` (`_free_elements` and both `drain` arms),
`std/collections/hash_map.yo` (`retain`, `clear`, `Drop`),
`std/collections/deque.yo` (`Drop`) and `std/sync/channel.yo` (both `recv`
forms, `Drop`). Gate: `yo build --std-path ./std` with the new seed, then
`yo fmt --check src/evaluator/context.yo` with the built binary (the crash
canary) and `tests/async_await.test.yo`, `tests/deref_auto.test.yo`,
`tests/collections/*.test.yo`, `tests/sync/channel.test.yo`.

**Generation B DONE 2026-10-28** on the v0.2.72 seed (which carries
Generation A): the seven remaining sites moved — `ArrayList._free_elements`
and both `drain` arms, `HashMap.retain`/`clear`/`Drop`, `Deque`'s `Drop`.
`Channel`'s `Drop` already called `drop_in_place`, and its two `recv` forms
no longer drop in place: #1584 made them move the value out with
`__yo_ptr_read`. `___drop` now appears in `std/` only inside
`drop_in_place` itself.

VERDICTS-70 row 15 (v0.2.82, on the v0.2.81 seed) put `drop_in_place`'s body
on the `__yo_drop_in_place` intrinsic and deleted `___drop` as a spellable
builtin: the compiler's own drop is `__yo_drop`, accepted only in code the
compiler synthesizes.

## Seed-gated follow-up (2026-10-17): a generic derive over a container of its parameter

`derive(generic(A : Type), where(A <: Clone), T(A), Clone)` failed with
`No method "clone" on Option(A)` when a field's type was a generic container
of `A`: the deferred trial of the generated body cannot see a conditional
impl on an abstract instantiation, and the trial re-raised every failure in
auto-generated code
(`issues/fixed/a-generic-derive-cannot-clone-a-field-whose-type-is-a-generic-container-of-its-parameter.md`).
A seed without the fix fails to evaluate a prelude that uses such a derive.

**Generation A DONE 2026-10-17:** the deferred generic trials leave that
class out (`hard_swallow_diagnostic_in_generic_trial`), and
`tests/derive.test.yo` uses the shape. `std/` does not.

**Generation B DONE 2026-10-18** on the v0.2.65 seed (which carries
Generation A, #1437):
- `IterPeekable(I, A)` (`std/prelude.yo`) takes its conditional `Clone`:
  `derive(generic(I : Type, A : Type), where(I <: Clone, A <: Clone), IterPeekable(I, A), Clone)`.
  Gate verified with the actual v0.2.65 seed bundle: `yo build --std-path ./std
  --cc zig`, rc=0 (`--cc zig` because this box's default GCC 15 errors on an
  exhaustive-enum-switch fallthrough under `-Werror=return-type`; CI's clang
  does not — a separate hardening item, not a seed defect). The seed also
  compiles + runs a Clone-of-a-peekable probe (element Clone-but-not-Copy,
  inner Clone-but-not-Copy).
- **The matching `Copy` derive: DONE 2026-10-20** on the v0.2.66 seed
  (`git tag --contains 9e7c6f9b7` = v0.2.66: the seed carries #1466's
  `_first_non_copy_part` fix,
  `issues/fixed/2026-10-17-a-generic-copy-impl-rejects-a-field-that-is-a-conditional-copy-container-of-its-parameter.md`).
  `IterPeekable(I, A)` takes
  `derive(generic(I : Type, A : Type), where(I <: Copy, A <: Copy), IterPeekable(I, A), Copy)`
  after its `Clone` derive. The v0.2.65 seed rejected this derive (measured
  2026-10-18); the v0.2.66 seed accepts it: `yo check` and `yo test
  tests/iterator_combinators.test.yo --std-path ./std` with the seed pass, and
  `yo build --std-path ./std` with the installed v0.2.66 seed (`yo 0.2.66`)
  builds the tree: rc=0, 440.7 s, max RSS 3.4 GB (Mac Mini M4, 2026-10-20). `tests/iterator_combinators.test.yo`
  ("iter.peekable is Copy exactly when its inner iterator and element are")
  fails against the previous prelude (`comptime_assert` "Copy inner, Copy
  element") and passes with it.

## Seed-gated follow-up (2026-10-14): the standard streams stop tracking an offset

**Generation A** (fix/io-current-offset-sentinel): every runtime's read and
write entry point (`__yo_async_read_start`, `__yo_async_write_start`,
`__yo_sync_write`, on macOS, Linux epoll and io_uring, Windows and wasm)
treats offset `u64.MAX` as the descriptor's own file position:
`read(2)`/`write(2)` instead of `pread`/`pwrite`. Pinned by
`tests/sys/seek.test.yo` ("offset u64.MAX reads and writes at the
descriptor's own position").

**Generation B DONE 2026-10-15** on a v0.2.63 seed (which carries
Generation A, #1376): `std/io/stdio.yo`'s `Stdin`/`Stdout`/`Stderr` pass
`u64.MAX` and dropped their `_offset` field, so every handle, `stderr`
redirected onto the same file and libc's flushed `stdout` share the kernel's
position. The module doc's "pick ONE writer per stream" warning went; what
stays documented is that `std/fmt`'s libc buffer flushes on its own schedule.
Pinned by `tests/io/stdio_redirect.test.yo`, which redirects the test
process's own 0/1/2 onto a temp file with `dup2` (Command's `Stdio` has no
to-a-file mode). Closed
`issues/fixed/stddoc-io-stdio-handles-write-positionally-and-clobber-redirected-output.md`.

## Seed-gated follow-up (2026-10-13): the `Index`/`IndexMut` split (VALUES_BY_DEFAULT V2b)

**Generation A** (feat/vbd-v2b-index-mut): the compiler accepts projection
results (`-> &T` / `-> &mut T`, decision 24) and dispatches the subscript
through either `index` shape. Writes go through `index_mut` when the read
resolved to a projection. The as-built note is in `plans/archive/VALUES_BY_DEFAULT.md`
V2b.

**Generation B (once `SEED_VERSION` ≥ the release carrying Generation A):**
v0.2.59 rejects `-> &T` ("A function cannot return a borrow"), and the seed
evaluates `std/prelude.yo` when it builds `src/`, so none of this can land
before then:
- the prelude's `Index` becomes `index : (fn(self : &Self, idx : Idx) ->
  &Self.Output)`;
- `IndexMut(Idx)` is added (`Output : Type`, `index_mut : (fn(self : &mut
  Self, idx : Idx) -> &mut Self.Output)`), and so is `IndexUncheckedMut`
  (`index_unchecked_mut`), the unchecked-write twin, with `IndexUnchecked`
  kept as the read half;
- every impl splits: `Array(T, N)` (prelude), `ArrayList` (with its
  `IndexUnchecked`), `Deque`, `LinkedList`, `HashMap`, `BTreeMap` and
  `JsonValue` (`Index(String)`, `Index(usize)`);
- `String` gains `Index(usize)` with `Output : u8` and no `IndexMut`;
- the dispatch keys `index`/`index_mut` on the prelude traits instead of the
  method names;
- `tests/index.test.yo` moves its local `VIndex`/`VIndexMut` cases onto the
  prelude traits.

**Generation B DONE in #1361** (v0.2.63; `plans/archive/VALUES_BY_DEFAULT.md` V2b):
the prelude `Index`/`IndexMut` and `IndexUnchecked`/`IndexUncheckedMut` have
the projection shapes, every std impl is split, and `String` has a read-only
byte index.

## Seed-gated follow-up (2026-10-12): `src/` moves back to the unique `Box`

`plans/archive/VALUES_BY_DEFAULT.md` §6 V1 step 2. Generation A
(`feat/vbd-v1-step2-box`) added the unique `Box(V)` to the prelude and the
compiler support behind it: `b.*` as the payload place, patterns through it,
the GC walk (and the isolated-transfer walk, deleted since), the niche. The prelude half is plain std Yo the v0.2.59
seed lowers, but the seed rejects `b.*` on a `Box` (E0406), so `src/` cannot
use one yet.

**Generation B (once `SEED_VERSION` carries Generation A):**
- move `Option(Rc(Self))` → `Option(Box(Self))` for
  `is_owning_the_same_rc_value_as` on `Variable`, `CapturedVariable`,
  `SuspensionCapturedVariable` and `EffectCapturedVariable`;
  `Option(Rc(Token))` → `Option(Box(Token))` for `consumed_at_token`;
  `Rc(FuncMeta)` → `Box(FuncMeta)`; `ArrayList(Rc(Self))` in
  `src/doc/model.yo`; the verifier's local cells (`src/verifier/vc.yo`).
  `Rc(FuncValData)` stays `Rc` (`strip_proved_ensures_asserts` writes through
  it);
- give each non-last-use copy of those fields a `Box.clone(...)` or a move:
  `src/env.yo`, `evaluator/exprs/assignment.yo`,
  `evaluator/builtins/va_start.yo`, `codegen/exprs/async.yo`,
  `evaluator/types/synthesizer.yo`; the hop loop in
  `evaluator/exprs/runtime.yo` (and its twin in
  `evaluator/effects/mutation_summary.yo`) gets a re-pointed borrow.

**Generation B DONE in #1354** (v0.2.63), as built rather than as listed. The
verifier's local cells are the unique `Box`. The ref-handle owner chains and
`consumed_at_token` drop their cell entirely (`Option(Self)`,
`Option(Token)`). `FuncMeta` and `DocModule` stay `Rc` (V1 Step 2's "as
built" in `plans/reference/VALUES_AND_OWNERSHIP.md` says why).

## Seed-gated follow-up (2026-10-06): local borrows (VALUES_BY_DEFAULT V3)

**Generation A DONE 2026-10-06** (feat/vbd-local-borrows): the compiler
accepts `imm(y) := place` and the re-points `imm(cur) = place` /
`mut(cur) = place`, and enforces last-use live ranges, place-based
exclusivity (E0911) and the function boundary (E0912: `return(<a place
rooted at the borrow>)` and a body-tail yielding one are rejected) for
every local borrow, `inout(y) :=` included.

**Generation B (once `SEED_VERSION` ≥ the release carrying Generation A):**
nothing to flip. `std/` and `src/` may then write `imm(y) :=` and re-points
(a seed without them rejects `imm(y) :=` as "not supported yet" and
evaluates `mut(cur) = place` as a call of an unknown `mut`). No `std/` or
`src/` site uses a local borrow today, so the new exclusivity rules need no
migration there.

**Gate open since v0.2.54** (it carries #1255). Nothing flips. Decision 42
has since respelled the forms (`y := &place`, `cur = &mut place`).

## Seed-gated follow-up (2026-10-01): `ArrayList.push` states its elements

**Generation A DONE 2026-10-01** (`feat/verifier-for-produced`,
`issues/fixed/a-quantified-ensures-is-spliced-as-a-runtime-assert.md`): the
compiler splices only a runtime-checkable `ensures`; a clause that quantifies
or calls a `ghost_fn` is proof-only. Measured with the v0.2.48 seed: the seed
splices every `ensures` of a non-verify-target module, so a `forall` in
std's `push` makes every program that pushes fail with `ghost-only builtin`
(`YO_STD=<tree>/std yo compile` of a three-line `push` program). The CI jobs
that compile with the seed and the tree's std (the FV job, the seed-with-tree-std
build) would all go red. So `push` keeps only its length clause, and the
fixtures that need its elements (`dml_append_seq`, `dml_sorted_insert`,
`for_produced`, `lemma_member_frame` and their twins) call a local `assumed()`
`push_at_end` that states them. A verify target's own `ensures` is not
spliced by the seed.

**Generation B DONE**, re-landed 2026-10-04 on a v0.2.50 seed.
- **First landing:** #1128 on a v0.2.49 seed. It was reverted in #1170,
  because the clause compares elements with `==`. The call-site contract
  instance threw E0610 for an element type without `Eq`, and the seed-run
  verify sweep went red on `src/parser.yo` and `src/expr.yo`.
- **Why it works now:** #1166 drops such an ensures clause at that call,
  and v0.2.50 is the first seed that carries it.

`push`'s `ensures` carries
`forall(k : usize, (k < self.len()) ==> (self(k) == cond((k == old(self.len())) => value, true => old(self)(k))))`.
The fixtures' `push_at_end` wrappers are gone (back to `out.push(x)`), and
`docs/*/FORMAL_VERIFICATION.md` §Sequences over lists no longer says "until
the seed".

## Seed-gated follow-up (2026-09-30): `build.verify` in `std/build.yo`

**Generation A DONE 2026-09-30** (issues/fixed/verify-by-default-for-a-project.md):
the compiler carries `__yo_build_verify(name, root, mode, strict)` — a
`BuildVerifyConfig` in the build registry, a `Verify` DAG node, and
`run_verify_step` in `src/build_runner.yo`, which runs `yo verify <root>
--verify-mode <mode> [--strict]` in the child the way a test suite runs
`yo test`. `std/build.yo` gained only the seed-safe `StepKind.Verification`
variant; a build file calls the builtin directly and wraps the Step itself —
cli-case `build-verify-dry-run`, docs `docs/*/BUILD_SYSTEM.md` § Verification
steps.

**Generation B DONE 2026-10-01** (SEED_VERSION v0.2.47 carries the builtin): the
wrapper below is in `std/build.yo`, and the cli-case, both `BUILD_SYSTEM.md` and the
workflow cheatsheet use `build.verify`. The original instruction was: add the
friendly wrapper to `std/build.yo` after `export(doc);` — it was written and
parked here because the seed evaluates `std/build.yo` and fails E0401 on the
unknown builtin (measured 2026-09-30 with v0.2.46: every wrapper shape fails,
a plain body included):

```yo
// ── Verification ─────────────────────────────────────────────────────
/// The mode a `build.verify` step runs its target files in (the same two
/// modes `Pragma.Verify` / `Pragma.VerifyOrAssert` select per file, see
/// docs/en-US/FORMAL_VERIFICATION.md §Modes).
VerifyMode :: enum(
  /// `verify`: every obligation must be proved; a refuted, unproven or
  /// outside-subset contracted function fails the step.
  Verify,
  /// `verify+`: a refutation fails the step; an unproven obligation keeps its
  /// runtime assert and warns.
  VerifyOrAssert
);
export(VerifyMode);
/// Configuration for a verification step.
VerifyConfig :: struct(
  /// Step name (e.g., "verify").
  name : comptime_str,
  /// Root source file or directory to verify (every `.yo` file under it).
  root : comptime_str,
  /// Verification mode (default: `Verify`).
  (mode : VerifyMode) ?= VerifyMode.Verify,
  /// Pass `--strict` (a vacuous `ok` with zero obligations fails, see
  /// docs/en-US/FORMAL_VERIFICATION.md §Strict mode).
  (strict : bool) ?= false
);
export(VerifyConfig);
/// Register a verification step: `yo build <name>` runs `yo verify <root>`
/// with the pinned Z3. Returns a Step for dependency wiring. This is the
/// project-level "every build proves my contracts" switch; `yo check` stays
/// solver-free by design.
///
/// ## Examples
///
/// ```yo
/// build :: import("std/build");
///
/// proofs :: build.verify({ name : "verify", root : "./src" });
///
/// install :: build.step("install", "Build all artifacts");
/// install.depend_on(proofs);
/// ```
verify :: (fn(comptime(config) : VerifyConfig) -> comptime(Step))({
  mode_str :: match(config.mode, .Verify => "verify", .VerifyOrAssert => "verify+");
  __yo_build_verify(config.name, config.root, mode_str, config.strict);
  Step(name : config.name, kind : StepKind.Verification)
});
export(verify);
```

Then point the cli-case fixture and both `BUILD_SYSTEM.md` at `build.verify`,
and drop the Generation-A paragraphs there and in the workflow cheatsheet.

## Seed-gated follow-up (2026-09-12): `build.manifest` in `std/build.yo`

**Generation A DONE 2026-09-12** (plans/archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md
§4.1): the compiler carries `__yo_build_manifest_field(field)`, a comptime
string builtin answering from the build registry's `manifest_fields`, which
`src/build_runner.yo` fills from the project's `yo.toml` `[package]` table
before it evaluates `build.yo` (`name`, `version`; an absent field and every
field outside a build read as `""`). A build file calls the builtin directly
today — cli-case `build-manifest`.

**Generation B DONE 2026-10-20** on the v0.2.66 seed, with one change of
spelling: `build.manifest()`, a function, instead of the planned module-level
`manifest :: Manifest(...)` value read as `build.manifest.name`.

- **Why not the value (measured with the v0.2.66 seed):** `std/build.yo` is
  evaluated once per `yo build`, and `_evaluate_dependency_builds` evaluates a
  dependency's `build.yo` after the project's with no `mm_reset()` between
  them. A value keeps the fields of the first build file: a path dependency
  whose `build.yo` named its library `build.manifest.name` got the PROJECT's
  name (`Error: dependency "mathlib" defines no artifact "mathlib"`). The
  builtin called directly, and the function, read each build file's own
  `[package]` table.
- **As built:** `std/build.yo` exports `Manifest` (`name`, `version`) and
  `manifest :: (fn() -> comptime(Manifest))(...)`. The cli-case
  `build-manifest` reads `build.manifest()`; the new cli-case
  `build-manifest-in-dependency` pins the dependency case (it fails with the
  value spelling). `docs/*/BUILD_SYSTEM.md` document it under `[package]`.
  `yo build --std-path ./std` with the installed v0.2.66 seed (`yo 0.2.66`)
  builds the tree, which evaluates the new `std/build.yo`: rc=0, 440.3 s, max
  RSS 3.6 GB (Mac Mini M4).

## Seed-gated follow-up (2026-10-03): `JoinHandle.join` at the three hand-rolled wait loops

**Generation A DONE 2026-10-03** (`plans/archive/ASYNC_IO_API_AUDIT.md` A1): the runtime
emits `__yo_join_wait_new` / `__yo_join_wait_add`, `std/async` declares them,
`JoinHandle.join(io)` and the future-shaped combinators are built on them, and
`tests/async/combinators.test.yo` proves them from inside a task under the
tree binary. **Generation B DONE 2026-10-04** (#1167, on the v0.2.50 seed, which carries the
primitive): replace the `is_finished()` + awaited `yield` loops with
`io.await(h.join(io), io)` / `io.await(timeout(...), io)` at
`std/http/client.yo` (`_fetch_deadline`, on the compiler's import path through
`src/version_cache.yo` and `src/verifier/z3.yo`), `std/process/command.yo`
(`output`'s stderr drain) and `src/build_runner.yo` (the scheduler's wait).
Failure mode if early: LOUD — the seed's runtime has no `__yo_join_wait_new`,
so stage 1 fails to link.

**Generation B of #1167's generic-wrapper substitution fix DONE 2026-10-20**
on the v0.2.66 seed (the gate was `SEED_VERSION` ≥ v0.2.51): `timeout`'s tail
in `std/async/index.yo` is a bare `match` again instead of the typed `out`
local. With the v0.2.50 seed it broke stage 1, because std/http's `timeout`
call is compiled into the compiler
(`issues/fixed/a-generic-io-async-body-ending-in-a-bare-variant-match-gets-a-second-c-result-type.md`);
`yo build --std-path ./std` with the installed v0.2.66 seed (`yo 0.2.66`)
builds the tree (rc=0, 438.7 s, max RSS 3.6 GB, Mac Mini M4), and `tests/async/combinators.test.yo` passes under the seed and the
seed-built binary.

## Seed-gated follow-up (2026-08-27): `Command.current_dir`

**Generation A DONE 2026-08-28:** the runtime emits
`__yo_async_spawn_start_cwd(file, argv, envp, stdin, stdout, stderr, cwd)` on
all platforms (posix `posix_spawn_file_actions_addchdir_np`, weak-linked so an
older libc reports ENOSYS; Windows `CreateProcessW` lpCurrentDirectory; wasm
stub) and the 6-argument `__yo_async_spawn_start` std declares is a wrapper
passing NULL. Proven by tests/process/command.test.yo under the fresh binary.
**Generation B DONE** (as built, `std/sys/process.spawn_cwd` beside `spawn`
rather than a `cwd` parameter on `spawn`): `__yo_async_spawn_start_cwd` is
declared in std/sys/externs.yo and `Command.current_dir(path)` is public API,
tested in `tests/process/command.test.yo`.
**The later generation DONE 2026-10-20** on the v0.2.66 seed (its runtime has
emitted `__yo_async_spawn_start_cwd` since v0.2.20): `std/sys/process.spawn`
calls `__yo_async_spawn_start_cwd(..., .None)`, std no longer declares the
6-argument `__yo_async_spawn_start`, and the inherit-cwd wrapper is deleted from
the POSIX, Windows and wasm runtimes (`src/codegen/async/runtime_io_*.yo`).
`yo build --std-path ./std` with the installed v0.2.66 seed (`yo 0.2.66`)
builds the tree: rc=0, 426.4 s, max RSS 4.5 GB, Mac Mini M4 (the seed compiles
std's spawn against ITS runtime, which has both symbols).

- **`__yo_build_doc`'s dead `include_deps` slot (B13, 2026-09-12):**
  `DocConfig.include_deps` was write-only and is gone from `std/build.yo`, but
  the call still passes a literal `false` in argument slot 5 because the seed's
  `__yo_build_doc` requires ten arguments. Once `SEED_VERSION` carries the
  nine-argument builtin, drop the literal from `std/build.yo` and the slot from
  `evaluate_yo_build_functions`. Failure mode if early: LOUD (`build.doc`
  reports too few arguments while the seed evaluates the build file).
  **Not actionable (2026-10-20):** the nine-argument builtin was never built.
  The tree's `evaluate_yo_build_functions` still requires ten arguments
  (`__yo_build_doc expects 10 arguments`) and reads slot 5. A Generation A
  that accepts nine has to land and ship first.

- **`TestSuite.verbose/bail/parallel` (B13, 2026-09-12):** `std/build.yo` passes
  seven arguments to `__yo_build_test`; `_build_require_args` is a MINIMUM
  check, so the seed's four-argument builtin ignores the extra three and the
  suite simply runs with the old hard-coded defaults under a seed build.
  Nothing to schedule — recorded so the silent degradation is not mistaken for
  a regression when a seed-built binary runs `build test`.

- **Hasher defaults (D3.9, 2026-08-28):** `std/hash.yo`'s `SipHasher13` spells
  out every `write_*` because the v0.2.19 seed miscompiles `inout(self)` trait
  defaults (C43, issues/fixed/trait-default-inout-self-bound-by-value.md) and
  the compiler's own maps run this hasher. Once the seed carries C43 the
  overrides are an optimisation only — nothing to collapse, but a NEW std
  hasher may then rely on the defaults. Failure mode if violated: SILENT (the
  built compiler hangs in `__yo_main_module_init`).

- **`HashMapError.KeyNotFound` / `HashSetError.ElementNotFound` deletion (§6,
  2026-08-29):** dead by design (lookups return `Option`), but removing them
  makes the two enums structurally identical, which the v0.2.19 seed conflates
  (issues/fixed/structurally-identical-error-enums-in-two-generic-impls-collide.md,
  fixed in the tree). `src/codegen/chunk_assembly.yo` imports BOTH collections,
  so `yo build` under that seed would hit the collision. Apply the trim once
  the seed carries the fix; failure mode if early: LOUD (`Type mismatch for
  type member "error"` in `HashSet._resize`). **DONE in #374** (v0.2.21;
  first landed as #370, reverted by #371): neither variant exists in
  `std/collections/`.
