# VERDICTS-70 — removing `___dup`, `___drop` and compile-time reference counting (Fable 5.2, 2026-11-20)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `~/Workspace/Yo-wt/v0273/DUP-DROP-INVENTORY.md` (develop `c012cfb30`). Its counts were spot-checked against the raw markers in `dupdrop-inv-tools/main.instr.c` (1,713 + 1,171 + 34 guard, 49 explicit, 2 implicit) and agree. Seven probes were run with the inventory's develop stage-1; they are listed at the end.

**Verdict:** the maintainer is right, and the inventory's target is right with four amendments.
- `___dup` is deleted, not renamed: `Rc.clone` can be written today with no builtin (probed).
- The 23 `std/sync` handles take Rust's shape (option b): a lock, a latch or an atomic is a move-only value shared as `Arc(...)`. Only the channel endpoints stay handles, by holding an `Arc` and implementing `Clone`.
- "Remove `___drop`" means removing its name and its counting identity. Destructor insertion and drop glue are unique ownership itself and stay.
- The guard is deleted only on evidence from a guard-off run of test 7, and after the claim release, not in it.

v0.2.80 takes the zero-diff deletions, the `std/sync` reshape and the evidence run. v0.2.81 deletes implicit dup insertion, the guard and `___dup`. v0.2.82 finishes the seed-gated renames. None of the ten PRs is needed for claim (S), and two of them can break it.

## Q1. The end state

**Position: the inventory's target, stated as one sentence the release notes can carry: "The compiler no longer counts references. `Rc` and `Arc` do, in their `Clone` and `Drop` impls."**

What the compiler still knows after the series is three things: a move, a destructor call where an owner's life ends, and how to derive a destructor from a type's fields.

### What "remove `___drop`" can and cannot mean

The name `___drop` covers three different things today. Only two of them can go.

| Layer | What it is | After the series |
| --- | --- | --- |
| The source-spellable builtin `___drop(x)` | One user: `drop_in_place` in `std/prelude.yo:321` | **Deleted.** `drop_in_place` becomes the one intrinsic, as it is a lang item in Rust |
| The counting identity | The evaluator asks `type_contains_rc_type` to decide a drop, and codegen special-cases a cell handle's decrement (`drop_dup.yo:384-430`) | **Deleted.** The question becomes "does this type have drop glue", and the decrement is `Rc`/`Arc`'s `Drop` impl, as `Box`'s free already is (`std/prelude.yo:10485`) |
| Destructor insertion and drop glue | Scope-end, early-exit and old-value drops; "run `Drop`, then the fields" | **Stays.** It cannot be removed under unique ownership |

Why the third row stays: a unique owner must destroy what it owns when it dies, or everything leaks. Of the 416,922 drop lowerings in `src/main.yo`, 215,699 involve no count at all: they free a `String`'s buffer or run a `Drop`. Rust has the same machinery (drop elaboration and `drop_in_place::<T>`). This is not reference counting, and deleting it is not on the table.

### Amendments to the inventory

1. **`___dup` is deleted outright, with no clone intrinsic.** `Weak.upgrade` already builds an `Rc` from a raw cell with a runtime extern and a cast (`std/prelude.yo:10169`). `Rc.clone` can be written the same way. Probed on develop, ASan-clean, counts 1 → 2 → 1:

   ```yo ignore
   extern("Yo", __yo_incr_rc : (fn(cell : *void) -> *void));
   clone : (fn(self : &Self) -> Self)({
     cell := unsafe(unsafe.cast(self, *T));
     consume(__yo_incr_rc((*void)(cell)));
     __yo_rc_own(unsafe(unsafe.cast(&cell, Rc(T))))
   })
   ```

   - The seed's runtime already defines `__yo_incr_rc`, so this needs no Generation A.
   - `__yo_rc_own` exists only to suppress an implicit dup. It is deleted one release after implicit dup insertion is (a seed constraint: the seed still inserts the dup).
