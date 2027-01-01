# The borrow checker's completeness: one enforcement point, five gates, Rust parity

**Status: PARTLY BUILT, the rest in the theme "Rust-parity borrows" of [`SERIES_0_3`](SERIES_0_3.md): O-1 … O-5 and P3 landed, O-6's audit half: G-E runs in CI at 0 (2026-11-09; VERDICTS-30, VERDICTS-31; §11), and P4-0 landed (2026-12-18; VERDICTS-59 decision 11): a bound capture-list closure's captures are ordinary loans with a last-use range, the capture-freeze side table is deleted; P4-1 landed (2026-12-20; VERDICTS-93 §4.2–4.3): a closure fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot and E0909 stays only where the slot carries `Escapable` or `Send`; the rest of P4 follows.** The design of references and origins is
`plans/backlog/REFERENCES_AND_ORIGINS.md` (O1–O10). This file states how the compiler enforces it in ONE place, what
"complete, without holes" means, the gates that prove it, and the items that bring origins to Rust's expressiveness.
Nothing here changes what the design accepts; it changes where the compiler decides.

**Re-planned 2026-11-13 (VERDICTS-58; schedule §5g):** "VBD complete" is two claims, (L) the language migration and (S) soundness on what the checker accepts; "Rust-parity expressiveness" is a third claim, made when `DIVERGENCES.tsv` has no row of kind "rejected pending a parity item". P4, P5, P6 and P7 leave the campaign (today the theme "Rust-parity borrows" of [`SERIES_0_3`](SERIES_0_3.md) §6); P1 moves behind cluster 4 of the audit's §9 (the flow join); G-D moves from v0.2.79 to now; G-E gains a third check. §6 and §9 below carry each change.

