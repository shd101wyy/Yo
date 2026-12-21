# VERDICTS-125 — the A4-lend origin holes: a cell-lent `&mut` result holds what the call's other arguments hold (U), a stored reborrow of a `&mut` reference binding pins it (P), `alloc_dropping` takes `T <: Escapable` (D) (design advisor Fable, 2026-12-21)

Status: **Adopted 2026-12-21 by the coordinator, under the maintainer's standing delegation to Fable. Landed in v0.2.91:** rules U and P in #2592 (`fix/l-origin-holes`), rule D with `std/heap/bump.yo` (arena-std). Fallback F1 (§6) was not taken. The registry row is `ZIG_STYLE_ALLOCATORS.A4-lend` in `plans/DECISIONS.tsv`; the implementation's own account is [`ZIG_STYLE_ALLOCATORS`](../backlog/ZIG_STYLE_ALLOCATORS.md) §4.3. The issues it answers are `issues/fixed/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.md`, `issues/fixed/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.md` and `issues/fixed/2026-12-21-a-stored-reborrow-through-a-mut-reference-binding-does-not-freeze-the-binding.md`.

The ruling follows as delivered. Its line numbers are develop `5332db3a3a`'s; the lanes' scratch paths it names are outside the tree.


- Date: 2026-12-21. Consultant: Fable. For: the v0.2.91 coordinator, lanes `v91-arena-std` and `arena-c`.
- Basis: develop `5332db3a3a` (every `src/` line number below), branch `v0291/arena-std` @ `08aa360e54`,
  the issue `issues/fixed/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.md` (then open, on the
  arena-std branch only).
- **Read, not run.** The brief was read-only with no builds, so no probe was executed. Every claim about what
  develop accepts, other than the issue's own ASan repro, comes from reading the code. §5 lists the probes the
  lane runs before it writes code; three of them can change the scope.

## 0. Verdict

1. **Fix it in v0.2.91. Do not narrow L as the plan.** The lane's rule is right in direction and incomplete.
   The rule to build is §3: U (the handle holds what the call's other arguments hold), P (a handle whose
   reborrow leaves name tracking is pinned), D (`alloc_dropping` takes `T <: Escapable`).
2. **There are two holes, and the second needs no argument.** `last = .Some(&a.*); a.val = i64(99);` breaks
   `&` on develop with an origin-free payload. A payload restriction does not close it (§6).
3. **arena-std merges after the fix**, stacked on it (§7).
4. **The cut waits for the fix.** If the fix is not Tier 1 green by 2026-12-24 12:00, the fallback is F1 (§6)
   and arena-std slips to v0.2.92. Shipping L as it stands on develop is not an option.
5. The issue stays S1 and open, and is filed on develop today (§8). L has not shipped in any release.

## 1. What is wrong

The checker roots a reference result at its place only: `-> &(T, p)` "points where `p` says"
(`utils.yo:11607-11611`; `generic_result_binder_modes` walks the result with `through_refs = false`,
`utils.yo:11700`). That is sound under one invariant.

**H: what a place stores is covered by that place's own loan entries**, because every store went through a
sink the checker sees: `bind` (`utils.yo:13664`), the `=` and field-write joins (`bind_join_roots_for`
`utils.yo:16279`, `place_write_join` `utils.yo:15994`), a `&mut` lend's write-back
(`calls/function.yo:12663-12684`).

A4-lend added the first store through a `&` path. The callee writes `v` behind a raw pointer, no sink sees it,
and the arena's type does not name `T`, so the E0909 wall (which reads the cell's payload type) says nothing.

As built, the code already treats **the handle as the holder of its referent**: a write through a cell-lent
handle joins the handle's own flow set, because `store_through_mut_join` skips its non-`mut` arena target
(`utils.yo:16039`, the mode from `utils.yo:13632`) and `assignment.yo:2553-2562` falls back to
`place_write_join` on the handle; a `&mut` lend of the handle writes back into the handle
(`_lend_write_back_into`, `calls/function.yo:12677`). The fix completes that model. It does not make the arena
the holder: that route loses precision (a loop-local root stored in an outer arena trips the §7 scope check,
`utils.yo:16364-16393`) and its join ranges end at the arena's last mention, not the handles'.