2. **Dup glue disappears entirely.** `generate_dup_code_for_value` and the 7 `__yo_venum_dup_<T>` functions have no caller once the guard and the implicit branch are gone. Only drop glue remains.
3. **One predicate, not an enumeration.** The three survivor classes exist because copyability is decided kind by kind and each new kind fell through to the dup branch. The end state is Rust's rule: a value is implicitly copyable only if it has no drop glue. `type_requires_explicit_copy(t)` is true whenever `t` needs a drop. The inventory's PR 5 assertion is the temporary form of this rule; the predicate is its permanent form.
4. **`Rc`/`Arc` release through `Drop`: yes, last, and seed-gated.** This is the shape `Box` already has, so the path is proven. Two consequences the inventory did not state:
   - The cell primitive becomes inert storage with no glue of its own. A struct over a raw cell must then write its own `Drop`. After Q2 no std type except `Rc` and `Arc` holds a cell, so this costs nothing.
   - It is seed-gated in the dangerous direction: a seed that still emits the builtin decrement, compiling a prelude that has the `Drop` impl, decrements twice. It needs a Generation A arm keyed on the impl's presence, exercised through `tests/fixtures/cell_handles.yo` so that it is not dormant.
   - Unlike the other steps it changes the C at every handle drop (about 200,000 sites in `src/main.yo`), so compiler-swap identity cannot gate it. Its gates are the fixpoint, G4, the test-7 corpus, and C size and stage-2 `check` time within noise. If those costs are material, the fallback is to keep the release as the cell primitive's builtin destructor, which is the same model with one fact left in codegen.

### What still counts after the series

The maintainer should not read "no reference counting in the compiler" as "no count operations emitted by codegen". Two users remain:

- **The async runtime's task references:** 479 `__yo_incr_rc` sites in the 151 state machines of `src/main.yo`. They are emitted by the state-machine codegen and belong to plan item A1.
- **The cell runtime text:** the header, release-at-zero through `__yo_dispose_dispatch`, and the weak count. The prelude calls it; codegen emits it.

Going further, so that `Rc`/`Arc` are pure library types over a raw allocation and codegen knows no cell, is a separate project. It is entangled with A1, the fat `Rc(Dyn)` cells, the allocator owner prefix and the dispatch. I do not propose it now.

## Q2. The `std/sync` handles

**Position: (b), Rust's shape, for the locks, latches and atomics; the channel endpoints are handles because they are in Rust too. No type in std is shared by copying it.**

| Types | Shape | Sharing |
| --- | --- | --- |
| `Mutex`, `RawMutex`, `RwLock`, `Cond`, `Barrier`, `Semaphore`, `WaitGroup`, `Once`, `OnceCell` | Move-only value; state in a private `Box`; methods keep `self : &Self` | `Arc(Mutex(T))` |
| The 12 `Atomic*` types | Move-only value; `struct(_slot : Box(atomic_x))` | `Arc(AtomicUsize)` |
| `Channel(T)` | `struct(_shared : Arc(_ChannelState(T)))` with `Clone` | `ch.clone()` |
| `Sender(T)` | Holds a `Channel`; `Clone` attaches a producer, `Drop` detaches | `tx.clone()`, as Rust's `Sender` |
| `Receiver(T)` | Holds a `Channel`; `Drop`; no `Clone` | unique |
| `ThreadPool` | Left to TP-1, which already makes it an owned value (VERDICTS-32) | `&pool`, or `Arc(ThreadPool)` |

### Why (b)

- **The maintainer has ruled on this shape twice.** Decision 46 says "`Rc`/`Arc` stay the only handle types". On the async `Mutex` (2026-10-14) the verdict was "lets match how rust does it?", and `std/async/mutex.yo` has been a move-only value shared as `Arc(Mutex(T))` since then. `std/sync`'s `Mutex` is the same concept with the opposite shape.
- **The compiler and std already teach `Arc(Mutex(T))`.** A borrowing-future help text (`src/evaluator/calls/function.yo:6197`), `std/fs/file.yo`, `std/net/tcp.yo` and `RefCell`'s doc all name it. `tests/thread_safety.test.yo:162` already writes `Arc.new(AtomicI32.new(...))`.
- **The current shape was a port, not a decision.** §3.5 D3 made these types `struct(_cell : __yo_atomic_cell(State))` to carry `atomic(ref(struct))` across V5. Nobody chose "implicitly shared".
- **Implicit copies contradict the types' own docs today.** `Receiver` is documented "Deliberately NOT cloneable", and `rx2 := rx` passes `yo check` on develop (probed). `tx2 := tx` bypasses `Sender._attach`.
- **LLM ergonomics.** A model's strongest prior for this vocabulary is Rust. Under (b), `Arc::new(Mutex::new(v))` and `Arc::clone(&m)` transliterate to correct Yo. Under (a), `m.clone()` on a mutex reads as "copy the mutex" and adds a fourth kind of type, a shared handle that is not spelled `Rc` or `Arc`. That is the kind VBD removed.
- **(a) then (b) is two user-visible breaks; (b) is one.** See the layout note below.

