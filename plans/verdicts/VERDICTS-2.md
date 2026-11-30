# Fable 5.1 design consultation #2 — verdicts (2026-10-29, workflow wf_d1f12846-c46)

Synthesizer finals (two lenses each). Raw: consult-2.json.

## V2c (decision 17)

**merge_as_built:** True

**Summary.** V2c may merge as built for v0.2.73 (r6 regeneration, post-rebase seed/tree checks, regenerated test files and fmt re-run on its final head; r5's fixpoint/cli-diff/ABBA cover the content). V1 (both lenses agree, confirmed): keep the std-generic-body exemption; it is diagnostic-only (the implicit copy still lowers to a retain), dropping it is an open-ended loop blamed inside std/collections, and it raises a std API question (readers that copy T) shared with V2b Gen B for String. One dedicated follow-up in the v0.2.74 window, before V5 Generation A merges (the plan's 'no implicit copy left to cancel' premise), with a knob-based `check ./std` ratchet meanwhile. V2 (lenses disagreed; decided for Lens B on evidence): keep the five RefCell cells permanently. The census on develop shows the handle-holding `mut(G)` globals are exactly these five plus one sibling — the other ~190 `mut(G)` are scalars/Strings — so the 'unlike 195 globals of the same shape' premise is false; B5's `mut(G) : String` carve-out is cost-driven for strings, src has 390 cell globals, the cell needs no E0916 exemption, the `_prev := replace` discard is an existing src idiom, and the cost is already inside the passing ABBA. A revert is churn; seed-gating reintroduces the two-generation boundary §5 decision 1 rejected. Drop the revert from the PR's Deferred and the plan's as-built note; keep the E0916 fix as a user S2. V3 (both agree, confirmed): accept the test edits as decision 17's Rust-parity semantics (copying &T to T needs Copy; Rc.clone is a second owner, which try_unwrap/make_mut need to be sound; T: Clone at T = Rc(P) is Rc::clone); document the unconditional Rc/Arc Clone plus `rc(h.*.clone())` deep copy, pin E0901 at the dropped `id(Rc(i32), …)` instantiation as a coverage nit, and confirm the W3 make_mut/Weak test is present on r6.

### V1 (high)

**Question.** Keep the std-generic-body exemption from decision 17's counted-handle rule in this PR and drop it in a follow-up (a), or move the remaining src sites to B6 accessors and drop it in this PR (b)?

**Chosen.** a

**Decision.** Keep the exemption in this PR (both lenses agree; confirmed). Drop it in ONE dedicated follow-up PR in the v0.2.74 window, which must merge before V5 Generation A, and which decides the diagnostic shape for std's copying readers rather than only moving the four named src sites.

**Reasoning.** Both lenses agree and the evidence supports them. (1) The exemption is diagnostic-only: an exempt std generic body still lowers its handle copy to the pre-V2c implicit retain (the PR's emit-diff shows __yo_incr_rc falling 27,923 -> 26,093, not rising), so no soundness or memory-model hole is opened; what remains is hidden sharing inside std's generic bodies, which is debt against decision 17. (2) Dropping it now is an open-ended discovery loop, not four sites: with the knob on, check ./src passes 38/276 and the 238 failures are first-error-only, with E0901 blamed INSIDE std/collections (HashMap.get / ArrayList.get read `(_ptr.add(index)).*`, a copy through T); the migration tool skips std generic bodies, so those are hand edits, and each round costs a 73-min seed build plus fixpoint, cli-diff and ABBA. (3) The question it opens is a std API decision — do readers that copy T take a Clone/Copy bound, or does the blame land at the instantiation site, or do the readers stop copying — and it is the same question V2b unique-buffers Generation B asks for String elements. That is decided once, in its own PR, not in V2c two days before the cadence cut. (4) The schedule row for v0.2.73 already records this choice and the re-measurement it asked for has been done (38/276, four distinct first-error sites).

**Conditions / follow-ups.** 1) Deadline: the follow-up lands in the v0.2.74 window and before V5 Generation A merges (V5's ceiling is v0.2.74; the plan's 'once V5 lands, the dup/drop pair optimizer has no implicit copy left to cancel' at plans/VALUES_BY_DEFAULT.md L8586 is false while exempt std bodies still emit implicit dups). Record the dependency in V2c's 'As built' note and in VBD_RELEASE_SCHEDULE's v0.2.74 row. 2) Procedure: convert src/utils.yo:447 (HashMap.get), src/types/definitions.yo:83 (SharedList.get), src/verifier/terms.yo:313 and src/doc/render_json.yo:423 to B6 accessors (get_cloned / with / in-place index), re-run check ./src with YO_DEBUG_V2C_JUDGE_STD_GENERIC=1, repeat until 276/276, then delete set_counted_handle_std_generic / counted_handle_std_generic_on and the knob in the same PR. The follow-up also decides the diagnostic shape for std readers that copy T (bound on the reader vs blame at the instantiation site); V2b Gen B for String reuses that answer. 3) Meanwhile the knob stays a documented debug knob, and `yo check ./std` under the knob is added to gates_fast.sh as a ratchet so std grows no new generic-body handle copies; no std or test may depend on the exemption being present.

