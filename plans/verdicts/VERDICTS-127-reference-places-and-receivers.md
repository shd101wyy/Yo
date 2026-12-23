# VERDICTS-127 — a receiver typed by a type parameter is lent as written (R), and a borrow of a reference-typed place names that place (O) (design advisor Fable, 2026-12-22)

Status: **Adopted 2026-12-22 by the coordinator, under the maintainer's standing delegation to Fable.** Rule O lands first, on its own (lane `v0292/ref-place-origins`); rule R follows on top of it (lane `v92-v122q2`). The registry rows are in `plans/DECISIONS.tsv`. The issue rule O answers is `issues/fixed/2026-12-22-a-borrow-of-a-place-that-holds-a-reference-is-tracked-as-its-referents.md`.

The ruling follows as delivered, except for its number: it proposed VERDICTS-126, which `VERDICTS-126-comptime-int-unbounded.md` takes. The lanes' scratch paths it names are outside the tree.

- Date: 2026-12-22. Adjudicator: Fable. For: the v0.2.92 coordinator and lane `v92-v122q2`. **Binding.** Proposed number: VERDICTS-127.
- Read: `v92-integ-v122q2-m-logs/r3/design.md`, `r3/acc/table.seed`, `table.s1`, `gen.py`, the lane's `neg-*` rows; in the worktree `v92-integ-v122q2-m` (head `cb136477ca` plus the uncommitted prototype in `function.yo`): VERDICTS-122, VERDICTS-49, VERDICTS-125, VERDICTS-75 (rule text), `VALUES_AND_OWNERSHIP.md` §3 and §4, `BORROW_CHECKER_COMPLETENESS.md` §3, the three issue docs, `src/evaluator/calls/function.yo` (`_find_receiver_method_of`, `_r_probe_rank`, `_receiver_own_reference_type`, `_lend_reference_receiver_at_double_slot`, the rule 5 block), `src/evaluator/utils.yo` (`origin_of`, `_origin_push_lend`, `is_temporary_operand`, `_origin_ground_root`).
- Run: 26 small programs, in `ref-receiver-probes-2026-12-22/` beside this file (`run.sh <seed|s1> <name> [run]`). **measured** = I ran it today; `seed` is v0.2.91 (`v92-seed091/bin/yo`), `s1` is the lane's `r3/yo-s1`; both with the worktree's `std`; "ASan" means compiled `--optimize 0 --sanitize address --cc clang` and run. **read** = from the source or the lane's logs. **reasoned** = neither. Nothing was built, and no file in a repository was changed.

## 0. The two rules

**R (the receiver).** In a generic body a receiver typed by a type parameter `F` (as `F`, `&F` or `&mut F`) calls `F`'s method and is lent as it is written, the same way at every instantiation: a place lends its own storage, a value lends a hidden statement local. `F = &U` changes neither the impl nor what is lent.

**O (the origin).** A borrow of a place or a temporary whose type is a reference borrows that storage: its origin holds the place (or `#temporary`) in the borrow's mode, beside what the storage holds, and no sink replaces the place by what it holds.

R is VERDICTS-122 rule 5 completed; it adopts proposal P and goes further on two points (a `&mut` slot on a call result, and no B2 anywhere). O is R-LEND and R-TEMP as written, applied to a place of reference type. O is not new design: v0.2.91 breaks it in safe code, for places and temporaries, with and without a method call (§3).

## 1. Answers

