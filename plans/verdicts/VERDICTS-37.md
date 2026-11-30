# VERDICTS-37 — O-3's three questions: rigid elided origins in every body, E0923/E0912 for a capture store, the join at the literal

**Binding, 2026-11-08.** Fable consult for the O-3 lane (branch `vbd/o3-closure-origins@529a281e7`, state
`~/Workspace/Yo-wt/vbd-logs/o3/STATE.md`, probes `/tmp/o3w/probes/`). Read against origin/develop `a25a71ee1`:
`plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §3 (R-CLOSURE-LIT, `bind`, `lend_through`, `return_check`), §5, §7,
§8's O-3 row, §9; `plans/backlog/REFERENCES_AND_ORIGINS.md` O2 (the elision table, "A `Fn(...)` type's elided parameter
origins are per-call"), O3 steps 1–3, §7 "A `&mut` capture of a flow-inferred container"; `tests/origins/corpus.tsv`
and the fixtures `push-elided-unrelated`, `closure-param-into-capture`, `closure-push-capture(-then-write)`,
`store-widen-mut-pointee`, `closure-returns-param`; `tests/origins/model_corpus.test.yo` (the model's verdicts);
`src/evaluator/utils.yo` `reject_composite_result_local_roots` (L8640–8720, the E0923/E0912 split); the lane's issue
`issues/fixed/2026-11-08-a-function-body-stores-one-reference-parameter-through-another-with-elided-origins.md`;
VERDICTS-30 (H2, D2, D3), VERDICTS-31 (§1.2 rule table, §5.2 O2 rows, §6 item 2), VERDICTS-35 (the elided result
origin stays the union; "elision is a default the callee body is checked against"). Probes: nine programs in
`~/Workspace/Yo-wt/fable-o3/` checked with the tree binary `~/Workspace/Yo-wt/vbd-logs/expref/bin/yo-tip` (develop
`a25a71ee1`) under `nix develop`, two also with the v0.2.75 seed. No build, no test run, nothing edited in the
repository.

Standing preferences applied: the exact model over a shape-keyed patch; no backward-compatibility scaffolding; Rust
parity where the models coincide; every S1 closed; Generation A/B seed gating.

---

## Summary

| Q | Verdict | Confidence |
| --- | --- | --- |
| Q1 | **Yes: one binder for literal and named bodies; every elided `&` written in a parameter type is a fresh rigid origin at body entry.** This is the design already (O2's table, corpus row `push-elided-unrelated` = UNION in the callee, Rust's elision), not a widening of O-3. **Measured fallout in std/src: zero** — no `&mut` parameter whose pointee nests a reference, no `&`-typed struct field; `Option(&T)` occurs twice, both in result positions. The named-body half lands in the same PR, Gen A, no std respelling. There is no cheaper sound rule: the shape-restricted rule is this rule observed at its only two sinks. | 0.9 |
| Q2 | **E0923 when the stored value's root is a per-call parameter (through another parameter or into a `&mut` capture), E0912 when it is a body local** — `reject_composite_result_local_roots`'s split applied at the store. The async rows already pin the local half (`async-forward-local` = E0912). | 0.9 |
| Q3 | **At the literal**, per store (the body's actual stores join the outer holder's flow set at the literal's program point). Exact against every observable access because decision 38 B makes the `&mut`-captured holder inaccessible while the closure value lives (measured: E0910 at a write beside a live closure); the only "extra" rejection, a never-called closure still widening the holder, is Rust's rule too (closure region requirements propagate to the creation site). No corpus positive is over-rejected. | 0.9 |

Two things for the lane beyond the questions: a measured H2-adjacent program that is ACCEPTED today and is the G-B
twin Q3's rule must reject (§3, `p6`), and a seed-present S2 — a `{ rx : &x }` capture is typed `&mut i32` inside the
body, so storing it into a `&` payload is E0601 (§4).

---

## 1. Q1 — rigid elided origins in named function bodies

### Verdict

Yes. At body entry — a named function's, a closure literal's, an `io.async` literal's — each elided `&` WRITTEN in a
parameter's declared type (innermost included: `v : &Rc(X)` is one, `s : &mut Option(&Rc(X))` is two) binds a fresh
rigid origin name; the declared slot read by the `=`/place-write join (`bind_join`) and by `lend_through`'s walk uses
those names exactly as it uses spelled ones (the O-2 `param_declared_origin_slot` mechanism, extended from spelled to
elided). A store whose value is rooted at another parameter's rigid origin is E0923; a store rooted at a body local is
E0912 (Q2). One binder, both body kinds, one PR.

### Reasons

1. **It is the design as written, not an O-3 extension.** O2's table: "a reference parameter: a fresh anonymous
   origin, per occurrence" and (VERDICTS-31 D3, added 2026-11-07) "a reference nested in a parameter's type … a fresh
   anonymous origin per `&` occurrence, innermost included (Rust: every elided input lifetime is its own parameter)".
   O2's lead sentence: "elision is a default the checker still checks the body against … an elided signature that lies
   fails in the callee, not at a caller far away". The corpus already pins the NAMED form: `push-elided-unrelated`
   (`_push :: (fn(xs : &mut ArrayList(&i32), value : &i32) -> unit)(xs.push(value))`) is "rejected in the callee:
   `value`'s origin is not within the container's" — model verdict UNION. The lane's `fn_store` is that row with
   `Option` for `ArrayList` (reachable today because `Option(&T)` is not behind the N2c wall). The plan's O-3 row says
   "closure and `io.async` literals" only because H2 was found through a literal; §4's soundness argument ("Calls: the
   callee's body was checked once per type instantiation with its origin parameters rigid (O1)") assumes the named rule
   already. VERDICTS-35 §4 relied on it too: "whatever the default, the callee body must yield a place rooted inside the
   declared … origin, or E0923 fires in the callee".
2. **Soundness.** Without rigid names in named bodies the store `s.* = .Some(v)` has nothing to compare and only grows
   `s`'s flow set; `lend_through` at the call fixes nothing (nothing spelled); the caller's `slot` never learns it holds
   `&k`. Measured by the lane: `yo check` OK, ASan heap-use-after-free, on the tree and the v0.2.75 seed. With rigid
   names: `v`'s origin `ρv` ⊄ the pointee's `ρs` → E0923 in the callee, Rust's verdict (`fn store(v: &Rc<X>, s: &mut
   Option<&Rc<X>>) { *s = Some(v) }` is "lifetime may not live long enough": three elided lifetimes, `'v: 's` not
   provable).
3. **Rust parity, exactly.** Rust's elision gives every elided input lifetime its own parameter and checks the body
   against them; a body that needs two to coincide spells one name. Yo's spelled form is `generic(p : Origin)` on both
   parameters, which the v0.2.75 seed accepts (`store` in VERDICTS-30 H1, `tests/addr_of.test.yo:193`, and my `p2`).
4. **Fallout, measured (GNU grep over `std/` and `src/`, `*.yo`):** no parameter of the form `&mut X(… & …)` (zero
   hits for `&mut Option(&`, `&mut ArrayList(&`, `&mut HashMap(&`, and the regex `&mut [A-Za-z_.]+\([^)]*&`); no
   `struct(` with a `&`-typed field (the `x : &T` hits in `std/spec/refine.yo` are fn parameters); `Option(&` only at
   `std/sync/once.yo:203` (`get -> Option(&T)`) and `std/cli/arg_parser.yo:128` (`-> Option(&Self)`), both result
   positions, both already under the elided-union result rule VERDICTS-35 kept; no `ArrayList(&` anywhere. Under
   `tests/` outside `tests/origins/`: one occurrence, `tests/addr_of.test.yo:193`, already spelled `generic(p :
   Origin)`; under `tests/origins/` nine files, all corpus rows. So the named-body rule changes no verdict in std, src
   or the language tests except the ones it is meant to change. The lane's "the count is unknown until the rule exists"
   is answered: the count is zero in the trees the seed compiles. Residual risk: a method `self : &mut Self` on a
   generic container instantiated at `T := &U` — covered by condition (c) below, not by a respelling.
5. **Gen A.** The rule only rejects; no std spelling changes; the seed's checker is untouched (it compiles src with
   the old rule, as every O- PR). If `check ./std`/`./src` under the rule does find a body the grep missed, spell it
   (`generic(p : Origin)`, seed-accepted) in the same PR — never defer the named half to a follow-up: the S1 is open
   on the seed TODAY, the literal-only PR would close H2 and leave `fn_store` accepted, and the two halves are one
   binder.

### Is there a cheaper sound rule?

No. The candidate — "a store of a parameter-rooted reference through another parameter's `&mut` pointee requires an
explicit shared origin" — IS the rigid rule observed at its only sinks. To decide "parameter-rooted" and "through
another parameter's pointee" the checker needs `origin_of(value)` (O-1, exists) and the declared slot of the target
parameter with distinct names per elided `&` (the thing Q1 builds); the comparison is the subset check `bind_join`
already does for spelled slots. A shape-keyed version would miss the same store reached by a method call
(`xs.push(value)` through `self : &mut ArrayList(&(T, r))` unifies `r` from the receiver's pointee and then fails on
`value` — `lend_through`, not a place write), a store into a by-value holder parameter that is then returned under a
spelled result, and a call passing two elided parameters to a callee whose signature shares one origin. Each is the
rigid rule at a sink O-1/O-2 already route through `bind`/`lend_through`; the shape rule would be a second rule with
the same inputs and a shorter reach. Rust's elision is the rigid rule; "what Rust's elision effectively forces" is this.
The cheaper thing is the ORDER: the named body is the simpler case (no captures), so build the binder there first and
let the literal body reuse it — same PR.

### Conditions

- (a) **Fresh per `&` token in the signature source**, stable within the body, printable in diagnostics: E0923's text
  names the two elided origins as "the origin of `v`" and "the origin inside `s`'s pointee" (never an internal
  label), and the help gives the exact repair: `generic(p : Origin), v : &(Rc(X), p), s : &mut Option(&(Rc(X), p))`.
  There is no `yo fix` for it (the shared name is a design choice), so the help text IS the migration.
- (b) **The closure-slot repair must be the P14 form** and the help must say so when the body is a literal: the slot
  type names an origin declared on the ENCLOSING function's `generic(...)`, `each :: (fn(generic(p : Origin), f :
  &Impl(Fn(v : &(String, p), s : &mut Option(&(String, p))) -> unit), …)`. Measured on the tree binary: `p3` (the
  caller passes `&k` with `k` outliving `slot`) is accepted; `p3n` (`each` passes its OWN local `k` to `f`) is E0923
  inside `each` ("`&k` carries origin `k`, outside `p`: the origin `p` is fixed to `p` by `out`"). So the positive
  and negative twins of h2d/h2dr already work under the spelled slot; the G-B programs' twins are these.
- (c) **A type parameter's instantiation carries ONE origin into every occurrence.** The fresh-per-`&` rule is for `&`
  WRITTEN in the signature; `push(self : &mut ArrayList(T), value : T)` at `T := &(U, q)` has one `q` in both
  positions (O3 step 1 substitutes the type whole), and at an elided `T := &U` the per-instantiation body check uses
  one rigid name for `T`'s origin, solved at the call by `lend_through`'s write-back (the `elided-container-lent-mut`
  machinery, still N2c-walled). Index the fresh names by the `&` token's position in the declared type, never by
  occurrences in the expanded type, or every generic container method breaks.
- (d) **`self : &Self` / `&mut Self` is one written `&`** (its pointee's own origin parameters are the impl's, rigid
  already since O-2's `generic-rigid-origin`); the elided-union result rule is unchanged (VERDICTS-35).
- (e) **Gates:** corpus rows `fn-param-through-param` (new, neg, E0923: the lane's `fn_store` with `Rc`) and
  `fn-param-through-param-spelled` (pos) beside the three closure rows; G-B: `fn_store` (`expect: E0923`) with `p2` as
  the positive twin; `p1` (the spelled form with a block-local `k`) is **E0911 at the call today** — pin it as the
  caller-side negative so the write-back stays measured. The lane's S1 issue is correctly filed; it moves to
  `issues/fixed/` with this PR.
- (f) Update the plan's O-3 row and §9 text: "closure, `io.async` AND named-function bodies: every elided `&` is a
  fresh rigid origin (O2)"; add `push-elided-unrelated`'s expected code E0923 to the manifest's code column (it stays
  N2c-walled, but the code is now decided).

---

## 2. Q2 — the error code for a per-call parameter or body local stored into a `&mut` capture

### Verdict

E0923 (`E_ORIGIN_MISMATCH`) when the stored value's origin has an entry rooted at a per-call parameter of the literal
(the same code as the through-another-parameter case h2d/h2dr); E0912 (`E_LOCAL_BORROW_ESCAPES`) when the entry is
rooted at a local of the literal's body (p37's async local, and the closure twin). Mixed sets: report the first
offending entry in root order, exactly as `reject_composite_result_local_roots` iterates — do not invent a third code.

### Reasons

1. **It mirrors the one existing split.** `reject_composite_result_local_roots` (`utils.yo` L8640–8720): a root that
   `is_parameter` and is not named by the spelled result → E0923 ("whose origin does not name `v`"); a root that is a
   plain local → E0912 ("the origin names a local of this function"). A store into a `&mut` capture is `return_check`'s
   question asked at a different exit of the body (the value leaves the body through the capture instead of the
   result), so the same two answers apply. The plan says so: `return_check` "inside a closure/async literal the
   parameters' per-call origins and the body's locals are rejected" (§3 fn 5), and H2's rule is "`lend_through`'s exact
   unification" (§4), which raises E0923.
2. **The corpus already pins the local half.** `async-forward-local` = E0912 "the origin names a local of this
   function" (today's column, green). p37 (an `io.async` body storing `&y` of its own local into a captured `&mut
   slot`) is the same escape through a capture; E0912 keeps one code per meaning (VERDICTS-30 §2.2 item 2 is exactly
   about not multiplying meanings).
3. **E0923 for the parameter half is the per-call reading already in the tree:** `ptr_fns.yo:242` ("its origin is
   per-call, decision 43 O2"), VERDICTS-30's `p36c` (a handler resuming with the installer's place: E0923 "per-call
   origin"), and the plan's O-3 row (G-B h2dr "expect E0923"). The parameter's origin is a rigid name the captured
   holder's set can never contain; "origin mismatch" is the exact description. Rust's E0521 "borrowed data escapes
   outside of closure" covers both halves with one code; Yo's registry distinguishes "a local's origin" from "a rigid
   origin the target does not name", so two codes is the honest mapping, not a divergence.
4. **Not E0911/E0910:** nothing is accessed while lent; the holder is widened, not conflicted. E0911 is what fires LATER
   at the root's write/drop once the join of Q3 is in — the two programs `closure-push-capture-then-write` (E0911 at
   `x = 3`) and `closure-param-into-capture` (E0923 at the store) stay distinct rows with distinct codes.

### Conditions

- The E0923 text at a capture store: "`s.* = .Some(v)` stores `v`, whose origin is this closure's per-call parameter
  `v`, into `slot` through the capture `s : &mut slot`; `slot` outlives the call, and a per-call origin cannot be
  named outside the literal (decision 43 O2)". Help: "store an owned value (`v.*.clone()`), or make the slot a
  parameter of the closure and share one origin on the slot type (`Fn(v : &(T, p), s : &mut Option(&(T, p)))`)".
  The E0912 text: "… `&y`, whose origin names a local of this closure/async body, which ends before `slot` …".
- Manifest code column: `closure-param-into-capture` → E0923; `closure-param-into-capture-inline` → E0923;
  `closure-param-through-param` → E0923; `async-body-local-into-capture` → E0912. Model verdict UNION ↔ compiler code
  {E0923 | E0912} by root kind; say so in the manifest header where the `ORIGIN_MISMATCH → E0923` mapping is explained.
- Raise at the store (the `=`/place write or the argument of the call that stores), inside the body, naming the
  capture entry's token as a note — the way E0910's note names "the capture `rx : &x` at …" today.

---

## 3. Q3 — where a store into a `&mut` capture joins the outer holder: at the literal

### Verdict

At the literal, per store: while the literal's body is checked (once, at its program point), every store into a `&mut`
capture's pointee calls `bind_join` on the OUTER holder (the captured place) with `origin_of(value)`; the outer holder's
flow set is widened at the literal's position; no per-call tracking. R-CLOSURE-LIT exactly: the capture is a loan held
by the closure value, and the join is what that loan can have written.

### Reasons

1. **Sound for every later call with no per-call state.** The literal precedes every call of the closure (a closure
   value cannot be called before it exists; a by-value closure passed to a callee is called inside that call, after the
   literal). A join positioned at the literal is therefore at or before every actual store; the holder's set from that
   point on over-approximates every run. Over-approximation preserves I1/I2 (§4 "Propagation").
2. **Exact against every observable access, measured.** Between the literal and the closure's last use the
   `&mut`-captured holder is exclusively lent to the closure value (decision 38 B / R-CLOSURE-LIT + `access`): any
   read, write or re-lend of `slot` there is already E0911/E0910. Measured on the tree binary: `p5` (closure with `{ s
   : &mut slot, rx : &x }`, then `x = 3` while `c` is still live) is **E0910** "`x` cannot be written … the closure `c`
   borrows `x`". So the first program point at which `slot` is accessible again is after the closure's last use — and
   by then every call has happened. Positioning the join at the literal or at the closure's last use is observably the
   same; the literal is simpler and is where the body is checked.
3. **The one divergence from "per call" is Rust's rule.** A closure that is created, stores a capture, and is never
   called still widens the holder. rustc does the same: a closure body's region requirements (`'x: 'slot` from the
   store) are propagated to the creator at the closure expression, independent of calls. `p6` with `c();` deleted is
   E0506 in rustc. No divergence row needed in G-C.
4. **Per store, not "all captures".** §7's position text ("the container's flow set grows by its bound restricted to
   the literal's other captures' origins: everything the body can name") is the coarse bound; the architecture's
   `bind_join` at each store is finer (only what the body actually stores) and equally sound. Take the finer one — it is
   what `origin_of` + `bind` give for free, and it keeps `closure-push-capture` (stores `rx`, `y` written after)
   positive without a special case.
5. **The hole it closes, measured today:** `p6` — a closure `{ s : &mut slot, rx : &x }` that calls `put(&mut s.*,
   rx)`, called inside a block, then `x = i32(3)`, then `slot` read — is **ACCEPTED** by the tree binary at
   `a25a71ee1` (a write observed through a live `&`, VERDICTS-30 H5′'s class; with an `Rc` root reassigned instead of
   an `i32` written it is a heap-use-after-free). It is the `Option` form of corpus row `closure-push-capture-then-write`
   (whose `ArrayList` form is N2c-walled). Under Q3's rule it is E0911 at `x = 3`. Add it to G-B with an `Rc` root
   (`expect: E0911`) and its positive twin (`y` written instead of `x`, or `slot = .None` before the write).

### Over-rejection check against the corpus

| Row / shape | Verdict under "at the literal" | Note |
| --- | --- | --- |
| `closure-push-capture` (pos: stores `rx : &x`, unrelated `y` written) | accept | the join adds only `{x}` (per store) |
| `closure-push-capture-then-write` (neg, E0911 at `x = 3`) | reject | the join adds `{x}`; `out` is live |
| `closure-param-into-capture` (neg, UNION) | E0923 at the store (Q2) | not a join: a rigid per-call entry never enters the outer set |
| `closure-caps-within-slot` / `-exceed-slot` | unchanged | `Dyn(Fn, r)` payload bound, `lend_through` at `dyn(...)` |
| `async-cold-start-*`, `async-forward-*` | unchanged | the `io.async` join is at `io.async(...)`, before the future is bound; N3-1's freeze covers the rest |
| `fnmut-two-live-calls` / `fnmut-sequential-calls` | unchanged | R-CLOSURE-CALL receiver lends, not capture stores |
| a store then a kill: `c(); slot = .None;` inside the block, `x = 3` after | accept iff `=`'s join is over REACHING definitions (O-1's rule) | Rust accepts (NLL). If O-1's `=` accumulates instead of killing, this over-rejects — an O-1 question, not Q3's; pin it as a positive row `closure-push-capture-then-clear` so it is measured |
| a closure stored, passed by value to a callee that calls it (P4, later) | accept/reject as above | the literal still precedes the call; nothing changes for P4 |

Nothing in the corpus is over-rejected by the literal-site join.

### Conditions

- The join is on the captured PLACE (the outer holder), with the stored value's entries; it must run even when the
  literal is bound into a slot (`Impl(FnMut)`) or passed inline, and for `io.async` bodies at the `io.async(...)`
  expression.
- Loops: a literal inside a loop joins once per check of the body (the set is the same each iteration); no fixpoint
  beyond O-1's existing `=` iteration is needed.
- Do not re-run the body's check per call site; R-CLOSURE-CALL stays a signature-level R-CALL.

---

## 4. Side finding (seed-present, S2): a `{ rx : &x }` capture is typed `&mut i32` in the body

Measured on the tree binary AND the v0.2.75 seed (`~/Workspace/Yo-wt/fable-o3/p4e_capture_type_print.yo`): inside `({
rx : &x }() => …)` with `x := i32(1)` (immutable), `(q : bool) = rx` reports E0926 "`rx` is a reference (`&mut i32`)",
and `(q : &i32) = rx` is E0901 "cannot copy `rx`, whose type `&mut i32` is move-only". Consequence: storing the
capture into a `&` payload fails — `s.* = .Some(rx)` and `s.* = Option(&i32).Some(rx)` are E0601 "Incompatible types
for field value: Expected `&i32`, Given `&mut i32`" (`p4b`, `p4c`, `p4d`), whether the slot is a `&mut` capture or a
`&mut Option(&i32)` PARAMETER. Passing `rx` to a `&i32` parameter is accepted (`p5`, `p6`: the argument path coerces).
Not unsound: a write through it, `rx.* = i32(5)`, is E0902 "immutable binding" (`p4g`). Severity S2: a valid program
is rejected, and it is exactly the shape O-3's positive rows need (`closure-push-capture` in `Option` form). Root
cause is in R-CLOSURE-LIT's territory — the capture entry's R-LEND must carry the WRITTEN mode (`&x` → `&`, `&mut x` →
`&mut`); the capture-struct code the lane is already in for the ICE is the likely site. The lane fixes it in O-3 or
files it (`issues/fixed/2026-11-08-a-shared-capture-is-typed-as-a-mut-reference-inside-the-closure-body.md`, S2) with
`p4b` as the test. I am read-only here and did not file it.

---

## 5. What O-3's PR carries (consolidated)

1. The rigid binder for elided `&` in parameter types, used by named, closure and `io.async` bodies (Q1); the
   capture-store join at the literal (Q3); E0923/E0912 at the store by root kind (Q2); the capture-struct ICE fix; the
   `&`-capture mode fix (§4) or its issue.
2. Rows: `closure-param-through-param`, `closure-param-into-capture-inline`, `async-body-local-into-capture`,
   `fn-param-through-param` (+ spelled positive), `closure-push-capture-then-clear` (pos). G-B: h2dr, h2, h2b, h2e,
   p37, `fn_store` (E0923), `p6` with an `Rc` root (E0911), each with its positive twin run under ASan.
3. Plan text: O-3's row and §9's O-3 line say "every body"; O2 gains one sentence: "the fresh origins are per `&` token
   written in the signature; a type parameter's instantiation carries one origin into all its occurrences"; the manifest
   code column for the UNION rows.
4. Gen A, no std change, no seed gate; the lane's S1 issue moves to `issues/fixed/`.

### Standing-verdict interactions

- VERDICTS-35 (elided RESULT origin = the union; "elision is a default the callee body is checked against"): upheld;
  Q1 is the parameter-side half of the same sentence.
- VERDICTS-31 §5.2's O2 rows and VERDICTS-30 D2 (function-parameter positions invariant): applied — the closure slot's
  parameters never widen, which is why `p3n` fails inside `each` and not at `main`.
- VERDICTS-1 Q2 (no receiver preference): untouched.
- P4 (first-class closures, after O-3): unaffected by Q3 — the join at the literal is what makes a stored or returned
  closure's captures a complete record of what it may have written.
