# VERDICTS-132 — a call that returns a reference, written bare in a literal no type declares, is E0926 now and the reference after VERDICTS-130's step B3 (design advisor Fable, 2026-12-23)

Status: **Adopted 2026-12-23 by the coordinator, under the maintainer's standing delegation to Fable. Step 1 (the wall) is implemented on `v0293/literal-ref-wall`, for v0.2.93; step 2 (the component is the reference) comes in v0.3.1 at the earliest, after step B3 has met its gate.** The registry row is `VERDICTS-132.literal-component-reference` in `plans/DECISIONS.tsv`. It answers `issues/fixed/2026-12-23-does-an-inferred-tuple-of-a-call-result-reference-hold-the-reference.md`.

**§6's generic slot is in step 1 (coordinator, 2026-12-23).** The census found no bare call at a by-value slot typed by an unsolved type parameter in `src`, `std`, the language tests, the CLI cases, the embedded programs and the example repositories (two files of markdown-it-yo did not evaluate), and no untyped-literal site either, so the wall covers both. "Unsolved" is judged when the argument is evaluated: a written type argument, an earlier argument whose parameter mentions the type parameter, or, for a function call, the expected type solves it, and the call reads as before. A static method of an unapplied constructor takes nothing from the expected type, so `(b : Box(i32)) = Box.new(at(&n))` is E0926 and `Box(i32).new(at(&n))` is accepted. `Option.Some(at(&n))` is no such slot: `Option.Some(x)` is E0613 for every argument.

The ruling follows as delivered; the scratch paths and the binaries it names are outside the tree.

**2026-12-23, design adviser.** Answers
`issues/fixed/2026-12-23-does-an-inferred-tuple-of-a-call-result-reference-hold-the-reference.md`
(`origin/v0293/ref-reads`). Read: AGENTS.md, `VALUES_AND_OWNERSHIP.md` §3–§4, `BORROW_CHECKER_COMPLETENESS.md` P2 and
R-TAIL, VERDICTS-73, the audit and the impl-result ruling of 2026-12-22, the question of 2026-12-12, and the
companion defect (`issues/fixed/2026-12-22-a-call-result-reference-in-a-tuple-is-emitted-as-its-referent.md`, on
`origin/v0292/train-1`). Nothing was built, compiled to C or run; no tree was edited. Every "verified" below is
`yo check` of one file. Probes: `/tmp/fable-ilr/p/` (a tmpfs; the programs that matter are in §5).

Binaries: **T** = `v92-str-literal-borrow-logs/yo-trial` with that worktree's std (the lane's build of
`6df3f4f878`, the commit the question's table names; I did not check the binary's commit, only that it carries
#2638's check). **S** = the `yo` on `PATH`, v0.2.89 (two releases behind; used only where T agrees or is not needed).

## 0. The decision

1. **Final meaning: the component is the reference.** With no expected type, a component of a tuple, array or record
   literal has the type of its expression, and an expression of reference type is a reference: a lend `&x`, a
   reference name `r`, a reference field `h.r`, and a call declared `-> &T` or `-> &mut T`. This holds for all three
   literals, for a `Copy`, a `Clone`, a move-only and an unsized referent, and for a name exactly as for a call. The
   referent's value is written: `e.*` (a `Copy` referent), `e.clone()` (the referent's clone, VERDICTS-122).
   `xs(i)` is not a reference; it is the element's place (decision 20, Rust's `xs[i]`) and does not change.
2. **Two steps, and the first one is worth it.** Not for the migration, which is probably small (§4), but because
   the second step cannot land before v0.3.0 and v0.3.0 must not ship a spelling whose meaning is already known
   to change.
3. **Step 1, the wall, in v0.2.93** (v0.2.94 at the latest; it only refuses, so the freeze does not hold it):
   a bare `-> &T`/`-> &mut T` call with a sized referent as a component with no expected type is **E0926**.
   **Step 2, the reference, in v0.3.1 at the earliest**: the first release cut after the audit's step B3 has
   met its gate. If B3 never runs, the wall is a complete state and stays.
