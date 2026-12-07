# VERDICTS-36 — G2 (decision 43 step 4, N3 holders), v0.2.77: cursor shape, RefCell guards, `Arc.get_mut`, `entry`, JsonValue borrowed accessors

**Binding, 2026-11-08.** Fable consult on the G2 lane's five questions (`~/Workspace/Yo-wt/vbd-logs/g2/STATE.md`,
probes `vbd-logs/g2/probes/`). Read against `origin/develop` at `a25a71ee1`: `plans/backlog/REFERENCES_AND_ORIGINS.md`
(O1–O10, §3 catalog, §8 N3/G2/R-FOR), `plans/VALUES_BY_DEFAULT.md` §3.10 and decisions 41/46/49, `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`
(§3 R-TEMP/R-CALL, §7 P3/P4/P7, §9 the v0.2.77 order, O-4/O-5), `plans/backlog/RUST_REFERENCE_PATTERNS.md` §3.2/§4.2/§4.5/§5.1–5.3,
`plans/handover/VBD_RELEASE_SCHEDULE.md` v0.2.77 row, `issues/questions/hashmap-entry-has-no-sound-post-v2b-shape.md`,
`std/sync/refcell.yo`, `std/collections/{hash_map,hash_set,priority_queue,array_list,…}.yo`, `std/encoding/json.yo`,
`std/prelude.yo` (`Rc.make_mut`, `Arc.make_mut`, the `Iterator` adapters), `src/codegen/exprs/async.yo`
(`generate_async_block_state_dispose_function`), VERDICTS-12 B8-Q5/B8-Q6, VERDICTS-13 §8, VERDICTS-28 Q1, VERDICTS-34, VERDICTS-35.
Probes (tree binary `vbd-logs/expref/bin/yo-tip`, develop `a25a71ee1`, inside `nix develop`) live in `~/Workspace/Yo-wt/fable-g2/`;
local only, never committed.

Standing preferences applied: values by default; no backward-compatibility scaffolding (single user); no overloading;
Generation A/B seed gating; Rust parity where it fits; explicit beats cheap for LLM-written Yo.

---

## Summary

| Q | Verdict | Confidence |
| --- | --- | --- |
| Q1 cursors | **(a) DELETE the raw `*T` iterators** (no `iter_ptr`); **(b)** `XCursor(T, p)` / `XCursorMut(T, p)` accepted; **(c)** `iter_mut` in piece 1; **(d)** map Item `Tuple(&(K, p), &(V, p))` / `Tuple(&(K, p), &mut(V, p))`; **(e)** the lists as proposed, `PriorityQueue.iter(self : &Self)`; **(f)** G2 after P3, adapters unchanged | 0.9 |
| Q2 RefCell | **(B) guard values**, with hard ordering conditions: after **O-4 and O-5** (both measured as holes on the tip, §2.2), and the deref-of-a-projection-call S2 fixed first | 0.85 |
| Q3 `Arc.get_mut` | **Yes**, in the same PR as `Rc.get_mut`, on `make_mut`'s existing uniqueness lock | 0.95 |
| Q4 entry | **Confirmed** as decided (key by value, no `Clone` bound, closure form deleted, HashMap only); the two `get_or_insert*` shorthands return `&mut(V, self)` | 0.9 |
| Q5 JsonValue | **Yes**: `get`/`at`/`pointer` → `Option(&JsonValue)`; TomlValue's `get`/`at` in the same PR; no CTFE impact | 0.9 |

**One blocker shared by Q2 and Q4, measured on the tip:** `.*` on a projection CALL result does not evaluate
(`s.get().*` → "Failed to evaluate"; `s.get().* == i32(5)` → ICE "arg has no ExprInfo"; a bound `r := s.get(); r.*` works).
Already filed: `issues/fixed/2026-11-05-dereferencing-a-projection-call-result-is-an-internal-error.md`. Every Rust one-liner G2 exists
to enable — `cell.borrow_mut().get_mut().* = x`, `counts.entry(w).or_insert(i32(0)).*`, `xs.iter_mut().next().unwrap().*` — is that
shape. It is a G2 prerequisite (S2 → on the critical path), not a G2 deliverable: fix it before piece 1 opens, or piece 1's tests
bind every projection first and the issue is named under Deferred.

---

## Q1 — the cursor shape

### (a) The raw `iter() -> *T`: delete, do not rename

