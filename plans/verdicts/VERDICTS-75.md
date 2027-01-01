# VERDICTS-75 — the implicit dereference and borrow behaviours after VERDICTS-73: reference transparency, receiver auto-borrow and twin selection all KEEP; two uniformity riders fix the kept rules' consistency (GLM-5.3 consultation, 2026-11-21: four lenses + synthesis)
Status: the verdict as delivered; row (b) records the maintainer's decision of 2026-11-21.

Fact base: the four lenses (`v75-lens-1…4.md`), VERDICTS-73/-74, HANDOVER 2026-11-21 §0/§2/§4.6, the three maintainer notes, the read-only tree `Yo-wt/v0280-deref-base` (develop `bb237b871`) and `~/Workspace/Yo/issues` (plus that tree's newer `issues/`). Code facts re-verified: `_strip_explicit_ref_receiver` (`src/evaluator/calls/function.yo:1308`), `_r_probe_rank`/`_r_probe_candidates`/`value_receiver` filter (1378/1464/1777), `g_reference_deref_sites` (`utils.yo:289`), the E0926 help text (`utils.yo:6973`: "write \`r.*\`; \`r.field\`, \`r.method()\` and \`r(i)\` read through it"), `local_borrow_mark_receiver`/`take_receiver` (`utils.yo:6650/6662`), `promote_index_places_for_write` (`index-trait.yo:2197`), the operator-operand marker skip (`helper.yo`, `call_is_operator`, decision 34). Censuses: `CENSUS-75.md` exists as a FIRST VERSION — the method column is final, every instrumented count is PENDING; `CENSUS.md` does not exist. The counts below are grep proxies, re-run by the synthesis on `bb237b871` where lenses disagreed.

## 1. Comparison table — every implicit behaviour any lens found

| Row | Behaviour | Lens 1 (design) | Lens 2 (implementation) | Lens 3 (origins) | Lens 4 (model writer) | VERDICT |
| --- | --- | --- | --- | --- | --- | --- |
| a | `.`/`.m()`/`(i)` read through `&`/`&mut` | KEEP 0.85 | KEEP 0.8 | KEEP 0.9 | KEEP + uniformity rider 0.75 | KEEP + rider (0.85) |
| a′ | whole-value read of a reference in value position | (spelled: E0926) | d6-adjacent KEEP | KEEP 0.85 (e8: value reads through) | — (its three issue docs) | KEEP spelled rule for bindings; value side = OPEN QUESTION 1 |
| b | receiver auto-borrow (decision 33) | REMOVE (v0.2.81) 0.7 | REMOVE (v0.2.81, behind census) 0.7 | SPLIT: keep `&`, remove `&mut` 0.7/0.65 | WRITE THE EXCLUSIVE RECEIVER + delete `&&U` step 0.6 | **KEEP (maintainer, 2026-11-21)** + riders |
| c | `deref`/`deref_mut`, `index`/`index_mut` by use | KEEP 0.95 | KEEP 0.9 | KEEP 0.85 | KEEP + marker-driven promotion 0.7 | KEEP unchanged (0.9) |
| d | `&mut`→`&mut` (and `&`→`&`) pass-through of a reference binding at a borrow slot | KEEP 0.75 | d6 KEEP 0.85 | REMOVE (spell `&mut m.*`) 0.65 | e KEEP 0.7 | KEEP (0.8) |
| e | operator operands auto-lend (`a == b`) | KEEP 0.95 (decision 34) | d1 KEEP 0.75 | KEEP (`&` only) | — | KEEP (0.9) |
| f | `for` over an rvalue hides its `src := …` local | KEEP 0.9 | — | — | — | KEEP (0.85) |
| g | implicit `Copy` at by-value slots | out of scope | — | KEEP (decision 36) 0.8 | — | out of scope (no action) |
| h | unsizing/`&&`-collapse/widening coercions | h: already explicit | d5: `&str` alias rides PR B | none exists 0.95 | f: `String == "lit"` REMOVE with PR B | nothing to do (0.95) |
| i | index desugar's implicit `&(v)` + `.*` | — | d2 KEEP (part of a/c) | — | — | KEEP (part of a+c) |
| j | `match` scrutinee matches through `&` | — | d3 KEEP 0.8 | — | — | KEEP (part of a) |
| k | implicit closure captures | — | — | — | g: flagged, out of scope | out of scope; census counts it |
| l | literal→int at slots | — | d4 KEEP 0.7 | — | — | out of scope (conversion) |
| m | borrowing future carries callee loans past return (A2/38 B) | — | — | KEEP model; fix diagnostic order 0.8 | — | KEEP model; S3 TO FILE |

## 2. Disagreements resolved by evidence

1. **`self.` site counts (lens 1: 4,922; lens 2: 812 src/1,227 std; census: 882/3,238).** Re-counted on `bb237b871`: lines containing `self.` — src 882, std 3,238 (the census proxies are exact); occurrences — 838 + 3,561 = 4,399. Lens 1's 4,922 is not reproducible on this tree; lens 2's std figure is understated. Methods declaring `self : &Self`/`&mut Self`: 191 src / 705 std.
2. **"The explicit receiver spelling exists" (lens 1: 297 src/281 tests; lens 4 probed rc 0).** Confirmed: `_strip_explicit_ref_receiver` rewrites `.(&x, m)` to `.(x, m)` under the same node id; explicit `\((&x).m(\)` sites on this tree: 311 src / 10 std / 236 tests. Lens 2's "identical C by construction" follows from the shared node id; it is inference, not a measured emit-diff.
3. **Does E0926 fire at operator operands? (lens 1's rule text says operands spell `.*`; lens 3's e8 shows a call-result operand reading through.)** Both hold, for different operand forms: a reference BINDING in value position is E0926 (`utils.yo:6973`); a reference VALUE (call result, field, temporary) reads through implicitly where no impl over the reference exists (e8), and where one exists the selection varies by form — that is exactly the subject of the three open docs (§4 rows 8–9). The rule's domain is binding-shaped today; that is the inconsistency, not a lens error.
4. **Row (d): lens 3's REMOVE vs lens 1/2's KEEP.** Lens 3's removal was an appendix of its (b)-split ("REMOVE with §3"); the maintainer's decision keeps (b) whole, and `self.helper()` inside a `&mut Self` body — which every lens kept bare, lens 3 included — IS row (d). Removing the argument-side pass-through while keeping receiver auto-borrow would reject the same lend in one spelling and mint it silently in the other. KEEP is the coherent residue of the decision; Rust's reborrow rule is the same.
5. **Lens 4's (c) rider (promotion driven by a written `&mut` marker on element receivers) cannot be adopted as stated:** it presupposes `(&mut keys(i)).clone()` markers, i.e. (b)'s removal. With (b) KEEP, the element-method-receiver promotion stays a use-based rule and its recorded bugs stay filings (§4 rows 13–14).

## 3. The verdict

### Row (b) — receiver auto-borrow: **KEEP, by the maintainer's decision of 2026-11-21** (binding; not re-argued, not split)

The maintainer: "I thought we want to keep the shared & and &mut receiver auto-borrow?" — both `&` and `&mut` receivers, as decision 33 and VERDICTS-73 kept them. The lenses' positions, recorded not reopened: lens 1 REMOVE (receivers join decision 33's argument rule; v0.2.81; 0.7); lens 2 REMOVE in v0.2.81 behind the 11-27 census (0.7); lens 3 SPLIT by mode (keep `&`, spell `&mut`; 0.7/0.65); lens 4 WRITE THE EXCLUSIVE RECEIVER and delete the `&&U` step (0.6).

