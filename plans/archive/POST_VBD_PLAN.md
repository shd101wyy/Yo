# After VALUES_BY_DEFAULT: the plan from v0.2.80

> **Archived 2026-12-25: superseded.** Phases 0 and 1 landed in v0.2.80 to v0.2.93, and the rest was re-ordered by
> [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md) and
> [`LOWERED_IR`](../backlog/LOWERED_IR.md) §14. The schedule is [`ROADMAP`](../ROADMAP.md); the items after v0.3.0
> are [`SERIES_0_3`](../backlog/SERIES_0_3.md); the lanes that group the backlog are the table of
> [`plans/README.md`](../README.md); "pull-only" (§1 rule 4) is a row of that table. What was open here and is not
> scheduled is in SERIES_0_3 §7 and §8. The note below, §4 and §5 are kept as written.

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** This plan's phases 0 and 1 have mostly landed and its release map is history: §4's v0.2.80 to v0.2.87 slots are past, and the freeze is v0.2.94, not v0.2.90 (§5.1). [`ROADMAP`](../ROADMAP.md) is the schedule. What it still orders, by lane: (A) TYPE_SYSTEM_SOUNDNESS's tail, the comptime storage exclusion, the origins remainder (N2c to N2e, P5), scoped threads (P6), the lending-iterator trait (P7); (B) NO_LIBC P0 to P9, the allocator A5, USER_DEFINED_IO_EXECUTORS EX-1 to EX-3; (C) P-PERF-0's re-baseline (§6 is still empty), EVALUATOR_PERFORMANCE's open rows, PARALLEL_COMPILATION P2, P3 and P4.2, CODEGEN_PERFORMANCE CP0 and CP2f; (D) the evals corpus (BEND B4) and AGENT_ONLY_POSITION's A2 to A4; (E) everything that waits for PROOF_KERNEL K6; (F) HTTP keep-alive, raw strings, the prefix-stutter renames, the registry.

