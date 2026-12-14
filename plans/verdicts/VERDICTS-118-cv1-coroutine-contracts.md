# VERDICTS-118 — CV-1 for `coro`: `accepts`, `yields`, `completes` are checked at run time in C-3 and proved after G15b; `a` is read directly when `R` is `Copy` and through `old(...)` otherwise (Fable 5.2, 2026-12-13)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's. Nothing in the repository was edited; the plan edits are under "Text to paste". The probes are `v118-probes/` beside this file.

**Corrigendum (2026-12-13):** the three example blocks below (`running_mean`, `exchange` and `fill` in "Text to paste") wrote one `ensures(...)` per clause; they are respelled as one `ensures(...)` whose arguments are the clauses. The language's rule is explicit and it stands: "Multiple 'ensures(...)' clauses in the same signature are a syntax error. Combine the predicates into one call: 'ensures(Q1, Q2, ...)'" (`src/evaluator/types/function.yo`). The rule this verdict states is unchanged and was always the one meant: a clause is a whole `ensures(...)` *argument*, so the single call takes them in any order and count.

Fact base: `origin/develop` `913dfa6b2`; the released `yo 0.2.87`; the C-1 lane's worktree `v0289/coro` at `08936ef97` and the binary it built at 02:36 on 2026-12-13 (it has `coro`, C14's `try` and G15a); the SE lane's `v0289/se` at `87a9ab17e` and the P1b lane's `v0289/p1b` at `dd7ffa4fd`, read and run but not changed. COROUTINES §6, §10, §11 and audit #2215 finding 6; GENERATORS §7, §9.4 and G15a (`73b10808a`); VERDICTS-117; DEFAULT_ON_VERIFICATION D14, D11a, SE, S6a; SAFE_MODE_5B §5.1. **measured** = run today; **read** = from a plan or the source; **predicted** = follows from read source, not run. *Judgment* marks an assessment.

Two names used below. **CV-1a** is what C-3 builds: the three forms, their form errors, their run-time checks, and a verifier report that never says `ok`. **CV-1b** is the proofs: the body's obligations, the consumer's assumptions, and erasure of a proved check.

## The question

The C-1/C-3 lane asks what CV-1 is in C-3: (Q1) the G15a level with proofs left to G15b's lane; (Q2) what a run-time check may read as `a`, the resume's argument; (Q3) how to repair §6's `running_mean`; (Q4) whether GENERATORS §7's `&`-parameter rule can wait for the proofs, and whether §6's fixtures go under `tests/generators/spec/`. The coordinator adds three points: whether "`accepts` is never elided" fits D14's one erasure rule, whether "without `Pragma.Verify`" is the right trigger, and what C-3 must leave for the proofs.

## Verdict

| | Ruling | Confidence |
| --- | --- | --- |
| **Q1** | **Adopt the split, with four amendments.** C-3 builds CV-1a; CV-1b follows G15b in lane E, target v0.2.90, and gates neither C-3 nor the freeze. (1) A `try`'s failure exit is a `completes` site. (2) No text names a pragma. (3) A clause no check reaches is E0948, never silence. (4) C-3 leaves the six things listed under "What C-3 leaves" | 80% |
| **Q2** | **(a) adopt. (b) and (c) become one rule, the audit's.** In `yields` and `completes`, `a` is read directly iff `R` is `Copy`; otherwise only inside `old(...)`, evaluated where the resume enters, with a `Copy` value. In `accepts`, `a` is read directly for every `R`. The lane's "T must be `Copy`" is too strict and its help for (c) cannot be followed | 75% |
| **Q3** | **Amend.** An `accepts` bound cannot rule the overflow out; the body needs a bounded count and three more invariant conjuncts. `completes` drops its read of `a`. A second, loop-free example carries the clauses that read `a` | 85% |
| **Q4** | **Do not defer the rule: it is already built.** G15a's "captured, or through `old(...)`" is §7's rule in the form a run-time check needs, and the `coro` forms take the same code path. Fixtures under `tests/generators/spec/` in C-3: yes | 85% |