**Rule text.** *"A method receiver follows its slot's declared mode. `x.m(...)` passes `x` to `self` as the impl declares it: a by-value receiver consumes (or copies, `Copy`), a `&Self` slot lends `x` read-only for the call, a `&mut Self` slot lends it exclusively until the call returns. A receiver that is itself a reference value needs no borrow — the reference is the slot's value. The written form `(&x).m(...)`/`(&mut x).m(...)` means the same call and normalizes to the same node (`_strip_explicit_ref_receiver`). The declared mode is the contract; `yo context <type> <method>` prints it."*

The two-sentence justification against the principle, stated honestly: the missing token would carry the callee's own slot declaration — real information, unlike rows (a) and (c), and the maintainer has chosen to carry it once in the signature rather than at every call, which is the same trade decision 33's exemption has always made. What the design owes in exchange, and what this verdict adopts, is that the compiler-minted loan never disagrees with the declared slot: the two riders below, and a bug filing — never a reopening — for every place the record shows disagreement.

**KNOWN CONSEQUENCES (measured, carried, not argued):**
- **Sites.** Method-form call sites (candidate upper bound): 80,522 src / 9,378 std / 56,900 tests (lens 2's pattern). True lower bound, six known borrowing names (`len|clone|to_string|push|get|is_empty`): 34,554 / 2,305 / 12,360. Mutating families (`push`, `push_str`, `insert`, `next`, …): order 13,000 before subtracting already-exclusive receivers (lens 4). Explicit `(&x).m(` today: 311 src / 236 tests — both spellings coexist.
- **Reconstruction readers the implicit lend forces** (all verified in the tree): `local_borrow_mark_receiver`/`local_borrow_take_receiver` (`utils.yo:6650/6662`), the `mut-recv` kind of `reject_write_through_rc` (`utils.yo:1883`), `probe_ref`/`_receiver_reference_mode` mode reconstruction (`function.yo:1727`, `1777`), and the receiver-exclusivity extension — four-plus readers that must agree on one unwritten loan; the record charges them two fixed S2s and one open S3 (§4 rows 11–12, 16).
- **Uniformity riders that keep the kept rule consistent** (bug fixes inside the rule, not splits):
  - **r1, receiver-form uniformity.** The read-through and R-PROBE's reference step apply to every receiver FORM — a binding, a field, a call result, a temporary — exactly as to a binding. Today a call result typed `&T` is E0610 (`function.yo:1777` `value_receiver` filter), the inconsistency behind open S2 `issues/fixed/2026-11-10-a-method-call-on-a-call-result-typed-as-a-reference-is-e0610.md`.
  - **r2, exact-type-first ranking.** An exact-type slot match outranks every autoref candidate at every probe step, so an autoref step can never shadow an exact-type blanket — open S2 `issues/fixed/2026-11-20-a-reference-to-reference-binding-lends-itself-to-a-blanket-method-whose-slot-is-its-own-type.md` (in the develop-side tree's `issues/`, not yet the main checkout's).
- Lens 3's §6 point survives the decision unchanged: two unnamed rules racing to report one unwritten loan (A4 red on develop) is a diagnostic-order bug to file (§4 row 18), independent of (b).

Checker/origins: nothing changes — the lends are the lends the checker already reconstructs. Sweep: none; no recorder kind.

### Row (a) — `.`/`.m()`/`(i)` through `&`/`&mut`: KEEP, named "reference transparency" (+ rider r1). Confidence 0.85

**Rule text.** *"`.` reaches what the receiver's own type names. `&T` and `&mut T` are transparent for it — they name no members, no impl can give them any — so a field read, a method call and an index call read through any number of them without `.*`, in every receiver form (a binding, a field, a call result, a temporary: rider r1). Every user-defined indirection — a `Deref`/`DerefMut` type, a raw pointer, an owner — requires the written `.*` (E0623). A whole-value read, borrow or write of a reference still spells `.*` (E0926) for a named binding; no coercion turns `&&T` into `&T`."*

```yo ignore
norm :: (fn(p : &Point) -> i32)({ return(p.x); })              // before = after
for(&shapes, s => s.area())                                    // before = after
get :: (fn(r : &ArrayList(i32)) -> i32)({ return(r(0)); })     // before = after
o.unwrap().len()          // before: E0610      after (r1): accepted, reads through
```

Justification (two sentences): the missing `.*` carries zero bits — a reference has no members, so `p.x` has exactly one meaning, and the receiver's reference-ness is already written at its binding or parameter slot. The disease that killed forwarding (a second namespace user types could grow into, eight issue docs) cannot exist here: there is no second namespace, and no mechanism can add one.

Checker/origins: unchanged (a read through a reference is an access to the referent; no loan). Sweep: none — `tests/deref-explicit.test.yo` gains positive transparency rows (`p.x`, `p.m()`, `p(i)`, `p.x = v` through `&` and `&mut`, no stars) so F1's sweep cannot over-insert stars at reference sites.

### Row (a′) — whole-value read of a reference in value position: KEEP the spelled rule for bindings; the value side is OPEN QUESTION 1. Confidence 0.7

Bindings keep E0926 (`g.* + i32(1)`). A reference VALUE in value position (`g.first() + i32(1)`, e8) reads through implicitly today, and where an impl over the reference exists the selection varies by operand form (§2.3). The verdict adopts no change here — it needs the maintainer (it would make accepted programs errors) — and the three open docs carry the inconsistency. Checker/sweep: unchanged today.

### Row (c) — `deref`/`deref_mut`, `index`/`index_mut` by use: KEEP, unchanged. Confidence 0.9

**Rule text.** *"`x.*` and `x(i)` in a read position dispatch `deref`/`index`. The mut twin is selected exactly when the written syntax sends a write or an exclusive lend through the place — an assignment target, a `&mut` argument or receiver, `addr_of` — and by nothing else; the twins share one `Target`/`Output`, and a type with only the read twin is read-only (E0908's present texts)."*

```yo ignore
t := a.*             // deref — read;      before = after
a.* = v              // deref_mut — the = is written;  before = after
xs(i).push(v)        // index_mut — the &mut receiver the slot declares;  before = after
```

Justification: the mut twin is a function of written tokens one position away (`=`, `&mut`, `addr_of`), so a second operator (`.*! = v` or a forced `xs.index_mut(i).* = v`) would restate information the site already spells and invite the two tokens to disagree. Every recorded failure near this rule was a codegen double-evaluation or a signature lying about its origin — bug filings, all fixed (§4).

Checker/origins: unchanged (the exclusive lend already exists as such). Sweep: none; add test rows asserting selection follows only written contexts (read `xs(i)`, write `xs(i) = v`, spelled `xs.index_mut(i).* = v`, missing-twin errors).

### Rows d, e, f — KEEP. Confidence 0.8 / 0.9 / 0.85

**(d)** *Rule text: "A reference binding passed to a slot of its own shape passes through bare (`f(r)` at `&T`; `self.helper()`; a `&mut` binding at a `&mut` slot reborrows for the call and is usable after). The spelled twins `&r.*`/`&mut r.*` exist and mean a fresh lend of the referent; at a generic slot the pass-through is a move, exactly as in Rust."* Justification: the two written types — the binding's and the slot's — already fix the loan; a written marker would restate the slot's own type at every pass-through, beginning with every `self.helper()` in the language. Checker/sweep: unchanged. Consequence to carry: the generic-slot move-vs-reborrow distinction is decided by the slot's genericness (lens 1) — a real silent difference; Rust's rule is identical, and any bug it breeds is a filing.
**(e)** *Rule text: "An operator's operands borrow or take values as the operator's rule states once (decision 34): `==`, `<`, `${…}` lend `&`; arithmetic takes values. Operands take no marker."* Justification: the operator token itself fixes the mode for every operand type — a marker would restate the operator table at every comparison. `String == "lit"` is not this rule; it rides PR B (VERDICTS-74).
**(f)** *Rule text: "A `for` over an rvalue source owns it in a hidden local; the head spelling (`for(xs, …)` consumes, `&` walks, `&mut` writes) names the mode."* Justification: the temporary has no name a reader could track elsewhere, and the head spelling already carries the walk's mode; the missing token would name nothing.

### Rows g, h, i, j, k, l, m — no action

(g) implicit `Copy` is decision 36/42's substrate, not a deref/borrow/coercion; (h) no unsizing, `&&`-collapse, `dyn`, widening or Option-wrapping coercion exists (decision 44, E0601; probes e2/e5/e6/e9) — nothing to remove; the `&str`-value-at-`str`-slot alias is PR B behind P12; (i) is the lowering of `x(i)`, part of (a)+(c); (j) is (a) at the scrutinee; (k) implicit closure captures are an ownership implicit — out of this question's scope, flagged for a future consult (the census already counts it); (l) is a conversion; (m) KEEP the A2 model (it is the async semantics), with the diagnostic-order S3 filed (§4 row 18).

## 4. Bugs the lenses found

| # | Bug | Lens ref | Issue doc | State |
| --- | --- | --- | --- | --- |
| 1 | `index_mut` picked by use runs the call twice (use-after-free) | L4 §1 | `issues/fixed/2026-10-17-an-assignment-through-an-index-call-runs-the-call-twice.md` | fixed (S1) |
| 2 | read dispatch, write promotion and twin recorder each re-evaluate the one source call | L4 §1 | `issues/fixed/2026-10-17-an-index-call-that-moves-a-named-local-calls-an-unemitted-method.md` | fixed (S2) |
| 3 | a `mut` subscript argument writes through a read-only borrow (soundness accept) | L4 §1 | `issues/fixed/2026-10-15-a-mut-subscript-argument-writes-through-a-read-only-borrow.md` | fixed (S2) |
| 4 | a reference-valued receiver (call result typed `&T`) is E0610 | L2 §2, L4 §1 | `issues/fixed/2026-11-10-a-method-call-on-a-call-result-typed-as-a-reference-is-e0610.md` | open (S2) — rider r1's subject |
| 5 | the `&&U` autoref step shadows an exact-type blanket (`rr` lent `&rr` beats slot `&U`) | L4 §1 | `issues/fixed/2026-11-20-a-reference-to-reference-binding-lends-itself-to-a-blanket-method-whose-slot-is-its-own-type.md` | open (S2; in the develop-side tree's issues/, not the main checkout's) — rider r2's subject |
| 6 | R-PROBE runs its reference lookups on every instance call (twice-evaluated trial) | L2 §2 | `issues/fixed/2026-11-10-r-probe-runs-its-reference-lookups-on-every-instance-call.md` | fixed |
| 7 | a reference-value receiver is E0601 once a reference impl exists | L2 §2 | `issues/fixed/2026-11-10-a-reference-value-receiver-is-e0601-once-the-program-has-a-reference-impl.md` | fixed |
| 8 | `rhs.*.n` with `rhs : &&Bar` ICEs as an operator operand, accepted elsewhere | L4 §1 | `issues/fixed/2026-11-14-a-deref-of-a-reference-to-a-reference-operator-operand-is-an-internal-error.md` | open (S2) — row a′ |
| 9 | an operator operand that is a reference field/temporary does not select the reference's impl | L4 §1 | `issues/2026-11-13-an-operator-operand-that-is-a-reference-field-or-a-reference-temporary-does-not-select-an-impl-over-the-reference.md` (+ sibling `…-an-operator-impl-over-a-reference-with-by-value-operands…`) | open (S3 ×2) — row a′ |
| 10 | `str`'s clone picks the referent's impl through the fat receiver; invalid C (×2 docs) | L4 §1 | `issues/fixed/2026-11-17-str-clone-derefs-its-fat-reference-receiver-and-emits-invalid-c.md`, `issues/fixed/2026-11-17-str-clone-returns-the-unsized-str-and-emits-invalid-c.md` | fixed (S1, S2) |
| 11 | false E0910 on an `FnOnce` receiver (receiver-exclusivity reconstruction) | L3 §3, L4 §1 | `issues/fixed/2026-10-24-calling-an-fnonce-closure-is-a-false-e0910-after-the-receiver-exclusivity-extension.md` | fixed (S2) |
| 12 | the same call re-registers its receiver lend in method-call form but not fn-value form | L3 §3 | `issues/fixed/2026-10-25-a-returned-method-call-in-batch-form-misses-the-callee-lend.md` | open (S3) |
| 13 | read-only std getters declared `&mut Self` (mode invisible at every caller) | L4 §1 | `issues/fixed/2026-10-17-std-time-read-only-methods-take-self-mut.md` | fixed (S2) |
| 14 | `keys(i).clone()` promoted the container's read subscript to `index_mut`; derived clones emitted invalid C | L4 §1 | `issues/fixed/clone-and-to-string-take-their-receiver-mutably.md`, `issues/fixed/hash-debug-format-to-json-and-source-take-their-receiver-mutably.md` | fixed (S2) |
| 15 | a projection through a `&mut` receiver leaves its borrow flag set | L4 §1 | `issues/fixed/2026-10-18-a-projection-forwarded-through-a-ref-receiver-leaves-its-borrow-flag-set.md` | fixed (S2) |
| 16 | a generic impl's read-only receiver gap reported at the `Dyn`, not the impl | L4 §1 | `issues/a-generic-impl-that-writes-a-read-only-receiver-is-reported-at-the-dyn-not-the-impl.md` | open (S3) |
| 17 | blanket-over-`&T` / reference-type-impl resolution family | L2 §2 | `issues/2026-11-13-a-blanket-hash-impl-over-a-reference-rebinds-…md`, `issues/2026-11-13-a-blanket-tostring-impl-over-a-reference-answers-an-rc-receiver-…md`, `issues/fixed/2026-11-05-an-impl-over-a-reference-type-registers-nothing.md` | open (S2 ×2), fixed |
| 18 | the general call-argument loan rule reports before decision 38 B on the same unwritten `&mut` loan — `tests/async/combinators.test.yo` A4 red on develop (suspects #2020/#2028) | L3 §6 | none found | **TO FILE** (S3): repro — run the A4 row on the develop tip; the 38-B diagnostic must win (VALUES_BY_DEFAULT.md:1654 already states the order) |

A kept rule's bugs are filings, never a reopening: rows 4–5 are exactly that — fixes inside the kept (b).

## 5. Delivery

**Nothing changes in the language rules: no removal, no new syntax, no new error code, no recorder rewrite kind.** F1/F2 keep their scope and their 12-08 wall; P12 keeps its 12-04 wall; the recorder stays extensible but takes nothing from this verdict; no risk to the 12-11/12-19 cut from this document. What the verdict does add:

1. **Two compiler bug-fix riders** (r1 E0610 receiver-form uniformity, S2; r2 exact-type-first probe ranking, S2). Both edit R-PROBE's own functions — the same file family F2 touches (`calls/function.yo`), so both ride the Deref lane if it has room before 12-08, else they are v0.2.81 fix-forwards with their docs open. Gates: the deref/borrow test files, `check ./src`, `check ./std`, fixpoint; no sweep (r1 only accepts more; r2 changes resolution only where the S2 doc's shadowing occurs).
2. **Test rows riding F2's `tests/deref-explicit.test.yo`**: the (a) transparency rows and the (c) written-context selection rows of §3 (they pin the kept rules against F1's sweep).
3. **Docs**: DESIGN.md's rewritten dereference section names the three kept rules once — reference transparency, receiver auto-borrow, twin selection by written context — in both languages, current-language wording only (rides the F2 docs branch, `v0280/deref-explicit-docs`).
4. **One S3 filing** (row 18) and, for the coordinator: backfill `issues/2026-11-20-a-reference-to-reference-binding…` into the main checkout when it next syncs.