### Decision 46 and `&mut` to the payload

`Arc(Mutex(T))` works exactly as `Rc(RefCell(T))` does, with no new compiler rule. Auto-dereference lends `&Mutex(T)`; `with_lock(self : &Self, …)` reaches its state through a raw pointer under `pragma(Pragma.AllowUnsafe)`; the `&mut T` exists only inside the closure. This is interior mutability through `&self`, std-only. `Mutex(T)` stays `Sync` for `T <: Send` by its explicit impl (decision 38 E). Probed: a `Box`-held state mutated through `Arc(U)` from `&Self`, and an `Arc`-held state with `Clone`, both run ASan-clean.

### Why `Box`, and what it costs

A `&T` parameter is passed as a copy of the caller's value (E0921's rule, `docs/en-US/DESIGN.md:1417`). So a `pthread_mutex_t` or an atomic cannot live inline in a struct whose methods take `&Self`. `RefCell` and the async `Mutex` hold a `Box` for the same reason. The cost is one allocation more than today for a shared primitive, and none for an unshared one. When `&T` receivers are passed by address, the `Box` goes away with no API change. std's own state structs should hold the raw C atomics inline (`_owner : atomic_size_t`), since std is unsafe-capable.

### Migration size and seed constraints

- **`src/` is untouched.** The compiler imports only `RefCell` and `get_hardware_threads` from `std/sync` and `std/thread` (grep on develop). So the stage-1 build and the fixpoint do not see this change.
- **std:** the 9 `std/sync` files, plus `std/thread.yo`, `std/async/{index,channel,mutex}.yo`, `std/term.yo` and `std/log.yo`.
- **tests:** this is the bulk. `Atomic*` appears in 25 test files, `Mutex` in 17, `Channel` in 16. Also both doc languages, the pack, and the capture hint at `evaluator/utils/closure.yo:486`.
- **No compiler change is needed.** A struct that holds a `Box` is move-only by today's rule, and one that holds an `Arc` is explicit-copy by today's rule. The inventory's 2a arm (a struct over a raw cell) is then only for unsafe user code and the fixture, and it moves to the one-predicate PR.
- **No seed gate.** Every seed accepts `Arc(Mutex(T))` and a `Box` field. It is one PR, in the style of decision 17.
- **No `--migrate` mode.** A new mode would falsify claim (L)'s wording (VERDICTS-67's reason). E0901's help on these types names the fix: `Arc.new(...)` at the creation and `Arc.clone(...)` per sharer. The sweep is compiler-guided and done by hand.

## Q3. Order and placement

### In v0.2.80, the claim release

1. **Delete the pair optimizer** (row 1 of the table below; inventory PR 1). Zero cancellations measured; the gate is compiler-swap emit-diff identity and the fixpoint. It must not merge between S3b-`str`'s final regeneration and its merge (the rule decision 56 set for a regenerated sweep).
2. **Delete the borrow-mark runtime, compiler half** (row 3; inventory 7a). It is unreachable.
3. **The `std/sync` reshape** (row 4; Q2). Wall: READY by 2026-12-04 12:00, after or coordinated with TP-1 (both edit `std/thread.yo`).
4. **A guard-off knob and the adversarial probe file** (row 5; new, "6a"). An internal debug variable in the family of `YO_DEBUG_P3DIFF` skips the guard arm. It must merge before test 7's corpus run starts.
5. **Rider: `strong_count`** (row 6; Q4), READY by the same wall; it never holds the cut.
6. **No PR: finish the census** (row 2). Run the instrumented stage-1 that already exists (`dupdrop-inv-instr`) over the hollow sweep, std's tests and the test-7 corpus, emit only. The inventory covers `src/main.yo` and 5 tests, and it did not observe classes (c) and (d) in emitted C. This run is the exhaustive list of implicit classes, two weeks before the assertion can exist. Due 2026-11-27.

