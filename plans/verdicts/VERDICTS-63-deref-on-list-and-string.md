# VERDICTS-63 — `Deref` on `ArrayList` and `String`: a `deref` projection on the one trait, with `DerefMut` as its write half; an owner's own member wins; a non-prelude impl needs an unsized `Target`; the compiler half is one PR in v0.2.79 and the two std impls are v0.2.80

**Binding, 2026-11-15.** Read against `issues/questions/deref-on-arraylist-and-string-trait-method-or-compiler-projection.md`,
`plans/VALUES_BY_DEFAULT.md` §3.3, decisions 32, 43, 46 and 49, VERDICTS-25 (R-PROBE), VERDICTS-31 (R-CALL, R-DEREF),
VERDICTS-58 decision 28, VERDICTS-60, -61 and -62, `plans/backlog/SEED_VERSION_AUTOMATION.md` (F2),
`docs/en-US/INDEX_TRAIT.md`, and `src/evaluator/{values/impl.yo, trait_checking.yo, calls/function.yo, calls/index_trait.yo,
exprs/property_access.yo, utils.yo}` on `origin/develop` `1f9ac3d8b`. Probes are in `v0273/fable/probe-63/` (`src/`, `out/`,
the std edits as diffs under `patches/`). Binaries: **seed** = installed `yo` 0.2.77; **dt6** = `vbd-logs/sweep/bin/yo-dt6`
(develop, built Nov 15 11:06), both with the std of `1f9ac3d8b` or a patched copy of it. Nothing was built and nothing in
any repository was edited. The single-file probes ran without the heavy lock while other lanes were building, so the
two timings of decision 15 are indicative. §8 is the evidence, §9 what is inferred.

