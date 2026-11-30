# Fable consultation #4 (wf_32a34a36-e0c, 2026-10-29 ~17:00 CST): W5 / W6a

**merge_as_built:** True

**Summary:** Both lenses agree on every semantic decision (W1 ArrayList(Self) not Acyclic until B8, W2 Rc children with a Weak parent not Acyclic, W3 raw pointers followed, W4 declared impls trusted / negative taints / Dyn opaque, W5m hand-edited SAFETY sentences, W6 async Mutex and _Core derived, W7 epoch-bounded per-node memo, W8 flag only for auto with stamps already keyed on compiler version and binary, W9 collector-only cases deleted, W10 cycle_collector.test.yo kept) and on shipping the flip in v0.2.73; all are confirmed as the right long-term choices for Yo and consistent with Rust. The one disagreement is merge_as_built: Lens A blocked on the WEAK.md `Tree` example (Box children + Weak(RefCell(Self)) parent, populable only one level deep). I read origin/vbd/w5-acyclic-weak-edges:docs/en-US/WEAK.md: the constructible Rust parent-pointer idiom (`Node`, Rc children, Weak parent, built and asserted) is already the doc's 'A parent pointer' section, and the Acyclic section already states that this idiom is not Acyclic because nothing in its type stops a child edge pointing at an ancestor. So the sentence A demanded is present, and what remains is a naming nit on a derivation example, a non-blocking follow-up. Verdict: both pieces may merge as built, in the planned order (V2c, W5, W6a). Lens B is also right that `auto` is still smoke-tested by three cli-cases on the W6a branch, so A's 'nothing exercises auto' is overstated. Two release conditions, not merge conditions: measure per-round RSS of a resident compiler (`yo build --watch --profile` ~10 rounds) with the collector-free binary versus the W5 binary before cutting v0.2.73, and lead the release notes with the default flip, the unsupported `auto` escape hatch removed at W6b, and the leak oracle.

### W1: ArrayList(Self): pinned NOT Acyclic until B8, or special-cased as Acyclic now?

**Decision:** Keep as built: NOT Acyclic until B8.

**Option:** pinned NOT Acyclic until B8

**Reasoning:** Both lenses agree and the evidence supports them. Acyclic has one meaning (no strong cycle reachable by construction), and on this seed ArrayList is a shared ref object: `struct(kids : ArrayList(Self))` genuinely admits a cycle (clone the list handle into a node, push the node into the list). A special case would be a hard-coded lie in the evaluator that contradicts the runtime, matches no std bound, and would be reverted at B8 one release later. tests/send_sync.test.yo:368-378 pins the honest verdict and its comment names the flip; docs/en-US/WEAK.md:125-127 states the limitation to users.

**Conditions / follow-ups:** B8's PR flips the `SsListNode` row in tests/send_sync.test.yo, deletes the 'for now' ArrayList sentence in docs/{en-US,zh-CN}/WEAK.md and the 'until B8' note in plans/backlog/WEAK_AND_UNCOLLECTED_RC.md §4.

**Confidence:** high

### W2: Trees with a Weak parent: are Rc children acceptable, or only Box children?

**Decision:** Keep as built, and merge as built: Rc children with a Weak parent are NOT Acyclic. Lens A's required doc change is not required.

**Option:** Box children Acyclic; Rc children not; no pre-merge doc edit

**Reasoning:** The rule is sound and Rust-consistent: nothing in `children : ArrayList(Rc(RefCell(Self)))` stops a child edge from pointing at an ancestor, so accepting it would be the coinductive answer the two closed S2 issues removed. On Lens A's doc objection I checked origin/vbd/w5-acyclic-weak-edges:docs/en-US/WEAK.md. The constructible parent-pointer idiom (`Node` with Rc children and a Weak parent, built and asserted) is already the doc's 'A parent pointer' section (lines 87-103), and the Acyclic section already says, verbatim, 'A tree whose children are Rc handles, like the parent-pointer example above, is not Acyclic: nothing in its type stops a child edge from pointing back at an ancestor' (lines 123-125). So the sentence Lens A wants added is present, and a reader looking for how to build a tree copies `Node`, not `Tree`. What remains of A's point is a nit: the derivation example `Tree` (Box children, `Weak(RefCell(Self))` parent, line 115) is only populable one level deep (children of a root held in `Rc(RefCell(Tree))`; a Box-owned child has no cell to downgrade from), so its name invites a misreading. That is a one-clause doc annotation, not a merge gate: the example is a type-derivation pin, the test row (send_sync.test.yo:365) is explicitly commented as 'a Weak/ArcWeak edge is no edge', and the assertion it makes is true.

**Conditions / follow-ups:** Non-blocking follow-up, in W6b's doc pass or any later doc PR: in docs/{en-US,zh-CN}/WEAK.md 'The Acyclic marker', either rename `Tree` to something like `Shape` or add one clause ('the parent can only name a root held in an Rc; the example shows the derivation, not a usable tree'), and in tests/send_sync.test.yo rename the `SsWeakParent` message from 'a weak-parent tree is Acyclic' to 'a weak edge is no edge'.

