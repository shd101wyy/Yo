# VERDICTS-15 — N1f FnMut half, 2026-11-03

Consultation #15, on n1f's five FnMut design questions (decision 43 N1f, FnMut half, Generation A, base develop ce827ae52). Consistent with decision 37 (`plans/VALUES_BY_DEFAULT.md`), decision 47, VERDICTS-1 Q10 and VERDICTS-14 Q4. Binding.

Grounding checked in the tree: a closure literal carries no `FnTraitT` until a slot types it (`_fn_trait_base_of` returns `""` for an unannotated closure, `src/evaluator/calls/helper.yo:1465`); a capture-list entry is param-like under decision 47 (`is_capture_list_value_binding`, `src/env.yo:697`; the E0917 text names the rebind, `src/evaluator/utils.yo:2553`); a `&mut self` call through a `&T` parameter is E0908 today (measured with v0.2.73 on a value struct); the corpus model (`tests/origins/model.yo`) has closures and loans but no call traits; `tests/` holds zero named `&mut`-capturing closures; std has 65 `Impl(Fn(` slots.

## Q1 — own state: option A (0.85)

**Verdict.** A. In a closure typed `FnMut`, a by-value capture-list entry is writable with no marker, for all four of decision 47's write kinds (reassignment, `&mut` lend, `&mut self` call, field/element write). Under an `Fn` or `FnOnce` slot an entry write stays E0917. B is rejected: `mut(x) : T` is E0009 for decision 47's stated reason (it meant `&mut T`), and a capture list is a parameter-like position. C is rejected: decision 37's example is the own-state counter, and deferring it leaves `FnMut` meaning only "writes a pointer", which N3's `sort_by`/`retain` bodies do not need but user code does.

**Reason.** Decision 47 exempts entries from `mut` because a write could only reach a per-call copy; under an `FnMut` slot the call takes `self : &mut Self`, so the write reaches the persistent record, and the slot's `FnMut` is the declaration-site marker that decision 47 wants visible (Rust's `let mut c`). The record is what the call borrows exclusively, so the write is a write under a `mut` binding, not a write to a parameter.