| Point | Ruling |
| --- | --- |
| `accepts` "never elided" and D14 | It fits, stated as what it is: `accepts` is a `requires` of `resume`, and a `requires` entry guard is outside `--proved-checks erase` already (F2). It is not a second rule and not an exception. Delete "like C10's trap" from that row: the trap is a language trap, not a contract check |
| The trigger | `yields` and `completes` checks are spliced wherever an `ensures` is asserted; `accepts` wherever a `requires` entry guard is. One predicate each, shared with G15a and the wrapper. After SE-A that is every module, and after S6a no pragma exists to name |
| What `a` means for a `&mut` argument | `ensures`'s two-state rule, which already runs (F6): `old(e)` is the referent on entry; a plain read is the referent when the resume returns. CV-1a builds the first and reserves the second (E0948) |

## Facts relied on

| # | Fact | Label |
| --- | --- | --- |
| F1 | G15a attaches `yields` checks by rewriting the `gen` body's text: `yield(x)` becomes `{ __yo_yields_item := x; assert(P'); yield(__yo_yields_item) }`, `old(e)` is bound before the generator and captured. The gate is `contract_runtime_ensures_on`: true unless the module's mode is `verify` or `ignore` | read: `src/evaluator/builtins/gen.yo` `splice_yields_checks`, `contracts.yo:5352` |
| F2 | `strip_proved_ensures_asserts` removes only the wrapper's `ensures failed` asserts. "The `requires failed` entry guards are KEPT: their proof obligation lives at CALL SITES". SAFE_MODE_5B §5.1 rule 3 counts a function's own `requires` as an enforced assumption because that guard is spliced | read: `contracts.yo:4061` on `v0289/se`; SAFE_MODE_5B §5.1 |
| F3 | On `v0289/se` the wrapper splices the same asserts in every mode ("Every mode splices the same asserts"), and `contract_runtime_ensures_on` still returns false in a `Pragma.Verify` module | read: `contracts.yo:4798`, `:5363` at `87a9ab17e` |
| F4 | SE Generation B (v0.2.90): an `ensures` clause that cannot run fails unless proved. S6a (v0.2.91): a contracted function the walk cannot enter is `runtime-checked` and passes | read: DEFAULT_ON_VERIFICATION SE row, §2.4 item 6; ROADMAP |
| F5 | An ordinary `ensures` that reads an owned parameter the body consumed is E0901 at the clause (`c1`). The same clause through `old(s.len())` compiles and runs (`c1b`) | measured, lane build |
| F6 | An ordinary `ensures` over a `&mut` parameter is two-state: `ensures(x.* == (old(x.*) + i64(1)))` runs and holds (`c2`). `old(e)` with a value that is not `Copy` is E0901 at the user's `old(...)` (`c2b`). `old(...)` in a `requires` is accepted (`c3`) | measured |
| F7 | CV-1a's checks written by hand compile and run on the lane build, and each fires on a violating resume: `R = i64` with a slot for `a` (`b1`); `R = &World`, the slot re-pointed where the resume enters and accepted by C16 (`b2c`); `R = &mut World` and `R = &mut ArrayList(u8)` with `old(...)` as a `Copy` value taken on entry, pointee not `Copy` (`b3`, `b5`); `R = String`, `accepts` read before the body consumes the argument, `old(line.len())` after (`b4`) | measured |
| F8 | The referent of a `&mut` argument as it is when the resume returns cannot be read by rewritten source: a second name for the `&mut` is E0901, a shared reborrow held over the body's write is E0911 (`b3b`) | measured |
| F9 | A block whose value is a reference binding is E0926 on the right of `:=` and of `=`, on 0.2.87, on the P1b lane's build and on the `coro` lane's (`i1`, `i2`, `b2`, `b2b`). G15a's block avoids this because its tail is the `yield` itself | measured |
| F10 | §6's `running_mean` as written, with each `yield` modelled as a call whose `requires` is the `yields` clause and whose `ensures` is the `accepts` clause: **refuted**. The `yields` obligation `v >= 0` fails (`sum + x` wraps; the solver's `x` is above the `accepts` bound, because the invariant does not carry it), and `sum >= 0` is not inductive (`d1`). With a bounded count and the invariant of "Text to paste": `ok`, five obligations, in about a second (`d2`) | measured, `yo verify`, Z3 5.1.0 |
| F11 | A clause that reads `a` is provable with no name for the argument in the body when no loop head lies between the argument's binding and the exit (`d3`, `ok`). In a loop it is refuted until the invariant states `x == a_cur`, which a `coro` body cannot write (`d4` refuted, `d5` `ok`) | measured |
| F12 | A loop `invariant` in a `coro` body is not run: a violating resume passes (`c6`) | measured |
| F13 | A `yields` clause whose predicate cannot run (`forall`) fails `yo compile` with an uncoded "ghost-only builtin" error at the user's clause; the same predicate in an ordinary `ensures` compiles and is not asserted (`c4`, `c4b`) | measured |
| F14 | Three shapes where a `yields` clause is accepted, a violating generator runs to the end with exit 0, and nothing is reported by `compile`: a hand-written iterator (`f1`, by G15a's design); a body that binds a local before its `gen` expression (`f2`); a clause inside a conjunction (`f3`). For `f2` `yo verify` says "without `Pragma.Verify` it is an assert at each `yield`" | measured |
| F15 | A spec form's name is reserved for bindings: `yields :: (fn …)` is E0407 on the lane build and accepted by 0.2.87 (`e1`). `tests/generators/model.yo:804` defines a function `accepts`; `completes` is bound nowhere in `src/`, `std/`, `tests/` | measured; census by `grep` |
| F16 | On the lane build a `try` failure in a `coro` body returns `.Complete(.Err(…))` (`g1`), `yo verify` reports a `coro` function `outside-subset` ("a `coro` body (its contracts are COROUTINES CV-1)") and its consumer outside the subset (`a0`) | measured |
| F17 | `_` is accepted as a clause's binder (`c5`) | measured |

## Q1. Scope: CV-1a in C-3, CV-1b after G15b

The lane's split is right. "Stage 1 of G15 with one more binder" describes the proofs only once stage 1's walk of a suspendable body exists, and G15b is not built. The consumer side is further off: the lane's CV-0 puts every `c.resume(a)` outside the subset (F16), so the `.Yielded` and `.Complete` assumptions have nothing to attach to yet. What must not drift between the two stages is the meaning of the forms, and CV-1a fixes that: where each check runs, what `a` denotes, and a fixture table whose "expected" column is written now.

*Judgment:* v0.2.90 for CV-1b meets §6's "with or right after C-1". It does not gate the freeze, because a proof is additive once the forms mean what they will mean. One thing does have a freeze date (Q14 below).

**What C-3 builds.**

| Form | Where the check runs | Message | Kept under `--proved-checks erase` |
| --- | --- | --- | --- |
| `accepts(c, a => P)` | Where a resume enters: at the body's start for the parameter, and where each `yield` resumes for its value | `accepts failed` | Always: a `requires` entry guard (F2) |
| `yields(c, (a, v) => P)` | Before each `yield`, after its operand is evaluated | `yields failed` | Until proved (CV-1b), then by §5.1 |
| `completes(c, (a, r) => P)` | Before each `return(r)`, at the body's end, and at a `try`'s failure exit (C14) | `completes failed` | The same |

- **Order where a resume enters:** the `accepts` check, then the `old(...)` snapshots, then the body. A snapshot expression may rely on `accepts` (an index, a division).
- **The `try` exit** is missing from the lane's list. C14 makes it a `.Complete`, and G15a already checks a `try`'s item through the same hook (`gen_body_yields_checks`).
- **The trigger.** `yields` and `completes` use G15a's predicate, not a mode test of their own. `accepts` uses the wrapper's rule for a `requires` guard, so it is spliced in a `Pragma.Verify` module too while that pragma exists. No diagnostic, `yo explain` page, doc, plan row or verifier string written by C-3 names a pragma. G15a's own strings do ("Without a verify pragma…" in the manual, in `yo explain E0948` and in the verifier's construct string); whichever of SE-A and C-3 merges second rewrites them and makes `contract_runtime_ensures_on` follow F3.
- **The verifier.** A function with any of the three clauses is `subset-error` with one construct string ("`accepts`, `yields` and `completes` are checked at run time; their proofs are COROUTINES CV-1b"). The lane's wording is right apart from the pragma.
- **A clause no check reaches is E0948** (amendment 3). G15a has three such shapes today (F14). For the `coro` forms: the function's body must end in the `coro` expression the clause is about, and the clause must be a whole `ensures(...)` argument. *Judgment:* accept statements before the `coro` expression (the snapshots go first); if the lane keeps G15a's "exactly one expression", the other shape is E0948 and not silence. A hand-written coroutine's contract belongs on its `resume`, and the help says so. `yields` on an iterator should follow in the same PR; F4 makes the hand-written case a build failure from v0.2.90 anyway, with a worse message.
- **A clause that cannot run is E0948 until CV-1b** (F13, F4): nothing proves it yet. After CV-1b, D14's rule applies to `yields` and `completes` (proved, or the build fails), and `accepts` follows `requires`.

**What C-3 leaves, so the proofs slot in.**

1. **One predicate for "this clause is checked at its sites"**, used by the splice, by the verifier's construct string and by SE's `ensures_spliced` flags. *Predicted:* without it SE-B (F4) reads every per-step clause as "cannot run", since the wrapper splices nothing for it, and fails every such function in v0.2.90.
2. **Each site check is recorded** with its clause index and site kind (entry, yield, return, end, `try`), so that `erase` can drop a proved `yields` or `completes` check by §5.1. `accepts` checks are never registered as strippable.
3. **`accepts` is recorded as an enforced assumption**, as an asserted `requires` is. That is why its guard stays: it licenses erasing what the body proves from it.
4. **The typed predicate exists in every mode**: `a : R`, `v : Yield`, `r : Return`, evaluated as a contract predicate whether or not the check is spliced.
5. **The slot for `a` and the `old(...)` snapshots are never frame fields** and never enter C7's `Send` and `Sync` judgment. They are set where the resume enters and are dead across every `yield` (F7: C16 accepts the slot at `R = &World`). A coroutine's size and markers do not depend on whether its checks are emitted.
6. **`tests/generators/spec.tsv` rows with both columns**: the CV-1b expectation and where CV-1a checks it today.

One mechanism note. At a reference `R`, the entry work cannot be a block around the `yield` whose value is the bound argument (F9). It belongs to the resumption point, where C9 already drops a discarded argument. That is the lane's to choose; the rule above does not depend on it.

## Q2. What a clause reads as `a`

`yields` and `completes` are an `ensures` of `resume`; `accepts` is its `requires`. `a` is `resume`'s parameter, so the existing rules for a parameter in a contract decide every case (F5, F6):

| | `R <: Copy` (a value; a shared `&T`) | Any other `R` (`&mut T`; an owned type that is not `Copy`) |
| --- | --- | --- |
| `accepts` | read directly | read directly: the check runs before the body owns the argument |
| `yields`, `completes` | read directly: the value the resume began with | only inside `old(...)`: `old(e)` is `e` evaluated where the resume enters; its value is `Copy`, as every `old`'s is |

- **(a) adopted.** One criterion replaces the lane's two: `R <: Copy`. A struct of borrows is in the first column iff it is `Copy`.
- **(b) amended.** It is the snapshot's value that must be `Copy`, not the pointee: `old(w.load)` and `old(buf.len())` run with `World` and `ArrayList(u8)` behind the `&mut` (`b3`, `b5`). `old(a.*)` with a pointee that is not `Copy` is `old`'s own error (`c2b`), which already points at the user's text.
- **(b), the plain read.** Through a `&mut` there are two states. `old(e)` is the first. The second, the referent when the resume returns, is what a plain `a.*` means in an `ensures` today (`c2`), and it is what a consumer needs after `c.resume(&mut w)`: with only `old(...)`, no clause could ever say what a resume did to what it was lent. CV-1a rejects the plain read with E0948 (F8: it needs the entry pointer kept below the language). The help must not offer `old(...)` as the repair, because it means the other state: "`w` is a `&mut` argument: `old(w.load)` is its value when the resume began. A fact about its value when the resume returns cannot be stated yet." (VERDICTS-117 F5 is the precedent for a help that compiles and means something else.)
- **(c) amended.** `a` is in scope, and the rule is (b)'s. An owned argument is moved into the body, so its state on entry is the only one that exists; `old(line.len())` says it (`b4`). The lane's help, "bind what the clause needs before the yield", cannot be followed: a clause reads no body local.
- **Two small rules.** One `old(...)` reads `a` or the function's parameters, not both: they are taken at different times (the resume's entry; the coroutine's creation). An `old(...)` that reads `a` inside `accepts` is E0948: entry is the only state there.

## Q3. The example

F10 is the finding: as written the example is not merely unprovable, it is refuted, and the first failure is the `yields` clause, not `completes`. Three corrections:

- **The overflow is closed in the body, not by `accepts`.** `accepts` bounds one argument; the sum runs over as many resumes as the consumer makes. The loop needs `n < i64(1000000)` in its condition and `sum <= (n * i64(1000000))` in its invariant.
- **The invariant must carry the `accepts` fact** for the argument in hand (`x < i64(1000000)`): a loop head forgets it.
- **`completes` cannot read `a` here** (F11): nothing in the body names the argument in progress. The lane's `n >= i64(0)` is right; the bound makes `n <= i64(1000000)` provable too.

The clauses that read `a` move to a loop-free example, `exchange`, which proves in the model (`d3`). A third, `fill`, shows `old(...)` at a `&mut` argument (`b5`).

**Open for CV-1b (Q14): the body-side name of the argument in progress.** Without one, a clause that reads `a` proves only in a script (F11). Two ways: (N1) a ghost form for the body's invariants; (N3) the verifier proves the candidate `l == a` for each local a loop assigns from a `yield`, and keeps it if it holds on entry and is preserved. *Judgment:* N3 first. It reserves no name, the taught loop `x = yield(v)` makes the fact true at every loop head, and a prover that derives a fact it then checks changes no program's meaning. N1 if G15b's walk shows N3 is not small. **Decide before the freeze**: N1's name would be reserved for bindings (F15), so adding it in 0.3.x breaks any module that binds that name.

## Q4. GENERATORS §7's rule, and the fixtures

- **The rule is not deferred, because it is not a proof rule only.** G15a enforces it as "a `&mut` parameter, or one the generator does not capture, only through `old(...)`" (E0948), and it must: the check runs in the body, where only captures are in scope. A captured `&` parameter is one whose origin the coroutine's type carries, so it is frozen (C7); an uncaptured one is read through a snapshot. That is §7's rule complete. C-3 inherits it with one sentence and the same code.
- **The per-resume argument needs no freeze rule.** A `yields` fact about `a` is assumed at the head of the `.Yielded` arm, about the state at that point; later writes are the consumer's and ordinary.
- **Fixtures**, in `tests/generators/spec/`, rows in `spec.tsv`:

| Fixture | Expected (CV-1b) | Checked by CV-1a |
| --- | --- | --- |
| `coro-mean` (§6's `running_mean`) | proves | runs clean; `subset-error` |
| `coro-exchange` | proves | runs clean |
| `coro-fill-old-mut-arg` | proves | runs clean |
| `coro-yields-violated` | refuted at the `yield` | `yields failed` at that resume (cli-case) |
| `coro-completes-violated`: a `return`, the body's end, a `try` failure | refuted at each exit | `completes failed`, one run each |
| `coro-accepts-violated`: at the first resume and at a later one | the consumer's `c.resume(a)` refuted | `accepts failed` at that resume |
| `coro-accepts-generic-consumer` | ruling 2: `∀ a. P(a)` refuted where it flows to a generic `C` | `accepts failed` inside the generic consumer |
| `coro-accepts-kept-under-erase` | the guard stays under `erase` | after SE-A: still stops with `accepts failed` |
| `coro-clause-mut-arg-plain-read`, `-owned-arg-plain-read` | E0948 | E0948 |
| `coro-clause-uncaptured-param`, `-mut-param-without-old` | E0948 | E0948 (G15's rule) |
| `coro-clause-wrong-binders`: one binder on a coroutine, two on an iterator | E0948 | E0948 |
| `coro-clause-unattached`: a hand-written coroutine; a clause inside `&&` | E0948 | E0948 |
| `coro-clause-cannot-run` | proves, or fails by D14 | E0948 |
| `coro-clause-keeps-send` | — | a coroutine at `R = &T` with a clause that reads `a` is still `Send` |

## Text to paste

**COROUTINES.md §6, from its first line to the "`accepts` where the creating function is no longer named" paragraph, replaced by:**

> The contract sits where G15's does: in the `ensures` of the function that returns the coroutine. Three per-step forms, each a predicate over one resume; `a` is that resume's argument.
>
> ```yo ignore
> running_mean :: (
>   fn(
>     ensures(accepts(c, a => (a < i64(1000000))), yields(c, (a, v) => (v >= i64(0))), completes(c, (a, n) => ((n >= i64(0)) && (n <= i64(1000000)))))
>   ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
> )(
>   coro((first : i64) => {
>     mut(sum) := i64(0);
>     mut(n) := i64(0);
>     mut(x) := first;
>     while((x >= i64(0)) && (n < i64(1000000)), {
>       invariant((n >= i64(0)) && (n <= i64(1000000)) && (sum >= i64(0)) && (sum <= (n * i64(1000000))) && (x < i64(1000000)));
>       sum = (sum + x);
>       n = (n + i64(1));
>       x = yield(sum / n);
>     });
>     n
>   })
> );
>
> // A script: each clause relates a value that leaves to the argument of the same resume.
> exchange :: (
>   fn(
>     ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000)))), yields(c, (a, v) => (v == (a * i64(2)))), completes(c, (a, r) => (r >= a)))
>   ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
> )(
>   coro((first : i64) => {
>     second := yield(first * i64(2));
>     first + second
>   })
> );
>
> // A `&mut` argument: `old(...)` is its value when the resume began.
> fill :: (
>   fn(
>     ensures(accepts(c, buf => (buf.len() < usize(4096))), yields(c, (buf, n) => (n == (old(buf.len()) + usize(1)))))
>   ) -> (c : Impl(Coroutine(&mut ArrayList(u8))(Yield := usize, Return := unit)))
> )(
>   coro((first : &mut ArrayList(u8)) => {
>     first.push(u8(0));
>     mut(n) := first.len();
>     while(true, {
>       buf := yield(n);
>       buf.push(u8(0));
>       n = buf.len();
>     });
>   })
> );
> ```
>
> `running_mean` stops after a million items because nothing else bounds `sum`: `accepts` bounds one argument, not how many arrive (VERDICTS-118 `d1`, `d2`).
>
> | Form | Meaning | Run-time check (CV-1a) | Body side (CV-1b) | Consumer side (CV-1b) |
> | --- | --- | --- | --- | --- |
> | `accepts(c, a => P)` | A `requires` of `resume` | Where a resume enters: at the body's start for the parameter, where each `yield` resumes for its value. Kept as every `requires` entry guard is, under both values of `--proved-checks` | Assumed there | Proved at each verified `c.resume(a)` |
> | `yields(c, (a, v) => P)` | An `ensures` of `resume` on the `.Yielded(v)` arm: G15 with the argument in scope | Before each `yield`, after its operand | Proved at each `yield` | Assumed in the `.Yielded(v)` arm |
> | `completes(c, (a, r) => P)` | An `ensures` on the `.Complete(r)` arm | Before each `return(r)`, at the body's end, at a `try`'s failure exit (C14) | Proved at each | Assumed in the `.Complete(r)` arm |
>
> **What a clause reads.**
>
> - `v` or `r`: the value about to leave. One that is not `Copy` is read through a borrow, as in G15.
> - The function's parameters, by G15's rule (GENERATORS §7): one the coroutine captures is read directly; a `&mut` parameter, or one it does not capture, only through `old(...)`, taken once when the coroutine is made.
> - `a`, as a parameter of `resume` is read in a contract:
>
>   | | `R <: Copy` (a value, a shared `&T`) | Any other `R` (`&mut T`, an owned type that is not `Copy`) |
>   | --- | --- | --- |
>   | `accepts` | read directly | read directly: the check runs before the body owns the argument |
>   | `yields`, `completes` | read directly | only inside `old(...)`: `old(e)` is `e` evaluated where the resume enters, after the `accepts` check; its value is `Copy` |
>
>   An owned argument is moved into the body, so its state on entry is the only one a clause can state. Through a `&mut` there is a second state, the referent when the resume returns: a plain read of `a` is reserved for it, as `x.*` beside `old(x.*)` in an `ensures` (Q15), and is E0948 in CV-1a. One `old(...)` reads `a` or the function's parameters, not both. An `old(...)` that reads `a` in `accepts` is E0948.
> - `yields` takes one binder on an `Iterator` result and two on a `Coroutine` result; `_` names a binder the clause does not read.
>
> **Where the checks are.** `yields` and `completes` are checked wherever an `ensures` is asserted, `accepts` wherever a `requires` entry guard is: every module once DEFAULT_ON_VERIFICATION SE has landed. `--proved-checks erase` removes a `yields` or `completes` check only when CV-1b has proved it, by SAFE_MODE_5B §5.1. It never removes an `accepts` check: that guard is what makes `accepts` an enforced assumption for the body's proofs, and its callers reach it through `Impl`, a generic or a `Dyn` that names no creating function. The slot that holds `a` and the `old(...)` snapshots are set where a resume enters and are never frame fields.
>
> **E0948**, the form error G15a introduced, covers the three forms: a wrong binder count (the help gives the shape for that result); a first argument that is not the function's labelled coroutine result; a clause that is not a whole `ensures(...)` argument; a function whose body does not end in the `coro` expression (a hand-written coroutine states its contract on `resume`); a parameter or `a` read outside the rules above; a predicate that cannot run, until CV-1b proves such a clause.

**COROUTINES.md §6, the paragraph "`accepts` where the creating function is no longer named":** replace "Under a verify pragma, where a coroutine" by "Where the verifier walks a function in which a coroutine".

**COROUTINES.md §6, the stage table, the CV-1 row replaced by two:**

| Stage | With | Content |
| --- | --- | --- |
| **CV-1a** | C-3 (v0.2.89) | `accepts`, `yields`, `completes` as spec forms; E0948; the run-time checks above; a function that states one is `subset-error` in the verifier, never `ok`. §6's fixtures in `tests/generators/spec/` (VERDICTS-118) |
| **CV-1b** | after G15b, lane E (target v0.2.90) | The proofs: stage 1 of G15 with one more binder. The body owes `yields` and `completes` at their sites and assumes `accepts` where a resume enters; a consumer owes `accepts` at `c.resume(a)` and assumes the arm's clause; a proved check is erased by SAFE_MODE_5B §5.1. Needs Q14 |

**COROUTINES.md §1, the "Reserved names" row, appended:** "`accepts` and `completes` join `yields` as spec forms: a binding of either name is E0407."

**COROUTINES.md §10, the C-3 row:** Content becomes "C14; CV-1a (§6): the three forms, E0948, the run-time checks at every exit kind including a `try` failure; the six hand-overs of VERDICTS-118". Gate becomes "§6's fixtures (`tests/generators/spec.tsv`); the three violation cli-cases; `tests/generators/model.yo` renames its `accepts`". A row after it: "**CV-1b** | v0.2.90, after G15b | A | The proofs (§6) | M | the fixtures' CV-1b column".

**COROUTINES.md §11, open questions, two rows added:**

| | Question | Position |
| --- | --- | --- |
| **Q14** | A name, in the body, for the argument of the resume in progress. Without one a clause that reads `a` proves only where no loop head lies between the argument's binding and the exit (VERDICTS-118 `d3`–`d5`) | Open; decided before the freeze. Either the verifier proves `l == a` itself for a local a loop assigns from a `yield`, or a ghost form is added, whose name is then reserved (E0407) |
| **Q15** | A plain read of `a` at a `&mut` argument in `yields` and `completes`: the referent when the resume returns | Reserved, E0948 in CV-1a. With CV-1b it is either run (the entry pointer kept for the resume) or a clause that must be proved (D14) |

**COROUTINES.md, "Audit #2215", row 6, Status:** "6.1 decided (ruling 2). 6.2–6.4 decided by VERDICTS-118: the example is rewritten with a bounded count and a script twin (6.2; the body-side name is Q14); `a` is read directly iff `R` is `Copy`, otherwise through `old(...)` taken where the resume enters (6.3); G15's parameter rule is inherited as built and §6's fixtures are in `tests/generators/spec/` (6.4)."

**GENERATORS.md §7, "As built", one sentence added (if the maintainer adopts amendment 3 for `yields` too):** "A `yields` clause no check reaches (a hand-written iterator's result, a clause that is not a whole `ensures` argument) is E0948; the contract of a hand-written iterator is an `ensures` on its `next`." §9.4's `yields-hand-written` row then expects a form error.

**ROADMAP, v0.2.90 row:** add "COROUTINES CV-1b after G15b".

## Found while probing

To file; none is filed by this verdict.

1. **S2, G15a: a `yields` clause that nothing checks is accepted in silence** (F14). `f2`: a function body that binds a local before its `gen` expression gets no run-time check, and `yo verify` says the clause is an assert at each `yield`. Cause (read): the splice requires a body of exactly one expression (`_body_gen_call`) while the verifier's string asks only that the body end in `gen` (`_tail_is_gen`). `f3`: a `yields` inside a conjunction is collected by neither. `f1`, the hand-written iterator, is by design, and F4 turns it into a build failure in v0.2.90.
2. **S3, G15a: a `yields` clause that cannot run is an uncoded error** (F13, `c4`). `splice_yields_checks` does not ask `ensures_is_runtime_checkable`, so the assert it builds reaches the ghost-only check. The ordinary twin compiles (`c4b`).
3. **C-3's build breaks `tests/generators/model.yo`** unless it renames the function `accepts` at line 804 (F15).
4. **`contract_runtime_ensures_on` is stale on `v0289/se`** (F3): there, a `Pragma.Verify` module asserts its `ensures` and not its `yields`. Harmless while a `yields` function is `subset-error` in such a module; it must go with SE-A.
5. **A `:=` of a block whose value is a reference binding is E0926** (F9, `i2`, on 0.2.87 and on the P1b build). One more row for VERDICTS-117's P1b-1b.
6. **`old(...)` in a `requires` is accepted** (`c3`). Entry is the only state there, so it means nothing. A question for `issues/questions/`, not a bug.

## What would change my mind

| Toward | Evidence |
| --- | --- |
| Proofs in C-3 | G15b lands first and its walk handles a `yield` that returns a value with no new term kind. Then CV-1b's body side is days, and it could ride C-3 if v0.2.89 has room; the consumer side still waits on CV-0 |
| The lane's "`old(a.*)` only, for good" at `&mut` | A census of the eval arm's `&mut` tasks in which no contract a model writes speaks of the state after the resume. I expect the opposite |
| Reading a non-`Copy` `a` directly in `yields` | Nothing at run time: the body may have consumed it (F5). A proof-only reading is CV-1b's to weigh |
| N1 over N3 for Q14 | G15b's loop handling has no place to add a checked conjunct, or the eval shows models expect to write the fact |
| Keeping G15a's silent shapes | Nothing. `f2` is a stated contract, a violating run and exit 0 |

## Probes

`v118-probes/` (sources only; binaries removed). "lane" is the 02:36 build of `v0289/coro`, run with its own `std`.

| Files | Shape | Result |
| --- | --- | --- |
| `a0` | The corpus `coro-running-mean`; `yo verify` on it | runs `10 15 done 2`; `outside-subset` |
| `b1`, `b2c`, `b3`, `b4`, `b5` | CV-1a's checks by hand at `i64`, `&World`, `&mut World`, `String`, `&mut ArrayList(u8)` | each runs, and stops with `accepts failed` on the violating resume |
| `b2`, `b2b`, `i1`, `i2` | A block whose value is the bound reference, after `=` and `:=` | E0926 (lane, P1b build, 0.2.87) |
| `b3b` | The post-resume referent read through a second name | E0901, E0911 |
| `c1`, `c1b`, `c2`, `c2b`, `c3` | Ordinary `ensures`/`requires`: a consumed parameter; `old` of it; `&mut` two-state; `old` of a non-`Copy`; `old` in `requires` | E0901; runs; runs; E0901; accepted |
| `c4`, `c4b`, `c5`, `c6` | `yields` over a `forall`; the ordinary twin; `_` binder; `invariant` in a `coro` loop | uncoded error; compiles; runs; not asserted |
| `d1`, `d2` | `running_mean`'s body as a model, as written and repaired | refuted (two obligations); `ok` |
| `d3`, `d4`, `d5` | Clauses that read `a`: a script; a loop; the loop with `x == a_cur` | `ok`; refuted; `ok` |
| `e1` | A user function named `yields` | E0407 on the lane build; accepted by 0.2.87 |
| `f1`, `f2`, `f3` | `yields` on a hand-written iterator; after a statement; inside `&&` | each prints `1 0 -1`, exit 0; `subset-error` in `verify` |
| `g1` | `try` in a `coro` body | `.Complete(.Err(-7))` |
| `h1` | §6's three examples | parse and are `yo fmt`-stable (lane formatter) |

## Maintainer summary

The lane's plan for C-3 is right in outline: build the three contract forms as run-time checks now, the way `yields` was built for generators in G15a, and leave the proofs to the lane that proves `yields`. I add four things. A failed `try` ends a coroutine, so it is a place `completes` must be checked. No text should say "without `Pragma.Verify`", because that pragma is deleted two releases later; the checks simply run where contracts run. A clause that nothing checks must be an error: I found that the generator version accepts three such shapes today and one of them lets a violated contract run to exit 0 while the verifier says it is asserted. And C-3 must leave six hooks so the proofs and `--proved-checks erase` fit later. On "never elided": `accepts` is a precondition of `resume`, and precondition guards are already never erased, so it needs no special rule. On what a check may read as the resume's argument: read it directly when its type is `Copy`; otherwise through `old(...)`, a copy taken when the resume begins. That one rule covers `&mut` and owned arguments, and it is how ordinary contracts already behave. The plan's `running_mean` example is refuted by the verifier as written, because the running sum can wrap; bounding the argument cannot fix that, so the example gets a bounded count, and the clauses about the argument move to a second, loop-free example that does prove. One decision has a freeze date: how a loop's invariant refers to the argument being processed.