**Verdict.** The seven `XIterPtr` types and `iter() -> XIterPtr` are deleted in piece 1. `iter(self : &Self)` IS the cursor. No
`iter_ptr`.

**Reason.** Rust has no `iter_ptr`; its raw walk is `as_ptr()` + offsets, which Yo already has (`ptr()`, `get_entry_ptr`,
`_entries._ptr`) under `AllowUnsafe` — that is the escape hatch, and it is where raw walking belongs. A renamed `iter_ptr` is a
second API kept alive for sites that have a safe spelling, which is the shim rule. The counted uses:

- std, 13 sites, all read-only: `hash_map.yo` `keys_cloned`/`values_cloned`/`_clone_placed` (1532/1560/1625) and the `hash_set.yo`
  algebra (190–365) and its `iter` (466) → the `&` cursor. `HashSetCursor(T, p)` wraps `HashMapCursor(T, unit, p)` and maps the
  tuple Item to `&(T, p)`.
- tests, 20 sites in 8 files. Reads → the cursor. Writes through the pointer (`ptr.* = ptr.* * 10` in `array_list`, `deque`,
  `hash_map` 630, `btree_map` 208, `ordered_map` 111) → `iter_mut`. `priority_queue.test.yo` 264 writes through a yielded pointer,
  the very thing its doc says breaks the heap — delete that test (Rust has no mutable iteration of `BinaryHeap`).
  `tests/ref_local_binding.test.yo` 319/337 are `comptime_expect_error` rows pinning `*T` item semantics → rewrite against a raw
  `ptr()` walk or delete. `tests/send_sync_raw_pointer.test.yo` 80–81 assert `!Send` on `ArrayListIterPtr`/`HashMapIterPtr` →
  re-point at a std type that keeps a raw pointer (the lane picks one that survives decision 49 S2). `tests/codegen-bootstrap/iter_structs_identical_layout.yo`
  pinned `DequeIter` vs `DequeIterPtr` layout; its own comment says B7b made the concern moot → delete. The LSP cli-case goldens
  that list `ArrayListIterPtr` (`lsp-completion`, `lsp-import-members`, `lsp-member-definition`, `destructuring-a-missing-module-member-is-e0403`)
  re-record; read each GOLDEN-DIFF.
- src: none (STATE: the two `.iter()` sites are gone on `a25a71ee1`; `src/types/definitions.yo` names the CONSUMING iterators only).