| | Verdict |
| --- | --- |
| Mechanism | **Option 1, amended.** `Deref` gains the projection `deref : fn(self : &Self) -> &Self.Target`; the write half is a second trait, `DerefMut`, selected as `IndexMut` is. The cells implement both methods in the prelude and keep their native place. Option 2 (named fields) is rejected: neither std type has that shape. |
| Resolution | **An owner's own member wins.** The step from `ArrayList(T)` to `[T]` is R-PROBE's ordinary deref step. Decision 32's clash error stays the rule for handles (`Box`, `Rc`, `Arc`, raw pointers). Measured on a stand-in owner: today's rule makes `b.len()` E0616, so every `list.len()` would be. |
| The wall | **It becomes a rule.** Outside the prelude (and D2's cell views) a `Deref` impl is accepted when its `Target` is an unsized type. A wrapper over a sized payload stays rejected, as #1191 decided. |
| Seed | **Generation A is one compiler PR in v0.2.79; Generation B (the two std impls) is the first std PR of v0.2.80.** No rider in v0.2.78, no extra release. The v0.2.77 seed evaluated A's prelude half and built two programs on it; the whole-std check did not run. |
| Slot | **Written from Nov 22 on a parked branch; merges on day 2–3 of v0.2.79, behind the `str` flip and in front of 3c. Wall: Nov 28 12:00.** Past it, a gap between two retype PRs, then behind the parser drop. |

## 1. The mechanism

1. **`x.*` on a `Deref` type is the `Target` place its `deref` projection yields.** The trait, as Generation A writes it:

   ```yo ignore
   Deref :: trait(
     id := "Deref",
     Target : Type,
     deref : (fn(self : &Self) -> &Self.Target)
   );
   DerefMut :: trait(
     id := "DerefMut",
     Target : Type,
     deref_mut : (fn(self : &mut Self) -> &mut Self.Target)
   );
   ```

   *Why: a list's view is computed, not stored. `ArrayList` holds `_ptr : ?*T` and `_length`, `String` is
   `newtype(_bytes : ArrayList(u8))`, and the fat pointer needs a `match` on the first and a retype on the second. A
   projection already says exactly that, and its result is rooted at its borrow parameter by the rule every `-> &T`
   function obeys (decision 24, R-CALL). No new origin rule, no new place kind and no codegen are needed.*
2. **The write half is `DerefMut`, chosen as `IndexMut` is chosen.** A read calls `deref`. A write, a `&mut` lend, a
   `self : &mut Self` receiver and `addr_of` call `deref_mut`. A type with `Deref` and no `DerefMut` has a read-only
   `.*`, and the error names the missing `DerefMut` (the `Index`-without-`IndexMut` text). A `DerefMut` impl needs a
   `Deref` impl, and the two agree on `Target` as `Index` and `IndexMut` agree on `Output`.
   - `Box` implements both. `Rc` and `Arc` implement `Deref` only: decision 46 restated. `&mut rc.*` stays E0919 with
     its own text, because the handle's `.*` is read natively (decision 3).
   - `String` implements `Deref` only until a `&mut str` method exists. `ArrayList` and `Array` implement both.
   *Why: the issue's option 1 has no write half, so `list.*.sort()` and `&mut list.*` had no meaning. Decision 34 already
   split element access this way, and `calls/index_trait.yo` already has the selection and its four error texts.*
3. **The cells implement the methods, and the compiler keeps reading a handle's `.*` natively.** `Box`, `Rc` and `Arc`
   write `deref` as `&self.*.*` (`Box` also `deref_mut` as `&mut self.*.*`). A handle is a type for which
   `cell_handle_view(ty)` or `unique_box_payload_type(ty)` holds; every other `Deref` type is an **owner**.
   *Why: the method must bottom out somewhere, and for a cell that is the payload pointer. The two readings name the same
   place, so the difference cannot be observed. Every impl then has the method: one body over
   `where(D <: Deref(Target := P))` calls `d.deref()` on a `Box` and on an `Rc` (measured, p4). A trait whose method
   some impls lack would be two traits under one name.*
4. **The lowering of an owner's `.*`.** `&x.*` is the call `Deref.deref(&x)`: the reference the projection returns.
   `&mut x.*` is `DerefMut.deref_mut(&mut x)`. In every other position `x.*` is that call's place, which is the reading
   a projection call already has as an operand, a receiver and a subscript base (`INDEX_TRAIT.md`, "Calling a projection
   directly"). The rewrite is recorded with `note_rewritten_node`, as auto-dereference records its own.
   *Why this form and not "the call, then the reference's `.*`" (measured): `v := &b.view().*` is rejected today
   ("A local borrow needs a place"), and so is `w := &mut b(())` over an `IndexMut` place. `v := b.view()` and
   `w := b.view_mut()` bind, freeze the owner and run under ASan (p1, p2, p3).*
5. **Option 2 is rejected.** `Deref(Target : [T], data : _ptr, len : _len)` fits neither std type (decision 1), and
   `Array(T, N)` is a third shape. Each shape would be evaluator and codegen work during the retype. Naming two fields
   is also an unchecked claim that the first `len` elements are initialized: an `unsafe` assertion with no `unsafe`.
6. **Two third options were weighed and rejected.**
   - *No `Deref` on the two types; the view is `xs(..)` and `s.as_str()`.* It needs no compiler work, and both spellings
     exist anyway (decision 49). But then every `str` method is written twice or called as `s.as_str().trim()`.
   - *A second trait for owners, with `Deref` left as the cells' marker.* The v0.2.78 seed would read the std impls, so
     the whole feature would ship in v0.2.79. But `.*` would be defined by two traits, and
     `where(D <: Deref(Target := str))` would exclude `String`. One week of seed delay does not justify that.

## 2. Resolution: what an owner forwards

7. **An owner's `.*` step is R-PROBE's ordinary deref step.** It is consulted only when no earlier step applies, so a
   member the owner has is the owner's. A member only the view has is reached through `deref` or `deref_mut`, chosen by
   the method's slot. Fields forward by the same step (a tail struct's sized fields).
   *Why not decision 32's error. Measured (p5b): with the impl merely admitted, `b.len()` is E0616 on both binaries, so
   every `list.len()`, `is_empty()` and `contains()` in every program would be. Deleting the duplicates does not end it:
   `String` and `str` must both implement `Hash`, `Ord`, `ToString` and `ToJson` for generic bounds, so
   `a.name.cmp(&b.name)` and `self.name.hash(hasher)` would be errors with nothing to choose between.*
   - **Decision 32 is a rule about handles.** A handle and its payload are two objects, so `Rc.clone(w)` and
     `w.*.clone()` are two operations. An owner and its `.*` are one value at two types. The clash check keeps firing
     for `Box`, `Rc`, `Arc` and raw pointers, and its payload walk continues through an owner step
     (`Box(ArrayList(T))`).
   - **The cost, stated:** adding a member to an owner silently re-resolves calls that reached the view's. std's rule:
     an inherent name lives on the owner only for growth, capacity and ownership, plus `len` and `is_empty`. Every other
     read or in-place algorithm is defined once, on the view.
   - `derive(Clone)` and `derive(Hash)` spell a `Deref` field's call through its own impl. That arm is correct for an
     owner field too and is not changed (p11b).
8. **Nothing else dereferences.** A slot does not: `total(&b)` into a `&[i32]` parameter stays E0601 (p11a), and the
   spelling is `&b.*`. An operator operand does not (VERDICTS-62 decision 8: `rs.* == "lit"`). Generation A adds one
   help line to that E0601 when the argument's type implements `Deref` with the expected `Target`.
9. **A capture entry `{ v : &list.* }` stays the existing error for a projection place** (p9e: "A borrow capture names a
   place rooted at a named binding"). The spelling is `v := &list.*;` and then `{ v }`. *Why: the capture region is the
   `modes` lane's, and nothing here needs it changed.* The hoisted form is blocked today by a codegen bug (§5).

## 3. Who may implement `Deref`

10. **Outside the prelude, a `Deref` or `DerefMut` impl is accepted when its `Target` is an unsized type**: `[U]`,
    `str`, a `Dyn(…)`, a tail-unsized struct. A sized `Target` and an open type variable (a `?Sized` one included) are
    rejected. The prelude and D2's cell views in an unsafe-capable file are unchanged.
    *Why this line: unsized content cannot be a field of a sized owner, so a projection is the only way to name it, and
    forwarding is the only way to reach its methods without writing each one twice. A sized payload is a field: the
    owner names it as `w.inner`, and forwarding would add only implicitness, which is what #1191 refused. An unsized
    place is also never moved, bound or assigned whole (E0619), so no rule for moving out through a user's `deref` is
    needed.*
    - The new text: "Cannot implement `Deref` for `W`: its `Target` `i32` has a size. `Deref` outside the prelude is for
      an owner of unsized content (`[T]`, `str`, a `Dyn`); a wrapper over a sized payload reaches it through its own
      field or methods."
    - A user's smart pointer over a sized payload stays closed. It is not decided here.
11. **`Array(T, N)` implements `Deref(Target : [T])` and `DerefMut` in the prelude, in Generation A**, with the body
    `&unsize(&self.*).*`. `deref_target_type`'s struct-only test admits an array. *Why now: it is not seed-gated. The
    v0.2.77 seed reads the impl and stays inert: `a.len()` and `a(i)` keep their meaning (p7).*
12. **`TMisnamed` in `tests/fixtures/cell_handles.yo` becomes a type error at the impl.** D2's sentence "whatever
    `Target` its impl names" is retired: with a required `deref`, a misnamed `Target` no longer type-checks.

## 4. Soundness and cost

13. **The view's origin is the owner, by R-CALL. Every row below is today's behaviour of a hand-written projection
    pair, on both binaries** (the seed misses one, already fixed on develop):

    | Row | Result |
    | --- | --- |
    | `v := b.view(); b.push(3); sum(v)` (p2a, p9b) | E0911 "`v` borrows `b` with `&`" |
    | the view stored in a holder struct, then `push` (p2g) | E0911 |
    | `c := b` while `v` is live (p2e) | E0911 "Cannot move `b`" |
    | `w := b.view_mut(); b.view().len(); zero_first(w)` (p2c) | E0911, the `&mut` borrow is exclusive |
    | `push_and_sum(&mut b, b.view())` (p2d) | dt6: E0910. **Seed: accepted** |
    | `&b.view().*` returned from the function that owns `b` (p3c) | E0912 |
    | `&mut` view through `b : &Buf` (p9c) | E0908 |
    | `x := b.view().*` (p3b) | E0619 |
    | a closure holding the view, then `push` (p10b) | dt6: E0910 |

    So `push`, `clear`, a move and a second `&mut` view are all rejected while a view is live, with no new rule.
14. **The impl's body is checked as any projection is.** In safe code the place is rooted at `self`
    (`&self.items.*`). A view built with `__yo_slice_from_raw_parts` needs an unsafe-capable file, and std's two impls
    carry a SAFETY comment (the first `_length` elements at `_ptr` are initialized; the bytes are UTF-8).
15. **Cost (measured, p6: 800 M element reads, two view calls per element).**
    - `-O2`: 0.47 s through the view, 0.43 s through the fields, and no call to the projection is left in the binary.
    - `-O0`: 11.1 s against 7.4 s.

    No inline alias and no compiler-known shape are added. *Why `len` and `is_empty` stay on the owner (decision 7):
    they are the two names hot enough for the `-O0` call to show.*

## 5. Bugs found (the coordinator files them; I edited nothing)

- **S2: a closure that captures a fat reference by value emits invalid C** (p10a, p10c; seed and dt6).
  `v := unsize(&a); ({ v }() => sum(v))` emits `.__yo_v_v = (&((*__yo_v_v)))` on a `__yo_slice_t`. After the `str`
  flip every `&str` binding is a fat reference, so check this against the `d49-str` lane's list first.
- **S2: a generic impl that omits a required trait member is accepted and satisfies the bound** (p8). The concrete
  impl is E0602; `impl(generic(T : Type), G(T), Shape(Kind : T))` with no `area` passes, and `where(S <: Shape)` holds at
  `G(i32)`. Decision 3 depends on the cells' impls carrying `deref`, and only a test will notice if one does not (p4b).
- **S3: an associated type declared `: ?Sized` makes `Self.Target` not a type** (p4, first run: "Expected a type for
  function return type, got `(Self.Target)`"). `Target : Type` admits an unsized type today, so Generation A keeps
  that spelling. Decision 49's "`Deref.Target : ?Sized`" waits for this fix.
- **S3: returning a local's projection call as the tail of a `-> &[T]` function reports E0901** ("cannot copy
  `(b.view)()`", p2b). It should be E0912, as the `&b.view().*` form reports (p3c).
- **S3: a unit-typed `Index` argument emits an empty C argument in a `:=` binding** (p9f:
  `yo_id_…(&__yo_v_b, )`). Found through the stand-in of p9, not through `Deref`.

## 6. Generations and the schedule

16. **Generation A (v0.2.79, one PR; no std file outside the prelude, no codegen).**
    - `std/prelude.yo`: the two traits; the cells' four impls; `Array`'s two; the doc comment.
    - `src/evaluator/values/impl.yo`: `_throw_if_deref_impl_outside_prelude` becomes decision 10's rule, for both
      traits; `DerefMut` needs `Deref` with the same `Target`.
    - `src/evaluator/trait_checking.yo`: a predicate for "handle" beside `deref_target_type`; arrays admitted.
    - `src/evaluator/exprs/property_access.yo`: decision 4's rewrite for an owner.
    - `src/evaluator/calls/function.yo`: the clash check returns early when the receiver is an owner; the forward
      rewrite takes the owner step through decision 4.
    - Tests and docs of §7. The v0.2.78 seed should read this tree: v0.2.77 evaluated the patched prelude and built
      two programs on it (p4, p7), no name in std, src or tests collides with `deref`, `deref_mut` or `DerefMut`
      (grep), and std and src do not use an owner's `.*`. The whole-std check did not run (§9).
17. **Generation B (v0.2.80, the first std PR, beside S3b-`str`).** `impl(ArrayList(T), Deref(Target : [T]))` and
    `DerefMut`, `impl(String, Deref(Target : str))`, their tests, and `Index(RangeFull)` written as `&self.*`. Which
    methods then move from the owner to the view is a std PR per family, each with its own sweep. Decision 7 makes
    every such move optional and independent.
    *Why not v0.2.79 (measured, p5e): the seed rejects the impl outside the prelude, and v0.2.78 is v0.2.79's seed.*
18. **No rider in v0.2.78 and no extra release.** A rider would need two hunks: the wall admits the impl, and
    `deref_target_type` ignores an owner, or the seed itself raises p5b's E0616 on every `list.len()` in src.
    *Why not: it is new accepted surface in the evaluator during v0.2.78's freeze week (VERDICTS-58 decision 9), to
    gain one week for two impls nothing waits on. `as_str()` and `xs(..)` are seed-readable projections and do not
    need it.* What v0.2.79 publishes: the mechanism, `Array`'s `.*`, and `Deref` for a user's owner.
19. **The slot.**
    - Branch `vbd/d49-deref-owner` off develop, written from Nov 22 by the first lane free after the flip's A is READY.
      It ranks below everything on v0.2.78's forced list and below the `str` flip. Pushed; no PR until the cut.
    - READY on the frozen v0.2.78 tip by **Nov 28 12:00**: it merges on day 2–3 of v0.2.79, behind the `str` flip and
      in front of 3c. *Why behind the `str` flip: the `Target : str` row needs an unsized `str`.*
    - Past the wall it does not wait in front of 3c. It is rewritten on the tip in a gap between two retype PRs:
      a wall replaced by a rule, in three evaluator functions, is the class VERDICTS-58 decision 28 allows there. The
      last chance is right behind the parser drop.
    - Not merged by the Dec 9 freeze: A is v0.2.80, B is v0.2.81, and v0.2.80's notes say (L) excludes `Deref` on the
      two std owners.
20. **Tier 1 for Generation A.** `yo build --std-path ./std`; `check ./src` and `check ./std`; the seed's
    `check ./std` and stage 1; stage 2 and `fixpoint_only.sh`; a C emit-diff of zero for `src/main.yo` against a develop
    binary; the test files of §7, the pos rows also under `--sanitize address --allocator system`; cli-diff-test (the
    prelude's lines move); fmt and `check-issue-refs.sh`.

## 7. Tests and text

**`tests/deref_owner.test.yo` (new).** Two test-local owners: one over an inner `Array` built from raw parts
(`pragma(Pragma.AllowUnsafe)`), one in safe code whose `deref` is `&self.items.*`. The owner's `len` returns its
capacity, so a row can tell the owner's `len` from the view's.

- Positive: `v := &b.*`, as an argument, `b.*.len()`; `w := &mut b.*` and a write seen through the owner; a view-only
  name forwards (`b.is_empty()`); `b.len()` is the owner's and `b.*.len()` the view's; a `self : &mut Self` view
  method through `mut(b)`; `Rc(Owner)` and `Box(Owner)` forward through both steps; `a.*` on an `Array`;
  one generic body over `Deref(Target := [i32])` at the owner and at an `Array`; a `Target : str` owner (after the
  `str` flip); an element type with a counting `Drop` is dropped once, by the owner.
- Negative (`comptime_expect_error`): the rows of decision 13; `&mut b.*` on a binding without `mut`
  (E0917); `b.* = …` (E0619); `&mut` through `Rc(Owner)` (E0919); `total(&b)` (E0601 with the `&b.*` help); a sized
  `Target` and a type-variable `Target` outside the prelude (decision 10's text); `DerefMut` without `Deref`, and
  with another `Target`; `&mut b.*` on an owner without `DerefMut`; `{ v : &b.* }` in a capture list; a concrete impl
  with no `deref` (E0602).

**`tests/deref_auto.test.yo`.** Lines 124–125 expect the new text. New rows: `Box.deref(&b)`, `Rc.deref(&r)`,
`Arc.deref(&a)`, `Box.deref_mut(&mut b)`, and the generic body of p4. Every E0616 row is unchanged.

**`tests/fixtures/cell_handles.yo`.** The two views gain `deref`; `TMisnamed` moves to a `comptime_expect_error`.

**Generation B.** `std/collections/array_list.test.yo` and `std/string/string.test.yo`: `&list.*`, `&s.*`,
`list.push` and `s.push_str` with a live view (E0911), a view-only method through each, and `list.len()` unchanged.

**Text edits.**

- The issue doc: `**Status:** DECIDED 2026-11-15 (VERDICTS-63)`; option 1 gains `DerefMut`; the Recommendation becomes
  decisions 1–4, 7 and 10; "Generation A v0.2.79, B v0.2.80". It closes with Generation B.
- `plans/VALUES_BY_DEFAULT.md` §3.3: "`Deref` marker … Nothing is called at run time … User types cannot implement
  it" becomes: `Deref` carries `deref`, `DerefMut` carries `deref_mut`; a handle's `.*` is read natively; an owner's
  calls the projection; a non-prelude impl needs an unsized `Target`. Its Resolution bullet gains "an owner's own
  member wins; decision 32 is the handles' rule". Decision 32 gains the same scope sentence. V5's D2 loses "whatever
  `Target` the impl names". Decision 49: "`Deref.Target : ?Sized`" is marked as waiting on §5's third bug, and the S2
  line reads "`Deref` on `Array` (v0.2.79), on `ArrayList`/`String` (v0.2.80)".
- `plans/backlog/SEED_VERSION_AUTOMATION.md`, F2's second bullet: "(the design question is open …)" becomes "a
  `deref` projection, VERDICTS-63; Generation A v0.2.79; Generation B at `SEED_VERSION` ≥ v0.2.79".
- `docs/en-US/DESIGN.md` "Auto-dereference" and `docs/zh-CN/DESIGN.md`: the trait text, "Only `Box`, `Rc` and `Arc`
  implement `Deref`" replaced by decision 10, a paragraph on owners with the `.*` forms and decision 7.
  `INDEX_TRAIT.md` (both languages): one sentence that `Deref`/`DerefMut` are projections chosen as `Index`/`IndexMut`
  are. `.github/instructions/yo-syntax.instructions.md`: `&s.*`, never `f(&s)`.

## 8. Probe evidence (`probe-63/`; every row is `compile --optimize 2 --sanitize address --allocator system` and a run, unless it names an error)

```text
E1  p1    a view/view_mut projection pair on a user struct, 8 uses          seed rc=0 | dt6 rc=0
E2  p2a–g, p3b–d, p9b–c, p10b                                             the table of decision 13
E3  p3a   v := &b.view().*                                                 both: "A local borrow (`y := &place`) needs a place"
    p3e   &b.view().* as an argument, b.view().*.len(), &mut b.view_mut().*  seed rc=0 | dt6 rc=0
    p9a   w := &mut b(())  (IndexMut place)                                  both: the same "needs a place" error
E4  p4    patches/t4: Deref.deref on Rc/Box/Arc, DerefMut on Box; auto-deref, Box.deref(&b), Rc.deref(&r),
          Box.deref_mut(&mut b), read(&b) and read(&r) over where(D <: Deref(Target := P))   seed rc=0 | dt6 rc=0
    p4b   patches/t4b: Rc's impl without `deref`                             both: accepted; E0610 only at `Rc.deref(&r)`
E5  patches/t5: an owner PBuf with Deref(Target : [i32]) defined in the prelude
    p5a   b.cap(), b.deref().len()                                          seed rc=0 | dt6 rc=0
    p5b   b.len()            both E0616: "len" is a method of PBuf and of its payload Slice(i32)
    p5c   b.is_empty()       both E0610 (no forward through a non-cell today)
    p5d   v := &b.*          both E0406: No field "*" on PBuf
    p5e   the impl in a user file    both: "Cannot implement Deref here: only the prelude's Box, Rc and Arc implement it"
    p11a  total(&b), total : fn(xs : &[i32])    both E0601: Expected "Slice(i32)", Given "PBuf"
    p11b  derive(Clone) on a struct with a PBuf field; h.b.clone(); Type.impls(PBuf, Deref)   seed rc=0 | dt6 rc=0
E6  p7    patches/t7: Array(T, N) : Deref(Target : [T]) in the prelude; a.len(), a(i), a.deref()   seed rc=0 | dt6 rc=0
    p6    hot loop, dt6: -O2 0.47 s (view) / 0.43 s (fields), objdump: 0 calls of the projection; -O0 11.07 s / 7.41 s
E7  the whole patched std (patches/t4), `check ./std --std-path ./std`      NOT RUN: queued behind an exclusive timing
          run on the heavy lock and withdrawn (out/run-std-check.sh is the script)
E8  p8    a generic impl with no `area`       both rc=0;  the concrete impl: both E0602
    p9e   { v2 : &b(()) } capture entry       both: "A borrow capture names a place rooted at a named binding"
    p10a, p10c  { v } of a `&[i32]` binding   both: C error "indirection requires pointer operand ('__yo_slice_t' invalid)"
```

## 9. Not verified

- **Generation A is not written.** That it is three evaluator functions and no codegen is my reading of the six
  `deref_target_type` callers and the two sites keyed on the name `Deref`. I estimate two to three lane-days; that is
  unmeasured. If decision 4's rewrite cannot reuse `index_trait.yo`'s read/write selection, the estimate is wrong.
- **No binary carries an owner's `.*`.** Decisions 7 and 13 are measured on hand-written projections and on a
  prelude-defined owner under today's rules, not on the feature.
- **The seed is v0.2.77, not v0.2.78.** `check ./std`, `check ./src`, stage 1, stage 2 and the fixpoint with the
  patched prelude did not run. The prelude was evaluated in every probe; the rest of std was not checked against it.
- **`String`'s impl was not probed.** No binary has an unsized `str`. That `Deref(Target : str)` is a
  `from_raw_parts`-style projection over `_bytes` is inferred from VERDICTS-62's `as_str`.
- **The cells' `deref` at an unsized payload** (`Rc(Dyn(T))`, `Box([T])`) was not instantiated; p4 used sized ones.
- **dt6 predates the tip by nine hours**; it read the tip's std in every probe, so I treated it as develop.
- Whether a `d49-str` or flip lane already knows §5's first bug. I searched `issues/` for its C error text only.
