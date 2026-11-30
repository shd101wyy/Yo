# VERDICTS-35 — G1's `get_or_init` deviation from Q1: spell the result origin, do not change elision

**Binding, 2026-11-08.** Fable consult on the G1 lane's open question
`2026-11-07-should-an-elided-result-origin-prefer-the-receiver.md` (an `issues/questions/` doc, deleted by #1893 per VERDICTS-53)
(branch `vbd/g1-fnmut-slots@213c7b008`, worktree `~/Workspace/Yo-wt/g1-fnmut`). Read against
develop `8d475cd81` (N1e-2b #1805 at the tip), the O-2 branch `c7a2f2da9`, the v0.2.75 seed (cut at
`6ca498191`), `plans/backlog/REFERENCES_AND_ORIGINS.md` O2, `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`
§3 (R-CALL, R-CLOSURE-CALL, P4, P14), `.github/instructions/yo-syntax.instructions.md` L901 (N1b) and
L1565 (the carve-out paragraph), `tests/borrow_spelling.test.yo:589-593`, VERDICTS-1 Q2, VERDICTS-15 Q2,
VERDICTS-28 Q1. Probes (seed `yo` 0.2.75; the g1 tree binary at `213c7b008`; the O-2 branch binary at
`c7a2f2da9`, both post-#1801) live in `~/Workspace/Yo-wt/fable-q1/` against a scratch copy of the
branch's std with `std/sync/once.yo` edited as described. Local only, never committed.

Standing preferences applied: the semantically exact model over a coercion or patch rule; no
backward-compatibility scaffolding; explicit beats cheap for LLM-written Yo; one rule, no categories.

---

## Summary

| | Verdict | Confidence |
| --- | --- | --- |
| v0.2.76 | **Option 1, plain by-value `f : Impl(FnMut() -> T)`, no `sink`.** The carve-out is a seed gate, not a design. | 0.9 |
| v0.2.77 | **`get_or_init : (fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))`** — Q1's uniform slot with the result origin SPELLED. Gen B on the v0.2.76 seed (it needs #1801). Zero call-site changes, measured. | 0.9 |
| Option 2 (uniform slot, elided union, ~20 rewrites) | Rejected. It was only ever the cost of leaving a load-bearing origin elided. | 0.95 |
| Option 3, receiver preference | Rejected. VERDICTS-1 Q2 already decided the union as the end state and said "do not revisit B unless a counted census justifies it"; the census is one method with a one-token fix in existing syntax. | 0.9 |
| Option 3, opaque-callable exclusion | Rejected. A type-directed special case inside elision, wrong under P4, and expressible today by spelling. | 0.9 |
| Soundness | Neither elision rule could admit a use-after-free: O2 elision is a default the callee body is checked against (E0923 in the callee, measured on seed and tree). The choice is rules count and explicitness only. | 0.95 |
| The question doc | **Answered and closed by this verdict**; its two factual premises are wrong (see §5). Status → DECIDED (VERDICTS-35); the v0.2.77 PR deletes it. | — |

---

## 1. The premise the lane missed: the spelling already exists

The question doc says a method "that does return a borrow of another parameter then spells its
origin (O2's 'the load-bearing ones spell'), which today has no surface syntax." That is false.
N1b landed it (cheatsheet L901): a projection's result may spell its origin as `-> &(T, p)` (an origin
parameter), `-> &(T, xs)` (a reference parameter's place) or a union; "a call freezes only the
arguments the result origin names (elided = every reference parameter; an E0911 conflict on an elided
call notes the parameter and the `-> &(T, keep)` spelling that releases it)". It is pinned on exactly
this shape — a method with a second reference parameter released by the spelling — in
`tests/borrow_spelling.test.yo:589-593`:

```yo ignore
BsPick :: trait(pick : (fn(self : &Self, other : &i32) -> &(i32, self)));
impl(BsOne, BsPick(pick : (fn(self : &Self, other : &i32) -> &(i32, self))(&self.v)));
```

VERDICTS-1 Q2 even named this as THE release for the false positive the union creates: "The E0911
that fires on a non-receiver argument frozen by an elided result must say which parameter the result
borrows and which spelling releases it (e.g. `-> &(V, self)`)." The G1 collision is that sentence's
example, verbatim.

So the exact signature is

```yo ignore
get_or_init : (fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))({
  self._init(f);
  match(
    &self._cell.*._value,
    .Some(v) => &v,
    .None => __yo_panic("OnceCell: initialized flag published without a value")
  )
}),
```

Q1's slot, #1804's lending result, the receiver as the only origin — by declaration, checked against
the body, with no elision change and no by-value carve-out. `_init` stays `&mut Impl(FnMut() -> T)`
and is passed `f` (R1: a reference parameter read where a reference is expected).

### Measured (2026-11-08)

Every row is `probe1.yo` / `probe_named.yo` / `probe_neg*.yo` / `probe_pos.yo` in
`~/Workspace/Yo-wt/fable-q1/`, checked with `--std-path ./std` (the scratch std carrying the spelled
`get_or_init`).

| Shape at `got := cell.get_or_init(...)` | seed v0.2.75 | g1 tree `213c7b008` | O-2 `c7a2f2da9` |
| --- | --- | --- | --- |
| capture-free temporary literal, result bound, a second call bound beside it | E0912 **in the callee body** (see §2) | accepted | accepted |
| implicit capture of a `Copy` local (`k` usable after) | " | accepted | accepted |
| move-only payload (`String`), two results bound and compared | " | accepted | accepted |
| struct payload | " | accepted | accepted |
| the cli fixture: a nested `cell.get_or_init` inside the initializer | " | accepted | accepted |
| named borrowing initializer `(mut(g) : Impl(FnMut() -> i32)) = ({ &k, &mut n }() => …)`, passed `&mut g`, `got` read after | " | accepted | (not run; same evaluator) |
| NEG `(fn(self : &Self, other : &i32) -> &(i32, self))(&other.*)` | **E0923** ("reached from `other`, which that origin does not name") | **E0923** | (not run) |
| POS `(fn(self : &Self, f : &mut Impl(FnMut() -> i32)) -> &(i32, self))({ _ := f(); &self.v })`, called with a `{ &mut hits }` literal, `hits` written after | accepted | accepted | (not run) |

Zero changes to `tests/sync/once.test.yo` (19 tests) or to the `once-reentrant-call-panics` fixture.
Option 2's "~20 call-site rewrites, clumsy API" was never a property of the uniform slot; it was the
price of leaving the result origin elided on a method whose origin is load-bearing.

## 2. Why it is v0.2.77 and not G1: a seed gate on the BODY, not the signature

The seed rejects the spelled form at the body, not at any call: `error[E0912]: … \`v\` is a local`,
raised at `once.yo:204` (`.Some(v) => &v`), surfaced at the first `get_or_init` call. The same body
checks clean on the same seed under the ELIDED `-> &T` (the branch's `check ./std` is green). The
seed's spelled-origin root walk predates #1801 ("decision 24's root rule follows a `&` match's binding
into its scrutinee", merged 2026-11-06, after the v0.2.75 cut at `6ca498191`; `git merge-base
--is-ancestor 97a4c6420 v0.2.75` is false) and does not follow the borrowed-match binding into
`self._cell.*._value`. Both post-#1801 binaries accept it.

No seed-acceptable body exists for the spelled signature; three tried:

- a helper projection `_stored : (fn(self : &Self) -> &T)` holding the match, body `self._stored()` — the
  seed's spelled walk follows the call into the helper and raises the same E0912 at the same line; on
  the tree it is worse (E0901 on the move-only payload at `self._stored()`, a separate shape not
  worth chasing);
- `self.get().unwrap()` — E0601 in the prelude (the seed lacks N1e-2b's reference reads of an
  `Option(&T)` payload);
- `match(self.get(), .Some(v) => v, …)` — E0601 for the same reason.

std is compiled by the seed, so the spelled signature is **Generation B on the v0.2.76 seed**: it lands
in v0.2.77 as a std-only PR with a row in `plans/backlog/SEED_VERSION_AUTOMATION.md` ("`OnceCell.get_or_init`
→ `f : &mut Impl(FnMut() -> T)) -> &(T, self)`, needs #1801 in `SEED_VERSION`"). It is the same seed
discipline VERDICTS-1 Q11 applied to `Rc.get_mut` and VERDICTS-12 B8-Q1 to the JsonValue accessors.

## 3. v0.2.76: Option 1, plain by-value, no `sink`

`get_or_init : (fn(self : &Self, f : Impl(FnMut() -> T)) -> &T)` with the body unchanged
(`mut(init) := f; self._init(&mut init); match(…)` — the rebind is VERDICTS-15 Q2's E0917 rule for a
by-value `FnMut`).

- The lane measured identical verdicts for `sink(f)` and plain `f` on every row, and the semantics say
  why: a closure argument ALWAYS moves (cheatsheet L825: "A `sink(x)` parameter and a closure/`fn`
  argument always move"; L887: `sink(x) : T` is the same type as `x : T`, the move is decided at the
  caller). `sink` on a closure slot is a no-op marker.
- VERDICTS-28 Q1: "G1 must not grow it." The branch grew std's `sink(` count from 98 to 99; revert that.
- VERDICTS-15 Q2's "until V5 Generation B the by-value parameter spelling is `sink(f)`" is a statement
  about what E0917's TEXT names for a by-value `FnMut`, not a requirement on std's spelling: #1804, merged
  on develop, already spells its by-value slot plain (`f : Impl(Fn() -> T)`), and `sink`'s deletion is
  scheduled (decision 30; `param_is_sink` "deleted with the sink migration after V5 Generation B").
- The carve-out is honest about what it is. The doc comment on `get_or_init` and the cheatsheet's L1565
  clause currently explain it as a consequence of O2's union, which reads as a design. Rewrite both to
  say: a seed gate — "spelled `-> &(T, self)` with Q1's slot once `SEED_VERSION` carries #1801
  (v0.2.77); until then the initializer is taken by value so the elided result names only the receiver".
- Not an API break at v0.2.77: every existing call shape is accepted by both spellings (the table in §1);
  only a user who wrote a borrowing initializer gains a way to pass it.

Rejected for v0.2.76: Option 2 (the uniform slot with the result elided) — ~20 call sites would bind the
closure first to work around a default the language already lets the author override; and Option 3 in
either form (§4).

## 4. Option 3: neither elision rule, and why

### Soundness, both forms

Both are sound. O2 (and VERDICTS-1 Q2's reasoning) make elision "a default the checker still checks
the body against": whatever the default, the callee body must yield a place rooted inside the declared
result origin, or E0923 fires in the callee (measured: `pick_other` above on seed and tree). A caller
can therefore never hold a result that outlives a place the signature does not name, under any default.
Neither rule can admit a use-after-free; the rules differ only in (a) how many rules there are and (b)
which bodies must spell. The brief's "could either rule admit a UAF" is answered no, for the same reason
VERDICTS-1 Q2 gave: "option B is NOT a soundness change".

One refinement to the brief's caveat on the exclusion rule ("a callable returning `&U` still carries
capture origins via its return type"): today it does not — N1c-3 makes a closure body that yields a
captured place E0923, so a `Fn(x : &T) -> &U` result carries only its ARGUMENT's per-call origin (P14,
the HRTB row: `apply(f, &x)` returns a `&(U, x)`). The closure's OWN place enters a result only after
P4 (first-class closures: "returning a `&mut` capture from a `FnMut` body: allowed with origin
`{(c, &mut)}` through the receiver"). So the exclusion rule is exactly right today and wrong after P4,
when it would have to be re-narrowed to "no origin unless the callable's result type is a reference and
the closure may return a capture" — a condition nobody can read off the signature. A rule whose
correctness depends on which campaign PR has landed is a patch rule.

### Receiver preference (Rust's rule 3)

Rejected, for the second time. VERDICTS-1 Q2 (binding, high confidence) chose the union "for N1 and as the
end state": one rule instead of a rule plus a special case keyed on a parameter happening to be named
`self` (not syntactically distinguished in Yo); the spec as written; the maintainer's explicit-contracts
direction (O2's table L923: an elision-only surface was rejected because "the failure mode of implicit
systems is a distant inference surprise"). Its condition — "Do not revisit B after v0.2.74 ships unless a
counted census justifies it" — is not met: the census is ONE std method, whose fix is one token in syntax
that landed in the same release the verdict was written for. The question doc's "Option 2" recommends the
receiver rule without citing VERDICTS-1 Q2; it is overruled.

Rust needed rule 3 because its unspelled methods are the bulk of its reference-returning functions. Yo's
std spells its lending signatures (O2: `Iterator.next` spells; the N3 holders spell), and `yo doc` prints
elided defaults (§7). Here the spelled form is also the better documentation: `-> &(T, self)` on
`get_or_init` tells the reader "the initializer is not borrowed by the result" at the signature, which the
receiver rule would leave implicit.

### Opaque-callable exclusion

Rejected. It is the first type-directed special case inside elision (elision today is positional:
parameter, result, field, nested reference, `ctl` result, closure literal), it is a moving target under
P4 (above), and its entire effect is reproduced today by one spelled origin on the one method that
needs it. Should a census ever show many reference-returning methods with callback slots, the answer is
still spelling, per method; the number today is one.

**Nothing is scheduled for O-1/O-2 or v0.2.77 from Option 3.** O2 stands as written.

## 5. The question doc: answered, close it

Keep it in `issues/questions/` (the convention: `**Status:** DECIDED …` with the verdict reference,
deleted by the PR that lands the work), with these edits in G1's PR:

- `**Status:** DECIDED 2026-11-08 (VERDICTS-35): neither option; O2's union stands (VERDICTS-1 Q2);
  `get_or_init` spells `-> &(T, self)` in v0.2.77 (seed-gated on #1801); v0.2.76 takes `f` by value
  without `sink`.`
- Correct the two false premises in place, with a dated note rather than a rewrite (the doc is a
  record): (i) "which today has no surface syntax" — N1b landed `-> &(T, xs)` (cheatsheet L901;
  `tests/borrow_spelling.test.yo:589`); (ii) "Option 2: adopt Rust's receiver rule" — already rejected as
  the end state by VERDICTS-1 Q2, which the doc does not cite.
- Add §1's measured table (the spelled form against every once-test call shape and the cli fixture on
  `213c7b008` and `c7a2f2da9`; the seed's E0912 at the body; the three failed seed-acceptable bodies).
- Replace `## Recommendation` with:

  > Neither option. The elided result origin stays O2's union (VERDICTS-1 Q2, binding). A method that
  > returns a reference and takes a callback spells its result origin — `get_or_init : (fn(self : &Self,
  > f : &mut Impl(FnMut() -> T)) -> &(T, self))` — which is Q1's uniform slot with the receiver as the
  > only origin by declaration, checked against the body (a result rooted at `f` or any other parameter
  > is E0923 in the callee). Measured on post-#1801 binaries: every `tests/sync/once.test.yo` call shape
  > and the `once-reentrant-call-panics` fixture are accepted unchanged, a named borrowing initializer
  > passed `&mut g` is accepted and released after the call. The v0.2.75 seed rejects the BODY under the
  > spelled check (E0912 on the `&`-match binding; #1801 is not in the seed), so the switch is Generation
  > B on the v0.2.76 seed, v0.2.77, parked in `plans/backlog/SEED_VERSION_AUTOMATION.md`. For v0.2.76
  > `get_or_init` takes its initializer by value, `f : Impl(FnMut() -> T)` (no `sink`: a closure argument
  > always moves, and `sink` is scheduled for deletion), which keeps the receiver the only elided origin.
  > No reference-returning std method takes a callback by value for this reason again: it spells.

## 6. What G1 changes now (v0.2.76)

1. `std/sync/once.yo`: `sink(f) : Impl(FnMut() -> T)` → `f : Impl(FnMut() -> T)`; doc comment rewritten
   as a seed gate (§3), naming VERDICTS-35 and the v0.2.77 spelling.
2. `.github/instructions/yo-syntax.instructions.md` L1565: replace the clause from "except
   `OnceCell.get_or_init`, which returns `&T` into the cell and so takes its initializer by value (`sink(f)
   …`)" with: "except `OnceCell.get_or_init`, which returns `&T` into the cell and, until `SEED_VERSION`
   carries #1801, takes its initializer by value (`f : Impl(FnMut() -> T)`, so the elided result origin
   names only the receiver); its v0.2.77 form is Q1's slot with the result origin spelled, `-> &(T, self)`
   (O2: the load-bearing ones spell) — a reference-returning method with a callback slot spells its origin
   rather than taking the callback by value".
3. `plans/backlog/SEED_VERSION_AUTOMATION.md`: the Gen B row.
4. The question doc as in §5.
5. `plans/VALUES_BY_DEFAULT.md`, decision 37's Q1 rule text (VERDICTS-28): add one sentence after "A named
   closure passed to such a slot is bound `mut(g)` and passed `&mut g`": "A slot on a method that returns a
   reference spells the result origin (`-> &(T, self)`) so the callback is released at the call."

## 7. What v0.2.77 adds with the switch (tests)

- `tests/sync/once.test.yo`: the named borrowing initializer row (`probe_named.yo`'s shape: `(mut(g) :
  Impl(FnMut() -> i32)) = ({ &k, &mut n }() => …)`, `got := cell.get_or_init(&mut g)`, `got` read after).
- `tests/borrow_spelling.test.yo` (or `tests/fn_mut.test.yo`): the negative — a `-> &(T, self)` method with
  a `f : &mut Impl(FnMut() -> T)` slot whose body yields `&f.*`-rooted or another-parameter-rooted place is
  E0923 (`probe_neg.yo`'s `pick_other`), and the positive `pick_self` with a `{ &mut hits }` literal.
- `yo explain E0911`'s hint already names `-> &(T, keep)`; no diagnostic text changes.

## 8. Side finding, outside this question (for the lane or the coordinator to triage and file)

A projection whose body yields the CALL of a reference-returning callable fails to type on the seed and
on the g1 tree: `apply : (fn(f : Impl(Fn(x : &i32) -> &i32), v : &i32) -> &i32)(f(v))` is E0601 "Cannot
unify incompatible types: `i32` and `*(i32)`" (the pre-43 internal result form), identically with
`f : &Impl(Fn(…) -> &i32)` and `f : &mut Impl(FnMut(…) -> &i32)`; and `(fn(f : &Impl(Fn(x : &i32) ->
&i32), v : &i32) -> i32)(f(v).*)` is "Last expression in \"begin\" is not evaluated correctly". The tested
shapes (`tests/origins/corpus/closure-returns-param.yo`, `tests/borrow_spelling.test.yo:628`) use a BY-VALUE
slot with `-> i32` and `f(v).*`, so N1c-3's "a projection is called through … an `Impl`/`Dyn(Fn(...) ->
&T)`" is pinned only for a deref'd, by-value shape. Not reachable from `get_or_init` (its `T` is a value),
and P14's row (`fn-type-linked-result`) will hit it. Reproducers: `~/Workspace/Yo-wt/fable-q1/probe_refcb3.yo`,
`probe_refcb4.yo`, `probe_refcb5.yo`. Severity S2 if it blocks P14's row, else S3. I am read-only here and
did not file it.

---

### Standing-verdict interactions

- VERDICTS-1 Q2 (union as the end state): **applied**, not revisited; this is its "`-> &(V, self)`" release
  used once.
- VERDICTS-28 Q1 (uniform `&mut Impl(FnMut)`, G1 does not grow `sink`): **upheld in full** from v0.2.77;
  for v0.2.76 one seed-gated by-value slot, spelled without `sink`.
- VERDICTS-15 Q2 (E0917 names `sink(f)` for a by-value `FnMut`): a diagnostic-text statement; no conflict
  with a plain by-value slot in std.
- VERDICTS-25 Q1 (G1 in v0.2.76 on the v0.2.75 seed; v0.2.77 carries the holders): the spelled
  `get_or_init` joins v0.2.77's std list.
- O-1/O-2: no change requested; O2's table is not amended.
