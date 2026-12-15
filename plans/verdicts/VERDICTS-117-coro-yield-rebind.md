# VERDICTS-117 — `world = yield(...)` at a reference resume type: the gap is in `=`, not in `coro` (Fable 5.2, 2026-12-12)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's. Nothing in the repository was edited; the plan edits are under "Text to paste". The probes are `v117-probes/` beside this file.

Fact base: `origin/develop` `73b10808a`; the released `yo 0.2.87`; the C-1 lane's worktree `v0289/coro` at `53d6e3b30` plus its uncommitted tree, and the binary it built at 20:13 on 2026-12-12 (before its yield-projection edit was built). COROUTINES, VERDICTS-98, -106, -41, -76, BORROW_CHECKER_COMPLETENESS §7, VALUES_AND_OWNERSHIP §4, POST_VBD_PLAN §4. **measured** = run today; **read** = from a plan or the source; **predicted** = follows from read source, not run. *Judgment* marks an assessment.

## The question

The C-1 lane found that `world = yield(...)` with `world : &World` is E0926, because `r = f(..)` on a reference binding is rejected for every call, and `r = &f(..).*` is "not yet admitted (P1b)". It offered (a) P1b for call results in general, (b) a `coro`-only exemption for `r = yield(e)`, (c) ship C-1 with the gap and move the corpus rows to `w := yield(...)`. Later it added that `w := yield(...)` at a bare `&T` also fails, and that it is fixing that by making the `yield` a projection call "whose result has no local roots".

## Verdict

**Option (a), narrowed to one rule and split from P1b's place work. `r = e` with a reference on the right is a re-point by type; `yield` is one more call. No `coro` exemption, and the corpus rows keep their shape.**

| | Ruling | Confidence |
| --- | --- | --- |
| **(a′)** | **Adopt.** P1b-1: the right side of `=` into a reference-typed place is a reference expression (R-ASSIGN below). P1b-1a (call and chain leaves) is a v0.2.89 PR of its own, off develop, independent of C-1. `coro-arg-rebound-by-yield` and `coro-arg-per-resume-places` stay as written and go green when both have landed | 75% |
| (c) | Runner-up, and right about sequencing only: C-1's surface PR does not wait for P1b-1a. Wrong to rewrite the two rows and to leave P1b at "before C-4's docs" with no scope | 15% |
| (b) | Reject. Once the `yield` is a projection call, (b) is P1b-1a with one extra condition (`is this call a yield`). Same code, less language | 5% |
| other | | 5% |

| Part | Ruling |
| --- | --- |
| Is `r = f(..)` ambiguous between re-point and write-through? | Not in the design: the left side's type decides (R1, VERDICTS-23 and -41). The compiler says the opposite today, and no document states the rule for `=`. State it (R-ASSIGN) |
| Is the rebinding form part of 0.3's `coro` surface? | It is not a `coro` feature. `yield(e)` is an expression of type `R`; whatever a call result of type `R` may do, it may do. The rule that makes it work is base-language, and 0.3 needs it with or without `coro` (F6, F7) |
| The lane's projection fix | Right classification, wrong origin. The `yield`'s reference must carry a rigid origin, fresh per `yield` expression. An empty origin is `static` (F12–F14) |
| P1b's scope | P1b-1a v0.2.89; P1b-1b v0.2.90; P1b-2 unscheduled |
| What is taught | One loop shape for every `R`: `mut(x) := first; while(c, { …; x = yield(v); })`. Scripts name each answer: `hello := yield(…)`. Nothing is taught from a build without P1b-1a |

## Facts relied on