### After the claim (v0.2.81, v0.2.82)

The inventory's PRs 3, 4, 5, 6, 7b and 8, and the `___dup` deletion (rows 7 to 15). The reasons, in the inventory's numbers:

- PR 4 changes the C at every `Dyn` move and must follow the fat cells, which land in v0.2.80 in the same files.
- PR 5 needs 3 and 4.
- PRs 5 and 6 change ownership machinery. Test 7 asserts (S) on the release candidate, so nothing that changes that machinery merges between test 7's run and the cut.

### Is any PR needed for claim (L) or (S)?

- **(S): none.** No PR fixes an accepted-and-unsafe program. Two can create one: the inventory's PR 5 (a missed class becomes a double drop) and PR 6 (a missed alias route becomes a use-after-free). Both are placed after the claim, each with the corpus as its gate.
- **(L): none by the letter, one by the reading.** The criterion (VERDICTS-58 decision 1) is about declaration forms and spellings, and it is met without any of them. But a release that says "the language migration is complete" while `m2 := m` silently shares a mutex, followed by a release that breaks every threaded program, makes the claim hollow. So the reshape goes in v0.2.80. If it misses the wall, (L) is still claimed, with this known-issue line: "the 23 `std/sync` and `std/thread` handle types still copy implicitly, and the copy shares one object; v0.2.81 makes them values."

### Does the guard deletion need test-7-style evidence?

**Yes, and of a specific kind: test 7 run with the guard off.**

- The inventory's four alias programs were written by the lane that wants the deletion. The audit found dozens of holes that nobody had predicted.
- Every "accepted and ASan-clean" verdict in the audit corpus was taken with the guard on. A checker hole in the `Rc`-projection family could be masked by the +1 and would have been scored clean. Only a guard-off run can tell.
- So test 7 gains one axis: the roughly 1,600-program corpus, the G-D nightly and the ten-agent adversarial pass are also run with the knob set. A program that is accepted and dirty only with the guard off does not block (S) for v0.2.80, because the shipped compiler protects it. It blocks the deletion until the checker rejects or walls it.
- The probe file adds what the inventory's four rows lack: the `RefCell.get()` / `get_mut()` expression-scoped projections, `Weak.upgrade`, a `match` over a local `Option(Rc)`, `RwLock`, a user newtype over a cell (the `cell_handles` fixture), and `io.async` futures that hold a `&` through an `Arc`.
- v0.2.80 ships with the guard on. The deletion is the first ownership PR of v0.2.81, with the corpus re-run on its branch and G4.

### Should the inventory's PR 5 land behind an internal-error assertion first?

**Yes, with two additions.**

- **The census comes first** (item 6 above), so the assertion confirms a known list and does not discover one on develop's battery.
- **The assertion and the deletion are consecutive.** The assertion merges after the inventory's PRs 3 and 4 and the futures' entry, since it fires by construction before them. It takes one green develop battery, the corpus and one G-D nightly. Then the branch is deleted. If a cut falls between the two, shipping the assertion is acceptable only after that green battery: an internal error is the right failure mode, a loud B-class failure where the alternative is a silent double drop.
- Its permanent form is amendment 3's predicate.

## Q4. `ref_count`

**Position: replace it. `Rc.strong_count(&h)` and `Arc.strong_count(&h)`, plus `weak_count`, called through the type as `Rc.downgrade(&h)` is. Delete the builtin.**

- It is Rust's name, and `Weak.strong_count` already exists.
- The builtin is polymorphic and misleading: it answers 1 for any value type, and a `Box` is a compile error. After Q2 nothing but `Rc` and `Arc` has a count.
- **It needs no intrinsic and no generation split.** `__yo_rc_weak_strong_count((*void)(cell))` and its `Arc` twin are runtime externs the prelude already declares and every seed emits. The three prelude uses (`try_unwrap`, `get_mut`, `make_mut`) read the count the same way.
- One PR: add the methods, sweep the 262 uses in 33 test files and the roughly 15 lines in `src` and `std` with a script in the PR (not a `--migrate` mode), and delete the builtin with its compile-time arm.
- The sweep is also a detector. A test whose count changes between `ref_count(x)` and `Rc.strong_count(&x)` has found a guard +1 on the receiver. If any appear, the PR goes behind the guard deletion.
- Tests that read the count of a future or of a `std/sync` handle are rewritten or deleted: that count is not user surface.