## 6. Open questions for the maintainer (each with a default)

1. **Value-position reads of reference VALUES (row a′).** Bindings spell `.*` (E0926); call results/fields/temporaries read through implicitly, and impl-over-reference selection varies by form (rows 8–9). Default recommendation: make value position uniformly explicit — extend E0926 to reference values (`g.first().* + i32(1)`), deleting the e8 read-through; small, census-countable, and the direction the three open docs already point. Needs the maintainer because it turns accepted programs into errors.
2. **The `&&U` autoref step (row 5).** Default: fix the ranking (r2, exact-type first) and keep the step. Lens 4 would delete the step outright; that is a resolution change inside the kept (b) and is not proposed here — if the maintainer wants the step gone, it is a one-question follow-up, not this verdict.
3. **Rider scheduling.** Default: r1/r2 ride the Deref lane inside the 12-08 window; if F2's lane is tight, they open v0.2.81 as fix-forwards. The coordinator decides by lane capacity.

## 7. Adoption (coordinator, 2026-11-21, under the maintainer's standing delegation; row (b) is the maintainer's own decision)

- **ADOPTED as written**: rows a–m. No rule changes; F1/F2 keep VERDICTS-73's scope and their 12-08 wall; P12 keeps 12-04.
- **Riders r1 and r2** (the two open S2s inside the kept receiver rule): a SEPARATE fix lane on develop
  (`briefs/fix-receiver-riders.md`), merged before F2's final regeneration, not folded into the Deref lane (it is
  the critical path). Each rider moves its issue doc to `issues/fixed/` with a failing-then-passing test.
