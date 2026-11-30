# VERDICTS-31 — the plan: a complete borrow checker and Rust-parity expressiveness for origins

**Binding, 2026-11-07.** Follow-up to VERDICTS-30 on the maintainer's goals: "the same expressiveness as Rust" and "a borrow checker that is complete, without holes". Read against origin/develop `142a2f972`, the same documents as VERDICTS-30, and additionally `src/types/definitions.yo` (`OriginSet(places : SharedList(String), is_elided)`, `FuncMeta.origin_labels`, `FutureTraitT.origin`), `src/expr_info.yo` (no origin field today; `origin_type` is the pre-conversion type, unrelated), `src/evaluator/utils.yo` (`freeze_origin_carrying_binding` → `origin_carrying_value_roots(rhs)` → `local_borrow_register`; the `local_borrow_*` API, 40 entry points; `reject_second_class_return`, `note_second_class_binding`), `std/prelude.yo` (`Iterator :: trait(Item : Type, next : fn(self : &mut Self) -> Option(Self.Item))`, `Index :: (fn(comptime(Idx) : Type) -> comptime(Trait))`), `std/thread.yo` (`spawn : fn(sink(cb) : Impl(FnOnce(io : Io) -> T, Send)) -> Self`, no scope). No repository edit; no new probes were needed beyond `probe-30/` (every claim below is either VERDICTS-30's measured fact or a design position).

Standing preferences applied: the exact model over patches; migration cost and compatibility are not arguments; breadth and a slip are acceptable; explicit beats cheap.

---

## 0. Summary of the positions

