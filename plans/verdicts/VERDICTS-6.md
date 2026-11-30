# Fable consultation #6 (wf_ebd5fc73-563, 2026-10-29 ~22:00 CST): allocator v2 Gen B + Box layout

**merge_as_built:** True

**Summary:** Both lenses agree on every A/X decision and on v0.2.73; I confirm all of them against the branches. Both PRs may merge as built, in v0.2.73, after V2c, PR1 then PR2. No code change is required. The one divergence is A3's body text, and the evidence sides with Lens B: PR1's body (/home/yiyiwang/Workspace/Yo-wt/v0273/pr/alloc-v2-gen-b.md line 99) says HashSet and Deque 'keep only Clone', but on origin/vbd/box-layout neither implements Clone (hash_set.yo:48 derives it for HashSetError only; deque.yo:286-305 has only per-element get_cloned/front_cloned/back_cloned). Fix that sentence before merge (text only: 'HashSet and Deque implement no Clone today; Clone + clone_in for both is a v0.2.74 follow-up'); the squash commit inherits the body, so it should be true. Decisions kept: docs-only migration (every tree caller rewritten by script, no external users, a parser-level reordering repair costs more than the migration); trailing defaulted `alloc :` (ALLOCATOR_PLACEMENT rule 2, the rc/box/arc shape, seed-free because every new() stays valid); clone_in on the four Clone-bearing types; Allocator inert everywhere in the mutation summary (verified: one guard line through the pre-existing is_prelude_allocator_struct opaque-handle predicate, the only emit change a sound dropped borrow assert in HashMap.clone); the private-helper rename; the u64 flags word (the maintainer's recorded scheme; the vtable-word discriminator saves 8 bytes only on placed cells and is rejected); max(8, align) header (minimum correct; the aligned-family branch rounds to a multiple of al per C11, prelude:10258); the shared Allocator.alloc prefix layout (same 24/32 bytes as a bespoke header, one (size, align) discipline for allocator authors); the size_of probe (exactly align_of(T) in C11, prelude:10275; delete _BoxAlignProbe in the v0.2.74 window once the v0.2.73 seed carries generate_alignof); Box.allocator as the only owner API (forced by owner-prefix-only-on-placed). Follow-ups: the A3 body fix before merge; one sentence in ALLOCATOR_PLACEMENT A2 stating the inert-Allocator borrow contract; Clone + clone_in for HashSet/Deque, the probe -> align_of flip and the v1 vtable emitter deletion in v0.2.74; the pre-existing `ends_with("prelude.yo")` nit in is_prelude_allocator_struct.

### A1: Migration for the deleted new_in/with_capacity_in: docs table only vs a `yo fix --migrate` repair.

**Decision:** Keep as built: the docs table only.

**Option:** docs table (as built)

**Reasoning:** Both lenses agree and the evidence supports them. Every in-tree caller was rewritten by script and none survives outside the two migration tables (std, src, tests, docs, pack, skills verified on the box-layout tip); there are no external users. The repair would need a parser-level argument reordering (`with_capacity_in(a, n)` -> `with_capacity(n, alloc : .Some(a))`), its own cli-case goldens, and then its own retirement under the no-scaffolding policy. The existing `--migrate` modes exist for lexer-signalled sweeps of hundreds to thousands of sites; two mechanical spellings do not clear that bar, and the plan expected no repair.

**Conditions / follow-ups:** None. If an external consumer turns up callers, the two sed lines in the PR's migrate.py are the repair.

**Confidence:** high

### A2: Where `alloc` goes: trailing defaulted parameter vs leading parameter vs separate *_in functions.

**Decision:** Keep as built: trailing `(alloc : Option(Allocator)) ?= .None`, passed by name as `alloc : .Some(a)`.

**Option:** trailing defaulted parameter (as built)

**Reasoning:** Both lenses agree. This is ALLOCATOR_PLACEMENT rule 2 verbatim and the shape `rc`/`box`/`arc` already carry on develop, so the placement surface has one spelling. A leading parameter cannot carry a default without making every `new()` spell it; separate `*_in` functions are Rust's workaround for lacking default arguments and would double every constructor (Rust puts the allocator last too). The default is also what makes B2a seed-free: every `new()`/`with_capacity(n)` stays valid. The `Option` wrapper is forced by the rule that a `?=` default is a compile-time value (`Allocator.global()` is not). A named trailing argument is the clearest form for LLM-written code: placement is visible and labelled, omission means global.

**Conditions / follow-ups:** The plan's own follow-ups stand: static-argument inference (A2) and the B2b deletion of the codegen scope hooks after V5 Generation A.

**Confidence:** high

### A3: `clone_in` only on ArrayList, HashMap, String and StringBuilder, or on every container?

**Decision:** Keep the four plan-named types as built. Correct one sentence in PR1's body before merge (text only, no code change). File Clone + clone_in on HashSet and Deque as a v0.2.74 follow-up.

**Option:** four types (as built), with a body wording fix and an additive follow-up

**Reasoning:** The lenses diverge only on the body text, and the evidence sides with Lens B: /home/yiyiwang/Workspace/Yo-wt/v0273/pr/alloc-v2-gen-b.md line 99 says `HashSet` and `Deque` 'keep only `Clone`', but on origin/vbd/box-layout std/collections/hash_set.yo has no `Clone` impl (line 48 derives it for `HashSetError` only) and std/collections/deque.yo has only per-element `get_cloned`/`front_cloned`/`back_cloned` (lines 286-305). So 'all containers' was never a 3-line delegation: it needs a `Clone` impl first, which is its own decision-12 surface with its own test rows and does not belong in a 63-file BREAKING PR under cut pressure. The four built types are exactly the ones with `Clone`, and `Clone` delegating to the private `_clone_placed(self.allocator())` keeps decision 12 with one code path. The long-term invariant 'every placeable container has Clone and clone_in' is right and cheap (HashSet delegates to `_map.clone_in(a)`; Deque is ~20 lines) but additive.

**Conditions / follow-ups:** Before merge: rewrite decision 3 at line 99 of the PR body to 'HashSet and Deque implement no Clone today; Clone + clone_in for both is a v0.2.74 follow-up'. The follow-up is not a cut condition; record it under Deferred and in ALLOCATOR_PLACEMENT's as-built note.

**Confidence:** high

### A4: The S3 fix: treat `Allocator` values as inert in the mutation summary everywhere, or special-case `_stamp`?

**Decision:** Keep as built: the prelude `Allocator` struct roots nothing, everywhere.

**Option:** inert everywhere (as built)

**Reasoning:** Both lenses agree and the diff confirms it: one guard line (`is_prelude_allocator_struct(&ty) => false`) in `_msp_type_contains_pointer_inner` of src/evaluator/effects/mutation_summary.yo, using the predicate that already exists on develop and already drives the opaque-handle representation, plus `_stamp` taking an `Allocator` instead of its two raw words. An `Allocator` is `{ctx, vtable}`: private allocator state and an immortal vtable; nothing a safe caller owns is reachable through it except via vtable functions, which sit behind the unsafe boundary `_msp_allocator_slot` already relies on. A `_stamp`-only exception would leave every other place that copies an Allocator into a record (containers' owner prefix, Box's `_BoxOwner`, user allocators by value) producing the same shell misclassification one at a time. The emit-diff shows the only observable change is a dropped `__yo_borrow_assert_unborrowed` in `HashMap.clone`, a sound precision gain.

**Conditions / follow-ups:** Add one sentence to ALLOCATOR_PLACEMENT A2's opaque-handle text: 'the borrow checker treats an Allocator as rooting no Yo storage; an allocator whose ctx points at Yo storage is an unsafe boundary'. Pre-existing nit, not this PR's: `is_prelude_allocator_struct` matches `ends_with("prelude.yo")`, which would accept a user module named `xprelude.yo`; a separator-prefixed suffix is a one-line follow-up.

**Confidence:** high

### A5: Private helper `_alloc_with_capacity_in(alloc, cap)` renamed `_alloc_with_capacity(cap, alloc : Option(Allocator))`?

**Decision:** Keep as built.

**Option:** renamed, public argument order (as built)

**Reasoning:** Both lenses agree. The `_in` suffix now names a deleted convention, and a private helper whose parameter order differs from the public `with_capacity(n, alloc :)` it serves is a trap for the next reader. Two std-test callers, both updated. Zero risk.

**Conditions / follow-ups:** None.

**Confidence:** high

### X1: Box placed-cell marker: a full u64 flags word with a placed bit, a tagged payload pointer, or a nullable owner pointer?

**Decision:** Keep as built: a u64 flags word, `_BOX_PLACED = 1`.

**Option:** flags word (as built)

**Reasoning:** Both lenses agree. This is the maintainer's 2026-10-24 decision verbatim ('an 8-byte flags word ... with the tag bit set only when the box is placed') and it mirrors Rc's count-header-plus-tag scheme. A tagged payload pointer would put a mask on every deref and turn a std-only PR into a codegen PR (`unique_box_payload_type`, drop_dup) with a seed story. The nullable owner pointer (vtable word as discriminator) saves 8 bytes only on placed cells, ties placed-ness to the owner record's field order, and leaves a global cell with no header word to share with Rc/Arc's one-word-before-payload shape; the global path, which carries the measured win (164.1 -> 100.6 MB at 4M Box(i64)), is identical under both. Rejected. The compiler is untouched and its emitted C byte-identical.

**Conditions / follow-ups:** Do not spend the 63 spare bits speculatively; a future flag needs its own decision.

**Confidence:** high

### X2: Header size `max(8, align_of(T))`?

**Decision:** Keep as built.

**Option:** max(8, align_of(T)) (as built)

**Reasoning:** Both lenses agree and the plan says it verbatim. A fixed 8-byte header puts a 16-aligned payload at offset 8 under `__yo_malloc`'s 16-aligned block, so it cannot work for `al = 16` without over-allocating and sliding, which costs the same 8 bytes anyway. `max(8, al)` is the minimum correct header: `h` is a multiple of `al` in every case, so payload and flags word are aligned under both `__yo_malloc` (al <= 16) and `__yo_aligned_alloc` (al > 16; prelude line 10258 rounds the size to a multiple of `al` as C11 requires). The common cases get the full 16 -> 8 win.

**Conditions / follow-ups:** None.

**Confidence:** high

### X3: Placed cell reuses `Allocator.alloc`'s prefix layout (+8 bytes over PR1's placed layout) vs a bespoke `{owner, flags}` header?

**Decision:** Keep as built.

**Option:** Allocator.alloc's prefix layout (as built)

**Reasoning:** Both lenses agree. The +8 is the flags word, which every variant with a separate discriminator pays; for `al <= 8` a bespoke `{owner(16), flags(8)}` header is byte-for-byte the same 24 bytes as `span(16) + h(8)`, and for `al = 16` both pad to 32, so the bespoke layout buys nothing and would be a third owner-record convention beside `_prefix_of` (std/allocator.yo) and codegen's placed-Rc `__yo_alloc_prefix_t`. The shared layout gives every allocator author one discipline: a placed Box asks the vtable for `(span + h + size, span)` and frees with the same pair, the (size, align) contract the containers use and the ledger/counting-vtable tests check. Arithmetic verified: owner at hdr-16, flags at hdr+h-8, payload at hdr+h, all aligned; the drop's free mirrors the alloc; tests/explicit_allocators.test.yo pins 32 bytes for a placed Box(i64). The 8 extra bytes land only on the explicit, rare path.

**Conditions / follow-ups:** None.

**Confidence:** high

### X4: Alignment read through a `size_of` probe because the seed cannot transpile `align_of` of an extern-holding type?

**Decision:** Keep as built, as a seed-gated interim; flip to `align_of(T)` once SEED_VERSION carries the v0.2.73 seed.

**Option:** size_of probe now, align_of after the seed bump (as built)

**Reasoning:** Both lenses agree. `size_of(struct(_pad : u8, _v : T)) - size_of(T)` is exactly `align_of(T)` in C11 (`_v` sits at the first offset aligned for T; sizeof(T) is a multiple of alignof(T), so no trailing pad changes the difference), confirmed at prelude line 10275. A degenerate result still yields `h = 8` and the malloc path, so it cannot mis-size a cell. It folds at -O2 (runtime ABBA +0.0005% instr, 0.00% RSS); the cost is one probe struct per Box(T) (+0.40% emitted C). The alternative, leaving `box` at 16 for one more release, forfeits the PR's point for every `al <= 8` payload and leaves the aligned-family path unwritten. The swap is recorded in SEED_VERSION_AUTOMATION on the branch, and std/thread.yo boxing an extern-holding type is exercised.

**Conditions / follow-ups:** Generation B in the v0.2.74 window: `_align()` becomes `align_of(T)` and `_BoxAlignProbe` is deleted; do not keep the probe as a fallback. The >16 aligned-family branch has no test because no Yo type is over-aligned; leave it on Deferred.

**Confidence:** high

### X5: `Allocator.owner_of` no longer works on a Box payload; `Box.allocator` is the API?

**Decision:** Keep as built.

**Option:** Box.allocator only (as built)

**Reasoning:** Both lenses agree. It is forced by the maintainer's decision that only a placed Box carries the owner prefix: a global cell has no record before its payload, so `owner_of` on a Box payload cannot be sound under any marker choice. `owner_of` is documented as the owner of a block `Allocator.alloc`/`realloc` returned, and every remaining use is exactly that; the single Box-payload use (tests/rc.test.yo) was migrated to the already-documented `Box.allocator`. Teaching `owner_of` Box's header would couple std/allocator.yo to Box's layout for one test. Typed accessors over raw-pointer probing is also Rust's direction (`Box::allocator`).

**Conditions / follow-ups:** None.

**Confidence:** high

### REL: Do both PRs belong in v0.2.73, or should they wait for v0.2.74?

**Decision:** Both ship in v0.2.73, merged after V2c, PR1 then PR2.

**Option:** v0.2.73

**Reasoning:** Both lenses agree. The plan of record (VBD_RELEASE_SCHEDULE, revision 2026-10-28) names exactly these two pieces for this window, which already carries API breaks (B6-c's E0914, the handle-ctors sweep); 'BREAKING std API in a patch release' is not a new category under the single-user no-shims policy, and B2a is not seed-gated because the default keeps every `new()` valid. Seed gating is clean: the v0.2.72 seed carries #1593's v2 lowering, PR1 was built by it, PR2 is std-only. Waiting lengthens the seed chain by one release (the align_of fix must ship in a seed before Box can use it, pushing the probe deletion to v0.2.75) and stacks three breaking changes into one cut. Costs are acceptable and attributed: PR1 +1.2% C / +1.88% instr / +2.62% RSS on `check src/main.yo` (larger std), PR2 +0.32% / +0.81% and zero at runtime for the compiler, with a 39% memory win for Box-heavy programs under mimalloc.

**Conditions / follow-ups:** After V2c merges: rebase PR1, re-run its rebase gate (seed v0.2.72 build with --std-path ./std, check ./src and ./std, explicit_allocators, rc, dyn, thread, cli-diff) on the rebased head, admin-merge on Tier 1; retarget PR2 to develop, rebase, `gh pr ready`, same gate, merge; cancel both PR batteries after merging. v1 vtable emitter deletion and the probe -> align_of flip are v0.2.74 items once SEED_VERSION is v0.2.73. The cut rule is unchanged (green battery on the exact tip, target 2026-10-31).

**Confidence:** high
