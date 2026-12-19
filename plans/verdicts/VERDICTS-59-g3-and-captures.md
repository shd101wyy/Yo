# VERDICTS-59 — G3's two leftovers (`StrictBorrow`, HashMap's `walk_*`) and the closure capture's live range

**Binding, 2026-11-13.** Read against `origin/develop` `6c90536aa` (#1924), `origin/vbd/g3` `a4ed5d0f6`,
`origin/gates/g-d-generator` `cb4ad3513` and `origin/gates/g-c-rustc-diff` `237d1e255`; VERDICTS-58 (plan), the
schedule's v0.2.78 row and §5f decisions 31 and 37, `VALUES_BY_DEFAULT.md` decisions 18, 35, 38 and 41,
`BORROW_CHECKER_COMPLETENESS.md` §2 and §7, the audit. Three probes ran on the installed v0.2.77 seed
(`v0273/fable/probe-59/`); nothing was built. §4 lists what is inferred.

| | Verdict |
| --- | --- |
| Q1 | **Delete `Pragma.StrictBorrow` in G3**, with its test file and its cli-case. No new meaning. |
| Q2 | **Not acceptable. Delete `walk_*` from std entirely and rewrite the 8 sites** over a `keys_cloned()` snapshot. `walk_ref` is a memory-safety hole in safe code today. |
| Q3 | **A gap, not a design position.** The decided rule is last use. Record it now as a `parity` divergence and issue C14; close it post-VBD as P4's first PR (v0.2.80, the `modes` owner). Not in v0.2.78 or v0.2.79. |

## 1. Q1 — `pragma(Pragma.StrictBorrow)`

1. **Delete the pragma in G3; it gets no new meaning.**
   *Why: this was decided on 2026-10-10 and never executed. Decision 41 says "`pragma(Pragma.StrictBorrow)` is
   deleted", and §3.10 says "strict is the default and the only mode". The pragma is also already inert, before G3
   touches anything: its only reader is `strict_borrow_violations`, called only from `evaluate_borrow_check`, and
   `__yo_borrow_check` is emitted only by the old prelude `for` macro (`std/prelude.yo` 11403 and 11464). The
   parse-time desugar has lowered every borrowed `for` to `into_iter` since #1876 and never emits it. What the test
   file still rejects is rejected by E0911 and the move checker in every file, as its own header says. A pragma
   that selects nothing is scaffolding, and a "new meaning" would be a second mode, which decision 41 rules out.*

2. **What G3 deletes for it.**
   - `std/prelude.yo`: the `StrictBorrow` variant and its doc comment. It is the last variant, so no other
     variant's ordinal moves under the seed.
   - `src/evaluator/builtins/pragma.yo`: the `"StrictBorrow"` arm.
   - `src/evaluator/effects/mutation_summary.yo`: `strict_borrow_violations`, `_MsP.strict_walk`,
     `_msp_strict_hint`, the export entry, and each `_msp_*` helper whose last caller was the strict walk
     (`_msp_var_is_borrowed` at least; grep each one).
   - `src/evaluator/exprs/runtime.yo`: `evaluate_borrow_check` and `_reject_borrowed_for_over_mut_global`, whose
     only caller it is. The dispatch arm in `exprs/_expr.yo`, `BF_YO_BORROW_CHECK` in `src/expr.yo`, and the
     pass-through in `src/codegen/exprs/generation.yo` (line 932) go with them.
   - Comments naming the pragma: `src/module_manager.yo` 785 and 1205, `tests/internal/module_invalidation.test.yo`
     214, `.github/instructions/debugging.instructions.md` 227 and `yo-syntax.instructions.md` 629.
   - `tests/for_macro_borrow_strict.test.yo` and `tests/cli-cases/check-strict-borrow-loop-calls-a-read-only-method/`.

3. **What G3 keeps.** `function_param_mutation_mask`, `ParamMutationMask` and the `param_mutation_mask_*` readers
   stay: D3 (`assignment.yo`) and codegen's entry asserts read them, and VERDICTS-42 gives the borrow-mask readers
   to the parser PR in v0.2.79.
   *Why: §5f decision 37's "G3 stays as written: `__borrow_guard`/`__yo_borrow_check` only" is about this line.*

4. **Coverage that must not be lost.**
   - The test's one positive body (a read-only method through a second collection, a nested borrowed loop) moves
     into `tests/for_macro_borrow.test.yo` if no test there nests two borrowed loops. Its three
     `comptime_expect_error` rows carry no code and are dropped.
   - The cli-case guarded "`check` keeps another module's bodies visible". Its twin
     `check-send-closure-calls-an-imported-function` and `check_watch.test.yo`'s D1 test keep guarding that.
   - `tests/global_lend.test.yo` joins G3's Tier 1. It holds the E0916 rows for `for(&G, …)` and `for(&mut G, …)`
     over a `mut` global, which `_reject_borrowed_for_over_mut_global` used to raise; they must stay red through
     the `into_iter` call rule.
   - No README stage is needed: no local example checkout names the pragma (grep of `markdown-yo`,
     `hello-world-yo`, `3d_tetris`, `flappy-bird`, `angry-birds`). After G3 the spelling is an ordinary
     unknown-member error.

## 2. Q2 — HashMap's `walk_*` and the eight codegen walks

5. **`walk_start` / `walk_valid` / `walk_ref` / `walk_next` do not survive G3 in any form. Commit `cf36ad343` is
   reverted, and `_walk_from` goes too if G3 leaves it without a caller.**
   *Why, in order of weight. (a) `walk_ref` is unsound in safe code. The cursor is a plain `usize` and the only
   check is `cur < capacity`, so `m.walk_ref(&i)` on an unoccupied bucket returns a `&MapEntry(K, V)` over
   uninitialized memory. Probe `q2.yo` (a `HashMap(String, String)` with one entry, `walk_ref` over buckets 0–7,
   `.key.clone()`) passes `yo check` on v0.2.77 and dies under ASan with a SEGV. That is an A43-class hole, a
   public std member that breaks memory safety without `unsafe`, and it is inside claim (S) by VERDICTS-58
   decision 4. It is reachable today through the exported trait; G3's deletion is what closes it, and re-adding
   the methods as inherent ones reopens it under a new name. (b) The semantics the methods advertise are not ones
   a compiler should rely on. The branch's own doc comment says a rehash "can reorder what is left to visit", so a
   type registered during a walk is visited only if its bucket lies past the cursor, and a rehash can skip or
   repeat entries. A repeat in `generate_ref_struct_constructor_functions` is a duplicate C definition. The walks
   work today because late registration there is rare, not because the cursor is right. (c) A public std API kept
   for eight compiler call sites is the scaffolding AGENTS.md forbids.*

6. **The eight sites** (`functions/declarations.yo` 314 and 369; `functions/constructors.yo` 180 and 288;
   `types/generation.yo` 1799, 1844, 1928 and 1951) **become snapshot walks:**

   ```yo ignore
   keys := context.types.keys_cloned();
   for(&keys, tid => {
     match(context.get_type_entry(tid), .Some(entry) => { … }, .None => ());
   });
   ```

   - `keys_cloned()` already exists and yields bucket order, the order the cursor walks, so the emitted C is
     byte-identical whenever no key registered during a walk lands past the cursor.
   - A site whose body never takes `&mut context` is a plain `for(&context.types, (tid, entry) => …)` instead, as
     `codegen_c.yo` 69 already is. `_deferred_decl_cnames` (1799) and the collecting pass (1951) look like that;
     the lane confirms each.
   - The comment at each site is rewritten to say what is true: a snapshot, and why a late type needs no visit.
   *Why a snapshot is the exact rule and not a patch: the on-demand hook (`_on_demand_collect_and_declare`)
   declares a late type itself and records it in `on_demand_body_cnames`, which the declaration passes already
   consult in order to skip it. The design already says "a type registered during a pass is the hook's, not the
   pass's". The live cursor contradicted that for whichever late types hashed past it.*

7. **Gate for decision 6: an emit-diff of zero.** Build one binary before the 8-site commit and one after;
   `yo compile --emit-c --skip-c-compiler` on `src/main.yo` and on the test files G3's Tier 1 selects must give
   byte-identical C. Develop's fixpoint covers the rest.
   - A non-zero diff at a site means the live walk was visiting a late type there by bucket luck. That is a bug on
     develop: file it (S2, "emission depends on a late type's bucket position").
   - Only that site then gets the visit-until-no-new-key loop (re-snapshot, process the keys not yet seen, stop
     when a round adds none). Do not build that loop anywhere it is not measured to be needed.
   *Why: four of the eight walks emit `ref(struct)`/`ref(enum)` constructors, which the parser PR rereads or
   deletes in v0.2.79. Fixpoint machinery for them now would be written for one release.*

8. **File the hole.** `issues/fixed/2026-11-13-hashmap-walk-ref-reads-an-unoccupied-bucket-in-safe-code.md`, S1, with
   `probe-59/q2.yo` as the reproducer under `issues/repros/`. It notes that `HashSet`'s walk delegates to the same
   code, and that it shipped in every release that exported `BorrowedWalk`. G3 moves it to `issues/fixed/`. The
   regression test is the reproducer as a rejected program (the method no longer exists). v0.2.78's notes list it
   as fixed.

## 3. Q3 — a closure's capture is held to the binding's scope end

9. **Scope-end holding is a gap. The decided rule is last use, and it stays the rule.**
   *Why: four texts decide it and none makes an exception for closures.*
   - Decision 18: "Live ranges end at the last use, not the scope end (Hylo's rule)".
   - Decision 35: "The borrows follow decisions 18 and 28. A captured place is frozen for the closure's live
     range".
   - Decision 38, transitive freezes: a second-class value built from a borrow keeps its source frozen "until its
     own last use … If `g` captures `f` and `f` captures `&mut z`, then `z` stays frozen until `g`'s last use".
   - `BORROW_CHECKER_COMPLETENESS.md` §2 and R-CLOSURE-LIT: a literal's captures are "loans held by the closure
     value", and a loan's range is the last use, extended to the scope-end drop only when the holder's type
     reaches a user `Drop`.

   *The as-built behaviour is a leftover mechanism, not a choice. Capture-list closures are tracked in their own
   side table (`g_capture_freezes`, `check_capture_freeze_access` in `src/evaluator/utils.yo`), whose liveness
   test is "the holder is still in the environment and unconsumed", which is scope end. Every other holder is in
   `g_local_borrows` with a range from `local_borrow_range_of`. Probe `q3.yo` (a `{ &mut n }` closure called
   twice, then `println(&n)`) is E0910 on v0.2.77; `q3b.yo`, the same shape with `r := &mut n`, is accepted. Two
   holders of one `&mut n` with different ranges is an inconsistency inside Yo, before rustc is consulted. It is
   sound (an over-freeze), which is why G-D classes it as precision and not as a finding.*

10. **It is not closed in v0.2.78 or v0.2.79. It is P4's first PR ("P4-0"), post-VBD lane A, v0.2.80, owned by
    the `modes` lane's owner of the capture region of `utils.yo`.**
    *Why not now: VERDICTS-58 decision 9's reason applies exactly. The over-freeze currently shields positions
    that cluster 2 has not closed: A6's bodyless half (a `&mut` argument to a local closure is never a write),
    A46 and A47 (an `Fn` body writing a by-value capture), and gen-known's `args:*/closure/*` rows. Ending the
    range at the last use while "a use of the closure" is still under-counted turns shielded positions into
    use-after-free. v0.2.79's evaluator is reserved for the retype (decision 28). Why P4-0: P4 already deletes
    the second-class caste and makes a closure "an origin-carrying value whose origin is R-CLOSURE-LIT". The part
    of that which needs no N2d is this one: register a bound closure's captures as loans in the ordinary loan
    table and delete the side table. Patching `g_capture_freezes` with its own last-use computation now would be
    written to be deleted one release later.*

11. **P4-0's content, fixed now so nobody redesigns it.**
    - A capture-list closure bound to a name registers each `&`/`&mut` capture through `local_borrow_register`,
      with `local_borrow_range_of(…, to_scope_end : type_reaches_user_drop(capture record))`. This is O-4's rule
      for any holder; there is no closure-specific liveness rule.
    - `_CaptureFreeze`, `g_capture_freezes` and `check_capture_freeze_access` are deleted. Their E0910 becomes the
      loan table's conflict, and its text names the closure's last use instead of its scope end.
    - **Preconditions:** clusters 2 and 7 are closed by rule, not by a Nov 20 wall (a walled position gets its
      rule first), and the A6 closure rows are gone from `tests/origins/gen-known.tsv`.
    - **Rows land first, failing.**
      - Positive: `closure-mut-capture-released-at-last-use` (`q3.yo`) and the `&` twin (a write to the root after
        the closure's last call).
      - Must stay rejected, under G-B with ASan:
        - the root used between two calls of the closure;
        - the root used while a copy `g := f` of a `&`-capture closure is live;
        - the root used while a closure capturing `f` is live;
        - the root used while a result of `f()` that carries the capture's origin is live (R-CLOSURE-CALL);
        - the closure called in a loop body with the root accessed later in the same body (the back edge);
        - a capture record that reaches a user `Drop` reading the root (scope end);
        - the root used while a borrowing future made from the closure is live.
    - G-D gains the capture-list-entry and by-value-capture value positions (its header lists both as "not
      generated yet") before P4-0 merges, and one clean run after it.

12. **Recorded now, in the gates and docs lanes, with no `src/` change.**
    - **Issue:** `issues/fixed/2026-11-13-a-closures-capture-borrow-lasts-to-the-bindings-scope-end-not-its-last-use.md`.
      **S2**: a valid program is wrongly rejected, bounded by the workaround E0910 already prints (put the closure
      and its calls in a block; probe `q3c.yo` passes). Reproducer `q3.yo`. Audit row **C14**, a post-VBD known
      issue under VERDICTS-58 decision 5. v0.2.78's notes list the path.
    - **G-C:** a twin `corpus-closure-mut-capture-last-use` and a `DIVERGENCES.tsv` row of kind **`parity`**,
      never `design`: `REJECT / ACCEPT / parity / held to the binding's scope end by the capture side table;
      P4-0`. By VERDICTS-58 decision 2 this row is one of those that must be gone before the Rust-parity claim.
    - **G-D:** the class stays `precision`. The summary tags signatures of this pattern "known: C14", so that an
      over-freeze nobody has explained stands out in `precision.tsv`.
    - **Plans:** `BORROW_CHECKER_COMPLETENESS.md` §7's P4 row gains the P4-0 sentence and §9 its placement.
      `REFERENCES_AND_ORIGINS.md`'s closures paragraph gains "as built until P4-0: a bound capture-list closure
      holds its captures to the binding's scope end". `POST_VBD_PLAN.md` lane A lists P4-0 ahead of N2c.
    - **E0910's message and help are not touched now.** They describe what the compiler does and give the repair
      that works; P4-0 rewrites them.

## 4. Not verified here

- Nothing was built. Q1's "already inert" rests on grep: the only `__yo_borrow_check` emitters are the two prelude
  macro sites, and `src/expr.yo`'s desugar builds no such call. I did not run a program showing the pragma
  changes no verdict.
- Decision 2's helper list is from grep of `mutation_summary.yo`; the exact set of orphaned `_msp_*` helpers is
  for the lane to settle.
- Decision 4: that `tests/for_macro_borrow.test.yo` lacks a nested-loop positive, and that the E0916 rows of
  `global_lend.test.yo` pass on `vbd/g3` after `_reject_borrowed_for_over_mut_global` is deleted. They pass on
  develop only if the `into_iter` path raises them, which I infer from develop being green after #1876.
- Decision 5's hole was reproduced against v0.2.77's bundled std through the trait method, not on the `vbd/g3`
  branch's inherent method. The body is the same text.
- Decision 6: that the snapshot is emit-identical. That is decision 7's gate, not a measurement. Which of the
  eight bodies need `&mut context` was read for 1799 and 1951 only, and whether a borrowed `for` over
  `context.types` passes the checker while the body writes `context.emitter` was not tried.
- Decision 10's shielding claim (that the scope-end hold masks A6-bodyless, A46 and A47 positions) is reasoned
  from the issue titles and the gen-known rows, not probed. If `modes` shows that none of them depends on the
  hold, P4-0 may move up to the first post-cut PR of v0.2.79's `fixfwd` lane, but not into v0.2.78.
- Decision 11's registration recipe assumes `local_borrow_register` accepts a closure binding as holder the way
  it accepts a reference binding. The by-value clause of R-CLOSURE-LIT (anonymous_function.yo 1174) suggests the
  path exists for by-value captures; the `&`/`&mut` entries were not traced.