1. **"Complete" is defined as a totality property of ONE enforcement point:** every expression of a type that carries an origin has a computed origin set (`ExprInfo.origin`), every place access is checked by one function against the loan table, every binding/write/lend registers through one function, and every lowering's obligation is to route its values through those functions. Completeness is then checkable mechanically (a totality audit that aborts on a missing set) and empirically (the corpus `target` set, an ASan must-reject directory, a rustc differential corpus, and a generator). All five gates are adopted; §1.5 says how they run.
2. **Every one of the nine "strictly less" shapes gets an exact Yo design that matches Rust**, except two where Yo deliberately differs and the maintainer must approve: no deref coercion (`&&T → &T` is written `r.*`'s reborrow, never implicit) and no `'a: 'b` outlives between abstract origins beyond subset-into-union (Rust's shape is the same relation; the difference is spelling). Five further Rust shapes are checked and found at parity already or covered by the nine. None of the parity items reopens a hole once the architecture of §1 is in; three of them (closures first-class, `&x` as an expression, re-point widening) are UNSAFE to land before it and are ordered after it.
3. **H1–H8, L1 and the ICE are closed by six PRs (O-1…O-6)** that build the architecture and delete the syntactic registries; O-1 and O-2 (which close H1, H3, H4, H5, H7, H8 — the six holes reachable through N2b's inline composites, shipped in v0.2.74) **hold v0.2.76's cut**, bounded to 2026-11-14, with an exact narrower wall as the fallback if they are not in final gates by 2026-11-13. O-3…O-6 land in v0.2.77 before G2.
4. **Parity extends the campaign by one release** (new schedule decision 33): v0.2.77 takes the re-point widening, `&x` as an expression, `&&T`/`&mut &T`, two-phase with a named `&`, the `ctl` result fix and first-class closures (N2d/N2e, already planned); v0.2.78 takes `Rc(&T)` propagation and the lending-iterator trait; v0.2.79 takes scoped threads (a parallelism-runtime design the maintainer approves separately) and the differential/generator gates as permanent CI. The completeness gates G-A, G-B and G-E are CI from v0.2.76.
5. **Plan text** is in §5 (a new `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`, the `REFERENCES_AND_ORIGINS.md` and `VALUES_BY_DEFAULT.md` amendments, the schedule rows and §5f decisions 32–33) and the **issue list** in §6 (16 entries).

---

## 1. The completeness model

### 1.1 Definitions and invariants

- A **place** is a path: a local, a parameter, a module-level binding, or one of those followed by field steps, a `.*` through a reference or `Box`, an `Rc`/`Arc` deref, or an index/range projection. Two places overlap iff one is a prefix of the other (decision 18, 28); below an `Rc`/`Arc` deref the cell is the unit; index places on one root overlap conservatively.
- An **origin** is a set of entries `(place, mode)`, mode ∈ {`&`, `&mut`} (VERDICTS-18 §B: the mode comes from the reference that put the place in). An abstract origin parameter `p` is an opaque entry substituted at application (O3 step 1). The empty origin ∅ (`static`) is the set with no entries. The representation on develop (`OriginSet(places : SharedList(String))`) gains the mode per entry and ground place PATHS (today's `LocalBorrowPlace` text) beside parameter names.
- A **loan** is `(holder, origin, live range)`: a binding or a hidden statement temporary holds an origin for a live range (decision 18's last-use range, extended to the scope-end drop when the holder's type reaches a user `Drop`, O3; a loop keeps it live for the whole loop).
- **I0 (well-formedness).** No binding's origin contains its own place; no type names its own fields (O1).
- **I1 (validity).** At every program point, for every live loan and every entry `(q, m)` in its origin, the owner of `q` is alive, `q` has not been moved, and `q` has not been written or dropped since the loan began unless through a `&mut` reference whose origin contains `q`.
- **I2 (exclusivity).** For every live loan with an entry `(q, &mut)`, no other live loan has an entry overlapping `q`, and every access to a place overlapping `q` during the live range goes through a reference whose origin derives from that loan (a reborrow). For `(q, &)`: no live `&mut` entry overlaps `q`, and no write, move or drop of a place overlapping `q` occurs.
- "**`&` means unchanged**" (§3.10) is the corollary of I2 for `&` entries, and is what the verifier's alias reasoning consumes.

### 1.2 The architecture: one origin per expression, five functions

**The record.** `ExprInfo.origin : Option(TypeValue)` — an `OriginSet` with `(place, mode)` entries — is filled for every expression whose type carries an origin (`type_carries_origin`), by the evaluator, bottom-up, at the one place each node is typed. `.None` on such an expression is a compiler error (E13xx "origin not computed"), never a silent empty set: that is the totality check of §1.5 G-E.

**The computation `origin_of(e)`** (the design's rules restated per node; every rule is already in O1–O10, decisions 18/24/25/26/28/35/37/38):

| Rule | Node | `origin_of` |
| --- | --- | --- |
| R-LEND | `&place`, `&mut place` | `{(place, mode)}`; a temporary operand is a hidden statement local (R-TEMP) |
| R-READ | a reference binding read as a reference value (R1's positions) | the binding's slot origin (its elided origin is the binding's own place for a lend `r := &x`: `{(x, &)}` — VERDICTS-23's `reference_binding_read_type`) |
| R-DEREF | `r.*` as a place | the place `r.*`; `&r.*` is a reborrow: `origin_of(r)` ∪ `{(r, &)}` when `r` is reached through a `&` path and holds `&mut` (O3 reborrow), else `origin_of(r)` |
| R-FIELD | `e.f` where `f`'s type carries an origin | the composite's entries restricted to the field's origin parameters, substituted (N1e-2a) |
| R-COMP | a constructor, tuple, array, enum payload, record literal | the union of the components' origins |
| R-ARM | `match`, `cond`, a block tail, `return(e)` targets of one function | the union over the arms (decision 38 A "borrow sets join"); the arm bindings of a borrowed scrutinee carry the scrutinee's origin (decision 26) |
| R-CALL | a call `f(args)` or method call | the callee's declared result origin (spelled, or O2's elided union of the reference-holding parameters) with each parameter name substituted by `origin_of(arg)` — O3 step 1. A projection is this rule with the result origin naming the lent parameter |
| R-CLOSURE-LIT | a closure literal | the union of its captures' origins (a `&`/`&mut` capture is R-LEND of the captured place; a by-value capture of an origin-carrying value is its origin) |
| R-CLOSURE-CALL | `c(args)` | R-CALL over the closure's signature: `Fn` lends `c` `&`, `FnMut` lends `c` `&mut`, `FnOnce` moves `c`; the result origin's elided default is the union of `c`'s own entry and the parameters' per-call origins — so a `&mut` capture returned is `&mut(T, c)` and two live results of one `FnMut` are the ordinary E0911 on `c` (decision 37) |
| R-ASYNC | an `io.async` literal | the union of its captures' origins (N3-1's stamp); `io.await(f)` is a consuming call of `f` |
| R-CTL | a `ctl` operation call | R-CALL over the operation's signature; a handler's `return(e)` is checked as the operation's result (O7); a handler body names no runtime local of the installer (the rule §5.2 states) |
| R-GLOBAL | a lend of an unmarked module-level binding | ∅ (decision 47; `static`); of a `mut(G)` binding: `{(G, mode)}` with decision 18 rule 3 at the access |
| R-COPY | a `Copy` read or a move of an origin-carrying value | the same origin (route 3) |
| R-NONE | an expression whose type carries no origin | no set (not `.None` — the type says so) |

**The five functions** (the only entry points; everything else in `local_borrow_*` becomes an implementation detail of these or is deleted):

1. `origin_of(e)` above.
2. `bind(holder, origin, range)` — registers one loan per entry. Called at `:=`, at `=` (the holder's set becomes the join over reaching definitions, including the loop back edge), at a destructuring, at a `match`/`for` arm binding, at a parameter binding of a closure/async body (rigid entries), at a hidden statement temporary (R-TEMP).
3. `access(place, kind)` — `kind` ∈ {read, write, move, drop, lend-`&`, lend-`&mut`}; checks every live loan's entries against `place` by overlap and mode, E0911 (by a binding) or E0910 (by a call's argument set, decision 28). Called from every place read, write, move, drop, lend, receiver and argument evaluation — one call site per node kind, listed in §1.4.
4. `lend_through(param_slot, arg)` — at a call: substitutes the callee's origin parameters from the arguments; an origin reached through a `&mut` pointee, a `RefCell` payload or a `&mut` capture unifies EXACTLY (O3-3); a flow-inferred set on the caller's side is an inference variable solved by the unification and written back to the holder after the call (§7 "flow inference at a `&mut` lend"); a spelled set that fails the subset check is E0923 at the argument. This is the one place O3 steps 1 and 3 are applied; it covers free functions, methods, closure calls, `Dyn` dispatch, `ctl` operations and `io.async` captures alike because they all go through R-CALL.
5. `return_check(origin)` — at `return(e)` and the body tail: every entry names an origin parameter or a reference-typed parameter's place (O3 return rule; E0912 for a local, E0923 for a parameter the spelled result does not name); inside a closure/async literal the parameters' per-call origins and the body's locals are rejected, the captures' origins are accepted (they outlive the value).

**Liveness** is decision 18's, computed once per holder from `bind`'s range; a holder whose type reaches a user `Drop` (transitively through fields, payloads, elements and cells — §5.2 D1) is live to its scope-end drop.

**What this deletes:** `origin_carrying_value_roots` and the T9 lend records (`calls/helper.yo:994–1085`, `utils.yo:8468–8694`), `local_borrow_may_bind_projection_stmt`'s look-ahead, the closure half of `g_capture_borrows` and `type_carries_origin`'s registry walk, `note_second_class_binding`/`reject_second_class_return`/`second_class_slot` (the second-class caste becomes `return_check` + `Escapable`), the three binding flags (`is_ref`, `is_imm_borrow`, `is_borrow_match_binding` — the slot type says it), `g_reference_reads` (the read rule's verdict is the ExprInfo type), `g_local_borrow_step_pins` (decision 25's pins become entries with an `Rc`-deref flag). `src/types/flowability.yo` (1,476 lines, the pre-origin `_reject_if_container_reachable` machinery) is reduced to the `Rc`-path marks of decision 28.

### 1.3 The soundness argument over the architecture

By induction over program points, assuming I0–I2 hold before each node:

- **Creation (R-LEND, R-GLOBAL):** a new loan's entries name a place that exists at the lend and is checked by `access(place, lend-mode)` against every live loan — I2 holds for the new loan at creation; I1 holds because the place is alive now and every later write/move/drop/`&mut`-lend of it calls `access`, which sees this loan while it is live.
- **Propagation (R-COMP, R-ARM, R-FIELD, R-COPY, R-DEREF):** an origin is never smaller than its sources' union, so a value's loans cover every loan of every value it was built from; a reborrow through a `&` path adds the path's holder (the holder stays frozen). Over-approximation preserves I1/I2 (an extra entry only rejects more).
- **Calls (R-CALL, `lend_through`):** the callee's body was checked once per type instantiation with its origin parameters rigid (O1), so its result's entries are a subset of what its signature names; substitution maps those to the caller's argument origins, which are live loans by the argument `access` checks (decision 28's call-scoped lends). Exact unification through a `&mut` pointee means a callee cannot store a wider origin than the caller's holder declares (O3-3; this is H1/H4's rule); a flow-inferred holder's set is widened to the solved value, so a later access to the widened places is checked (§7's rule).
- **Binding (`bind`):** a holder's loans are the join over reaching definitions (loops to a fixpoint); its live range ends at the last use, or at the drop for a `Drop`-reaching type — so a root's scope-end drop before that drop is an `access(root, drop)` conflict (H6's rule).
- **Return (`return_check`):** a result names only places the caller owns (parameters' lent places, origin parameters), so the caller's loans, created by R-CALL, name places alive in the caller's frame (route 1).
- **Closures/async/handlers:** a literal's parameters are rigid per-call origins and its captures are loans held by the closure value (R-CLOSURE-LIT); a store from a parameter into a capture or another parameter fails `lend_through`'s exact unification (H2's rule); a call of the value is a method call with the receiver lent in the trait's mode (decision 37), so results that derive from `&mut` captures carry the receiver's entry (I2 by the ordinary E0911 on the closure binding).
- **Cells and sharing (O9):** an entry through an `Rc` deref names the handle's place; the handle is frozen, so the count never reaches zero while the loan lives; `RefCell` payload borrows go through guards whose place is the entry. **No-origin positions (O4/O10):** `Escapable` is structural; a value with entries never crosses them.
- **Completeness** (the new claim): because every node of an origin-carrying type has a set (G-E), every loan is in the table (`bind` is the only registrar), and every access of the kinds in I1/I2 calls `access` (§1.4's table is the exhaustive list, enforced by G-E's grep gate), there is no program point where a loan exists that the checker does not know, or an access the checker does not see. The eight holes of VERDICTS-30 were each a value whose set was not computed (H3, H5, H7, H8, L1), a lend whose unification was not applied (H1, H4, H2), or a liveness not extended (H6): each is a missing call to one of the five functions, which is what the totality audit catches.

### 1.4 Every lowering's obligation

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
| temporaries | R-TEMP: a hidden statement local; `bind`'s range is the statement (or the block under §5.2's extension rule) | `holder-from-temporary` (new), `p58b`'s projection form |
| `addr_of`, raw pointers, `unsafe` | out of the model: `addr_of(p)` is `access(p, lend-&)` for the statement and nothing after (the known S3 stays unsafe-only) | `issues/2026-10-25-a-local-borrow-laundered-into-addr-of…` |

### 1.5 "Done": the gates, and how they run

Adopt all five. "Done" for a release means G-A, G-B and G-E green on the tip, G-C with an empty unexplained-divergence list, and G-D having run at least one nightly without a new counterexample.

- **G-A — the corpus `target` set as a Tier-1 gate.** `PHASES="N1 N2 N3" YO=<tree binary> bash scripts/origins-corpus.sh target` (about 5 min, one core) is Tier 1 for any PR touching `src/evaluator/utils.yo`, `calls/function.yo`, `calls/helper.yo`, `memory_safety.yo`, `exprs/match.yo`, `exprs/begin.yo`, `values/anonymous_function.yo`, `codegen/exprs/async.yo` or `expr.yo`'s desugars. In CI it is a job `origins-corpus` in `test.yml` (one runner, the tree binary from the build job), in `merge-gate`'s `needs:`. The manifest gains the ~14 new rows of §3 and §6 and the `today` column is re-recorded once (VERDICTS-30 §2.2 item 8).
- **G-B — `tests/origins/unsound/`, the ASan must-reject directory.** Every S1 hole's program (the `h*` and `p59`/`p60` probes with heap payloads) lives there with a header `// expect: E09xx`. The runner (`scripts/origins-unsound.sh`): `yo check` must FAIL with the expected code; if it passes, the program is compiled with `--sanitize address --allocator system` and run — a UAF/ICE is reported beside the missing rejection, so a regression is never silent. Positive controls (the same shapes with the write after the last use) are compiled and run under ASan too. CI: inside the `origins-corpus` job (about 3 min more). Tier 1 for the same files as G-A.
- **G-C — the rustc differential corpus.** Each corpus row gains a `.rs` twin in `tests/origins/rust/` where the models coincide (holders, lends, calls, arms, closures, drops; NOT `Rc` handle origins, effects, async, `mut(G)` lends, `.*`-only reads). `scripts/origins-diff-rustc.sh` runs `rustc --edition 2021 --emit=metadata` on each twin and compares accept/reject with the Yo verdict; `tests/origins/rust/DIVERGENCES.tsv` lists every row where the verdicts differ with its reason (an over-freeze Yo accepts as a design position, a shape Yo rejects pending a parity item, Polonius cases Rust rejects). An unexplained divergence fails the job. Rust is the oracle only where the design says the models coincide — the file states that. CI: a job `origins-rustc-diff` on the Linux runner with rustc pinned (the version in `rust-toolchain`-style pin, `1.97`), weekly on `develop` plus on any PR that edits `tests/origins/`. Not Tier 1.
- **G-D — a generator of borrow programs.** An enumerative generator (`scripts/origins-gen.py`, Python, ~400 lines) over a grammar of: 2–3 roots (`i32`, `String`, `Rc(X)`), holders (`Option(&T)`, a 1-field `H(p)`, a 2-field `S(p)`, `Box`), creation sites (lend, constructor, arm, call result, closure call, `for` element, projection), sinks (`:=`, `=`, place write, `&mut`-lend to a `store`/`put`, capture store), an invalidating event (write, reassign, drop, scope end, growth, `Rc` reassign), and a read-after. It emits the Yo program AND its rustc twin from one template; for each: Yo's verdict, rustc's verdict, and when Yo accepts, an ASan run. A disagreement or a UAF is minimized by dropping template dimensions and written to `tests/origins/gen-findings/` as a candidate corpus row. Budget: 10 minutes nightly (a few hundred programs), `YO_GEN_SEED` for reproduction. CI: a scheduled workflow `origins-generator.yml` on `develop`, nightly, with the findings directory as an artifact and an issue opened by the workflow on a new finding. Not Tier 1; the finding becomes a corpus row (G-A/G-B) by a PR.
- **G-E — the totality and sink audit.** Two mechanical checks, both Tier 1 for the files of G-A and both in the `origins-corpus` job: (1) `YO_AUDIT_ORIGIN_TOTALITY=1 yo check` over `./src`, `./std`, `tests/origins/corpus` and the language tests that name a reference (the `ref_*`, `local_borrows`, `impl_ref`, `origin_*`, `for_macro_borrow*`, `async_await` files): the evaluator aborts on any node whose type carries an origin and whose `ExprInfo.origin` is `.None`, and on any `bind`/`access` reached with a `.None` set; the count must be 0. (2) `scripts/check-origin-sinks.sh`: a grep gate that the only callers of `local_borrow_register` are `bind`, the only callers of the conflict check are `access`, and that every node-kind file in §1.4's table calls `access`/`bind`/`lend_through` at least once (a table in the script, one line per lowering). Adding a lowering means adding its line.

How a hole found later is handled: it is a G-B program first (failing), then a corpus row, then the fix; never a fix without the row. This is the "corpus before rules" discipline of N0 applied to every bug.

---

## 2. Rust-parity expressiveness

For each shape: the exact Yo design (binding unless marked "position — maintainer approves"), dependencies, tests, seed gate. The architecture of §1 is "A" below.

| # | Shape | Yo design | Depends on | Tests | Seed gate |
| --- | --- | --- | --- | --- | --- |
| P1 | **re-point to any place** (`r = &y` for an unrelated `y`) | Decision 25 is widened: `r = &place` re-points a `mut(r)` reference binding to ANY place of the binding's pointee type; `r`'s loan set becomes the join over reaching definitions (R-ARM/`bind` on `=`), so after `{ y := …; r = &y; }` the use of `r` conflicts at `y`'s drop (E0911). Decision 25's "reached from `cur`" survives only as the rule for a path through an `Rc` deref (the step pin: the new target's cell is pinned while the old one is released) — the restriction was for the pins, not for soundness. A re-point while a borrow derived from `r`'s current target lives stays E0911 (decision 38 A). | A (join on `=`) | `repoint-unrelated-then-use` (neg, E0911 at the inner drop), `repoint-unrelated-control` (pos), `repoint-through-rc` (pos, pins) | no |
| P2 | **`&x` as an expression** (arm tail, tuple/array component, block tail, `:=` initializer of a composite, argument of a non-reference generic slot) | `&place`/`&mut place` is an expression of type `&(T, place)` wherever a value may stand; R-LEND gives its origin; the "not an expression of its own" rejection is deleted. A `&temporary` operand is a hidden statement local (R-TEMP) and, in a `:=` initializer's extending positions (the initializer itself, a constructor field, a tuple/array component, an arm tail of the initializer), a hidden BLOCK local — Rust's temporary lifetime extension, §7's position adopted. Elsewhere it dies with the statement, and a loan that outlives it is E0912-class naming the temporary (the existing projection message, `p58b`). | A; the statement-end temporary drop (the open S2) lands with or after this | `cond-arm-lend` (pos), `tuple-of-lends` (pos) + the write-after (neg), `lend-of-temporary-extended` (pos: `h := H(x)(r : &make())` reads after the statement), `lend-of-temporary-in-call-result` (neg: `h := mk(&make())`) | no |
| P3 | **`&&T`, `&mut &T`** | `&r` on a reference binding is `&&(T, …)` with origin `{(r, &)}`; `&mut r` on a `mut(r)` binding is `&mut &T` with `{(r, &mut)}`; VERDICTS-13 §11's E0926 kind 2 is deleted (it was a guard for the retype, which landed). Parameters `a : &mut &(T, p)` are accepted (the "arrives with references as binding types" wall is deleted), with `lend_through` unifying `p` exactly through the `&mut` pointee and a flow-inferred `ra` widening (the corpus's `swap-*` rows). **Deliberate difference (position — maintainer approves):** NO deref coercion. Passing `&r` to a `&T` slot is a type error naming `r`; the reborrow is spelled `&r.*`; R-PROBE's deref steps reach methods through `&&T` as VERDICTS-25 Q2 states. Rust coerces `&&T → &T` at coercion sites; Yo's "nothing coerces" (decision 43) keeps every lend visible, which is the maintainer's explicit-over-cheap preference and costs nothing in expressiveness (one `.*`). | A; N1e-2b (landed) | `swap-inferred-locals`, `swap-declared-union`, `swap-different-origins` (the three existing rows go green), `ref-of-ref-slot-mismatch` (neg, type error naming `r.*`), `ref-of-ref-method` (pos: `(&r).len()`) | no |
| P4 | **first-class closures** (returned, stored, passed by value, `Dyn(Fn, p)`) | Decision 38 A's second-class caste is deleted: a closure is an origin-carrying value whose origin is R-CLOSURE-LIT; it may be returned under `return_check` (captures' origins must name parameters or origin parameters — a closure capturing `&x` of a local cannot be returned, one capturing a `&T` parameter can, as Rust), stored in any composite (N2b), placed in `Box`/`RefCell` (N2d) and `Dyn(Fn(...), p)` with the captures' origins ⊆ `p` (N2d, `Dyn(Fn(...))` = ∅ = `Escapable` payload), captured by another closure, and passed BY VALUE to `Impl(FnOnce(...))`/`Impl(Fn(...))` slots (the by-value `FnOnce` slot VERDICTS-28 deferred with `sink`'s deletion becomes ordinary: the slot takes an origin-carrying value like any `v : T`). Decision 38 B (a value carrying a `&mut` borrow is lent exclusively) is R-CALL's argument rule, unchanged. Returning a `&` capture: allowed, origin = the capture's (Rust: allowed). Returning a `&mut` capture from a `FnMut` body: allowed with origin `{(c, &mut)}` through the receiver (R-CLOSURE-CALL) — Yo is more permissive than Rust here and sound by exclusivity (the plan says so, §5.2). The closure half of `g_capture_borrows` and `fn_slot_admits_capture_fnmut` are deleted. | A (O-3); N2d/N2e (cells and `Dyn(Trait, p)`, planned); `sink` deletion (v0.2.77) for the by-value `FnOnce` slot | `closure-returned-over-param` (pos), `closure-returned-over-local` (neg E0912), `closure-in-option` (pos + write-after neg), `closure-in-dyn-with-origin` (pos), `closure-in-dyn-escapable` (neg E0909), `closure-fnonce-by-value` (pos), the existing `closure-*` rows | **yes** for std's use of by-value `FnOnce` slots (G1 rewrote slots to `&mut Impl(FnMut)`; a later std PR may switch call-once slots back to by-value `Impl(FnOnce)` once a seed carries P4 — optional, not a campaign item) |
| P5 | **`Rc<&T>`** (`Rc(&(T, p))`, `Arc(&(T, p))`) | §6's row, as designed: `Rc(T)`/`Arc(T)` propagate `T`'s origins (the cell is `Escapable` iff `T` is; `Send` iff `T` is `Send` and carries no origin — a borrowed payload never crosses a thread except under P6's scope); the `where(T <: Escapable)` on the payload parameter is deleted; `h.*` carries flowability (a read through the handle yields `T`'s origins, O9's handle entry added); `Rc.get_mut`/`make_mut`/`try_unwrap` need nothing new. The collector reason is gone (W6b). | A; N2d (cell payloads carry origins) | `rc-of-ref-holder` flips to positive, `rc-ref-root-written` (neg E0911 through the handle), `rc-ref-send` (neg: `io.spawn` of a task holding `Rc(&T)` — also non-`Send` by `Rc` itself), `arc-ref-scope` (pos under P6) | no (std deletes one `where` line; Gen B trivially) |
| P6 | **scoped threads** (`thread::scope`) — **position, maintainer approves** (a parallelism-runtime design) | `Thread.scope(generic(R), body : Impl(FnOnce(s : &Scope(env)) -> R)) -> R` with `Scope :: (fn(comptime(env) : Origin) -> comptime(Type))`; `s.spawn(sink(cb) : Impl(FnOnce(io : Io) -> T, SendIn(env)))` accepts a task whose origin entries are ⊆ `env`, where `env` is the union of the places `body` captures — the `&` entries require `T <: Sync` for their pointee, the `&mut` entries `T <: Send` (O4's rule per entry); `scope` joins every spawned thread before it returns (structural: the handles live in the `Scope` value and its `Drop` joins), so every lent place outlives every thread. Rust's `'scope`/`'env` design exactly. `SendIn(env)` is `Send` relaxed to "no origin entry outside `env`" — a structural marker derived like `Escapable`. Panics in a scoped thread propagate at the join (Rust's rule). | A, P4 (a by-value `FnOnce` task), P5 optional, the `Send`/`Sync`-over-references rows (O4) | `scope-borrow-read` (pos: two threads read a local `ArrayList`), `scope-borrow-mut-disjoint` (pos: `split_at_mut` halves), `scope-borrow-mut-overlap` (neg E0911), `scope-escape` (neg: a handle stored outside the scope — E0909), `scope-rc` (neg: `Rc` is not `Sync`) | **yes** (new std API + marker; Gen A compiler, Gen B std) |
| P7 | **lending iterators through a trait (GAT)** | A trait member may be a comptime function over `Origin`: `LendingIterator :: trait(Item : (fn(comptime(p) : Origin) -> comptime(Type)), next : (fn(generic(p : Origin), self : &mut(Self, p)) -> Option(Self.Item(p))))` — the associated type CONSTRUCTOR of §7, kind `fn(Origin) -> Type`, which Yo's "types are comptime values" already makes expressible once trait members admit that kind. `Iterator` stays non-lending (Rust's split); `impl(&C, IntoIterator)` (G2) is unchanged; a blanket `impl(generic(I), where(I <: Iterator), I, LendingIterator)` is coherent (rule 3) and gives every iterator the lending interface. `Impl(Trait)` results gain an origin argument (`-> Impl(Iterator(Item : &(T, self)))`, the trailing-argument rule of O8) so `impl Iterator<Item = &T> + '_` is spellable. | the trait-member kind extension (evaluator: `Trait` members of kind `fn(Origin) -> Type`; `type_key` ignores origins so no identity change); A | `lending-trait-windows` (pos: `&mut [T]` windows through the trait), `lending-trait-two-items` (neg E0911: two items of one lending `next` held — the lending reading), `iterator-blanket-lending` (pos), `impl-result-origin` (pos + write-after neg) | **yes** (std adds the trait; Gen B) |
| P8 | **`ctl` operations returning references** | No design change: the corpus's `effect-resume-param` positive control is rejected by a type-checker gap (`*(i32)` vs `i32`, the pre-43 internal result form in `ctl` signatures). Fix: `ctl` signatures take `Reference` result slots like `fn` (N1b's retype applied to `ctl`); `return(e)` in a handler goes through `return_check` against the operation's result origin (R-CTL). O7's "may name the operation's own parameters, never the handler's captures" plus the explicit rule that a handler body names no runtime local (§5.2). | A | `effect-resume-param` goes green; `effect-resume-local`, `effect-resume-capture` stay red; `effect-result-holder` (pos: a handler returning `H(key)(r : key)`) | no |
| P9 | **two-phase borrows with a named `&`** (`r := &xs; xs.push(i32(r.len()))`) | Decision 28's two-phase rule, stated for loans not only for by-name places: a `&mut` argument (the receiver included) is RESERVED when evaluated and ACTIVATED when the call begins; between the two, reads of the place by name and through live `&` loans are allowed; a `&` loan whose last use lies inside a later argument of the same call does not conflict with the activation (its range ends before it). A `&` loan used AFTER the call still conflicts (E0911). Rust's two-phase, exactly. | A (ranges per use site) | `two-phase-named-last-use` (pos), `two-phase-named-after` (neg E0911), `two-phase-mut-relend` (neg E0910, unchanged) | no |
| P10 | closures returning references to captured data (`let c = \|\| x;` with `x : &T`) | covered by P4 (R-CLOSURE-LIT/-CALL): allowed with the capture's origin | P4 | `closure-returns-capture` (neg, per-call slot) stays; `closure-returns-capture-own-type` (pos) | no |
| P11 | `impl Trait + 'a` results | covered by P7's `Impl(Trait, p)` trailing origin | P7 | `impl-result-origin` | no |
| P12 | `static S: &str` / references in module-level bindings | `&(T, static)` is `Escapable`, so a module-level binding of a type whose only origin is ∅ is accepted (`S :: "lit"` is `&(str, static)` under decision 49; `R := &G` for an unmarked `G`); any other origin stays E0909 (§7 "Module-level origins": no frame owns the roots). O4's "module-level bindings: no, initially" becomes "only ∅". | decision 49 S1 (`static`), R-GLOBAL | `global-static-ref` (pos), `global-refcell-origin` (neg, unchanged) | no (decision 49's gate) |
| P13 | `where T: 'a` bounds | at parity already: a generic `T` carries its origins structurally; `T: 'static` is `Escapable`; a `Dyn(Trait, p)` payload bound is "`T`'s entries ⊆ `p`", which `lend_through` checks at `dyn(...)`; no spelled bound is needed (modern Rust infers `T: 'a` from well-formedness too) | N2d | `dyn-payload-within-origin` (pos), `dyn-payload-outside-origin` (neg E0923) | no |
| P14 | HRTB linking argument to result (`for<'a> Fn(&'a T) -> &'a U`) | at parity by O2: `Impl(Fn(v : &T) -> &T)` elided links the result to `v`'s per-call origin; a spelled `Fn(v : &(T, q)) -> &(U, q)` with `q` declared in the enclosing `generic(...)` is the explicitly quantified form. Nothing to build; a row pins it. | — | `fn-type-linked-result` (pos: `apply(f, &x)` returns a `&(U, x)`), `fn-type-linked-result-escape` (neg) | no |
| P15 | `Vec<&mut T>` from `iter_mut`, `split_at_mut`, `Cow`, `Entry`, guards, parsers returning remainders, `Box<dyn Trait + 'a>` | designed (§3's table) and scheduled (N2c, N2d, G2, decision 49); no new design | N2c/N2d/G2 | the N2c rows | as scheduled |
| P16 | Polonius-only cases (a conditionally returned `&mut` with a fallback write, "problem case #3") | **deliberate difference, no approval needed:** Rust's NLL rejects them too; Yo's last-use liveness accepts the subset Rust accepts and the row records the divergence in G-C's `DIVERGENCES.tsv` | — | `polonius-case-3` (recorded divergence either way) | no |

**Reverse check — does any parity item reopen a hole?**
- P1 and P2 are UNSAFE before A: a re-point to an inner-scoped local or a `&x` arm tail would be exactly H5/H1-class programs with no join; they land after O-1 and are gated by their negative rows. P2's temporary extension must land with the statement-end drop (L1's ordering constraint), never before it.
- P4 is UNSAFE before O-3 (rigid per-call origins in literal bodies, H2) and before `return_check` covers closure results; it lands after O-3.
- P3's `&mut &T` lends are exactly H1's shape (a flow-inferred reference binding lent `&mut`); they land after O-2's unification.
- P5 needs O9's handle entry on `h.*` reads (R-DEREF through a cell), which O-1 builds; `Rc(&T)` payloads then freeze the root through the handle. P6 needs P5's `Send`-per-entry rule and the structural join; it cannot reopen a hole in the single-threaded checker because a scoped task's entries are checked by `access` in the spawning body like any lend, and the join is a drop of the `Scope` value.
- P7 and P8 add no new loan shapes (a trait-dispatched `next` is R-CALL; a `ctl` result is R-CALL). P9 relaxes a rejection only for a loan whose range provably ends before activation — a range computation A owns. P12 admits only ∅.
- Each parity PR carries its negative rows into G-B so that the shape it enables is also the shape it proves rejected when invalidated.