- **Test rows (§5.2) and the DESIGN.md text (§5.3) ride the Deref F2 lane** (told to it).
- **§5.4**: the S3 of row 18 is the develop-red combinators A4 bug; the fix-combinators lane files it.
- **Open question 1** (E0926 extended to reference VALUES in value position): ADOPTED in principle — it is the
  explicitness principle applied uniformly — and SCHEDULED FOR v0.2.81, after VERDICTS-73's recorder exists
  (the sweep needs a new rewrite kind). The maintainer may pull it into v0.2.80.
- **Open question 2**: rank-fix (r2), the step stays.
- **Row (k)**, implicit closure captures: a future consult.

## 8. Open question 1 decided by the maintainer (2026-11-21): "Yes let's do what you suggested."

**Decision:** match Rust's RULE — nothing is read through a reference implicitly in value position — and NOT Rust's
arithmetic impls for references. The prelude gains no `&i32 + i32`-style impl.

**Rule text.** *"A reference in value position spells its read, whatever the expression's form. Where a value of a
non-reference type is expected (a by-value operand, a `T` parameter, an assignment to a `T` place, a `T` return) and
the expression has type `&T` or `&mut T`, the program is E0926 — for a binding and for any other reference-valued
expression alike (a call result, a field, a temporary, an index result). Where a reference type is expected (a
`&T` parameter, a `&Self` or `&mut Self` receiver, an operand the operator lends), the reference passes through
unchanged."*