**Must add.** (1) A closure typed `FnMut` derives neither `Copy` nor `Clone` by the capture-record rule (`src/evaluator/utils/closure.yo:540`): decision 37 says it "stays move-only and second-class (decision 38 A)"; an own-state counter with all-`Copy` captures would otherwise fork its state on copy (Rust's known footgun). Test: `{ n : 0 }` typed `FnMut` with a `Copy` capture is not `Copy`. (2) E0917's capture-entry text gains the clause "or type the closure `FnMut(...)` if the state should persist across calls" (en + zh); re-record `tests/cli-cases/fix-migrate-mut-bindings` if its golden moves. (3) Tests: own-state write accepted under `Impl(FnMut)`, `&mut Impl(FnMut)` and `Dyn(FnMut)`; the same body at an `Fn` slot is E0917; at an `FnOnce` slot E0917 and `mut(m) := n` rebinds (a move); two calls observe the persisted state (the `closure_context` write n1f verified in C, pinned as a runtime test).

## Q2 — calling through a non-exclusive path: as proposed (0.9)

**Verdict.** Exactly Rust's. A call of an `FnMut` value is a `&mut self` receiver call, so decision 47 and the E0908 rule decide it with no new check: an unmarked local `(f : Impl(FnMut() -> i32)) = …; f()` is E0917 naming `mut(f)`; a by-value parameter `sink(f) : Impl(FnMut(...))` is E0917 naming the rebind `mut(g) := f;` (until V5 Generation B the by-value parameter spelling is `sink(f)`); `f : &Impl(FnMut(...))` and `d : &Dyn(FnMut(...))` are E0908 (the existing text already says "take it as `c : &mut T`"); `f : &mut Impl(FnMut(...))`, `mut(f)`, `(mut(d) : Dyn(FnMut(...)))` and a literal/temporary callee are accepted. Two live calls of one `FnMut` are E0911 through the ordinary exclusivity rule (decision 37), and decision 38 B's re-entry check stays until N3 (VERDICTS-1 Q10 condition).

**Spelling check.** `(mut(f) : Impl(FnMut() -> i32)) = …` is the current spelling (decision 47; `tests/closure_capture_list.test.yo:239` uses `(mut(f) : Impl(Fn() -> i32)) = …`). No correction.

**Must add.** One test per row above in `tests/fn_mut.test.yo`, each pinning its code; the E0908 row on both `&Impl` and `&Dyn`.

## Q3 — one code, E0913 widened: option A (0.85)

**Verdict.** A. E0913 is the decision-37 mismatch for the one order `Fn` ⇒ `FnMut` ⇒ `FnOnce`; a second code would split one rule over two registry entries. The `dyn.yo:1269` boxing site gets the same code with the widened text.

**Must add.** Registry title becomes "a closure's call trait is weaker than its slot's (it moves a capture out or writes its state)" (en + zh); the summary names all three traits; the constant is renamed `E_CLOSURE_TRAIT_TOO_WEAK` (a tree-wide rename, no alias). Keep the FnOnce example pair. Re-record `tests/cli-cases/explain-list` (line 34 pins the title) and check `an-inner-closure-cannot-move-an-enclosing-fnonce-capture`. The argument-rule message at `helper.yo:1587` and the dyn message say which trait the value has and which the slot requires.

## Q4 — the Q10 exemption's scope: as proposed, with one widening (0.85)

**Verdict.** The predicate exempts a closure whose `FnMut`-ness is INFERRED against an `Fn` slot — a literal at the slot or an unannotated closure value reaching one (both have no trait of their own; the tree carries no named `&mut`-capturing closure, so this costs nothing and closes the only gap). It does not exempt (a) a value explicitly typed `FnMut` (annotation, `Impl(FnMut)` parameter, `Dyn(FnMut)`) reaching an `Fn` slot or `Dyn(Fn)`: E0913, new vocabulary with nothing to stay compatible with; (b) an own-state write under an `Fn` slot: E0917; (c) a `Sync` slot: rejected naming `FnMut` (decision 37's test list; place it beside the Send/Sync verdict at `closure.yo:474`). The predicate must not leak into the reborrow rule (VERDICTS-1 Q10).

**Must add.** One named predicate, listed in `plans/backlog/SEED_VERSION_AUTOMATION.md` for deletion at N3, with this note: the N3 switch-on PR rewrites the three corpus rows that pass a `&mut`-capturing closure to an `Impl(Fn(...))` slot (`closure-push-capture`, `closure-push-capture-then-write`, `closure-param-into-capture`) to `Impl(FnMut(...))`, since their `_each` would otherwise fail with E0913 before the rule under test.

## Q5 — `YO_AUDIT_FNMUT=1`: include (0.9)

**Verdict.** Include, as a `debug_knob` beside `g_audit_mut_bindings` (`src/evaluator/utils.yo:2462`), printing through `global_lend_audit_print` in the proposed format, rejecting nothing. Run it over `yo check ./std` and `./src` and record the counts in the PR body; that number sizes N3's slot rewrite and Q10's switch-on.

## Corpus — one pair in the corpus, the rest in `tests/fn_mut.test.yo` (0.8)

**Verdict.** The corpus is decision 43's origin corpus: its model encodes loans, not call traits, and every row must carry a model encoding. Only `fnmut-two-live-calls` (neg, N1, E0911) is an origin rule, with a positive control `fnmut-sequential-calls` (ACCEPT); encode the call as a `&mut` lend of the closure binding, no call-trait node. `fnmut-call-through-shared-ref` (E0908), `fnmut-at-fn-slot-typed` (E0913), `fnmut-literal-at-fn-slot` (the exemption, ACCEPT) and `fnmut-own-state` are typing rules: `tests/fn_mut.test.yo` only, patterned on `tests/fn_once.test.yo`. VERDICTS-14's "corpus rows" gate for the FnMut half is the existing N1 closure rows plus this pair.

**Docs.** `docs/en-US/DESIGN.md` gains "Call-repeatedly closures: `FnMut`" beside the `FnOnce` section (§3296), mirrored in `docs/zh-CN/`; `plans/VALUES_BY_DEFAULT.md` decision 37 gets an as-built note (Q1's rule, the predicate's name, E0913's widened scope).

## Q4′ — how inferred FnMut is decided: option A, structural (0.85)

**Verdict.** A. A closure whose capture record holds a `&mut` capture-list borrow is `FnMut`, written or not — `type_first_mut_borrow` (`src/types/utils.yo:981`), the predicate decision 38 A/B already uses to make such a closure move-only and lent exclusively. B is rejected: four new write hooks to reproduce Rust's by-use inference, which Rust needs only because it has no explicit capture modes; Yo's `{ z : &mut z }` is the author's declaration, and an unwritten `&mut z` is an over-asked `&z` that the ordinary unused-exclusivity cost already makes visible.

**Consistency with Q1.** Unchanged. Inference decides the trait only where no slot types the closure (`_fn_trait_base_of` is `""`) or where an `Fn` slot would otherwise adopt it. Own state never makes a closure `FnMut` by inference: a by-value entry write is accepted only under a slot already typed `FnMut` (annotation, `Impl(FnMut)`/`&mut Impl(FnMut)` parameter, `Dyn(FnMut)`), and under an `Fn` slot, or with no slot at all (`tick := ({ n : 0 }() => { n = (n + 1); n })`), it stays E0917. So an own-state counter is spelled `(mut(tick) : Impl(FnMut() -> i32)) = …`, as Rust spells `let mut`. Record this in the Q1 test list: the unannotated own-state closure is E0917 naming both the rebind and the `FnMut` annotation.

**Consistency with Q4.** Unchanged, and sharper: "inferred `FnMut` against an `Fn` slot" now means exactly "a `&mut`-holding closure reaching an `Fn` slot", literal or unannotated value, which is the set decision 38 B lends exclusively today. The exemption, the N3 switch-on and `YO_AUDIT_FNMUT` therefore share one predicate, and the knob's count is exact by construction. The `Sync`-slot rejection (Q4 c) and `Dyn(Fn)` boxing use the same helper; nothing in Q4 (a)/(b) changes.

**Must add.** One helper (n1f's `capture_struct_is_fnmut` beside `type_first_mut_borrow`), used by every site above; a test that an unwritten `&mut` capture still makes the closure `FnMut` (rejected at a `Sync` slot, accepted at `Impl(FnMut)`); a one-line as-built note on decision 37 that "writes a `&mut` capture" is read structurally as "holds one".