---

## 3. The fixes for H1–H8, L1 and the ICE, on the architecture

| PR | Builds | Closes | Deletes |
| --- | --- | --- | --- |
| **O-1** `ExprInfo.origin` + R-LEND/R-READ/R-DEREF/R-FIELD/R-COMP/R-ARM/R-CALL/R-COPY + `bind` on `:=`/`=`/destructuring/arm bindings with the join; `access` as the one check; the `for` element and hidden cursor through `bind` | **H3, H5, H7, H8** | `origin_carrying_value_roots`, the T9 lend records, `local_borrow_may_bind_projection_stmt`, `freeze_origin_carrying_binding` (becomes `bind`) |
| **O-2** `lend_through`: O3 step 1 substitution from every argument's `origin_of`, O3-3 exact unification through `&mut` pointees / `RefCell` payloads / `&mut` captures for NAMED composites too, flow-inferred sets as inference variables with write-back after the call; `return_check` over `origin_of` | **H1, H4** (and `store-widen-refcell`, `elided-container-lent-mut*` once N2c opens them) | the per-shape pointee checks (`store-widen-mut-pointee`'s special case), `reject_second_class_return` |
| **O-3** closure and `io.async` literals: parameters `bind` rigid per-call entries, captures R-CLOSURE-LIT, stores checked by `lend_through` against rigid entries; the capture-struct type registration for an origin-carrying captured local (the ICE) | **H2**, the ICE | the closure half of `g_capture_borrows`, `note_second_class_binding`'s closure branch, `fn_slot_admits_capture_fnmut` (if G1 has not already) |
| **O-4** liveness: a holder whose type transitively reaches a user `Drop` is live to its scope-end drop; `access(drop)` at scope end in reverse declaration order sees it | **H6** | — (adds the D1 criterion `type_reaches_user_drop`) |
| **O-5** temporaries: R-TEMP hidden statement locals; `bind` of a holder whose set names a temporary past the statement is rejected (the projection message generalized); then P2's extension rule in the same or the next PR together with the statement-end drop fix | **L1**, the open S2 `issues/2026-11-06-a-borrowed-temporary…` | the projection-only temporary check |
| **O-6** the deletions and the totality audit: the three binding flags, `g_reference_reads`, `g_local_borrow_step_pins` (entries with a deref flag), `flowability.yo` reduced to the `Rc`-path marks; `YO_AUDIT_ORIGIN_TOTALITY`, `check-origin-sinks.sh` | — (G-E) | ~1,500 lines |

