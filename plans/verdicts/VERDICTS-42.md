# VERDICTS-42 — a move-only element lent for a call while another "handle" clears its container: no runtime guard, no new origin rule; the value program is already E0901, the shared-cell twin already panics, and the one live route is the deprecated `ref(...)` spelling, closed by V5 Generation B's parser PR

**Binding, 2026-11-10.** Read against `origin/develop` `fe58873dd` (fetched 2026-11-10): the issue
`issues/fixed/2026-10-23-a-move-only-element-borrowed-for-a-call-is-freed-when-an-argument-clears-its-container-through-another-handle.md`
and its repro, `std/collections/array_list.yo` (the `struct` since B8, `Index(usize)`, `clear`), `std/sync/refcell.yo`
(`_RefCellRelease`'s SAFETY note names this issue), `std/sync/mutex.yo` (re-entry panics), `src/evaluator/utils.yo`
(`set_expr_as_needs_to_call_dup_for_borrowed_projection`), `src/codegen/exprs/other_fn_call.yo`
(`_get_interior_ref_container_code`, `_emit_borrow_acquires`, `_maybe_emit_auto_borrow_assert`),
`src/codegen/functions/generation.yo` (`_maybe_emit_method_entry_borrow_assert`), `src/codegen/functions/gc_runtime.yo`
(`__yo_borrow_*`), `src/types/flowability.yo` (`_reject_if_container_reachable`), `std/prelude.yo` (`__borrow_guard`),
`plans/VALUES_BY_DEFAULT.md` §3.10 and decisions 17/28/41/46/47, `plans/backlog/REFERENCES_AND_ORIGINS.md` O9 and §5
"Shared cells", `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §2/§6/§8/§11, `plans/handover/VBD_RELEASE_SCHEDULE.md`
v0.2.77–v0.2.79 rows and §5f decisions 31/37, `scripts/origins-unsound.sh`, `tests/cli-cases/refcell-with-mut-under-with-panics/`,
`issues/README.md`. Probes: 16 programs in `/tmp/v42/probe/` (local only), type-checked and ASan-run with the s1fix
tree binary (built from `f8c70b02a`, five commits behind the tip) over develop's std (`git archive origin/develop std`).
Principles applied: semantically exact over a patch; Rust parity; no compatibility scaffolding; the run-time check has
one spelling (decision 41).

---

## Verdict

1. **The issue's program does not compile on develop, and its premise is gone.** `hs2 := hs` on an `ArrayList`
   MOVES since B8 (the list is a `struct`, the only owner of its buffer), so `hs(usize(0))` is **E0901 use of moved
   value** (measured). "A second handle to a value container" cannot be written in safe code: unique ownership makes
   name identity place identity, which is why E0910's name comparison is exact for value roots (§3.10: "a place rooted
   in a value local is reachable only through that local"), not a bug. Every other way to reach one list under two
   names was probed and is rejected or panics (§1 table). **The value-language part of the issue is resolved
   wholesale** — by B8 together with decisions 17, 46, 41, 47 and 28, not by a targeted fix.
2. **(a) runtime guard: rejected.** Three grounds. (i) Decision 41 names this exact alternative and rejects it: "a
   per-site or per-module opt-in to the run-time mark … leaves every cell paying for marks some other site might need";
   the run-time check has ONE spelling, `RefCell(T)`, and the user who wants Rust's `BorrowMutError` writes
   `Rc(RefCell(ArrayList(T)))` — which already panics (probe p6, `RefCell.with_mut: the value is already borrowed …`).
   (ii) A value container has no header word to mark: `__yo_borrow_acquire` writes `__yo_rc_prefix_t.borrow_count`,
   which only a counted object carries; `_get_interior_ref_container_code` returns `.None` for a value container by
   design (the `Array` C type error of PR #473) and `Rc`/`Arc` carry no marks (`carries_no_borrow_marks`). Adding a
   mark would re-add the per-value header B8 removed and reverse CP2c/CP2d. (iii) The machinery is dying: G3
   (v0.2.78) deletes `__borrow_guard`/`__yo_borrow_check`; `_emit_borrow_acquires`, `_maybe_emit_auto_borrow_assert`,
   `_maybe_emit_method_entry_borrow_assert` and the `__yo_borrow_*` C primitives exist only for `ref(...)` objects and
   are dead the day V5 Generation B drops the spelling (v0.2.79, §5f decision 37). Building a guard on them would be
   scaffolding for two releases.
3. **(b) a new origin rule: not needed.** The design already makes "a `&` into a shared cell's payload holds the
   cell's dynamic borrow" true by construction: the only ways to obtain `&T`/`&mut T` into a `RefCell` payload are the
   `with`/`with_mut` bodies (the mark is held for the body) and, from G2, the guard values whose `Drop` releases it
   (VERDICTS-36 Q2); a `&` through a plain `Rc` deref freezes the handle and the payload is read-only (O9, decision
   46: `hs2.clear()` through an `Rc` is E0919, measured). `origin_of(hs(0))` needs no cell entry because no cell is on
   its path in the value program, and where a cell IS on the path the guard, not the origin, carries the exclusivity.
   Nothing to add to O-1…O-6.
4. **(c) what is left, exactly: the deprecated `ref(...)` spelling.** `H :: ref(struct(items : ArrayList(RefCell(String))))`,
   `h2 := h` (a handle copy, warned at the declaration since v0.2.74), then `h.items(usize(0)).with_mut(v => { h2.items.clear(); … })`
   type-checks and is a heap-use-after-free under ASan (probe p2); so is the non-closure sibling form
   `f(&h.items(usize(0)), h2)` with `f` clearing `other.items` (p13). Cause: the static side never related two `ref`
   handles (decision 28's reference-semantic-edge clause is by TYPE for non-closure siblings but the path here is a
   `ref`-rooted FIELD, `h.items`, and `_reject_if_container_reachable` judges an atom container; the closure clause is
   by NAME), and the run-time side marks only a container that is itself a counted object — `h.items` is a value, so
   the mark has nowhere to go. **Rule: document, do not fix** (maintainer directive 2026-10-23 for features being
   removed; `ref` is V5's). The hole needs a spelling that warns at every use and is deleted by the parser PR; the
   tree-gated drop (every seed through v0.2.78 accepts `ref`) is the fix, and the parser PR carries the must-reject
   rows (§3). A coarse static rule for `ref` (any sibling or capture of the same `ref` type conflicts) is the issue's
   direction 3 and would need a census over src's 74 remaining `ref` declarations for false rejections — not worth it
   for two releases; the fallback is recorded in §4 in case the maintainer wants the hole closed before the drop.
5. **Release: v0.2.77, now, as a docs-and-tests PR; no compiler change; no seed relevance.** The `ref` rows ride the
   v0.2.79 parser PR. The s1fix lane's item 4 is closed by this verdict: direction 2 is not built.

## 1. The alias matrix on develop (measured)

| # | Shape (element `RefCell(String)` in an `ArrayList`, lent to a call, container cleared inside) | `yo check` | Run (ASan) |
| --- | --- | --- | --- |
| p1 | the issue's program: `hs2 := hs; hs(0).with_mut(v => hs2.clear())` | **E0901** use of moved value (`hs2 := hs` moves) | — |
| p9 | same name: `hs(0).with_mut(v => hs.clear())` | **E0910** (decision 28) | — |
| p4 | `r := &mut hs; hs(0).with_mut(v => r.clear())` | **E0911** (`r` live, exclusive) | — |
| p10 | holder `w := W(xs : &mut hs); hs(0).with_mut(v => w.xs.clear())` | **E0911** | — |
| p16 | capture list `hs(0).with({ h : &mut hs }(v) => h.clear())` | **E0910** | — |
| p5b | stored closure `(mut(c) : Impl(FnMut(…))) = ({ hs : &mut hs }(n) => hs.clear()); hs(0).with_mut(v => c(0))` | **E0910** (`c` borrows `hs` to its scope end) | — |
| p5a | same with an implicit capture | **E0901** (an escaping closure moves `hs`) | — |
| p8/p15 | inside `f(xs : &mut ArrayList(…))`: `xs(0).with_mut({ xs : &mut xs.* }(v) => xs.clear())` / `.with(…)` | **E0909** (a borrow into a `sink`) / **E0910** | — |
| p3 | module-level `(mut(hs) : ArrayList(…))`, same name | **E0916** (decision 18 rule 3: no `&mut` lend of a mutable global) | — |
| p7 | `Rc(ArrayList(…))`, `hs2 := Rc.clone(hs)`, `hs2.clear()` | **E0919** (decision 46: read-only payload) | — |
| p6 | `Rc(RefCell(ArrayList(RefCell(String))))` — Rust's `Rc<RefCell<Vec<RefCell<String>>>>` | accepted | **panics** `RefCell.with_mut: the value is already borrowed (a with, with_mut or replace_with body is running)` — Rust's `BorrowMutError` |
| p11 | module-level immutable `RefCell(ArrayList(…))` | accepted | **panics**, same message |
| p12 | `Arc(Mutex(ArrayList(…)))`, re-entered | accepted | **panics** `Mutex: locked again by the thread that already holds it` |
| **p2** | **`H :: ref(struct(items : …))`, `h2 := h`, closure clears `h2.items`** | **accepted** (deprecation warning only) | **heap-use-after-free** |
| **p13** | **`ref` handle as a by-value sibling: `f(&h.items(0), h2)`** | **accepted** (warning only) | **heap-use-after-free** |
| p14 | `ref` handle, same name `h.items(0).with_mut(v => h.items.clear())` | **E0910** | — |

Every row outside `ref` is Rust's answer: a static rejection where Rust's borrow checker rejects, a panic where Rust
panics (`RefCell`), a panic where Rust deadlocks or panics (`Mutex` re-entry). The two bold rows are the issue.

## 2. Why the issue read differently on 2026-10-23

The issue was filed when `ArrayList` was still a `ref` object: `hs2 := hs` copied a handle, so "E0910 compares names"
was the operative gap, and the caller-owned +1 of Aliasing Stage 0 (skipped for a move-only element, correctly: its
"dup" would be a second owner) was the only thing between the lend and the free. B8 made the list a value and, with
it, made the names decisive. The issue's own fix direction 1 ("hold the container") is also moot: nothing but the one
owner can hold it. The repro file in `issues/repros/` must be rewritten to the `ref` form (p2) and a second one added
for the sibling form (p13); the current file documents a program the compiler rejects.

## 3. The PR (v0.2.77, docs and tests, one lane-day)

**Issue doc** — keep the file name (`issues/README.md`: names survive re-triage), rewrite the body:
`**Severity:** S1 — heap-use-after-free in accepted code, reachable only through the deprecated `ref(...)` spelling
(warned at every declaration since v0.2.74); the value program is E0901 since B8.` `**Status:** OPEN until V5
Generation B's parser PR (v0.2.79, `plans/handover/VBD_RELEASE_SCHEDULE.md` §5f decision 37) makes `ref(` E0009; no
fix is built for the spelling (maintainer, 2026-10-23: features being removed are documented, not fixed).` Cause: §1's
two bold rows and the mechanism in Verdict 4. Fix directions 1–3: struck, with one line each from Verdict 2–4. It
moves to `issues/fixed/` in the parser PR, never to `retired/` (the route is live until then).

**`std/sync/refcell.yo`** — `_RefCellRelease`'s `Drop` SAFETY note: replace "A cell stored by value in a container that
the body clears through another handle is not covered yet (…)" with "A cell stored by value in a container cannot be
reached through a second handle (B8: the container is its only owner; a second name is E0901/E0910/E0911), except
through the deprecated `ref(...)` spelling (issue …, closed by V5 Generation B)." Comment-only: no emit change.

**G-B rows (`tests/origins/unsound/`, `scripts/origins-unsound.sh` format):**
- `move-only-element-lent-container-moved.yo` — `// expect: E0901`, the issue's program verbatim (p1). If the
  rejection ever disappears the runner compiles it under ASan and prints the UAF beside the missing code.
- `move-only-element-lent-container-moved-pos.yo` — `// expect: accept`: the same shape with the invalidating event
  after the last use (`hs(0).with_mut(v => println(&v.*)); mut(hs2) := hs; hs2.clear();`), exit 0 under ASan.
- `ref-handle-copy-clears-lent-element.yo` (p2) and `ref-handle-sibling-clears-lent-element.yo` (p13) — `// expect: E0009`.
  **These land in the v0.2.79 parser PR**, not now: the runner has no known-failing list, and an accepted row turns the
  `origins-corpus` job red. Until then they are the two files under `issues/repros/` (above), named in the issue doc and
  in §5f decision 37's kept-list so the parser PR cannot forget them.

**cli-case `refcell-element-lent-outer-cell-cleared-panics`** (the `refcell-with-mut-under-with-panics` shape: `cmd`
`build run`, `expected_rc` 1, `opts` with `stdout_keep_match=RefCell\.with_mut: the value is already borrowed \(a with, with_mut or replace_with body is running\)`,
`timeout=300`): p6's program — `hs := Rc.new(RefCell(ArrayList(RefCell(String))).new(…)); hs2 := Rc.clone(hs);
hs.with(xs => xs(usize(0)).with_mut({ h : &hs2 }(v) => { h.with_mut(xs2 => xs2.clear()); println(&v.*); }))`. It pins
the design's answer to the issue's question: the program Rust writes for this panics at the outer cell, before the
element is touched. The `opts` comment names the issue and the Rust twin.

**`comptime_expect_error` rows** in `tests/local_borrows.test.yo` (E0911: p4, p10) and `tests/move_only_collections.test.yo`
(E0901: p1; E0910: p9, p16, p5b; E0919: p7; E0916: p3) — only those the two files do not already pin for this shape
(grep the code AND the shape before adding; several are likely present). Each row's comment names the issue.

**Plans** — `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §11, one dated line: "the 2026-10-23 move-only-element
issue is a `ref(...)`-only hole; the value language rejects every second name (VERDICTS-42); rows with the parser PR".
`plans/handover/VBD_RELEASE_SCHEDULE.md` §5f decision 37's parser-PR list: add the two G-B rows and the deletion of
the `ref`-era borrow backstop — `__yo_borrow_acquire/release/assert_unborrowed` (+ `_atomic`),
`generate_borrow_runtime_primitives`, `_emit_borrow_acquires`/`_emit_borrow_releases`, `_get_interior_ref_container_code`,
`_maybe_emit_auto_borrow_assert`, `_maybe_emit_method_entry_borrow_assert`, `function_param_mutation_mask`'s borrow-mask
readers and the three prelude externs — since no type carries borrow marks once `ref` is gone (`Rc`/`Arc`: the header
bits are the weak count). G3 (v0.2.78) stays as written: `__borrow_guard`/`__yo_borrow_check` only.

**Tier 1:** no compiler change, so no build; `check ./std` (the comment edit), the two test files, the new cli-case
through `scripts/cli-diff-test.sh`, `scripts/origins-unsound.sh` with a tree binary (the two new rows), fmt,
`check-issue-refs.sh`. Say under Deferred that the `ref` rows wait for the parser PR.

## 4. Fallback, only if the maintainer wants the `ref` hole closed before v0.2.79

The exact-by-design rule is §3.10 outcome (c): a write through a shared handle the summaries cannot relate is a
compile error naming `RefCell`. `ref(struct)` handles were exempted from (c) "until V5" on the promise of the entry-time
assert, which cannot see a value field. Lifting the exemption for the one shape here: in
`_reject_if_container_reachable` (flowability.yo) and the closure-capture overlap of `calls/function.yo`, when the lent
place's path is rooted at a binding of `ref` type `R` (`is_reference_semantics`), a sibling argument or a capture
whose type may reach `R` through a reference-semantic edge (`_type_may_reach_any_of`, the clause that already exists
for non-closure siblings on an atom container) is **E0910** with the existing text plus one help line:
"`ref(...)` is deprecated; hold a shared list as `Rc(RefCell(ArrayList(T)))`, whose `with_mut` panics instead of
freeing a borrowed element". It is coarse by type (two unrelated handles of one `ref` type conflict), so it lands
only behind a census: `check ./src` and `check ./std` must show zero new rejections, else the sweep is not paid. Gen
A, rules only reject, empty emit-diff. I do not recommend it; it is the issue's direction 3 restricted to a dying
spelling, and the drop is a release and a half away.

## 5. Rejected alternatives, recorded

- **Direction 1 (+1 on the nearest counted object):** no counted object exists on a value path; on the `ref` path the
  +1 keeps the OBJECT alive while `clear` destroys the element in place (the issue's own observation).
- **Direction 2 (a mark on the container via the auto-borrow machinery):** Verdict 2.
- **A `borrow_count` word in every value `ArrayList`/`Deque`/`HashMap`:** reverses B8's header removal, taxes every
  `push`/`pop`/`clear` with an assert the static rules have already discharged, and is decision 41's rejected
  per-site mark under another name.
- **Moving the issue to `issues/retired/`:** wrong while p2/p13 compile and run; `fixed/` with the parser PR.
- **A new diagnostic code:** none; every rejection above is an existing rule (E0901, E0910, E0911, E0916, E0919), and
  the parser drop's code is E0009.

## Amendments to earlier documents

- `plans/VALUES_BY_DEFAULT.md` §3.10, the `ref(struct)` bullet ("they keep the entry-time assert"): add "(the assert
  cannot see a value field of a `ref` object, VERDICTS-42; the spelling's deletion closes it)".
- `issues/2026-10-23-…-through-another-handle.md`: §3's rewrite; `issues/repros/` twin files.
- `vbd-logs/s1fix/STATE.md` item 4: closed — no code; docs-and-tests PR per §3.