**Status: BACKLOG — proposed 2026-11-08 by the coordinator, at the maintainer's
request ("design a concrete plan for what you'd suggest us to do after the VBD
campaign").** It starts the release after VBD completes. The campaign's last
release is v0.2.80, which makes claim (L) (S3b-`str` is seed-forced past v0.2.79,
`plans/archive/VBD_RELEASE_SCHEDULE.md` §5h decision 51); v0.2.79 makes it
except the value spelling of `str`.

This plan orders the work and names the owning doc for each item. The owning
doc stays authoritative for the design. The input was a 63-document audit of
`plans/` on 2026-11-07, in which every backlog doc's remaining work, value and
dependencies were checked against the tree. Every item below cites its owning
doc.

**The maintainer decides the order.** The design positions inside the items
are already decided in their docs (VERDICTS-29 to -33 and earlier).

## 0. Where Yo stands when VBD ends (v0.2.79)

- **Ownership.** Values by default with unique ownership. `Rc`/`Arc` handle
  sharing, `Weak`/`ArcWeak` handle back edges, and there is no collector
  (decision 48, landed #1763).
- **References.** `&T`/`&mut T` carry origins (decision 43). The checker is
  sound on what it accepts (the claim (S), asserted by the release-candidate
  tests of VERDICTS-58 decision 7; `BORROW_CHECKER_COMPLETENESS.md`).
  Rust-parity expressiveness (decision 50) is a target, not a v0.2.79 fact:
  it is claimed when `DIVERGENCES.tsv` has no row "rejected pending a parity
  item". Until lane A's first items land, the container/cell wall (E0909,
  N2c–N2f), second-class closures (P4), `Rc(&T)` (P5), scoped threads (P6)
  and lending iterators through a trait (P7) are walls, listed as such in
  the v0.2.79 notes.
- **Unsized types:** `?Sized`, `str`, `[T]` (`Slice(T)`) and `Dyn`, with fat
  pointers (decision 49).
- **Allocators** are placed by argument. Kebab-case module names are in.
  Macros and the isolated-transfer type are deleted, and every `yo fix`
  migration is retired.
- **Brace groups are final:** `.{ … }` builds a record, a bare expression
  brace is a block (`BRACE_BLOCKS.md`).

**What VBD deliberately deferred** (`VBD_RELEASE_SCHEDULE.md` §7):
- evaluator performance steps 1–2;
- the issue-date rename;
- PARALLEL_COMPILATION P4 step 2 and `YO_TEST_FORK` sizing;
- allocator placement step C (the root `global_allocator`).

Every RSS and wall-time number grew during VBD and was never re-baselined:
- `check src/main.yo`: 1.72 GB (the plans said 970 MB);
- `compile`: a 4.59 GB cgroup peak (the plans said about 2.5 GB);

per the ratchet, #1742.

## 1. Ordering rules

1. **Close VBD before starting anything new.** A slipped VBD item (decision
   49 S3, `Box` layout L3, the parity close-out) takes the first post-VBD
   release ahead of every lane below.
2. **Soundness before speed.**
   - An S1/S2 soundness item outranks a performance item.
   - A latent wrong answer (an `issues/` doc at S3 that hides a soundness
     rule) is fixed in the first phase that touches its area.
3. **Measure before optimising.** No performance PR starts until P-PERF-0
   has re-baselined the numbers on the post-VBD tree.
4. **Decided designs before new designs.**
   - Lanes start with work whose design is already settled: the `Io`
     interface, the pool, allocator step C, NO_LIBC.
   - Catalogue docs (the F\*/Lean/Goose/K/Rust/Zig candidate lists) are
     pull-only: an item moves into a lane when something needs it.
5. **At most four concurrent agents** (the standing cap). That is one agent
   per lane, with lanes A–D running and lane E starting when one of them
   drains.
6. **Seed-gated pairs are staggered.** A Generation A item lands one release
   before its Generation B. While waiting on a seed, that lane takes its next
   ungated item, so no lane idles on a seed.

## 2. The lanes

| Lane | Theme | Owning docs |
| --- | --- | --- |
| **A** | Soundness and language completion | `TYPE_SYSTEM_SOUNDNESS.md`, `BORROW_CHECKER_COMPLETENESS.md` (the G-D generator, totality), `COMPTIME_METAPROGRAMMING_AUDIT.md`, `REFERENCES_AND_ORIGINS.md` (move to `reference/`) |
| **B** | Runtime and platform | `IO_INTERFACE_AND_STD_RUNTIME.md`, `THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md`, `ZIG_STYLE_ALLOCATORS.md` (C0 first), `NO_LIBC_BY_DEFAULT.md` |
| **C** | Performance | P-PERF (§3.3): `EVALUATOR_MEMORY_REDUCTION.md`, `CODEGEN_MEMORY_REDUCTION.md`, `PARALLEL_COMPILATION.md`, `CODEGEN_PERFORMANCE.md` |
| **D** | Docs and the agent loop | `AGENT_KNOWLEDGE_CONSOLIDATION.md` (K2–K7), `OWNERSHIP_AND_BORROWING_DOC_DRAFT.md` (promoted to `docs/en-US/OWNERSHIP_AND_BORROWING.md` in v0.2.80), `RUST_REFERENCE_PATTERNS.md` (the porting guide), `BEND_LAWS_AND_AGENT_LOOP_LESSONS.md` (B4 evals, B5, `yo gate`) |
| **E** | Verification | `SAFE_MODE.md`, `SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md`, `SELF_VERIFICATION.md`, `FORMAL_VERIFICATION.md` (open tail), `THEOREM_PROVING_DIRECTION.md` (ranking), `ADA_SPARK_LESSONS.md`, `DEFAULT_ON_VERIFICATION.md` (the lane's first track), `PROVEN_CORE.md` (its own track) |
| **F** | std features and ecosystem | `ASYNC_DEADLINE_COMBINATOR.md`, `RAW_AND_FENCED_STRING_LITERALS.md`, `MODULE_PREFIX_STUTTER_REMAINDER.md`, `LANGUAGE_FEATURE_CANDIDATES.md`, `PACKAGE_MANAGER_DISTRIBUTION.md`, `SEED_VERSION_AUTOMATION.md` (ledger) |

Lane F is the filler lane: an agent whose own lane is waiting on a seed or a
battery takes the next lane-F item.

## 3. Phases

### Phase 0 — close VBD and take the baselines (v0.2.80)

- **VBD slips,** if any:
  - decision 49 S3;
  - `Box` L3;
  - brace groups Generation B and the `record-literal` retirement, if the
    schedule's §5f decision 38 fallback was taken;
  - VERDICTS-31's parity close-out, if its remaining part (G-C, the
    completeness close-out) slipped. P6, P7 and the G-D generator are not
    slips: VERDICTS-58 (schedule §5g) moved G-D to the start of v0.2.78 and
    P6 and P7 to lane A below.
- **Lane A, first items (v0.2.80–v0.2.81; VERDICTS-58 decision 9):** the
  walls the campaign dropped, in this order.
  0. **P4-0** (VERDICTS-59 decisions 10–12), ahead of N2c: a bound capture-list closure's captures become ordinary loans with a
     last-use range and the capture side table (`g_capture_freezes`) is deleted
     (`issues/fixed/2026-11-13-a-closures-capture-borrow-lasts-to-the-bindings-scope-end-not-its-last-use.md`, audit C14). It needs no N2d, and
     waits only for clusters 2 and 7 and the A6 closure rows leaving `gen-known.tsv`. v0.2.80, first PR of P4.
  1. **N2c–N2f, P4 and P5.** N2c–N2f never landed (the container/cell wall,
     E0909), and P4 and P5 depend on N2d. They wait for the retype to finish
     because each multiplies the positions of the audit's clusters, and
     v0.2.79's evaluator is reserved for the three-tree retype.
  2. **A41 and A42,** the D1 thread reach walk (fixed by `v0283/d1-thread-reach`)
     (`issues/fixed/2026-11-11-the-d1-thread-reach-walk-does-not-see-drop-so-a-value-dropped-on-another-thread-races-on-a-global.md`,
     `issues/fixed/2026-11-11-the-d1-thread-reach-walk-trusts-every-std-body-including-the-user-impls-a-std-generic-calls.md`).
  3. **P6** (scoped threads, Generation A compiler marker then Generation B
     std), behind A41/A42 because it widens thread surface over that walk.
  4. **P7** (lending iterators through a trait), unless its Generation A
     landed in v0.2.78 (decision 11).
- **Lane E starts here (maintainer, 2026-11-13; an exception to rule 5's "lane E
  starts when one drains"):** [`DEFAULT_ON_VERIFICATION.md`](../backlog/DEFAULT_ON_VERIFICATION.md)
  S0 (the `verify+` defect
  `issues/fixed/2026-11-15-under-verify-plus-a-function-with-a-requires-no-ensures-and-a-block-body-is-not-verified.md`
  and the both-modes fixture sweep; amended 2026-11-15), then S1 (`yo init`
  scaffolds `pragma(Pragma.VerifyOrAssert);`), with S2 (the S2 issue
  `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md`)
  and SD (the solver's distribution) beside them.
  Its S3 is phase 4's item 1, pulled forward: verified std bodies start as soon
  as S2 lands, not when lane C drains.
- **P-PERF-0 (lane C, no code):** re-baseline on the v0.2.79 tree.
  - Measure `check`/`compile`/`build` RSS and wall time on the 64 GB Linux
    box (stage-2, mimalloc verified).
  - Measure the language suite's wall time and the paired codegen suite.
  - Write one table that replaces every pre-VBD number in the four
    performance docs. **Gate:** the table is in this plan's §6.
- **IO-1a and TP-1 (lane B):** as decided in `IO_INTERFACE_AND_STD_RUNTIME.md`
  §6 and the pool plan §4. IO-1a is the compiler's Generation A, and the
  seed must carry it. TP-1 is not seed-gated and fixes the open S2
  `issues/fixed/2026-11-07-a-pool-task-that-awaits-blocks-every-task-queued-behind-it-on-its-worker.md`.
- **Lane D:**
  - Promote the ownership guide. Re-sync it against decisions 46–50 and N1/N2
    as built, then publish it to `docs/` in both languages.
  - The issue-date rename (VBD §7). It is mechanical, and it should run
    before the post-VBD issue stream grows.
  - Fix the K7 grep list first: `mut(x) :=` is current syntax, and only the
    parameter form `mut(x) : T` is gone.

### Phase 1 — foundations (v0.2.81–v0.2.83)

- **Lane A:**
  - **TYPE_SYSTEM_SOUNDNESS:** redo Phase 6 step 4/4.2 on develop (branch
    `tss/phase6-step4` is a month stale), then Phase 3 step 9 (`ArrayLen`;
    re-check it against decisions 43/49), then the kept-swallow kinds.
  - **The `Comptime` storage exclusion**
    (`issues/2026-11-08-value-collections-that-own-heap-memory-derive-comptime.md`),
    plus COMPTIME_METAPROGRAMMING_AUDIT's C5 (bigint `comptime_int`) and C6
    (`source_location`).
  - Move `REFERENCES_AND_ORIGINS.md` to `reference/` once G3 has landed.
  - Brace groups ([`BRACE_BLOCKS.md`](../reference/BRACE_BLOCKS.md)) return here
    (Generation A v0.2.81, Generation B v0.2.82, ahead of K7) only if both
    in-campaign attempts missed (the schedule's §5f decision 38).
- **Lane B:**
  - IO-1b, the std Generation B (`Io` becomes `{ctx, vtable}`).
  - IO-1c.
  - ZIG_STYLE_ALLOCATORS C0 (the root `global_allocator`): Generation A reads `global_allocator`, then
    Generation B adds the std catalogue's first modules.
  - NO_LIBC's std-only **P3** (owned float print/parse, which closes two S2s)
    and **P7** (an async DNS resolver, which closes two S2s). Both run in
    libc mode too.
- **Lane D:**
  - AGENT_KNOWLEDGE K2–K7, ending with K7's bilingual docs sweep and K5's
    gate that type-checks every ` ```yo ` block. After that the docs teach
    only the finished language.
  - K4 deletes the skills and `yo skills install`, which also removes the
    reason CLI goldens moved on every skill edit.
  - BEND B4, the evals corpus. It is the only measurement of the
    LLM-authoring claim, and it starts here so that every later phase is
    measured against it.
- **Lane E (the honesty quick wins):**
  - BEND Z2: pin Z3 by sha256.
  - Z1: close the machine-load unknown flip.
  - File ADA §7's two `issues/questions/` entries.

  Each is S-sized.

### Phase 2 — performance (v0.2.84–about v0.2.88)

- **Lane C, P-PERF.** One compiler-performance plan absorbs
  `EVALUATOR_MEMORY_REDUCTION.md` §8.3 and `CODEGEN_MEMORY_REDUCTION.md` §6.1
  "Open", from P-PERF-0's baseline. Its first PR merges the two docs. Then,
  in order:
  1. VBD-deferred evaluator steps 1–2.
  2. PARALLEL_COMPILATION P2/P3 and P4 step 2.
  3. `YO_TEST_FORK` sizing.
  4. CODEGEN_PERFORMANCE CP0 (the paired suite and event counters), then
     CP2f (a range pass that discharges overflow traps; integer reductions
     run at 5.7–7× today), then CP2g (erase std's proved contracts).

  CP2c/CP2e are void (no collector, `Rc` is read-only). CP2b retargets to
  G2's cursors.

  **Gates:** the memory ratchet (`scripts/bootstrap/memory-ratchet.tsv`)
  only goes down, and each PR states its measured before and after.
- **Lane B:** NO_LIBC P0 (the `__yo_os` seam) → P0b (crt0, TLS) → P1
  (mimalloc over the seam) → P2 (console and panic output), in that order.
  IO-1b and TP-1 have landed by now, so P0b constructs `Io.native()` in its
  final shape.
- **Lane A:**
  - BORROW_CHECKER_COMPLETENESS's standing gates (G-A–G-E) stay green.
  - Its generator (G-D, running since v0.2.78) runs on a schedule.
  - New holes found by G-C/G-D are fixed here.
- **Lane F, as filler:**
  - HTTP server keep-alive over `timeout`;
  - `Reader.try_read` plus `BufReader.lines()`;
  - raw and fenced string literals.

### Phase 3 — no libc, and the allocator catalogue (about v0.2.89–v0.2.95)

- **Lane B:**
  - NO_LIBC P4 (the syscall swap) and P4b (std off `std/libc`), then P5/P6
    (clone/futex threads, porting TP-1's pool handles), then P8 (vendored
    libm, the UTC offset), then **P9, the flip** (Linux defaults to
    `--libc auto`).
  - ZIG_STYLE_ALLOCATORS' `std/heap` catalogue (A1–A5) goes beside it,
    because D2's default allocator under no-libc is mimalloc over the seam.

  **Gate:** NO_LIBC §5, the byte-identical no-libc battery leg.
- **Lanes C/A** continue their queues. **Lane E** starts in earnest (phase 4)
  once lane C drains.

### Phase 4 — verification as the flagship (overlaps phase 3)

> **Added 2026-11-13:** [`PROVEN_CORE.md`](../backlog/PROVEN_CORE.md) is a separate
> lane-E track (end-to-end correctness by a checked core, specified in
> Lean). Its first rung, P0, needs the origin rules frozen and no compiler
> change, so it may start at v0.2.80. It shares no bottleneck with the list
> below and must not displace it.

There is one shared bottleneck, and it is attacked first: **std bodies that
the verifier walks instead of `assumed()`.** SAFE_MODE 5b Phase 3, SAFE_MODE
Phase 6 (strict mode), THEOREM_PROVING T1 (the std lemma library) and
SELF_VERIFICATION M1 all wait on it.

The order is the one THEOREM_PROVING_DIRECTION §4 ranks:
1. Verified std bodies.
2. 5b Phase 3.
3. SELF_VERIFICATION M1, the semantic kernel, once PROOF_KERNEL K6 puts a prover in the
   builds. The ladder is suspended until then, and its census is re-taken on the kernel path.
4. Strict mode.
5. FORMAL_VERIFICATION's open tail: vacuity probes, `paranoid`, the mutation
   gate, `--blame`.
6. ADA's refinements and type invariants (L).

### Phase 5 — reach (continuous from phase 2, lane F)

- The package registry and `yo publish` (`PACKAGE_MANAGER_DISTRIBUTION.md`).
- The SEED_VERSION ledger's actionable follow-ups.
- MODULE_PREFIX_STUTTER (after kebab Part C).
- LANGUAGE_FEATURE_CANDIDATES' live four (SIMD, rest/prefix patterns, V6
  sequencing, `Soa`).
- The idiomatic example corpus for pretraining (ROADMAP "Publish for
  pretraining").

## 4. Release map (the first eight post-VBD releases)

| Release | Lane A | Lane B | Lane C | Lane D / E / F |
| --- | --- | --- | --- | --- |
| v0.2.80 | VBD slips; N2c–N2f + P4 + P5 (Gen A) first | IO-1a, TP-1 | P-PERF-0 baselines | Ownership guide promoted; issue-date rename; K7 list fixed |
| v0.2.81 | N2c–N2f + P4 + P5 (Gen B); A41/A42; then TSS Phase 6 step 4 | IO-1b (Gen B on v0.2.80) | merge the memory plans | K2–K4 (skills deleted); B4 evals corpus |
| v0.2.82 | `Comptime` exclusion; C5 | IO-1c; ALLOCATOR step C Gen A | evaluator step 1 | K5 gate; Z2 sha pin; Z1 |
| v0.2.83 | TSS Phase 3 step 9 | step C Gen B; NO_LIBC P3 | evaluator step 2 | K6–K7 docs sweep |
| v0.2.84 | REFERENCES_AND_ORIGINS → `reference/` | NO_LIBC P7; P0 | PARALLEL_COMPILATION P2 | keep-alive |
| v0.2.85 | TSS kept-swallow kinds | NO_LIBC P0b | P3; P4 step 2 | `try_read`/`lines()` |
| v0.2.86 | C6 `source_location` | NO_LIBC P1 | CODEGEN_PERFORMANCE CP0 | raw strings |
| v0.2.87 | G-C/G-D findings | NO_LIBC P2 | CP2f | registry design refresh |

Lane A's order from 2026-11-13 is N2c–N2f + P4 + P5, A41/A42, P6, P7 (§3,
Phase 0); every later Lane A cell above slides right by the releases those
items occupy.

Cadence stays patch releases, as in VBD: a release cuts when develop's battery
is green on the tip. A row is a target, not a gate. An item that is not ready
slides to the next row, and nothing waits for it.

**Errors as values (added 2026-11-28,
[`ERRORS_AS_VALUES.md`](../reference/ERRORS_AS_VALUES.md)).** `ctl` and `unwind` are
deleted and errors become values (VERDICTS-96), beside the lanes above:

| Release | Errors as values | ALLOCATION_FREE_ASYNC | Verification |
| --- | --- | --- | --- |
| v0.2.81 | E-0a (the adoption); VERDICTS-89 PR A | AFA-0 | SPEC_AND_PROOF PR 1a, 1b; S2 |
| v0.2.82 | PR B; E-0b (the contract fix); E-0c (dead code) | — | E-0b is lane E's |
| v0.2.83 | E-1 (`try`); E-2 (the migration tool and the measured pilot) | AFA-1, AFA-2 | E-1v; `logic` and `lemma` |
| v0.2.84 | E-3 (std); E-4a, E-4b; E-6a | AFA-3 with no unwind in embedded frames; AFA-4 | S3 starts on modules E-3 has converted |
| v0.2.85 | E-4c, E-4d | AFA-5, AFA-6 | — |
| v0.2.86 | E-5 (`ctl` and `unwind` deleted); the generators decision (moved here from v0.2.88; see the map below) | AFA-7, after E-5 | — |

**The release map to v0.3.0 (added 2026-12-01, approved by the maintainer the
same day; supersedes the two tables above from v0.2.83 on).** v0.2.82 is
published. The table puts `gen` and `coro` in 0.3, which is why the generators
decision moves from v0.2.88 to v0.2.86, right after AFA-7 and E-5: the
condition "no program asks for generators"
([`GENERATORS`](../reference/GENERATORS.md) §9, "The decision") is answered by the
maintainer's request, and the model, benchmark and eval conditions stay hard
gates. `gen` and `coro` ship in 0.3 (maintainer, 2026-12-08); a gate miss
means more repair rounds, and a slip moves the freeze and v0.3.0, not the
features.

| Release | Main path | Std / allocators | Verification / docs |
| --- | --- | --- | --- |
| v0.2.83 | E-1, E-2; AFA-1, AFA-2; IO-1c (the `Io` plan done); the `Item := &T` fix (COROUTINES audit #2215, finding 4) | S3b-`str` PR E | SPEC PR 2+3; E-1v starts; AKC K5 blocking and the K7 exit audit (AKC done); G-0b; G-0c/C-0b as filler |
| v0.2.84 | E-3, E-4a/b, E-6a; AFA-3, AFA-4 | S-5; S-0 `as_str` repair | SPEC PR 4 (SPEC done); E-1v ends; DOV SD starts |
| v0.2.85 | E-4c/d; AFA-5, AFA-6 | P-2 starts; ZSA A1 and A6 | SD; S4 starts; G-0d |
| v0.2.86 | E-5 (errors as values done); AFA-7; the generators decision | P-1 (after the E-4 sweeps); P-4 (after E-3 and AFA-6) | S4 |
| v0.2.87 | E-6c-2; G-1a; LH-5a; AFA-8; G-1b (merge gates: GENERATORS §9) | P-2 and P-1 end; ZSA C0 Generation A | S4 |
| v0.2.88 | G-2, G-3; G-1's Generation B; the eval's scope run; the `Box(C) <: Coroutine(R)` matcher fix beside G-2 | C0 Generation B; A3; P-3 and P-5 if N2 landed (STD done) | S4 ends; strings in the verifier's subset |
| v0.2.89 | AFA-9a (the timer node and the park token stop allocating: 0 mallocs per channel round trip, `Mutex.lock` and `timeout`; [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md)); C-1 (gated on the coroutine benchmarks), C-3 | — | DOV SF Generation B; DOV SE Generation A (D14, 2026-12-11) |
| v0.2.90 | AFA-9 Generation A (every backend operation has an in-place entry on every backend); G-4 (slipped from v0.2.89); C-2 (forwarding impl, `Dyn`), C-4 (the C-1/C-3 surface) | A4 if N2 landed (slipped from v0.2.89) | DOV SE Generation B; G3 measured on `check ./src` |
| v0.2.91 | AFA-9 Generation B (the prelude's operations take `op : *IoOp` and `std/sys` starts every operation in place: 0 mallocs per std I/O call; the four caller-less entries deleted) | — | DOV S6a (report by default) if G3, G5 and G6 hold (v0.2.90 if they hold by then) |
| v0.2.92 | AFA-9 Generation C (the cell entries deleted): AFA-9 ends | — | — |
| v0.2.93 | — | P-5 | PROVED_BY_DEFAULT UA-A (moved from v0.2.92; VERDICTS-112: the wrap and pointer-passing rules; `Pragma.AllowUnsafe` ignored) |
| v0.2.94 | the 0.3 feature freeze (moved from v0.2.90 by DOV D14 and VERDICTS-112) | — | UA-B (`Pragma.AllowUnsafe` deleted; it needs a seed that carries UA-A); DOV S6c behind its eval, the last item before v0.3.0, with the docs and pack spec sweep |
| v0.3.0 | a label release, cut right after S6c: whole-series notes, the rest of the docs pass | | the soundness claim (S) only if the open S1s are closed (not a gate) |

(DOV is [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md), dropped as a
release-two item on 2026-12-01: verification reaches new projects through its
S6a. ZSA is [`ZIG_STYLE_ALLOCATORS`](../backlog/ZIG_STYLE_ALLOCATORS.md), AKC
[`AGENT_KNOWLEDGE_CONSOLIDATION`](../reference/AGENT_KNOWLEDGE_CONSOLIDATION.md), P-n and
S-n [`STD_RUST_ALIGNMENT`](../backlog/STD_RUST_ALIGNMENT.md)'s PRs, and G-n and C-n the
PRs of [`GENERATORS`](../reference/GENERATORS.md) §10 and [`COROUTINES`](../reference/COROUTINES.md) §10.)

**v0.3.0** is the release after the 0.3 feature freeze, at about the v0.2.94
position (v0.2.90 until DOV D14 and VERDICTS-112, 2026-12-11; about early January 2027 at about 3.5
days a release). It is a label
release with the final 0.3 surface: values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, and `logic`/`lemma`. Out of
0.3: NO_LIBC, DOV S6b, ZSA A5.
v0.4.0's theme is no libc and erase by default.

**Amended 2026-12-22 (maintainer; [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. The
releases after v0.3.0 are 0.3.x, planned in [`ROADMAP`](../ROADMAP.md) ("After v0.3.0: the
0.3.x series"), which supersedes this section from v0.3.1 on: no libc is an
ordered theme there, erase by default waits for PROOF_KERNEL K6, and
"the final 0.3 surface" reads as the surface v0.3.0 starts with, changed
afterwards only under that section's rule.

**Risks.** E-4 (154 of 273 `src/` files) is the long pole. AFA-3's embedding is
the riskiest codegen. The std modules E-3, AFA-5/6, S-5, P-2 and P-4 collide
in v0.2.84 to v0.2.87, so they are sequenced so that no module is rewritten
twice in a release. The machine's heavy-lock slots, not the agent cap, bound
throughput. N2 gates P-3, P-5 and A4, and none of them blocks 0.3. C-1 has two
hard prerequisites from the coroutine audit (#2215): the O7-b bound-matching S1
and the `Feed` write-back S1, landing by v0.2.87 (target v0.2.83). If the
v0.2.88 matcher fix slips, 0.3 ships with `b.*.resume(arg)` and the forwarding
impl moves to v0.3.x ([`COROUTINES`](../reference/COROUTINES.md) §10).

## 5. Decisions the maintainer may want to make (with recommendations)

1. **A `v0.3.0` milestone.**
   - Decided 2026-12-01 (§4's release map): **v0.3.0** is cut after the 0.3
     feature freeze at v0.2.90, not at v0.2.83, because `gen` and `coro` are
     in 0.3. At that point the language surface the docs teach is the final
     one: values, origins, errors as values, `Io` as a value, `gen`, `coro`,
     no skills.
   - Under the no-compatibility rule it is a label, not a promise. Its
     purpose is to tell readers and models that "pre-0.3 Yo" is a different
     language.
2. **Lane E's start.**
   - Recommendation: phase 4 overlaps phase 3, and is not after it.
     Verification is the positioning claim (ROADMAP), and the verified-std
     bottleneck is independent of NO_LIBC.
   - The alternative is to finish NO_LIBC first, which is the faster route
     to a Zig-style hello-world.
3. **Registry before or after NO_LIBC.**
   - Recommendation: after P9. A registry is distribution and adoption work.
     NO_LIBC changes what every published binary links, and doing it first
     avoids publishing packages whose build expectations change one phase
     later.

## 6. Measurements (filled by P-PERF-0)

*(Empty until v0.2.80.)*

## 7. Not planned

These are deliberately parked, with their trigger recorded in the owning doc:
- **A `Send`-gated migrating executor** (`ThreadPool.spawn_async`). Deferred
  until after NO_LIBC P9, and only on a measured workload
  (`IO_INTERFACE_AND_STD_RUNTIME.md` §7, VERDICTS-33).
- **Porting the async runtime to Yo.** One epoll backend, as an experiment,
  after NO_LIBC P9 (same plan, §5).
- **The candidate catalogues**
  (`FSTAR_`/`LEAN_`/`GOOSE_`/`K_FRAMEWORK_`/`RUST_`/`ZIG_`/`JAI_`/`LOGIC_PROGRAMMING_ADOPTION_CANDIDATES`).
  These are pull-only, as in rule 4.
- **Polonius-only borrow cases.** A recorded divergence
  (`BORROW_CHECKER_COMPLETENESS.md` P16).
- **Windows CRT-less builds and a freestanding profile** (NO_LIBC P10).
  Decided by measurement after P9.