### V2 (high)

**Question.** The 5 mut globals converted to RefCell cells because the v0.2.72 seed rejects G.clone() of a mut global holding an Rc over a user-Clone payload (E0916, fixed in this PR's tree only): keep until a seed carries the fix and then revert (a), keep permanently, or seed-gate the sweep (b)?

**Chosen.** keep permanently

**Decision.** Keep the five RefCell cells permanently. No revert rider, no seed gating. The E0916 fix stays in the PR as a user-facing S2 fix.

**Reasoning.** The lenses disagree; the census decides it for Lens B. On origin/develop the handle-holding `mut(G)` globals are exactly six declarations (src/env.yo:502, :4040; src/expr_info.yo:1034; src/module_manager.yo:124, :125, :146) — the five this commit converts plus `g_cached_prelude_module_value`. The other ~190 `mut(G)` globals are scalars and Strings. So Lens A's premise that the five would be 'spelled unlike the other ~195 mut(G) globals of the same shape' is wrong: after the edit, every handle-holding reassigned global in src but one is a cell, and src already has 390 cell globals. B5's decided text (plans/VALUES_BY_DEFAULT.md ~L8411) carves out `mut(G) : String` 'set once per command and read by copy' because of the copy-out/write-back cost for strings; it is not a rule that handles must be `mut(G)`, and the recursive-exemption text there even says a user Clone anywhere inside stays E0916 — exactly the case these globals hit, which this PR's fix refines (the walk stops at the prelude's Rc/Arc, a count bump that runs no payload code; the first over-broad version was caught by global_lend's ArrayList(_GlLoud)). The cell spelling needs no exemption at all, so it is the more robust form and is Rust's `thread_local! { static G: RefCell<T> }` idiom. The `_prev := G.replace(...)` discard is the same idiom src already uses (`_sv := proc_env.set(...)`), so it is not a wart. The hot-path `with` on g_synthetic_token_last and g_scope_table is already inside the ABBA (x1.0066 instructions, x1.0034 RSS) and passes. A revert (a) is a seed-gated hand edit in a later window for stylistic parity with a carve-out written for Strings, i.e. churn for nothing, and it would reintroduce a one-release dependency on the exemption's exact wording. Seed-gating the sweep (b) splits V2c into two generations across a release boundary, which §5 decision 1 rejected, and pushes the sweep past the 2026-10-31 cut.

**Conditions / follow-ups.** 1) Strike 'Taking back the RefCell edit once a seed carries this PR's E0916 fix' from the PR body's Deferred list, and in V2c's 'As built' note (r6 plan ~L8690) replace 'so a later seed can take the edit back' with the B5 rationale: a handle-holding reassigned global is a cell; the `mut(G) : String` carve-out stays for strings. 2) Keep the E0916 fix and its tests/global_lend.test.yo case; it is a real S2 for user code regardless of src's spelling. 3) Optional, non-blocking, for symmetry: `g_cached_prelude_module_value` (src/module_manager.yo:124) may become a cell in the V1 follow-up; it is not read by `.clone()` today so nothing forces it.

