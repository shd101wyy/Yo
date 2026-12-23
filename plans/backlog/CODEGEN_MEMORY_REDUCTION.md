# Codegen memory reduction — audit and implementation plan

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** One status: PAUSED since 2026-10-03; the "Status: ACTIVE" line below is old. The compile ratchet is a 5,945,536 kB cgroup peak at v0.2.92 (`scripts/bootstrap/memory-ratchet.tsv`; #2646 raised it from 5,410,436 kB, with no single step), not 4.59 GB, and §5's target (below 2.0 GB) is far off. Open and not built: §6.1's ExprInfo slimming, the collect-time specialization environments and the records' flat side array; §3 lever 1's keep-set pass, lever 2 (release per-function evaluator facts after emission) and lever 3's per-chunk streaming. Lever 2's `g_macro_expansions` is `g_lowerings`; `src/expr_info.yo` is `src/expr-info.yo`.
>
> **Trued 2026-11-07 (plans audit after VBD):** PAUSED 2026-10-03; re-checked 2026-11-07. The levers through §6.1 are recorded here; every number predates VBD (the compile ratchet is now a 4.59 GB cgroup peak, #1742). The open levers (ExprInfo slimming, collect-time spec envs, the records' footprint, lever 1's keep-set purge) are inputs to the post-VBD compiler-performance phase (`POST_VBD_PLAN.md` phase P-PERF), which re-baselines first and then absorbs this doc and `EVALUATOR_MEMORY_REDUCTION.md`.

**Status: ACTIVE, opened 2026-09-29.** This picks up where
[`EVALUATOR_MEMORY_REDUCTION.md`](EVALUATOR_MEMORY_REDUCTION.md) paused (§8
there). That campaign cut what `check` retains to 970 MB. This one covers what
`compile` holds on top of it: the evaluator state kept alive for codegen, and
codegen's own working set.

Status as of 2026-10-02:
- **Phase 0's instruments are in** (§0.1–§0.3, §0.6): `--profile` phase
  memory and `profile: mark` lines.
- **Landed levers** (#1041, merged 2026-09-30):
  - lazy `HashMap` (§0.4);
  - copy-on-write frame lists (§0.5);
  - emit's C sections with in-place truncation (§0.6);
  - the code spill (§0.10);
  - shared `[[name]]` path collections (§0.11).

  Together `compile` goes 3,284 → **2,676 MB** on mimalloc (−18.5 %) and
  `check` 971 → ~937 MB, with fewer instructions and byte-identical C (#1041).
  Re-measured after rebasing onto develop `0de5877fb` (explicit allocators
  landed in between; same input tree, stage-2, mimalloc): `compile`
  3,417 → **2,808 MB** (−17.8 %), `check` 1,011 → 966 MB, instructions
  109.45 G → 108.63 G (−0.75 %, `check src/types/intern.yo`), C identical.
- **Lever 4, the overload-trial clone purge (§0.12, #1054):** `compile`
  2,807 → **2,707 MB**, `check` 966 → 909 MB, C identical.
- **Measured and rejected:** env interning (§0.7), per-function env
  release (§0.8), a bigger snapshot ring and adopt-time env reuse (§0.12).
- **Env-free codegen (§6): measured and rejected in its drop-at-emit form.**
  - Dropping every recorded env at the start of emit, with no records at
    all, lowers `compile`'s max RSS only 2,692 → 2,656 MB.
  - With mimalloc told to purge immediately, the same drop lowers it
    2,685 → 2,611 MB.
  - The records it would need cost more than that: +316 MB measured with a
    partial record set.

  Memory freed after evaluation only offsets what collect and emit still
  allocate. The 746 MB matters only if evaluation stops retaining it (§6,
  "What would work").
- **`fetch_package`'s emit transient (§0.7) is gone** since #1018's
  single-pass lowering: the deferred-async-blocks mark moves 2,622 → 2,624 MB.
  Develop `29bf728b4` compiles itself at **2,692 MB** max RSS.
- **Phase 4 Design 1 of the evaluator plan: implemented and rejected
  (2026-10-01)**, on branch `mem/phase4`. Specializations evaluate the
  original body under a spec that owns its nodes. `spec_key` keys only that
  body's ids, so foreign evaluation keeps its keys. About 45 body readers
  enter the FuncVal's spec.
  - Retained cloned nodes went 1,501,935 → 1,110,984.
  - `compile` went 2,688 → 2,672 MB (−16), `check` 918 → 914 MB.
  - Instructions went up 1.55 % (96.95 G → 98.46 G on
    `check src/types/intern.yo`): the owned-id probe on every table access.
  - The plan's "1.43 M cloned nodes" counted every `clone_expr_fresh_ids`
    call. Most of those clones are transient trial, CTFE and where-clause
    clones. Only ~391 K were retained specialization bodies, so the lever is
    small and costs speed.
- **Lever 5, scope-exit env release (§6.1, 2026-10-02):** env-free codegen
  steps 2–4 as built. Each function body's recorded envs are released when it
  finishes evaluating, and codegen answers from records. `compile`
  2,895 → **2,484 MB** (−14.2 %, develop `e66b53c5f`), C identical. It is on by default;
  `YO_SCOPE_RELEASE=off|shadow` are the A/B and verification knobs.
- **Next** (§6.1 "Open"): the 2.0 GB target is ~480 MB away. Candidates are
  ExprInfo slimming, releasing collect-time specialization envs, and the
  records' own footprint.

Prior art: [`archive/BUILD_ON_8GB_MACHINES.md`](../archive/BUILD_ON_8GB_MACHINES.md),
closed 2026-09-26. It found that compile's excess over `check` was the shared
`ExprInfoTable`, not codegen, and dropped executed CTFE clones from it
(−1.56 GB). Its residual, the call-overload trial clones (176 MB), is still
open here.

## 0. Baseline (measured 2026-09-29)

Stage-2 compiler built from develop `af62bdb28` (mimalloc, `--optimize 2`),
`compile src/main.yo --skip-c-compiler --emit-c --profile`, with RSS sampled
every 0.5 s from `/proc`:

| phase (`--profile`) | wall | RSS at the end of the phase |
| --- | --- | --- |
| prelude + parse | 1.4 s | — |
| entry module evaluation | 171 s | ≈ 2.65 GB |
| codegen: collect | 22 s | ≈ 2.85 GB |
| codegen: emit | 149 s | ≈ 3.07 GB, **peak 3.25 GB at 343 s** |
| write C | 0.2 s | — |

The same compiler peaks at **0.97 GB on `check src/main.yo`**. So:

- **≈ 1.7 GB is evaluator state that `compile` keeps and `check` does not.**
  In `compile`, every module writes its per-expression metadata into one
  process-lifetime table (`g_shared_expr_info_table`,
  `src/module_manager.yo`), so codegen can read any function's metadata. In
  `check`, each module's table dies with the module's walk. The codegen-only
  side tables (`set_codegen_tables_enabled`, evaluator plan §0.21) are also
  on only in `compile`.
- **≈ 0.6 GB is codegen's own increment** (collect + emit).

The CI ratchets (`scripts/bootstrap/memory-ratchet.tsv`):
- `compile_src_main_peak_kb` = 3,527,328 kB, the cgroup peak of
  `compile src/main.yo` including the C compiler under an 8 GB no-swap limit;
- `check_src_main_max_rss_kb` = 1,071,836 kB.

Leads from an exit holder census of `compile`. It was taken at teardown,
after the shared table was released, so these are not peak attributions:
- `g_emission_occurrence` holds 477,813 entries;
- `g_method_callee_values` and `g_method_callee_types` hold 126 K and 120 K
  entries (evaluator-written, codegen-read);
- 38,494 `Pattern` objects are unreachable, with as many external references
  (`R 38488 38488 Pattern`). That is either a leak or a census blind spot for
  `ArrayList(Arm)` element buffers, and step 0.4 settles it.

### 0.1 Phase 0 step 1 in use (2026-09-29)

`--profile` now prints `profile: memory <phase> rss=…MB table=…` (step 1).
Stage-2 of this branch (`dda139de0`), compiling the develop `b6b828772` tree
(`compile src/main.yo --skip-c-compiler --emit-c --profile`). **glibc
malloc, not mimalloc**: it was built in a worktree without `vendor/mimalloc`,
where `--allocator mimalloc` fell back silently (a hard error since 2026-10-24,
`issues/retired/explicit-allocator-mimalloc-falls-back-to-malloc-when-vendor-is-missing.md`):

| end of phase | RSS | shared-table entries |
| --- | --- | --- |
| prelude evaluation | 77 MB | 28,624 |
| entry module evaluation | 2,970 MB | 2,872,263 |
| codegen: collect | 3,157 MB | 2,937,610 |
| codegen: emit | 3,324 MB | 2,937,610 |
| write C | 3,328 MB | 2,937,610 |

- Max RSS: **3,526 MB**. That is higher than §0's 3.25 GB because both the
  tree and the compiler are newer; this is the baseline from here on.
- The peak falls between phase boundaries, about 200 MB above the end of
  emit. Something transient, around the final C text assembly, is the
  real peak, and step 2's census has to catch it there.
- Codegen adds 65 K table entries. The 2.87 M entries at the end of
  evaluation are the population lever 1 works on.

### 0.2 Lever 1's upper bound, measured (Phase 0 step 3, 2026-09-29)

Three runs of the same stage-2 (`dda139de0` + the probe) on the same tree:

| run | what | RSS end of collect / emit | max RSS |
| --- | --- | --- | --- |
| A | `YO_CODEGEN_READS=1`: log every key codegen reads | — | 3,561 MB |
| B | `YO_CODEGEN_KEEP=<A's keys>`: drop every entry A never read, before collect | 3,269 / 3,386 MB | 3,829 MB |
| C | plain | 3,157 / 3,320 MB | 3,525 MB |

- Codegen looked up 3,088,597 distinct keys, more than the table's
  2,937,610 entries, because the lookups include misses.
- B dropped **977,569 entries (33 %)**, leaving 1,960,041, and its C is
  **byte-identical** to A's and C's, so the drop is safe.
- It barely saves anything. B's collect-end RSS carries about 110 MB of
  probe overhead (3 M key strings and a set). Net of that, B grew 117 MB
  during emit against C's 163 MB: about 46 MB saved, at most.

The unread entries' `ExprInfo`s are mostly still reachable from something
else: the env snapshots they share, and specialization caches. So lever 1 as
stated (drop unread entries) is small. The 1.7 GB is held by what the
entries point at, which is step 2's (the phase-time census) question to
answer before any lever is ranked.

### 0.3 What holds the 1.7 GB (Phase 0 step 2, 2026-09-29)

A phase-time holder census (`HOLDER_AT_PHASE`, `HOLDER_DEEP` +
`HOLDER_SCAN`) of `compile src/main.yo`, stage-2 C of `dda139de0` built
`-O1` with glibc. The objects reachable from globals total **1,934 MB at the
end of evaluation and 1,910 MB at the end of emit**.

So codegen's own +0.36 GB of RSS is not in any global's graph. It is
codegen's local working set:
- the emitter buffers, holding ~125 MB of C text;
- per-function state.

The census cannot see it, and step 4 below needs a separate accounting of
it.

What `compile` keeps that `check` lets die with each module's walk. First-reach
attribution gives nearly all of it to `g_type_intern`, so read it by type:

| type | objects | MB |
| --- | --- | --- |
| `ExprInfo` (+ `ExprInfoRare` 52 MB) | 2.22 M | 340 |
| `ArrayList(Frame)` | 1.44 M | 206 |
| `AstExpr` | 2.98 M | 183 |
| strings (`ArrayList(u8)`) | 1.82 M | 181 |
| `ArrayList(Variable)` | 243 K | 157 |
| `ArrayList(Self)` (AST argument lists) | 1.92 M | 134 |
| `Environment` | 1.44 M | 133 |
| `Variable` | 786 K | 109 |
| `Token` | 1.71 M | 104 |
| `EvalValue` | 994 K | 77 |
| `HashMap(String, WhereClauseConstraints)` | 219 K | 70 |

- **Environments.** In `compile` the snapshot ring has 3,011,183 hits and
  461,751 misses (`YO_SPEC_REPORT`), so only ~0.46 M of the 1.44 M live
  environments are ring snapshots. A `HOLDER_DEEP_PATH=Environment` census
  names the rest; `expr_info_adopt_env` takes a private `snapshot_env` per
  call.
- **The per-frame map.** Every `Frame` carries an EMPTY
  `where_clause_constraints` map, and `HashMap.new()` allocated 16 buckets
  eagerly.
- **The AST.** It includes 1,531,087 specialization-clone nodes in
  `compile`, the evaluator plan's parked Phase 4 Design 1.

### 0.4 Landed lever: lazy `HashMap` allocation (2026-09-29)

`HashMap.new()` (and `HashSet`, which wraps it) now allocates no bucket
arrays: capacity is 0 until the first insert, which grows it to
`DEFAULT_CAPACITY`.
- `_find_bucket` and `_probe` answer "absent/vacant" at capacity 0.
- `_resize` skips the old-bucket walk when there are no buckets.
- `clear` returns early.

The map OBJECT still exists and is shared by frame copies as before, so
sharing semantics are unchanged. Tests: `tests/collections/hash_map.test.yo`
"HashMap.new allocates nothing until the first insert" (fails on the eager
map) and a Dispose-counter guard for growth from capacity 0.

Stage-2 A/B, same tree, same input (develop `b6b828772`). **Both binaries are
glibc malloc** (built without `vendor/mimalloc`, see §0.1), so the A/B is
like-for-like but not the mimalloc verdict:

| | base | lazy |
| --- | --- | --- |
| `check src/main.yo` max RSS, two runs | 1,081.4 / 1,081.6 MB | 1,061.8 / 1,061.8 MB (−19.6, −1.8 %) |
| `compile … --skip-c-compiler` max RSS | 3,524 MB | 3,441 MB (−83, −2.3 %) |
| end of evaluation (`--profile`) | 2,969 MB | 2,890 MB |
| instructions, `check src/types/intern.yo` | 201,392,029,506 | 201,215,315,433 (−0.09 %) |
| emitted C | | byte-identical |

### 0.5 Landed lever: copy-on-write frame lists (2026-09-30)

`snapshot_env` copied the live env's frame list into every recorded
`ExprInfo.env` (461,751 ring misses plus 1,683,870 `expr_info_adopt_env`
copies in `compile`), and 67 adoption sites copied a recorded list back into
the live env (`env.frames = copy_frames(info.env.frames)`). Now every
environment SHARES the list:
- `snapshot_env` shares `env.frames`;
- the adoption sites assign `info.env.frames` directly;
- the six in-place `push`/`pop` sites (`push_frame`, `pop_frame`,
  `push_env_frame`, `pop_env_frame`, the `comptime_expect_error` frame
  re-push) first call `env_frames_for_write`, which copies while
  `rc(env.frames) > 1`;
- `copy_frames` (now only the copy step of that guard) allocates one spare
  slot, so the push that forced the copy fits without a doubling.

No other code mutates a frame list in place (every other `frames` write
assigns a fresh list), and `Frame` objects were already shared, so a recorded
scope keeps exactly its frame set. Test: `tests/internal/env.test.yo`
"snapshot_env shares the frame list until the source pushes or pops", which
fails on the copying code.

Stage-2 A/B on develop `26e71f6c6` + this branch, **mimalloc, every binary
checked with `nm … | grep ' mi_malloc$'`**, same input tree:

| binary | `check src/main.yo` | `compile … --skip-c-compiler` | end of evaluation | instructions (`check src/types/intern.yo`) |
| --- | --- | --- | --- | --- |
| base (lazy `HashMap`, no CoW) | 971.0 / 971.0 MB | 3,200 MB | 2,648 MB | 86,960,432,373 |
| step 1: `snapshot_env` shares + guards | 929.7 / 929.8 | 3,001 | 2,462 | 86,681,523,225 |
| steps 1+2: adoption sites share too | 935.0 / 934.6 | 2,994 | 2,451 | 86,545,639,351 |
| step 1 + spare slot | 931.9 / 931.9 | 3,006 | 2,463 | 86,631,136,609 |
| **steps 1+2 + spare slot (landed)** | **933.1 / 931.7** | **2,992 (−208, −6.5 %)** | **2,449 (−199)** | **86,448,620,151 (−0.59 %)** |

The emitted C is byte-identical for every row. The landed variant is best on
`compile` (this plan's target) and on instructions; `check` is 2 MB above
step 1 alone and 39 MB below the base.

Where the saving comes from: fewer live lists. A ring miss always follows a
push or a pop, so the COUNT of copies barely changes. What changes is that a
snapshot taken between two mutations no longer carries its own copy, and an
adopted list is not duplicated.

The lazy `HashMap` (§0.4), re-measured on mimalloc against a base without it:
`compile` 3,284 → 3,200 MB (−84), `check` 971.5 → 971.0 (−0.5; mimalloc's
small bins absorbed most of the glibc win), instructions −0.32 %.

**Earlier rows are not comparable with these.** Before this A/B the branch
carried #993's pattern walk (fixed by #996), and its binaries were glibc
(§0.1). The pre-rebase CoW step-1 A/B, glibc against glibc on that tree,
read `compile` 3,469 → 3,237 MB and `check` 1,080 → 1,009 MB. The rows
above replace it.

### 0.6 After §0.5: the census re-ranked, the env ceiling, emit's copies (2026-09-30)

**Census at the end of evaluation** (`HOLDER_AT_PHASE`, stage-2 C of the
§0.5 tree, glibc, 1,945 MB reached from globals):

| type | MB | objects | vs §0.3 |
| --- | --- | --- | --- |
| `ExprInfo` | 381 | 2.48 M | the tree grew (#993–#996) |
| strings (`ArrayList(u8)`) | 220 | 2.03 M | 70 MB of it redundant copies (`HOLDER_DUPSTR`; the top groups are 1–2-byte literals such as `"1"` and `"Some"`) |
| `AstExpr` | 203 | 3.32 M | |
| `ArrayList(Variable)` | 183 | 277 K | frames' variable lists, reached through recorded envs (`HOLDER_DEEP_PATH`) |
| `ArrayList(Self)` | 150 | 2.14 M | |
| `Environment` | 148 | 1.58 M | |
| `Variable` | 123 | 888 K | |
| `Token` | 115 | 1.89 M | |
| `ArrayList(Frame)` | 44 | 337 K | **206 MB before §0.5** |
| `HashMap(String, WhereClauseConstraints)` | 15 | 250 K | **70 MB before §0.4** |

**The recorded envs' ceiling, measured.** `YO_DEBUG_DROP_ENVS=1`, a
measurement-only knob on a scratch branch (not in the tree), points every
`ExprInfo.env` in the shared table at one empty env just before "contract
verification". The census's exact glibc chunk walk (every live allocation,
reached or not) then reads:

| | live chunks | live heap |
| --- | --- | --- |
| envs kept | 28.4 M | 2,891 MB |
| envs dropped | 22.7 M | 2,145 MB (**−746 MB, −26 %**) |

That is what only the recorded envs keep alive: the `Environment` objects,
their frame lists, the `Frame`s and variable lists no live scope holds, and
the `Variable`s with their values. It is by far the largest lever left.
(The reached-from-globals totals, 1,959 vs 1,681 MB, undercount the kept
case: its walk left 7.4 M objects unreached against 3.8 M, so only the
chunk walk is comparable.)

Codegen reads recorded envs in about 30 places, for two things:
- the innermost `Variable` of a name, via `get_variables_from_env` and
  `get_variable_name_for_codegen`, for identifiers, deferred dups/drops and
  arm values;
- the env's `module_path`, via `is_temp_variable_name`.

It never mutates one: the only env codegen writes is a fresh `clone_env` in
`functions/collection.yo`. See §3 lever 0.

**Emit's whole-buffer copies.**
- `Emitter.print()` concatenated headers, declarations and code (~125 MB) into
  a fresh doubling `String` at the end of emission.
- `_emit_capture_drop_lines` rebuilt the code buffer with
  `substring(0, before)` once per spawned closure.
- The FTT-stub path copied the code prefix byte by byte, and
  `_insert_attr_before_first_decl` cloned all three buffers to search them.

Now:
- `compile_module` returns `Emitter.sections()`, and `main.yo` writes (and,
  under `--emit-c`, prints) the parts in order;
- `String.truncate` truncates in place, as `clear` already did, and the
  code-buffer sites use it;
- the search shares the buffers.

Measured without `--emit-c` (a 0.5 s RSS trace, mimalloc stage-2s, the same
tree): max RSS 2,921 → 2,912 MiB, C byte-identical. The concatenation had set
the peak (2,921 = end-of-emit 2,797 plus the copy). The peak now is a
different ~114 MiB transient about 7 s before the end of emit, present in
every variant. `--profile` now prints `profile: mark` lines (rss and VmHWM)
between the emit steps to find it.

### 0.7 The emit spike found; env interning rejected (2026-09-30)

**The ~114 MiB transient is one async state machine.** The `profile: mark`
lines, plus a scratch mark that records only when VmHWM grows by ≥ 50 MB,
put it inside `generate_deferred_async_blocks`, at block 84 of 143:
`fetch_package` (`src/fetch.yo`), an `io.async` body with about a dozen
top-level awaits.
- Peak 2,869 → 2,991 MB across that one block; RSS is back to 2,877 MB by
  the end of the loop.
- The code buffer grows only 117 → 122 MB over all 143 blocks, and no emitter
  buffer is copied or doubled there (the marks print the three buffer
  lengths).

So it is that block's lowering working set, super-linear in its
segment/continuation handling. #1002 (async state machines phase 5: a
single-pass lowering that deletes the segment/continuation emitters) and
#1016 rewrite exactly this path, so it is left to them. Re-measure once both
land.

**Env interning (§3 lever 0a): measured and rejected.** One pass before
collect pointed every entry at a canonical frozen env per identity: frame
objects by `index_key`, module path, declaration frame level, input string.
- The self-build's 2,890,218 entries hold **264,188 distinct envs**, 91 %
  duplicates.
- `YO_DEBUG_FROZEN=1`: 0 panics. The C was byte-identical.

| | base | interned |
| --- | --- | --- |
| end of collect | 2,634 MB | 2,614 MB |
| end of emit | 2,803 MB | 2,783 MB |
| max RSS | 2,987 MB | 2,966 MB (−21, −0.7 %) |
| the pass | | **12.1 s** |

The ~1.3 M freed `Environment` objects (~120 MB reachable) return little
RSS: they are freed after evaluation grew the heap, as 96 B slots scattered
over mimalloc pages that only same-size allocations reuse. 12 s for 0.7 % is
a speed-for-memory trade, so it was reverted. The duplicate count stays
useful, though: a scope-level identity would let `expr_info_adopt_env` or the
snapshot ring share at creation time, while evaluation is still allocating
envs. That is not attempted here.

### 0.8 Releasing an emitted function's envs: measured and rejected (2026-09-30)

§3 lever 0b as first written: after each `generate_function`, walk the body
(following macro expansions, stopping at nested function literals and
`io.async` bodies) and point every node's `ExprInfo.env` at one released env.
- **It frees almost nothing:** end of emit 2,801 → 2,795 MB, the mark after
  function bodies 2,797 → 2,786. A body's frames and variables stay
  reachable from the recorded envs of everything not yet emitted: module-level
  entries, never-emitted trial evaluations, and the functions still to come.
  The same scopes are shared across all of them.
- **It is not byte-identical:** a later function's borrow check (an extra
  `__yo_borrow_assert_unborrowed(diagnostics)`) reads an earlier body's
  envs.

Reverted. What the two experiments (§0.7, §0.8) establish is that the 746 MB
of §0.6 is freed only by dropping every recorded env, and codegen reads them
until the end. The lever that remains is structural: resolve at the end of
evaluation what codegen asks of an env, then drop all recorded envs before
codegen. Codegen asks, per `ExprInfo`, for:
- `get_variables_from_env(env, name)` / `get_variable_name_for_codegen` for
  a name;
- the module path;
- two module-level/comptime-only predicates in `exprs/assignment.yo`.

Today those queries are answered lazily, against arbitrary names and scopes.
The design must first make the set of names finite per `ExprInfo`: the
node's own identifier, its deferred dup/drop targets, and its `variable_name`.
It is the next piece of work on this plan, as its own design section.

### 0.9 Gates for §0.4–§0.6 as landed (2026-09-30)

The branch tip's stage-2 (mimalloc, src identical to `ee4022e79`), on the
WSL2 box:
- `check ./src` 279/279; `check ./std --std-path ./std` 176/176.
- The fixpoint holds.
- `gates_fast`: the same 8 failures as the develop-based baseline on the same
  box, six LeakSanitizer verdicts CI switches off (`YO_TEST_LEAK_VERDICT=0`, now `gates_fast.sh`'s default too) and six CLI goldens (`issues/fixed/cli-goldens-doc-and-fixed-oom-shapes-fail-outside-ci.md`);
  the corpus is 156/156 golden.
- The fast suite (`tests` minus `internal` and `cli-cases`), each binary in
  its own worktree: branch 4,440 passed / 161 failed, baseline 4,438 / 163.
  The branch's failures are a subset of the baseline's (the two extra
  baseline failures are the timing-sensitive `spawn_blocking` tests).
  - Running two suites in ONE checkout collides on batch file names:
    `issues/fixed/concurrent-yo-test-runs-in-one-directory-overwrite-each-others-batches.md`.

### 0.10 Landed lever: the code spill (§3 lever 3, 2026-09-30)

Function bodies no longer accumulate in memory.
- **`Emitter.start_code_spill(path)`:** `compile_module` opens
  `<output>.<pid>.yo-code-spill` unless in chunk mode, whose units are cut from
  byte ranges into the buffer. Until 2026-10-23 the name had no pid, and two
  compiles of one output deleted each other's spill
  (`issues/fixed/2026-10-23-concurrent-compiles-of-one-output-share-the-code-spill-file.md`).
  Before emission, `run_compile` removes the spills of compiles of that
  output whose process is gone (`_remove_dead_code_spills`).
- **`spill_code_if_large()`:** after every emitted function, once `code`
  holds `code_spill_threshold` bytes (8 MiB), it is written to the file
  (`write_sync`) and cleared, keeping its capacity.
- **Why a function boundary:** every in-buffer offset a function takes
  (`before` in `_emit_capture_drop_lines`, FTT stub marks) is still valid
  there.
- **`_insert_attr_before_first_decl`:** also searches the spilled part and
  rewrites it on a hit (`rewrite_code_spill`, rare).
- **`main.yo`:** writes headers, declarations, the spill copied in 4 MiB
  pieces (`_copy_code_spill_into`), then the in-memory tail. `--emit-c` reads the
  spill whole. Whether to splice is `compile_module`'s spilled byte count, not
  the path's existence, and a spill file of any other size fails the compile.

Tests: `tests/internal/chunk_assembly.test.yo`, "a code spill spliced before
the code tail is the unspilled C" and "rewrite_code_spill replaces the
spilled code and its length". `tests/internal/compile.test.yo` covers the
pid path, the size checks, the count-decided splice and the dead-spill sweep.

Mimalloc stage-2s, same tree, no `--emit-c`, C byte-identical:

| | before | spill |
| --- | --- | --- |
| end of emit | 2,803 MB | 2,696 MB |
| peak across deferred async blocks | 2,917 MB | 2,696 MB |
| max RSS | 2,987 MB | **2,766 MB (−221, −7.4 %)** |

The `fetch_package` transient of §0.7 is gone with it: that block's working
memory had been sized by the ~117 MB code buffer. A first version read the
spill back whole at write time and peaked at 2,999 MB, which is why the copy
is chunked.

**Measured next: `ExprInfo.path_collection`.** The census puts 710 K
`ArrayList(ArrayList(String))` (44 MB) and 775 K `ArrayList(String)`
(47 MB), plus their strings, in the borrow checker's access paths. Only
**185,186 distinct contents** exist among them (`YO_SPEC_REPORT` scratch
count, 2026-09-30), about 3 of every 4 a duplicate. Sharing them needs
`expr_info_paths_for_write` to copy when shared (today it copies only the
empty sentinel), the same shape as §0.5. That is §3 lever 6.

### 0.11 Landed lever: shared `[[name]]` path collections (§3 lever 6, 2026-09-30)

A read-only audit of every path-collection site found:
- **Construction:** nothing writes a stored `PathCollection`, or a `Path`
  inside one, in place. Every push lands on a local list before
  `expr_info_table_set`, and a dozen sites already alias another ExprInfo's
  collection.
- **Identity:** the only identity test is the empty sentinel's.

So:
- `path_collection_of_name(name)` hands the identifier, binding-lhs and
  assignment-lhs sites one shared `[[name]]` per name;
- `expr_info_paths_for_write` deep-copies a shared collection (`rc > 1`)
  before a write.

Sharing is on only while `compile`'s shared table is live
(`mm_set_shared_expr_info_table`). In `check` each module's table dies with
its walk, and a process-wide map outlived them: +20 MB on `check` in the
first version.

Mimalloc stage-2s, same tree, C byte-identical:

| | before (spill) | shared paths |
| --- | --- | --- |
| `compile` max RSS | 2,769 MB | **2,676 MB (−92, −3.3 %)** |
| end of evaluation | 2,455 MB | 2,368 MB |
| `check src/main.yo` (4 / 3 runs) | 932–935 MB | 936–939 MB (+2 to +4) |
| instructions (`check src/types/intern.yo`) | 86,647,184,881 | 86,650,559,002 (+0.004 %) |

**The field-access half, measured and rejected (2026-09-30).**
`build_field_path_collection` results were shared by a content key under the
same switch (branch `mem/path-share-fields`). On the rebased tree, `compile`
went 2,807 → 2,804 MB (−4) and `check` 964–965 → 963 MB, with byte-identical
C. Not worth a second process-wide map; the identifier/binding/assignment
sites held nearly all the duplicates.

The residual `check` cost is unexplained: sharing is off there, and the
per-ExprInfo allocation shape is unchanged. It is kept against the
`compile` win. The property-access collections (`build_field_path_collection`)
are not shared yet; they are the rest of the 185 K distinct of ~710 K.

**Trial-born specializations (§3 lever 4), sized:** 74,728 outermost
overload trials leave **313,432 of 2,888,577** shared-table entries (10.9 %;
scratch id-range instrument on `_trial_call_overload_candidate`'s two call
sites). Landed in §0.12.

### 0.12 Landed lever: purge each overload trial's clones (§3 lever 4, 2026-09-30)

An overload trial (`_trial_call_overload_candidate`, one per candidate of a
multi-candidate `Call`, i.e. the prelude's `!`, `~` and unary `-` pairs)
evaluates fresh-id clones of the call and its arguments, and keeps only the
verdict. Their ExprInfos stayed in the table for the rest of the run.

Now the helper records the clone id range (`next_global_expr_id()` before and
after cloning), runs the trial in `_run_overload_trial` (which owns the
swallowing handler, so a failed trial unwinds only out of it), and then
calls `purge_executed_clone_metadata` on the cloned call and each cloned
argument, on both outcomes. That is the CTFE-clone purge of the 8 GB plan:
it walks only the clone trees, keeps a subtree that evaluated to a function,
and stops at ids outside the range, so specializations the trial created
(ids past the range) stay.

Mimalloc stage-2s, same tree (#1041's head), C byte-identical:

| | #1041 | trial purge |
| --- | --- | --- |
| `compile` max RSS | 2,807 MB | **2,707 MB (−101, −3.6 %)** |
| end of evaluation | 2,459 MB | 2,359 MB |
| shared-table entries at emit | 3,002,352 | 2,712,204 (−290,148) |
| `check src/main.yo` (2 runs each) | 966 MB | **909 MB (−57)** |
| instructions (`check src/types/intern.yo`) | 108,628,132,407 | 108,668,655,011 (+0.04 %) |

What the purge leaves of the 313 K: per trial, the candidate's trait-typed
signature evaluations (`LogicalNot` / `ComptimeLogicalNot` for `!`), which
are minted during the trial outside the clone range, plus the specializations
trials create. ~23 K entries in all, ~8 MB at the measured ~350 B per entry;
not pursued. `tests/internal/module_invalidation.test.yo` ("overload
trials: a trial's clones leave no metadata behind") pins it: 12 retained
entries per `!(flag)` before, 10 after.

**Two env-sharing ideas measured and dropped (2026-09-30).** Both from
§0.3's note that only ~0.46 M of the live `Environment`s are ring snapshots.
- A bigger snapshot ring: on `check src/main.yo` the 4-slot ring already
  hits 2,955,049 of 3,379,917 lookups (87 %). Against §0.7's 264 K
  distinct envs, perfect sharing saves at most ~160 K objects, ~15 MB.
- `expr_info_adopt_env` reusing an unshared env (`rc(info.env) == 1`)
  instead of copying: 8,949 of 1,689,510 adopts qualify. The rest adopt an
  env another ExprInfo or the ring still holds, and the caller may push
  frames into it, so the private copy stays.

## 1. Rules carried over from the evaluator campaign

- **Never trade speed for memory.** Speed is measured as instruction counts
  (callgrind on a small input); wall time on the shared Linux box swings
  ±30 %.
- **Stage-2 only**, and the same input tree for A and B (evaluator plan §8.2).
- **mimalloc is the verdict** for the Linux release. A layout change is also
  checked under glibc (the CI ratchets) and reasoned about for 16 B-quantum
  allocators (evaluator plan §0.24).
- **Emitted C byte-identical** is the gate for every retention change
  (self-emit `cmp` plus the corpus). A change that legitimately alters C
  states why and passes `fixpoint_only.sh`.
- **Every bug found gets an `issues/` doc and a test that fails first.**

## 2. Phase 0 — instruments (no behaviour change)

1. **Phase boundaries with memory.** `--profile` phase lines report the RSS
   and the shared table's entry count at the end of each phase (the
   `_current_rss_mb` helper already used by `--watch`). This makes the
   baseline above one command instead of an external sampler.
2. **A census at a chosen phase.** `holder_census_t.py` dumps only at
   teardown, which for `compile` is after the shared table is gone. Add a
   `HOLDER_AT_PHASE=<name>` trigger: the script patches the emitted C so the
   dump runs when that `--profile` phase ends. It needs no compiler change,
   and `HOLDER_DEEP` + `HOLDER_SCAN` then attribute the peak by root and
   type.
3. **Read/unread probe of the shared table.** The 8 GB plan's method: count
   `expr_info_table_get` hits per key during collect + emit, and report the
   entries and bytes never read, split by who minted them. Mint sites
   include:
   - def-time trials of generic bodies;
   - specialization clones;
   - overload-trial clones;
   - module-level evaluation;
   - comptime-only code.
4. **The `Pattern` question.** Decide whether the 38 K unreached `Pattern`s
   are a real leak: rc-balance on `Pattern` (evaluator handover §4.2), or a
   Dispose-counter test around a compiled `match`. If it is a leak, it gets
   an `issues/` doc and a failing test before the fix.

Acceptance: a table in §0 of this document attributing the 1.7 GB and the
0.6 GB to named roots and mint sites, with the date.

## 3. Candidate levers (to rank only after Phase 0)

Listed by the order the evidence suggests; none is committed to before
Phase 0 measures it.

0. **Recorded envs (§0.6: a 746 MB ceiling).**
   - (a) Hash-cons content-equal envs once evaluation is done: 1.58 M
     `Environment` objects over 337 K distinct frame lists. Canonical envs are
     frozen, and `YO_DEBUG_FROZEN=1` proves nothing mutates one.
   - (a′) **Rejected (§0.7)**: −21 MB for 12 s.
   - (b′) **Rejected (§0.8)**: −6 MB, and not byte-identical.
   - (b) Release a function's recorded envs once its C is written. Codegen
     emits one function at a time, and a body's envs are dead after its
     emission unless a later step reads them (deferred async blocks, dyn
     wrappers). So, after each emitted function, point its body's
     `ExprInfo.env`s at one poison env, keeping those a deferred step still
     needs. Frames and variables are then freed while emit runs, and their
     slots are reused by emit's own allocations. Gates:
     - byte-identical C;
     - a poison env that panics under a debug knob when read, run on the
       self-compile and on `gates_fast`'s corpus.

1. **Drop what codegen never reads, as soon as it is known to be unread.**
   After collect, the set of emitted functions is known. Entries that belong
   to bodies nobody emits can go:
   - generic originals' def-time trial infos (the evaluator plan's Phase 4
     Design 2, which only pays in `compile`);
   - overload-trial clones (176 MB in 2026-09);
   - comptime-only functions.

   Mechanism: a keep-set built by the collect walk, then one purge pass
   before emit. Risk: a codegen read of a purged key. Gate: a detector build
   that panics on such a read, plus byte-identical C.
2. **Release per-function evaluator facts after the function is emitted.**
   `g_method_callee_values/_types`, `g_macro_expansions` and `g_match_arms`
   entries of a function whose C is written are dead. That applies only if
   no later function reads them (the probe's per-key last-read time tells).
3. **Codegen's own working set.**
   - `g_emission_occurrence` (478 K entries);
   - per-function emission state;
   - the emitter buffers and the ~123 MB C text.

   The 8 GB plan measured the text as written once. Under `--emit-chunks`,
   finished units could be streamed to disk.
4. **Stop retaining trial-born specializations in the specialization
   cache** (the 8 GB plan's residual). **Landed as the trial-clone purge
   (§0.12)**: the clones were 290 K of the 313 K trial-born entries.
5. **Phase 4 Design 1 of the evaluator plan**: implemented on `mem/phase4`
   and rejected. −16 MB for +1.55 % instructions; only ~391 K of the
   "1.43 M" cloned nodes were retained specialization bodies (status block).
6. **Share equal path collections (§0.10: 185 K distinct among ~710 K).**
   `expr_info_paths_for_write` copies while the collection is shared, and
   equal collections are interned when they are recorded. Measure the RSS,
   not only the census: §0.7 showed that memory freed after evaluation has
   peaked comes back only partly.

## 4. Gates (every change)

1. `yo check ./src` and `yo check ./std`.
2. `yo compile src/main.yo --skip-c-compiler`.
3. Emitted C byte-identical: self-emit `cmp`, and the corpus through
   `scripts/bootstrap/gates_fast.sh`.
4. `scripts/bootstrap/fixpoint_only.sh`.
5. The fast suite, scored by diff against a develop baseline on the same box.
6. Memory recorded here with the date:
   - stage-2 `compile src/main.yo --skip-c-compiler` max RSS (mimalloc);
   - the `--profile` phase RSS;
   - the CI ratchets (`compile_src_main_peak_kb`, re-baselined in the same
     PR when a lever lands).

## 5. Target

Proposed, to confirm after Phase 0:
- stage-2 `compile src/main.yo --skip-c-compiler` below **2.0 GB** max RSS on
  mimalloc (from 3.25 GB);
- the CI cgroup peak (C compiler included) below **2.5 GB** (from 3.36 GiB).

**Where it stands (2026-09-30).**
- The self-compile is at 2,692 MB (develop `29bf728b4`).
- The CI cgroup peak was 3,144,408 kB (3.0 GiB) at #1041, before #1054.

What the campaign learned about reaching 2.0 GB:
- **The peak is set late**, at the end of emit. Evaluation ends at
  ~2,350 MB, collect adds ~200 MB and emit ~75 MB.
- **Memory freed after evaluation returns little RSS.** mimalloc keeps the
  scattered freed slots and reuses them only for what is allocated later
  (§0.7 interning, §0.8 release, §6's env drop).
- So the remaining ~700 MB can only come from what evaluation allocates and
  retains. The only lever that did it here is lever 4, which purges while
  evaluation still allocates.

The candidates, largest first:
- scope-exit env records (§6): measured ceiling −671 MB (2,700 → 2,029 MB)
  before the records' own cost. It is large and risky, and it is the only
  lever that alone could approach 2.0 GB;
- further in-evaluation purges.

Phase 4 Design 1 was measured and rejected (−16 MB, +1.55 % instructions).

## 6. Design: env-free codegen, for §0.6's 746 MB — REJECTED as a drop at emit (2026-09-30); the scope-exit form LANDED (§6.1, 2026-10-02)

**Why.** Recorded envs keep 746 MB of the end-of-evaluation heap alive
(§0.6), and only dropping all of them frees it (§0.7, §0.8). Codegen reads
them until the last function is written.

**What codegen asks** (2026-09-30: every `<x>.env` read under `src/codegen`,
about 100 sites in 25 files; `exprs/return.yo`, `async/state_code_gen.yo`,
`exprs/drop_dup.yo`, `exprs/cond.yo` and `exprs/atom.yo` carry most):

| query | sites | what it needs |
| --- | --- | --- |
| `get_variable_name_for_codegen(name, Some(env))` | 42 | the innermost `Variable` named `name` visible in that scope (its C name, extern-ness, module qualification) |
| `is_temp_variable_name(env.module_path, name)` | 28 | only the env's module path |
| `get_variables_from_env(env, name)` | 22 | the visible `Variable`s named `name`, innermost last |
| `_last_is_module_level` / `_last_is_compile_time_only` (`exprs/assignment.yo`) | 5 | two flags of the innermost `Variable` |

**The shape.** Every query is `(env, name)` → the visible `Variable`s of one
name, plus the module path. The names are not arbitrary. At each site the
name is one of:
- the node's own identifier token;
- its `ExprInfo.variable_name`;
- the atom name of one of its deferred dup/drop/consumed expressions;
- a name codegen derived from those.

**Audited 2026-09-30** (a read-only pass over every read path, 114 rows):
the hypothesis holds for about 90 of them. The name is the env owner's own
token, its `variable_name`, or a deferred dup's `variable_name`. The
`is_temp_variable_name` rows (28) need only the module path. The rows that
break it, by kind:
- **Pending drops at a cleanup point.** `exprs/atom.yo:336` (break/continue),
  `exprs/return.yo:315` and `:497` look up the names of the ENCLOSING
  scopes' pending drops (`context.pending_deferred_drops`,
  `consumed_var_pending_drops`) in the cleanup node's env, then match all
  same-named `Variable`s by id (`_resolve_drop_target_in_scope`). Fix: a
  pending drop carries the resolved `Variable` from where it was
  registered. The cleanup point's lookup becomes an identity check.
- **A name from another node, looked up in this node's env.**
  - `exprs/init_assignment.yo:328` and `async/state_machine.yo:223`: the lhs
    of `:=` looked up in the `:=` node's env, deliberately, since the lhs
    atom's env predates the binding.
  - `exprs/property_access.yo:343`: a field token in the `.` node's env.
  - `exprs/assignment.yo:86`: a path-collection base in the lhs env.
  - Capture-struct labels in `exprs/closures.yo:221–223`,
    `exprs/async.yo:1605/1612/3137`.

  These are still a finite name set per node, just not the node's own.
  The record must include them.
- **Whole-env scans.**
  - `exprs/await.yo:133` and `async/state_machine.yo:1287` iterate every
    variable to find `given` bindings.
  - `exprs/other_fn_call.yo:983–1049` asks whether the innermost frame
    holding X lies above `function_declaration_frame_level` and is a begin
    block.

  Fix: evaluation records the answer (the implicit `given` bindings in
  scope, the handler-installation boolean) on those call nodes.
- **Late evaluations.** `functions/collection.yo` evaluates `trace`
  specializations and synthesized `___dispose`/`___drop` during codegen
  (`clone_env(module_env)`, not an ExprInfo env). Their new ExprInfos need
  records too, so records are filled when an ExprInfo is created, not in a
  pass at the end.

`get_variable_name_for_codegen` reads more than the innermost match:
`is_parameter` over all matches, the extern-C type meta, the module-global
registries. So the record stores resolved `Variable` handles, and the C name
is still computed at emission. Precedent: `ExprInfo.source_variable` already
stamps one `Variable` per info.

Most of these rows are in `src/codegen/async/` and `exprs/async.yo`,
`await.yo` and `match.yo`, which #1002/#1016 rewrite. The refactor starts
after they land.

**Proposed.**
1. **Enumerate the names.** Log each site's `(ExprInfo key, name)` under a
   knob (the `YO_CODEGEN_READS` pattern), run the self-compile and
   `gates_fast`'s corpus, and check that every queried name comes from the
   four sources above. Any site that queries another name is redesigned
   first.
2. **Resolve at the end of evaluation.** Per `ExprInfo` that codegen can
   read, resolve those names once. Store the results in a side table keyed
   like the ExprInfo table (`ExprId → [(name, [Variable])]`), and keep the
   module path as a shared `String`.
3. **Switch codegen over.** Answer the four queries from the side table. Then
   point every recorded env at one empty env before collect.
4. **Gates:**
   - byte-identical self-emit;
   - `gates_fast`'s corpus;
   - a knob that panics when an emptied env is queried;
   - `YO_DEBUG_FROZEN=1`.

**Step 1 measured (2026-09-30).** A scratch instrument, not in the tree:
`_generate_expr` pushes the node it generates, `get_variables_from_env` logs
`(current node, name, env)` while `compile_module` runs, and a report
classifies each query by where its name comes from and which env is passed
(the node's own recorded env, a subtree node's, an ancestor's, or another).
gdb backtraces (a hook at a chosen query index, `-O1 -g` build) name the
sites of the unclassified rows. Self-compile, 3,563,490 queries:

| rows | queries | what they are |
| --- | --- | --- |
| collect phase | 82,074 | all outside any generated expression: late evaluation (specializations, synthesized disposers) looking names up in LIVE envs, not recorded ones |
| emit, the node's own token in its own env | 1,431,337 | the design's main case |
| emit, the node's `variable_name`, a deferred dup/drop/consumed target, or an atom or temp of its subtree (depth ≤ 3), in its own or a subtree node's env | 443,561 | fits, if a node's record also covers its subtree's atoms and temps |
| emit, a name from those sources in an unrelated env | 101,714 | unexplained, ~3 % |
| emit, an unrelated name in its own env | 36,250 | unexplained, ~1 % |
| emit, an unrelated name in an unrelated env | 807,077 | cleanup points: `_keep_pending_drop` → `_get_deferred_drop_target_variable` resolves each enclosing pending drop in its TARGET ATOM's own env by the atom's own name (4 of 4 samples) |
| emit, no generated expression current | 661,477 | function epilogues checking parameter and local drops (the drop target atom's env again, 3 of 4 samples), and `evaluator/effects/mutation_summary.yo` (`_msp_atom_root`, `_msp_atom_local_name`), which `generate_function` runs at emit time and which reads atoms' recorded envs by their own token (1 of 4) |

So the key for nearly every query is an ExprInfo whose own node yields the
name: the node itself, one of its subtree's atoms, or a pending drop's target
atom. What step 2 has to change:
- **Record per atom, not per cleanup node.** A cleanup point asks each
  pending drop's target atom, so the record is the atom's own resolution,
  and the cleanup point's lookup becomes a read of that record.
- **A node's record covers its subtree's atoms and temps**: the `:=` lhs,
  field tokens, path bases and capture labels of the audit, down to the
  depth the instrument saw.
- **`mutation_summary.yo` is a reader too.** It is an evaluator module the
  audit of `src/codegen` did not list, and it runs per emitted function.
- **Collect can keep its envs.** Its 82 K queries read live envs. Dropping
  recorded envs at the start of emit, not of collect, answers the first open
  question below (collect adds 2.887 M → 2.953 M entries, which then need
  records made at the end of collect).
- **The ~4 % unexplained rows** (137,964) are the first thing step 2's
  implementation classifies by site. A panicking empty-env knob finds them
  directly.

**Step 2 sized (2026-09-30).** The same instrument, counting the Variables
emit-phase queries return: **240,356 distinct** (240,137 as the innermost
match), against the ~888 K live `Variable`s of §0.6's census. Records keep
at most ~27 % of the Variables. The frames, frame lists, `Environment`s, and
the other ~650 K Variables with their values are what dropping the envs
frees.

The record's shape decides whether that survives:
- **Not a slim env per ExprInfo.** An `Environment` + one `Frame` + a
  variable list for each of ~2.7 M entries (~250 B each) costs more than it
  frees. This rules out keeping the ~100 query sites unchanged by swapping
  in pruned envs.
- **A side table keyed by `ExprId`**, holding only resolved results:
  - an atom's record is the result list for its own token, usually one
    `Variable`;
  - a non-atom's record lists `(name, result)` for its `variable_name`, its
    deferred targets, and its subtree's names;
  - equal result lists are shared (most atoms of one local resolve to the
    same one-element list).

  The query sites then ask by node, which is the step-3 change.

**Step 2 prototyped and rejected (2026-09-30).** Before refactoring the ~112
query sites (the re-inventory on develop `29bf728b4`: 27 own-token rows, 50
`variable_name` rows, 15 ITVN-only rows, 8 child-name rows, 15 rows needing
a redesign), a scratch prototype measured the win. The prototype is on
branch `wip/env-drop-prototype`, behind `YO_PROTO_ENVFREE`. At the start of
emit it builds the records the table alone yields, then points every
recorded env at a frameless per-module env. `YO_PROTO_NORECORDS` skips the
records. Its C is wrong; only its memory counts. Same binary, same tree,
mimalloc:

| variant | max RSS | end of collect | end of emit |
| --- | --- | --- | --- |
| knob off (develop `29bf728b4` + the scratch code) | 2,692 MB | 2,549 | 2,624 |
| records (654 K atom lists, 1.39 M name lists) + envs dropped | 3,008 (+316) | 2,549 | 2,932 |
| envs dropped, no records | 2,656 (−36) | 2,555 | 2,589 |
| `MIMALLOC_PURGE_DELAY=0`, knob off | 2,685 | 2,550 | 2,621 |
| `MIMALLOC_PURGE_DELAY=0`, envs dropped, no records | 2,611 (−74) | 2,549 | 2,495 (2,451 right after the drop) |

- **The ceiling of dropping envs after evaluation is emit's own growth**,
  plus what mimalloc can purge: −36 MB, or −74 MB with immediate purging.
  It is not §0.6's 746 MB. The census counted live objects; RSS keeps the
  scattered pages they free.
- **Records cost more than the drop frees.** The lever as designed
  (steps 2–4) is rejected.

**The read classification** (the same branch, `YO_CODEGEN_READS` plus a
per-entry class of value kind × type): no large class is entirely unread.
Unit-typed runtime nodes, `Type`-valued type expressions, and `String` /
`ArrayList` / `Option` locals all appear on both the read and the unread
side. A lever-4-style purge needs a structural test at evaluation time,
such as "this node belongs to a body that will never be emitted", not a
type test.

**What would work.** Stop evaluation from retaining the envs, while the heap
is still growing:
- when a function body's or begin block's evaluation ends and its frames
  are final, resolve the records of the ExprInfos created inside it;
- then release their env references, so the frames die during evaluation
  and later evaluation reuses the space.

The costs:
- the same records (~200 MB measured);
- a hook at every scope exit;
- the 15 hard rows redesigned (pending drops across envs, capture labels,
  whole-env `given` scans, the handler-installation frame predicate);
- `mutation_summary.yo` converted;
- all ~112 sites switched.

The possible win is §0.6's retention minus the records. It is the largest
lever left, and also the largest refactor.

**Its ceiling, measured (2026-10-01).** A second scratch prototype (branch
`wip/scope-exit-env-release`, knob `YO_PROTO_SCOPE_HUSK`) works like this:
- `expr_info_table_set` notes every ExprInfo written;
- a wrapper on `evaluate_begin_expression` marks function bodies;
- when a function body's evaluation ends, every ExprInfo written since its
  mark is pointed at a frameless per-module env. No records are built, so
  the C is wrong.

Evaluation still completes, and `check` still passes. Same binary, same
tree (develop `6f5dec5db`), mimalloc:

| | max RSS | end of evaluation | end of collect | end of emit |
| --- | --- | --- | --- | --- |
| knob off | 2,700 MB | 2,349 | 2,545 | 2,632 |
| envs released at function-body exit | **2,029 MB (−671, −25 %)** | 1,767 | 1,907 | 1,977 |

4,042,327 ExprInfos were released. `check` went 925 → 1,058 MB, but that
cost is the prototype's own tracking list, which never lets go of
module-level entries. Released during evaluation, the frames die while the
heap is still growing, and later evaluation reuses the space. That is the
difference from §6's drop at emit (−36 MB).

The design this points to:
- **Records hold only a body's LOCAL resolutions.** Module-level frames
  stay alive regardless (module envs, FuncVal definition envs), so a name
  that no local frame binds resolves at codegen time through the module env,
  as today. The prototype's numbers already include keeping those frames.
- **Records are resolved at the body's exit**, when its local frames are
  final. That is the state codegen reads today, since frames grow in place.
- **Before any switch-over, a detector:** under a knob, a husked env panics
  when the EVALUATOR reads it, not only codegen. Run it on the self-compile
  and `gates_fast`'s corpus to list the evaluation-time readers of finished
  bodies, which the prototype could have silently changed.
- Then the steps above: name enumeration per ExprInfo (§6 step 1's classes),
  the 15 hard rows, the ~112 sites, `mutation_summary.yo`.

**Readers, records and their cost, measured (2026-10-01, same branch).**
- **Evaluation-time readers of released envs.** A detector (`husk_read` in
  the main `env.yo` readers and in `expr_info_adopt_env`) counted 30,033
  lookups and 16,933 adoptions when releasing at every function body's exit.
  gdb backtraces at sampled hits named two sources:
  - capture analysis re-walks a nested closure while its enclosing function
    is still being evaluated;
  - CTFE (`comptime_fn.yo`) adopts its body's root env right after
    evaluating it.
- **Release at the OUTERMOST function body only** (depth tracked; restored
  on return and around each module walk, so a throw cannot pin it). That
  fixes the first source. The detector then counts 7,935 lookups and 820
  adoptions, all traced to CTFE's adoption and to
  `mutation_summary.yo`'s non-`Send` reach walk
  (`function_reaches_non_send_global`, an atom's own name).
  `compile`: **2,105 MB** max RSS (−595 vs 2,700), end of evaluation
  1,841 MB.
- **Naive records cost more than they free.** Building, at release, one
  fresh list per resolution (atom name, `variable_name`, deferred targets)
  made 2,266,564 records holding 3,322,755 lists. Max RSS: **2,958 MB**.
- **Atoms need almost no record.** Of the released ExprInfos with a
  `source_variable`:
  - 761,546 resolve, at release, to that same Variable as the last match;
  - 65 resolve to a different one;
  - 12,302 find nothing;
  - 5,929 have more than one match.

  3,174,730 have no `source_variable` (non-atoms).

So the record design is:
- an atom's codegen resolution IS its `source_variable`, already stored.
  Only the ~18 K exceptions (different, none, several matches) get an
  explicit record;
- non-atoms keep a record only for the names §6 step 1 found:
  `variable_name`, deferred targets, subtree atoms and temps;
- the replacement env keeps the function's OUTER frames (module and prelude
  frames, alive regardless) and drops only its local ones. A name no local
  frame binds then resolves exactly as today, and records hold local
  resolutions only.

**Pruned "record envs" measured and rejected (2026-10-01).** One variant kept
the ~112 query sites unchanged. Each run of ExprInfos sharing an env got a
replacement env: its outer frames (the entry env's) plus one synthetic frame
holding the local Variables the run's ExprInfos ask for (their
`source_variable` names, `variable_name`s, deferred targets), interned by a
content key. It is too heavy:
- `compile` rose to **3,118 MB**;
- 558,334 record envs were built, with no sharing at all (the intern key
  names every Variable);
- 1,008,030 ExprInfos kept their original env, because it does not extend
  the body's entry env (closure capture envs, specialization envs), so their
  frames stay alive.

A frameless release plus per-kind side tables is what fits the measured
numbers:
- **atoms** answer from `source_variable`, plus an exception table for the
  ~18 K different / none / several matches;
- **temps** answer from an ExprId → Variable table for their `variable_name`
  (one entry, not a list);
- **names bound outside the function** resolve through the module env, as
  today;
- **the frame-structure and whole-env rows** (handler installation, `given`
  scans) are answered at evaluation time and stored on the node.

That needs the ~112 codegen sites to query by node rather than by env. The
sequence:
1. A shadow mode, envs still intact: every codegen query computes both
   answers and reports mismatches.
2. Drive the mismatches to zero on the self-compile and `gates_fast`'s
   corpus.
3. Release.

**The side tables, measured (same branch, `YO_PROTO_SCOPE_SIDE`).**
Releasing to frameless husks at the outermost function body, while keeping:
- an ExprId → Variable table for every released temp's `variable_name`
  (1,392,997 entries);
- the atom exception table (12,962 entries: `source_variable` is not the
  sole match);

gives `compile` **2,357 MB** max RSS (−343 vs 2,700; the release alone was
−595). The temp table is the cost: it keeps 1.39 M temp Variables and their
values alive. Codegen needs little from a temp. Temp names are unique, so
the C name is the name, and the flags it reads are `is_ref`, owning and
compile-time-only. A flags-only temp record (ExprId → byte, ~20–40 MB)
brings the design to an estimated **~2,150 MB**. That is the design to
implement, with the shadow mode first.

**Open questions.**
- **Lazy evaluation during collect.** Specializations are forced while
  collect runs, and table entries grow 2.887 M → 2.953 M. Their envs are
  resolved when they are created, or collect keeps envs until it ends.
- **Late readers.** `generate_deferred_async_blocks` and dyn wrappers read
  bodies late. §0.8 found a borrow check that reads another function's body.
- **The side table's own size.** The `Variable`s it keeps are a subset of
  what the envs keep, and the freed remainder must be measured, not assumed.


**Answered by §6.1:** collect keeps its live envs; late evaluations log into
the body that forces them; records are made per body at scope exit, not per
ExprInfo at creation.

### 6.1 Landed lever: scope-exit env release (2026-10-02)

Steps 2–4 above, built differently from the side-table sketch: records are
made per function body at **scope exit**, during evaluation. Recorded envs
must stop retaining frames during evaluation, not after it (§0.8): RSS freed
after the peak is not returned.

**Mechanism** (`src/expr_info.yo`, the scope-release block):

- **Logging.** `expr_info_table_set` logs every ExprInfo written while an
  outermost function body evaluates. That is `evaluate_begin_expression` with
  the function-body flag, `ctfe_depth == 0`, scope depth 0 → 1. The module
  walk resets the depth (`anonymous_module.yo`). Only `compile` logs (the
  shared table is set: `mm_set_shared_expr_info_table`), so `check`, `test`
  and the LSP are untouched.
- **Release** (`scope_release_body`, when that body returns). Each logged info
  of the body's module gets `env` = a **husk**: a copy of the body's entry
  frame list, marked `function_declaration_frame_level = SCOPE_HUSK_MARK`. Its
  records are made at the same moment:
  - an atom's own `source_variable` answers its name (`g_scope_atom_exc` when
    the env lookup was not exactly `[sv]`);
  - every other name the info carries keeps only its variables in frames past
    the prefix the env shares with the husk (`g_scope_one` for a single
    variable, `g_scope_inner` otherwise). The names are `variable_name`, the
    deferred drop/dup/consumed targets, the name a binder bound (recorded from
    the binding node's env), and a name the node is queried by;
  - `g_scope_klen` holds the shared prefix when it falls short of the husk.
- **Answer** (`scope_variables(key, env, name)`, the single query API for
  codegen and for the evaluator analyses it calls late). On a husk the answer
  is: the husk lookup over the shared prefix, then the recorded variables of
  `name`, deduplicated by variable id. On a live env it is the plain lookup.
- **Call-time capture envs** (`capture_env_for`: the callee's def scope
  flattened into frame 0) share no frame with the husk. They are released
  with the body husk, and their records cover all their frames. Keeping each
  capture frame instead was exact but cost ~150 MB.
- **Kept** (not released):
  - other modules' infos;
  - callee and method-call infos whose handler-installation test scans the
    whole env (`_scope_keeps_env`, about 7 K);
  - an info object already released by an earlier body (re-logged), which
    keeps its first records.

**Results** (self-compile `compile src/main.yo --skip-c-compiler`, same
binary, mimalloc, `/usr/bin/time` max RSS, no `--emit-c`, which adds
~236 MB):
- On develop `e66b53c5f` (v0.2.49 seed): `YO_SCOPE_RELEASE=off`
  **2,895 MB**, default (release) **2,484 MB** (**−411 MB, −14.2 %**).
  Earlier bases measured 2,827 → 2,424 MB (`b19f918e2`) and 2,730 → 2,343 MB.
- `compile src/main.yo --optimize 2` with the C compiler: 2,812 → 2,422 MB
  (−13.9 %). `memory-ratchet.tsv`'s `compile_src_main_peak_kb` is scaled by
  that ratio. The `--profile` emit peak goes 2,657 → 2,387 MB, and
  the end of evaluation 2,369 → 2,134 MB.
- C byte-identical between `off`, `shadow` and the default. The stage-2/3
  fixpoint holds with release on.
- Wall time +2–4 %.

**Verification and debugging.** `YO_SCOPE_RELEASE=shadow` keeps every env,
answers codegen from the envs, and compares each answer with what the records
would say. It prints `[scope-release] … mismatch=N` and a per-kind breakdown.
At landing the self-compile shows a small residual (see "Open" below), none of
which changes the emitted C. Branch `wip/scope-release-sitetag` tags every
query with its `file:line` for attribution. The rules for code that looks
names up live in `.github/instructions/c-codegen.instructions.md` ("Recorded
envs are released at scope exit"). The knob is in
`.github/instructions/debugging.instructions.md`.

**How the residual was driven down** (in order; each was found with the site
tags):
1. Binding sites key by the bound name atom, and binders note what they bound.
2. Cleanup and loop-exit drops answer from the drop target atom's record.
3. Property atoms and extern-C symbol atoms note their names.
4. The await and suspension analyses query through `scope_variables`.
5. Re-released ids replace their records. Shadow identifies a re-logged info
   by pointer identity, as release mode does by its husk env.
6. The shared prefix is matched by `Frame.index_key`: a `clone_env` copy keeps
   `id` but its contents can differ.

**Open**, for whoever continues:
- **Shadow residual.** Classes seen at landing:
  - `rec=2 truth=1` binding records in `init_assignment.yo` and
    `assignment.yo`, where an older same-named variable leads the record;
  - extern-C function atoms bound inside a body (`getcwd`) whose atom carries
    no `source_variable`;
  - 17 handler-installation reads of a released callee.

  There are 192 in all. None changes the self-compile's C. Each needs a regression test the moment
  it does.
- **Records' cost.** About 0.75 M one-variable entries and 22 K lists.
  Folding them into one flat side array would save tens of MB.
- **The 2.0 GB target (§5)** is still ~480 MB away (2,484 MB). By the `--profile` marks,
  collect adds +183 MB (lazy specializations forced during collect, with live
  envs) and emit +70 MB. The remaining evaluation-end ~2.1 GB is the ExprInfo
  table itself (2.7 M entries) plus types and module values. Next candidates:
  1. ExprInfo slimming: move the rarely set fields into `rare`;
  2. releasing collect-time specialization envs the same way, which needs a
     scope marker around each forced specialization;
  3. Phase 4 Design 1 (specialization clones), measured and rejected once
     (§0.12).