**New accepted surface waits (2026-12-22, VERDICTS-130):** nothing widens what origins accept until step B3 of
VERDICTS-130 runs: a loan-facts pass, nightly beside the checker, as its second opinion. P1b-2, P4 to P7, the rest of P2,
the rest of N2 (`REFERENCES_AND_ORIGINS.md`) and Origin projection (GitHub #2404) wait for it. The pass's design (its
facts, the lowering of each node kind, the solver's rules, its two ledgers) is
[`LOAN_FACTS_PASS.md`](LOAN_FACTS_PASS.md), step B0; when the pass decides (B4), §3's five functions stay as the
rules and run on its facts.

Maintainer goals (2026-11-07): "I want Yo's origin model to have the same expressiveness as Rust and I want Yo's
borrow checker to be 'complete' without holes."

**Approved 2026-11-07 by the maintainer** ("for design questions let's do what Fable recommends"): P3's
"no deref coercion" and P6, scoped threads (§7), with the rest. Every item below is binding.

## 1. Why

The advisor's audit (VERDICTS-30, 2026-11-06) found no unsound program the DESIGN accepts, and eight S1 holes in the
BUILT checker on develop: safe programs that `yo check` accepts and that are heap-use-after-free under ASan (seven
confirmed; six also accepted by the v0.2.75 seed, one newly reachable through N1e-2b's read rule). Every one is a
value whose origin set the checker never computed, a lend whose unification it never applied, or a liveness it never
extended. The compiler attaches origins to BINDINGS by syntactic case (a lend, a constructor of lends, a holder copy,
`r := call()`); the design puts them on TYPES. `REFERENCES_AND_ORIGINS.md` §4 ("every lowering is an escape route")
predicted the class. The issues are filed under `issues/2026-11-07-*` (§10).

## 2. The invariants

- A **place** is a path: a local, a parameter, a module-level binding, or one of those followed by field steps, a `.*` through a reference or `Box`, an `Rc`/`Arc` deref, or an index/range projection. Two places overlap iff one is a prefix of the other (decision 18, 28); below an `Rc`/`Arc` deref the cell is the unit; index places on one root overlap conservatively.
- An **origin** is a set of entries `(place, mode)`, mode ∈ {`&`, `&mut`} (VERDICTS-18 §B: the mode comes from the reference that put the place in). An abstract origin parameter `p` is an opaque entry substituted at application (O3 step 1). The empty origin ∅ (`static`) is the set with no entries. The representation on develop (`OriginSet(places : SharedList(String))`) gains the mode per entry and ground place PATHS (today's `LocalBorrowPlace` text) beside parameter names.
- A **loan** is `(holder, origin, live range)`: a binding, a hidden statement temporary, or an argument slot of a call in evaluation (its range is from the argument's evaluation to the call's return) holds an origin for a live range (decision 18's last-use range, extended to the scope-end drop when the holder's type reaches a user `Drop`, O3; a loop keeps it live for the whole loop).
- **I0 (well-formedness).** No binding's origin contains its own place; no type names its own fields (O1).
- **I1 (validity).** At every program point, for every live loan and every entry `(q, m)` in its origin, the owner of `q` is alive, `q` has not been moved, and `q` has not been written or dropped since the loan began unless through a `&mut` reference whose origin contains `q`.
- **I2 (exclusivity).** For every live loan with an entry `(q, &mut)`, no other live loan has an entry overlapping `q`, and every access to a place overlapping `q` during the live range goes through a reference whose origin derives from that loan (a reborrow). For `(q, &)`: no live `&mut` entry overlaps `q`, and no write, move or drop of a place overlapping `q` occurs.
- "**`&` means unchanged**" (`plans/archive/VALUES_BY_DEFAULT.md` §3.10) is the corollary of I2 for `&` entries, and is what the verifier's alias reasoning consumes.

## 3. The architecture: one origin per expression, five functions

**The record.** `ExprInfo.origin : Option(TypeValue)` — an `OriginSet` with `(place, mode)` entries — is filled for every expression whose type carries an origin (`type_carries_origin`), by the evaluator, bottom-up, at the one place each node is typed. `.None` on such an expression is a compiler error (E13xx "origin not computed"), never a silent empty set: that is the totality check of §6 G-E.

**The computation `origin_of(e)`** (the design's rules restated per node; every rule is already in O1–O10, decisions 18/24/25/26/28/35/37/38):

| Rule | Node | `origin_of` |
| --- | --- | --- |
| R-LEND | `&place`, `&mut place` | `{(place, mode)}`; a temporary operand is a hidden statement local (R-TEMP). The root of a place is found through `.*` on an owning handle (`Box`, `Rc`, `Arc`): `&b.*.x` is rooted at `b`; a temporary operand reached through such a `.*` or through an inner projection call (`mkv(mkx().get())`) is a hidden statement local |
| R-READ | a reference binding read as a reference value (R1's positions) | the binding's slot origin (its elided origin is the binding's own place for a lend `r := &x`: `{(x, &)}` — VERDICTS-23's `reference_binding_read_type`) |
| R-DEREF | `r.*` as a place | the place `r.*`; `&r.*` is a reborrow: `origin_of(r)` ∪ `{(r, &)}` when `r` is reached through a `&` path and holds `&mut` (O3 reborrow), else `origin_of(r)`; ∪ `{(r, mode)}` when `r` is a local `&mut` binding (the reborrow holds `r`) |
| R-FIELD | `e.f` where `f`'s type carries an origin | the composite's entries restricted to the field's origin parameters, substituted (N1e-2a) |
| R-COMP | a constructor, tuple, array, enum payload, record literal | the union of the components' origins |
| R-ARM | `match`, `cond`, a block tail, `return(e)` targets of one function | the union over the arms (decision 38 A "borrow sets join"); the arm bindings of a borrowed scrutinee carry the scrutinee's origin (decision 26) |
| R-CALL | a call `f(args)` or method call | the callee's declared result origin (spelled, or O2's elided union of the reference-holding parameters) with each parameter name substituted by `origin_of(arg)` — O3 step 1. A projection is this rule with the result origin naming the lent parameter. An argument the result reaches only through an origin its value carries (a holder passed by value, an impl's origin parameter its type carries) contributes what it HOLDS, never its own place: a place rooted at a parameter holds the caller's references, so `item := self._inner.next()` in a generic body freezes no part of `self` (`issues/fixed/2026-11-12-a-call-result-in-an-origin-erased-specialization-borrows-the-receiver.md`) |
| R-CLOSURE-LIT | a closure literal | the union of its captures' origins (a `&`/`&mut` capture is R-LEND of the captured place; a by-value capture of an origin-carrying value is its origin; a by-value entry whose type holds a reference has its origins fixed at the literal from its initializer, and a body write to the entry is a store through `&mut self`) |
| R-CLOSURE-CALL | `c(args)` | R-CALL over the closure's signature: `Fn` lends `c` `&`, `FnMut` lends `c` `&mut`, `FnOnce` moves `c`; the result origin's elided default is the union of `c`'s own entry and the parameters' per-call origins — so a `&mut` capture returned is `&mut(T, c)` and two live results of one `FnMut` are the ordinary E0911 on `c` (decision 37) |
| R-ASYNC | an `io.async` literal | the union of its captures' origins (N3-1's stamp); `io.await(f)` is a consuming call of `f` |
| R-CTL | a `ctl` operation call | R-CALL over the operation's signature; a handler's `return(e)` is checked as the operation's result (O7); a handler body names no runtime local of the installer (`REFERENCES_AND_ORIGINS.md` O7) |
| R-GLOBAL | a lend of an unmarked module-level binding | ∅ (decision 47; `static`); of a `mut(G)` binding: `{(G, mode)}` with decision 18 rule 3 at the access (rule 3 applies to `mut(G)` bindings only). A lend of a `::` constant that has no runtime storage is rejected in every position, a constructor field and a call argument included, or the constant is materialized as a static |
| R-COPY | a `Copy` read or a move of an origin-carrying value | the same origin (route 3) |
| R-NONE | an expression whose type carries no origin | no set (not `.None` — the type says so) |

**The five functions** (the only entry points; everything else in `local_borrow_*` becomes an implementation detail of these or is deleted):

1. `origin_of(e)` above.
2. `bind(holder, origin, range)` — registers one loan per entry. Called at `:=`, at `=` (the holder's set becomes the join over reaching definitions, including the loop back edge), at a destructuring, at a `match`/`for` arm binding, at a parameter binding of a closure/async body (rigid entries), at a hidden statement temporary (R-TEMP).
3. `access(place, kind)` — `kind` ∈ {read, write, move, drop, lend-`&`, lend-`&mut`}; checks every live loan's entries against `place` by overlap and mode, E0911 (by a binding) or E0910 (by a call's argument set, decision 28). Called from every place read, write, move, drop, lend, receiver and argument evaluation — one call site per node kind, listed in §5.
4. `lend_through(param_slot, arg)` — at a call: substitutes the callee's origin parameters from the arguments; an origin reached through a `&mut` pointee, a `RefCell` payload or a `&mut` capture unifies EXACTLY (O3-3); a flow-inferred set on the caller's side is an inference variable solved by the unification, and the solved set is written back to the holder after the call, a spelled holder's too (§7 "flow inference at a `&mut` lend"); a spelled set that fails the subset check is E0923 at the argument. This is the one place O3 steps 1 and 3 are applied; it covers free functions, methods, closure calls, `Dyn` dispatch, `ctl` operations and `io.async` captures alike because they all go through R-CALL.
5. `return_check(origin)` — at `return(e)` and the body tail: every entry names an origin parameter or a reference-typed parameter's place (O3 return rule; E0912 for a local, E0923 for a parameter the spelled result does not name); inside a closure/async literal the parameters' per-call origins and the body's locals are rejected, the captures' origins are accepted (they outlive the value).

**Liveness** is decision 18's, computed once per holder from `bind`'s range; a holder whose type reaches a user `Drop` (transitively through fields, payloads, elements and cells — `REFERENCES_AND_ORIGINS.md` O3, "Drops that use no root") is live to its scope-end drop.

**What this deletes:** `origin_carrying_value_roots` and the T9 lend records (`calls/helper.yo:994–1085`, `utils.yo:8468–8694`), `local_borrow_may_bind_projection_stmt`'s look-ahead (gone in v0.2.92: a range is read from the binding's block, `g_lb_blocks`), the closure half of `g_capture_borrows` and `type_carries_origin`'s registry walk, `note_second_class_binding`/`reject_second_class_return`/`second_class_slot` (the second-class caste becomes `return_check` + `Escapable`), the three binding flags (`is_ref`, `is_imm_borrow`, `is_borrow_match_binding` — the slot type says it), `g_reference_reads` (the read rule's verdict is the ExprInfo type), `g_local_borrow_step_pins` (decision 25's pins become entries with an `Rc`-deref flag). `src/types/flowability.yo` (1,476 lines, the pre-origin `_reject_if_container_reachable` machinery) is reduced to the `Rc`-path marks of decision 28.

## 4. The soundness argument over the architecture

By induction over program points, assuming I0–I2 hold before each node:

By induction over program points, assuming I0–I2 hold before each node:

- **Creation (R-LEND, R-GLOBAL):** a new loan's entries name a place that exists at the lend and is checked by `access(place, lend-mode)` against every live loan — I2 holds for the new loan at creation; I1 holds because the place is alive now and every later write/move/drop/`&mut`-lend of it calls `access`, which sees this loan while it is live.
- **Propagation (R-COMP, R-ARM, R-FIELD, R-COPY, R-DEREF):** an origin is never smaller than its sources' union, so a value's loans cover every loan of every value it was built from; a reborrow through a `&` path adds the path's holder (the holder stays frozen). Over-approximation preserves I1/I2 (an extra entry only rejects more).
- **Calls (R-CALL, `lend_through`):** the callee's body was checked once per type instantiation with its origin parameters rigid (O1), so its result's entries are a subset of what its signature names; substitution maps those to the caller's argument origins, which are live loans by the argument `access` checks (decision 28's call-scoped lends). Exact unification through a `&mut` pointee means a callee cannot store a wider origin than the caller's holder declares (O3-3; this is H1/H4's rule); a lent holder's set, flow-inferred or spelled, is widened by the solved value, so a later access to the widened places is checked (§7's rule).
- **Binding (`bind`):** a holder's loans are the join over reaching definitions (loops to a fixpoint); its live range ends at the last use, or at the drop for a `Drop`-reaching type — so a root's scope-end drop before that drop is an `access(root, drop)` conflict (H6's rule).
- **Return (`return_check`):** a result names only places the caller owns (parameters' lent places, origin parameters), so the caller's loans, created by R-CALL, name places alive in the caller's frame (route 1).
- **Closures/async/handlers:** a literal's parameters are rigid per-call origins and its captures are loans held by the closure value (R-CLOSURE-LIT); a store from a parameter into a capture or another parameter fails `lend_through`'s exact unification (H2's rule); a call of the value is a method call with the receiver lent in the trait's mode (decision 37), so results that derive from `&mut` captures carry the receiver's entry (I2 by the ordinary E0911 on the closure binding).
- **Cells and sharing (O9):** an entry through an `Rc` deref names the handle's place; the handle is frozen, so the count never reaches zero while the loan lives; `RefCell` payload borrows go through guards whose place is the entry. **No-origin positions (O4/O10):** `Escapable` is structural; a value with entries never crosses them.
- **Completeness** (the new claim): because every node of an origin-carrying type has a set (G-E), every loan is in the table (`bind` is the only registrar), and every access of the kinds in I1/I2 calls `access` (§5's table is the exhaustive list, enforced by G-E's grep gate), there is no program point where a loan exists that the checker does not know, or an access the checker does not see. The eight holes of VERDICTS-30 were each a value whose set was not computed (H3, H5, H7, H8, L1), a lend whose unification was not applied (H1, H4, H2), or a liveness not extended (H6): each is a missing call to one of the five functions, which is what the totality audit catches.

## 5. Every lowering's obligation

*Until v0.2.99.* The table is the sinks of the tree checker, and the script that held it, `scripts/check-origin-sinks.sh`
(G-E below), went with that checker in v0.2.100: a new form is lowered to YIR, and a body with a form that has no lowering
is an internal compiler error ([`LOAN_FACTS_PASS`](LOAN_FACTS_PASS.md) §8.5).

| Lowering / node | Must call | Row(s) that pin it |
| --- | --- | --- |
| identifier read of a reference binding | `origin_of` = R-READ; `access(place, read)` on the referent when read through | `reference_read_rule.test.yo`; `copy-shared-holder` |
| `&place` / `&mut place` operand, incl. a call argument, a scrutinee, a capture entry, a constructor field, an arm tail, a tuple/array component | R-LEND + `access(place, lend-mode)` | `call-arg-overlap`, `cond-arm-composite` (new), `tuple-of-lends` (new) |
| `:=`, `=`, destructuring, `(x : T) = e` | `bind` with `origin_of(rhs)`; `=` joins | `match-arm-composite`, `flow-slot-lent-mut`, `loop-join-push`, `drop-holder-before-root` (new) |
| place write `p = v`, `p.* = v`, `p.f = v`, `xs(i) = v` | `access(p, write)`; the target holder's set grows by `origin_of(v)` (flow) or checks subset (spelled) | `place-write-join`, `store-same-origin`, `store-widen-mut-pointee` |
| call, method call, operator pair, `Dyn` dispatch, `ctl` operation, closure call, `io.await`, defaulted-parameter calls, string-interpolation `to_string` calls | `access` per argument (decision 28), `lend_through` per parameter, R-CALL for the result; the receiver counts as an argument | `get2-mut-twice`, `dyn-call-*`, `fnmut-two-live-calls`, `effect-resume-*`, `store-widen-named-holder` (new) |
| `match`/`cond`/block/`return` | R-ARM; arm bindings of a borrowed scrutinee `bind` with the scrutinee's entries; a consuming scrutinee moves (`access(move)`) | `match-arm-binding-origin`, `match-arm-composite` (new), `match-value-arm-composite` (new) |
| the borrowed `for` (desugar; later `impl(&C, IntoIterator)`) | the hidden cursor `bind` with `{(xs, mode)}` for the whole loop; the element binding `bind` with the cursor's origin (R-CALL over `next`) | `for-element-stored` (new), the `for_macro_borrow*` tests |
| closure literal | R-CLOSURE-LIT; parameters `bind` rigid; `return_check` on the body with captures allowed | `closure-returns-capture`, `closure-returns-param`, `closure-param-through-param` (new), `closure-param-into-capture-inline` (new) |
| `io.async` body and the state machine | R-ASYNC; same as a closure; the future's binding `bind` freezes its captures (N3-1); slots at a cold start keep the loans | the four `async-*` rows, `async-body-local-into-capture` (new) |
| effect handler | the handler body is a function (no runtime captures); `return(e)` goes through `return_check` against the operation's result origin; `unwind` runs the drops of the discarded frames (an `access(drop)` on each, which cannot conflict: no loan in those frames survives) | `effect-resume-local/-capture/-param` |
| macro expansion (`ExprInfo.macro_expansion`) | the expansion is checked as written in the caller's coordinates (`local_borrow_enter_macro_site`); every rule above applies to the expanded tree | `macro-ret-local` |
| generic instantiation | the body is checked once per TYPE instantiation with origin parameters rigid; `lend_through` at each call substitutes | `generic-*-rc`, `generic-rigid-origin` (new: a body valid only under its first caller's substitution) |
| projection bodies (`-> &T`) | `return_check` with the yielded place's root; decision 24's base freeze is R-CALL at the caller | `ret-param-place`, `projection-in-payload` (new) |
| drops: scope end, reassignment, `drop(x)`, a consumed argument, an `unwind` path, a task abort | `access(place, drop)` | `drop-root-while-borrowed`, `drop-order-*`, `rc-handle-dropped` |
| temporaries | R-TEMP: a hidden statement local; `bind`'s range is the statement (or the block under `REFERENCES_AND_ORIGINS.md` §7's extension rule) | `holder-from-temporary` (new), `p58b`'s projection form |
| `addr_of`, raw pointers, `unsafe` | out of the model: `addr_of(p)` is `access(p, lend-&)` for the statement and nothing after (the known S3 stays unsafe-only) | `issues/2026-10-25-a-local-borrow-laundered-into-addr-of…` |

## 6. "Done": the five gates

Adopt all five. "Done" for a release means G-A, G-B and G-E green on the tip, G-C with an empty unexplained-divergence list, and G-D having run at least one nightly without a new counterexample.

- **G-A — the corpus `target` set as a Tier-1 gate.** `PHASES="N1 N2 N3" YO=<tree binary> bash scripts/origins-corpus.sh target` (about 5 min, one core) is Tier 1 for any PR touching `src/evaluator/utils.yo`, `calls/function.yo`, `calls/helper.yo`, `memory_safety.yo`, `exprs/match.yo`, `exprs/begin.yo`, `values/anonymous_function.yo`, `codegen/exprs/async.yo` or `expr.yo`'s desugars. In CI it is a job `origins-corpus` in `test.yml` (one runner, the tree binary from the build job), in `merge-gate`'s `needs:`. The manifest gains the ~14 new rows of §7 and §10 and the `today` column is re-recorded once (VERDICTS-30 §2.2 item 8).
- **G-B — `tests/origins/unsound/`, the ASan must-reject directory.** Every S1 hole's program (the `h*` and `p59`/`p60` probes with heap payloads) lives there with a header `// expect: E09xx`. The runner (`scripts/origins-unsound.sh`): `yo check` must FAIL with the expected code; if it passes, the program is compiled with `--sanitize address --allocator system` and run — a UAF/ICE is reported beside the missing rejection, so a regression is never silent. Positive controls (the same shapes with the write after the last use) are compiled and run under ASan too. CI: inside the `origins-corpus` job (about 3 min more). Tier 1 for the same files as G-A.
- **G-C — the rustc differential corpus.** Each corpus row gains a `.rs` twin in `tests/origins/rust/` where the models coincide (holders, lends, calls, arms, closures, drops; NOT `Rc` handle origins, effects, async, `mut(G)` lends, `.*`-only reads). `scripts/origins-diff-rustc.sh` runs `rustc --edition 2021 --emit=metadata` on each twin and compares accept/reject with the Yo verdict; `tests/origins/rust/DIVERGENCES.tsv` lists every row where the verdicts differ with its reason (an over-freeze Yo accepts as a design position, a shape Yo rejects pending a parity item, Polonius cases Rust rejects). An unexplained divergence fails the job. Rust is the oracle only where the design says the models coincide — the file states that. CI: a job `origins-rustc-diff` on the Linux runner with rustc pinned (the version in `rust-toolchain`-style pin, `1.97`), weekly on `develop` plus on any PR that edits `tests/origins/`. Not Tier 1.
- **G-D — a generator of borrow programs.** An enumerative generator (`scripts/origins-gen.py`, Python, ~400 lines) over a grammar of: 2–3 roots (`i32`, `String`, `Rc(X)`), holders (`Option(&T)`, a 1-field `H(p)`, a 2-field `S(p)`, `Box`), creation sites (lend, constructor, arm, call result, closure call, `for` element, projection), sinks (`:=`, `=`, place write, `&mut`-lend to a `store`/`put`, capture store), an invalidating event (write, reassign, drop, scope end, growth, `Rc` reassign), and a read-after. It emits the Yo program AND its rustc twin from one template; for each: Yo's verdict, rustc's verdict, and when Yo accepts, an ASan run. **Axes added 2026-11-12 (audit §6):** beyond roots × holders × creation sites × sinks, the ARGUMENT position of each value (by-name lend, bare named reference, holder, nested call result, inline constructor) beside a `&mut` or moved argument; the CALLEE form (direct, method, UFCS, function value, function-pointer parameter, `Impl(Fn)`, `Dyn(Fn)`, `Dyn(Trait)`, generic bound, effect operation); the VALUE position (block tail, `cond` arm, `match` arm, guard, loop condition, argument, capture-list entry, by-value capture); and the JOIN (every-arm assignment, loop back edge, early exit). The audit's probe programs (about 1,600 files with their verdicts) are the seed corpus. **Placement (VERDICTS-58 decision 15):** G-D moves from v0.2.79 to now, in the `gates` lane (`scripts/` and `tests/origins/` only, no `src/` file), and G-C follows it in the same lane; found in the last week its findings guarantee a slip, found now they feed the cluster lanes. A disagreement or a UAF is minimized by dropping template dimensions and written to `tests/origins/gen-findings/` as a candidate corpus row. Budget: 10 minutes nightly (a few hundred programs), `YO_GEN_SEED` for reproduction. CI: a scheduled workflow `origins-generator.yml` on `develop`, nightly, with the findings directory as an artifact and an issue opened by the workflow on a new finding. Not Tier 1; the finding becomes a corpus row (G-A/G-B) by a PR.
- **G-E — the totality and sink audit.** Three mechanical checks, the first two Tier 1 for the files of G-A and both in the `origins-corpus` job: (1) `YO_AUDIT_ORIGIN_TOTALITY=1 yo check` over `./src`, `./std`, `tests/origins/corpus` and the language tests that name a reference (the `ref_*`, `local_borrows`, `impl_ref`, `origin_*`, `for_macro_borrow*`, `async_await` files): the evaluator aborts on any node whose type carries an origin and whose `ExprInfo.origin` is `.None`, and on any `bind`/`access` reached with a `.None` set; the count must be 0. (2) `scripts/check-origin-sinks.sh`: a grep gate that the only callers of `local_borrow_register` are `bind`, the only callers of the conflict check are `access`, and that every node-kind file in §5's table calls `access`/`bind`/`lend_through` at least once (a table in the script, one line per lowering). Adding a lowering means adding its line.
  (3) **"Empty is not a default"** (added 2026-11-12, VERDICTS-58 decision 16): an origin-carrying value whose computed origin is empty, and whose emptiness is not justified by a rule (a module-level lend, a literal, a `static`-typed slot), is E0923 at the sink. Check (1) counts only values whose origin was never computed, so a value whose rule computed ∅ by mistake (the audit's A12, A14, A21 and A22) passes it with a count of 0; this check is the generic wall for audit clusters 3 and 7 (`OWNERSHIP_BORROWING_ORIGINS_AUDIT.md` §9), which cannot then slip silently. Inferred from the audit's text: the `arms` lane confirms against A12 that these shapes reach the sink with a computed-empty origin (and not `.None`), and that a justified ∅ can be told from a defaulted one where the set is built, before building it; if it cannot, the wall is per position, as decision 33's interim wall was. The totality check must also cover block, arm and `cond` VALUES, capture-list entries and argument slots, the positions where the audit found origins missing.
  *As built for (3) (`arms` lane, 2026-11-13, `fix/c3-value-origins`):* the premise held for A12, A14 and A22 (`roots=[]` at `bind`, totality count 0: a computed-EMPTY origin, not `.None`) and failed for A21, whose roots are right (`[v]`) and whose hole is the arm binding's missing scope end (fixed as the arm-end drop's access). A justified ∅ can be told from a defaulted one where the set is built only for the defect that produced A12/A22, an origin computed OUTSIDE the scope of a name it reads: a runtime name that does not resolve in the environment `origin_of` runs in. That is the check as built: `origin_of` pushes an `ORIGIN_LOST_ROOT` entry there (`src/evaluator/utils.yo`), every sink that keeps the value rejects it with E0923, and `YO_AUDIT_ORIGIN_TOTALITY` prints it as `lost` (0 over `./src`, `./std` and the audit's test files once R-ARM computes block and arm values in scope). A rule that drops a root while every name resolves (A14's temporary cursor) is not distinguishable from a justified ∅ without per-rule justification, so for those positions the wall stays per position (the `calls` lane's A14).
  *As built (O-6, 2026-11-09):* `origin_of` is computed on demand and memoized in `ExprInfo.origin`, not filled at every node, so the audit sits at the SINKS: `:=`, a destructuring, `=`, a typed declaration, a place write, `return` and a body's result, a borrowed `match`'s bindings, and a call argument that a `&mut` holder parameter may store. An origin-carrying value stored there without its origin computed prints a `sink` line; an `origin_of` recursion that reaches an untyped node prints `untyped`, and one cut at its depth bound prints `depth`. A position whose type SPELLS its origin is its own record (O3 step 1 reads the type), so the typed-declaration, match-binding and call-argument sinks audit elided positions only. The script's registrar list is `bind` plus the three binding forms that still register their own entry (`y := &x` with decision 25's pins, a projection's binding, a borrowed `match` arm's place); folding them into `bind` is the deletion half of O-6. CI: the `origins-corpus` job runs the grep gate, the corpus `today` set, G-B and the totality count.

How a hole found later is handled: it is a G-B program first (failing), then a corpus row, then the fix; never a fix without the row. This is the "corpus before rules" discipline of N0 applied to every bug.

## 7. Rust-parity expressiveness

For each shape: the exact Yo design (all binding; the two positions marked "approved 2026-11-07" were put to the maintainer and adopted as recommended), dependencies, tests, seed gate. The architecture of §1 is "A" below.

| # | Shape | Yo design | Depends on | Tests | Seed gate |
| --- | --- | --- | --- | --- | --- |
| P1 | **re-point to any place** (`r = &y` for an unrelated `y`) | Decision 25 is widened: `r = &place` re-points a `mut(r)` reference binding to ANY place of the binding's pointee type; `r`'s loan set becomes the join over reaching definitions (R-ARM/`bind` on `=`), so after `{ y := …; r = &y; }` the use of `r` conflicts at `y`'s drop (E0911). Decision 25's "reached from `cur`" is gone: any re-point that steps into an `Rc` cell, related or not, takes the step pin (the new target's cell is pinned while the old one is released) — the restriction was for the pins, not for soundness. A reference on the right is P1b-1; a place behind an index, a `.*` or a call is P1b-2. A re-point while a borrow derived from `r`'s current target lives stays E0911 (decision 38 A). | A (join on `=`) | `repoint-unrelated-then-use` (neg, E0911 at the inner drop), `repoint-unrelated-control` (pos), `repoint-through-rc` (pos, pins) | no |
| P1b-1 | **a reference on the right of `=`** (`r = f(..)`, `r = cond(c => &a, true => &b)`, `r = t`) | R-ASSIGN (VERDICTS-117): the left side's type is the expectation; a reference-typed place takes a reference expression by R-TAIL's leaf rule and the store is a re-point; a write through is `r.* = v` only; E0926 kind 1 is for a value right side. Loans are `bind` on `=`; the verdict equals `t := e; r = t;`. P1b-1a: projection-call and chain leaves (v0.2.89). P1b-1b: any other expression of reference type, a binding that holds a reference value (`r = t`), a generic result, a reference field's read (`r = h.r`; `a := h.r` copies the `&T`) (landed, v0.2.90) | P1, R-TAIL | `repoint-call-result` (pos, run), `-root-written` (neg E0911), `-inner-local` (neg E0911), `-loop-local` (neg E0911), `-mut-moved` (pos; neg E0911 and E0901), `-temporary-root` (neg E0911), `repoint-chain` (pos), `repoint-value-rhs` (neg E0926); P1b-1b: `repoint-value-pos`, `-mut-pos`, `-loop-pos`, `repoint-field-read-pos` (pos), `repoint-value-inner-local`, `-root-written`, `-loop-local`, `repoint-field-read-inner-local` (neg E0911), `repoint-value-mut-moved` (neg E0901); each also in the two-statement spelling, as a differential pair (G-B: `tests/origins/unsound/p1b-repoint-*`) | no |
| P1b-2 | a re-point to a place behind an index, a `.*` or a call; `m = advance(m)` for `&mut` | not designed. Its start is the fused spelling: P1b-1a rejects `m = advance(m)` with decision 38 A's E0911 by an explicit check of the hidden result (`reject_repoint_to_derived_result`), for parity with `t := advance(m); m = t;` | the element-place rules of local borrows | `repoint-call-mut-self-derived` (rustc accepts it; a `parity` row of `DIVERGENCES.tsv` since 2026-12-22) | — |
| P2 | **`&x` as an expression** (arm tail, tuple/array component, block tail, `:=` initializer of a composite, argument of a non-reference generic slot) | `&place`/`&mut place` is an expression of type `&(T, place)` wherever a value may stand; R-LEND gives its origin; the "not an expression of its own" rejection is deleted. A `&temporary` operand is a hidden statement local (R-TEMP) and, in a `:=` initializer's extending positions (the initializer itself, a constructor field, a tuple/array component, an arm tail of the initializer), a hidden BLOCK local — Rust's temporary lifetime extension, §7's position adopted. Elsewhere it dies with the statement, and a loan that outlives it is E0912-class naming the temporary (the existing projection message, `p58b`) — in the RETURN form; the `:=` form is E0911 (VERDICTS-41 Q1 item 3). **R-TAIL** (VERDICTS-41 Q1, landed with P2's first PR): an unannotated `:=` whose initializer is a block, `cond` or `match` binds the reference when EVERY result-chain leaf is a reference (`&place`, a projection call of a named function, a reference binding read); the roots are the union over the leaves, the mode `&mut` only when the chain is; a mixed chain is the value; a block-local root is E0911 at the block's end (Rust's E0597). A method-call leaf is not yet classified (`issues/2026-11-10-a-method-call-leaf-of-a-block-tail-is-not-classified-before-evaluation.md`). | A; the statement-end temporary drop (the open S2) lands with or after this | `cond-arm-lend` (pos), `tuple-of-lends` (pos) + the write-after (neg), `lend-of-temporary-extended` (pos: `h := H(x)(r : &make())` reads after the statement), `lend-of-temporary-in-call-result` (neg: `h := mk(&make())`) | no |
| P3 | **`&&T`, `&mut &T`** | (Extended 2026-12-09 to every place of reference type, §11.) `&r` on a reference binding is `&&(T, …)` with origin `{(r, &)}`; `&mut r` on a `mut(r)` binding is `&mut &T` with `{(r, &mut)}`; VERDICTS-13 §11's E0926 kind 2 is deleted (it was a guard for the retype, which landed). Parameters `a : &mut &(T, p)` are accepted (the "arrives with references as binding types" wall is deleted), with `lend_through` unifying `p` exactly through the `&mut` pointee and a flow-inferred `ra` widening (the corpus's `swap-*` rows). **Deliberate difference (approved 2026-11-07):** NO deref coercion. Passing `&r` to a `&T` slot is a type error naming `r`; the reborrow is spelled `&r.*`; R-PROBE's deref steps reach methods through `&&T` as VERDICTS-25 Q2 states. Rust coerces `&&T → &T` at coercion sites; Yo's "nothing coerces" (decision 43) keeps every lend visible, which is the maintainer's explicit-over-cheap preference and costs nothing in expressiveness (one `.*`). | A; N1e-2b (landed) | `swap-inferred-locals`, `swap-declared-union`, `swap-different-origins` (the three existing rows go green), `ref-of-ref-slot-mismatch` (neg, type error naming `r.*`), `ref-of-ref-method` (pos: `(&r).len()`) | no |
| P3b | **references at `&&T` slots** (VERDICTS-49, 2026-11-10) | P3's leftover: a receiver slot `self : &Self` at `Self = &T` is accepted (the declaration wall is deleted); R-PROBE step 1 on a reference binding lends the binding's own storage (the forced self place), on a reference temporary an O-5 hidden local or an error at the call. An infix operator's reference-binding operand selects with its reference type (`ra == rb` is `Eq(&T)`, Rust's `impl PartialEq<&B> for &A`); with no impl selected E0926 stays. | P3, R3 | VERDICTS-25 Q2 §4 (iii); `ra == rb`, `ra == b` E0926 | the receiver acceptance is a v0.2.77 rider (G2 piece 3's seed need) |
| P4 | **first-class closures** (returned, stored, passed by value, `Dyn(Fn, p)`) | Decision 38 A's second-class caste is deleted: a closure is an origin-carrying value whose origin is R-CLOSURE-LIT; it may be returned under `return_check` (captures' origins must name parameters or origin parameters — a closure capturing `&x` of a local cannot be returned, one capturing a `&T` parameter can, as Rust), stored in any composite (N2b), placed in `Box`/`RefCell` (N2d) and `Dyn(Fn(...), p)` with the captures' origins ⊆ `p` (N2d, `Dyn(Fn(...))` = ∅ = `Escapable` payload), captured by another closure, and passed BY VALUE to `Impl(FnOnce(...))`/`Impl(Fn(...))` slots (the by-value `FnOnce` slot VERDICTS-28 deferred with `sink`'s deletion becomes ordinary: the slot takes an origin-carrying value like any `v : T`). Decision 38 B (a value carrying a `&mut` borrow is lent exclusively) is R-CALL's argument rule, unchanged. Returning a `&` capture: allowed, origin = the capture's (Rust: allowed). Returning a `&mut` capture from a `FnMut` body: allowed with origin `{(c, &mut)}` through the receiver (R-CLOSURE-CALL) — Yo is more permissive than Rust here and sound by exclusivity (`REFERENCES_AND_ORIGINS.md` O3-3). The closure half of `g_capture_borrows` and `fn_slot_admits_capture_fnmut` are deleted. **P4-0, the first PR of P4 (post-VBD lane A, v0.2.80; VERDICTS-59 decisions 10–11, audit C14):** a capture-list closure bound to a name registers each `&`/`&mut` capture through `local_borrow_register` with `local_borrow_range_of(…, to_scope_end : type_reaches_user_drop(capture record))` (O-4's rule for any holder), and `_CaptureFreeze`, `g_capture_freezes` and `check_capture_freeze_access` are deleted, so a bound closure's captures end at its last use instead of the binding's scope end; its E0910 becomes the loan table's conflict. Preconditions: clusters 2 and 7 closed by rule and the A6 closure rows gone from `tests/origins/gen-known.tsv`. Rows land first: `closure-mut-capture-last-use` (positive; the G-C twin, a `parity` ledger row until then) and its `&` twin, and G-B negatives under ASan for the root used between two calls, while a copy of a `&`-capture closure is live, while a closure capturing the closure is live, while a result of the call carrying the capture's origin is live, in a loop body with the root accessed later in it, with a capture record reaching a user `Drop`, and while a borrowing future made from the closure is live. G-D gains the capture-list-entry and by-value-capture positions before it merges. **P4-1, the second PR:** the by-value clause alone (a closure fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot; E0909 at a call only where the slot carries `Escapable` or `Send`). It needs no N2d or N2e. Rows: VERDICTS-93 §4.3. | A (O-3); N2d/N2e (cells and `Dyn(Trait, p)`, planned); `sink` deletion (v0.2.77) for the by-value `FnOnce` slot | `closure-returned-over-param` (pos), `closure-returned-over-local` (neg E0912), `closure-in-option` (pos + write-after neg), `closure-in-dyn-with-origin` (pos), `closure-in-dyn-escapable` (neg E0909), `closure-fnonce-by-value` (pos), the existing `closure-*` rows | **yes** for std's use of by-value `FnOnce` slots (G1 rewrote slots to `&mut Impl(FnMut)`; `STD_RUST_ALIGNMENT.md` PR P-5 switches the call-once slots to by-value `Impl(FnOnce)` once a seed carries P4-1 (VERDICTS-93)) |
| P5 | **`Rc<&T>`** (`Rc(&(T, p))`, `Arc(&(T, p))`) | §6's row, as designed: `Rc(T)`/`Arc(T)` propagate `T`'s origins (the cell is `Escapable` iff `T` is; `Send` iff `T` is `Send` and carries no origin — a borrowed payload never crosses a thread except under P6's scope); the `where(T <: Escapable)` on the payload parameter is deleted; `h.*` carries flowability (a read through the handle yields `T`'s origins, O9's handle entry added); `Rc.get_mut`/`make_mut`/`try_unwrap` need nothing new. The collector reason is gone (W6b). | A; N2d (cell payloads carry origins) | `rc-of-ref-holder` flips to positive, `rc-ref-root-written` (neg E0911 through the handle), `rc-ref-send` (neg: `io.spawn` of a task holding `Rc(&T)` — also non-`Send` by `Rc` itself), `arc-ref-scope` (pos under P6) | no (std deletes one `where` line; Gen B trivially) |
| P6 | **scoped threads** (`thread::scope`) — **approved 2026-11-07** (a parallelism-runtime design) | `Thread.scope(generic(R), body : Impl(FnOnce(s : &Scope(env)) -> R)) -> R` with `Scope :: (fn(comptime(env) : Origin) -> comptime(Type))`; `s.spawn(sink(cb) : Impl(FnOnce(io : Io) -> T, SendIn(env)))` accepts a task whose origin entries are ⊆ `env`, where `env` is the union of the places `body` captures — the `&` entries require `T <: Sync` for their pointee, the `&mut` entries `T <: Send` (O4's rule per entry); `scope` joins every spawned thread before it returns (structural: the handles live in the `Scope` value and its `Drop` joins), so every lent place outlives every thread. Rust's `'scope`/`'env` design exactly. `SendIn(env)` is `Send` relaxed to "no origin entry outside `env`" — a structural marker derived like `Escapable`. A panic in a scoped thread ends the process, as in any thread (`ERRORS_AS_VALUES.panic-ends-the-process`, VERDICTS-121); `scope` has no panic rule. | A, P4 (a by-value `FnOnce` task), P5 optional, the `Send`/`Sync`-over-references rows (O4) | `scope-borrow-read` (pos: two threads read a local `ArrayList`), `scope-borrow-mut-disjoint` (pos: `split_at_mut` halves), `scope-borrow-mut-overlap` (neg E0911), `scope-escape` (neg: a handle stored outside the scope — E0909), `scope-rc` (neg: `Rc` is not `Sync`) | **yes** (new std API + marker; Gen A compiler, Gen B std) |
| P7 | **lending iterators through a trait (GAT)** | A trait member may be a comptime function over `Origin`: `LendingIterator :: trait(Item : (fn(comptime(p) : Origin) -> comptime(Type)), next : (fn(generic(p : Origin), self : &mut(Self, p)) -> Option(Self.Item(p))))` — the associated type CONSTRUCTOR of §7, kind `fn(Origin) -> Type`, which Yo's "types are comptime values" already makes expressible once trait members admit that kind. `Iterator` stays non-lending (Rust's split); `impl(&C, IntoIterator)` (G2) is unchanged; a blanket `impl(generic(I), where(I <: Iterator), I, LendingIterator)` is coherent (rule 3) and gives every iterator the lending interface. `Impl(Trait)` results gain an origin argument (`-> Impl(Iterator(Item : &(T, self)))`, the trailing-argument rule of O8) so `impl Iterator<Item = &T> + '_` is spellable. | step 0: [an `Origin` argument to a trait-member type constructor is move-checked as a value](../../issues/2026-12-11-an-origin-argument-to-a-trait-member-type-constructor-is-move-checked-as-a-value.md) (declaring the member and supplying it in an `impl` check today; applying it as `Self.Item(p)` is E0901; its fix merges alone only if `lending-trait-two-items` passes with it, else it is P7's first commit; VERDICTS-108 §5); the trait-member kind extension (evaluator: `Trait` members of kind `fn(Origin) -> Type`; `type_key` ignores origins so no identity change); the associated-type registry's first-match keying: the registry is keyed by (type id, label) with no trait discrimination and takes the FIRST match (`std/prelude.yo`, the `DoubleEndedIterator` and `FromIterator` comments), so the blanket impl's `LendingIterator.Item` would collide with `Iterator.Item` on one type id: discriminate the registry by trait, or name the member differently (`Lend`); A | `lending-trait-windows` (pos: `&mut [T]` windows through the trait), `lending-trait-two-items` (neg E0911: two items of one lending `next` held — the lending reading), `iterator-blanket-lending` (pos), `impl-result-origin` (pos + write-after neg) | **yes** (std adds the trait; Gen B) |
| P8 | **`ctl` operations returning references** | No design change: the corpus's `effect-resume-param` positive control is rejected by a type-checker gap (`*(i32)` vs `i32`, the pre-43 internal result form in `ctl` signatures). Fix: `ctl` signatures take `Reference` result slots like `fn` (N1b's retype applied to `ctl`); `return(e)` in a handler goes through `return_check` against the operation's result origin (R-CTL). O7's "may name the operation's own parameters, never the handler's captures" plus the explicit rule that a handler body names no runtime local (`REFERENCES_AND_ORIGINS.md` O7). | A | `effect-resume-param` goes green; `effect-resume-local`, `effect-resume-capture` stay red; `effect-result-holder` (pos: a handler returning `H(key)(r : key)`) | no |
| P8b | **field-read and projection-call result leaves** (VERDICTS-45) | R-RESULT, by type: the result of a `fn`/closure/`ctl` operation declared `&T`/`&mut T` is a reference slot, and EACH leaf of the result chain (tail, every `return(e)`, block/`cond`/`match` arm tails) must be a reference-typed expression that IS the reference: `&place`, a reference binding read (P8), and, in P8b, a reference-typed field read (`h.r`, origin = the field type's origin within the result's) and a projection call (`r.get()`, roots = its lent arguments). Per leaf, beside P2's R-TAIL (which decides the unannotated `:=` from all leaves). `&x.*`, `&h.r.*`, `&r.get()` stay legal. Deletes the "write `&r.get()`" diagnostic of #1838; `rrb_forward_bare` becomes positive; replaces `_local_borrow_root_error`'s `through_cell` over-rejection by the field-origin rule. | P8 | rows to add with P8b; `ref_return_ban` | no |
| P9 | **two-phase borrows with a named `&`** (`r := &xs; xs.push(i32(r.len()))`) | Decision 28's two-phase rule, stated for loans not only for by-name places: a `&mut` argument (the receiver included) is RESERVED when evaluated and ACTIVATED when the call begins; between the two, reads of the place by name and through live `&` loans are allowed; the loan has ended at the activation only if the later argument's VALUE does not carry the loan's origin. `r := &xs; xs.push(i32(r.len()))` is accepted because `r.len()` is an integer; `f(&mut xs, r)`, `f(&mut xs, first(&xs))` and `f(&mut xs, h)` with `h` holding `&xs(0)` are rejected (E0910 or E0911, by what holds the loan; the as-built codes are in §11), in either argument order. An argument's value is a loan the call holds until it returns (`REFERENCES_AND_ORIGINS.md` O3 step 2). A `&` loan used AFTER the call still conflicts (E0911). *Corrected 2026-11-11 (audit D1); the first text ended every loan whose last use lay inside a later argument.* | A (ranges per use site) | `two-phase-named-last-use` (pos), `two-phase-named-after` (neg E0911), `two-phase-mut-relend` (neg E0910, unchanged), `two-phase-holder-arg`, `two-phase-holder-first-arg`, `two-phase-option-arg`, `two-phase-ref-result-arg` (neg E0911), `two-phase-holder-value-arg` (pos) | no |
| P10 | closures returning references to captured data (`let c = \|\| x;` with `x : &T`) | covered by P4 (R-CLOSURE-LIT/-CALL): allowed with the capture's origin | P4 | `closure-returns-capture` (neg, per-call slot) stays; `closure-returns-capture-own-type` (pos) | no |
| P11 | `impl Trait + 'a` results | covered by P7's `Impl(Trait, p)` trailing origin | P7 | `impl-result-origin` | no |
| P12 | `static S: &str` / references in module-level bindings | `&(T, static)` is `Escapable`, so a module-level binding of a type whose only origin is ∅ is accepted (`S :: "lit"` is `&(str, static)` under decision 49; `R := &G` for an unmarked `G`); any other origin stays E0909 (§7 "Module-level origins": no frame owns the roots). O4's "module-level bindings: no, initially" becomes "only ∅". The module-level origin check (E0909) runs on `:=` and typed bindings alike; a lend of a `::` constant that has no runtime storage is rejected in every position, a constructor field and a call argument included, or the constant is materialized as a static (audit A40). | decision 49 S1 (`static`), R-GLOBAL | `global-static-ref` (pos), `global-refcell-origin` (neg, unchanged) | no (decision 49's gate) |
| P13 | `where T: 'a` bounds | at parity already: a generic `T` carries its origins structurally; `T: 'static` is `Escapable`; a `Dyn(Trait, p)` payload bound is "`T`'s entries ⊆ `p`", which `lend_through` checks at `dyn(...)`; no spelled bound is needed (modern Rust infers `T: 'a` from well-formedness too) | N2d | `dyn-payload-within-origin` (pos), `dyn-payload-outside-origin` (neg E0923) | no |
| P14 | HRTB linking argument to result (`for<'a> Fn(&'a T) -> &'a U`) | at parity by O2: `Impl(Fn(v : &T) -> &T)` elided links the result to `v`'s per-call origin; a spelled `Fn(v : &(T, q)) -> &(U, q)` with `q` declared in the enclosing `generic(...)` is the explicitly quantified form. Nothing to build; a row pins it. | — | `fn-type-linked-result` (pos: `apply(f, &x)` returns a `&(U, x)`), `fn-type-linked-result-escape` (neg) | no |
| P15 | `Vec<&mut T>` from `iter_mut`, `split_at_mut`, `Cow`, `Entry`, guards, parsers returning remainders, `Box<dyn Trait + 'a>` | designed (§3's table) and scheduled (N2c, N2d, G2, decision 49); no new design | N2c/N2d/G2 | the N2c rows | as scheduled |
| P16 | Polonius-only cases (a conditionally returned `&mut` with a fallback write, "problem case #3") | **deliberate difference, no approval needed:** Rust's NLL rejects them and Yo ACCEPTS them, problem case #3 itself included. An origin is a set of places, and a loan constrains an access only while a live holder can reach it, so a loan one path returns or drops does not hold on another path, and a copy `q := p` takes the loans `p` has at that point. Yo is short of NLL elsewhere: liveness is an interval of the text (the verdict can turn on which arm is written first), and an assignment does not end the loan a reference binding was declared with or a holder's initializer made. Those are `parity` rows, not positions | — | accepted beyond NLL (kind `polonius`, run under ASan by G-B): `polonius-case-3`, `polonius-case-3-match`, `polonius-reborrow-one-arm`, `polonius-copy-before-second-loan`, `polonius-list-cursor-recursive`; short of NLL (kind `parity`): `arm-write-before-arm-use`, `repoint-ends-the-first-loan`, `holder-overwrite-ends-its-initial-loan` | no |

**Reverse check — does any parity item reopen a hole?**
- P1 and P2 are UNSAFE before A: a re-point to an inner-scoped local or a `&x` arm tail would be exactly H5/H1-class programs with no join; they land after O-1 and are gated by their negative rows. P2's temporary extension must land with the statement-end drop (L1's ordering constraint), never before it.
- P4 is UNSAFE before O-3 (rigid per-call origins in literal bodies, H2) and before `return_check` covers closure results; it lands after O-3.
- P3's `&mut &T` lends are exactly H1's shape (a flow-inferred reference binding lent `&mut`); they land after O-2's unification.
- P5 needs O9's handle entry on `h.*` reads (R-DEREF through a cell), which O-1 builds; `Rc(&T)` payloads then freeze the root through the handle. P6 needs P5's `Send`-per-entry rule and the structural join; it cannot reopen a hole in the single-threaded checker because a scoped task's entries are checked by `access` in the spawning body like any lend, and the join is a drop of the `Scope` value.
- P7 and P8 add no new loan shapes (a trait-dispatched `next` is R-CALL; a `ctl` result is R-CALL). P9 relaxes a rejection only for a loan whose range provably ends before activation — a range computation A owns. P12 admits only ∅.
- Each parity PR carries its negative rows into G-B so that the shape it enables is also the shape it proves rejected when invalidated.

## 8. The fixes for the holes, on the architecture

| PR | Builds | Closes | Deletes |
| --- | --- | --- | --- |
| **O-1** `ExprInfo.origin` + R-LEND/R-READ/R-DEREF/R-FIELD/R-COMP/R-ARM/R-CALL/R-COPY + `bind` on `:=`/`=`/destructuring/arm bindings with the join; `access` as the one check; the `for` element and hidden cursor through `bind` | **H3, H5, H7, H8** | `origin_carrying_value_roots`, the T9 lend records, `local_borrow_may_bind_projection_stmt`, `freeze_origin_carrying_binding` (becomes `bind`) |
| **O-2** `lend_through`: O3 step 1 substitution from every argument's `origin_of`, O3-3 exact unification through `&mut` pointees / `RefCell` payloads / `&mut` captures for NAMED composites too, flow-inferred sets as inference variables with write-back after the call; `return_check` over `origin_of` | **H1, H4** (and `store-widen-refcell`, `elided-container-lent-mut*` once N2c opens them) | the per-shape pointee checks (`store-widen-mut-pointee`'s special case), `reject_second_class_return` |
| **O-3** closure, `io.async` AND named-function bodies: every elided `&` written in a parameter type is a fresh rigid origin (O2), read by `bind`'s `=` join and `lend_through` like a spelled one; a store through a `&mut` capture is E0923 when rooted at a per-call parameter, E0912 at a body local, and otherwise joins the outer holder's flow set at the literal, per store (VERDICTS-37); the capture-struct type registration for an origin-carrying captured local (the ICE); a by-value capture is storage the closure or state machine owns and counts as a body-local root for a store through a `&mut` capture | **H2**, the named-body twin (`fn-param-through-param`), the ICE | the closure half of `g_capture_borrows`, `note_second_class_binding`'s closure branch, `fn_slot_admits_capture_fnmut` (if G1 has not already) |
| **O-4** liveness: a holder whose type transitively reaches a user `Drop` is live to its scope-end drop; `access(drop)` at scope end in reverse declaration order sees it | **H6** | — (adds the D1 criterion `type_reaches_user_drop`) |
| **O-5** temporaries: R-TEMP hidden statement locals; `bind` of a holder whose set names a temporary past the statement is rejected (the projection message generalized); then P2's extension rule in the same or the next PR together with the statement-end drop fix | **L1**, the open S2 `issues/2026-11-06-a-borrowed-temporary…` | the projection-only temporary check |
| **O-6** the deletions and the totality audit: the three binding flags, `g_reference_reads`, `g_local_borrow_step_pins` (entries with a deref flag), `flowability.yo` reduced to the `Rc`-path marks; `YO_AUDIT_ORIGIN_TOTALITY`, `check-origin-sinks.sh` | — (G-E); the audit's first run found two S1 holes at the call-argument sink (§11, 2026-11-09) | measured 2026-11-09: none of the four is dead yet (§11) |