### V3 (high)

**Question.** Hand edits that change what a test asserts (tests/fn.test.yo drops the Rc instantiations of a generic id that copies &T; rc / deref_auto ref-count expectations move from dup/drop-cancellation and fresh-cell-from-Rc.clone semantics to second-handle semantics): accept as the intended semantics (a) or hold for a separate decision (b)?

**Chosen.** a

**Decision.** Accept all three as the intended semantics of decision 17 (both lenses agree; confirmed). No separate decision.

**Reasoning.** Each edit is the Rust-parity reading the campaign already committed to on 2026-10-13. fn.test.yo: `id :: (fn(comptime(T), val : &T) -> T)(val)` returns a copy of `&T`; Rust's `fn id<T>(v: &T) -> T { *v }` needs `T: Copy`, so rejecting the `Rc(i32)` instantiation with E0901 at the instantiation is correct and is decision 36's per-instantiation rule applied to user generic bodies uniformly; dropping the three instantiations (the i32/f64/bool ones stay) is the minimal honest edit. rc.test.yo: the old assertions (`b2 := b1` with both live and ref_count 1, 'dup/drop cancellation') made an optimizer artifact observable semantics; under decision 17 `Rc.clone(b1)` is a second owner and ref_count 2 is Rust's `Rc::strong_count`, which decision 46's `try_unwrap`/`make_mut` doors require to be exact — the old expectations were a latent unsoundness, and V5 deletes the optimizer anyway. deref_auto.test.yo: a `where(T <: Clone)` clone at `T := Rc(_P)` resolving to the prelude's Rc Clone (a count bump) is Rust's `T: Clone` with `T = Rc<P>`; the old 'fresh cell' behaviour meant `x.clone()` through the trait and `Rc.clone(x)` disagreed, a trap the PR removes, with `rc(h.*.clone())` as the explicit deep copy per the design notes.

**Conditions / follow-ups.** 1) State in the PR summary and in DESIGN/ARC docs that `Rc(T)`/`Arc(T)` is `Clone` for every `T`, the clone is a second handle, and a deep copy is spelled `rc(h.*.clone())`; confirm ARC.md's 'Arc.clone(a) makes a second handle' paragraph has the deep-copy spelling beside it. 2) Coverage nit, not a blocker: fn.test.yo lost its only 'generic fn instantiated at Rc' case; add (now if cheap, else in the V1 follow-up) a `comptime_expect_error` pinning E0901 at `id(Rc(i32), rc(123))` and a `where(T <: Clone)` variant returning `val.clone()` instantiated at `Rc(i32)` asserting ref_count 2. 3) The apparent deletion of the W3 'make_mut on the only Rc with a Weak alive' test in the develop..r5 diff is a rebase artifact (r5 predates #1656); r6 keeps it — the r6 reviewer confirms it is present and passes.

### MERGE (high)

**Question.** May the branch merge as built for v0.2.73?

**Chosen.** merge as built (r6, gates re-run)

**Decision.** Yes: merge the r6 regeneration as built once its post-rebase gates pass. No design change is required first.

**Reasoning.** All three open points resolve to the branch's current shape: the exemption stays, the RefCell cells stay, the test edits are the decided semantics. r5's gate evidence covers the content (seed v0.2.72 build, check ./src 276/276 and ./std, 45/45 language files, 9/9 internal files, cli-diff 447 with goldens inspected, codegen corpus 154/154, fixpoint, ABBA x1.0066 / RSS x1.0034, fmt and issue-refs). r6 is the same commit sequence regenerated on develop per the schedule's 'any conflict in a swept hunk regenerates the sweep' rule, so the reviewed surface is the tool commit plus the small hand-edit commits. Nothing open is a soundness or memory-model defect.