4. The count comes first, from the compiler, not from grep (§4).
5. The rows are §5.

## 1. What today does (verified on T unless marked)

| Component, untyped literal | tuple | array | record |
| --- | --- | --- | --- |
| `&n` | `Tuple(&i32, i32)` (on the lane's older `yo-2`; not run on T) | **refused**: "`&n` … is not an expression of its own" (T, S) | **refused**, same text (T, S) |
| a reference name `r` | `Tuple(&i32, i32)`; a later write is E0911 | **E0926**, help offers only `r.*` | **E0926**, same |
| call, unsized referent (`s.as_str()`) | `Tuple(&str, i32)`; row `literal-str-tuple` E0911 | the lane's rows, not run by me | the lane's rows, not run by me |
| call, `Copy` referent (`at(&n)`) | `Tuple(i32, i32)`, nothing borrowed | `Array(i32, 2)` | a record of `i32` |
| call, non-`Copy` referent (`sat(&s)`) | E0901 "cannot copy" | E0901 | E0901 |

The same call elsewhere (T):

- `r := at(&n)` is the reference (S). `t := { at(&n) }` and `t := cond(… => at(&n), …)` are too (S only), but the
  same chain as a tuple component is a copy (T).
- `(t : Tuple(&i32, i32)) = (at(&n), i32(1))`, `(t : Array(&i32, 2)) = [at(&n), at(&n)]` and a struct field
  `H(r : at(&n), …)` hold the reference; a later write of `n` is E0911. With `sat(&s)` the same, and a write
  after the last use is accepted.
- `(atm(&mut n), i32(1))` with `atm -> &mut i32` is `Tuple(i32, i32)` too: the `&mut` result is read through.
- `(at(&n).*, i32(1))` is `Tuple(i32, i32)` (T, S); `(sat(&s).clone(), i32(1))` is `Tuple(String, i32)`;
  `(sat(&s).*, i32(1))` is E0901 with the right text.
- `(xs(usize(0)), i32(1))` and `(xs.index(usize(0)), i32(1))` are both `Tuple(i32, i32)`.
- `(at(&mk()), i32(1))` over a temporary is accepted (a copy); its typed twin is E0911, "a reference into `mk()`,
  a temporary".
- `(at(&n), i32(1)) == (i32(5), i32(1))` is accepted.
- The generic slot has the same split: `idg(at(&n))` is `i32`, `idg(r)` is `&i32`, `Box.new(at(&n))` is `Box(i32)`.

One finding for the lane: `v93-ref-reads-logs/yo-2` **accepts** `tests/origins/unsound/literal-str-tuple.yo`
(expect E0911) and types `(s.as_str(), i32(1))` as `Tuple(str, i32)`. It does not carry #2638. A literal row judged
with it is not evidence.

## 2. Where the question's framing is wrong

- **"(R) on a `Copy` referent accepts nothing new."** It does. `t := (at(&n), i32(1)); takes(t.0)` is E0914 today
  and accepted under (R). And it refuses: the temporary row and the `==` row above are accepted today and are
  errors under (R). So there is no `Copy` half that could go before B3. Step 2 is one step.
- **"If 2026-12-12 is answered (a), then (V) for good is consistent."** No. Under (a) a call reads its referent
  where a value is *expected*. An untyped component expects nothing, exactly like an unannotated `:=`, and `:=`
  already binds the reference. (R) is the end state under either answer. (V) for good keeps three readings of one
  spelling, chosen by the referent's kind.
- **The split is not "tuple against `:=`".** It is name against call (`(r, 1)` holds, `(at(&n), 1)` copies), tuple
  against array and record (a name or a lend there is refused), chain against chain (`t := { at(&n) }` holds,
  `({ at(&n) }, 1)` copies), and the generic slot. The table also omits `&mut` results.
- **"A typed slot holds it and is tracked."** A typed `:=` is, for a later write. The typed *argument* slot is the
  companion defect: on v0.2.91 its C does not compile and the literal does not check a later component against the
  first one's loan. Step 2 stands on that path, so both halves of the defect are its prerequisite.
- **For arrays and records (R) is new surface, not only a new inference.** No untyped array or record holds a
  sized reference today from any spelling. That is P2's unfinished half.

## 3. Reasons

- **One type per expression.** Decision 24 says the result is a reference value. A Rust-trained model that writes
  `(first(x), 3)` means `(&T, usize)`. `(r, 3)` already is one.
- **Explicit over implicit.** The copy is the operation with a spelling of its own (`.*`), and the user guide
  already teaches it on a call (`v := first(&g).*`). Under (R) no component reads through anything silently.
- **Why not one step now.** The audit's stop rule stands: no new accepted surface for origins until B3 runs. This
  is such surface (§2), on a path that had an S1 closed yesterday (#2638) and has an S2 open (the companion
  defect). The
  price of waiting is one line: `r := first(x);`.
- **Why not wait silently (option (a)).** v0.3.0 is the final 0.3 surface. Shipping `(first(x), 3)` as a silent
  copy and flipping it in v0.3.1 changes the meaning of 0.3 programs with no error at the site. The wall turns
  step 2 into "an error becomes accepted", which breaks nothing.
- **The wall is right even alone.** It removes the copy nobody wrote, replaces E0901's wrong story ("cannot copy")
  with the real choice, and refuses nothing that lacks an accepted respelling (§5, rows 12–17).
- **The seed.** No split. `.*`, `.clone()`, bind-first and the typed slot mean the same under v0.2.91 and under
  the tree compiler. Once `SEED_VERSION` carries the wall, a bare site in the tree fails stage 1 loudly, so the
  tree cannot drift before step 2. The tree may write the bare form only after the seed carries step 2.

## 4. The steps

**Step 1 (v0.2.93).** At `settle_literal_component` (`src/evaluator/utils.yo`, the one function the three literals
call since #2638): where the component had no expected type, `projection_call_mode_of` is `.Some` and the
referent is sized, E0926. It must also cover a parenthesized call, a nested literal's component and each leaf of
a block, `cond` or `match` component (rows 7 and 8).
Compiler-written literals keep their reading (`deref_rule_applies`). No new code: E0926 is already "a reference
used as a whole value without `.*`", it is what an array or record gives a name today, and a code for a
transitional rule would be dead after step 2.

```text
error[E0926]: `at(&n)` returns a reference (`&i32`), and this tuple has no declared type: the element could be the reference or a copy of the `i32`
help: for the copy write `at(&n).*`; for the reference bind it first (`r := at(&n);`, then `r`) or declare the type (`Tuple(&i32, i32)`)
```

- A `Clone`, non-`Copy` referent: "for an owned copy write `sat(&s).clone()`". A move-only referent: no copy
  clause, "the element can only be the reference".
- Array: the reference repair is the declared type (`Array(&i32, 2)`). Record: a declared struct with a `&T`
  field. Bind-first is offered for tuples only, since a name in an array or record is itself E0926 today.
- The existing E0926 for a name in an array or record gains the same second repair.
- Same PR: the sweep; `yo explain E0926` (both languages); `OWNERSHIP_AND_BORROWING.md` (both languages, "A
  function that returns a reference" and the E0926 row); `pack/context.md`; `VALUES_AND_OWNERSHIP.md` §4
  "Projections"; a `DECISIONS.tsv` row enforced by E0926 and the rows; ROADMAP's v0.2.93 and v0.3.1 lines.

**Step 2 (≥ v0.3.1, after B3's gate).** The kind is deleted. The literal has the type, the loans and the verdict
it would have with each such component bound first to a fresh reference name, evaluation order unchanged; decision
28's overlap check runs across the components. Arrays and records take a name and a lend the same way. Gate: every
step-2 row equals its bind-first or typed twin in verdict and code; the accept rows compile and run under ASan;
`check-origin-sinks.sh` plain and `--totality`; the companion defect closed in both halves; B3's pass lowers a
literal component as an `assign` of the call result's origin.

**The census (before step 1 merges).** Put the check behind `YO_DEBUG_LITERAL_REF_CENSUS=1` first (VERDICTS-121's
pattern for `c_include`): one line per site with position, literal kind, `&` or `&mut`, referent type and class
(`copy`, `clone`, `move`, `synthesized`), deduplicated by position, since a generic body is evaluated per
instance. Run it over `check ./src`, `check ./std`, each file of `tests/` and `tests/origins`, the embedded
blocks (`scripts/check-embedded-yo.sh`), `tests/cli-cases` and the example repositories. Add a count-only class
`generic-slot` (a projection call at a slot typed by an unsolved type parameter) for the 2026-12-12 question.

Not measured by me. A grep for the std methods that return a sized reference (`index`, `as_ref`, `deref`,
`get_ref`) as a literal component found no site in `src`, `std`, `tests`, `docs` or `pack`. That is a proxy: it
misses user functions and every test's own `-> &T` helpers.

**What would change the ruling.**

- *Nothing the count can show changes the end state.* (R) follows from the type rule, not from frequency.
- `copy` sites: any number get `.*`, which keeps today's meaning exactly. Above about 40, give the diagnostic a
  `yo fix` repair instead of a hand sweep. Above about 300 in `src` and `std`, answer 2026-12-12 first, so that
  one sweep serves both.
- **One step instead of two** only if all three hold: the maintainer lifts the audit's stop rule for this item
  (a product call, not mine), the `copy` count in the tree and the example repositories is zero, and the companion
  defect is closed in both halves. Then step 2 may follow step 1 inside v0.2.94 and v0.3.0 ships the final
  reading. I do not recommend it.
- A `synthesized` site (a derive, a `for`, `gen` or `try` lowering that builds such a literal): the wall exempts
  it and step 2 must decide it by name. More than a handful means step 2 needs its own design note first.
- A refused site with no accepted respelling: report it before merging step 1. I found none.
- If the typed or bind-first holders prove unsound in a way only B4 can fix, step 2 waits for B4 and the wall
  stays. (V) does not come back.

## 5. Rows

Shared declarations: `at : fn(a : &i32) -> &i32`, `atm : fn(a : &mut i32) -> &mut i32`,
`sat : fn(a : &String) -> &String`, `mk : fn() -> i32`, `takes : fn(a : &i32) -> i32`,
`H :: struct(r : &i32, n : i32)`. "today" is T.

| # | Program | Today | After step 1 | After step 2 |
| --- | --- | --- | --- | --- |
| 1 | `t := (at(&n), i32(1));` | `Tuple(i32, i32)` | **E0926** | `Tuple(&i32, i32)` |
| 2 | `t := [at(&n), at(&n)];` | `Array(i32, 2)` | E0926 | `Array(&i32, 2)` |
| 3 | `t := .{ a : at(&n), b : i32(1) };` | record of `i32` | E0926 | `a : &i32` |
| 4 | `t := (sat(&s), i32(1));` (also `[…]`, `.{…}`) | E0901 | E0926, help `.clone()` | `Tuple(&String, i32)` |
| 5 | `t := (atm(&mut n), i32(1));` | `Tuple(i32, i32)` | E0926 | `Tuple(&mut i32, i32)`, move-only |
| 6 | `t := (p.a_ref(), i32(1));`, `t := (xs.index(usize(0)), i32(1));` | copies | E0926 | references |
| 7 | `t := ((at(&n), i32(1)), i32(2));` | copies | E0926 | nested reference |
| 8 | `t := ({ at(&n) }, i32(1));`, `t := (cond(c => at(&a), true => at(&b)), i32(1));` | copies | E0926 at each leaf | references |
| 9 | `(at(&n), i32(1)) == (i32(5), i32(1))` | accepted | E0926 | a type error; `.*` is the spelling |
| 10 | `t := (at(&mk()), i32(1));` | accepted | E0926 | E0911, as its typed twin is today |
| 11 | `t := (at(&n), i32(1)); n = i32(6); println(t.0);` | accepted | E0926 | E0911 |
| 12 | `t := (at(&n).*, i32(1)); n = i32(6);` | accepted, `Tuple(i32, i32)` | same | same |
| 13 | `t := (sat(&s).clone(), i32(1));` | `Tuple(String, i32)` | same | same |
| 14 | `r := at(&n); t := (r, i32(1));` then a write of `n` while `t` lives | `Tuple(&i32, i32)`; E0911 | same | same |
| 15 | `(t : Tuple(&i32, i32)) = (at(&n), i32(1)); takes(t.0);` | accepted; a write of `n` is E0911 | same | same |
| 16 | `(t : Array(&i32, 2)) = [at(&n), at(&n)];`, `… = [r, r];` | references | same | same |
| 17 | `h := H(r : at(&n), n : i32(1));` then a write of `n` | E0911 | same | same |
| 18 | `t := (s.as_str(), i32(1));` then `s.push_str(…)` while `t` lives | E0911 | same | same |
| 19 | `t := (xs(usize(0)), i32(1));` | `Tuple(i32, i32)`; E0901 at `String` | same | same |
| 20 | `xs.push((at(&n), i32(1)))` at `ArrayList(Tuple(i32, i32))` | accepted, reads the referent | same | same; 2026-12-12 decides it |
| 21 | `t := (at(&n), i32(1)); takes(t.0);` | E0914 | E0926 | accepted |
| 22 | `t := (sat(&s), i32(1)); println(t.1); s.push_str("y");` | E0901 | E0926 | accepted; the write before the last use is E0911 |
| 23 | `t := [r, r];`, `t := .{ a : r };` | E0926, help `r.*` only | E0926, both repairs | references |
| 24 | `t := [&n, &n];`, `t := .{ a : &n };` | refused, no code | same | references |
| 25 | `t := [at(&n), i32(1)];` | `Array(i32, 2)` (not run) | E0926 | a type error |
| 26 | `(atm(&mut n), n)`; `pairf((first(x), count(&mut x.*)))` | not run; the second passes `check` on v0.2.91 (the defect) | E0926 for the untyped one | E0910 |

Rows 12 to 19 are the respellings; they must be green before and after each step. Rows 1 to 11 and 21 to 25 each
get a bind-first or typed twin for step 2's gate.

## 6. Beside the ruling

- **The generic slot is the same class and I do not rule it here.** `idg(first(x))` and `Box.new(first(x))`
  copy where `idg(r)` holds, and `Option.Some(at(&n))` is E0613 because its argument is read as an `i32`. The argument of §3 applies unchanged: answer 2026-12-12 before the
  freeze, or v0.3.0 ships that silent reading as final. Recommendation: if the census's `generic-slot` count is
  about 40 or less, extend the wall to it in step 1's PR.
- This ruling does not decide whether a call reads its referent at a slot that expects a `T` (row 20).

## 7. Open risks, and what I did not verify

- Emission. Every verdict above is `yo check`. Whether the typed twins (rows 15 to 17) emit correct C at
  `6df3f4f878` was not run; the defect says the argument-slot form did not on v0.2.91.
- The census count, and so the size of the sweep.
- That `settle_literal_component` sees every untyped component (a destructuring source, a comptime tuple, a
  capture list): read from one commit's diff, not traced.
- `t := { at(&n) }` and the `cond` form as a `:=` initializer: v0.2.89 only. The unsized array and record rows,
  the reference field component `(h.r, 1)`, the lend in a tuple, rows 25 and 26, a `yield` at a reference resume
  type, and a `try` over a reference payload as a component: not run.
- B3's date. If it slips past v0.3.1, 0.3 keeps the wall for longer. The cost is one line per site.
- The wall's help offers the declared type for an array. `Array(&i32, 2)` checked; a declared anonymous record
  type was not tried, which is why the record help names a struct.
- T is a lane build, not a release. v0.2.91 itself was not run.