## Q5. The docs

**Position: delete `docs/{en-US,zh-CN}/COMPILE_TIME_RC_WITH_OWNERSHIP_ANALYSIS.md` in v0.2.80, in the same PR that deletes the pair optimizer. Do not leave it for the end of the series as PR 10.**

- The rule: a page is deleted in the PR that makes its title false. This title has been false since R7. The pair-optimizer PR makes the page's largest section false too.
- The page is already wrong today. It says that the store's dup and the scope-end drop "are the pair the optimizer cancels", and the measurement is 0 cancellations.
- The claim release should not ship a manual named "compile-time RC with ownership analysis".
- Folding it into a code PR also avoids a docs-only merge that supersedes a develop battery.

### Where the surviving facts go

| Fact | Home |
| --- | --- |
| `Rc` counts non-atomically and `Arc` atomically; non-atomic is sound because `Rc` is not `Send`; reading the count | `docs/*/DESIGN.md`'s memory-management section, whose two links to the page (lines 1222 and 1278) become that text; `ARC.md` "Semantics" for `Arc`. `ref_count` is rewritten to `strong_count` when Q4 lands |
| The cost model: a clone is one increment, a drop is one decrement, a move is free | The same `DESIGN.md` section, one sentence, written when the guard deletion makes it exact |
| The header layout, the runtime helpers, the drop schedule (scope end, early exit, old value, `Drop` then fields, the dispose dispatch), one static copy per translation unit | `.github/instructions/c-codegen.instructions.md`, with its "Reference counting" section renamed "Drop glue and the cell runtime" |
| The guard and Stage 1 | The same instructions section while they exist; the guard-deletion PR removes the paragraph |
| The pair optimizer's rules, the guard's staging and timings, the loop note | Nowhere new. They are history, and `issues/fixed/` and the plans already hold them (K7: no history narration in a manual) |

### In the same PR

- The four referrers: both `DESIGN.md` files, `c-codegen.instructions.md:781` and `debugging.instructions.md:336`.
- The two AGENTS.md pitfalls about pair cancellation, and the stale comment at `calls/helper.yo:1620-1628`.
- The broken example at `std/sync/refcell.yo:14`: `other := log;` followed by a use of `log` is E0901 now.

### The successor page

`plans/backlog/OWNERSHIP_AND_BORROWING_DOC_DRAFT.md` is marked out of sync since 2026-11-07. Decouple it from the deletion: `MEMORY_SAFETY.md` already carries the language rules. Promote it in the post-VBD docs lane (target v0.2.81), without its §15 "What happened to compile-time reference counting". Amend the last bullet of `VALUES_BY_DEFAULT.md` §3.14 to say so.

## The PR order

| # | PR | Inventory # | Release | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- |
| 1 | Delete the pair optimizer; delete the docs page and move its facts (Q5) | 1, 10 | v0.2.80 | Emit-diff identity, fixpoint |
| 2 | Census over the hollow sweep, std tests and the corpus (no PR) | — | v0.2.80, by 11-27 | — |
| 3 | Borrow-mark runtime, compiler half | 7a | v0.2.80 | Emit-diff: runtime text only; `gc_runtime_atomics` |
| 4 | `std/sync` types become values; channel endpoints hold an `Arc` | 2 | v0.2.80, wall 12-04 12:00 | `tests/sync/*`, thread and closure tests, TSan corpus, cli-diff |
| 5 | Guard-off knob and probe file; test 7 gains the guard-off axis | new (6a) | v0.2.80, before test 7's corpus run | The probe file's expectations |
| 6 | `Rc`/`Arc.strong_count`; `ref_count` deleted | 9 | v0.2.80 rider, else v0.2.81 | `tests/rc.test.yo`, cli-diff |
| 7 | A generic value's copy is judged at the instantiation | 3 | v0.2.81 | Emit-diff: exactly the 2 pairs vanish; G4 |
| 8 | The `Dyn` kind moves into the predicates (after the fat cells, same lane) | 4 | v0.2.81 | Emit-diff explained; corpus; G4 |
| 9 | One predicate (drop glue means not implicitly copyable); the dup branch becomes an internal error | 2a, 5a | v0.2.81 | One green develop battery, the corpus, one G-D nightly |
| 10 | Delete implicit dup insertion | 5b | v0.2.81 | Emit-diff zero, fixpoint, G4 |
| 11 | Delete the guard, Stage 1 and the call-scoped share marks | 6 | v0.2.81 | Row 5's guard-off evidence; the corpus on the branch; G4 |
| 12 | `Rc.clone`/`Arc.clone` through the retain extern; `___dup` and all dup glue deleted | part of 8 | v0.2.81 | Emit-diff: one `__yo_incr_rc` per clone, as before; `rc`, `weak`, `dyn` tests |
| 13 | The prelude's borrow-mark externs deleted | 7b | v0.2.81 (the seed carries row 3) | — |
| 14 | Generation A: the `drop_in_place` intrinsic; the `Drop`-on-a-cell-handle arm, tested through the fixture; internal renames to "needs drop"; the two `scripts/rc-*.py` | 8a | v0.2.81 | Emit-diff: renames only |
| 15 | Generation B: the prelude's `drop_in_place` on the intrinsic; `Drop` impls for `Rc`/`Arc`; `___drop`, `__yo_rc_own` and the builtin decrement arm deleted | 8b | v0.2.82 | Fixpoint, G4, corpus, C size and stage-2 time |
| 16 | Promote `OWNERSHIP_AND_BORROWING.md`, both languages | part of 10 | v0.2.81, docs lane | Doc-block checks |