**Conditions / follow-ups.** Before admin-merging r6: (1) seed v0.2.72 `check ./src --std-path ./std` and the tree-binary check of src and std on r6's final head (the schedule's rebase rule); (2) re-run the fixpoint only if a src hunk changed outside the regenerated files, otherwise r5's verdict stands; (3) run the regenerated test files one per call (tests/rc.test.yo, tests/arc.test.yo, tests/sync/refcell.test.yo, tests/collections/hash_map.test.yo, tests/handle_constructors.test.yo, tests/fn.test.yo, tests/deref_auto.test.yo, tests/global_lend.test.yo); (4) tree-binary `yo fmt --check` on r6's changed files; (5) edit the PR body: drop the RefCell revert from Deferred (V2), name the v0.2.74 follow-up with its before-V5-Gen-A deadline and the std knob ratchet (V1), state the unconditional Rc/Arc Clone and deep-copy spelling (V3). Post-merge: cancel the PR's own battery, watch develop's battery, start the handle-ctors sweep on the merged tip.

## Arc unique-lock S1 (Gen A/B)

**merge_as_built:** True

**Summary.** Gen A (origin/fix/arc-unique-lock-gen-a, src/codegen/functions/gc_runtime.yo) is sound and merges as built for v0.2.73: the tag-preserving CAS 1->0 with acquire pairs with the acq_rel decrements, the release fetch_add unlock pairs with upgrade's acquire CAS and is required because __yo_rc_free routes on the tag bit, and __yo_arc_release_locked's dead-bit RMW agrees with __yo_arc_weak_release on exactly one free while __yo_decr_rc_atomic(NULL) makes the cleared-slot trick a no-op by construction. A1, A2, A4, A5: keep as built (both lenses agree; verified against the runtime text). A3, the one disagreement: Rust's move is the right shape for Yo (parity, O(size_of T) instead of a deep clone plus deep drop, an unconditional 'ArcWeak upgrades to .None afterwards'), and it lands in Gen B before Gen B merges rather than in a later rider, because Gen B is not a v0.2.73 piece and already owes a real-seed rebuild and gate rerun, so a rider would touch the same lines and rerun the same gate twice. Switch Rc.make_mut in the same PR (existing primitives, no seed gate), amend WEAK §3.3, and add counting-allocator make_mut rows that prove no clone or drop ran and pin the slot spelling for a &mut Self receiver. Follow-ups: file the scope-allocator placement of make_mut's fresh cell in issues/questions/, and correct the PR bodies' 'src instantiates Arc.make_mut' sentence.

### A1 (high)