Order: O-1 → O-2 → O-3 → O-4 → O-5 → O-6; O-1 and O-2 are one stack (O-2 needs `origin_of`), O-3/O-4 can proceed in parallel after O-1, O-5 after O-1, O-6 last. Each PR adds its corpus rows (G-A) and its G-B programs first (failing), then the code; each is Gen A (rules only reject, no std spelling changes), empty emit-diff over `src/main.yo` except O-3's capture-struct registration (a positive emit change for programs that previously ICE'd) and O-5 (temporary drop placement — the S2's own emit change).

The exact interim if O-1+O-2 are not in final gates by 2026-11-13 (§8): a NARROWER WALL, not a coercion — E0923 "the origin of this value is not computed yet (decision 43 step 3)" at exactly the four shapes whose `origin_of` is missing: a reference-carrying composite as a `match`/`cond`/block arm result, a `&mut` lend of an origin-carrying flow-inferred local to a parameter whose type carries an origin parameter, a constructor argument that is a call returning a reference, and a `for` element stored. It rejects valid programs (the positive controls of those rows) and is deleted by O-1/O-2; it ships no unsound acceptance.

## 9. Phases and placement

**Should the soundness fixes hold v0.2.76's cut?** Yes, for O-1 and O-2, bounded (schedule §5f decision 33). v0.2.76 is the last-migrations release and the one the README projects migrate on (stage 2, binding); six of the eight holes are reachable with the inline composites N2b shipped in v0.2.74 and the read rule N1e-2b shipped for this cut, in user code, with no `unsafe`. A known UAF in the headline feature of the release that deletes the migrations is worse than a five-day slip, and the maintainer accepts a slip. Rule: the cut waits for O-1 and O-2 until 2026-11-14; if on 2026-11-13 they are not in final gates, the interim wall PR (one day) lands instead and O-1/O-2 open v0.2.77. The hard gates N1e-2b and P2 are unchanged. O-3…O-6 do not hold the cut (H2's shapes ICE in codegen today, so no binary is produced; H6 and L1 need a user `Drop` or a temporary, narrower).