Order: O-1 → O-2 → O-3 → O-4 → O-5 → O-6; O-1 and O-2 are one stack (O-2 needs `origin_of`), O-3/O-4 can proceed in parallel after O-1, O-5 after O-1, O-6 last. Each PR adds its corpus rows (G-A) and its G-B programs first (failing), then the code; each is Gen A (rules only reject, no std spelling changes), empty emit-diff over `src/main.yo` except O-3's capture-struct registration (a positive emit change for programs that previously ICE'd) and O-5 (temporary drop placement — the S2's own emit change).

The exact interim if O-1+O-2 are not in final gates by 2026-11-13 (§4): a NARROWER WALL, not a coercion — E0923 "the origin of this value is not computed yet (decision 43 step 3)" at exactly the four shapes whose `origin_of` is missing: a reference-carrying composite as a `match`/`cond`/block arm result, a `&mut` lend of an origin-carrying flow-inferred local to a parameter whose type carries an origin parameter, a constructor argument that is a call returning a reference, and a `for` element stored. It rejects valid programs (the positive controls of those rows) and is deleted by O-1/O-2; it ships no unsound acceptance.

---

## 4. The phased plan

**Should the soundness fixes hold v0.2.76's cut?** Yes, for O-1 and O-2, bounded. v0.2.76 is the last-migrations release and the one the README projects migrate on (stage 2, binding); six of the eight holes are reachable with the inline composites N2b shipped in v0.2.74 and the read rule N1e-2b shipped for this cut, in user code, with no `unsafe`. A known UAF in the headline feature of the release that deletes the migrations is worse than a five-day slip, and the maintainer accepts a slip. Rule: the cut waits for O-1 and O-2 until 2026-11-14; if on 2026-11-13 they are not in final gates, the interim wall PR (one day) lands instead and O-1/O-2 open v0.2.77. The hard gates N1e-2b and P2 are unchanged. O-3…O-6 do not hold the cut (H2's shapes ICE in codegen today, so no binary is produced; H6 and L1 need a user `Drop` or a temporary, narrower).

