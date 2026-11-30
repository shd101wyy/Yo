# VERDICTS-90 — a lend `&x` at a parameter typed by a binder (Fable 5.2, 2026-11-27)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `plans/handover/VBD_RELEASE_SCHEDULE.md` §4, `issues/fixed/2026-11-23-a-lend-to-a-by-value-reference-parameter-in-a-static-method-call-is-e0601.md`, its fixed sibling (#2053) and the open static-receiver S2 of 2026-11-24, `src/evaluator/calls/helper.yo` and `function.yo` on develop `1ff2b1f3b`, and 70 probes in `~/Workspace/Yo-wt/v0273/probe-infer/` (table in §10). Probes ran with the installed v0.2.80 and its bundled std; eight were re-run with a tree binary from `wip/v0281-v78-pr0` at `ba2959c00` (merge base with develop `bc706b0a3`) and gave the same verdicts. Nothing in the repo was edited or filed.

**Verdict: adopt it, stated as one rule and not as a special case. A lend `&x` is an argument of type `&(X, x)`, and a parameter's type is solved against its argument's type. So `v : &T` gives `T := X` (today), and `v : T` gives `T := &X` (new). The marker is judged against the solved slot, after inference, not against the declared slot before it.**

- The instantiation is already legal and already sound when the reference has a name: `r := &x; id(r)` binds `T := &X`, compiles, runs, and is borrow-checked (probes a2, a9, b1–b5, e6). Only the spelling `id(&x)` is refused (E0914). The refusal protects nothing; it taxes a name.
- The open S2 is the same defect seen from the other side: the marker is peeled against the declared slot, so a slot that inference or a written type argument makes a reference is judged too early. Four spellings fail for this one reason (§4 rows 1–5).
- It is purely additive. Every program that changes verdict is rejected today. No accepted program changes meaning, so there is no migration, no `yo fix`, no seed split, and std needs no change.
- Two PRs. PR A (the S2: slots solved before the arguments) fits v0.2.81 and should land before S-1. PR B (slots solved by the lend itself) fits only behind a fix for the S1 in §9, and must not hold the cut.

Confidence: 85% on the rule; 80% on rejecting every `T := X` reading; 75% on the order and the blame rule in §2; 65% on the diagnostic details in §5; 90% that PR A fits v0.2.81, 60% that PR B does.

## 1. The rule

**R1 (type of a lend).** In argument position, `&place` has type `&(X, root)` and `&mut place` has type `&mut(X, root)`, where `X` is the place's type and `root` its root binding. This is what `r := &place` already binds (decision 43 step 3, N2b) and what T9 already builds for a constructor's reference field.

**R2 (solving).** A parameter's type is solved against its argument's type, as for every other argument. For a lend:

| Declared slot | Argument | Solution | Today |
| --- | --- | --- | --- |
| `v : &T` | `&x` | `T := X` | the same |
| `v : T` | `&x` | `T := &(X, x)` | E0914 |
| `v : T` | `&mut x` | `T := &mut(X, x)` | E0914 |
| `v : Impl(Tr)` | `&x` | the anonymous binder is `&X`; `&X <: Tr` is checked | E0914 |
| `v : T`, `T` already `&X` | `&x` | agrees; a lend (T9) | E0914 or E0601 (the S2) |
| `v : T`, `T` already `X` | `&x` | disagrees: E0914, pass `x` | E0914 |
| `v : Option(T)`, any non-binder shape | `&x` | a reference never unifies with it: E0914 | E0914 |

**R3 (judging the marker).** After solving, each marker is judged against its solved slot `S`:

- `S` is a reference of the marker's mode: the call lends the place. Nothing of the place moves (`consume_argument_for_parameter`'s `param_takes_lend`). The pointee must match (E0601).
- `S` is a reference of the other mode: E0914, today's T9 text ("takes `&X` by value: lend the place with `&x2`", probe e10).
- `S` is not a reference: E0914, today's by-value text, now naming `S`.

**R4 (what may be lent to a by-value slot).** The operand is a place as E0927 defines it: a variable or a field path rooted at one, or `&r` of a reference binding (which lends `r` itself, a `& &X`, §7 P3). A temporary, a call result or an element access is not accepted at a by-value reference slot. That is T9's limit today (`_lend_place_root_name`; `slot.replace(&mk())` is E0601, probe g2) and matches `r := &mk()` being E0927 (probe c5). Lending a temporary to a by-value slot is a separate, later question.