**Does parity extend the campaign?** It needed v0.2.79, recorded as schedule §5f decision 34. Decision 49 had already extended the campaign to v0.2.79 (decision 30), so the count stays 12. **Re-decided 2026-11-12 (VERDICTS-58; schedule §5g):** the audit found the checker incomplete in clusters that no new accepted surface should multiply, and N2c–N2f, P4 and P5 never landed in v0.2.77, so the rows below are re-placed. P4, P5, P6 and P7 are post-VBD (in that order, with A41/A42 before P6; today the theme "Rust-parity borrows" of [`SERIES_0_3`](SERIES_0_3.md) §6); P7's compiler half lands in v0.2.78 only if a lane is idle after 2026-11-20; P1 moves behind cluster 4 (the flow join); P2 merges only with negative G-B rows for a holder over an inner local at a block tail and at an arm tail (A12 and A22's positions), and is the first merge of v0.2.78 if it misses 2026-11-13 12:00. The v0.2.78 and v0.2.79 rows describe what remains in the campaign; a row struck "post-VBD" is a wall, listed in the release notes under the audit's decision 5.

| Release | Step | Scope | Gates | Seed | Owner profile |
| --- | --- | --- | --- | --- | --- |
| **v0.2.76** (cut waits ≤ 2026-11-14) | O-1 | `ExprInfo.origin`, the computation rules, `bind`/`access`, arms, `for` element, projections in payloads | corpus rows `match-arm-composite`, `cond-arm-composite`, `match-value-arm-composite`, `for-element-stored`, `projection-in-payload`, `tuple-of-lends`; G-B programs h3b/h5c/p59/p60 (reject + the positive twins run clean under ASan); `check ./src`/`./std`; emit-diff empty; `tests/origins/*`, `local_borrows`, `ref_*`, `for_macro_borrow*`, `impl_ref` | none (rules only reject) | compiler (evaluator), 1 agent, ~3 days |
| | O-2 | `lend_through`, O3-3 through named composites, flow write-back, `return_check` | rows `flow-slot-lent-mut`, `flow-slot-lent-mut-loop`, `generic-slot-lent-mut`, `store-widen-named-holder`, `store-widen-covariant-field`, `generic-rigid-origin`; G-B h1r/h4r/p32b; the existing `store-*` rows | none | compiler, same agent, stacked, ~2 days |
| | G-A/G-B/G-E as CI | `origins-corpus` job in `test.yml` + `merge-gate`; `tests/origins/unsound/`; `YO_AUDIT_ORIGIN_TOTALITY` (may report > 0 until O-6 — the gate is "no increase" until then, 0 from O-6) | the job green on the tip | none | tests/CI, ~1 day, parallel |
| | fix-E0908 | reassigning a `mut` holder of a named composite (`p08c`/`p08d`) | a positive test in `reference_read_rule.test.yo` | none | compiler, half a day (G2 blocker) |
| | text | the §5 amendments to the plans; the registry texts of E0911/E0912/E0910 with the `--migrate deref` adoption PR | fmt, `check-issue-refs` | none | docs |
| **v0.2.77** (before G2) | O-3 | rigid elided parameter origins in every body (closure, `io.async`, named), the capture-store join at the literal, capture-struct registration | rows `closure-param-through-param`, `closure-param-into-capture-inline`, `async-body-local-into-capture`, `fn-param-through-param` (+ `-spelled`), `closure-push-capture-then-clear`; G-B h2dr/h2/h2b/h2e/p37/fn-store/p1/p6; `closure_capture_list`, `fn_mut`, `async_await` | none | compiler, ~2 days |
| | O-4 | `Drop`-extended liveness | row `drop-holder-before-root` (+ `drop-order-user-drop`, `drop-order-may-dangle` once N2c); G-B h6b; `move_only` | none | compiler, ~1 day |
| | O-5 | temporaries (R-TEMP) + the statement-end drop + P2's extension rule | rows `holder-from-temporary`, `lend-of-temporary-extended`, `lend-of-temporary-in-call-result`; the S2 issue's test; `move_only`, `rc` | none (emit change in drop placement — an audit of the three `tests/internal` drop files) | compiler, ~2 days |
| | P8 | `ctl` result slots retyped | `effect-resume-param` green, `effect-result-holder`; `algebraic_effects` | none | compiler, ~1 day |
| | P9 | two-phase with a named `&` | `two-phase-*` rows | none | compiler, half a day |
| | P1, P2, P3 | re-point widening, `&x` as an expression, `&&T`/`&mut &T` | their rows (§7) + G-B negatives; `local_borrows`, `ref_binding`, `borrow_spelling`, the `swap-*` corpus rows green | none | compiler, ~3 days total, after O-1/O-2. **Re-placed 2026-11-12:** P3 landed; P2 merges with the negative rows named above, in v0.2.78 if it missed 2026-11-13 12:00; **P1 moves behind cluster 4** (the `flow` lane: G-B rows first, the reaching-definitions join including the back edge, A11, A25, A27, then P1's widening as a PR of its own), because P1's own design sentence is "`r`'s loan set becomes the join over reaching definitions" and shipping the widening before that join is A19a with a new spelling |
| | **P4-0** — post-VBD lane A, **first PR of P4, v0.2.80** (VERDICTS-59 decisions 10–12; not in v0.2.78 or v0.2.79) | a bound capture-list closure's captures are ordinary loans with a last-use range (§7's P4 row); delete `g_capture_freezes` and `check_capture_freeze_access` | the rows named in §7's P4 row; `closure_capture_list` | none | compiler, ~1 day, owner of the capture region of `utils.yo` (the `modes` lane) |
| | P4 (with N2d/N2e) — **did not land; post-VBD since 2026-11-12 (VERDICTS-58 decision 9)** | first-class closures: cells, `Dyn(Fn, p)`, by-value slots; delete `g_capture_borrows` | the `closure-*` rows + §2's six new; `closure_capture_list` rewritten (its "escape:" pins become positive where the escape is now legal and E0912/E0909 where it is not) | the std switch of call-once slots to by-value `FnOnce` is optional Gen B later | compiler + tests, ~4 days, after O-3 |
| | O-6 | deletions + totality 0 | G-E count 0; emit-diff empty; `check ./src` time within 3 % | none | compiler, ~2 days, last in the window |
| | G2, retirement, V5 Gen B, decision 49 S1 | as scheduled; G2's holders are written on O-1/O-2's branch stack and gated by G-B | — | as scheduled | — |
| **v0.2.78** | clusters 1–8 of the audit's §9, wall date 2026-11-20 18:00 | each cluster's rule in final gates, or its wall (one PR, one day) with the rule continuing behind it; G-B rows first, failing | per cluster | none | compiler, lanes `c8e`, `c8c`, `flow`, `calls`, `modes`, `arms`, `sig` (VERDICTS-58 §3); a cluster is never a reason to hold the cut |
| | P5 — **post-VBD (VERDICTS-58 decisions 9, 5)** | `Rc(&T)`/`Arc(&T)` propagation; std deletes the `where` | rows (§7); `rc`, `arc` tests | none | compiler + std (one line), ~2 days |
| | P7 — **conditional (VERDICTS-58 decision 11)** | trait members of kind `fn(Origin) -> Type`; `LendingIterator`; `Impl(Trait, p)` results | rows (§7); `iterator`, `impl_ref` | **yes** (std trait: Gen A compiler v0.2.78, Gen B std v0.2.79) | compiler, ~3 days; std, 1 day. Not a gate and no release of its own: its Gen A lands in v0.2.78 only if a lane is idle after 2026-11-20; if it misses that cut, both halves are post-VBD |
| | P12 | ∅-only module-level references (with decision 49 S1's `static`) | rows (§7) | decision 49's | compiler, half a day |
| | G-D, then G-C | **G-D now** (VERDICTS-58 decision 15; `scripts/origins-gen.py` with the audit's axes, §6), then the rustc differential corpus + `DIVERGENCES.tsv` + weekly job | the nightly runs; the G-C job green with every divergence explained | none | tests/CI, `gates` lane, `scripts/` and `tests/origins/` only |
| | S2/S3/G3, kebab Part C | as scheduled | — | — | — |
| **v0.2.79** (tail) | P6 — **post-VBD, behind A41/A42 (VERDICTS-58 decision 10)** | scoped threads (approved 2026-11-07, §7 P6) — `Scope(env)`, `SendIn(env)`, `Thread.scope` | rows (§7); `thread` tests under TSan | **yes** (std API; Gen A compiler marker, Gen B std) | compiler + std + runtime, ~5 days |
| | P7 Gen B — **post-VBD with P7's Gen A unless that landed in v0.2.78 (decision 11)** | `LendingIterator` in std, the blanket impl | `iterator` tests | yes | std, 1 day |
| | G-D nightly, the full re-probe, test 7 | one clean nightly of G-D (moved to v0.2.78's start, decision 15); on the release candidate: G-A, G-B, G-E green, the audit's probe corpus re-run with zero accepted-and-ASan-dirty in clusters 1–8, and a second independent adversarial pass (ten probing agents, one day) after the parser drop with zero new S1 in clusters 1–8, or each one walled (VERDICTS-58 decision 7). The retype keeps v0.2.79's evaluator: cluster work here is limited to walls being replaced by rules in files the retype is not in that day, and fixes for what G-D and the re-probe find | the release notes state the counts; if test 7 has not passed, the notes say "language migration complete (L); (S) pending, see known issues" and the claim moves to v0.2.80 (decision 8) | none | tests/CI + `gates` and `fixfwd` lanes |
| | close | `BORROW_CHECKER_COMPLETENESS.md` status → "(S) asserted by test 7; gates G-A…G-E permanent; divergences listed"; `ROADMAP.md` positioning sentence keeps "Rust-parity" as a target (the parity claim is made when `DIVERGENCES.tsv` has no row "rejected pending a parity item") | — | — | docs |

Tier 1 for every O-/P- PR: `check ./src`, `check ./std`, the corpus `target` set, the G-B runner, the test files named in the row, `yo compile src/main.yo --skip-c-compiler`, fmt, `check-issue-refs`. Never the whole `tests/internal`.

## 10. The issues this plan closes

Filed 2026-11-07 from VERDICTS-30/31; each names its repro under `issues/repros/` and the test that pins it.

- `issues/fixed/2026-11-07-a-flow-inferred-holder-lent-mut-to-a-callee-keeps-its-old-origin-set.md` — S1
- `issues/fixed/2026-11-07-a-closure-body-stores-a-per-call-reference-parameter-through-another-parameter.md` — S1
- `issues/fixed/2026-11-08-a-function-body-stores-one-reference-parameter-through-another-with-elided-origins.md` — S1
- `issues/fixed/2026-11-08-a-field-write-of-a-reference-does-not-join-the-holders-flow-set.md` — S1
- `issues/fixed/2026-11-08-a-shared-capture-is-typed-as-a-mut-reference-inside-the-closure-body.md` — S2
- `issues/fixed/2026-11-07-a-composite-built-in-a-borrowed-match-arm-escapes-without-freezing-the-scrutinee.md` — S1
- `issues/fixed/2026-11-07-o3-3-invariance-is-not-applied-through-a-mut-lent-named-composite.md` — S1
- `issues/fixed/2026-11-07-cond-and-match-arm-results-holding-references-join-only-one-arms-roots.md` — S1
- `issues/fixed/2026-11-07-a-user-drop-holder-declared-before-its-root-reads-the-root-after-it-is-dropped.md` — S1
- `issues/fixed/2026-11-07-a-borrowed-for-element-stored-into-an-outer-slot-does-not-freeze-the-collection.md` — S1
- `issues/fixed/2026-11-07-a-projection-call-inside-a-payload-bound-to-a-local-does-not-freeze-the-collection.md` — S1
- `issues/fixed/2026-11-07-a-holder-returned-over-a-borrowed-temporary-is-accepted-when-bound.md` — S1 (latent when filed; a live UAF on v0.2.76 once the statement-end drop landed first)
- `issues/fixed/2026-11-07-a-closure-capturing-an-origin-carrying-local-crashes-codegen.md` — S1
- `issues/fixed/2026-11-07-reassigning-a-mut-holder-of-a-named-origin-struct-is-a-false-e0908.md` — S2
- `issues/fixed/2026-11-07-a-generic-function-storing-a-by-value-reference-parameter-emits-invalid-c.md` — S2
- `issues/fixed/2026-11-07-a-ctl-operation-returning-its-reference-parameter-is-rejected-with-e0605.md` — S2
- `issues/fixed/2026-11-07-a-closure-literal-returning-its-reference-parameter-fails-to-evaluate.md` — S2
- `issues/fixed/2026-11-07-yo-explain-e0911-e0912-e0910-teach-the-pre-decision-43-model.md` — S3
- `issues/2026-11-07-e0909-is-raised-with-three-meanings-under-one-registry-entry.md` — S3

## 11. Status log

- 2026-11-07: written. O-1 … O-6, P1 … P16 and G-A … G-E: not started. Totality count on develop: not measured (the
  knob does not exist yet).
- 2026-11-07: O-1 landed (`ExprInfo.origin`, `origin_of`, `bind`, the `=` join with its flow-set table, §7's scope
  check). It closes H3, H5, H7 and H8, plus a spelled-holder `=` widening found while verifying
  (`issues/fixed/2026-11-07-assigning-a-composite-to-a-holder-with-a-spelled-origin-widens-it-unchecked.md`). The
  return rule keeps the shallow walk; O-2's `return_check` moves it onto `origin_of`. The G-B runner
  `scripts/origins-unsound.sh` and its directory `tests/origins/unsound/` land here; the CI job does not yet.
- 2026-11-07: O-2 landed (`lend_through` at every call with the flow write-back, `return_check` over `origin_of`). It
  closes H1, pins H4 (#1809 had closed it), and makes a generic body's origin parameters rigid, which also closes a
  widening found while verifying
  (`issues/fixed/2026-11-07-a-generic-body-checks-its-origin-parameters-elided-so-a-store-widens-a-rigid-origin.md`).
  Decision 33's six cut-holding holes are closed; O-3 … O-6 are next (v0.2.77).
- 2026-11-08: the capture-struct ICE was fixed (#1832). O-3 then landed (VERDICTS-37): every elided `&` written in a
  parameter type is a rigid origin of the body (named, closure and `io.async` bodies, one binder). A store through a
  `&mut` capture is E0923 for a per-call parameter root, E0912 for a body local, and otherwise joins the outer holder at
  the literal. It closes H2 and its named-body twin, plus the field-write join §5 named but had not built.
- 2026-11-08: O-4 landed (`Drop`-extended liveness). A holder whose type reaches a nominal whose `Drop` uses its
  roots (D1, `type_reaches_user_drop`: any impl outside std, a std impl only on a type with its own origin argument,
  so std's buffer containers stay `may_dangle`) is live to its scope-end drop through `bind` and the `=` join. Moving
  or writing its root meanwhile is E0911; a root of an inner block is §7's scope check; a root declared after the
  holder in the same block is E0911 at the store (reverse declaration drop order). It closes H6. The filed program
  (a spelled `Option(H(x))`) had already been E0923 since O-3; the reachable shapes are a flow-inferred `G(&T)` holder
  and a move of the root (G-B `h6b`/`h6c`/`h6d`). Known over-rejection, Drop holders only: a store of an inner-block
  root that the block overwrites before it ends is still rejected (no kill precision; Rust accepts;
  `issues/fixed/2026-11-09-a-drop-holder-re-pointed-at-an-inner-block-root-and-back-is-rejected.md`, S3).
- 2026-11-08: O-5 landed (R-TEMP). A temporary lent to a reference parameter (a call's argument, a method call's
  receiver) is a hidden statement local, an `origin_of` entry; `bind`, the `=` join and `return_check` reject a value
  whose origin names one (E0911; E0912 for a return), and the projection binding rejects a temporary holder at a
  reference parameter instead of reading through it (VERDICTS-36's `guard3`). It closes L1, which had become a live
  use-after-free on v0.2.76: the statement-end drop (the S2, `issues/fixed/2026-11-06-a-borrowed-temporary-…`)
  landed first. No emit change: O-5 only rejects, and the drop placement was the S2's. P2's extension rule waits for
  P2: a `&temporary` in a constructor field or a tuple component is still rejected by the type rules, so no extending
  position exists yet (rows `lend-of-temporary-extended` and its negative twin land with P2).
- 2026-11-08: P3 landed (`&&T`, `&mut &T`). `&r` / `&mut r` on a reference binding lends `r`'s own storage in user
  code, and at a slot that takes a reference to a reference in every tree (std's adapters, so G2's `v.*.*` closures
  work). The parameter wall is gone; `.*` on a reference-typed place reads through it; R-PROBE's deref step reaches a
  method through `(&r).m()` and `rr.*.m()`; no deref coercion (`&r` at a `&T` slot is E0601 naming `&r.*`). The three `swap-*` rows and
  five new rows (`ref-of-ref-*`, `ref-mut-ref-repoint`) are green, plus two G-B pairs. Three bugs found on the way
  are fixed (`issues/fixed/2026-11-08-a-call-whose-composite-result-spells-its-origin-freezes-the-receiver.md`,
  `issues/fixed/2026-11-08-a-function-value-call-reads-a-borrow-slot-over-a-reference-as-a-by-value-reference.md`, and
  the S1 G-B caught, `issues/fixed/2026-11-08-a-store-through-a-mut-lend-of-a-reference-does-not-widen-its-flow-set.md`); a
  fourth, older one stays open and blocks `filter`/`find` over a reference `Item`, which G2 needs
  (`issues/fixed/2026-11-08-a-match-binding-of-a-reference-payload-carries-its-own-place-as-origin.md`).
  Not in P3: a receiver slot `self : &&C` (walled: its autoref is mis-passed in C; P3b, VERDICTS-49), a capture `{ y : &r }` of a
  reference binding (E0926 kind 2 kept), `-> &&T` results (walled), and `rp.* = &y` (`&y` as an expression is P2).
- 2026-11-09: three fixes that together make std's `filter`/`find` over a reference `Item` check, which unblocks
  G2's adapters.
  - A typed declaration `(h : T) = v` is a holder binding, as `h := v` is (S1): `bind` freezes what `v` lends, and the
    declaration is the binding site of its `=` joins, so §7's scope check reaches its last use
    (`issues/fixed/2026-11-09-a-typed-declaration-is-not-a-holder-binding.md`).
  - R-READ of a holder returns its `=` joins as well as its `bind` entries. A holder `bind` registered, or a by-value
    parameter, never reads as its own place (S2,
    `issues/fixed/2026-11-09-a-holder-read-ignores-what-its-assignments-joined.md`).
  - A by-value `match`'s reference payload, read where a reference is expected, holds what the scrutinee's references
    held (R-DEREF), recorded per binding at the match, and `origin_held_by` no longer falls back to a by-value
    holder's own place (S2,
    `issues/fixed/2026-11-08-a-match-binding-of-a-reference-payload-carries-its-own-place-as-origin.md`).
- 2026-11-09: a generic call's by-value result is rooted by its SPECIALIZED type. `find` over a reference `Item`
  returns `Option(A)` at `A := &(T, p)`, which spells `p`, so `pred`'s lent closure is no R-TEMP root and
  `found := cursor.find(…)` binds (S2,
  `issues/fixed/2026-11-09-a-generic-result-over-a-reference-item-roots-a-lent-closure-temporary.md`; G-B
  `find-result-root-cleared`). `Option(&T).unwrap()` (E0601) is R3's lowering of a `T := &U` result, next after P9
  and P8.
- 2026-11-09 (corrected 2026-11-11 by the entry below; audit D1): P9 landed (two-phase borrows with a named `&`). A call's `&mut` argument (the receiver included) is
  judged twice. At the place where it is written, it is a read: a live `&mut` loan conflicts. At the call's
  activation point, past its last argument, it is a write against the borrows still live there. So a `&` loan whose
  last use is a later argument has ended (`r := &xs; xs.push(i32(r.len()))`), while one used after the call is
  E0911. The reference model threads the same activation set (`call_after`). Rows `two-phase-named-last-use` (pos),
  `two-phase-named-after` and `two-phase-mut-relend` (E0910, unchanged).
- 2026-11-11: P9's activation no longer ends a loan an operand of the call carries into the callee (S1 regression since
  v0.2.76, found by the borrow/ownership audit;
  `issues/fixed/2026-11-11-two-phase-ends-a-loan-a-later-argument-carries-into-the-callee.md`). A borrow live where the
  `&mut` argument is written stays live at the activation when an operand that hands an origin to the callee mentions
  it: an argument bound to a `&`/`&mut` slot, a lend, or a value whose type is a reference or carries an origin; a
  method's receiver; a callee that is a value. So `f(&mut x, h)` and `g(h, &mut x)` with `h := H(x)(r : &x)`, `f(&mut xs, r)`,
  `clr_read(r, &mut x)` and `f(&mut xs, first(q))` are E0911 again, while `xs.push(i32(r.len()))` and
  `push_n(&mut xs, h.r.len())` stay accepted. The model's activation set adds the uses of every argument whose type
  carries an origin. Rows `two-phase-holder-arg`, `two-phase-holder-first-arg`, `two-phase-option-arg`, `two-phase-ref-result-arg` (E0911),
  `two-phase-holder-value-arg` (pos); G-B `p9-two-phase-holder-argument`.
- 2026-11-10 (VERDICTS-42): the 2026-10-23 move-only-element issue is a `ref(...)`-only hole; the value language rejects every second name (`hs2 := hs` is E0901 since B8); rows `move-only-element-lent-container-moved` (+ `-pos`) land now, the two `ref` rows with the parser PR.
- 2026-11-10 (VERDICTS-45): P8's reading is adopted as R-RESULT (a bare reference binding is a valid `&T` result leaf); the by-value-name error points at the user's token; the decision-24 message names the reference binding; P8b row added.
- 2026-11-09: P8 landed (`ctl` operations returning references). The gap was not the `ctl` signature: a `fn` with
  the same `&T` result rejected `return(key)` too. A bare name in a projection's result position now lowers to the
  marked `addr_of(name.*)`. When the name is a reference binding, that is the read rule (R1): the reference the
  result expects, checked as `&name.*` is, so a handler that resumes with a capture stays E0923 and one that resumes
  with a local stays E0912. Any other name is evaluated as written. `effect-resume-param` is green, and
  `effect-result-holder` is a new positive row
  (`issues/fixed/2026-11-07-a-ctl-operation-returning-its-reference-parameter-is-rejected-with-e0605.md`).
- 2026-11-11: P3b gap 3 landed (VERDICTS-49; independent of R3). The declaration wall on a receiver slot `&&C` is deleted
  (`self : &Self` at `Self = &C`: a trait that fixes `&Self` leaves an `impl(&C, Tr)` no other spelling). At a call whose
  winner has such a slot, a receiver that is a reference BINDING `r : &C` lends its own storage (the forced self place
  `(&r).m()` already used, the receiver re-read once the notes are made, since a receiver is evaluated before the winner
  is known); any other receiver (an owned place, a call result, a field, an explicit `(&c)`) has no storage to lend and
  is an error at the call naming the repair, never the mis-passed C. Open (the rest of P3b): an owned or temporary
  receiver at `&&C` through an O-5 hidden local, and gap 1 (operator operands).
- 2026-11-13: P3b gap 1 (VERDICTS-49, the `g2` lane). An infix operator whose left operand is a reference binding
  `ra : &T` looks up the operator on `&T` (gated like R-PROBE's reference lookups); an impl is selected when both its
  slots are `&&T` (`lhs : &Self`, `rhs : &Rhs` at `Self = &T`) and the right operand is a reference binding of the
  right type. Both slots are filled by the bindings' own storage (the forced self place). With no impl selected, E0926
  kind 0 at the operand is unchanged; an impl whose slots are the `&T` itself (`impl(&C, Add(&C))`, `lhs : Self`) is not
  selected yet
  (`issues/2026-11-13-an-operator-impl-over-a-reference-with-by-value-operands-is-not-selected-for-reference-bindings.md`).
  `rr.* == ss.*` on `& &C` bindings already selected the impl (a place of type `&C`). Not in gap 1: an operand that is a
  reference field read or a reference temporary, which has no storage to lend
  (`issues/2026-11-13-an-operator-operand-that-is-a-reference-field-or-a-reference-temporary-does-not-select-an-impl-over-the-reference.md`,
  an O-5 hidden local), and the trait default `!=` over `&C`, which fails on a separate bug
  (`issues/2026-11-13-a-reference-to-a-reference-binding-passed-on-to-a-named-callees-reference-to-a-reference-parameter-is-e0601.md`).
- 2026-11-12 (VERDICTS-58 (d)): the flow write-back of a `&mut` lend covers a reference binding. `set(&mut r, &inner)` through `dst : &mut &(T, p)` joined nothing into the flow-inferred `r` (a reference binding's value type is its pointee, which carries no origin), a use-after-free P3 introduced; the join now tests the binding's slot type, and a `&mut` re-borrow `rp` redirects it to the local `rp` points at. Rows `ref-mut-ref-store-narrower`, `-narrower-declared`, `-same-scope`, `ref-mut-ref-store-reborrow` (`issues/fixed/2026-11-12-a-mut-ref-ref-lend-does-not-write-back-its-solved-origin.md`).
- 2026-11-12 (A28 at any depth, the audit re-probe): the write-back follows the whole `&mut` re-borrow chain. `set(&mut rpp.*.*, &inner)` with `rpp := &mut rp`, `rp := &mut r` (and its method, qualified, fn-value and depth-3 forms, and `set2(&mut rpp.*, …)` through `&mut &mut &(T, p)`) skipped it: the redirect resolved one `.*` and one link, so `rpp.*.*` was no atom and `r` was never widened. `reference_reborrow_chain` walks the links (`rp := &mut r` whose slot's pointee is itself a reference) from the lent binding to the end; every holder on the chain names the same invariant origin, so each one's set GENs the solved roots and only a single end is KILLed. A read of `rp.*.*` after `set(&mut rp.*, &inner)` was a hole at depth 1 too (the redirect skipped `rp`). The local store `rpp.*.* = ri` is `r = ri`'s join plus a GEN on `rpp` and `rp` (`_join_through_reborrow_chain`). Rows `ref-mut-ref-store-chain2`, `-chain3`, `-chain2-same-scope`, `ref-mut-ref-store-reborrow-read-through`; nine G-B pairs (`issues/fixed/2026-11-11-a-mut-lend-of-a-reference-binding-to-a-spelled-origin-parameter-does-not-widen-the-bindings-flow-set.md`).
- 2026-11-12 (the audit's cluster 4, `fix/c4-flow-join`): `bind`'s join over reaching definitions is built, including the loop back edge. Each flow-set entry records its GEN's sequence number and the exits seen before it; a flow region opens at every point control may skip code (a later `cond` condition, every runtime arm, a `match` arm, a loop's condition and body, the skippable `&&`/`||` operand, a function body), and an assignment's KILL removes only the entries GENed inside the innermost region with no exit since, so the set at a merge is the union over its paths (A18, and the pre-branch entry one arm kills). At a runtime loop's end the back edge is checked: a body local stored into a holder read at the next iteration's head before it is reassigned is E0911 (A19a), and an access earlier in the body than a GEN of its place is re-judged when the holder is live there through the back edge (A19b). `_lb_join_root_end` no longer ends an entry at a reassignment an exit can skip (`issues/fixed/2026-11-12-the-joins-kill-precision-ends-an-entry-at-a-reassignment-an-exit-skips.md`). A root that is not a reference grounds as itself and its entries (A27). A store through a local `&mut` borrow or a call's `&mut` result joins the place it borrows, in the assignment forms and through `lend_through`'s write-back (A25, A11). Corpus rows `holder-assigned-in-both-arms-then-first-root-written`, `loop-store-body-local-read-next`, `-read-same`, `loop-join-option-slot`, `-after`; 29 G-B files.
- 2026-11-13 (P1, `vbd/p1-repoint-v0278`): a re-point names any field path rooted at a variable. One rooted at another variable gets a declaration's checks (the root's `mut` for `&mut`, a `&T` parameter's read-only referent, exclusivity) and joins `cur`'s flow set through `bind_join_roots_for` (KILL + GEN, `holder_may_drop : false`: a reference binding's value type is its pointee's), so §7's scope check makes `{ y := …; cur = &y; }; use(cur)` E0911 at the re-point, a write of `y` while `cur` is live is E0911, and cluster 4's back-edge check covers a re-point to a loop-body local. A module-level target sets the record's `module_root` (rules 3 and 4; the message names the module-level place). A re-point that does not read `cur` ends a stored entry like `cur = v` (`_lb_join_root_end`). Rows `repoint-unrelated-then-use`, `repoint-unrelated-control`, `repoint-through-rc`; G-B `p1-repoint-inner-local-arm`, `-loop`, `-pos`.
- 2026-11-13 (audit §9 cluster 2, `fix/c2-access-modes`): one `access(place, mode)` entry for every loan table.
  `access_place` / `access_variable` / `access_move` (`src/evaluator/utils.yo`) check an access in its declared mode
  against the local borrows and flow sets (E0911) and the closures' capture borrows (E0910, now kind- and path-aware).
  `consume(x)` and an implicit capture's move are moves (A13, A34); every `&mut` lend — local, projection, scrutinee,
  tuple element, struct field, capture entry, argument, receiver, `for(&mut …)` — reaches the capture borrows (A32), a
  capture entry is R-LEND of its place (A33), a reborrow entry `{ y : &s.* }` borrows what `s` refers to (A20), an
  implicit capture is written only in an `FnMut`/`FnOnce` closure that owns its record (A46, E0913), a `&` capture is
  read-only to an `FnMut` call (A47, E0908), and a `&mut` argument to a callee with no body is a write (A6's bodyless
  half). The `&mut` argument to a summarized callee that neither writes nor lends stays a read against a local `&`
  loan (rule G, open).
- 2026-11-14 (audit §9 cluster 7, `fix/c7-captures`): captures and parameters a body owns. A store into an `FnMut`
  literal's by-value state is a store through `&mut self` (A35): a root at the literal's per-call parameter is E0923, a
  body local or the literal's own by-value storage E0912; a borrow capture's place passes (O7). A by-value capture is
  a body-local root of a store through a `&mut` capture (A50, E0912): the exemption that dropped the store is gone. An
  `io.async` capturing a by-value origin-carrying parameter (`{ h }`, `h : H(p)`) names it in the future's origin, and
  the call lends the argument's origin, `mk(H(x)(r : &x), io)` freezing `x` (A51, O8's R-CALL). A move of a generic
  body's by-value parameter through its non-owning re-bind is a move access, E0911 against a borrow of it (A52).
- 2026-11-20 (test 7's rehearsal, `v0280/s1-calls`): three S1 residuals of clusters 2, 6 and 3. First, a call
  through a local `Impl(Fn)` closure reads its slots from the trait's call type whatever the closure returns, so a
  `&` loan passed to its reference parameter is a carrier and stays live at a `&mut` argument's activation:
  `c(&mut xs, e)` is E0911 as `plain(&mut xs, e)` is (`call_origin_operands`; the two `args:named/*/closure|fnptr/*`
  rows leave `gen-known.tsv`). Second, a projection call passed on (`id(c.borrow_mut().get())`, the receiver
  `c.borrow_mut().me()`) is a computed reference, not a place: its origin is R-CALL's, so the temporary guard is a
  root (R-TEMP) and binding the result past the statement is E0911, where the place walk read the call as `c` and
  `origin_of`'s entries, deduplicated by their written text, dropped the temporary's entry for the place `c` rendered
  as the same call (they are deduplicated by place identity now);
  `r := id(id(&x))`, falsely rejected as a temporary, is accepted. Third, a `match` arm binding is live in the arm's
  guard: its range reads the guard when the body does not mention it, and a guarded `&mut` arm registers its places'
  loans before the guard runs, so a guard writing the scrutinee under them is E0911 (Rust's E0510). 18 G-B files
  (`c2-local-closure-*`, `c6-*`, `c3-match-guard-*`;
  `issues/fixed/2026-11-19-a-mut-argument-to-a-local-closure-is-not-checked-against-a-reference-argument-of-the-same-call.md`,
  `issues/fixed/2026-11-19-a-reference-read-through-a-temporary-guard-outlives-the-guards-drop.md`,
  `issues/fixed/2026-11-19-a-match-guard-may-write-the-scrutinee-while-the-arms-pattern-bindings-borrow-it.md`).
- 2026-11-30 (`v0282/s1-spelled-origin-holder`): `lend_through`'s write-back covers a holder with a SPELLED origin.
  Step 3 ran only when a pointee's origin parameter was left unfixed, so `c : Keep(xs)` lent to `put(self : &mut
  Keep(p), v : &(i64, p))` kept its empty set and a write of `xs` while `c` was live passed (S1). It now joins the
  solved set at a spelled holder too (not the declared bound: parametricity limits the callee to the arguments over
  `p`, which step 2 keeps inside the bound). The write-back also stops KILLing: a callee that stores conditionally,
  or into one member of several, leaves what the holder held (S1, found by the census). G-B `spelled-holder-*-store`,
  `lend-write-back-*` (`issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`,
  `issues/fixed/2026-11-30-a-mut-lend-write-back-drops-what-the-holder-held-before-the-call.md`).
- 2026-11-30 (`v0282/s1-holder-borrow-grounding`): a holder's flow set is reached through a borrow of the holder and
  through a join grounded at it. Both sites read only the holder's binding entries, so `d = .Some(&xs(usize(0)));
  c := &d;` and `copy_into(&mut c, &d)` let `xs` grow while `c` was live (S1). A borrow now extends the join entries
  of the holder it borrows (and of its parents' holders) to its own range, the flow-set twin of decision 38 A's
  transitive freeze. `_origin_ground_root` adds the root's join entries that hold at the join, and
  `bind_join_roots_for` grounds before it KILLs. G-B `holder-borrow-joined-loan*`, `holder-copy-from-*`, four `-pos`
  guards (`issues/fixed/2026-11-30-a-borrow-of-a-holder-does-not-carry-the-loans-it-joined-after-its-binding.md`).
- 2026-12-09 (coordinator ruling, v0.2.87 lane `refcollapse`): P3 holds for every place. `&p` / `&mut p` where `p`'s
  type is a reference lends `p` itself, a `&&T` / `&mut &T`: a reference field (`&h.r`), a tuple element, a raw
  pointer's dereference (`&ptr.*` with `ptr : *(&T)`), a reference's dereference (`&rr.*`), a subscript, a binding
  that holds a reference by value. This SUPERSEDES N1e-2's reading of a lend operand: a lend of a reference field
  used to lend the place it refers to (only the store target and `&mut h.r` on a `&` field, VERDICTS-78 Q1, lent the
  field), so `&self.x` in a generic body at `T := &U` was a `&U` against the declared `&T` (E0601 on
  `ArrayList(&str).get`, S2). A bare `h.r` read and `h.r.*` keep N1e-2's reading; the referent is lent with
  `&h.r.*`, and the E0601 at a `&T` slot names it. `&mut m.r` on a `&mut` field lends the slot too
  (`issues/fixed/2026-11-25-does-mut-h-r-on-a-mut-reference-field-lend-its-slot-or-its-referent.md`, option B).
  Compiler-synthesized code keeps the old reading unless the slot takes a reference to a reference
  (`deref_rule_applies`, `is_self_lend_forced`), as for a binding
  (`issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`).
- 2026-12-13 (v0.2.89 lane `rf1b`, `armref`): P8b's projection-call half landed. A call in a `-> &T` / `-> &mut T`
  result position is a result leaf when its head can reach a binding (a compiler form such as `dyn(&v)` is
  evaluated as written, under its position's expected type): a projection call is lent on as `&f(x)` is, and any
  other call is judged as written. The "write `&r.get()`" clause of the decision-24 message is deleted, and `rrb_forward_bare` is positive.
  The field-read half and `through_cell` are open. P2's R-TAIL leaves now also cover a statement whose value is
  discarded, a block whose tail names its own reference binding (the block's scope-closed origin), and a shape
  form's lowering (marked by node). A `&mut` binding an arm yields moves, through the variable the leaf's read
  resolved, not the arm block's temporary, whether the result is bound or a discarded block/`cond`/`match`; a bare
  `m;` moves nothing, as `t;` (`issues/questions/2026-12-14-does-a-discarded-bare-place-statement-move.md`)
  (`issues/fixed/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.md`,
  `issues/fixed/2026-12-14-a-mut-reference-binding-yielded-by-an-arm-is-not-moved.md`). Its neighbours, fixed in
  v0.2.90 (lane `ref-s2`): a nested or an arm's projection call through a live local `&mut` borrow walks its root
  arguments as the direct call does, so it reborrows through the borrow; an annotated reference binding
  `(t : &U) = e` binds the reference as `t := e` does (a `&mut` leaf moves); a projection's `recur(...)` is a
  projection call: `issues/fixed/2026-12-13-a-reference-reached-through-a-live-mut-local-borrow-by-a-nested-or-arm-projection-call-is-e0911.md`,
  `issues/fixed/2026-12-13-an-annotated-reference-binding-of-a-projection-call-is-e0901.md` and
  `issues/fixed/2026-12-14-a-recursive-projection-written-with-recur-is-rejected.md`.
- 2026-12-15 (v0.2.90 lane `p1b1b`, VERDICTS-117): P1b-1b landed. R-ASSIGN takes any expression of reference type:
  `r = t` with `t` a binding that holds a reference VALUE (`t := ident(&y)`, `(s : &T) = f(..)`) is a re-point by move
  whose source is that value (its roots are the binding's, a `&mut` one is moved; codegen stores the pointer,
  `is_repoint_value_source`); `r = e` with `e` a generic result or a reference field's read goes through the same
  hidden `t := e; r = t`. A reference field read bare in a `:=` initializer, or on the right of R-ASSIGN, reads the
  reference the field holds (`field_read_binds_reference`), so `a := s.r` copies the `&T` as `(a : &T) = s.r` does
  (`issues/fixed/2026-11-22-a-shared-reference-field-read-bare-is-e0926-instead-of-a-copy.md`). G-B rows
  `tests/origins/unsound/p1b-repoint-value-*` and `p1b-repoint-field-read-*`, each with its two-statement twin. Not
  taken: a field read as a LEAF of a `cond`/`match`/block chain (R-TAIL decides a chain's leaves before evaluation, and
  a field's type is known only after), which stays the value reading of a mixed chain.
- 2026-12-12 (v0.2.89 lane `p1b`, VERDICTS-117): P1b-1a landed. R-ASSIGN: `r = e` on a reference binding evaluates
  `e` as a `:=` initializer (R-TAIL's leaves registered for a result chain); a call that returns a reference or a
  chain whose every leaf is a reference re-points `r`, evaluated as `{ t := e; r = t }` with a hidden `t`
  (`evaluate_reference_assign`), so the fused spelling has the two-statement spelling's verdict and loans by
  construction. Any other `e` keeps `=`'s path: a value is E0926 kind 1; a reference-typed value R-ASSIGN does not
  take yet (P1b-1b) or a reference parameter on the left gets an E0926 whose help offers no `r.* = …`. G-B rows
  `tests/origins/unsound/p1b-repoint-*`, each negative with its two-statement twin. The fused `m = advance(m)` (P1b-2)
  is E0911 as its two-statement spelling is, by an explicit decision 38 A check of the hidden result.
- 2026-11-09: R3 landed (VERDICTS-23: a specialization keeps the declared shape of its slots). A by-value slot whose
  type becomes a reference at a specialization (`-> T` / `v : T` at `T := &U`) is `ValueSlot(&U)`, a node of its own
  next to the borrow `Reference` slot, so `-> T` is a reference VALUE (a pointer), no longer lowered as a projection,
  and `v : T` is the pointer, no longer a borrowed place. A specialization with such a result rewrites its result
  positions with `rewrite_value_reference_tails`, so `Option(&T).unwrap`'s `.Some(value) => value` reads the payload
  binding as the reference; the decision-24 root rule does not apply to a value. The enum-literal C addresses only a
  place or a recorded lend, not a reference value. Closes `Option(&T).unwrap` (E0601), the result half and the
  by-value-parameter half of the same root
  (`issues/fixed/2026-11-09-option-unwrap-over-a-reference-payload-is-e0601.md`,
  `issues/fixed/2026-11-06-a-generic-result-at-t-reference-is-lowered-as-a-projection.md`,
  `issues/fixed/2026-11-07-a-generic-function-storing-a-by-value-reference-parameter-emits-invalid-c.md`).
- 2026-11-09: O-6's audit half landed. `YO_AUDIT_ORIGIN_TOTALITY` reports every origin-carrying value a sink stores
  without its origin computed (§6 G-E, "as built"), and `scripts/check-origin-sinks.sh` is the grep gate plus
  `--totality`. Both run in the new `origins-corpus` CI job, with the corpus `today` set and G-B; the count over
  `./src`, `./std`, the corpus and the reference tests is 0. The audit's first run found two S1 holes on develop and
  the v0.2.76 seed, both at the call-argument sink and both heap-use-after-free under ASan. First, a call's result
  type kept its callee's origin names (`_mk(&y)` typed `_H(a)`), and `lend_through` compared spelled names, so a
  caller local named `a` captured them. A user call's result now has those origins elided, and an elided position is
  judged by `origin_of`
  (`issues/fixed/2026-11-09-a-call-results-type-keeps-its-callees-origin-names.md`). Second, a method call skipped
  `lend_through` altogether (`issues/fixed/2026-11-09-a-method-call-skips-lend-through.md`, fixed in the stacked
  follow-up). The deletions were measured, and none of the four listed items is dead as the code stands. `is_ref`
  is the C representation (a `x : &T` parameter is passed by value unless the callee is a projection), and
  `is_imm_borrow` also marks a by-value re-bind. `g_reference_reads` is not the ExprInfo type since P3: `r`
  (`r : &i32`) and `rr.*` (`rr : &&i32`) at one `&i32` slot are both typed `&i32`, and only the first one's C is a
  place whose address the consumer takes. The step pin is a runtime Rc count that codegen declares, and P1 keeps it.
  `is_flowable_expr` is the only rule that rejects an `Allocator` handle escaping its scope, and a handle carries no
  origin; the rest of `flowability.yo` is decision 28's handle and container rules, which the plan keeps. With each
  rule disabled in turn, the `yo check` verdicts of the first 160 `tests/*.test.yo` files did not change, except that
  removing `origin_of`'s shallow walk broke `borrow_spelling`. `yo check` evaluates only module-level expectations,
  not a `test(...)` body's, so this measures less than the rules reject: the `Allocator` rule had no module-level pin,
  and `allocator_parameter.test.yo` now has one.

- 2026-12-18 (v0.2.91 lane `v91-closures`, VERDICTS-59 decision 11): P4-0 landed. A capture-list closure bound to a
  name (or by a `match` arm pattern) registers each `&`/`&mut` capture in `g_local_borrows` through `bind` /
  `bind_join` and `local_borrow_register_match_place` (`type_holds_closure_loans`, `capture_borrow_origin`), with
  `local_borrow_range_of(…, to_scope_end : type_reaches_user_drop(capture record))`: the loan lasts to the
  closure's last use (its last call), or to its scope end when the capture record's type reaches a user `Drop`
  that reads the root (O-4). `_CaptureFreeze`, `g_capture_freezes`, `check_capture_freeze_access`,
  `capture_freeze_access*`, `capture_freezes_active`, `CaptureFreezeConflict`, `capture_freeze_conflict`,
  `raise_capture_freeze_conflict`, `_capture_path_overlaps` and `_d3_capture_conflict` are deleted; a conflicting
  access is E0911 ("`g` borrows `s` with `&mut` and is still live …"). Rows: `tests/origins/unsound/p4-0-*` (two
  positive controls run under ASan by G-B and seven must-stay-rejected shapes), `closure-mut-capture-last-use`
  (`tests/origins/corpus.tsv` `today` = accept; its `parity` row in `tests/origins/rust/DIVERGENCES.tsv` is
  deleted), `tests/closure-capture-list.test.yo`. Issue C14 moved to `issues/fixed/`.


- 2026-12-20 (v0.2.91 lane `v91-closures`, VERDICTS-93 §4.2–4.3): P4-1 landed. A closure holding capture-list borrows fills a
  by-value callable or type-variable slot (`Impl(FnOnce(...))`, `Impl(Fn(...))`, `generic(F : Type)`) that carries no
  `Escapable` or `Send` bound: `consume_argument_for_parameter` skips its blanket second-class move rejection for it
  (`_slot_closure_loan_bound_name` names the bound for the message), and the two call sites pass the declared slot. A
  generic type constructor stores such a value in a field declared over a type variable (`IterMap(Self, B, F)`) but not
  one whose declared field is a closure's bound `Impl` identity (`type_mentions_impl_fn_or_future`). A closure result is
  judged by the return rule (`reject_second_class_return` returns Ok for `type_holds_closure_loans`, `return_check`
  enters on it): E0912 for a local root, E0923 for a spelled result outside its origins; a returned closure over a `&T`
  parameter is judged at the caller's call (`note_second_class_binding` re-roots a callee-scoped record by
  `origin_of(rhs)`, and R-CALL recurses into by-value closure-loan arguments). `origin_of`'s R-CALL keeps a closure-loan
  result's capture-record places (`capture_borrow_origin` in the caller's scope), and a by-value capture of a value whose
  type holds closure loans records its borrow record in the wrapper's capture record (`anonymous-function.yo`, listed and
  implicit). Holder-root lookup at an atom (`_holder_roots_into` / `_holder_roots_named_into` /
  `local_borrow_joins_clear`) compares the binding's declaration identity, not name and module, so a caller local named
  like a callee parameter cannot steal its origin (S1 issue fixed). A `&T` parameter of a function whose result is a
  non-future `Impl(...)` is pointer-passed (`_result_may_point_into_params`), so a returned closure's copy of it holds the
  caller's pointer, not the address of the callee's by-value copy (S1 stack-use-after-return, fixed); it needs the
  specialized re-bind of a pointer-passed `&Impl(Fn(...))` parameter to stay a pointer (an S1 on develop, fixed on its own
  branch `fix/closure-param-loan-result` and merged here). Rows: `tests/origins/unsound/p4-1-*` (six positive
  controls under ASan and eight rejections: E0911 ×2, E0912 ×2, E0910, E0909 ×3), `tests/closure-capture-list.test.yo`
  and `tests/ref-field-borrow.test.yo` flipped where the rule changed.

- 2026-12-22 (v0.2.92 lane `v0292/arg-exclusive-calls`): decision 28 sees a `&mut` lend that a later argument makes
  without the marker. `_find_lent_place_access` and `_find_value_loan_access` count a `&mut` reference passed whole
  (`_is_bare_mut_lend`: a place at a `&mut` slot, or a `&mut` reference the call's value carries on) and a block's
  `y := &mut place` (`_mut_borrow_binding_place`). Before, `x.xs(usize(0)).n(inner(x))` passed `yo check` and read freed
  memory. The two-phase shape `f(ctx, g(ctx))` is E0910 in both spellings; a census found ten in `src/`, none in `std/` and
  eleven in the two corpus models under `tests/`. Rows: `tests/origins/unsound/arg-excl-*` (18 E0910, one accept). Issue moved to `issues/fixed/`.
  Found beside it: a call's `&T` result written as a tuple element (below).
- 2026-12-22: the audit of the checker (VERDICTS-130), step A0. P16 and P1b-2's row are corrected: Yo accepts NLL's
  problem case #3 and is short of NLL on kills and on liveness along the paths. Nine programs and their twins join G-C's
  ledger: five kind `polonius` (`tests/origins/unsound/polonius-*`, `// expect: accept`, run under ASan) and four kind
  `parity` (`tests/origins/corpus/`, `expect` ACCEPT, `today` E0911), among them `repoint-call-mut-self-derived`, which
  P1b-2's row had named before it existed.
- 2026-12-23: a literal's elements are checked as a call's arguments are. `check_literal_element_loans` runs decision 28's
  walk over a tuple, array or record literal: `(s.as_str(), clear(&mut s))` was a use after free and is E0910 (v0.2.92,
  rows `tests/origins/unsound/literal-later-*`). On top of it a call's `&T` result at an element of reference type is the
  reference in C too (v0.2.93, rows `typed-literal-*`).