```yo
Cell1 :: struct(n : i32);
impl(Cell1, get : (fn(self : &Self) -> &i32)(&self.n));
value :: (fn(c : &Cell1) -> i32)(c.get().* + i32(1)); // the read is spelled; today `c.get() + i32(1)` is accepted
```

**Release.** The coordinator has the reference-value sites counted (instrumented census tree, then the Deref F1
recorder's rewrite kind "insert `.*` after a reference-valued expression in value position"). If every site is
mechanical, the rule and its sweep ride v0.2.80 after F1/F2; otherwise v0.2.81. The rule is its own PR, never
inside F2. The three open documents of row a′ (§4 rows 8–9) are re-judged against this rule.

> **§8 addendum (2026-11-21 23:00, measured).** CENSUS-75-V (census-tree3 on develop ed7ef09d5, hooks
> probe-validated, positions deduplicated): **src + std hold 0 genuine un-spelled reference-value reads** — the
> 109 raw rows are member-chains the rule keeps (~44), arguments whose parameter takes the reference (~54),
> already-spelled `.*` (the prelude's Eq/Ord bodies), 1 prelude-internal site, and 3 undecided
> `unsize(&mut …)` sites (std/crypto/random.yo:178,271 + 1). Coordinator ruling under §8's own rule text: an
> `unsize(&mut r)` argument is a reference passed where a reference is expected — pass-through, keeping-today;
> the implementing PR re-judges those 3 sites under the final rule. tests/ holds 791 raw rows (fixtures). So the
> rule's sweep is tests-only, and **the rule rides v0.2.80** as its own PR after F1/F2 (the adoption's
> "mechanical" condition is met).