**The oracle.** `f(&x)` gets exactly the verdict of `{ r := &x; f(r) }` with `r` dead after the call. Every test row in §7 can be written both ways and must agree. Where the named form is wrong today, that is a defect to fix first (§9), not a reason to differ.

Scope: every call path with a binder in a by-value slot. That is a free generic function, a static method through an applied or unapplied constructor (`Option(&i32).replace(...)`, `W.make(&x)`), a method's own binder (`h.tag(&x)`, probe j2) and a bare `Impl(Trait)` slot. Not in scope: receivers and operator operands (they take no marker), `comptime` parameters, and enum variants through an unapplied constructor (`Option.Some(&x)` stays E0613).

## 2. The inference order

Steps 1–3 and the argument order are today's. Only the contribution of a lend and the time of the marker's judgement change.

1. A written `generic(...)` binds its binders.
2. A static call's written type arguments or a method's receiver bind the impl's binders.
3. The expected type binds the binders the result mentions, when there is no `generic(...)` (today's early synthesis).
4. Arguments contribute their types in source order, closure literals last (today's `_fv_argument_eval_order`). A lend at a slot whose declared type is a bare binder contributes R1's reference type. It is not deferred: its type does not depend on the solved slot, unlike a closure's.
5. Each marker is judged against its solved slot (R3).
6. `where` bounds are validated at the solved binders, as today.

The verdict does not depend on argument order, because one binder stands for one type. Only the blame could, so fix it:

- **Blame rule.** When two arguments disagree on a binder and exactly one of them is a lend at a bare-binder slot, the error is R3's E0914 at the lend, whichever came first. So `eq2(a : &T, b : T)` called `eq2(&x, &y)` stays E0914 at `&y` (probe d7), and `pair(&x, y)` and `pair(y, &x)` both report the lend.
- Two lends that disagree (`pair(&x, &mut y)`, or different pointees) are E0601 with today's text ("it is `&X` from argument 1 but `&mut X` from argument 2").
- Unification stays origin-blind (O1: origins are in no key). The origin obligations are the flow rules', §3.

Implementation shape: `apply_call_site_borrow_markers` cannot throw E0914 for a by-value slot whose declared type is a bare binder. It peels and records the marker's mode with the place's node id (`g_peeled_lend_ids` becomes a map). The judgement moves to where the resolved slot is known: `check_if_function_parameter_matches_argument` in `helper.yo`, and the inline `FuncVal` arm in `function.yo`, which today has no T9 typing at all (the S2's root cause). In that arm every argument is evaluated before `_funcval_bind_foralls` runs, so typing the place as its reference is all inference needs; the conflict list it already returns is where the blame rule goes.

## 3. Interactions

**A `&T` parameter lends rather than moves.** No conflict; both statements are true of different things. "By value" is about the reference, "lend" is about the place. `v : T` at `T := &X` receives a copy of a shared reference, so `x` is lent and the caller keeps it. At `T := &mut X` the reference moves in and `x` is exclusively lent. The specialization of `id` at `&X` is the function a user would write as `id_ref(v : &X) -> &X`. Decision 33's "the marker tells the truth" holds: the place is lent in every accepted case. T9 already qualified that sentence for solved slots; R2 removes the remaining distinction between a slot solved before the argument and a slot solved by it.

**Origins (decision 43).** The lend's origin is the place's root, as T9 builds it. From there the existing rules carry it, and the named-form probes show they do for free generic functions:

- into the result by substitution: `q := id(r)` then a move of `x` is E0911 (b2); a block result borrowing a block local is E0911 (b5); a union through `first(a : T, b : T) -> T` freezes both (e6);
- into a holder reached through a `&mut` argument: `keep(&mut slot, r)` freezes `x2` while `slot` lives (b4), rejects a block local (b3, f5), and rejects a function local stored through a caller's holder with E0912 (h1, i3).

A lend whose origin flows nowhere lasts for the call, as for a `&T` slot.

**Static (VERDICTS-74, P12).**

- An unsolved binder never becomes `static` from a local: the origin is the place's root. `id(&G)` for an immutable module-level `G` is `&(X, static)` by the existing rule.
- A binder solved to `&(X, static)` by another argument or a written type argument must reject a local's lend with E0923. Methods do (d2). **Free generic functions do not, in the named form, today: §9 item 1 is an S1.** The marker form would add a second spelling of that hole, which is why PR B waits for its fix.

**The `T := X` readings.** There are three ways `&x` at `v : T` could solve `T := X`, and all lose:

- The slot borrows for this call (mode polymorphism). The body was checked as the owner of a `T`: it may move, store or return `v`. Handing it a borrowed `X` is unsound without re-checking the body per call.
- The call copies `x` when `X` is `Copy`. The marker would say "lend" while a copy is made, decision 33's "a mismatch is never a conversion" is broken, and v0.2.81 is the release that deletes implicit copies.
- `T` is `X` from another argument. That is a real disagreement, and it stays E0914.

**E0601, E0910, E0911.**

- E0601: only for two references that disagree (mode against mode at two lends, or pointee). The S2's E0601 ("Expected `&i32`, given `i32`") goes away.
- E0910: `two(&x, x)` lends then moves `x` in one call. The lend list is built from the written markers, so it fires as for a `&T` slot. Before #2053 a T9 lend was wrongly consumed as a move and raised a false E0910; the `FuncVal` arm must pass `param_takes_lend` (its call at `function.yo:14335` does not) or the same false E0910 returns for move-only payloads.
- E0911: every freeze, scope and re-point check is the named form's. `two(x, &x)` is E0901 (already moved).

## 4. What changes verdict

Reject to accept:

| # | Program | Today | After | PR |
| --- | --- | --- | --- | --- |
| 1 | `Option(&i32).replace(&mut islot, &y)` | E0601 | lends `y` | A |
| 2 | `W(&X).make(&x)` for a user generic type | E0601 | lends `x` | A |
| 3 | `id(generic(&X), &x)` | E0914 | lends `x` | A |
| 4 | `(q : &X) = id(&x)` (slot solved by the expected type) | E0914 | lends `x` | A |
| 5 | `keep(&mut slot, &x2)` with `slot : Option(&X)` | E0914 | lends `x2`, frozen while `slot` lives | B |
| 6 | `id(&x)`, `id(&mut x)` | E0914 | `T := &X` / `&mut X`; the result borrows `x` | B |
| 7 | `W.make(&x)`, `h.tag(&x)` (impl or method binder) | E0914 | `W(&X)`; `U := &X` | B |
| 8 | `show(&x)` for `v : Impl(Display)`, `mx(&a, &b)` under `where(T <: Ord(T))` | E0914 | accepted through the blanket `&T` impls | B |

Reject stays, the code or text changes:

| Program | Today | After |
| --- | --- | --- |
| `nd(&x)` with `where(T <: Default)` | E0914 | E0602 at `&X`, with §5's note |
| `Rc.new(&x)`, `Box.new(&x)` | E0914 | E0909 on `Rc(&X)` (the cell wall), with §5's note |
| `id(&mk())` | E0914 | E0914 with R4's "needs a place" text |
| `n := id(&k); n + i32(1)` | E0914 at the call | an error at the use of `n` (it is a `&i32`) |

Unchanged: every accepted program; `&x` at a concrete by-value slot (`take(&s)` for `s : String`, pinned in `tests/addr-of.test.yo`); a slot solved to a non-reference; a bare place at a `&T` slot; mode mismatches.

This supersedes VERDICTS-78 Q1 edge case 8 ("generic `set(&mut h.r, &y)` stays E0914"). That call follows R2 once `&mut h.r` is typed `&mut &X`; today it is E0601 because the reference field's place is typed as its referent (probe f1), which is Q1's own work.

## 5. Diagnostics

No new code. E0914 keeps its meaning (a marker that does not match its slot) and loses one arm.

| Site | Text |
| --- | --- |
| R3, slot solved to a non-reference | today's by-value text, with the solved type and its source: "parameter `v` takes `X` by value (`T` is `X` from argument 1): pass `x2` …, or lend argument 1's payload as a reference to make `T` `&X`" |
| R3, mode mismatch | today's T9 text, unchanged |
| R4, not a place | "`&mk()` lends a temporary, and parameter `v` would hold that reference by value: bind the value to a local and lend the local, or pass `mk()` itself" |
| a bound or a wall fails at a binder a lend solved (E0602, E0909) | the existing error, plus a note: "`T` is `&X` here because argument 1 is the lend `&x`. To pass the value, write `x` (it moves) or `x.clone()`." |

- The note is the replacement for what E0914 taught at these sites, so it is required for E0602 from `validate_where_constraints_for_call` and for E0909. It needs only the list of binders that lends solved; do not re-run the call at `T := X` to decide whether to show it.
- E0602 for a failed call bound points at the callee's `where` today, with no call site (probe e5). The note must carry the call's location.
- `yo explain E0914` (en and zh-CN) drops "to a by-value parameter" as a blanket statement and gains the binder row. No `yo fix` repair: nothing accepted today changes.
- Docs that state the old rule: the `f(&x)` row in `.github/instructions/yo-syntax.instructions.md`, `pack/context.md` (around line 192), `docs/en-US/FUNCTIONS.md` (around line 104) and `OWNERSHIP_AND_BORROWING.md` (around line 297) with their zh-CN twins. Decision 43 step 3's T9 entry gets a dated amendment line.

## 6. Why the alternatives lose

- **Keep E0914 (status quo).** It rejects a spelling, not a program: the same instantiation is reached by naming the reference. A rule a temporary name defeats is not a safety rule. It also makes `&x` mean different things by context (a value in `r := &x` and in `Option(&X).Some(&x)`, a non-value in `id(&x)`), and it sends the user to `x` or `x.clone()` when they asked for a lend.
- **Solved-only: accept the lend when something else solves the binder, reject the lone `id(&x)` and require `id(generic(&X), &x)`.** This is the "explicit" candidate, and it is where the principle needs care. Yo already infers a binder from an argument's type (`id(x)`, `id(r)`); the principle forbids hidden conversions, not inference from a written type. `&x` is the explicit spelling of a reference to `x`, and there is no second reading the inference picks between. The rule would make an argument's validity depend on its siblings, and it would not shrink the PR: in the `FuncVal` arm other arguments solve the binder only after every argument is evaluated, so the lend must be typed as a reference either way.
- **Lends last, as closures are.** Not needed. A closure is deferred because its type depends on the solved slot; a lend's type does not. The blame rule gives the order-independent diagnostic without a second evaluation order.
- **Any `T := X` reading.** §3.
- **A coercion at the slot (accept `&x` and convert).** There is nothing to convert. This is unification of the declared type with the argument's type, with no adjustment on either side, which is the exact option the project prefers over a patch.

## 7. Tests

`tests/borrow-spelling.test.yo`, beside the #2053 block. Each positive runs under ASan once; each row is written in the marker form and in the named form.

Positives:

- rows 1–8 of §4; `id(&x)` reading `q.*.n`; `id(&mut x)` writing through the result and reading `x` after its last use;
- `keep(&mut slot, &x2)` with a move-only payload, asserting `x2` is still usable (the #2053 shape through the `FuncVal` arm);
- `apply((p) => p.*.n, &x)`: the closure sees `T := &X` (named form passes, probe e7);
- `id(&r)` is a `& &X`; `id(&r.*)` is a reborrow; `id(&h.f)` lends a field and leaves a sibling field free;
- `id(&G)` for an immutable module-level `G` stored into an `Option(&(X, static))`;
- a function whose tail is `id(a)` or `id(&x.*)` under a `-> &X` result (blocked today by §9 item 3).

Negatives (`comptime_expect_error`, and the scope and static rows as `tests/origins/unsound/` pairs with `-pos` controls):

- E0911: a move and a write of `x` while `id(&x)`'s result lives; a block local lent into an outer `slot`; a block ending while its result borrows a local;
- E0912: a function returning `id(&local)`; a function storing `&local` through a caller's holder with `keep`;
- E0923: `keep(&mut static_slot, &x)` and `Option(&(X, static)).replace(&mut s, &x)` for a local `x`;
- E0910: `two(&x, x)`; E0901: `two(x, &x)`; the exclusivity error for `two(&mut x, &x)`; `id(&mut x)` on a binding without `mut`;
- E0914: `eq2(&x, &y)` and its mirror (the blame rule); `keep(&mut slot_of_X, &x2)`; `Option(&X).replace(&mut s, &mut x2)` in static form; `id(&mk())`; `take(&s)` at a concrete slot (already pinned);
- E0601: `pair(&x, &mut y)`; the note of §5 on `nd(&x)` and on `Rc.new(&x)`.

One cli-case for the changed E0914 and E0602 texts; `tests/cli-cases/explain-list` re-recorded.

## 8. PR plan, size, risk, fit

**PR A: a marker is judged at the solved slot (closes the S2).** Rows 1–4.

- `helper.yo`: the peel records the mode and defers the by-value-binder arm; the T9 typing block is extracted from `check_if_function_parameter_matches_argument` into one helper. `function.yo`: the `FuncVal` arm calls it and passes `param_takes_lend`.
- About 150–250 lines of `src/`, 150 of tests, the issue moved to `issues/fixed/`. #2053, the method-form half, was 17 lines of `src/`; this is the larger half because the inline arm has none of it.
- Risk: low to medium. The two arms must agree, and the peel runs once per candidate trial (the side table is already idempotent). The E0923 row is the one that may fail for the reason in §9 item 1.
- Fit: yes. Land it before S-1: once `From.from` takes its value by value, an `impl(M, From(&F))` is callable as `M.from(&f)` only through a marker judged at the solved slot. I could not probe that today (`From` still takes `&Source`, probe j1).

**PR B: a lend solves its binder (the schedule item).** Rows 5–8, stacked on A.

- The bare-binder arm of the peel, the lend type at an unsolved binder in both arms, the blame rule in the conflict report, the note, the static-inference fix of §9 item 2, the docs in both languages. About 150–250 lines of `src/`, 300 of tests, 150 of docs.
- Risk: medium, and not from the rule. It raises traffic into generic bodies at `T := &U`, where about ten S2s are open (`issues/2026-11-10-a-generic-function-wrapping-…-is-e0923.md`, `2026-11-11-a-bound-method-on-a-by-value-reference-parameter-is-rejected.md`, `2026-11-23-a-generic-body-at-t-ref-c-…-emits-mismatched-c-pointer-types.md` and others). Each is reachable today through the named form, so nothing new becomes unsound, but users will meet them more often.
- Hard prerequisite: the S1 of §9 item 1. Do not merge PR B while a free generic function can store a local into a `static` holder.
- Fit: it has no dependents in v0.2.81 (std does not use it, no seed step), so it rides when the prerequisite is in and moves to v0.2.82 otherwise. It must not hold the cut.

Tier 1 for both: `check ./src` and `./std`; `borrow-spelling`, `addr-of`, `explicit-type-args` and the origins corpus runner; the `tests/internal` files that import `calls/helper.yo` (capped at eight); `scripts/cli-diff-test.sh` (diagnostic text); `scripts/check-embedded-yo.sh` (docs).

## 9. Defects found while probing (not filed; each needs an `issues/` document)

1. **S1: a free generic function stores a function local's reference into a caller's `static` holder, and safe code reads freed stack.** `keep(generic(T), dst : &mut Option(T), v : T)` called `keep(slot, r)` inside `fill(slot : &mut Option(&(X, static)))` with `r := &x` of a local is accepted; the caller then reads `slot`. ASan reports stack-use-after-return (probe g3; accepted by v0.2.80 and by the `ba2959c00` tree binary). The same call with an elided or a named origin is E0912 (h1, i3), a direct store is E0923 (i1), and a non-generic `keep2` is E0923 (i2). So the hole is the binder solved to a `static` reference: the static arm and the store-through check are both skipped. It is the free-function twin of `issues/fixed/2026-11-24-a-generic-containers-method-stores-a-local-reference-into-a-static-instantiated-receiver.md`, which is graded S2 because its repro dies in C codegen. This one compiles and runs.
2. **S2: a static call with inferred type arguments reads a reference binding as its referent.** `W.make(r)` with `r := &x` is E0901 "cannot copy `r`, whose type `X` is move-only … it is a `&mut` borrow" (d4; also `Box.new(r)`, b8). `W(&X).make(r)` is accepted (e3), and a free `id(r)` binds `T := &X`. The message is also wrong about the mode.
3. **S2: `id(a)` as the tail of a function returning a reference is E0926.** `pass :: (fn(a : &X) -> &X)(id(a))` is rejected ("`a` is a reference: reading the value is spelled `a.*`"), while `q := id(a); q` in the same body is accepted (h2, f2, g5). The expected-type path resolves the slot before the argument is read.
4. **S3: `&mk()` at a by-value reference slot is E0601** with "Cannot unify `&X` and `X`" (g2, g2b) instead of saying a place is needed. R4's text fixes it.

## 10. Probes

All in `~/Workspace/Yo-wt/v0273/probe-infer/`; `run.sh <prefix>` writes `<prefix>.out`. "ok" is `yo check` clean; "run" is compiled and executed.

| Probe | Shape | v0.2.80 |
| --- | --- | --- |
| a1, c3b, k1 | `id(&x)`, `id(&mut x)`, `(q : &X) = id(&x)` | E0914 |
| a2, c3, c7, f4 | `id(r)`, `id(m)`, `id(generic(&X), r)`, `(q : &X) = id(r)` | ok |
| a3 | `id(generic(&X), &x)` | E0914 |
| a4, a5 | `keep(&mut slot, &x2)`, both parameter orders | E0914 |
| a6, d4c | `Option(&i32).replace(&mut islot, &y)`, `W(&X).make(&x)` | E0601 (the S2) |
| a7, g1, e2 | `Option.replace(&mut slot, &x2)` (type arguments inferred) | ok, run, lend live (E0911 on a move) |
| a9, b1, d10 | `keep(&mut slot, r)`; mixed named forms | ok, run |
| b2, b5, e6 | move under a live result; block local; union of two | E0911 |
| b3, f5, b4 | block local into an outer slot; move under a live slot | E0911 |
| h1, i3 | function local stored through a caller's holder (elided, named origin) | E0912 |
| c1, g3 | the same through a `static` holder | accepted; g3 is ASan stack-use-after-return |
| i1, i2, d1, d2 | direct, non-generic and method stores into a `static` holder | E0923 |
| c8, c8b | `pair(r, y)`, `pair(y, r)` | E0601, binder conflict text |
| d7 | `eq2(&x, &y)` with `a : &T, b : T` | E0914 at `&y` |
| c9 | `peek(&x)`, `peek(r)`, `peek(&r)` for `v : &T` | ok |
| c10, d3, e7 | `mx(ra, rb)` under `Ord`; `Impl(ToString)` and a `where` bound at `&i32`; a closure at `T := &X` | ok (d10, e7 run) |
| d9, j2, d4b, b7 | `show(&x)`, `h.tag(&x)`, `W.make(&x)`, `Rc.new(&x)` | E0914 |
| e5 | `nd(r)` under `where(T <: Default)` | E0602, located at the callee's `where` |
| e10, e11 | `slot.replace(&mut x2)` at `&X`; `id(m)` twice | E0914 mode text; E0901 |
| d4, b8 | `W.make(r)`, `Box.new(r)` | E0901 (§9 item 2) |
| e3, c12 | `W(&X).make(r)`, `Option(&i32).replace(&mut islot, ry)` | ok, lend live |
| e9, f2, h2, g5 | `id(a)` in tail position; the same bound to a local first | E0926; ok (§9 item 3) |
| c5, g2, g2b, g4 | `r := &mk()`; `slot.replace(&mk())`; `Option(&X).Some(&mk())`; `q := peek2(&mk())` | E0927; E0601; E0601; E0911 |
| f1 | `set(&mut h.r, ry)` on a reference field | E0601 (the field place is typed `X`) |
| c6, c6b, c11 | `Box(&X)`, `ArrayList(&X)` | E0909 (the container and cell wall) |
| d6 | `two(r, x)` | E0911 |
| j1 | `impl(Meters, From(&Feet))` | E0602 at the impl (`From` takes `&Source` until S-1) |

Not verified: whether the `FuncVal` arm's solved slot keeps `static` for `Option(&(X, static)).replace` (the E0923 row decides); the trait-argument dispatch path after S-1; the size of §9 item 2's fix; async and effect-handler positions, which were not probed.
