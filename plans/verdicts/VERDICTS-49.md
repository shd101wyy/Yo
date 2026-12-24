# VERDICTS-49 — the blanket `&T` impls (G2 piece 3) move to v0.2.78: the v0.2.76 seed cannot evaluate them; `==` on two `&T` is the `&T` impl by operand type; the generic mis-lowering is R3; `&&T` receiver slots are accepted; `lhs.*` is the correct spelling and its E0914 is a bug

**Binding, 2026-11-10.** Read against origin/develop `a4c34e1a1` (G2 into-iter, #1876), `vbd/g2-blanket-ref` `d66db933d`,
`vbd/r3-binder-ref-results` `b98141422` (stacked on P8 `3e584761d`), `vbd-logs/g2/STATE.md` (tail), `vbd-logs/plane-b/STATE.md`,
`src/evaluator/calls/helper.yo` (`_marker_place_of` :817, `_check_reference_argument`, the forced self-lend sites :1187/:1828),
`src/evaluator/types/function.yo:2504-2517` (the receiver wall), `src/evaluator/exprs/identifer_and_operator.yo:525-560`,
`std/prelude.yo` (`Eq` :762, `Ord`, `Hash` :965), `tests/impl_ref.test.yo` (vii), `plans/handover/VBD_RELEASE_SCHEDULE.md`
(rows v0.2.77/v0.2.78, §5f decisions 30/31), `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §7 P3 and its log,
`plans/VALUES_BY_DEFAULT.md` decision 49 (L5011, L10234), VERDICTS-23 R1–R3, VERDICTS-25 Q1/Q2, VERDICTS-41, VERDICTS-45.
Nothing in the repository was edited or built. Probes are in `/tmp/fable49/p/`.

## Measured

Binaries: **I7** = `vbd-logs/g2/bin/yo-intoiter-7`; **R3** = the plane-b lane's own build of `b98141422`
(`Yo-wt/plane-r3b/yo-out/…/yo`); **seed** = installed v0.2.76. "WIP std" = the lane's std with `d66db933d`'s prelude patch.

- **Seed + WIP std: every program fails in the prelude**, at `Eq`'s own signature (`prelude.yo:765`): "This parameter is a
  reference to a reference (its pointee is `&T`) … it arrives with references as binding types". `Eq(&T)` instantiates
  `rhs : &Rhs` at `Rhs := &T`, a `&&T` slot, and P3 (#1841) merged on 2026-11-09, after the v0.2.76 tag (2026-11-08). **The WIP
  cannot build stage 1 on the published seed.** The lane only ever checked it with a tree binary.
- I7, develop std: `ra == rb` and `ra == b` (`ra, rb : &i32`) are E0926 at `ra`. `same(ra, rb)` with `where(T <: Eq(T))` is a
  clean E0602. `id(ra)` (`id :: fn(generic(T), v : T) -> T`) passes `check` and **fails in C** (`return __yo_v_v;` of an
  `int32_t*` from a function declared `int32_t const **`), with no blanket impl anywhere.
- I7, WIP std: `same(ra, rb)` compiles and **dies rc=139**; the instance is emitted as `(int32_t a, int32_t b)`.
- R3, its std + the WIP prelude patch: `id(ra)` runs. `same(ra, rb)` prints `ne` for 1 vs 2 and `eq` for two places holding 1
  (referents, not addresses). `same(i32(3), i32(3))` beside it is a separate instance (`…_i32_…` vs `…__i32_…`).
- R3: a user blanket with `show : fn(self : &Self)` on `impl(&T, …)` is "A receiver slot that is a reference to a reference … is
  not accepted yet"; the same slot type under the label `lhs` is accepted. `T.eq2(lhs.*, rhs.*)` with `lhs : &&T` is E0914, and
  its advice is "lend `lhs.*` with `&lhs.*`", which is a `&&T` for a `&T` slot.
- Not measured: gaps 1, 3 and 4 after their fixes (nothing was built); a reference-field or `rr.*` operand of `==`; `${r}`.

## Verdict

1. **Placement is forced, not chosen: piece 3 is v0.2.78, Generation B on the v0.2.77 seed.** No blanket impl can be in std
   while the seed is v0.2.76 (measured). It leaves v0.2.77 and leaves S1's path today: S1 does not wait for it.
2. **Gap 1: `ra == rb` on two `&T` is the `&T` impl, selected by the operands' type. It is not an auto-deref.** Missing
   feature, not a bug: E0926 at an operand was the right guard while no reference impl existed.
3. **Gap 2 is R3. Confirmed.** It reproduces without any blanket impl and is fixed on the R3 branch (both measured).
4. **Gap 3: `&&T` receiver slots are accepted.** The impls are not written another way. The wall is at the wrong site.
5. **Gap 4: `T.(==)(lhs.*, rhs.*)` is correct and the E0914 is a bug (S3).** `&lhs.*.*` stays legal as well.
6. **The blanket impls must not reach develop before R3 does:** without them `same` at `T := &U` is a clean E0602, with them
   it is a segfault.

## The four gaps

### 1. An operator's operands (missing feature)

**Rule.** An infix operator autorefs its operands into the pair's `lhs : &X` / `rhs : &Rhs` slots, as it already does for an
owned place, and `X` is the operand's own type. With `ra : &T` that is `X := &T`, so `==` selects `Eq(&T)` for `&T`, the
blanket, whose body compares the referents. This is VERDICTS-25 Q2 §1's last bullet, confirmed, with its R1 citation made
exact: the operand never fills the `&X` slot as the reference itself (which would bind `X := T`). Filling the slot is what a
method receiver does at R-PROBE step 0; an operator does no probing. Rust has the same split: `a == b` is
`PartialEq::eq(&a, &b)` and resolves to `impl PartialEq<&B> for &A`.

**Why, ranked.**
1. *Substitution.* In `same`'s body `a == b` at `T := &U` must select `Eq(&U)`; the bound says so. The same two operands
   written directly must select the same impl. "The reference fills the slot" would give `Eq(U)` directly and `Eq(&U)`
   generically.
2. *Mixed shapes stay errors.* `ra == b` with `b : T` has no impl (`Eq(T)` for `&T` does not exist; Rust rejects it too).
   Under the fill reading it would type-check, a coercion nobody declared.
3. *Arithmetic follows for free.* No `Add` over `&T` exists, so `ra + 1` selects nothing (VERDICTS-1 Q8 A).

**Change.** At an infix-operator call, an operand that is a reference binding's read takes part in trait selection with its
reference type. If an impl is selected, the operand lends the binding's own storage: P3's self place, forced as
`note_self_lend_forced` already forces it for a `&&T` slot (`helper.yo:1187`, `:1828`), and E0926 is not raised. If none is
selected, **today's E0926 kind 0 at that operand stays, text unchanged**; it already names the repair (`ra.*`). That amends
VERDICTS-25's "E0610 for `Add` on `&i32` with a `.*` hint": one code for one repair, and no test churn. A projection call
operand (`xs.index(i) == y`) is unchanged: it is a place read of `T` (decision 24, VERDICTS-41). A reference-typed field read
or `rr.*` as an operand needs storage for the autoref: a hidden statement local (O-5's R-TEMP) in the same PR if that is a
reuse; otherwise it keeps today's behaviour and gets an `issues/` doc.

### 2. A generic at `T := &U` (R3, bug, already owned)

The by-value slot `a : T` at `T := &U` is lowered as the pointee, and the result slot as a pointer to the reference. That is
VERDICTS-23's binding/slot question at a specialization, which R3 (`ValueSlot`) answers; piece 3 only makes it reachable
through a bound. Owner: plane-b, unchanged. One addition to R3's tests: a user blanket in impl_ref (vii)'s shape with a
`same`-style generic at `T := &i32` and at `T := i32` in one program, run, asserting referent comparison and two instances.

### 3. `self : &Self` at `Self = &T` (missing feature, P3's recorded leftover)

A trait fixes its method's receiver mode (`Hash.hash`, `ToString.to_string` take `self : &Self`), so an impl over `&T` has the
slot `&&T` by construction. The alternatives are a by-value twin trait or a compiler-known impl; both are scaffolding, both
rejected. The wall guards a CALL shape (R-PROBE step 1, the autoref of a reference receiver, "mis-passed in C") by rejecting
a DECLARATION, keyed on the label `self`; `Eq`'s `lhs : &Self` at the same type passes it (measured).

**Change.** Delete the declaration wall (`types/function.yo:2504-2517`). At calls:
- the argument is already a `&&T` (a qualified `T.hash(k, h)`, a generic body's `k.hash(h)` with `k : &K` at `K := &U`,
  `rr.m()` at step 0): P3's parameter path, nothing new;
- step 1 on a reference **binding**: lend the binding's own storage, the same forced self place as gap 1;
- step 1 on a reference **temporary**: a hidden statement local (O-5), or, if that is not a reuse, an error at that call
  ("bind the reference to a local first") with an `issues/` doc. Never the mis-passed C.

> **Amended 2026-12-22 (VERDICTS-127).** The second and third bullets are replaced. Step 1 or 2 on a reference **place** (a binding, a field at any depth, a tuple element, a subscript element, a `.*` place; bare, or written `(&e)` / `(&mut e)`): lend the place's own storage, as the argument `&e` does; a `&mut` slot needs a mutable place, as at any type. Step 1 or 2 on a reference **value** (a call's result, a constructor, an arm join): a hidden statement local (R-TEMP), as a value receiver of any type is lent. Never the mis-passed C, and never an error the same receiver would not get at a value type. The origin of either lend is VERDICTS-127 rule O.

std's four impls never reach step 1: their bound `T <: Tr` guarantees `impl(T, Tr)` matches a `&T` receiver at step 0. Only a
user `impl(&C, Tr(m : &Self))` with no `impl(C, Tr)` does; VERDICTS-25 Q2 §4 test (iii) becomes writable and is added.

### 4. `lhs.*` at a `&T` slot (bug, S3)

`lhs : &&T`, so `lhs.*` is a place of type `&T`. Read where a `&T` slot expects it, it is the reference (R1 is stated by
type, not syntax: VERDICTS-45), exactly as `h.r` with `r : &T` already passes bare (`reference_field_read_type` → `.Borrow`).
`_marker_place_of` classes it by its syntax (a `.` step on a place → `.Place`), raises E0914 and advises `&lhs.*`, which is
E0601. **Fix:** before the syntactic arms, an argument whose `ExprInfo.ty` is a `&T` reference is `.Borrow`; the
reference-field arm folds into that test. `&lhs.*.*` (relend the referent) stays legal forever, as `&x.*` does. A `&mut T`
below a `&` is not `Copy`: its bare read is the existing E0901, and `&lhs.*.*` is the spelling there. Gate: a run-time canary
that the callee receives the loaded pointer (`*lhs`), not `lhs`; issue doc; tests in `tests/origins/reference_read_rule.test.yo`.

## Routing

| Item | Kind | Owner | PR |
| --- | --- | --- | --- |
| Gap 2 (R3) | compiler, Gen A | plane-b, as planned (after P8) | `vbd/r3-binder-ref-results`, plus the test above |
| Gap 3, then gap 1 | compiler, Gen A | plane-b, directly after R3 | one PR, **P3b** "references at `&&T` slots": both are the forced self-lend of a reference; gap 3 first, it is the seed gate |
| Gap 4 | compiler, Gen A | **g2 lane, now** | its own small PR (issue, fix, tests); independent of R3 |
| Piece 3 | std, Gen B | g2 lane | `vbd/g2-blanket-ref`, a draft restacked behind R3 + P3b, gated on a tree binary, merged after the `SEED_VERSION` bump to v0.2.77 |

The g2 lane does **none** of the four inside piece 3: all four are compiler changes, piece 3 is std, and a Generation B PR
cannot carry its own Generation A. `d66db933d` is kept as the draft's base and is not merged.

**Piece 3's content when it lands.** The four impls over a sized `T`; `Eq`/`Ord` bodies `T.(==)(lhs.*, rhs.*)` if the
v0.2.77 seed carries gap 4, else `&lhs.*.*` (never rewritten afterwards); `Hash`/`ToString` bodies `T.hash(self.*, hasher)`,
`T.to_string(self.*)`. The coherence precheck of VERDICTS-25 Q2 §3 (no bare-variable blanket of the four). Tests: `ra == rb`,
`ra < rb`; `ra == b` and `ra + i32(1)` are E0926; `same`/`max` at `&T`; `HashMap(&String, i32)` insert and get (`Eq` + `Hash`
together); a sort of `ArrayList(&T)`; a generic `show(v : T)` at `&T`; `${r}` pinned whatever it is today; a move-only
referent (`&String`) throughout, which proves no copy; a user `impl(&C, Eq(&C))` is E0612. Docs in both languages.

## Placement

- **v0.2.77 does not need piece 3.** S1 is the compiler half of `?Sized` (seed-safe Generation A), L1 is codegen, the
  retirement and brace-group Generation A are unrelated. None instantiates `Eq`/`Ord`/`Hash`/`ToString` at a reference type:
  the seed-compiled tree could not have (E0602 before, E0926 at operands). "S1 behind G2" was an ordering against G2's sweeps
  of std and the desugar, which #1876 carried (a G2 holder PR still open is not piece 3 and is untouched by this verdict).
  **S1 does not wait for piece 3; the Nov 15–17 cut loses nothing.**
- **v0.2.78 is where the first consumer is.** S2's "four `?Sized` blanket `&T` impls" (decision 49, L10234) is the relaxation
  of these impls' binder to `T : ?Sized` plus `&str`/`&[T]`/`&Dyn` tests. Piece 3 lands **before S2's prelude rewrite and
  after the two regenerated sweeps** (deref Generation B, brace groups Generation B), so it is never open across a sweep. S2
  then changes one binder per impl. G3 (`BorrowedWalk` deletion) does not touch it.
- **What the v0.2.77 seed must carry for that** (riders, never cut gates): P3, already on develop; **gap 3's declaration
  acceptance**, the one new seed need, since the seed must evaluate `Hash`/`ToString` over `&T` in the prelude at stage 1; gap 4
  only decides the spelling. R3 and gap 1 are tree-compiler needs: they may merge in v0.2.77 or early v0.2.78, and piece 3
  stacks behind them either way.
- **If gap 3 misses the v0.2.77 cut:** `Eq`/`Ord` land in v0.2.78 as above, `Hash`/`ToString` in v0.2.79, and S2 relaxes the
  two that exist. No release is added and S2/S3/G3 do not move; the cost is `HashMap(&K, V)` one release later.

## Record keeping

- `plans/handover/VBD_RELEASE_SCHEDULE.md`: v0.2.77 row, drop "then the blanket `&T` impls" and "S1 … lands behind G2" becomes
  "behind G2's into-iter PR (#1876, landed)"; v0.2.78 row, add "G2 piece 3 (the blanket `&T` impls over a sized `T`), after
  brace groups Generation B and before S2"; §5f decision 31, one dated line with the seed reason (P3 postdates v0.2.76).
- VERDICTS-25: Q1's G2 table item (c) is v0.2.78; Q2 §1's "E0610 … gains the `.*` hint" is replaced by "E0926 stays".
- `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §7: a **P3b** row (receiver slots `&&C`, operator operands, the step-1
  autoref rule above) beside P3's "Not in P3" log line; R3's row gains the bound-reached form. `REFERENCES_AND_ORIGINS.md` §8
  N3 row: piece 3's release.
- `vbd-logs/g2/STATE.md`: piece 3 is not "blocked", it is scheduled; the WIP's seed failure is recorded with the probe above.
- Issues: gap 4 as a bug (S3) by the g2 lane. Gaps 1 and 3 are recorded features (P3b), not `issues/` bugs. Gap 2 needs no
  new doc: R3's existing issues cover it; add this reproducer's instance signature to the open one.