| # | Fact | Label |
| --- | --- | --- |
| F1 | `r = pick(&x, &y)` with `mut(r) := &x` and `pick : -> &World` is E0926: "writing the value it refers to is spelled `r.* = …`" (`a1`). `r = &pick(&x, &y).*` is "not yet admitted" (`a2`) | measured, 0.2.87 |
| F2 | The two-statement form is accepted and sound: `s := pick(&x, &y); r = s;` checks, runs under ASan in a loop (`b4`, `b5`), and gives E0911 for a write of a root while `r` is live (`b4`), a root in an inner block (`e1`), a loop-body root read at the next iteration (`e2`), a write under a `&mut` (`e4`), and E0901 for the moved `&mut` source (`e3`) | measured |
| F3 | `r = s` between reference bindings is admitted by a syntactic test: both sides are atoms, the left a local borrow, the right a "reference binding" (`is_reference_repoint_by_move`, VERDICTS-76 row 10). `r = &place` is a second syntactic form. Every other right side reaches E0926 kind 1, whatever its type | read: `src/evaluator/exprs/initialization-assignment.yo:1821`, `assignment.yo:3054` (line numbers here and below are the lane worktree's) |
| F4 | A call of a `-> &T` function has ExprInfo type `T` (the place) with its mode in a side table; it "is the reference VALUE where a reference is expected" and reads as the place where a value is expected (VERDICTS-41, decision 24). So `get(&x) + i64(1)`, `(t : i64) = get(&x)`, `y = get(&x)` and `r.* = get(&x)` all check (`d1`–`d4`), while `n + i64(1)` with `n : &i64` is E0926 | measured; the rule is read |
| F5 | E0926's help at F1 is wrong twice. For a move-only pointee `r.* = pick(..)` is E0901 (`b3`). For a `Copy` pointee `r.* = get(&x)` compiles and copies the referent over `r`'s old target (`d3`): following the help turns a rejected re-point into an accepted write of another meaning | measured |
| F6 | Holders already take a call result through `=`: `h.r = pick(&x, &y)`, `h = H(r : pick(..))`, `o = .Some(pick(..))` check and run (`b6`, `b7`), and their loans are right (E0911 on a root's write, `m1`; on an inner-block root, `m2`). On the lane build `feed = yield(…)` with `Feed :: struct(world : &World, n : i64)` checks (`h5`). Only the bare reference binding is refused | measured |
| F7 | Other reference-typed right sides are refused the same way: `r = cond(c => &z, true => &x)` (`d7`), `r = { s := get(&z); s }` (`d6`), `r = ident(&y)` (`f4`), `r = t` where `t := ident(&y)` is a `&World` local (`f1`), `r = s` where `(s : &i64) = get(&z)` (`d5`). `v := cond(…); r = v` is accepted (`f3`) | measured |
| F8 | The adopted design contains the rebinding. C16's argument (§3, "Rebinding keeps the post-RHS order"), the C-0b model, both corpus rows (`tests/generators/corpus/coro-arg-rebound-by-yield.yo`, `coro-arg-per-resume-places.yo`), the frozen eval guide ("reassign it with the yield's value", `scripts/eval/coroutines/guide-C.md:13`), its reference solution (`w = yield(next)`, `ref-C.yo:104`), VERDICTS-106's pack entry and the lane's own E0942 help ("keep the next argument: `x = yield(...)`", `src/evaluator/builtins/gen.yo:2255`) all use it | read |
| F9 | The lane's rewritten tests show the fresh-binding form's cost in a loop: the first step is hoisted out and the yielded value is carried in an extra local (`over`, `n`) across the `yield` (`tests/coroutines.test.yo:91–102`, `:120–127`), against one rotating variable in the corpus rows | read |
| F10 | On the lane's 20:13 build, `w := yield(over)` at `R = &World` fails ("arg has no ExprInfo", `c1`), `world = yield(…)` is E0926 (`c2`), and `w := yield(..); world = w` is E0926 (`c3`) | measured |
| F11 | The lane's edit records a reference `yield` in `g_yield_reference_modes`, types the node as the pointee, and makes `projection_call_mode_of` / `call_projection_mode` answer for it; codegen emits `(*__yo_arg)`. `unsize(&a)` is the precedent, and `.github/instructions/c-codegen.instructions.md` requires this representation for a call that yields a reference | read: the worktree diff |
| F12 | The same edit makes `_origin_of_into` and `projection_call_root_args` return nothing for that node. A parameter is different: `rigid_param_slot` gives `first : &World` the rigid origin name `first#0` (O-3) | read: `src/evaluator/utils.yo:11650`, `:11057`, `:13573` |
| F13 | An empty origin is `static`: on the lane build, storing the parameter into a `static`-typed sink is E0923 from the base checker, "the value holds `first`" (`k3`, a field of a module-level struct; `k5b`, a `&(World, static)` parameter of a callee that stores). The same store of a `yield`'s value passes `check` (`k4`). Its run was not measured: codegen of a bare-reference `yield` fails on that build | measured (`check`); the cause is predicted from F12 |
| F14 | The lane's ρ pass (`_BodyCheck`) is a walk of the body's own text. It cannot see a callee's body, and it treats `atom = v` as a rebinding, not a store (`_stores_of`) | read: `src/evaluator/builtins/gen.yo:1534–1700` |
| F15 | `G = .Some(&w)` into a module-level `(mut(G) : Option(&(World, static)))` passes `yo check` for a local `w`, a parameter, and a `coro` parameter; ASan reports stack-use-after-return (`j1r`, `i1`; `h1`, `h2`, `h4` check on the lane build). The declaration form, a field store and a call argument reject it (`j3`, `j7`, `j4`) | measured, 0.2.87 and the lane build |
| F16 | `t := stepm(m); m = t;` with `stepm : fn(&mut Node) -> &mut Node` is E0911 ("`t` borrows from `m`'s current target"); the `&` twin is accepted (`l1`) | measured |
| F17 | P1b has no row, scope or release in any plan: one sentence in P1's row and two diagnostics | read |

## E0926 and the rule for `=`

Decision 24 gives a `-> &T` call two readings, picked by what the position expects (F4). VERDICTS-41 applied that to `:=` (an unannotated binding expects a reference) and to results. Nobody applied it to `=`. The assignment path instead asks about the *form* of the right side (F3), so a right side that is a reference by type but not one of two forms falls to E0926 kind 1, which then describes it as a value.

The rule, which needs no new concept:

> **R-ASSIGN.** In `lhs = e`, the left side's type is the expectation.
> - `lhs : &T` or `&mut T` (a `mut` reference binding, a reference field `h.r`, `rp.*` with `rp : &mut &T`): `e` must be a reference expression of that mode and pointee. By R-TAIL's leaf rule, every leaf of `e`'s result chain is a lend, a reference binding read, a projection call (`unsize(&a)` and a `yield` at a reference resume type are two), or an expression of reference type (a generic result, a field read, a payload). The store is a re-point.
> - A write through a reference is spelled `r.* = v` and nothing else.
> - `lhs : &T` and `e : T`: E0926 kind 1, with today's help, which is correct there.
> - Loans are `bind` on `=`: KILL the old entry at a definite assignment, GEN `origin_of(e)`, join at merges (P1's rule). A `&mut` `e` is moved in. A temporary root in `e` is the E0911 a `:=` gives. Decision 38 A is unchanged.
> - The test of the rule: `r = e` has the verdict and the loans of `t := e; r = t;` for a fresh `t`.

So `r = f(..)` was never ambiguous on paper: `r = …` cannot write through, because E0926 forbids exactly that. What must be settled explicitly is the sentence above, in VALUES_AND_OWNERSHIP §4 and in `yo explain E0926`, because today the compiler's message asserts the other reading and its help produces a program that compiles and means something else (F5).

One thing I do not rule on: a call result reads its referent with no `.*` where a binding may not (F4). That is decision 24's recorded difference, it now also applies to `yield(v) + i64(1)` at `R = &i64`, and it sits badly with "`.*` is the only dereference". It changes what type-checks, so it is a question for before the freeze, with a census; file it under `issues/questions/`.

## Why (a′), not (b) or (c)

- **(b) has nothing left to exempt.** Its soundness condition, "`r` is dead at the next `yield`", is C16's liveness clause plus the ordinary KILL of an assignment. With the `yield` a projection call (F11), the evaluator change for (b) is "accept a projection call on the right of a reference binding's `=`, if it is a `yield`". Dropping the last five words is P1b-1a.
- **(c) changes the design to fit the checker.** The rebinding is in the model, the corpus, the eval and the pack (F8). Moving the rows to `w := yield(...)` would record the gap as the design. And (c)'s workaround did not exist when it was proposed (F10).
- **(a′) is small because both halves exist.** `t := f(..)` binds a reference with the call's roots; `r = t` joins them into `r` (F2). Holders already do the fused form (F6). P1b-1a routes a reference binding's `=` through the same `bind`. *Judgment*: 150–300 lines and its rows, S to M; not measured.
- **It is needed without `coro`.** `h.r = f(..)` is accepted and `r = f(..)` is not (F6); `r = v` works when `v := cond(…)` and fails for `cond(…)` itself (F7). A model that learns one of these will write the other.

## P1b, scoped

| Piece | Content | Release |
| --- | --- | --- |
| **P1b-1a** | R-ASSIGN for a projection-call leaf and for a chain of reference leaves (`cond`, `match`, block). E0926 kind 1 fires only for a value right side | v0.2.89, lane A or the C-1 lane after its surface PR; a PR of its own off develop. Gates C-4 and COROUTINES §9 row 3's eval arms |
| **P1b-1b** | R-ASSIGN for reference-typed values: `r = t` for any `t : &T` (`f1`, `d5`), `r = ident(&y)`, `r = h.r`. It meets the two open 2026-11-22 issues (a `.*` of a call result typed as a reference; a bare read of a shared reference field) | v0.2.90 |
| **P1b-2** | `&place` whose place is behind an index, a `.*` or a call (`r = &xs(i)`, `r = &s.*`), and a `&mut` re-point to a result derived from `r` through a call (`m = advance(m)`, F16). Tied to the element-place limits of local borrows; not designed here | unscheduled; additive after 0.3 |

If P1b-1a slips, it slips to v0.2.90 ahead of C-4, and C-4 does not start its text before it merges. The freeze (v0.2.94) is not at risk.

## The lane's projection fix

**Right:** at a reference resume type the `yield` node is a reference source of the call kind. That is C3 ("typed like a call"), it follows the `unsize` precedent (F11), and it makes `w := yield(e)`, `f(yield(e))`, `yield(e).field` and a `match` scrutinee work by existing rules. The parameter and a struct-of-borrows `R` are untouched, as the lane says.

**Wrong as written:** "no local roots, as a reference parameter's has none". A reference parameter has no *place* in the body, but it has a rigid origin *name* (F12). The edit gives the `yield` the empty origin, which is `static`. COROUTINES §3 says the opposite: "one rigid origin per way in: one for the parameter and one for the value of each `yield` expression". The difference is observable (F13): the base checker rejects the parameter at a `static` sink and accepts the `yield`'s value. "C16 stays the soundness rule" does not cover it, because the ρ pass reads only the body's text (F14), and §3's "callee" exit rests on the call rule seeing the argument's origin.

Required in C-1:

1. `_origin_of_into` gives a reference `yield` one rigid entry, fresh per `yield` expression, in the binder's `#` namespace, so `is_rigid_origin_name` holds and `origin_name_phrase` can say "the resume argument this `yield` received". Never an empty set.
2. C2's exits and the store exits are E0923 and E0909 from the base calculus on that origin. The ρ pass keeps the liveness clause (E0942) and is a second line for the rest, not the only one.
3. Each C16 and C2 negative row of §8 gets a twin whose ρ-value comes from a `yield`, at `&T` and at `&mut T`. New pairs for the `static` exits are in "Text to paste".
4. The lane confirms that the origin of a struct-of-borrows `yield` (`k1`: "the value holds `world`") is rigid per `yield` and not a name shared with the parameter. Not blocking; liveness closes the difference either way.

**Bearing on (a)/(b)/(c):** with the fix, `w := yield(e)` is a reference binding, so `w := yield(e); world = w;` is VERDICTS-76's re-point by move and should work in C-1 with no new rule; C-1 adds it as a row. `world = yield(e)` is then the same statement fused, which is P1b-1a. This is what removes (b).

## What is taught

- `w := yield(...)` is not the better form in general. It is the right form in a script (the handshake already uses it). In a loop it forces a rotation: the first step is written outside the loop and the next yielded value is carried in a second variable (F9). The predicted first-attempt error is reading `first` inside the loop, which is `controller_bad`, and the natural repair of that E0942 is the rebinding. *Judgment*; the eval arm measures it.
- The docs, the pack and `yo explain` teach one sentence for owned and borrowed `R` alike: "`yield(e)` has type `R`; bind it or assign it like a call's result. With a borrowed `R` the value is good until the next `yield`." The loop shape is `x = yield(v)`; VERDICTS-106's pack entry stands.
- Meanwhile: no guide, doc or eval run is produced from a build without P1b-1a. C-1's tests use `w := yield(e)` and the two-statement rotation, and keep both corpus rows as pending. C-1's E0942 help says `w := yield(...)` until P1b-1a flips it to `x = yield(...)`. No text ever suggests `world.* = …`.
- The eval arm records, per task, which form each model wrote at `R = &World`.

## Text to paste

**BORROW_CHECKER_COMPLETENESS.md §7, P1's row:** replace "A call, an index or a `.*` target stays rejected ("not yet admitted", P1b)" by "A reference on the right is P1b-1; a place behind an index, a `.*` or a call is P1b-2". Two rows after P1:

| # | Shape | Yo design | Depends on | Tests | Seed gate |
| --- | --- | --- | --- | --- | --- |
| P1b-1 | **a reference on the right of `=`** (`r = f(..)`, `r = cond(c => &a, true => &b)`, `r = t`) | R-ASSIGN (VERDICTS-117): the left side's type is the expectation; a reference-typed place takes a reference expression by R-TAIL's leaf rule and the store is a re-point; a write through is `r.* = v` only; E0926 kind 1 is for a value right side. Loans are `bind` on `=`; the verdict equals `t := e; r = t;`. P1b-1a: projection-call and chain leaves (v0.2.89). P1b-1b: reference-typed values (v0.2.90) | P1, R-TAIL | `repoint-call-result` (pos, run), `-root-written` (neg E0911), `-inner-local` (neg E0911), `-loop-local` (neg E0911), `-mut-moved` (pos; neg E0911 and E0901), `-temporary-root` (neg E0911), `repoint-chain` (pos), `repoint-value-rhs` (neg E0926); each also in the two-statement spelling, as a differential pair | no |
| P1b-2 | a re-point to a place behind an index, a `.*` or a call; `m = advance(m)` for `&mut` | not designed | the element-place rules of local borrows | `repoint-call-mut-self-derived` (a recorded divergence from Rust) | — |

**VALUES_AND_OWNERSHIP.md §4, "Re-pointing", one sentence added:** "The left side decides: `r = e` stores a reference into `r`, and `e` is any reference expression (a lend, a reference binding, a call that returns one, a `cond` or `match` of those); `r.* = e` stores a value into what `r` refers to. Neither is ever read as the other (VERDICTS-117)."

**COROUTINES.md §2, C3, appended:** "At a reference `R` the `yield` is a reference expression, as a call returning `&T` is: it binds (`w := yield(e)`), re-points (`w = yield(e)`, BORROW_CHECKER_COMPLETENESS P1b-1), is passed to a reference parameter and is read through `.`."

**COROUTINES.md §3, after "Rigid means no origin the coroutine's type carries contains it":** "In the compiler each is a rigid origin name the base checker sees (the parameter's, and one per `yield` expression), never the empty origin, which is `static`. C2's exits and the store exits are E0923 and E0909 from O3 and O10 on that name; the body pass that tracks ρ-bindings enforces the liveness clause and is not the only check of any exit (VERDICTS-117)."

**COROUTINES.md §8, negative rows added:**

| Row | Shape | Expect | Rule |
| --- | --- | --- | --- |
| `coro-yield-arg-in-static-holder` | `S.r = .Some(yield(v))` with `S.r : Option(&(World, static))`; twin with `first` | E0923 | C16, O10 |
| `coro-yield-arg-to-static-param` | `keep(yield(v))` with `keep : fn(r : &(World, static))`; twin with `first` | E0923 | C16, O10 |
| `coro-arg-stored-in-global` | `G = .Some(first)` and `G = .Some(yield(v))` with a module-level `G : Option(&(World, static))` | E0923 | C16, O10; needs F15's fix |
| `coro-yield-arg-*` | A twin of each C16 and C2 negative row with the ρ-value taken from a `yield`, at `&T` and at `&mut T` | as the original | C16, C2 |

**§8, positive rows added:** `coro-arg-fresh-binding` (`w := yield(v)` at `&T` and `&mut T`, runs); `coro-arg-fresh-then-repoint` (`w := yield(v); world = w;`, runs); `coro-arg-two-fresh-in-one-scope` (two successive `w1 := yield(..)`, `w2 := yield(..)` in the body's top scope, at `&World` and at `Feed`; accepted, see "Found while probing" 2). `coro-arg-rebound-by-yield` and `coro-arg-per-resume-places` are unchanged and are pending on P1b-1a.

**COROUTINES.md §10:** C-1's row gains "the `yield`'s rigid origin and the `static`-exit rows (VERDICTS-117)". A row before C-4: "**P1b-1a** | v0.2.89 | no | R-ASSIGN for call and chain leaves (BORROW_CHECKER_COMPLETENESS §7); flips the two pending rows and C-1's E0942 help | S–M | its rows in both spellings; G-B negatives under ASan". C-4's row gains "after P1b-1a". §9 row 3 gains "on a build with P1b-1a".

**`yo explain E0926`, the sentence on `r = v`:** "`r = v` with `v` a value is this error (`r.* = v` writes the referent). `r = e` with `e` a reference re-points `r`."

**POST_VBD_PLAN §4 and ROADMAP, v0.2.89 row:** add "P1b-1a". v0.2.90: add "P1b-1b".

## Found while probing

To file; none is filed by this verdict.

1. **S1, general, not about coroutines** (F15). An assignment to a whole module-level binding typed over `static` accepts any reference: `G = .Some(&w)` for a local `w`. `yo check` passes on 0.2.87; ASan reports stack-use-after-return. Reproducer: `v117-probes/j1r.yo`. Direction (read, not tested): the whole-variable `=` path in `src/evaluator/exprs/assignment.yo` never calls `_static_value_offense`; the property-store path does (line 2504). It is §3's "module-level place" exit, so it is a hard prerequisite of the v0.2.89 cut that carries `coro`. I did not find it among the open issue titles on `73b10808a`.
2. **C-1 lane, a false E0942.** `f := yield(a > i64(0))` at `R = Feed`, last read before the next `yield` but in scope across it, is rejected with "its drop at the end of its scope reads it" (`k6`). `Feed` is a struct of a reference and an integer and has no drop glue (§3, Q11). Likely `type_needs_drop` answering for an origin-carrying struct.
3. **S3 diagnostic** (F5). E0926 kind 1 on a reference right side advises `r.* = …`. P1b-1a removes it; if C-1 merges first, that case says "bind it first: `s := f(..); r = s;`".
4. **P1b-1b's cases, each a valid program rejected** (F7): `r = t` where `t := ident(&y)`; `r = s` where `(s : &i64) = get(&z)` though `s := get(&z)` works (`d5` against `e7`).
5. **A question for `issues/questions/`**: whether a call result keeps its implicit referent read when a binding has none (F4).

## What would change my mind

| Toward | Evidence |
| --- | --- |
| (c), with P1b-1a after 0.3 | P1b-1a turns out not to be a composition: a negative row passes in the fused spelling and fails in the two-statement one, and the cause is not a one-site fix. Then the rows stay pending and the docs teach the two-statement rotation |
| Teaching `w := yield(...)` first | On the eval arm, models write the fresh-binding rotation unprompted at least as correctly as the rebinding. That changes the docs' first example only; R-ASSIGN is needed regardless |
| The empty origin being acceptable | Nothing. `k4` against `k3` is a difference in verdicts for the same store |
| Dropping P1b-1b from 0.3 | Its fix needs the two reference representations unified. Then it moves after 0.3 with its E0926 text corrected |

## Probes

`v117-probes/` (sources only; binaries removed). `yo` is 0.2.87; "lane" is the 20:13 build of `v0289/coro`.

| Files | Shape | Result |
| --- | --- | --- |
| `a1`–`a5` | `r = f(..)`; `r = &f(..).*`; `r = s`; `r = &s.*`; `w := f(..)` in a loop | E0926; not admitted; ok; not admitted; ok |
| `b1`, `b2`, `b4`, `b5` | `r = s` then a root written, an inner root, a call-bound `s`, in a loop | E0911, E0911, E0911, runs `2 2 2 2` |
| `b3`, `d1`–`d4` | `r.* = f(..)` move-only; a call result as a value, an operand, through `r.*`, into a value | E0901; all four ok |
| `b6`, `b7`, `m1`, `m2` | Holders taking a call result through `=` | run; E0911, E0911 |
| `d5`–`d7`, `e7`, `f1`, `f3`–`f6` | Other reference right sides | E0926 except `e7`, `f3`, `f6` |
| `e1`–`e4`, `e6`, `l1` | Soundness of the two-statement form; a parameter-bound `mut(w) := first; w = other`; a cursor through a call | E0911, E0911, E0901, E0911; ok; `&` ok, `&mut` E0911 |
| `c1`–`c3` (lane) | `w := yield`, `world = yield`, both, at `&World` | internal error; E0926; E0926 |
| `h1`–`h5` (lane) | The argument into a module-level `G`; `feed = yield(…)` | `h1`, `h2`, `h4` accepted (F15); `h3` E0942 (finding 2); `h5` ok |
| `i1`, `j1`, `j1r`, `j3`–`j7` | F15 on 0.2.87 | `i1`, `j1`, `j1r`, `j5` accepted, ASan error on `i1` and `j1r`; `j3`, `j4`, `j7` E0923 |
| `k1`–`k7`, `k5b` (lane) | `static` sinks from the parameter and from a `yield` | `k1`–`k3`, `k5b` E0923; `k4` accepted; `k5` internal error; `k6` E0942; `k7` ok |

## Maintainer summary

The lane hit a real gap, but it is in assignment, not in coroutines. Yo's rule is that the left side of `=` says what is expected: `r = e` puts a reference into `r`, and `r.* = e` writes the value `r` points at. The compiler only recognises two spellings of the first (`r = &place`, `r = other_ref`) and reports everything else, including `r = f(..)`, as if the author had meant the second; its help then suggests a program that can compile and do something different. Struct fields and `Option` payloads already accept `h.r = f(..)`. So I rule for the general fix, narrowed to "a reference on the right of `=`" (P1b-1a, a small PR of its own in v0.2.89, because binding the call first and then assigning already works and is sound), not for a `coro`-only exemption and not for rewriting the corpus. C-1 need not wait for it; the docs and the eval do. On the lane's follow-up: making a borrowed `yield` behave like a call that returns a reference is right, but giving it "no roots" is not, because an empty origin means `static` and the checker then lets the lent argument be stored where it outlives the resume. It must carry its own rigid origin, as the parameter does. While probing I also found that assigning a reference to a local into a `static`-typed global passes `yo check` and reads freed stack; that is a general S1 to fix before the release that carries `coro`.