**Confidence:** high

### W3: Raw pointers: followed as edges, or treated as leaves?

**Decision:** Keep as built: follow the pointee.

**Option:** followed as edges

**Reasoning:** Both lenses agree. Yo cannot distinguish an owning raw pointer (Box's `*V`, a value's `?*E` buffer, Channel's `*T`) from a non-owning one at the type level, and the owning ones are how std's trees and buffers hold their contents; treating `*T` as a leaf was the 2026-10-22 S2 (a cyclic cell behind a pointer derived Acyclic). Following is the conservative direction: a false 'not Acyclic' costs a declaration (now pragma-free); a false 'Acyclic' makes the marker worthless. Deleting the unconditional prelude `impl(*T, Acyclic())` and `impl(Array, Acyclic())` follows, since both encoded the leaf rule. The W6a measurement shows no std type newly tracked under `auto`, so no std intrusive structure changed its tracking.

**Conditions / follow-ups:** W6b's doc text should say that once the declared form is gone, a type with a non-owning raw back pointer cannot be Acyclic and should use Weak; acceptable since raw pointers are unsafe-only.

**Confidence:** high

### W4: Declared impl(T, Acyclic()): trusted without entering, negative impl taints, Dyn not Acyclic — or verify declared impls?

**Decision:** Keep as built: trusted, negative taints, opaque leaf via type_implements_trait.

**Option:** trusted declared impl

**Reasoning:** Both lenses agree. A declaration exists only to override the walk where it is conservative (W1's ArrayList until B8, W3's non-owning pointers, a generic Dyn the author knows is inert); verifying it makes it a no-op, and it is work on a form W6b deletes in v0.2.75. Trusting a generic impl under its where-clause (the re-entry guard answering 'not declared') is the inductive answer and matches how Send's generic impls are read; it is pinned by the `Mutex(T) where T <: Acyclic` row. Plain `Dyn` not Acyclic is right (payload erased); `Dyn(Trait + Acyclic)` answers through the required-trait list, Rust's `dyn Trait + Send`. Dropping the pragma is right: the pragma marks claims whose falsity is UB; a false Acyclic claim leaks, which is memory-safe.

**Conditions / follow-ups:** W6b re-decides whether a convention-only declared form survives after counting how many src/std/tests sites (the 48 decision-21 declarations are the test) would lose Acyclic with no Weak remedy; and checks that a `Dyn` whose required-trait list names Acyclic satisfies a user's where-clause.

**Confidence:** high

### W5m: std SAFETY comments edited by hand, or a yo fix migration?

**Decision:** Keep as built: hand edits; the compiler's own comments stay until W6b.

**Option:** hand edits

**Reasoning:** Both lenses agree. Every affected comment also justifies Send, so the edit removes a clause inside prose, which no structured `yo fix` mode can do safely or reviewably; a migration for prose is the compatibility scaffolding the no-compat rule forbids, and it would move cli-case goldens for a one-shot edit already done on seven std files. A user's stale SAFETY sentence is harmless. The compiler's decision-21 declarations are dead at W6b, so their comments die with them in one diff.

**Conditions / follow-ups:** W6b deletes the 48 decision-21 declarations together with their SAFETY comments.

**Confidence:** high

### W6: async Mutex / _Core Acyclic declarations removed because the walk derives them?

**Decision:** Keep as built: removed.

**Option:** removed

**Reasoning:** Both lenses agree. A declaration duplicating the derived answer is dead weight that can only drift; the old `where(T <: Acyclic) Mutex(T)` impl was the shape that hid the 2026-10-21 coinductive bug. tests/send_sync.test.yo pins both directions (`AsyncMutex(i32)` Acyclic, `AsyncMutex(SsArcNode)` not), and fewer trusted claims in std is strictly safer under `auto`.

**Conditions / follow-ups:** None.

**Confidence:** high

### W7: Caching: per node for one trait-impl epoch, not cached when a walk is unresolved?

**Decision:** Keep as built.

**Option:** per-node memo keyed by nominal instance id, epoch-invalidated, skipped for unresolved walks

**Reasoning:** Both lenses agree. Invalidation is correct (a later declared or negative impl bumps `trait_impl_epoch`; a node's structure is otherwise fixed); keying by instance distinguishes `Option(Box(Self))` from `Option(Rc(Self))`; not memoizing a walk that asked a leaf through `type_implements_trait` is right because that answer depends on where-clauses in scope, and not memoizing an empty self shell is right because it is not final. Whole-walk rather than per-SCC disabling is conservative and purely a perf choice; ABBA shows x1.0003 instructions, so the memo is not load-bearing and there is nothing to optimize.

**Conditions / follow-ups:** None.

**Confidence:** high

### W8: W6a mechanics: build runner passes --cycle-collector only for auto; libraries default off; compiler self-builds without the collector?

**Decision:** Keep as built.

**Option:** as built

**Reasoning:** Both lenses agree and I verified the stamp inputs: src/build_runner.yo:1566-1568 on the W6a branch hashes `yo-version` and `yo-binary`, so a v0.2.73 compiler re-stamps every artifact and no stale `auto`-built artifact is reused despite the default argv being unchanged. Emitting the flag only for the non-default keeps child argv, stamps and build goldens unchanged (least churn). Libraries defaulting off is consistent with the executable default, and the mixed-mode question pre-exists in the other direction and dies with the knob at W6b. Building the compiler without the collector is precondition 3's measurement, and the numbers are favourable (RSS x0.925, instructions x0.873).

**Conditions / follow-ups:** See SHIP condition (1): measure a resident compiler process before cutting v0.2.73.

**Confidence:** high

### W9: Collector-only test cases deleted, or pinned to --cycle-collector auto until W6b?

**Decision:** Keep as built: deleted.

**Option:** deleted

**Reasoning:** Both lenses agree; this is the maintainer's standing rule (2026-10-23/24: no new or rebuilt collector coverage; a change that removes such a case deletes it). The five corpus programs and the explicit_allocators case assert the collector's behaviour, not anything that survives W6b; pinning would add per-program flags to the corpus harness and an `auto` variant of a case, all deleted two releases later. On the disagreement about CI coverage of `auto`, Lens B is right: I verified that three cli-cases on the W6a branch still run under `--cycle-collector auto` / `CycleCollector.Auto` (build-cycle-collector-off, cycle-collector-off-leaks-a-cycle-the-debug-heap-reports, weak-frees-its-cell-at-the-last-weak-under-both-modes), so `auto` is smoke-tested, not untested. It is still unsupported in the 'document, do not fix' sense.

**Conditions / follow-ups:** Release notes and the CYCLE_COLLECTION.md banner (the W6a banner already says 'off by default' and 'being removed') should add that `auto` is unsupported from v0.2.73 and removed at W6b, and that a bug in `auto` gets an issues/ doc, no fix. W6b deletes the three auto-naming cli-cases with the knob.

**Confidence:** high

### W10: tests/cycle_collector.test.yo: keep until W6b, delete now, or skip under the oracle?

**Decision:** Keep as built: keep until W6b.

**Option:** kept as is

**Reasoning:** Both lenses agree. The file is mode-aware (reads `__yo_cycle_collector_off`) and passes under every CI configuration; no job runs the suite with the leak verdict on, so skipping under the oracle is harness code for one release. Under the new default it is the only in-suite pin of the `off` runtime's contract that v0.2.73 ships (a garbage cycle leaks deterministically, Gc.collect is a no-op, tracked_count is 0, a Weak-broken cycle does not leak), which is the W6b end state; deleting it now loses that.

**Conditions / follow-ups:** W6b strips the `collector_off()` switch and the `auto` arms and keeps the leak-and-Weak rows as the permanent regression file (e.g. tests/rc_cycles.test.yo), or deletes it with std/gc if nothing survives.

**Confidence:** high

### SHIP: Should anything here NOT ship in v0.2.73, given cycles now leak by default?

**Decision:** Ship both pieces, flip included, in v0.2.73, with two release conditions (not merge conditions).

**Option:** ship the flip

**Reasoning:** Both lenses agree. The flip is the plan's §5 Q1 position with the maintainer's agreement; both preconditions hold in seed v0.2.72 (Weak/ArcWeak shipped, the `--allocator debug` oracle exists, and `yo test` links LSan by default so a leaked Rc cycle fails a test). The schedule puts W6b in v0.2.75 and needs a PUBLISHED Off release before it (precondition 3 is real-project exposure, not corpus exposure); slipping the flip leaves zero slack. The corpus result (5,711 pass / 24 fail, 21 by design, 3 pre-existing) says no test outside the collector's own file leaks a cycle; `auto` is one flag away for one release; and the collector-less compiler uses less memory, not more. The one unmeasured risk is a long-lived compiler process (`yo check --watch`, `yo lsp`): 60 compiler records can reach themselves through ref containers, and only a resident process would show a real cycle growing RSS per round.

**Conditions / follow-ups:** Release conditions before cutting v0.2.73: (1) run `yo build --watch --profile` or `yo check ./src --watch` for ~10 rounds with the collector-free tree binary and with the W5 (collector) binary and compare the per-round RSS trend; growth only in the collector-free binary means file the cycles as issues for Weak before W6b, and build the compiler with `cycle_collector : .Auto` in build.yo for this release only if the growth is material. (2) The release-notes curation pass leads `## Changes` with the default flip, the `auto` escape hatch (`--cycle-collector auto` / `build.CycleCollector.Auto`, unsupported, removed at W6b), and the oracle (`--allocator debug`, `yo test` LSan). Also: merge in the planned order (V2c, W5, W6a), and the two cli-cases already red on develop from #1655/#1656 (check-derive-clone-container-non-clone-elem, lsp-completion) need re-recording by their owner before the cut battery is trusted; they are not this stack's.

**Confidence:** high