## 2. (a) Is the lane's rule sound and complete?

Rule (1) (the result holds the origins of the `T`-typed arguments) is sound for what it covers and too
narrow. Rule (2) (`&h.*` rooted at the handle's origin, handle frozen) is required, and independent of (1).

| # | Route into the cell, or out of the model | Lane's rule | Ruling |
| --- | --- | --- | --- |
| 1 | by-value `v : T`, generic callee (the repro) | covered | U |
| 2 | by-value `v : H`, non-generic callee (`put_h(self : &Self, v : H) -> &mut(H, self)`): no binder to match | missed | U is by argument value, not by binder |
| 3 | a `&` argument stored as is (`s : &str` into `Tok(text : s)`), or a temporary lent to it | missed | U; R-TEMP stays on for it |
| 4 | a `&mut` argument whose pointee is moved in | missed | U, exclusive entry on that place |
| 5 | a closure argument: its type carries no origin, so `p_carries` (`utils.yo:11526-11530`) is false; the loans are `type_holds_closure_loans` (`utils.yo:12285`). Also covers a future `alloc_with(f)` | missed | U uses `origin_of`'s predicate set |
| 6 | `alloc_list`'s `fill : T` (`T <: Copy` admits `&str`) | covered by (1) if `[T]` is walked | U |
| 7 | `alloc_dropping`: the arena reads the value again at `reset`/drop, after the result is dead. No rule on the result covers it | missed | D |
| 8 | an unbound result (`last = .Some(arena.alloc(..))`, a call operand, a chain leaf) | "same holds" noted | U1 sits in the shared root list, so all five readers get it |
| 9 | a forwarder returning a handle whose referent borrows the forwarder's own local | missed | U3 |
| 10 | a stored reborrow of the handle with no argument at all (`=` join, capture) | rule (2) | P |
| 11 | a write through the handle, a `&mut` lend of it to a storing callee | not raised | expected to hold today (§1); pinned as rows |

Out of scope, and K1's: a store whose type parameter is the type's own (`Store(T)` behind a cell). That is
the E0909 wall and the invariance rule, not this call rule.

Why (2) is needed and why a plain union breaks the chain: a `=` join grounds a reference-binding root to its
entries (`_origin_ground_root`, `utils.yo:16882-16910`). That is right when a write through the handle
conflicts at the ground place, which an exclusive loan guarantees and a `shared_loan` does not: a write through
`a` is an access to the place `a` by name (`local_borrow_place_of` stops at `.*`, `utils.yo:9520`; overlap is by
name, `utils.yo:9822`), and the join entry names `arena`. Keeping `(n, &)` in the join instead trips the §7
scope check, since `n` is the loop body's local. So: ground as today, and freeze the handle separately.

## 3. (b) The rule, and where

**Definition.** A *cell-lend call*: the callee's result is `&mut`, and an argument its result origin names is
passed to a `&` parameter and has a type holding an `UnsafeCell`. Today the test is written twice
(`initialization-assignment.yo:1449-1459`, `builtins/ptr-fns.yo:490-493`). Make it one helper in `utils.yo`.

**U. The result of a cell-lend call holds what every other argument holds, each in its own mode.**

- **U1, `projection_call_root_args` (`utils.yo:11463`).** For a cell-lend call, every argument other than the
  lender is a root as if the result origin named it (`p_named`, `utils.yo:11552`), minus raw pointers and type
  arguments as today. `p_carries` widens to `type_carries_origin || type_holds_closure_loans ||
  type_holds_scoped_handle || is_future_value_type`. Mark these roots with a new `ProjectionRootArg` field
  (say `stored : bool`). Reference arguments keep `by_value : false`, so R-TEMP still rejects a temporary.
  This one list feeds `_bind_projection_result`, R-CALL (`utils.yo:12433-12452`), call operands
  (`calls/function.yo:6668`), chain leaves (`initialization-assignment.yo:1027`, `1045`) and the return rule
  (`ptr-fns.yo:452`, `410`).
- **U2, `_bind_projection_result` (`initialization-assignment.yo:1146`).** A `stored` root contributes
  `origin_of(arg)`. Register each as its own entry under the result's name, as `bind` does
  (`utils.yo:13664`: one `local_borrow_register` per root, own mode, no access check), **before** the main
  entry, so the newest entry stays the cell-lent one (`local_borrow_info_of` and `local_borrow_update` take
  the newest, `utils.yo:9889`, `11148`; `_holder_roots_named_into` reads the run, `utils.yo:13617`). Do not
  put them in `places`: the mode filter at line 1414 drops them and `shared_loan` (line 1556) is all or
  nothing. Per-root entries also get the parent freeze, which the main entry computes for `places(0)` only
  (`utils.yo:10989`), and the freeze extends every entry of a parent by name (`utils.yo:11083`).
- **U3, the return rule (`_projection_call_root_error`, `ptr-fns.yo:447`).** For a cell-lend inner call, a
  `stored` root's held places are judged in every mode (line 482 skips `&` ones for a `&mut` result): a place
  of this frame (a local, a by-value parameter's slot) is E0912. A parameter's place passes without the
  spelled-origin check, since the caller's U1 holds every argument of the forwarder's own call.

**P. A cell-lent `&mut` handle whose entries are read in place of the handle is pinned.** From that token to
the handle's scope end, a loan on the place `h` in the stored reborrow's mode (`&`: no write, move or `&mut`
lend through `h`; `&mut`: no use). It is the sound over-approximation of "frozen while the reborrow lives".

- Sites: `_origin_ground_root` when `through_reference` holds (`utils.yo:16894`) and the binding's newest
  entry has `shared_loan`; `reference_binding_referents` (`utils.yo:13515`, the capture reborrow
  `{ y : &a.* }`, `values/anonymous-function.yo:1086`). One helper, called from both.
- Storage: an entry in `g_local_borrow_joins` (it must outlive the joining block; `access` scans that table,
  `utils.yo:10126`) under a hidden name, flagged (a `handle_pin` field beside `shared_loan`,
  `utils.yo:8481`). No holder's set ever contains it, so the §7 check and A19a never see it.
- A19b (`utils.yo:16823`): judge a pin against earlier accesses only when the handle is declared outside the
  loop, and then always as live. A handle declared in the body is a fresh referent each iteration.
- E0911 at the conflicting access, naming the handle and the store.

**D. `alloc_dropping` gets `where(T <: Escapable)`** (`std/heap/bump.yo:228`, as `Rc`'s payload,
`std/prelude.yo:10115`). A value whose destructor the arena runs later may hold no borrow.

**A4-lend's callee promise, restated** (decision row and both manuals): the referent is unaliased; it holds
nothing but what the call's arguments carry; the callee does not read it after returning, except in the
destructor of an `Escapable` value.

Limits accepted for v0.2.91: the blanket union freezes an argument the callee never stores; a pin lasts to the
handle's scope end and survives a re-point. A referent place per allocation would give Rust's precision. That
is a v0.2.92 question, and only if these limits are met in practice.

## 4. Rows

In `tests/unsafe-cell.test.yo` over the user-written store, and in `tests/arena-origin.test.yo` over `Arena`
(the seed derives no `TrivialDrop`, so the error rows are not in `std/`).

Fail before, pass after (each is accepted today, by reading, unless marked):

| Row | Program | After |
| --- | --- | --- |
| R1 | the issue's repro: `h := store.put(H(r : s.as_str()))`, `s.push_str(..)`, read `h.r` | E0911 at `push_str`; ASan-clean when the write follows `h`'s last use |
| R2 | R1 through a non-generic `put_h(self : &Self, v : H)` | E0911 |
| R3 | `put_ref(self : &Self, s : &str) -> &mut(H, self)`: the owner written; then a temporary argument | E0911; E0911 (R-TEMP) |
| R4 | `v` is a capture-list closure borrowing `s` | E0911 at the write, or rejected at the call |
| R5 | `xs := arena.alloc_list(usize(2), s.as_str())`, `s.push_str(..)` | E0911 |
| R6 | unbound: `last = .Some(store.put(H(r : s.as_str())))`; the call as an operand of a holder-returning call | E0911 |
| R7 | a forwarder returns `a.put(H(r : t.as_str()))` with `t` its own local | E0912 at the definition |
| R8 | `mk(a : &Store, s : &str) -> &mut(H, a)` forwarding `s`: accepted; its caller writes the owner | E0911 at the caller |
| R9 | payload holds `&mut x`: `x` read while the handle lives; a second `put` meanwhile | E0911; accepted |
| R10 | `last = .Some(&a.*); a.val = i64(99);` read `last`. Also the `&mut a.*` form | E0911 at the write |
| R11 | the issue's second shape (`b` links `&a.*`, the arm writes `a.val`) | E0911 |
| R12 | `a := arena.alloc_dropping(String.from("x")); b := arena.alloc(H(r : a.as_str())); a.push_str(..)` | E0911 |
| R13 | a closure capturing `{ y : &a.* }`, then `a.val = ..`, then the call | E0911 |
| R14 | the handle declared before a loop: written at the top of the body, stored at the bottom | E0911 (A19b) |
| R15 | `arena.alloc_dropping(G(r : &s))` with a `Drop` on `G` that reads `r` | rejected at the call (`Escapable`) |

Expected to hold today; pinned as rows, and fixed in the same PR if one does not:

- Q1: `h.r = t.as_str(); t.push_str(..);` read `h.r`: E0911.
- Q2: `h.set(t.as_str())` with `set(self : &mut Self, v : &str)`, same tail: E0911.

Must keep passing:

- K1: the loop-built chain (`std/heap/bump.test.yo`, "a chain of nodes…") and the benchmark's `bump` mode.
- K2: two results coexist and write, and the forwarder (`tests/unsafe-cell.test.yo:428-442`).
- K3: the write after the handle's last use is accepted (R1 with `use(h)` first): the handle holds, not the arena.
- K4: in a loop, `n := arena.alloc(..); n.val = ..; last = .Some(&n.*);` is accepted: no pin leaks across iterations.
- K5: a loop-local root that dies with its handle (`t := arena.alloc(Tok(text : line.as_str())); use(t);`) is accepted.
- K6: the E0911 rows at `reset`, move, drop and `&mut` borrow; E0951 at the definition.
- K7: `origins-corpus.sh` 145 and `origins-unsound.sh` 746, unchanged.

## 5. Probes before coding (`bin-b0`, seconds each)

1. R7, R10, R12, R13, Q1, Q2 as written: confirm each verdict above on develop.
2. **The plain-reference twin of R10**: `a := &mut x; last = .Some(&a.*); a.val = ..;` read `last`. Nothing I
   read rejects it (the join holds `x`, the write accesses `a`, `a`'s own loan has ended). If it is accepted,
   it is a hole older than L at the same site: P then applies to every `&mut` reference binding, and it gets
   its own issue. If it is E0911, find the mechanism first: it may be the simpler way to do P.
3. A bare `&mut` handle in a `&` value position (`x := Option(&Tok).Some(a)`): a move, an error or a reborrow?
   If a reborrow that reads `a`'s entries, it is a third P site.
4. Is `arena.alloc(<closure borrowing s>)` accepted (`TrivialDrop` of a capture record)? Decides R4's form.
5. Optional, not L's: a holder copied at a loop's head (`n := last;`), its root written, `n` read, `last`
   re-stored at the bottom. File it if it reproduces.

## 6. (c) Restrict L instead?

No, as the plan. Yes, as the fallback.

- A payload restriction (origin-free `T`) closes hole 1 and not hole 2, which stores no argument. A sound
  narrow L is **F1**: (i) at a cell-lend call, an argument carrying an origin, closure loans, a scoped handle
  or a future is E0909, checked in `lend_through` (`calls/function.yo:12330`) so unbound calls are covered;
  (ii) a join or capture that would read a cell-lent handle's entries is rejected (in `bind_join_roots_for`,
  before it grounds, and in the capture path).
- F1 deletes what A4 is for: `_Link(next : Option(&Self))`, the chain row, the benchmark's `bump` mode
  (`scripts/bench/arena-tokenizer.yo:49`, `173`), §4.1's `Node(p)`, and handles in any collection. What
  `std/heap/bump.yo` would ship is a scalar bump. RN's work would have no user this cycle.
- F1 touches the same two places as U and P. It is smaller, not safer.

Gate: the fix PR Tier 1 green by **2026-12-24 12:00**. Order of preference: the fix lands and the cut is on
time; the fix lands and the cut slips up to two days (the standing rule is that a cut waits for its lanes);
F1 lands, arena-std and A4's std half move to v0.2.92, and the general rule follows there.

## 7. (d) Merge order

After the fix, as a stack.

1. Fix PR off develop (`src/`, the rows over the user-written store, the docs and the decision row). The
   idle arena-std agent has the repro and the probes; arena-c's author knows `_bind_projection_result`.
   Either can take it. One owner.
2. arena-std rebases onto it as a draft: D, the `Arena` rows of §4, the "known gaps" text removed from
   `EXPLICIT_ALLOCATORS.md` (both languages), §4.3's built note. Its stage 1 is rebuilt, since `src/` changed.
3. One battery: retarget the top to develop.

Merging arena-std first would put a std-reachable S1 and a manual that says "lifetime is the checker's" on
develop three days before a cut, for no gain: the branch is finished and loses nothing by waiting.

The S2 `…-binding-an-arena-alloc-through-a-reference-parameter-is-e0951.md` lives in the branch U2 rewrites
(a reference-binding lender's `holder_roots` are dropped by the same filter, `initialization-assignment.yo:1408-1421`).
Fix it there if it falls out. It is not required.

## 8. (e) Bookkeeping

- **File on develop today**, as a docs-only PR: the issue and its repro are on the arena-std branch only,
  while the hole is on develop. It stays `**Severity:** S1`, open, in `issues/`.
- **Two issues.** Keep the existing file name (the plan, the tests and the PR body cite it) and add the routes
  of §2 (rows 2-9). File hole 2 on its own, S1: a stored reborrow of an arena handle does not freeze the
  handle. Its site and rows differ (`_origin_ground_root`; R10-R14).
- Both move to `issues/fixed/` in the fix PR, with the rows. `alloc_dropping`'s bound is fixed in the
  arena-std branch before it merges and needs no issue: it never reaches develop.
- `plans/DECISIONS.tsv`: amend the `ZIG_STYLE_ALLOCATORS.A4-lend` row (the rule gains U, P and the restated
  promise; enforcement gains the new rows). Amend `A4-arena` for D. No new `none` row.
- Docs in the fix PR: `OWNERSHIP_AND_BORROWING.md` (en, zh-CN), `yo-design.instructions.md`, plan §4.3.
- Release notes: L is not in v0.2.90, so nothing published is retracted. The v0.2.91 notes describe L with
  the rule as fixed. Under F1 they describe the narrow L, and no S1 is listed as open.
- Cut checklist: no open S1 filed this cycle against a v0.2.91 feature.
