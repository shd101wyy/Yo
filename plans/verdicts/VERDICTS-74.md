# VERDICTS-74 — Option 2: `static` becomes a checked origin (P12) before the value-`str` alias is deleted; no `&(str, static)` exemption is written; nothing that produces a non-static `&str` in safe code merges before P12; claim (L) ships in v0.2.80 only if P12 is READY by 2026-12-04 12:00, otherwise it slips with the alias (option 3) (Fable 5.2, 2026-11-21)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `~/Workspace/Yo-wt/v0273/S3B-STR-PLAN.md`, the open question file of 2026-11-16, VERDICTS-57 §1, VERDICTS-62, develop `6e2cb0352`. Probes in `v73-probes/src/` (`s1`–`s17`, `t1`–`t8`; outputs in `v73-probes/out/`), run with the installed seed v0.2.79 and with the `v0280/integration` binary (`5d301cb6c`: develop `d9f0052ce` plus five v0.2.80 lanes). Nothing in a repository was edited.
Companion: VERDICTS-73 (auto-dereference). Its PR E (`String : Deref(Target : str)`) is gated here.

## What was measured

| Probe | Program | Result (seed and integration binary agree unless said) |
| --- | --- | --- |
| s1, s12 | safe file: `(fn(s : &str) -> str)(s)`; a `&str` parameter into a `str` field and into `ArrayList(str).push` | accepted: the alias takes any `&str` |
| s2 | safe file: `-> &(str, static)` | E0922 |
| s10, s15, s16, s17 | safe file: `str.from_raw_parts(s.ptr()…)`; `&s(a..b)` and `&s` of a `String` at a `&str` slot | all rejected (raw pointer wall; E0601: a `String` range is a `String`). The lane's premise holds: safe code has no producer of a non-static `&str` today |
| s3, s5, s6 | named origins: a `-> &(X, a)` result, a holder `H(p)`, an `Option(&(X, p))` result, each fed from another parameter | E0923 in all three. The subset check exists for a holder that lists names |
| t2, t3, t4, t5, t7 | pragma'd file, integration binary: a parameter into a `-> &(X, static)` result; `&x` of a local into a `static` parameter, a `static` field, an `Option(&(X, static))` payload; `.Some(r)` into a `-> Option(&(X, static))` result | all five accepted. Only `(l : &(X, static)) = &G` is checked (s14, E0923) |
| s13a, s13b | pragma'd file: `A :: Option(&(X, static))` and `B :: Option(&X)`, `Type.impls(_, Escapable)` on each, in both orders | **the two are one memoized instance and the first one written decides both**: with `A` first, `B` is `Escapable`; with `B` first, `A` is not |

s13 answers VERDICTS-57's "first probe". It also extends the open S2 (`issues/fixed/2026-11-11-a-static-origin-in-a-pragmad-file-is-an-unchecked-assertion-until-v0278.md`, "Unread: …"): a module that writes `Option(&(X, static))` first makes `Option(&X)` `Escapable` for every later reader of that instance.

## Position

**Option 2. Option 1 is rejected, and option 3 is the fallback at the wall.**

- **Option 1 buys the label, not the feature.** Everything decision 49 still owes for strings is a producer of a non-static `&str`: `String`'s `Deref`, `as_str`, `from_utf8`, a `String` range as a `str` place. Each of them needs P12 whether or not the exemption is written. The exemption only lets the alias's deletion merge a few days earlier.
- **It is not sound once any producer exists, and s13 shows the direct flow check would not be enough.** With one producer, `Option(&str)` holding a borrow of a `String` is `Escapable` whenever the `static` instance was created first (any `Option(str)` written in the program creates it; `src/` has 38 such constructor arguments). It can then be stored in a collection or an `Rc` and outlive the `String`. So the exemption is tied to "no producer, anywhere, until the identity fix", which is an argument about every future std PR and not a rule the compiler checks.
- **It ships a visible unchecked conversion.** After the alias is deleted, `(fn(s : &str) -> &(str, static))(s)` is accepted in safe code for one release and E0923 in the next. The pack, the docs and the tests sweep are then written twice.
- **Option 3 costs nothing outside the notes.** There are no external users. The alias arms (about 75 sites in 16 files) stay one more release.

## The rule (P12, the whole of it)

1. **Identity.** A reference's origin enters type identity as one bit: `static` or not. `Option(&(X, static))` and `Option(&X)` are two instances; named origins stay erased. The requirement is behavioural: s13a and s13b pass both asserts in either order. Whether the bit enters the memo key or the origin-dependent facts (`Escapable`, `type_carries_origin`) stop being cached per instance is the lane's choice. C names do not change.
2. **Subset.** Where an expected type meets a reference value, the value's origin must be inside the expected origin, and for `static` only `static` is. The sites are the ones E0923 already serves for a named holder, plus the five of t2–t7: argument, field initializer and field assignment, variant payload, result and tail, typed local, capture entry, and the type argument of a constructor call. In an invariant position (a `&mut` pointee, a cell or collection payload) the two sides are equal (#2020's walk).
3. **Introduction.** A value is typed `static` when it is a literal, a read of a `static`-typed place, `&G` of an immutable module-level `G` that has runtime storage, or a projection call whose result origin links only `static` arguments. In an unsafe-capable file `__yo_str_from_raw_parts` and `unsafe(unsafe.cast(…))` assert it, with a SAFETY comment.
4. **Joins.** The join of `static` and `p` is `p`: the arms of `cond` and `match`, and a generic binder bound by several arguments. A site that cannot compute the join rejects (E0923, "annotate the wider type"); it never picks the first arm's type.
5. **Every file is checked.** The std and pragma'd exemption ends and E0922 is deleted (constant, classifier arm, registry entry, `explain-list` golden; `tests/origins/unsound/static-*` expect E0923). The open S2 closes.

