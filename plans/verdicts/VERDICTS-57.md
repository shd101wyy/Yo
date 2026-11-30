# VERDICTS-57 — three soundness regressions before the v0.2.77 freeze: `static` gets a wall, O7's impl check is extended to composite results, and making a `&mut` reference VALUE is a write; all three are cut gates, in two lanes

**Binding, 2026-11-11 ~22:15 local (every time below is local).** Read against `origin/develop` `64f33c710` and the tag `v0.2.76`, by `git show`, `git grep`,
`git diff` and `git log -S` only. Nothing built, nothing probed: every "accepts"/"rejects" below is the auditor's, and §6
lists what I inferred from code and did not see run.

## 0. Facts that change the findings as reported

1. **Finding 1's hypothesis is right, and nobody uses `static`.** The three spelling arms (`src/evaluator/types/function.yo`
   1095/1198/1430) return no name, so `static` is `OriginSet(places : [], is_elided : false)`. Every consumer reads names:
   `bind_join` runs its subset check only `if(holder_names.len() > 0)` (`src/evaluator/utils.yo:10207`, again at 10353),
   `fn_result_composite_origin_names` returns `.None` for zero names (`src/types/definitions.yo`), `_rigidify_elided_origins`
   keeps a spelled-empty origin as is, so a `static` parameter has no root in its body. On top, #1885 changed
   `_carries_origin_inner` (`src/types/utils.yo:986`) so a `static` reference carries no origin: `Escapable`, never a holder.
   Users on develop: std 0, src 0, docs 0, tests 1 (`tests/unsized_places.test.yo:91`, a `Type.impls(…, Escapable)` row in a
   pragma'd file). Literals are still the sized value `str` in S1; `Index(Range)` views take their root's origin.
2. **Finding 2's premise is wrong in one half.** O7's impl check exists and is in the seed: `_impl_result_origin_wider`
   (`src/evaluator/values/impl.yo:4229`, called at 4443, E0923). Its first line returns unless BOTH results are references,
   so a by-value result that spells origins (`-> Option(&(Rc(X), self))`) is never compared.
3. **The regressing PR is #1841** (`e70c8a21a`, the P3 squash), not S1d and not P8. `git log -S` puts
   `fn_result_composite_origin_names(&meta_ty)` in `projection_call_root_args` there (the fix for
   `issues/fixed/2026-11-08-a-call-whose-composite-result-spells-its-origin-freezes-the-receiver.md`). The seed's line was
   `res_names := fn_result_origin_names(&meta_ty)`, which is `.None` for a composite result, so it rooted at every reference
   argument. The probe base `cd99fc50c` predates #1890, which rules S1d out independently; P8's evaluator diff there is
   three diagnostic-token hunks.
4. **Finding 3: the `for(&mut xs, …)` lend never reaches `d3_check_pending`.** `impl(&mut(ArrayList(T), p), IntoIterator)`
   declares `into_iter : fn(self : Self)`: a by-value slot of reference type. `require_no_inout_write_through_borrow` records
   a pending entry only for `param_is_ref` slots, and the by-value path (`src/evaluator/calls/helper.yo` ~1903, the T9 lend)
   records the lend's type and performs no access. `mutation_summary.yo` is unchanged since the seed. The mask gap applies
   to the two indirect variants (a callee or method whose body holds the loop).
5. **The plan already states the auditor's rule.** P9's row (`plans/backlog/BORROW_CHECKER_COMPLETENESS.md:135`) says a
   `&mut` argument, receiver included, is activated as a write, "Rust's two-phase, exactly", with no mask. The mask
   condition in `d3_check_pending` is an implementation deviation, not a decision.

## 1. Finding 1 — wall now, the real rule in v0.2.78

**Verdict: cut gate, fixed by a wall.** Candidate (a) is the right end state and is not attempted this cycle. It needs a
check at every flow into a `static` position (argument, field, payload, return, capture, type argument), and origins are
erased from type identity, so no existing choke point sees them. The auditor found seven shapes on the first pass; a
partial (a) ships the same hole.

1. **The wall.** A `static` origin is accepted only where the spelling's file is a std module (`is_std_module_path`) or
   unsafe-capable (`is_implicitly_unsafe_capable_file`). Anywhere else it is E0922: "the `static` origin is not available
   in safe code in v0.2.77 (decision 49; it is unchecked until v0.2.78)". Reason for keeping those files: S2 sweeps std and
   src on this seed and may spell `&(str, static)`; every src file and the one test row are pragma'd.
   - Apply it where the set is BUILT from a spelling (the six callers of the three `_*_names_into`), on "spelled, zero names",
     not on the word. An empty union `&(T, ())` must be E0922 everywhere; `static` inside a union is E0922 too.
   - `static` is reserved in origin position: with a local named `static` in scope it is still the wall.
   - No other change: `is_static_origin`, the `Escapable` derivation and the printer stay.
2. **What stays accepted:** the row at `tests/unsized_places.test.yo:91`; std and pragma'd files, unchecked. That residue is
   an open issue (S2): "a `static` origin in a pragma'd file is an unchecked assertion until v0.2.78", including a pragma'd
   module that exports a `static`-typed alias or signature to a safe importer. std exports none.
3. **Fallback** (decision point Nov 13 18:00): revert #1885's `static` hunks: the three arms, `is_static_origin`, the
   `_carries_origin_inner` hunk, the `types/string.yo` arm and the test row. That is the seed's E0922 for everyone, and it
   moves S2's `static` spellings one release. Never shipped as a known issue.
4. **v0.2.78 (with P12), not now:** `static` is "spelled, zero names" at every E0923 site (the subset check runs against an
   empty holder set); `o ⊆ static` only for `o = static`, checked where an expected type meets a reference value;
   introduction forms are a literal, `&G` of an immutable module-level binding, and a `static`-typed value. First probe:
   whether `Option(&(X, static))` and `Option(&X)` share one memoized instance.

## 2. Finding 2 — extend the existing O7 check; the caller keeps trusting the trait

**Verdict: cut gate, candidate (b) in its small form.** Not (a): re-widening the caller reopens the 2026-11-08 issue and
breaks what #1860 (`find` over a reference `Item`) and G2's cursors stand on. Not (c).

1. **Fix.** `_impl_result_origin_wider` also compares by-value results that carry an origin. For each side: spelled names
   (`fn_result_composite_origin_names`) give the parameters that name them, plus the names no parameter matches (an impl's
   origin parameter, compared by name); an elided composite is O2's union, every reference parameter and every by-value
   parameter whose type carries an origin. Extra on the impl side is E0923 with the existing message, at impl
   registration. This covers the `Dyn` call and the `where(T <: Pk)` form at once.
2. **Expect std fallout and fix it by spelling:** an impl that elides where its trait spells (`-> Option(&(V, self))` with
   a second reference parameter) is now E0923. Spell the impl's result; the seed accepts spelled composite origins. State
   the count in the PR.
3. **Fallback** (Nov 13 18:00): in `projection_call_root_args`, ignore composite spelled names when the receiver is a `Dyn`
   (the seed's rooting for that call only). The generic form then ships as an open S1, since the seed accepts it too.

## 3. Finding 3 — v0.2.77 takes the narrow rule; the general rule is v0.2.78

**Verdict: cut gate. The auditor's rule is correct and is the plan's (§0.5), and it does not land this cycle.** Its reach
cannot be measured without a build: std has 432 `self : &mut Self` slots and src about 1,400 `&mut` slot lines, and every
call of a non-writing one under a live `&` loan becomes E0911, in a tree that must also compile under the seed. It also
does not fix the regression by itself, because the loop's lend is a by-value slot (§0.4).

1. **Rule for v0.2.77: making a `&mut` reference VALUE of a place is a write of that place.** Two consumers:
   - **Caller.** A `&mut place` lend that is not the marker of a `&mut` parameter slot (it goes to a by-value slot of
     reference type as `(&mut xs).into_iter()` does, to a binding, a field or a result), and a bare read of a `&mut`
     reference binding into such a slot (`for(b, …)` over `b : &mut C`), is a Write access on the place. As a call argument
     it is two-phase: reserved where written, activated at the call. Mask-free.
   - **Summary.** `ParamMutationMask` gains one bit list, `lends_mut`, set for a parameter when such a value is made of
     storage rooted in it (an unknown root sets every parameter). Only the local-borrow arm of `d3_check_pending` reads it:
     `param_mutation_mask_hits(…) || lends_mut(i)`. `deep`, `shallow`, `all`, D3 and codegen are untouched, so the emitted
     C is byte-identical; that is a gate.
2. **Reach:** only shapes that are new this cycle (first-class `&mut` values, G2's impls), and the seed already rejected
   every `for(&mut …)` under a live loan. A non-writing `&mut self` call under a live `&` loan stays accepted.
3. **Fallbacks.** Nov 13 20:00, if the precise summary arm is not green: set `lends_mut` for every `&mut` parameter of a
   body that contains a by-value `&mut` lend (a syntactic scan), and take the caller's Write at the lend with no two-phase.
   There is no revert: #1876's `for` lowering is not separable (`src/expr.yo` ±185, later PRs on top). If nothing is READY
   by Nov 14 06:00 it becomes the freeze's first `fix(develop)`, and the release is not dispatched without it (Nov 16 is
   the buffer). It is the plainest loop form; it does not ship as a known issue.
4. **v0.2.78: the general rule (G).** Every `&mut` argument and receiver is a write at activation; an unresolved callee
   (`Dyn`, function pointer) too; the mask feeds D3 and the runtime asserts only. First step is an audit census over src,
   std and tests in print mode (the `_g_audit_inout_borrow` pattern), then the sweep, then the flip. File it now as an open
   S1 with the `handle(&mut b)` program and the two-callees-one-caller pair.

## 4. Lanes, order, deadlines

Two lanes, not one and not three. Findings 1 and 2 are small, declaration-side and in disjoint files; Finding 3 sits in the
code P9's fix is editing.

| Lane | Content | Base | Target READY | Decision point | Latest READY |
| --- | --- | --- | --- | --- | --- |
| A | Finding 1 wall + Finding 2, one PR, two commits, one build | `origin/develop` | Nov 12 18:00 | Nov 13 18:00 → fallbacks §1.3, §2.3 | Nov 14 06:00 |
| B | Finding 3 | the P9-fix branch's head (#1861's lane), a new agent | Nov 13 14:00 | Nov 13 20:00 → §3.3 | Nov 14 06:00 |

- **Order:** A merges the minute it is READY; it shares no file with P9. Then P9's fix (due Nov 13 08:00), then B. B gates on
  its own branch, which contains P9's fix, and rebases only on a textual conflict. If P9's fix turns into a revert of P9, B
  rebases onto develop and its activation is the call token.
- **Slots:** one each, starting now. Neither lane starts a second heavy job; the P9 lane keeps its own.
- **Tier 1, A:** build; `check ./src`, `check ./std`; `tests/unsized_places`, `tests/origins/model_corpus`,
  `tests/origins/reference_read_rule`, `tests/dyn_pointer_kinds`, `tests/borrow_spelling`, the new rows; cli-diff (E0922 and
  E0923 texts); fmt; `check-issue-refs.sh`.
- **Tier 1, B:** build; both checks; `tests/origins/model_corpus`, the borrowed-`for` and collection iteration files that
  #1876 touched, `tests/closure_capture_list`, P9's `two-phase-*` rows, the new rows; the emit-diff; `gates_fast.sh`.
- **The auditor re-runs its whole probe table on the tip after each merge.** A probe that still passes ASan-dirty reopens
  the finding before the freeze, not after.

## 5. Test rows

Negative rows are in safe files; each accepted row runs ASan-clean. Corpus rows go in `tests/origins/corpus.tsv`.

- **Finding 1** (E0922 now; the same rows become E0923 in v0.2.78): `static-variant-payload` (the audit program),
  `static-result-returns-param`, `static-typed-local`, `static-struct-field`, `static-param-given-lend`, `static-alias`,
  `static-rc-payload` (the `Escapable` laundering), `static-type-ctor-arg` (`H(static)`), `static-future-origin`,
  `static-empty-union` (`&(T, ())`), `static-shadowed-by-local`. Positive: the existing `Escapable` row, unchanged.
- **Finding 2:** `o7-composite-impl-wider` (the audit program, E0923 at the impl), `o7-composite-generic-wider` (the
  `where` form, same error), `o7-holder-result-wider` (`-> V(a)`); positive `o7-composite-impl-equal` (then the `Dyn` call
  with the inner-scope `b`, read after), `o7-composite-impl-narrower`, `o7-composite-trait-elided`; std compiling is the
  row for an impl origin parameter.
- **Finding 3** (E0911): `for-mut-live-loan` (ArrayList), `-hashmap`, `-deque`; `into-iter-mut-explicit`;
  `for-mut-in-callee` (`overwrite(&mut xs)`), `for-mut-in-method` (`b.reset_all()`), `for-mut-bare-param` (`for(b, …)` in
  the callee), `for-mut-relend-local` (`ys := &mut b.*`), `handle-mut-escape`. Positive: the loop after the loan's last
  use; P9's `two-phase-named-last-use`; `mut-self-nonwriting-live-loan` (accepted, marked "flips at G").

## 6. Not verified here

- Nothing ran. The wall's completeness rests on the three arms being the only producers of a spelled-empty set. Of the 18
  `t_origin_named(` sites, 6 are the spelling callers (5 in `types/function.yo`, `initialization_assignment.yo:629`), 6 I
  read and each pushes a name first, and 6 are unread (`derive.yo:681`, `calls/function.yo:3903` and `12836`,
  `function_type.yo:1071`, `helper.yo:8051`, `impl.yo:5279`). Lane A reads those.
- A pragma'd module's `static` type reaching a safe importer through the instance memo (§1.4's probe) is unread.
- That the `Dyn` call's callee type is the trait's member type is read from `record_method_callee_type`, not traced.
- Whether `handle-mut-escape` falls out of §3.1's summary arm. If it does not, the row moves to the G issue.
- Three probes for the auditor, on the seed and on the tip, each a new issue if it fails: a `&mut` argument to a `Dyn` or
  function-pointer callee under a live `&` loan (`d3_check_pending_unresolved_callee` judges only borrowed-value entries);
  a named function with a wider composite result at an `Fn(…) -> Option(&(T, a))` slot; an impl whose PARAMETERS share an
  origin the trait keeps apart (O7's other half, which `are_types_compatible` cannot see).