**Condition.** The deletion and the cursors are one PR (piece 1), so no release ships without an `iter`. `for(xs.iter(), x => …)`
(the value-form `for` over a cursor, Rust's `for x in xs.iter()`) works from piece 1 and is tested there; the borrowed form
`for(&xs, …)` keeps `BorrowedWalk` until piece 2.

### (b) Naming: `XCursor(T, p)` / `XCursorMut(T, p)` — accepted

Per-collection prefixes are forced by Yo's flat export namespace; `Cursor` is the plan's word everywhere (O1, O7, §3's catalog,
RRP §5.1, the corpus row `cursor-two-items`, the N1e-2b acceptance test `RrCursor`). The consuming `XIter` stays (Rust's `IntoIter`;
renaming it touches `src/types/definitions.yo` for nothing). Each cursor's doc comment names its Rust twin (`Iter<'a, T>`,
`IterMut<'a, T>`, `hash_map::Iter<'a, K, V>`).

### (c) `iter_mut` and the `&mut` cursors in piece 1 — yes

`iter_mut(self : &mut Self) -> XCursorMut(T, self)`, `next(self : &mut Self) -> Option(&mut(T, p))`. Piece 2's
`impl(&mut C, IntoIterator)` is then only the impl plus the desugar retarget. The cursor body is `AllowUnsafe` and carries O3 step
2's obligation as a stated invariant (a monotone index, so two yielded `&mut(T, p)` never alias); the checker never compares two
reference values, so holding several items is accepted by construction.

**Tests that pin it (piece 1):** two `&mut` items of one cursor held together and both written (positive — Rust's `Vec<&mut T>`
row; collect into `ArrayList(&mut(T, xs))` if N2c has landed, two locals otherwise); `xs.push(…)` while a `&mut` cursor lives
→ E0911; `xs.len()` while a `&mut` cursor lives → E0911 (a read conflicts with an exclusive loan); `xs.push(…)` while a `&`
cursor lives → E0911 (the lane's `frz.yo`, already green); `for(xs.iter_mut(), x => x.* = …)` positive.

### (d) Map Item: `Tuple(&(K, p), &(V, p))`, and `Tuple(&(K, p), &mut(V, p))` under `iter_mut`

Rust's `(&K, &V)` / `(&K, &mut V)` exactly, and probed working (`tup.yo`, `.Some((k, v))`). The alternative `&(MapEntry(K, V), p)`
is rejected: under `iter_mut` it would hand out a mutable KEY, which breaks the hash/order invariant (Rust never does), and
`MapEntry` is a bucket-layout detail, not an API. `HashSet`'s Item is `&(T, p)`; `BTreeMap`/`OrderedMap` use the same tuple.
A `keys()`/`values()`/`values_mut()` cursor family is not in G2 (no counted need; `keys_cloned`/`values_cloned` stay as the
snapshot accessors VERDICTS-13 §9 made durable).

**Test:** for each map, `match(it.next(), .Some((k, v)) => …)` and `for(m.iter(), (k, v) => …)`; under `iter_mut`, a write
`v.* = …` observed by a later `get`.

### (e) Collections — confirmed

`&` cursors on all seven; `&mut` cursors on `ArrayList`, `Deque` (two ring segments), `HashMap`, `BTreeMap`, `OrderedMap`; none on
`HashSet` or `PriorityQueue` (Rust: `HashSet` and `BinaryHeap` have no `iter_mut`). `PriorityQueue.iter` takes `self : &Self`
(Rust's `BinaryHeap::iter(&self)`); its `&mut self` existed only because the pointer walk handed out writable pointers.

### (f) Adapters over a reference Item need P3 — G2 lands after P3, adapters unchanged

Measured (`cur.yo`): `fold`/`filter`/`map` take `item : &A`, so `A = &(T, p)` makes the closure parameter `&&T`, E0920 today.
That is P3 (`&&T`, `&mut &T`, no deref coercion), scheduled v0.2.77 BEFORE G2 (BCC §9). Do not change the adapters to take
items by value: the by-reference slot is a standing decision (the "D3.4 callback-asymmetry fix" in the prelude), and Rust itself
has `&&T` in `filter(|x| **x > 1)` / `find` / `position`; Yo spells it `v.*.*`. If a by-value-Item adapter family is ever
wanted it is its own question doc, not a G2 side effect.

**Condition.** Piece 1's acceptance tests include an adapter chain over a cursor (`xs.iter().map(v => v.*.*).filter(…).count()`,
`fold`) and are gated on a tree binary carrying P3. If P3 is not merged when piece 1 is otherwise ready, piece 1 may open as a
draft on P3's branch; it does not merge before P3.

---

## Q2 — `RefCell`: guard values (B)

### Verdict

**(B).** `borrow(self : &Self) -> RefCellRef(T, self)` and `borrow_mut(self : &Self) -> RefCellRefMut(T, self)` — Rust's
`Ref<'b, T>` / `RefMut<'b, T>` — origin-carrying structs holding `_cell : &(RefCell(T), p)`, whose `Drop` releases the mark;
`get(self : &Self) -> &T` on both, `get_mut(self : &mut Self) -> &mut T` on the `RefMut` guard; `try_borrow`/`try_borrow_mut ->
Option(…)` beside them (Rust has them, three lines each, and they are the natural non-panicking oracle for the mark tests).
`with`/`with_mut`/`replace`/`replace_with`/`take`/`into_inner` stay. Decision 41's expression-scoped `get()`/`get_mut()` on the
CELL are not built: the one-expression form is a temporary guard (`cell.borrow_mut().get_mut().* = x`, released at statement end
by R-TEMP), and once `Deref`/`DerefMut` on the guards land with decision 49 S2 (v0.2.78) it is `cell.borrow_mut().field = x`,
Rust's exact text. Mutex/RwLock guards are out of scope.

### Reason

- "Unbindable" was a pre-origins workaround for an INVISIBLE guard (a projection holding a mark past its expression under
  decision 38 A's ban on reference fields). Decision 43 retired the ban; a guard is now a member of the same family as
  `Cursor(T, p)` and `HashMapEntry(K, V, self)` — a struct holding a reference, returned rooted at its parameter, with the
  origin freezing the cell for the guard's life and `Drop` riding the deferred-drop lists that every exit edge (return, break,
  `unwind`, the async dispose) already flushes. VERDICTS-13 §8 and the plan's own "projection form under review" note already
  point here; the §3 catalog row is "guards: `Drop` unlocking".
- (A) would be a SECOND release mechanism (a marker trait, a statement-end hook, a new binding-ban error E0927) for a feature
  nobody consumes (813 src sites use `with`/`with_mut`; zero `.get()` callers), and it cannot cross a `return`/`break` inside
  the expression without the same deferred-drop machinery the guard uses for free.
- Soundness is the origin's, not the runtime's: the guard freezes the cell's place (`&` mode) for its live range, so the cell is
  not dropped, moved or reassigned while a guard lives (E0911), an `Rc`-held cell's handle is frozen (O9), the mark pointer
  points into the cell's `Box` slot (heap, never relocated), and `get_mut`'s `&mut T` out of a `&`-held cell is vouched for by
  the raw-pointer body in an `AllowUnsafe` file, exactly as `Rc.make_mut` already yields `addr_of(self.*)` for a `&mut T` result
  (probed: `g5.yo`, `get_mut : (fn(self : &mut Self) -> &mut i32)(addr_of(self.c.v))` checks, compiles and writes through under ASan).

### 2.2 Measured on the tip (`a25a71ee1`) — the two prerequisites are real holes today

| Probe | Shape | `check` | Run (ASan) |
| --- | --- | --- | --- |
| `guard2.yo` | O-4: a `Drop` guard bound before an inner-scope cell, re-pointed at it (`slot = c.borrow()`), never read again | **accepted** | **heap-use-after-free** in the guard's `Drop` (the cell's `Box` mark freed at the arm's end) |
| `guard3.yo` | O-5: `r := c.borrow().get(); … r.*` — a projection bound off a temporary guard | **accepted** | the temporary's `Drop` runs BEFORE `r` is read (`mark while r lives: 0`): with a `RefCell` this is a released mark under a live `&mut` — a later `borrow()` would alias it |
| `g5.yo` | the `RefMut` shape: `get_mut` through `addr_of`, written through a bound guard | accepted | correct (`c.v == 6`) |
| `g7.yo` / `g7b.yo` | a guard (origin-carrying / handle-holding control) held across an `io.await` in a task that is aborted | accepted | mark still held right after `t.await(io)` returns; released (`Drop` ran) once the loop releases the machine (two yields later). No UAF: the guard's origin names the `Rc` handle the task captured, which outlives the guard |
| `g4a`/`g4b`/`g4c` | `.*` on a projection call result (bound guard, operand, temporary) | **"Failed to evaluate" / ICE** | — (the filed S2) |

### Conditions (all hard)

1. **Order: after O-4 and O-5** (BCC §9 already schedules both before G2; this makes them a precondition of the guard PR
   specifically). Without O-4 `guard2` is a safe-code UAF; without O-5's rejection ("a loan that outlives the temporary is
   rejected naming it") `guard3` is a released mark under a live reference. Both programs go into `tests/origins/unsound/` as
   `RefCell` rows (`refcell-guard-outlives-cell`, `refcell-guard-temporary-projection`) BEFORE the guard lands, per G-B's
   "corpus before rules".
2. **The deref-of-a-projection-call S2 is fixed first** (see Summary). Until then the guard tests bind every projection.
3. **Shape details.** The guards share `_RefCellSlot._borrow` with `with`/`with_mut` (one mark family: a `with_mut` under a live
   `borrow()` panics and vice versa, Rust's messages); both guards are move-only (a `Drop` type), neither `Copy`/`Clone`; the
   `Ref` guard's `get` and the `RefMut` guard's `get`/`get_mut` are projections rooted at the guard (`-> &T` elided = the
   receiver), so `v := g.get_mut()` freezes `g` exclusively while `v` lives — Rust's `let mut g` requirement is Yo's `mut(g)`.
   `_RefCellRelease` is subsumed by the guards' `Drop` (keep it only if `with`/`with_mut` still want the raw-pointer form; one
   mechanism is better).
4. **Async.** No new static rule: a guard live across an `await` is legal (Rust's single-thread executors allow it; a conflict
   from another task is the documented panic), `io.spawn` of a guard is already E0909 (`Escapable`), threads are excluded by
   `!Sync`. Two facts go into `refcell.yo`'s doc and one test each: (i) an aborted task releases its guard when the loop releases
   the machine, after the awaiter returns — a `borrow_mut` in the very next statement after `t.await` may panic where Rust
   would not (the `g7` shape, with the two yields, is the test); (ii) a guard moved INTO a task by a by-value capture is never
   released on abort while `issues/fixed/2026-10-24-an-aborted-task-never-drops-its-by-value-captures.md` (S2, open then; fixed by v0.2.80) stands — a
   liveness bug (the cell stays marked), not memory-unsafe; cross-reference it, do not make it a G2 gate.
5. **Tests** (in `tests/sync/refcell.test.yo` and the origins corpus): the one-liners (bound guard read/write; temporary guard
   `cell.borrow_mut().get_mut().* = x` once 2 is fixed); two `borrow()` guards live together; `borrow_mut` under `borrow` →
   panic (cli-case or `comptime_expect_error`-style runtime pin as the existing `with_mut` panic tests do); `with_mut` under a
   live guard → panic; the mark released on `return`, `break` and `unwind` (a following `with_mut` must NOT panic);
   statement-end release of a temporary guard (after O-5); E0911 on dropping/moving/reassigning the cell (or its `Rc` handle,
   `rc-handle-reassigned`'s shape) while a guard lives; `RefCell(&(T, p))` payload through `get_mut` unifies exactly
   (`store-widen-refcell`, N2c-gated).
6. **Text to amend in the same PR:** `plans/VALUES_BY_DEFAULT.md` §3.10's `RefCell` bullet ("never a guard value …
   unbindable" → the guards; decision 41's spelling superseded by this verdict), decision 46's as-built test line
   ("`RefCell.get()` stays unbindable, so it cannot cross an `await`" → "a guard may cross an `await`; see the async rule"),
   RRP §3.2 ("`RefCell` keeps the closure and projection forms only") and §4.2 ("What does not carry over is the guard value"),
   `refcell.yo`'s module doc, `docs/en-US` + `zh-CN`, `issues/fixed/2026-10-23-should-yo-add-a-flagless-cell.md` (the
   increment is `mut(g) := c.borrow_mut(); v := g.get_mut(); v.* = (v.* + i32(1))`, or `replace_with`).

---

## Q3 — `Arc.get_mut`: yes

`Arc.get_mut(self : &mut Self) -> Option(&mut T)`, in the same PR as `Rc.get_mut`, with Rust's `is_unique` check: take the weak
lock (`Arc.make_mut`'s existing `__yo_arc_weak_count_raw` / `__yo_arc_unlock_unique` protocol — the CAS that makes "weak == 0"
stable while strong is read), strong == 1 → `.Some(addr_of(self.*))`, else `.None`; unlock before returning. The `&mut Arc`
receiver is what makes the unlocked window safe: no other strong handle exists (strong == 1) and none can be minted while this
one is exclusively lent. No `Clone` bound (it never clones). Decision 46's "three doors" text, O9, §3.10 and E0919's help gain
`Arc.get_mut` beside `Arc.make_mut`/`try_unwrap`.

**Tests** (`tests/arc*.test.yo`, run under the existing TSan job): unique → `.Some` and the write is visible; a second handle →
`.None`; a live `Weak` → `.None`, after it drops → `.Some`; E0911 while a `&` borrow through the handle lives (the `Rc.get_mut`
row's twin).

---

## Q4 — `HashMap.entry`: confirmed

`entry(self : &mut Self, key : K) -> HashMapEntry(K, V, self)` with `_map : &mut(HashMap(K, V), p)`, `or_insert(self : Self, v : V)
-> &mut(V, p)`, `or_insert_with(self : Self, make : &mut Impl(FnMut() -> V)) -> &mut(V, p)`, `or_default` (`V <: Default`),
`and_modify(self : Self, f : &mut Impl(FnMut(v : &mut V))) -> Self`, `key(self : &Self) -> &K`, `is_occupied`/`is_vacant`,
`remove(self : Self) -> Option(V)`; the key by value (Rust's `entry(&mut self, key: K)`), so the B8 `where(K <: Clone)` and the
per-call clone go; the closure form `entry(key, sink(body))` is deleted (its 19 + 1 test callers migrate to chains; the
"body is an FnOnce" test is deleted — its point was the closure shape). Only `HashMap` (Rust has `BTreeMap::entry`; add it
when a caller appears, one line in the catalog). `get_or_insert`/`get_or_insert_with`/`update_with` stay as the single-probe
shorthands, and the first two return `&mut(V, self)` and drop `V <: Clone`, which is what RRP §4.5's header already promises
(`get_or_insert_with() -> &mut V`); their `K <: Clone` is inherent to a `&K` key and stays.

**Tests:** the Rust lines (`c := counts.entry(word).or_insert(i32(0)); c.* = (c.* + i32(1))`; the `.* =` on the call once the
S2 is fixed); E0911 on `counts.insert`/`get`/`len` while `c` lives (the entry's `&mut` freezes the map); a vacant `or_insert`
that crosses the load factor returns a `&mut V` into the NEW table (the rehash row); move-only `K` and `V` (`String` keys, a
`Box` value); `key()` by reference; `entry` under `Rc(RefCell(HashMap))` through `with_mut` and, after Q2, through a guard.

---

## Q5 — JsonValue `get`/`at`/`pointer`: yes, borrowed

`get(self : &Self, key : &String) -> Option(&JsonValue)`, `at(self : &Self, index : usize) -> Option(&JsonValue)`,
`pointer(self : &Self, path : &String) -> Option(&JsonValue)` with `_json_pointer_at` spelled over an origin parameter
(`generic(p : Origin), v : &(JsonValue, p), … -> Option(&(JsonValue, p))`, the recursion carrying `p`) — serde_json's
`Value::get`/`pointer` exactly, and the `Option` form of the `Index` impls that already lend (`index : -> &Self.Output`). Owned
callers clone at the use site (`b.pointer("/xs").unwrap().clone()`), Rust's `.cloned()`. `TomlValue.get`/`at` (toml.yo 273/342)
take the same shape in the same PR (B8-Q5 scoped "the json/toml rows"). `get_mut`/`pointer_mut` are optional (serde has them;
add if the `insert`/`remove` tests want an in-place edit). **No CTFE impact:** `comptime_json_parse` lifts into the evaluator's
own comptime value type (`src/evaluator/builtins/comptime_data.yo`, `_lift_json`), so `tests/comptime.test.yo`'s `CFG_JSON.get(…)`
chains are untouched. `tests/encoding/json.test.yo` 619 (`v.pointer("").unwrap() == v`) needs either piece 3's blanket `Eq`
over `&T` or a bound `.*` operand until the deref S2 is fixed.

---

## Side findings (not G2 deliverables; for the coordinator to file or confirm)

1. `.*` on a projection call result: already `issues/fixed/2026-11-05-dereferencing-a-projection-call-result-is-an-internal-error.md`
   — raise its priority: it gates the idioms of Q2 and Q4 (measured: `s.get().*` fails to evaluate; `s.get().* == i32(5)` is an
   ICE "arg has no ExprInfo"; repros `~/Workspace/Yo-wt/fable-g2/g6.yo`, `g6b.yo`).
2. `guard2.yo` / `guard3.yo` are two new G-B programs (O-4 and O-5 shapes over a `Drop` holder with a heap mark); the first is a
   confirmed safe-code heap-use-after-free on the tip under ASan. They belong in `tests/origins/unsound/` with O-4/O-5's PRs.
3. An aborted task's locals are dropped only when the loop releases the machine, after `t.await` returns (`g7b.yo`, handle
   control, same timing): a documented semantics, not a bug, but the guard's doc must say it.

### Standing-verdict interactions

- VERDICTS-12 B8-Q5/B8-Q6 and VERDICTS-13 §8 (guards recommended): **applied**.
- VERDICTS-28 Q1 (uniform `&mut Impl(FnMut)` slots): `or_insert_with`/`and_modify`/`get_or_insert_with` keep it.
- VERDICTS-35 (spell the result origin): `or_insert -> &mut(V, p)` and `-> Option(&(JsonValue, p))` spell theirs.
- BCC §7 P3 (no deref coercion): Q1(f)'s `v.*.*` is that rule's price, accepted. P7 (`LendingIterator`): unchanged;
  `Iterator` stays non-lending and the cursors fit it because `Item : &(T, p)` carries the origin in the type.
- Decision 41/46 texts: amended by Q2 (condition 6); decision 49 S2 adds `Deref`/`DerefMut` on the guards.
