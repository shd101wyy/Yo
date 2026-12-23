# Does an inferred tuple of a call's `&T` result hold the reference, or a copy of the referent?

**Kind:** design question — decided. Filed 2026-12-23 by lane `v93-ref-reads`, beside `issues/fixed/2026-12-22-a-call-result-reference-in-a-tuple-is-emitted-as-its-referent.md`, whose typed-slot half is a defect and does not wait for this.

**Verdict (2026-12-23, `plans/verdicts/VERDICTS-132-literal-component-reference.md`):** the component is the reference, option (c) in two steps. Step 1, a bare call in a literal no type declares is E0926, is done (v0.2.93). Step 2, the reference, comes once step B3 of VERDICTS-130 has met its gate, in v0.3.1 at the earliest.

**Corrections the verdict makes to the text below:**

- (R) on a `Copy` referent does accept something new: `t := (at(&n), i32(1)); takes(t.0)` is E0914 today. It also refuses programs that pass today, such as a call over a temporary. So no half of (R) can go before B3.
- If `issues/questions/2026-12-12-a-call-result-reads-its-referent-without-a-deref.md` is answered (a), (V) does not follow. Under (a) a call reads its referent where a value is expected, and an untyped component expects nothing, as `:=` does.
- The split is not "tuple against `:=`". A name `r` in a tuple holds the reference while the call copies; an untyped array or record refuses a name and a lend; `t := { at(&n) }` holds while `({ at(&n) }, 1)` copies; and the generic slot divides the same way. `&mut` results are read through too.
- For arrays and records (R) is new surface: no untyped array or record holds a sized reference from any spelling.

## What happens today

`at` returns `&i32` and `sat` returns `&String`. Each line was checked with a build of `6df3f4f878`.

| Initializer | What the name holds | A write to the source while the name is live |
| --- | --- | --- |
| `t := at(&n)` | the reference (decision 24) | E0911 |
| `t := sat(&s)` | the reference | E0911 |
| `t := (at(&n), i32(1))` | `Tuple(i32, i32)`, a copy | accepted: nothing is borrowed |
| `t := [at(&n), at(&n)]`, `t := .{ a : at(&n), b : i32(1) }` | a copy | accepted |
| `t := (sat(&s), i32(1))` | refused: E0901, "cannot copy `sat(&(s))`" | |
| `t := (s.as_str(), i32(1))` | `Tuple(&str, i32)`, the reference (v0.2.92, #2638) | E0911 |
| `(t : Tuple(&i32, i32)) = (at(&n), i32(1))` | the reference | E0911 |

So the same call is a reference alone, a copy in an untyped literal when its referent is `Copy`, an error there when it is not, and a reference again when the referent is unsized. No row is unsound.

## The two readings

**(R) The component is the reference**, as `:=` binds it.

- `Copy` referent: `t := (at(&n), i32(1))` changes from `Tuple(i32, i32)` to `Tuple(&i32, i32)`, with no error at the literal. What breaks shows later: a write to `n` while `t` is live is E0911, `(c : Tuple(i32, i32)) = t` is E0601, returning `t` can be E0912. The repair is `at(&n).*`, which compiles today and stays a copy.
- Non-`Copy` referent: `t := (sat(&s), i32(1))` goes from E0901 to accepted, holding a borrow.
- Element types follow: `[xs.index(i), …]` becomes an array of references.

**(V) The component is the referent's value**, as an untyped position reads a call now.

- `Copy` referent: no change.
- Non-`Copy` referent: E0901 stays, and only a typed slot holds the reference. The `&str` row stays the exception, since a `str` has no value to copy.
- `t := at(&n)` and `t := (at(&n), i32(1))` keep disagreeing.

## How it meets step B3 of VERDICTS-130

Nothing widens what origins accept until B3 runs. (R) on a non-`Copy` referent accepts programs that are E0901 today and gives them a borrow to track, so it waits. (R) on a `Copy` referent accepts nothing new, but it turns a copy into a borrow without an error at the place that changed. (V) meets no part of the rule.

`issues/questions/2026-12-12-a-call-result-reads-its-referent-without-a-deref.md` asks the same thing of every value position and recommends that the read be written `.*`. Its answer bounds this one: under its option (b) a bare `at(&n)` in an untyped literal cannot mean a copy.

## Options

- **(a)** (R) for both, once B3 runs; (V) until then.
- **(b)** (V) for good; say so in the manual.
- **(c)** In two steps. First, a bare `-> &T` call with a sized referent as a component of an untyped literal is an error that offers `at(&n).*` for the copy, or the literal's type written out for the reference. After B3, the bare call means the reference.

## Recommendation

(c). The end state is (R): one reading for `t := e` and for `t := (e, 1)`, whatever the referent is. The error in between means no program changes meaning silently: a copy that exists today is rewritten to `.*` before the bare spelling takes its new meaning. The first step refuses programs and accepts none, so B3 does not hold it.

Not measured: how many untyped literals in `std/`, `src/` and the example repositories hold a bare call of this kind. That count comes before the first step. If the 2026-12-12 question is answered with its option (a), keep the exception, then (b) is the consistent answer here.
