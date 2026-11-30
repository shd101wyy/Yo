# VERDICTS-76 review — Q1 AMEND (the move rule is right; its fact base and scope are not), Q2 AMEND (consuming is right; three corrections) (Fable 5.2, 2026-11-22)

**Q1: AMEND.** Confidence 0.85 that a bare `&mut` binding moves; 0.9 that the amendments below are needed before implementation.
**Q2: AMEND (direction confirmed, yes).** Confidence 0.8. The v0.2.81 slot stands.

Fact base: develop `f06ff5889` read in `Yo-wt/v0280-coord`. Yo probes ran on the newest binary available, `Yo-wt/v0280-evalmemo` (develop `2918c0c67` plus an evaluator memo): four commits behind the tip. Those four do not touch the chain-binding branch, the `is_ref` arms or the E0926 arms (diffed); an uncoded "needs a place" error below is E0927 on the tip. Rust rows compiled with `rustc` (edition 2021). Probe directories deleted.

## 1. What VERDICTS-76 Q1 gets wrong about the tree

1. **"`a := m` is E0911 today" holds only for a local borrow, a `for` element and a borrowed `match` binding.** With `m` a `&mut` PARAMETER (or `self`), `a := m` is accepted today as a silent reborrow: `a := m; a.* = 2; m.* = 3;` checks clean, also inside a `while` body. So Q1 is a **breaking change** for parameter sources, not only a fix. It needs a sweep to `&mut m.*`.
2. **The generic-slot move does not exist in the tree.** `id(&mut i32, m)` is E0901 "cannot be moved either" for a local and for a parameter, with no later use of `m`. Follow-up (3), "the generic-slot rule is unchanged", is true of decision 43 and false of the code. The same arm blocks it.
3. **The capture list does not "say the opposite".** `{ m }` with `m : &mut T` is rejected (`anonymous-function.yo:1254`); only its sentence mentions a move. Follow-up (2) changes nothing unless the entry is made to move.
4. **"The `is_ref` arm loses its local-borrow case" is the wrong split** (the question doc's "applies only to a parameter" is wrong too). The arm is right when the REFERENT would move through the reference (`t := m.*`, an `FnOnce` call through `m`) and wrong when the REFERENCE itself moves. Local versus parameter is irrelevant: a parameter's reference moves like any other, and origins (E0909/E0912) own escapes.
5. **Line numbers are from another tree.** On the tip: `_bind_projection_result` is `initialization-assignment.yo:861`; `a := m` enters it as an R-TAIL chain (`chain_binds_reference`, :1832) and the false E0911 comes from the chain-leaf loop (:949–968, `held_places.push(false)` then `access_place(Exclusive)`). `_lb_raise_conflict` is `utils.yo:7787`. The `is_ref` arms are `utils.yo:1512` (`transfer_explicit_copy_value`), `:3619` (`check_dyn_copy`) and `:1034` (the `FnOnce` call, which stays).
6. **Missed sinks**: reassignment, initializer-chain leaves, fields, tuple elements, consuming-arm bindings. All are in §3.

## 2. Is a move the right rule? Yes

- The alternative the verdict did not weigh is the tree's own parameter behaviour: `a := m` as an implicit `&mut m.*`. It accepts strictly more programs and is safe. It is still wrong for Yo: it mints an unwritten loan at the one site where the written spelling exists and already works, and it makes `&mut T` the only move-only type that `:=` does not move.
- The annotated form moves too. An annotation that restates the initializer's type must not change ownership; Rust's reborrow there is a coercion-site artifact. Yo is stricter than Rust at exactly `(a : &mut T) = m` and `a = m` (Rust reborrows both; verified).
- Row (d) of VERDICTS-75 is untouched, and is the second half of the rule: a declared `&mut U` parameter or constructor-field slot lends for the call. Today `S(r : m)` freezes `m` while `s` lives and `m` is usable after; that stays.

## 3. Rule text to implement (amended)

*"A reference is a value: `&T` is `Copy`, `&mut T` is move-only. A bare `m : &mut T` in a by-value position MOVES: the initializer of `a := m` or `(a : &mut T) = m` (the annotation changes nothing), each leaf of a block, `cond` or `match` initializer, the right side of `a = m`, a tuple or record element, a generic `T` slot, a return. The destination is the same reference with the same origin; the places `m` froze stay frozen until the destination's last use; a later use of `m` is E0901. At a parameter or constructor-field slot declared `&mut U`, a bare `m` is lent for the call and usable after it (unchanged). What a reference refers to never moves through it. A reference reached by a path (`s.r`) is part of its holder: moving it out is a partial move (E0901, decision 19). The reborrow is spelled `&mut m.*`, the read-only one `&m.*`."*

## 4. Edge cases

| # | Case | Today (probed) | Required | Diagnostic |
| --- | --- | --- | --- | --- |
| 1 | `m := &mut x; a := m; a.* = v` | false E0911 at the binding | accepted; `x` frozen until `a`'s last use | none |
| 2 | then `m.* = v` | n/a | rejected | E0901 at the use, a note at the move, help `a := &mut m.*` |
| 3 | then `x = v` while `a` lives | E0911 at the binding | rejected at the write, naming `a` | E0911 |
| 4 | `m` a `&mut` parameter or `self` | accepted, silent reborrow | same rule as a local; a later `m` is an error (breaking) | E0901 |
| 5 | `(a : &mut T) = m` | E0901 "names storage the caller owns" | identical to `a := m` | as rows 1–3 |
| 6 | `(a : &T) = m` | the same E0901 | a type mismatch, never a move; help `&m.*` | E0601 |
| 7 | `a := m` in a loop body, `m` declared outside | parameter: accepted; local: E0911 | rejected, as any move-only value is | E0901 "moved inside the loop", help `&mut m.*` |
| 8 | a move on one branch or in an inner block, `m` used after | n/a | `m` is consumed; leaving the block does not return it | E0901 |
| 9 | `mut(m)` re-pointed after the move (`m = &mut y`) | n/a | usable again, as any moved `mut` local | none |
| 10 | `a = m`, `a` an existing `mut` reference binding | E0926, help "write `a.* = …`" | re-point by move: `a`'s old loan ends, `a` takes `m`'s places, `m` consumed | none; that E0926 arm must not fire when both sides are the same reference type |
| 11 | `a := cond(c => m1, true => m2)`, a block tail | false E0911 | every leaf moved; `a`'s places are the union | E0901 on a later `m1`/`m2` |
| 12 | `a := s.r`, `r : &mut T`, `s` owned | E0926, help `s.r.*` (which copies the referent) | rejected as a partial move | E0901 (decision 19) |
| 13 | the same through `s : &S` or `&mut S` | E0926 | rejected: a reference gives nothing away | E0901 |
| 14 | `a := s.r`, `r : &T` | E0926 bare, accepted annotated | a copy, in both spellings | none (if left to the VERDICTS-75 §8 PR, file it) |
| 15 | `for(&mut xs, x => { a := x; … })`; `match(&mut o, .Some(v) => { a := v; … })` | false E0911 | a move of the iteration or arm binding; no loop-carried error | E0901 on a later `x`/`v` |
| 16 | a consuming arm's owned `&mut`: `match(s, { r, n } => { a := r; … })` | "the projection borrows no argument" | a move; a source with no local places binds with none | none |
| 17 | generic slot, `T := &mut U`: `id(m)` | E0901 "cannot be moved either" | a move; the result carries the origin | E0901 on a later `m` |
| 18 | tuple or record element `(m, i32(1))` | the same E0901 | a move into the holder, which carries the loan | E0901 on a later `m` |
| 19 | `S(r : m)`, `f(m)` at a `&mut` slot | reborrow for the call or the result's life | unchanged | E0911 as today |
| 20 | capture entry `{ m }` | rejected | the rule says move (the closure's origin is `m`'s). May be its own PR; until then keep the rejection and drop "moves at its last use" from its text | as today |
| 21 | `a := m; a` returned | parameter: accepted | accepted when the origin is a parameter's; a local place stays an escape | E0909/E0912 |
| 22 | `m := pick(&mut x, &mut y); a := m` | false E0911 | every place transfers | E0911 on `y = v` while `a` lives |
| 23 | `a` never used | n/a | `m` is still consumed; the loan ends at the binding | E0901 on a later `m` |

Implicit capture of a reference binding stays rejected; nothing changes inside closure bodies.
Row 12 has no working reborrow spelling today: `a := &mut s.r.*` is rejected ("cannot reach through a pointer dereference"). File it, and let the E0901 help name only what works (a consuming `match`, or `s.r` passed to a `&mut` slot).

## 5. Test rows

```yo ignore
// positives
mut(x) := i32(1); m := &mut x; a := m; a.* = i32(2);                        // row 1
mut(x) := i32(1); m := &mut x; (a : &mut i32) = m; a.* = i32(2);            // row 5
fwd :: (fn(m : &mut i32) -> &mut i32)({ a := m; a });                       // rows 4, 21
keep :: (fn(m : &mut i32) -> unit)({ a := &mut m.*; a.* = i32(1); m.* = i32(2); });
mut(x) := i32(1); m := &mut x; a := id(&mut i32, m); a.* = i32(2);          // row 17
mut(m) := &mut x; a := m; a.* = i32(1); m = &mut y; m.* = i32(2);           // row 9
mut(a) := &mut y; a = m; a.* = i32(2);                                      // row 10
s := S(r : m); s.r.* = i32(2); m.* = i32(3);                                // row 19, unchanged
```

```yo ignore
// negatives; each also runs with `m` a parameter
a := m; a.* = i32(1); m.* = i32(2); a.* = i32(3);          // E0901: the soundness row
a := m; x = i32(9); a.* = i32(2);                          // E0911 names `a`
while(i < n, { a := m; a.* = i; i = (i + i32(1)); });      // E0901, moved inside the loop
if(c, { a := m; a.* = i32(1); }); m.* = i32(2);            // E0901
{ a := m; a.* = i32(1); }; m.* = i32(2);                   // E0901
a := cond(c => m1, true => m2); m1.* = i32(1);             // E0901
m := pick(&mut x, &mut y); a := m; y = i32(4); a.* = i32(2);   // E0911
t := (m, i32(1)); m.* = i32(2);                            // E0901
(a : &i32) = m;                                            // E0601, help `&m.*`
a := s.r;                                                  // E0901 for a `&mut` field (row 12)
for(&mut xs, x => { a := x; a.* = i32(1); x.* = i32(2); }) // E0901
```

Run the positive rows with `--sanitize address` too, and read the emitted C once: `a` is a pointer copy and `m` has nothing to release.

## 6. The implementer must not

- **Silence the E0911 without consuming `m`.** Marking the leaf's places as held and skipping the access check, with `m` still usable, leaves two live `&mut` to one place. Negative row 1 is the gate.
- **Key the rule on local versus parameter.** Split the `is_ref` arms at `utils.yo:1512` and `:3619` by what moves: the reference (the expression's type is the reference and the site is not a `.*` site) is consumed; the referent keeps the E0901. Leave `:1034` alone.
- **Special-case `:=`.** Route through the ordinary consume path (`set_expr_as_consumed`), so the loop, branch and re-initialization rules apply unchanged; they already work for move-only values.
- **Add an implicit reborrow** at an annotated binding or an assignment, or remove the pass-through at call and constructor slots.
- **Reuse the generic move-only help.** It tells the user to `sink(m)` or to share with `Arc.new`. Write a reference help that names `&mut m.*`.
- **Send a moved reference through E0926 or the deref migration recorder** (`note_reference_read_copied`); a moved reference is not a read of its referent.
- **Merge without a count.** Build the tree compiler, then `check ./src`, `check ./std` and the touched tests; every broken site is a loud E0901 whose fix is `&mut m.*`. A grep proxy bounds candidates at 0 in `src/`, 43 in `std/`, 31 in `tests/`; most are by-value `self`, so the real number is smaller.
- **Leave the docs stale**: `OWNERSHIP_AND_BORROWING.md` "Mutable bindings" (en-US and zh-CN), `pack/context.md`, `yo explain E0901`.

Any row of §4 that does not land in the fix PR (10, 14, 20 are the likely ones) gets an `issues/` doc, not silence.

## 7. Q2 sanity check

Consuming destructuring is right: it is decision 19's own listed alternative and decision 26's `match` rule applied to the other binding form, and it removes an origin-less borrow view. Three corrections before v0.2.81.

1. **A `Copy` source is copied, not consumed.** "A later use of `x` is E0901" must read "moved as `y := x` would be". `{ x, y } := p` with a `Copy` `Point` leaves `p` usable today and must keep doing so.
2. **The borrowing spellings the rule relies on do not exist.** `{ a, b } := &x` is rejected today ("`&p` … is not an expression of its own"), and `{ a, b } := r` with `r : &T` is E0926; the accepted borrowed form today is `{ a, b } := r.*`, which under Q2 becomes a by-value destructure of a referent (E0901 unless `Copy`). The rule must copy `match`'s table exactly: `:= x` consumes or copies, `:= &x` and `:= &mut x` lend, `:= r` matches through a reference, `:= r.*` is by value. Otherwise the sweep has no target for a source that is used afterwards. If the borrowed names become `&T`, their value reads need `.*` under §8, so count those sites before sizing the change.
3. **"A `match`/`for` binding lends" is imprecise.** A consuming arm's binding owns its part and is consumed like any owned local; the test is ownership, not where the binding came from.

Also state what a consuming destructure does to a type with a user `Drop` (Rust rejects it, E0509; the consuming `match` accepts it today) and test it. Grep proxy for the sweep: 27 tuple-form sites in `src/`, none in `std/`, about 39 in `tests/`. It is small.