**Question.** Is a fourth primitive __yo_arc_release_locked(slot) (dead bit under the lock, free when no ArcWeak, holder's slot NULLed) sound and the right shape, versus a dead bit plus backoff in upgrade?

**Chosen.** Fourth primitive taking the holder's slot and clearing it

**Decision.** Yes. Keep __yo_arc_release_locked(slot) exactly as built in Gen A (src/codegen/functions/gc_runtime.yo, origin/fix/arc-unique-lock-gen-a d6c360ae9).

**Reasoning.** Both lenses agree and the runtime text confirms it. The cell must go from locked (strong 0) straight to dead: __yo_arc_weak_upgrade refuses a zero count, so no strong handle can appear between the move-out and the fetch_or; and the free agreement is the one __yo_arc_release_weak_held already uses (strong side frees iff the acq_rel fetch_or read weak == 0; __yo_arc_weak_release frees iff its CAS left DEAD|1), so exactly one side frees under any interleaving with a concurrent last-ArcWeak drop. The rejected alternative is unsound for exactly the reason the PR gives: with strong restored to 1 and the dead bit set, the last ArcWeak's release sees DEAD|1 and frees the cell while the owner's handle still points at it. Clearing the slot is Yo's mem::forget: an Arc handle is copyable, moving it into __yo_ptr_write emits an incr, and __yo_decr_rc_atomic returns on NULL, so the scope's later release is a no-op by construction. __yo_rc_free routes on the tag bit, which the lock preserved, so the free reaches the allocator that placed the cell.

**Conditions / follow-ups.** None blocking. Reviewability nit for Gen B: one comment line in try_unwrap saying that `&self` lowers to the cell pointer while addr_of(self) is the slot would save every reader the double-take.

### A2 (high)

**Question.** Is unlock = fetch_add(1, release) rather than store(1), with the lock CAS to (cur & __YO_RC_TAG) and acquire-on-success/relaxed-on-failure, the correct memory-ordering and representation choice?

**Chosen.** Tag-preserving CAS 1->0 (acquire/relaxed); fetch_add(1, release) unlock

**Decision.** Yes, and the fetch_add is required, not stylistic.

**Reasoning.** Both lenses agree and I verified __yo_rc_free (src/codegen/types/generation.yo, both alloc ABIs) reads ref_count & __YO_RC_TAG to route an allocator-placed cell's free through its owner prefix; Rust's store(1, Release) would clear the tag and send such a cell to __yo_free. Under the lock nothing else can touch the count word (upgrade refuses 0; every other strong handle is a copy of one only the holder has), so fetch_add and a tag-preserving store are equivalent in effect, and fetch_add needs no second load. Orderings match Rust's make_mut: acquire on the successful CAS pairs with the acq_rel decrements of the handles that went before; relaxed on failure is enough because nothing is acted on; release on the unlock pairs with upgrade's acquire CAS so a later upgrader sees writes made under the lock. The raw weak read is acquire where Rust uses relaxed: stronger and harmless.

**Conditions / follow-ups.** Keep the gc_runtime_atomics pin on these orderings.

### A3 (medium)

**Question.** Gen B make_mut clones when an ArcWeak shares the cell (WEAK §3.3, Rc.make_mut) versus the issue's plan and Rust: move the payload to a fresh cell and hand the old one to the ArcWeaks as dead. Which fits Yo?

**Chosen.** Rust's move-out under the lock, for Arc and Rc together, landed in Gen B

**Decision.** Move, as Rust does, and do it in Gen B before Gen B merges (not in a later rider). Arc.make_mut under the lock: weak == 0 -> unlock and write in place; weak != 0 -> payload := __yo_ptr_read(addr_of(self.*)); __yo_arc_release_locked(slot of self); self = arc(payload). Lock failure -> clone as today. Switch Rc.make_mut to the same move in the same PR (ptr_read + __yo_rc_forget_payload + self = rc(payload); the assignment's release of the forgotten cell goes through the weak-held path with type_id/dispose_fn cleared, so the old cell goes to the Weaks dead without a payload drop), and amend WEAK §3.3's 'Rust moves the payload out in that case; Yo clones' sentence.

**Reasoning.** Both lenses agree the clone is sound and that the move is the right long-term shape: Rust parity where Yo follows Rust (both Rc::make_mut and Arc::make_mut move); cost O(size_of T) instead of a deep clone plus a deep drop of the old payload on the common copy-on-write shape (one writer, weak observers); the doc comment's claim 'an ArcWeak to the only Arc's cell upgrades to .None afterwards' becomes unconditional at return instead of 'except for an upgrade that raced the unlock'; and no implicit deep copy hides inside the door whose job is to grant exclusive access, which is what the explicit-copy campaign is about. §3.3's 'Yo clones' was written before any lock primitive existed and is a simplification, not a Yo-specific semantic. The lenses differ only on timing. I side with doing it now: Gen B is not part of v0.2.73, it merges only on the v0.2.73 seed, and the PR body already requires a rebuild on the real seed plus a rerun of arc/rc/send_sync/thread and the TSan corpus before merge, so the gate rerun Lens B counts as the cost of changing is already scheduled. A later rider would touch the same prelude lines twice, amend §3.3 twice and re-run the same gate a second time. The move needs no new primitive (Gen A's four carry it, and Rc's uses existing ones), so v0.2.73's Gen A is unchanged. The honest cost is one body swap per handle and one test row.

**Conditions / follow-ups.** Gen B must add a make_mut row beside the try_unwrap one: counting allocator, a live ArcWeak on another thread, assert the write landed in a fresh cell, no Clone ran (a counting Clone impl) and no payload drop ran, the old cell stays live until the ArcWeak frees it, and the ArcWeak upgrades to .None after the call. That row also settles the one real implementation risk: the slot spelling for a &mut Self receiver (try_unwrap uses addr_of(self) on a sink receiver; make_mut's `self` already casts to the cell pointer, so the slot must be spelled and verified, not assumed). Same row for Rc with a Weak. Update the parked text in plans/backlog/SEED_VERSION_AUTOMATION.md and WEAK §3.3; correct the doc comments. Non-blocking, pre-existing on the clone path too: self = arc(payload) places the fresh cell with the scope allocator, not the old cell's recorded allocator (Rust keeps the original allocator); file it in issues/questions/ with a recommendation.

### A4 (high)

**Question.** Gen B try_unwrap skips the weak-count read and always ends the locked cell through __yo_arc_release_locked, freeing immediately when no ArcWeak exists. OK?

**Chosen.** Single path through __yo_arc_release_locked

**Decision.** Yes, keep it as built.

**Reasoning.** Both lenses agree. This is Rust's try_unwrap exactly (drop the implicit Weak, which deallocates iff the weak count is then zero). The fetch_or already returns the weak word that decides the free, atomically; a prior read would be a second atomic op whose result could be stale by the RMW. One path mirrors __yo_arc_release_weak_held, so there is one dead-handoff protocol to review. The Gen A second test row covers both outcomes.

**Conditions / follow-ups.** None.

### A5 (high)

**Question.** Names: __yo_arc_weak_count_raw and __yo_arc_release_locked (taking a slot, not a cell). OK?

**Chosen.** As built

**Decision.** Keep both names as built.

**Reasoning.** Both lenses agree. release_locked names the state it ends from, in the __yo_arc_release_weak_held family; the slot parameter is honest for the one primitive whose contract is about the holder's handle, has precedent in __yo_rc_forget_payload taking the handle's address, and is stated in the C comment and the prelude extern doc. weak_count_raw says how it differs from __yo_arc_weak_weak_count (no strong-count gate) and is prelude-internal, called only under the lock. A rename would re-land Gen A before the cut for a cosmetic gain.

**Conditions / follow-ups.** None.

### merge (high)

**Question.** May the branch merge as built for v0.2.73?

**Chosen.** true for Gen A; Gen B changes first

**Decision.** Gen A (origin/fix/arc-unique-lock-gen-a): merge as built before the v0.2.73 cut. Gen B (origin/fix/arc-unique-lock-gen-b): not a v0.2.73 piece; revise make_mut per A3 (Arc and Rc), add the test rows, then merge on the v0.2.73 seed after the real-seed rebuild and the four test files the PR body names.

**Reasoning.** Every decision leaves Gen A's four primitives, tests and pins untouched; the A3 move uses exactly those primitives. Gen A is unconditionally emitted static inline text with no callers in src or std, so the cut absorbs it with no user-facing change. Gen B has schedule slack until the seed bump and already owes a real-seed rebuild and gate rerun, so revising it now costs nothing on the cadence.

**Conditions / follow-ups.** Fix one imprecision in both PR bodies: src does not instantiate Arc.make_mut or Arc.try_unwrap (only Rc.make_mut, in env.yo and comptime_expect_error.yo); the seed gate holds for the campaign's seed rule and because the prelude's extern names a symbol a pre-v0.2.73 seed does not emit (a seed-compiled caller fails at C link). The three cli-case GOLDEN-DIFFs Gen B reports (array_list.yo:1783/1784, the two lsp goldens after #1655) belong to develop, not this piece.