## Order and releases (v0.2.80: cut target 12-11, latest 12-19)

| PR | Content | Gate | State |
| --- | --- | --- | --- |
| A | std/src value-`str` sweep to `&(str, static)`; copy-in parameters relaxed to `&str`; the three SAFETY copy-in sites deleted | as the lane's plan | proceed now |
| C | blanket `ToString(&T)` / `Hash(&T)` | after A | proceed |
| P12 | the rule above | G-B, the origins corpus and model, totality, the fixpoint; a zero C emit-diff of `src/main.yo`; s13a/s13b; the five t-rows as E0923 | **start now; READY by 2026-12-04 12:00** |
| B | alias deletion (`legacy_value_str` family, `unsized_legacy_spellings`, the Q-B arm if the twins select), the `str` range projections, `slice_copy`/`slice_copy_inclusive` deleted, the tests/docs sweep | behind P12; written now as a branch stacked on P12's | behind P12 |
| E | prelude `Target : ?Sized`, `impl(String, Deref(Target : str))`, a `String` range as a `str` place | **behind P12 in every release** | behind P12 (it does not wait for VERDICTS-73's F2: its tests are written explicitly) |

- P12 is written by the S3b-`str` lane (it owns `is_static_view_slot` and the alias arms, where the check lands) and reviewed by the `s1-origins` lane against the corpus.
- PR D (`ArrayList`'s `Deref`/`DerefMut`) has no `static` in it and does not wait for P12. It follows VERDICTS-73.
- **The gate on producers is a rule, stated once:** no PR that lets safe code obtain a `&str` rooted in a non-static place merges before P12, in any release. Today's list: PR E's three items, `as_str`, `str.from_utf8`.
- **Claim (L).** Made in v0.2.80's notes iff P12 and B are both merged at the cut. Past the wall: v0.2.80 ships A, C and D, keeps the alias and E0922, and says "(L) complete except the value spelling of `str`" once more; P12, B and E open v0.2.81. Claim (S) does not depend on any of this: the alias with no producer is today's state, which test 7 already covers.

## The secondary point: `str` ranges

`impl(str, Index(Range(usize))(Output : str, index : (fn(self : &Self, r : Range(usize)) -> &Self.Output)))`, with the `RangeInclusive` and `RangeFull` twins, as ordinary projections with an elided result origin.
- The result's origin is the receiver's by R-CALL. At a `static` receiver it is `static` by rule 3's fourth form, so `(b : &(str, static)) = &"hello"(0 .. 2)` type-checks without an assertion, and at a `&(str, p)` receiver it is `p`.
- It lands in PR B, with the deletion of `slice_copy`. It is not written before P12: without rule 3 the result could only be stored in a `static` slot by the unchecked flow that B removes.
- `"lit"(a .. b)` becomes an unsized place, so a value-position use is written `&"lit"(a .. b)`. B's sweep covers the tree's uses.
- A `String`'s and an `ArrayList`'s range change in the same PR family: `xs(a .. b)` as a `[T]` place has no `static` in it and may ride B; `s(a .. b)` as a `str` place is a producer and is PR E's.

## Tests

1. s13a and s13b as rows of `tests/unsized-places.test.yo` (both orders).
2. `tests/origins/unsound/static-*`: the existing wall rows flip to E0923; new rows for t2, t3, t4, t5, t7, a join whose first arm is a literal, and a generic binder bound to a literal and then to a local.
3. Positive rows, safe file: a `-> &(str, static)` function over two literals; a `&(str, static)` field; `ArrayList(&(str, static))`; `&"lit"(0 .. 2)` stored in each; a `static` value passed to a `&str` parameter.
4. With PR E: `&s.*` into a `&(str, static)` slot is E0923; `Option(&str)` over `&s.*` is not `Escapable` in a program that also names `Option(&(str, static))`; the same program under ASan after `drop(s)` does not compile.

## To file (the coordinator files them; I edited nothing)

- Add s13a/s13b to the open S2 named above: its "Unread" question is answered, and the answer is yes.
- **S3, loud:** pragma'd file, `f :: (fn(r : &X) -> i32)({ (l : &(X, static)) = r; l.n })` fails with `Last expression in "begin" is not evaluated correctly: (l.n)` (t1, both binaries). The binding is a `static` view slot read as a value.

## Not verified

- P12 is not written, and its size is not measured. "Five unchecked sites" is what t2–t7 show for `&X`; capture entries and constructor type arguments were not probed (t6 and t8 stopped at E0910 and E0914 before reaching the flow).
- Rule 1's cost in C emission was read from nothing. If two Yo instances of one layout cannot share a C name, the emit-diff gate will show it.
- s13 ran within one file. That a second module sees the same instance is inferred from the memo being global.
- The probes used the integration binary, not a build of `6e2cb0352`; it lacks #2020.