## Probes and things seen in passing

Probes are in `/tmp/fable-v70/` (tmpfs; they will not survive a restart). All were run with the inventory's develop stage-1 and its `std`.

- `recv_copy.yo`: `rx2 := rx`, `tx2 := tx`, `m2 := m` and `c2 := c` on a `Receiver`, `Sender`, `Mutex` and `AtomicUsize` all pass `yo check`.
- `gen_copy.yo`, `gen_copy2.yo`: a generic body that uses its `v : V` twice is E0901 at the instantiation for `V = String` and `V = Rc(i32)`. So survivor class (b) is an emit-shape problem (a move lowered as a dup and a drop), not an acceptance hole.
- `clone2.yo`: the `Rc.clone` of Q1 with no `___dup`; counts 1, 2, 1, ASan-clean.
- `arc_state.yo`: both Q2 shapes, ASan-clean.

**To confirm and file (a possible S1 in unsafe-capable code):** binding the result of an `extern("Yo", …)` call to a local drops the call from the emitted C.
- `p := __yo_incr_rc((*void)(cell)); consume(p);` and `_p := __yo_incr_rc(...)` both emit nothing: the count stays 1, and the first version of the clone probe was a use-after-free (`clone_no_dup.yo`, `dce.yo`).
- The statement form `consume(__yo_incr_rc(...))` emits the call.
- A Yo function bound the same way is called (`_q := bump(addr_of(n))` increments).
- I did not find the cause. Row 12 must use the statement form until this is fixed.

> Coordinator note (2026-11-20): probes copied to `~/Workspace/Yo-wt/v0273/fable/v70-probes/` (the /tmp copies are not durable). VERDICTS-70 ADOPTED.

> Lane note (row 15, 2026-11-30, v82-row15, Claude Opus 5.5): row 15 implemented on `v0282/row15-drop-gen-b` per V0282-VERDICTS Q15a/b/c. One refinement of Q15a's gate: `is_auto_generated_expansion` alone also admitted a user's code string (`comptime_eval(s)`, `s.to_expr()` in a derive rule), which `generate_expr_from_code` parsed as `auto-generated://` code. Such strings now parse under `auto-generated://comptime-string` (`COMPTIME_STRING_CODE_PATH`), and the `__yo_drop` gate is `is_compiler_synthesized_code` = auto-generated minus that path. The same laundering still reaches the unsafe, private-member and `__yo_` binder gates: filed S2 `2026-11-30-a-derive-rules-code-string-runs-raw-pointer-operations-in-a-safe-file.md` (an `issues/` doc on the row 15 branch). Cell handles (`Rc`, `Arc`, any newtype over a cell with a `Drop` impl) are excluded from the `Drop`-implies-move-only rule: they stay counted handles (decision 17), and their drop glue is registered like a move-only value's. Row 14's deferred renames are `v0282/needs-drop-renames`, stacked on row 15.