**Does parity extend the campaign?** Yes: by one release, v0.2.79, recorded as schedule decision 33; the count becomes 11 with decision 49's extension already past v0.2.77.

| Release | Step | Scope | Gates | Seed | Owner profile |
| --- | --- | --- | --- | --- | --- |
| **v0.2.76** (cut waits ≤ 2026-11-14) | O-1 | `ExprInfo.origin`, the computation rules, `bind`/`access`, arms, `for` element, projections in payloads | corpus rows `match-arm-composite`, `cond-arm-composite`, `match-value-arm-composite`, `for-element-stored`, `projection-in-payload`, `tuple-of-lends`; G-B programs h3b/h5c/p59/p60 (reject + the positive twins run clean under ASan); `check ./src`/`./std`; emit-diff empty; `tests/origins/*`, `local_borrows`, `ref_*`, `for_macro_borrow*`, `impl_ref` | none (rules only reject) | compiler (evaluator), 1 agent, ~3 days |
| | O-2 | `lend_through`, O3-3 through named composites, flow write-back, `return_check` | rows `flow-slot-lent-mut`, `flow-slot-lent-mut-loop`, `generic-slot-lent-mut`, `store-widen-named-holder`, `store-widen-covariant-field`, `generic-rigid-origin`; G-B h1r/h4r/p32b; the existing `store-*` rows | none | compiler, same agent, stacked, ~2 days |
| | G-A/G-B/G-E as CI | `origins-corpus` job in `test.yml` + `merge-gate`; `tests/origins/unsound/`; `YO_AUDIT_ORIGIN_TOTALITY` (may report > 0 until O-6 — the gate is "no increase" until then, 0 from O-6) | the job green on the tip | none | tests/CI, ~1 day, parallel |
| | fix-E0908 | reassigning a `mut` holder of a named composite (`p08c`/`p08d`) | a positive test in `reference_read_rule.test.yo` | none | compiler, half a day (G2 blocker) |
| | text | the §5 amendments to the plans; the registry texts of E0911/E0912/E0910 with the `--migrate deref` adoption PR | fmt, `check-issue-refs` | none | docs |
| **v0.2.77** (before G2) | O-3 | closure/async rigid origins, capture-struct registration | rows `closure-param-through-param`, `closure-param-into-capture-inline`, `async-body-local-into-capture`; G-B h2dr/h2/h2b/h2e/p37; `closure_capture_list`, `fn_mut`, `async_await` | none | compiler, ~2 days |
| | O-4 | `Drop`-extended liveness | row `drop-holder-before-root` (+ `drop-order-user-drop`, `drop-order-may-dangle` once N2c); G-B h6b; `move_only` | none | compiler, ~1 day |
| | O-5 | temporaries (R-TEMP) + the statement-end drop + P2's extension rule | rows `holder-from-temporary`, `lend-of-temporary-extended`, `lend-of-temporary-in-call-result`; the S2 issue's test; `move_only`, `rc` | none (emit change in drop placement — an audit of the three `tests/internal` drop files) | compiler, ~2 days |
| | P8 | `ctl` result slots retyped | `effect-resume-param` green, `effect-result-holder`; `algebraic_effects` | none | compiler, ~1 day |
| | P9 | two-phase with a named `&` | `two-phase-*` rows | none | compiler, half a day |
| | P1, P2, P3 | re-point widening, `&x` as an expression, `&&T`/`&mut &T` | their rows (§2) + G-B negatives; `local_borrows`, `ref_binding`, `borrow_spelling`, the `swap-*` corpus rows green | none | compiler, ~3 days total, after O-1/O-2 |
| | P4 (with N2d/N2e) | first-class closures: cells, `Dyn(Fn, p)`, by-value slots; delete `g_capture_borrows` | the `closure-*` rows + §2's six new; `closure_capture_list` rewritten (its "escape:" pins become positive where the escape is now legal and E0912/E0909 where it is not) | the std switch of call-once slots to by-value `FnOnce` is optional Gen B later | compiler + tests, ~4 days, after O-3 |
| | O-6 | deletions + totality 0 | G-E count 0; emit-diff empty; `check ./src` time within 3 % | none | compiler, ~2 days, last in the window |
| | G2, retirement, V5 Gen B, decision 49 S1 | as scheduled; G2's holders are written on O-1/O-2's branch stack and gated by G-B | — | as scheduled | — |
| **v0.2.78** | P5 | `Rc(&T)`/`Arc(&T)` propagation; std deletes the `where` | rows (§2); `rc`, `arc` tests | none | compiler + std (one line), ~2 days |
| | P7 | trait members of kind `fn(Origin) -> Type`; `LendingIterator`; `Impl(Trait, p)` results | rows (§2); `iterator`, `impl_ref` | **yes** (std trait: Gen A compiler v0.2.78, Gen B std v0.2.79) | compiler, ~3 days; std, 1 day |
| | P12 | ∅-only module-level references (with decision 49 S1's `static`) | rows (§2) | decision 49's | compiler, half a day |
| | G-C | the rustc differential corpus + `DIVERGENCES.tsv` + weekly job | the job green with every divergence explained | none | tests/CI, ~2 days |
| | S2/S3/G3, kebab Part C | as scheduled | — | — | — |
| **v0.2.79** (tail) | P6 | scoped threads (after the maintainer's approval of §2 P6) — `Scope(env)`, `SendIn(env)`, `Thread.scope` | rows (§2); `thread` tests under TSan | **yes** (std API; Gen A compiler marker, Gen B std) | compiler + std + runtime, ~5 days |
| | P7 Gen B | `LendingIterator` in std, the blanket impl | `iterator` tests | yes | std, 1 day |
| | G-D | the generator, nightly workflow, findings → rows | one clean nightly | none | tests/CI, ~3 days |
| | close | `BORROW_CHECKER_COMPLETENESS.md` status → "complete: gates G-A…G-E permanent; divergences listed"; `ROADMAP.md` positioning sentence | — | — | docs |

Tier 1 for every O-/P- PR: `check ./src`, `check ./std`, the corpus `target` set, the G-B runner, the test files named in the row, `yo compile src/main.yo --skip-c-compiler`, fmt, `check-issue-refs`. Never the whole `tests/internal`.

---

## 5. Plan-document text, ready to paste

### 5.1 New file `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`

It is a separate file, not a section of `REFERENCES_AND_ORIGINS.md`: that document is the DESIGN (what is accepted and why it is sound); this one is the ENFORCEMENT ARCHITECTURE and the VERIFICATION PROGRAM (how the compiler applies the design once, and how we know), plus the parity schedule. The design document is 1,231 lines with 29 dated corrections and should not grow a second subject.

```markdown
# The borrow checker's completeness: one enforcement point, five gates, Rust parity

**Status: ACTIVE (2026-11-07; VERDICTS-30, VERDICTS-31).** The design of
references and origins is `REFERENCES_AND_ORIGINS.md` (O1–O10). This file
states how the compiler enforces it in ONE place, what "complete, without
holes" means, the gates that prove it, and the Rust-parity items. Nothing
here changes what the design accepts; it changes where the compiler decides.

## 1. Why

VERDICTS-30 (2026-11-06) found eight S1 holes on develop, every one a value
whose origin set the checker never computed, a lend whose unification it
never applied, or a liveness it never extended — while the reference checker
(`tests/origins/model.yo`) rejects all of them. The compiler attached origins
to BINDINGS by syntactic case; the design puts them on TYPES. §4 of the
design ("every lowering is an escape route") predicted the class.

## 2. The invariants

I0 well-formedness (O1), I1 validity, I2 exclusivity — stated in
VERDICTS-31 §1.1, repeated here verbatim. [paste §1.1]

## 3. The architecture

`ExprInfo.origin` on every expression of an origin-carrying type, computed by
the rules R-LEND … R-NONE; five functions — `origin_of`, `bind`, `access`,
`lend_through`, `return_check` — are the only registrar, checker,
substitution and return points. [paste §1.2 with the rule table and the
deletions list]

## 4. The soundness argument over the architecture

[paste §1.3]

## 5. Every lowering's obligation

[paste §1.4's table] A new lowering adds a row here and a line in
`scripts/check-origin-sinks.sh` in the same PR.

## 6. "Done": the five gates

[paste §1.5: G-A corpus target (Tier 1 + CI job `origins-corpus`),
G-B `tests/origins/unsound/` (ASan must-reject), G-C the rustc differential
corpus with `DIVERGENCES.tsv` (weekly), G-D the generator (nightly),
G-E the totality audit and the sink grep (Tier 1).] A hole found later is a
G-B program first, then a corpus row, then the fix — never a fix alone.

## 7. Rust-parity items

[paste §2's table and the reverse check] P3 (no deref coercion) and P16
(Polonius cases) are deliberate differences; P6 (scoped threads) awaits the
maintainer's approval as a parallelism-runtime design.

## 8. Phases

[paste §4's table] O-1/O-2 hold v0.2.76's cut to 2026-11-14 (schedule §5f
decision 32); parity extends the campaign to v0.2.79 (decision 33).

## 9. Status log

- 2026-11-07: written. O-1 … P-7: not started. Totality count on develop
  `142a2f972`: not measured (the knob does not exist yet).
```

### 5.2 Amendments to `plans/backlog/REFERENCES_AND_ORIGINS.md`

- **§4, first row of the cost table** — replace "none — after substitution an origin is a ground set of places; 'do these conflict' is lookup, not constraint solving. Rust's accept problems were artifacts of regions being abstract" with:

  > no INTERPROCEDURAL solving and no outlives lattice: at a call an origin is a ground set of places after substitution, and conflict is lookup. Per body, a flow-inferred set is an inference variable unified at a `&mut` lend (§7), joined at control-flow merges and iterated to a fixpoint over loops — the NLL-sized half, which Yo has as Rust does. The simplification against Rust is one lattice level (outlives becomes subset into a union) and the naming (a parameter's place instead of a region variable), not the per-body analysis. Enforcement is one point: `BORROW_CHECKER_COMPLETENESS.md` §3.

- **O2, the table** — add three rows:

  > | a reference nested in a parameter's type (`xs : &ArrayList(&T)`, a by-value `o : Option(&T)`) | a fresh anonymous origin per `&` occurrence, innermost included (Rust: every elided input lifetime is its own parameter) |
  > | a `ctl` operation's result | as a `fn`'s: the union of the operation's reference-holding parameters; a handler's `return(e)` is checked against it (O7) |
  > | a closure literal bound without a slot (`c := … => …`) | its captures' origins (R-CLOSURE-LIT); its result's origin is R-CLOSURE-CALL's elided default: the closure's own place in the call's receiver mode, union the parameters' per-call origins |

- **O3, "Drops that use no root"** — replace the sentence "std's buffer containers free their buffer without touching the joined roots' referents, so `x`'s scope-end drop after `out`'s last use is not a conflict. A user-written `Drop` on a reference-holding type keeps every root live until the drop." with:

  > A drop uses its roots iff the dropped type reaches, through fields, payloads, elements and cell payloads, a user `Drop` impl on an origin-carrying type (`type_reaches_user_drop`, transitive — Rust's dropck with `#[may_dangle]` on std's containers plus "the element's drop may use `'a`"). Only then is the holder live to its scope-end drop, and a root declared after it conflicts at the root's drop (E0911). `ArrayList(&T)` frees its buffer and uses no root; `ArrayList(H(p))` with a `Drop` on `H` that reads `self.r` uses them all.

- **O3-3** — append after "These two rows are the whole subtyping story — no variance lattice beyond them.":

  > A function type's PARAMETER position (`Impl(Fn(v : &(T, p)))`, `Dyn(Fn(...), q)`'s parameters, a `ctl` operation's parameters, a trait method's parameters under `Dyn(Trait, p)`) is invariant: it never widens. Rust makes it contravariant; invariance is the sound subset of that and needs no third rule (added 2026-11-07, VERDICTS-30 D2).

- **O7, "Effect handlers and `Dyn` dispatch"** — prepend:

  > A `ctl` handler body is a regular function: it names no runtime binding of the installing frame (the evaluator rejects the capture outright), so it holds no loan on the installer's places and cannot alias a place the operation's caller lent. Its `return(e)` is checked as the operation's result (`return_check` against the operation's declared result origin); …

- **§7, "Temporary lifetime extension"** — replace "Position: adopt Rust's rule at decision 18's phase …" with:

  > Adopted 2026-11-07 (VERDICTS-31 P2, O-5): a temporary borrowed in a `:=` initializer's extending positions (the initializer itself, a constructor field, a tuple/array component, an arm tail of the initializer) is a hidden local of the enclosing block; any other borrowed temporary dies with its statement (the statement-end drop of `issues/2026-11-06-a-borrowed-temporary-…`), and a loan that outlives it is rejected naming the temporary. The two land together: the drop fix without the rejection is a use-after-free (`probe-30/p58r`).

- **§3.1, the first table** — the `Rc<&'a T>` row's verdict becomes "**scheduled**, v0.2.78 (VERDICTS-31 P5)"; the `thread::scope` row's "parked on decision 43's trigger 2" becomes "**designed**, VERDICTS-31 P6, v0.2.79 pending the maintainer's approval"; the GAT row's verdict becomes "**designed**, VERDICTS-31 P7 (a trait member of kind `fn(Origin) -> Type`), v0.2.78". Add rows: "`let r = if c { &x } else { &y }`" → "`&x` as an expression, VERDICTS-31 P2, v0.2.77"; "`r = &y` for any `y`" → "decision 25 widened, P1, v0.2.77"; "`&&T`, `swap(&mut a, &mut b)` on references" → "P3, v0.2.77, without deref coercion"; "`v.push(r.len())` with a named `r`" → "P9, v0.2.77"; "closures returned/stored with borrows" → "P4, v0.2.77 (N2d/N2e)".

- **§8** — add the row: "**C** (completeness) | `BORROW_CHECKER_COMPLETENESS.md`: `ExprInfo.origin`, the five functions, O-1…O-6, gates G-A…G-E; parity P1–P12 | the corpus `target` set, `tests/origins/unsound/`, totality 0".

- **O1, "An origin value is one of"** — add: "an entry carries the MODE of the reference that put the place in (VERDICTS-18 §B); the empty origin is spelled `static` (decision 49)". And in O5's "Inside a body, a flow-inferred set …" add "(computed per expression, `BORROW_CHECKER_COMPLETENESS.md` §3)".

### 5.3 Amendments to `plans/VALUES_BY_DEFAULT.md`

- **Decision 18, rule 1** — "Second-class (until decision 43's N1–N2 generalize it to the origin positions)" → "First-class since decision 43 step 3 (N2b): a reference binding is a value of type `&(T, p)` with `p` its lent place; its loans are registered by `bind` and checked by `access` (`BORROW_CHECKER_COMPLETENESS.md` §3)". Rule 1's old text stays as history.
- **Decision 25** — append: "**Widened 2026-11-07 (VERDICTS-31 P1).** `cur = &place` / `cur = &mut place` re-points to ANY place of the pointee type; the binding's loan set is the join over reaching definitions, so the old target's and the new target's roots are both frozen where either may be live. 'Reached from `cur`' remains the rule only for a path through an `Rc`/`Arc` deref (the step pin). The other-variable rejection of the first version is deleted; `p07_repoint_inner_scope` becomes E0911 at the inner local's drop, not a re-point error."
- **Decision 28, "As built (2026-10-14): the two-phase borrow rule"** — append: "**Extended 2026-11-07 (VERDICTS-31 P9):** a `&` LOAN (a reference binding) whose last use lies inside a later argument of the same call does not conflict with the receiver's or an earlier argument's `&mut` activation — the reservation/activation split is stated for loans, not only for by-name places. `r := &xs; xs.push(i32(r.len()))` is accepted; a use of `r` after the call is E0911."
- **Decision 38 A** — prepend: "**Superseded in part 2026-11-07 (VERDICTS-31 P4, with N2d/N2e).** 'Second-class' is no longer a caste: a closure is an origin-carrying value (its captures' origins, O7) and stands wherever they can follow — returned under the return rule, stored in composites and cells, placed in `Dyn(Fn(...), p)`, passed by value. The rules below that say 'may not be returned/stored' are the pre-N2 wall; what survives is the structural `Escapable` bound at the no-origin positions (O4, O10) and B's exclusivity of a `&mut`-carrying value at a call." And under "Sound as stated": "effect handlers, which capture nothing" → "effect handlers, whose bodies are regular functions that name no runtime local (the evaluator rejects the capture)".
- **Decision 43, Access bullet** — "`&&T` exists and is accepted" gains: "`&r` on a reference binding IS `&&T` (VERDICTS-31 P3; VERDICTS-13 §11's E0926 kind 2 was the guard until the retype); there is no deref coercion — `&r` into a `&T` slot is a type error naming `r`, the reborrow is `&r.*`."
- **Decision 43, the "Tests" list** — add VERDICTS-31 §2's rows by name.
- **New decision 50 (§4 end):** "**The borrow checker is complete by construction: one origin per expression, five functions, five gates, and Rust-parity expressiveness** (maintainer, 2026-11-07, VERDICTS-31). `BORROW_CHECKER_COMPLETENESS.md` is the plan; O-1/O-2 hold v0.2.76's cut; parity lands v0.2.77–v0.2.79. Deliberate differences from Rust, approved: no deref coercion (`&&T → &T` is `&r.*`); Polonius-only cases are recorded divergences. Awaiting approval: scoped threads (P6)."

### 5.4 Schedule: `plans/handover/VBD_RELEASE_SCHEDULE.md`

- **§5f, new decisions:**

  > 32. **The v0.2.76 cut waits for the borrow checker's O-1 and O-2** (VERDICTS-30 H1, H3–H5, H7, H8; VERDICTS-31 §3–§4), to 2026-11-14 at the latest; if they are not in final gates on 2026-11-13, the interim narrower wall (VERDICTS-31 §3, one PR) lands instead and O-1/O-2 open v0.2.77. The hard gates N1e-2b and P2 are unchanged. Reason: six use-after-free holes in safe code reachable through N2b's inline composites, in the release that deletes the migrations and that the README projects migrate on.
  > 33. **Rust-parity expressiveness and the completeness gates extend the campaign to v0.2.79** (VERDICTS-31 §2, §4): v0.2.77 takes O-3…O-6, P1–P4, P8, P9 before G2; v0.2.78 takes P5, P7 (Gen A), P12 and G-C; v0.2.79 takes P6 (pending approval), P7 Gen B and G-D. The count is 11. G-A, G-B and G-E are CI from v0.2.76 (`origins-corpus` in `merge-gate`).

- **§1 rows** — v0.2.76: append "**O-1, O-2 (hard, decision 32)**: `ExprInfo.origin`, `bind`/`access`/`lend_through`; the `origins-corpus` CI job (G-A/G-B/G-E); the false-E0908 fix; the plan amendments". v0.2.77: append "O-3…O-6; P1, P2, P3, P8, P9; P4 with N2d/N2e; `closure_capture_list` rewritten". v0.2.78: append "P5 `Rc(&T)`, P7 Gen A, P12, G-C". v0.2.79 (new row): "P6 scoped threads (if approved), P7 Gen B, G-D, the completeness close-out; the tail".
- **§4 (every remaining step)** — one line per O-/P-/G- step from §4's table above.

---

## 6. Issue entries (the coordinator files; filing date 2026-11-07)

Each: title · severity · repro · root cause · the test that pins it. Repro paths are under `~/Workspace/Yo-wt/v0273/fable/probe-30/`; the `*.run.txt` beside each holds the ASan report.

1. **A flow-inferred holder lent `&mut` to a callee that stores a wider origin keeps its old set, and the root's scope-end drop is not a conflict** · S1 · `h1r_flow_slot_rc.yo` (UAF), `p05_origin_store_flow.yo`, `p33_loop_store.yo` · `lend_through` does not write the solved set back to a flow-inferred holder (§7 "A local's flow set after a `&mut` lend" unbuilt); only the direct `Option(&(T, r))` pointee is unified · corpus rows `flow-slot-lent-mut`, `flow-slot-lent-mut-loop`; G-B `h1r`.
2. **A closure body stores a per-call reference parameter through another parameter or into a `&mut` capture** · S1 · `h2dr_closure_two_params_rc.yo` (UAF), `h2_closure_param_into_capture_string.yo`, `h2b_closure_fnmut_slot.yo`, `p10_closure_param_into_capture.yo` · a literal's parameters are not rigid per-call origins for STORES (only for returns, E0912); O3-3 is not applied inside literal bodies · rows `closure-param-through-param`, `closure-param-into-capture-inline`; G-B `h2dr`.
3. **A composite built in a `match(&o, …)` arm from the arm binding, or through an `Rc` handle bound by the arm, escapes the match without freezing `o`** · S1 · `h3b_match_rc_holder_string.yo` (UAF), `p15c_rc_option_handle.yo` (UAF), `h3_match_option_holder_string.yo`, `p14c_match_return_option.yo` · the match result's origin set is not computed (R-ARM); `origin_carrying_value_roots` sees only direct lends · rows `match-arm-composite`; G-B `h3b`.
4. **O3-3 invariance is not applied through a `&mut`-lent NAMED composite** · S1 · `h4r_slot_field_invariance_rc.yo` (UAF), `p31_slot_invariance.yo`, `p32b_field_store_widen.yo` · `lend_through`'s exact unification exists only for a bare `&mut Option(&(T, r))` pointee; a `&mut Slot(p)`/`&mut S(p)` argument does not substitute `p` from the argument's type · rows `store-widen-named-holder`, `store-widen-covariant-field`; G-B `h4r`.
5. **`cond`/`match` arm results holding references join only one arm's roots** · S1 · `h5c_cond_join_into_cell.yo` (UAF), `h5b_match_join_rc.yo`, `h5r_cond_join_rc.yo`, `p38_cond_option_join.yo` · R-ARM missing (decision 38 A's join) · rows `cond-arm-composite`, `match-value-arm-composite`; G-B `h5c`.
6. **A user-`Drop` holder in a slot declared before its root reads the root in `drop` after the root's drop** · S1 · `h6b_drop_holder_before_root.yo` (UAF inside `drop`) · the holder's live range ends at its last use, not at its scope-end drop, for a type reaching a user `Drop` (O3's rule unbuilt) · row `drop-holder-before-root`; G-B `h6b`.
7. **The borrowed-`for` element stored into an outer slot does not freeze the collection past the loop** · S1 · `p59_for_element_stored.yo` (UAF after 1,000 pushes) · the element binding's origin (`xs`) is not propagated by `=` into the slot (the `for` lowering's `bind` obligation) · row `for-element-stored`; G-B `p59`.
8. **A projection call inside a payload (`Option(&i32).Some(xs.index(0))`) bound to a local does not freeze the collection** · S1 (new in develop: the seed rejects it for a type reason; N1e-2b's read rule admits the payload) · `p60_projection_stored.yo` (UAF) · `local_borrow_may_bind_projection_stmt` handles `r := call()` and `w := v`, not a constructor wrapping a call (R-CALL under R-COMP) · row `projection-in-payload`; G-B `p60`.
9. **A holder returned over a borrowed temporary is accepted when bound; it is sound only because the temporary drops at the block's end** · S1 latent (ordering constraint with `issues/2026-11-06-a-borrowed-temporary-is-dropped-at-its-blocks-end…`) · `p58r_holder_from_temporary_rc.yo` (clean today, `OUT: 72 74`), `p58b_ref_from_temporary_call.yo` (the projection form, rejected) · the temporary rejection exists for projections only; a holder result names the hidden temporary place and `bind` does not see it · row `holder-from-temporary`; G-B `p58r` must stay "reject"; the statement-end drop fix may not merge before it.
10. **ICE `get_type_string: type not registered in context.types` for a closure or `io.async` body capturing `&mut` of an `Option(&T)` or origin-parameterized holder local** · S1 · `h2_closure_param_into_capture_string.yo`, `h2b_closure_fnmut_slot.yo`, `h2e_closure_capture_holder.yo`, `p37_async_store_local.yo` (`*.run.txt`: abort at `src/codegen/utils/index.yo:1542`) · the capture-struct type of an origin-carrying captured local is not registered for codegen (N2b composites vs the capture path) · a POSITIVE test (a closure capturing `&mut slot : Option(&i32)` and writing `.None`) in `tests/origins/containers_of_references.test.yo` or `closure_capture_list.test.yo`, compiled and run.
11. **Reassigning a `mut` holder of a named origin-parameterized struct is E0908 "`h` is a `&` borrow, which is read-only"** · S2 (valid program rejected; a G2 blocker: a cursor is reassigned) · `p08c_holder_reassign_inner.yo`, `p08d_holder_reassign_same.yo` (the `Option(&i32)` form works, `reference_read_rule.test.yo` "A mut holder of a shared lend is writable") · the read-only predicate treats a named holder binding as a `&` reference binding (`variable_is_reference_binding` or its N2b holder flag) · a positive test beside the `Option` one in `reference_read_rule.test.yo`; `p08c` then becomes E0911 at the inner drop under O-1.
12. **A generic function storing a by-value `T := &String` parameter emits C that re-borrows the parameter (`&(__yo_v_v)` into `const T*`)** · S2 (the C compiler refuses; no binary) · `h1b_generic_slot_string.yo`, `p04b_generic_store_binding.yo` (`*.run.txt`) · the parameter half of `issues/fixed/2026-11-06-a-generic-result-at-t-reference-is-lowered-as-a-projection.md` (VERDICTS-23 R3): a `T := &U` by-value slot is lowered as a borrowed place · the R2 runtime canary of VERDICTS-23 §4 extended to a `store_g` call that reads the stored reference after the call.
13. **The positive control `effect-resume-param` (`ctl(key : &i32) -> &(i32, key)` resumed with `return(key)`) is rejected: E0605 "Expected `*(i32)`, got `i32`"** · S2 · `p36d_effect_resume_param_control.yo`; corpus row `effect-resume-param` (`today` records E0912 for the variant that returns the borrow bare) · `ctl` signatures keep the pre-43 pointer result form; the retype (N1b) never reached `ctl` · the corpus row goes green (G-A); `algebraic_effects.test.yo` gains the case.
14. **The positive control `closure-returns-param` fails to evaluate ("Last expression in `begin` is not evaluated correctly")** · S2 · corpus row `closure-returns-param` (and `closure-returns-capture`'s recorded text) · a closure literal returning its reference parameter into an `Impl(Fn(v : &i32) -> &i32)` slot is not evaluated as a projection body · the row goes green under O-3; `closure_capture_list.test.yo` gains the positive.
15. **`yo explain` E0911, E0912 and E0910 teach the pre-decision-43 model** · S3 (docs/diagnostics drift; `yo explain` is the diagnostic contract) · `probe-30/explain.txt` (E0912: "a local borrow is second-class … may not be returned, stored"; E0911: "a live LOCAL borrow (`y := &place`)"; E0910: "In Generation A the closure lives until the end of its binding's scope"); the evaluator raises E0912 with the decision-43 text (`p01b`) · the registry entries were not rewritten at N2b/N1e · `tests/internal/diagnostics_registry_examples` pins the new texts; the `--migrate deref` adoption PR rewrites them with E0926's.
16. **E0909 is raised with three meanings (closure capture escape, the `Escapable` bound, a future stored) under one registry entry** · S3 · `p50_rc_escapable_global.yo` (`where(V <: Escapable)` text), `p22_future_option.yo` (future text), the registry (closure text) · the no-origin-position code was never split as §4 "New error codes" asked · the registry gains one entry per meaning or the closure/future cases move to E0912/E0911 (VERDICTS-30 §2.2 item 2); `diagnostics_registry` pins.

Two more items are not bugs and are not filed: `Rc.new(H(G)(r : &G))` rejected under `Escapable` where the design's ∅ origin would accept it (`p50`) — an unbuilt design piece scheduled with decision 49's `static` (P12); and the stale `today` column of `call-arg-overlap` — re-recorded by G-A's first run.