1. **Places: all of them, by rule R.** A binding, a field at any depth (of `self` too), a tuple element, a subscript element `xs(i)`, a `.*` place, and each of them written `(&e)` or `(&mut e)`, lend their own storage. A projection call typed `&F` lends nothing: its value fills the slot. Each origin is the one R-LEND gives `&e` when `e` has a value type (table in §2). What stays an error is exactly what is an error at `F = Foo`: a `&mut Self` slot on a place that is not mutable, and a move of a move-only reference out of a field. No error may exist only at `F = &U`. Reason: the body is one program; rule 5 already says the impl is `F`'s, and the same sentence has to cover the argument, or a generic function is valid at `F = Foo` and rejected at `F = &Foo` (the defect VERDICTS-122 filed as S1 for `clone`).
2. **Call results: rule R covers them in the same branch, with no B2. Rule O is fixed in its own PR, which merges first.** B2 for call results keeps a wrong impl with no error on every run (`rd-call`); P for them is wrong only for a caller that keeps the receiver past the statement, and that hole has a qualified spelling today (`p3`, measured). The hole is not about temporaries: a named reference binding, a field and a list element escape the same way (§3). The escape rule for the temporary is R-TEMP unchanged, with one correction to who is a temporary (§3, O5).
3. **Yes.** A direct `h.v.rd()` with only `impl(&Foo, Rd)` changes from E0610 to accepted. VERDICTS-49 gap 3 asked for the lend and allowed the error only "if that is not a reuse"; `&h.v` already is the field's own storage (VALUES_AND_OWNERSHIP §4, extended to every place 2026-12-09); and the E0610 text itself tells the user to write `r := &(h.v); r.rd()`, the same call. Selection does not change: with both impls present, `r.rd()`, `(&r).rd()`, `h.v.rd()`, `(&h.v).rd()` and `mkf(&a).rd()` are `Foo`'s on both binaries and stay so (`a1`, measured: 41 five times; `q := &h.v; q.rd()` is 141).
4. **Rule R changes no program that is right today, except in two classes, both intended** (§4). (i) A generic call through a trait implemented differently for `U` and `&U` now runs `&U`'s: that is the S1's fix. (ii) Once O lands, a result that borrows from `self` is bound to the lent place and not to its referent, so a generic function that returns it past the place is rejected at `F = &U` as it already is at `F = U`. Non-generic receivers, autoderef order and `clone` on a non-parameter receiver are untouched.
5. **Two PRs in order after H2: O, then R as one branch.** R is built now, in parallel. Neither may leave a right-to-error row, and R may leave no error-to-unsound row, which is why it merges on top of O. Minimum for v0.2.92: both. What may slip with a loud error is listed in §5; nothing that is right in v0.2.91 is on that list.

## 2. Rule R: receiver shape × slot

At a specialization with `F = &U` (the same rows hold for `F = &mut U`). "held(e)" is `origin_of(e)` read as a reference value (R-READ, R-FIELD, R-CALL). The result's origin is R-CALL's over the receiver's origin and the callee's signature.

| Receiver `e` | `self : &Self` (slot `&&U`) | `self : &mut Self` (slot `&mut &U`) | `self : Self` |
| --- | --- | --- | --- |
| a binding `v : F` (a parameter, a local, a `match`, `for` or destructuring binding) | lends `v`'s storage; `{(v, &)}` ∪ held(v) | needs `mut(v)`; `{(v, &mut)}` ∪ held(v); otherwise the error a value-typed `v` gets | the reference, copied (`&U` is `Copy`): held(v). `F = &mut U`: `v` moves |
| a field, nested field, field of `self`, tuple element `x.a.b`, `t.0` | lends the field; the field's place rooted at its holder; when the path crosses a reference (`self : &H(F)`), that reference's origin (R-DEREF); ∪ held | needs a mutable path (a `mut` holder, or a path through `&mut`); otherwise the value-type error | the copy: held(`x.a.b`). `F = &mut U`: E0901, as for any move-only field |
| a subscript `xs(i)` | lends the element; root `xs` in `&` (index places on one root overlap, decision 28); ∪ held | through `IndexMut`; root `xs` in `&mut`; needs a mutable `xs` | the copy: held |
| a `.*` place (`b.*` on `Box(F)`) | lends the place; rooted at the handle (`deref_is_owning_handle_step`) ∪ held | needs a mutable handle | the copy |
| `(&e)`, `(&mut e)` over any row above | the same call as `e.m()` (VERDICTS-75): the row of `e` | `(&mut e)`: the row of `e`; `(&e)`: E0908, as today | as today (`_reject_explicit_ref_receiver_slot_of`) |
| a binding `f : &F`, or a projection call typed `&F` (`b.as_ref()`) | no lend: the reference is the slot's value; `origin_of(f)`, or R-CALL's roots | `&mut F` only; `&F` is the value-type error | the copy read through it |
| a call result typed `F` (`idf(x)`, `mk()`, a constructor, an arm join) | a hidden statement local; `{(#temporary, &)}` ∪ held(result) | a hidden statement local; `{(#temporary, &mut)}` ∪ held(result) | the value itself: held(result) |

Riders:

- **A `&mut` slot on a call result is accepted**, against proposal P. `mk().bump()` with `bump(self : &mut Self)` is accepted at a value type today (`x2`, measured), where the write is lost in the same way, so "the write would be lost" is not a reason that separates `F = &U`. This cell may slip (§5).
- **`Self = F` is read from the specialization, not rebuilt from the receiver.** `_type_parameter_self` peels a recorded number of references off the receiver's evaluated type. Two of the lane's wrong rows come from that type being one read ahead (`(&x.v)`, read; the index row, not traced), and the coordinator reports a third (a binder named `E` instead of `T` turns `x(usize(0)).to_string()` into E0610 on the branch, because the element's type variable is matched by name; not rerun by me). Required: the body's check records which type parameter (by its id) types the receiver, the specialization takes `Self` from its own binding of that parameter, and a receiver whose peeled type disagrees is an internal compiler error. It is never the read-through path: a silent fallback there is the S1 again.
- **The fallback on a miss stays**: when no impl answers at `Self = F`, the probe reads through, as rule 5 says.
- **Operators are not receivers.** `x.v == o` with `x.v : F` at `F = &U` stays E0926 (VERDICTS-49 gap 1's recorded limit, `issues/2026-11-13-an-operator-operand-that-is-a-reference-field-or-a-reference-temporary-does-not-select-an-impl-over-the-reference.md`). Rule R is the answer there too (an operand is lent as written), and it may land with this branch if it is a reuse; otherwise it slips with its E0926.
- **`clone`**: `e.clone()` with `e : F` at `F = &U` is the copy of the reference for every row of the table (VERDICTS-122 rules 3 and 5). Its origin is held(e), never the lent place (R-COPY): `idf(x).clone()` returned from `go(x : T) -> T` is legal. The branch's E0923 on `clone-call` is a bug (read from `clone-call.s1.chk`).
- **The E0610 of `_lend_reference_receiver_at_double_slot` has no case left** once every row is built. Where a cell slips, the message keeps the qualified call as its advice and drops `r := &(e); r.m(...)`: until O lands that spelling is the unsound one (`p1`).

## 3. Rule O: a borrow of a reference-typed place, in general

### What v0.2.91 does (all measured on `seed`; `check` accepts every program)

| Probe | Program | Result |
| --- | --- | --- |
| `v1` | `mut(o) := Option(&(&Foo)).Some(&ra); { rb := &a; o = .Some(&rb); }; read o`. No generic, no call | ASan: stack-use-after-scope |
| `x12` | the same through the generic `wrap(&rb)` | ASan: stack-use-after-scope |
| `v3`, `v4` | through a non-generic `wrap2(x : &(&Foo, p)) -> W2(p)`; through `idr(x : &(T, p)) -> &(T, p)` | accepted (check only) |
| `x9` | `{ h := H(&Foo)(v : &a); w = wrap(&h.v); }; read w` | ASan: stack-use-after-scope |
| `x7` | `w := wrap(&h.v); h.v = &b; read w` | accepted; prints 7: a live `&` saw its referent change |
| `x11` | `w := wrap(&ra); ra = &b; read w` | accepted; prints 7 |
| `x10` | `w := wrap(&h.v); eat_h(h); read w` | accepted (check only) |
| `x8` | `w := wrap(&xs(usize(0))); xs.push(&b); read w` | accepted (check only): a reference into a buffer that `push` may move |
| `p1` | the METHOD route: `mut(w) := ra.kp(); { rb := &a; w = rb.kp(); }; read w`, `kp(self : &(Self, p)) -> W(Self, p)` on `impl(&Foo, Kp)` | ASan: stack-use-after-scope |
| `p3` | `w := (&Foo <: Kp).kp(&mkf(&a)); read w` | ASan: stack-buffer-overflow |
| `t1` | the lane's issue: `{ w = wrap(&mkf(&b)); }` | ASan: stack-buffer-overflow |
| `p2` | `w := rb.kp(); rb = &b; read w` | E0911: right |
| `x5`, `g1`, `g2` | the value-typed twins (`k := mk().keep()`, a lent field of an inner holder stored outside) | E0911: right |

With the coordinator's rows (read: a kept place through a method at a `return` is E0912, right; through the generic free function it is accepted; a kept call result through the qualified method is accepted), there are three faces, not one:

- **A, the `=` join grounds the place away.** `_origin_ground_root` (`utils.yo:17639`, read) replaces a root that is a reference binding by the binding's entries, "whose own place is not what the value points into". For a `&&U` the binding's own place is exactly what the value points into. This face is on the method route too (`p1`), so "places on the method route are independent of the S1" is false for a store.
- **B, a free function's `&(T, p)` slot at `T = &U`** (and the non-generic `&(&Foo, p)`, and a constructor payload) loses the place at every sink, the write check included (`x7`, `x9`, `v1`, `v3`). Not traced.
- **C, a temporary that holds a reference is not a temporary.** `is_temporary_operand` (`utils.yo:13242`, read) answers false for every call typed as a reference. It cannot tell `takes(&mkf(&b))` at a `&Foo` slot, where the reference is passed on (accepted today, `x3`, and right), from the same operand at a `&&Foo` slot, where the statement's hidden local is lent.

### The rule

- **O1, the lend.** `&e` or `&mut e` (written, or the autoref of a receiver or an operand) whose type is one reference above `e`'s own reference type, `&(&(U, q), p)`, borrows `e`'s storage. `p` is the place R-LEND gives a value-typed operand of the same shape (rooted at its binding; at the handle through an owning `.*`; at the crossed reference's origin when the path goes through one), or `#temporary` when `e` is not a place. `q` is held(e).
- **O2, one set, both parts.** The origin of the `&&U` value is `p ∪ q`, each entry in its own mode. Every sink reads both: `bind`, the `=` join, a field or payload store, `lend_through`, `return_check`, a capture, and rule U's stored roots. The `p` entry is an own-storage entry: the join never grounds it (it stays beside the binding's entries, as A27's clause keeps `&h` beside what `h` holds), and `return_check` reads it as a place of this frame even when the binding is a reference-typed parameter, whose slot dies with the frame. It is never read as the rigid origin named after that parameter.
- **O3, reading through.** `x.*` with `x : &(&(U, q), p)` is the inner shared reference, copied: its origin is `q` alone. A `&mut` inner reference cannot be copied out through an outer reference; `&x.*.*` and `&mut x.*.*` are reborrows and hold `p ∪ q`.
- **O4, signatures.** A callee says which part its result holds by the name it spells. `g(x : &(&(Foo, q), p)) -> &(Foo, q)` returns the inner reference only, so `r := f; g(&r)` returned from `r`'s frame stays legal; so does a generic `-> T` at `T = &(Foo, q)` (a holder passed on contributes what it holds, R-CALL). An elided result is O2's union, so the same call is then E0912 at the return, and the repair is to spell `q`. One name on both levels (`&(&(Foo, p), p)`, `W(&(Foo, p), p)`) is an equation: the storage itself must lie in `p`. So `W(&(Foo, p), p)` may be returned holding a `&&Foo` parameter passed on, or a field reached through a parameter of origin `p` (`wrap(&x.v)` with `x : &(H(&(Foo, p)), p)`). A local, a by-value parameter's own slot (`wrap(&f)`) and a temporary are E0912, whatever the result declares.
- **O5, temporaries.** R-TEMP is unchanged: a hidden statement local, a block local in P2's extending positions, E0911 at a `bind` or `=` past the statement and E0912 at a return. The correction is the classification: an operand that is not a place is a temporary at every lend whose type is one reference above the operand's own type, a call typed as a reference included. Where `&f()` is typed as the reference passed on, nothing is lent and R-CALL's roots apply, as today.
- **O6, accesses.** While `(r, &)` own-storage is live, `r` may be read and read through; it may not be re-pointed or moved, and a write through an `r : &mut U` is an access of `r` by name, so it conflicts. While `(r, &mut)` is live, `r` is not used.

### Checked against the standing rules

- **Decision 43 and §4's "a lend of a place of reference type is a reference to the reference"**: that paragraph fixed the type and the C. O is its origin half; the paragraph gains one sentence (§6).
- **R-LEND, R-TEMP** (`BORROW_CHECKER_COMPLETENESS` §3): no text changes. R-LEND says `{(place, mode)}` with no exception for a place of reference type; faces A and B are the implementation's exceptions.
- **Rule U** (VERDICTS-125): the result of a cell-lend call holds `origin_of` of every other argument. Under O2 an argument `&r` at a `&&U` slot contributes the own-storage entry too. U3 already judges a stored root of this frame as E0912. No change to U.
- **Rule P** (VERDICTS-125): P pins a `&mut` reference binding when a join grounds through it. O never grounds an own-storage entry, so P does not fire for a lend of the binding itself, and the entry in the holder's set is the exact form of what P approximates. P still fires for the reborrow `&a.*`. Required row: `last = .Some(&a)` with `a : &mut X` at `Option(&(&mut X))`, then a write through `a`, is E0911.
- **K4, K5 of VERDICTS-125** (loop-local handles) are reborrows through a handle and must keep passing.

### Must O land before P?

Yes for the merge, no for the work. Every program R newly accepts that keeps its receiver has a twin v0.2.91 accepts with the same address (`p1`, `p3`), so R adds spellings, not a hole. But R would turn E0610 into accepted-and-unsound for those programs (`h.v.kp()` stored outside `h`'s block, `mkf(f).kp()` returned), and an error that becomes a wrong program is worse than the right-to-error rows that already block the branch. So R's negative rows are required rows, they can pass only on top of O, and R merges after O. Fallback **F**, if O is not Tier 1 green 48 hours after R is otherwise READY: R merges with rule R applied only where nothing in the call can hold the receiver (at the specialization, the result type and every other parameter's type carry no origin, closure loan, scoped handle or future: VERDICTS-125 U1's predicate set), and v0.2.91's path elsewhere. That covers `Display`, `Debug`, `Eq`, `Ord` and `Hash` with no regression; the condition is deleted in O's PR.

## 4. Question 4, by program

- **A method on both `Foo` and `&Foo`, non-generic** (`a1`, measured on both binaries): `r.rd()`, `(&r).rd()`, `h.v.rd()`, `(&h.v).rd()`, `mkf(&a).rd()` print 41, `q := &h.v; q.rd()` prints 141. Rule R reads only a receiver whose type the body's check recorded as a type parameter, and Q3 only replaces an E0610 raised after selection, so none of the six moves. They become pinned rows.
- **Generic, both impls** (`x1`, measured): `v.rd()` and `w := v; w.rd()` are 41 on `seed`, 141 on `s1`; `(&v).rd()` and `f.rd()` with `f : &F` are 141 on both. The lane's table adds field, nested, `self` field, tuple, call (41 on `seed`). All become 141: class (i).
- **std's five traits**: the blankets over `&T` forward, so the value is the same and only the address passed differs. `show(x : T)`, `show(x : H(T))` and `show(idf(x))` at `T = &str` and `T = &String` check on `seed`; on `s1` the field form is E0610 (`s1a`, measured). `H(&str)` is the common instantiation and is not in the lane's table.
- **A by-value `self`** (`IntoIterator` over `&C`): already `&C`'s impl in v0.2.91, because a by-value slot of type `&C` is probe step 0 for a `&C` receiver (`_r_probe_rank`, read). No change.
- **Autoderef order**: a handle (`Box`, `Rc`) is not a reference and `.` does not forward through it (VERDICTS-73). No change.
- **`clone`**: on a receiver not typed by a parameter, VERDICTS-122 rules 1 to 4 stand. On one typed `F` at `F = &U`, every non-binding row is a type error on both binaries today (E0601, E0604, E0923) and becomes the copy. No row goes from a value to another value (reasoned: `Foo`'s clone typed `F` cannot unify with `&Foo`).
- **Aliasing**: `x.v.m(bump(x))` with `bump(x : &mut P(T)) -> &mut i32` is accepted on `seed` at `T = &Foo` and at `T = Foo` (`ov`, `ov2`, measured; `ov` prints 41). Under R the two instantiations lend the same place, so the verdict at `&Foo` stays whatever it is at `Foo`. See doubt 4.
- **Class (ii)**, reasoned: `f(x : H(T)) -> &str` returning `x.v.name()` (a blanket `name(self : &Self) -> &str` over `&T`) is accepted in v0.2.91 at `T = &Foo`, where the referent is passed, and E0912 at `T = Foo`. Under R and O it is E0912 at both. Reason for the rejection: the signature lets the result borrow the lent storage, and the function is invalid at every other instantiation.

## 5. Delivery

1. **H2** (`v0291/fix-k1-origins`) merges first, as planned.
2. **PR O**, off develop after H2: faces A, B and C, the rows of §7.2, the issue docs. It changes no dispatch. Its only permitted new errors in `src/`, `std/` and `tests/` are real escapes and O4's elided-result class; the PR lists each. Gate: seed check of the changed files, `check ./src`, `check ./std`, `origins-corpus.sh`, `origins-unsound.sh`, `tests/ref-of-ref.test.yo`, `impl-ref`, `local-borrows`, `ref-field-borrow`, `unsafe-cell`, `arena-origin`.
3. **PR R** (`integ/v0292-v122q2`), one branch, rebased on O: every cell of §2's table at once. Staging R by receiver shape is not allowed as merges: each partial stage either regresses (E0610) or keeps a silent row. Gate: the regenerated table (§7.1) on both binaries with no right-to-error row and no WRONG row, the negative rows, then the lane's gates.

Minimum in v0.2.92: O whole, and R for the `&Self` and `Self` columns of every row, bindings to call results. The cut waits for both (the standing rule). If the coordinator must cut without R complete, the only partial that may ship is B2 for the unfinished shapes, with the S1 listed as open; E0610 for them may not ship.

May slip, each loud and each an error in v0.2.91 too:

- the `&mut Self` column on a call result (E0610);
- an operator operand typed `F` at `F = &U` (E0926);
- `clone` on a non-binding receiver, as long as it stays a type error and never `U`'s clone;
- Q3's direct call, if it does not share the path after all (E0610);
- `Box(&i32)` and `ArrayList(&i32)` hash, a C compile failure in v0.2.91 and E0610 on the branch (the receiver is an `unsafe(...)` block there, read from the table), and `Option(&i32).to_string()`: an error at `check` is the floor; they need their own issue if R does not fix them.

Not this lane's: the `&H(T)` codegen S2 and the totality-glob S3 the lane filed.

## 6. Amendments, word for word

Verdict files are records, so each gets a dated note, as VERDICTS-122's census correction did.

**VERDICTS-49, gap 3, under "Change."**, after the three bullets:

> **Amended 2026-12-22 (VERDICTS-127).** The second and third bullets are replaced. Step 1 or 2 on a reference **place** (a binding, a field at any depth, a tuple element, a subscript element, a `.*` place; bare, or written `(&e)` / `(&mut e)`): lend the place's own storage, as the argument `&e` does; a `&mut` slot needs a mutable place, as at any type. Step 1 or 2 on a reference **value** (a call's result, a constructor, an arm join): a hidden statement local (R-TEMP), as a value receiver of any type is lent. Never the mis-passed C, and never an error the same receiver would not get at a value type. The origin of either lend is VERDICTS-127 rule O.

**VERDICTS-122, section 2, rule 5**, appended:

> **Amended 2026-12-22 (VERDICTS-127).** The receiver is any expression typed by `F`, not only a binding, and it is lent as written, the same way at every instantiation: a place (a binding, a field, a tuple element, a subscript element, each also as `(&e)`) lends its own storage, and a value lends a hidden statement local. `Self = F` is taken from the specialization's binding of `F`; a receiver whose type disagrees with it is a compiler error, not the read-through path.

**VERDICTS-122, "Migration impact", the rule 5 bullet**: "reached through a by-value parameter-typed receiver" becomes "reached through any receiver typed by the parameter".

**`plans/reference/VALUES_AND_OWNERSHIP.md` §3**, the `clone` bullet's last sentence, appended:

> The receiver is lent as written at every instantiation: `x.v.m()`, `t.0.m()`, `xs(i).m()` and `(&x.v).m()` lend that place's own storage at `F = &U` as they do at a value type, and a call result lends a hidden statement local (VERDICTS-127).

**§4**, the bullet "A lend of a place of reference type is a reference to the reference", appended:

> Its origin is that place (or the statement's temporary) in the lend's mode, beside what the place holds, and no store, join or return reads the place as what it holds: `o = .Some(&r)` freezes `r` and cannot outlive it (VERDICTS-127 rule O). `x.*` on a `&&T` is the inner reference, with the inner origin alone.

`docs/{en-US,zh-CN}/OWNERSHIP_AND_BORROWING.md` take the same two sentences; `yo explain E0610` drops the "bind the reference to a local first" advice for this case.

## 7. Required rows

### 7.1 Rule R (the lane's table, regenerated)

- **Regenerate with a binder name no std type uses** (`E`, not `T`), and add an instantiation at `&str` and at `&String`.
- Final expectations, `seed` → after R: every `to_string-*`, `hash-*`, `blanket-*` row right; every `rd-*` row 141 (nine shapes); every `cmp-*` row `true`; every `clone-*` row 41; `eq-binding`, `eq-call`, `eq-index` right, the other `eq-*` rows right or E0926; `std-box-to_string`, `std-box-cmp`, `std-list-to_string`, `std-list-clone-eq` right.
- New positive rows: `(&v).rd()` and `w := v; w.rd()` (141); a `for(xs, e => …)` and a `for(&xs, e => …)` binding; a closure parameter typed `F`; `self` in a blanket `impl(generic(T), T, …)`; a `self : Self` method on a field and on a call result; a `&mut Self` method on a field of a `mut` holder; `F = &mut Foo` once, right or a loud error; Q3's five direct spellings with only `impl(&Foo, Rd)` (141); `x.v.m(bump(x))` with the same verdict at `T = &Foo` as at `T = Foo`.
- Pinned, unchanged: the six non-generic lines of `a1`.
- Negative rows: a `&mut Self` method on a field of an immutable holder is the value-type error at both instantiations; `x.v.m(&mut x.v)` is E0910 at both; a receiver whose recorded parameter disagrees with its type is the compiler error (a unit test in `tests/internal`).
- Negative rows that need O, each with the method spelling R opens: `{ h := …; w = h.v.kp(); }` read outside is E0911; `mkf(f).kp()` returned is E0912 and bound past its statement is E0911; `k := idf(x).keep()` at `T = &Foo` is E0911 as it is at `T = Foo` (`g1`); class (ii)'s `x.v.name()` returned is E0912 at both.

### 7.2 Rule O (`tests/origins/unsound/`, one file per program, compiled and run under ASan before the fix)

| Row | Program | After |
| --- | --- | --- |
| N1 | `v1`: `o = .Some(&rb)` from an inner block | E0911 |
| N2 | `x12`, `v3`, `v4`: the same through `wrap`, `wrap2`, `idr` | E0911 |
| N3 | `x9`: `w = wrap(&h.v)`, `h` in an inner block | E0911 |
| N4 | `x7`, `x11`: the field or the binding written while lent | E0911 at the write |
| N5 | `x10`: the holder moved while its field is lent | E0911 |
| N6 | `x8`: `xs.push` while an element is lent | E0911 |
| N7 | `p1`: `w = rb.kp()` from an inner block | E0911 |
| N8 | `p3`, `t1` (both programs of the lane's issue), the coordinator's `neg-call-qualified` | E0911; E0912 at the return |
| N9 | the coordinator's `q0`, `q1`, `q3`; `wrap(&f)` of a parameter's own slot returned | E0912; E0911 for the store |
| N10 | `last = .Some(&a)` with `a : &mut X`, then a write through `a` | E0911 |

Must keep passing: the lane's `neg-control-field-used-in-frame`; a holder used inside its statement (`println(wrap(&mkf(&a)).r.*.n)`); `x3`; `p2` (E0911 stays); `r := f; g(&r)` returned with `g`'s inner origin spelled, and with a generic `-> T`; `wrap(&x.v)` returned with `x : &(H(&(Foo, p)), p)`; VERDICTS-125's K1 to K7; VERDICTS-49 piece 3's tests (`HashMap(&String, i32)`, a sort of `ArrayList(&T)`, std's adapters over a reference `Item`); both corpora, with their counts restated.

## 8. DECISIONS.tsv rows

Real tab characters between the six columns. The second row's check column is `none: lands with PR O …` only if R's PR reaches develop first under fallback F, raising `plans/DECISIONS.none-baseline` by one until O merges.

```text
VERDICTS-127.receiver-lent-as-written	decided	generics,traits,calls,borrows	In a generic body a receiver typed by a type parameter `F` calls `F`'s method and is lent as written at every instantiation, `F = &U` included: a place (binding, field, tuple element, subscript element, `(&e)`) lends its own storage and a value lends a hidden statement local; no error exists only at a reference instantiation; `Self = F` is the specialization's binding of `F`	plans/reference/VALUES_AND_OWNERSHIP.md §3	tests/impl-ref.test.yo
VERDICTS-127.borrow-of-a-reference-place-names-the-place	decided	origins,borrows	A borrow of a place or temporary whose type is a reference (`&r`, `&h.v`, `&xs(i)`, a receiver's autoref at a `&&U` slot) holds that place (or `#temporary`) in the borrow's mode beside what the place holds; no bind, join, store or return reads the place as what it holds; `x.*` on a `&&U` holds the inner origin alone	plans/reference/VALUES_AND_OWNERSHIP.md §4	E0911, E0912, tests/origins/unsound (rows N1 to N10 of VERDICTS-127)
```

`VERDICTS-122.type-parameter-is-not-read-through` keeps its row. `plans/ROADMAP.md`: v0.2.92's row gains PR O beside rule 5.

## 9. Issues

- The lane's `…-a-lent-temporary-that-holds-a-reference-outlives-its-statement.md` stays S1 and is face C. File face A and face B as a second S1, on develop today as a docs-only PR (the hole is in two published releases): "a borrow of a reference-typed place is recorded as a borrow of its referent", with `v1` as the minimal reproducer and `p1`, `x7`, `x8`, `x9` beside it. Both move to `issues/fixed/` in PR O.
- The lane's `…-a-field-or-element-typed-by-a-type-parameter-runs-the-referents-impl.md` is fixed by R; add the `&str` field row and the binder-name collision to it.
- To file, found while probing and not part of this ruling: doubt 4.

## 10. What in the lane's note is false or incomplete

1. "A lent field's origin is the FIELD's place" holds for the qualified method at a `return` (the lane's `neg-field-qualified-kp`, read) and is false elsewhere: `x7`, `x9`, `x10` (a free function), `p1` (a method, a store).
2. "No new lending rule is invented; the method spelling stops refusing what the qualified spelling does" is true of the address passed and not a specification of the origin: the qualified spelling is unsound today (`p3`, `x9`).
3. The S1 is not "a lent temporary": `v1` needs no call and no temporary. `is_temporary_operand` is one of three faces.
4. "At a `&mut &U` slot a call result stays an error: the write would be lost": the same write is lost and accepted at a value type (`x2`).
5. The table's 18 right-to-right rows include the index rows, which pass only because `gen.py` names its binder `T` (the coordinator's measurement), and the table has no `&str` row; `H(&str)`'s `to_string` regresses as well (`s1a`).
6. The coordinator's "places on the method route look independent of the S1" is false for a store from an inner block (`p1`).
7. B1's "undecidable" is right (reasoned): two impls are two bodies, and a list of std's five would be a special case.

## 11. Remaining doubts

1. **O's false rejections are not measured.** O4's elided-union class and stores of `&r` into longer-lived holders may exist in `src/`, `std/` or `tests/`. PR O's check of the three trees is the measurement; if the count is large, the fix is O3 and O4 precision, not a narrower O.
2. **Face B is not traced.** I do not know whether one change closes the generic slot, the non-generic `&(&Foo, p)` slot and the constructor payload. If they are three sites, O is larger than one predicate and fallback F becomes likely.
3. **Spelling two origins on one nested reference** (`&(&(Foo, q), p)`) is assumed to parse and check; I measured only `&(&Foo)`. A result typed `&Self` at `Self = &Foo` is refused at the declaration today ("a reference to a reference … a projection returns `&T`", `x6`), so some of O4's examples need that wall's rule restated; I did not look for where it lives.
4. **`x.v.m(inner(x))` is accepted at a value type** with `inner(x : &mut P) -> &mut i32` returning `&mut x.v.n` (`al`, measured on `seed`: `check` passes, the program prints 0 where a read after the write would give 1). That is a `&Self` receiver and a `&mut` into the same field in one call, which decision 28 makes E0910. Not traced, not filed; it is independent of this lane and decides what the `ov` row's verdict should be.
5. **A generic body has no origin check until it is instantiated** (`g1`, `g2`: accepted with the call in `main` removed, E0911 with it, at `T = Foo`; measured). So no argument of the form "the abstract check covers `F = &U`" is available, and each row of §7 must be instantiated at a reference type.
6. **The index row is not traced** by the lane or by me. If a subscript receiver cannot be given §2's row in this cycle, it falls under "the only partial that may ship is B2", not under the loud list: `to_string` on an element is right today.
7. **Rule R's `&mut` cell for a temporary** accepts a write that is lost. I ruled by uniformity with value types; if the maintainer wants `mk().bump()` refused at every type, that is a separate question and R follows it.
