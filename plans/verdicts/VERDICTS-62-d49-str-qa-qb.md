# VERDICTS-62 — d49-str Q-A and Q-B: the value-`str` alias is `&(str, static)` in every position and std is respelled in about a dozen seed-readable lines; `x == "lit"` is a legacy operator arm now, and the `Eq(&str)` twins are the final design, which this base cannot express

**Binding, 2026-11-14.** Read against VERDICTS-61 (decisions 6 and 8), VERDICTS-49 (gap 1), VERDICTS-57 §1.4 (P12's rule),
`vbd-logs/d49str/PLAN.md`, #1933's `_operator_reference_operand` and its three issue docs, and `std/prelude.yo` and
`std/string/string.yo` on `vbd/d49-str` `4bc254129`. Probes are in `v0273/fable/probe-62/` (sources, `results.txt`, each
std edit as a diff under `patches/`). Binaries: **seed** = installed `yo` 0.2.77; **b5** = `vbd-logs/d49str/bin/yo-b5`
(d49-s2 `85984c4e3`); **g3** = `Yo-wt/g2g3` `6db40326e` (develop with gap 1 and piece 3). No binary has an unsized `str`,
so nothing here ran the flip itself. Nothing in any repository was edited.

| | Verdict |
| --- | --- |
| Q-A | **The lane is right: the alias is `&(str, static)` everywhere, a parameter included.** std needs 12 lines in three shapes (decision 2), all measured on the seed and on b5. One of them is a soundness fix the lane did not list (`slice_copy`). |
| Q-B | **The lane is right: a legacy operator arm now.** The twins (`impl(String, Eq(&str))`, `impl(&str, Eq(String))`) are the exact final design, but three things block them today, one of them on this branch's own base (decision 6). No `Ord` impl is needed. The arm is deleted when the twins can be selected, which is S3b-`str` only if decision 7's prerequisites land. |

## 1. Q-A — the alias at a parameter

1. **A value `str` is `&(str, static)` in every position.** "Any origin at a parameter" is rejected.
   - It gives one spelling two meanings, and it does not remove the errors. It moves them from the callers into every
     callee that returns or stores its parameter (`-> str`, a `str` field, `ArrayList(str).push`). The only repair there
     is `&(str, static)` written on the parameter, and the seed cannot pass a value `str` to that (VERDICTS-61 decision 6).
   - Today's `str` is documented as the view of static bytes, so the exact alias preserves the meaning of every existing
     signature.
   - The affected flows are few. In existing text the only non-static `&str` is `self` inside `impl(str, …)`.
2. **The std respellings, 12 lines, all seed-readable (measured: seed with ASan, and b5).**
   - **The three read intrinsics take `&str`**: `__yo_str_len`, `__yo_str_ptr`, `__yo_str_byte` are declared
     `(s : &str)` in the prelude's `extern` block, which is their final type. The 9 call sites keep `(self)`. The seed
     passes a `&str` parameter of the sized `str` by value, so its C is unchanged (`(__yo_v_self.len)`).
     `__yo_str_from_raw_parts` keeps `-> str`: it is the unsafe introduction of a static view.
   - **`slice_copy` and `slice_copy_inclusive` take `self : Self`**, with bodies over `self.len()` and `self.ptr()`.
     This is a soundness fix. With `self : &Self` the unchanged text builds a static view over a non-static receiver's
     bytes through `from_raw_parts`, and P12 never sees it. `s.slice_copy(&r)`, `s(a..b)`, `s(a..=b)` and a field
     receiver all run on both binaries.
   - **The three copy-in sites assert static locally**: `String.from(str.from_raw_parts(self.ptr(), self.len()))` in
     `ToString(str).to_string` and `ToJson(str)`, and the same argument to `out.push_str` in `append_to`. Each carries a
     SAFETY comment: the callee copies the bytes and keeps no view. S3b-`str` deletes all three.
   - Unchanged: `impl(str, Clone)`/`Copy` (the plan's inert arm), `impl(str, Pattern)` (already `self : Self`), and the
     `Eq`/`Ord` impls, which only call `len`, `ptr` and `bytes`.
   - `yo check` of the whole respelled std passes on the seed, 171 of 171 files.
3. **These lines may land on develop now as a std-only PR**, as VERDICTS-61 decision 13 did for the `downcast` sites, if
   its Tier 1 is green. *Why: v0.2.78 then ships them in its own std, so the stand-in seed is proven on them, and the
   `deref` Generation B sweep finds `&str` parameters and leaves `(self)` alone.* Otherwise they ride the branch and
   are re-measured on the v0.2.78 candidate.
4. **The cost, stated in the docs of v0.2.79:** a non-static `&str` (from `as_str`, `from_utf8`) is not accepted by a
   value-`str` parameter such as `String.from` or `push_str`; it is P12's error, and the spelling is `.to_string()`.
   S3b-`str` relaxes std's copy-in parameters to `&str` by hand. `--migrate unsized` writes `&(str, static)`, which
   preserves meaning.

## 2. Q-B — `string == "lit"`

5. **The arm.** At an infix operator, after gap 1 has declined, an operand of type `&str` takes part in selection as
   `str`, and the reference value itself fills the `&Self` or `&Rhs` slot.
   - It covers a binding, a field, a call result and a literal, at any origin. No storage is lent and no temporary is
     made. It is not E0926.
   - It does not cover `&mut str`, another unsized pointee, a method receiver or a generic bound. `T := &str` still
     selects the blanket impl.
   - Gap 1 goes first: two `&str` bindings select `Eq(&str)` over `&str` once the blanket is `?Sized`. *Why: the arm
     then fires only where the exact rules select nothing, so deleting it changes no accepted program's meaning.*
   - It sits behind `unsized_legacy_spellings` and needs no migration: no source text changes when it goes.
   - Results: `string == "lit"` is `Eq(str)` on `String`; `"lit" == string` and `s == string` are `Eq(String)` on
     `str`; `sa == "x"` and `h.name == "x"` are `Eq(str)` on `str`. All three impls exist today.
6. **Why not the twins now. Three blockers, all measured.**
   - **On this branch's base `Eq(&U)` is `Eq(U)`.** With the first half's `Eq :: fn(comptime(Rhs) : ?Sized)`, a written
     `impl(Foo, Eq(&Bar))` gets the slot `rhs : &Bar`: a `& &Bar` method is E0602, and the impl beside `Eq(Bar)` is
     E0612. The same holds for `str` and for `impl(String, Eq(&str))` placed in `string.yo`. Seed and b5 agree. With
     `Rhs : Type` (develop's std) both forms are accepted by the seed and by g3. So the twins cannot be written on a
     `?Sized` `Eq` until this is fixed, and cannot be in std until a published seed carries the fix.
   - **Gap 1 as merged selects only two reference bindings.** `f == rs` with only `Eq(&str)` on `Foo` is E0601 on g3.
   - **A literal is a reference temporary**, which has no storage for a `& &str` slot: the open S3 issue
     `2026-11-13-an-operator-operand-that-is-a-reference-field-or-a-reference-temporary-…`.
   - None of the three is this lane's code, and the wall is Nov 28 12:00.
7. **The twins are the final design, and the arm goes when they can be selected.** `impl(String, Eq(&str))` and
   `impl(&str, Eq(String))` are Rust's `PartialEq<&str> for String` and its mirror. *Why not a permanent rule: VERDICTS-49's
   substitution argument. The operands written directly must select what a bound at `T := &str` selects.*
   - Prerequisites, in order: the `?Sized` argument fix, published in v0.2.79; mixed-shape and reference-temporary
     operands at a `& &U` slot (the g2 or calls lane; the S3 issue becomes a prerequisite of S3b-`str`); then the two
     impls as an additive std PR in v0.2.80.
   - If the second is not READY when S3b-`str` regenerates, S3b-`str` deletes the alias, the other arms and
     `slice_copy` as planned, and the operator arm alone stays one more release under an open `issues/` entry. *Why:
     the arm is not a spelling, so claim (L) does not wait for it.*
8. **The neighbours.**
   - `Ord`: nothing to add. std has no `Ord(str)` on `String`, so `string < "lit"` does not compile today either.
     `sa < sb` is `Ord(str)` on `str` through the arm.
   - `str == String`: the arm, on the existing `impl(str, Eq(String))`.
   - `&String == &str` (`rs == "lit"`): unchanged. It is E0926 at `rs` today and stays so; `rs.* == "lit"` is the
     spelling. A heterogeneous blanket (`&A == &B` where `A <: Eq(B)`) is not part of this verdict.

## 3. For the coordinator

- **File now (S2, the flip lane's first half):** a concrete reference argument at a `?Sized` trait binder loses its
  `&` (`f1`, `d5`, `d6`, `f3`, `b1`, `e1`). The generic blanket shape still works under the same prelude: `same(ra, rb)`
  and `(&Bar).(==)(&ra, &rb)` run on b5 (`h2`, `h3`). A user's `impl(&C, Eq(&C))` does not (`f3`, E0602), so the
  `tests/impl_ref` rows of that shape will fail when the first half meets #1933.
- Two smaller bugs, on the seed and on g3 alike: `rhs.*.n` with `rhs : & &Bar` as an operator operand is an internal
  error ("arg has no ExprInfo", `b2-ice`); `rhs.*.len()` with `rhs : & &str` there is E0920 with a "`&mut` borrow" text
  (`d1`), while `rhs.*.*.len()` passes.
- `vbd-logs/d49str/PLAN.md`: Q-A and Q-B closed as recommended; add the `slice_copy` receiver to step 1 and decision 7's
  prerequisites to the dependencies.

## 4. Not verified

- Everything ran with a sized `str`. That the arm is one hook, and that gap 1's blanket path works at `T := str`, are
  the lane's first rows.
- The v0.2.78 candidate does not exist yet. Decision 2 is measured on v0.2.77 and b5 only.
- The cause of the `?Sized` argument collapse was not read in the source; only its behaviour was measured.
- The by-value `slice_copy` receiver against the full test suite. No qualified `str.slice_copy(…)` call exists in
  `tests`, `src`, `std` or `docs` (grep), but only four call shapes were run.
