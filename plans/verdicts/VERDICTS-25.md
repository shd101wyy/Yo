# VERDICTS-25 — N3's std halves across v0.2.76/v0.2.77, `impl(&T, …)` resolution, the borrowed `for` through `impl(&C, IntoIterator)`, P2 = N1f-2, and the rb5 wording

**Binding, 2026-11-05.** Read against develop `6ca498191` (the tree v0.2.75 is cut from: N1e-1 #1752, N1e-2a #1762, N1f-1 `FnMut` #1759, N3-0 #1758, N2g-0 #1771/#1773, V5 cells Gen B #1756, B2b #1757, W6b #1763; `src/version.yo` still says 0.2.74, no v0.2.75 tag yet), `vbd/d43-n3-future` `b8b513edb` (`v0273/pr/d43-n3-future.md`, ready), `rb5` `f183c8ec2` (`src/evaluator/utils.yo:1251-1266` `_throw_reference_deref_copy`, `:6476-6520` `reject_reference_without_deref`), `src/expr.yo:2438-2604` (`_desugar_for_call`), `src/evaluator/calls/function.yo:2646` (E0616), `:7939-7943` (E0610's walk notes), `:4356` (`_call_lends`), `std/prelude.yo:760-772` (`Eq(Rhs)`), `:10744-10805` (`IntoIterator`, `BorrowedWalk`, `BorrowedWalkMut`), `plans/VALUES_BY_DEFAULT.md` decision 43 (Access bullet, L4065-4084) and 37 (L3039-3066), `REFERENCES_AND_ORIGINS.md` O1/O2/O3/O9, `plans/reference/TRAIT_COHERENCE.md` rules 1-4, `plans/handover/VBD_RELEASE_SCHEDULE.md` §5f decisions 27-29, `vbd-logs/d43-n3/PLAN.md` §0/§1.2/§2/§5, `vbd-logs/d43-n1f/PLAN.md` §0/§2, `vbd-logs/d43-lane76/STATE.md` (P0 done; P1 in flight; the three next-piece probes), VERDICTS-13 §6b/§8/§11/§14, VERDICTS-14, VERDICTS-18, VERDICTS-22, VERDICTS-23, VERDICTS-24. Maintainer preference, binding: the semantically exact model over a coercion or patch rule; breadth and a slip are acceptable; no compatibility scaffolding.

Counts used below (measured on `6ca498191`): borrowed `for` loops — src 133 `for(&` of which 26 `for(&mut`, std 34, tests 149; `BorrowedWalk` is spelled in 22 files (7 std collections + the prelude, 3 test files, 11 cli-case fixtures/goldens); `.iter()` call sites in src: 2; the 11 hand-written `walk_*` loops in codegen (`functions/constructors.yo`, `functions/declarations.yo`, `types/generation.yo`).

---

## Q1 — Placement of N3's std halves: v0.2.76 carries the compiler halves and the `FnMut` slots; v0.2.77 carries the holders, `impl(&C, IntoIterator)` with the desugar retarget, and the blanket impls; `BorrowedWalk` dies in the first post-campaign release. No early cut, no mid-cycle seed.

### 1. What the v0.2.75 seed carries, exactly

The question's premise is half right. The v0.2.75 seed **lacks** N1e-2b (reference-typed bindings; a `&T`-typed expression of any form — a reference field, a projection result, a reference binding — as a reference VALUE in a payload, field or holder slot: the lane76 probe (2), `.Some(self.xs.index(j))` E0601 `i32` vs `&i32`), N1f-2 (`impl(&T, …)`: probe (1), `r.name()` silently dispatching to the `Bag` impl), N2c, P1 and the Future PR. It **carries** N1f-1: `FnMut(...)` as a head in every position, `&mut f` calls, `Dyn(FnMut)`, the Q10 exemption behind one predicate (#1759, merged 2026-11-04). So the ~35 `FnMut` slot rewrites are NOT seed-blocked; only the holders and the reference impls are.

N3's std work therefore splits into two groups by what the seed must compile at stage 1:

| Group | Pieces | Seed need | Release |
| --- | --- | --- | --- |
| **G1** | the ~35 `Impl(FnMut(...))` slot rewrites (`sort_by`/`sort_by_key`/`sort_unstable_by`/`retain`/`binary_search_by`, `HashMap.retain`/`update_with`/`and_modify`, the `Iterator` adapters and their `Iter*` structs, stream adapters, the `with_lock` bodies, regex `replace_with`, bench) + the Q10 predicate deleted in the SAME PR (DESIGN §1: "the rejection and std's slot rewrites ship as ONE N3 PR") | N1f-1: in v0.2.75 | **v0.2.76** |
| **G2** | `iter` (`Cursor(T, p)`, `next -> Option(&(T, p))`), `slice` (`View(T, p)`), `entry` (`HashMapEntry(K, V, p)` over `&mut(HashMap(K, V), p)`, `or_insert -> &mut(V, p)`), the `RefCell` guards (`get`/`get_mut` as `Drop` holders, VERDICTS-13 §8), `Rc.get_mut -> Option(&mut T)`, the JsonValue borrowed accessors (B8-Q5); `impl(&C, IntoIterator)` / `impl(&mut C, IntoIterator)` for the 7 collections + the parse-time desugar retarget + the 9 user `BorrowedWalk` impls in `tests/` and the 8 cli fixtures rewritten; the blanket `Eq`/`Ord`/`Hash`/`ToString` over `&T` (Q8 A); the 11 codegen `walk_*` loops rewritten | N1e-2b + N1f-2 (+ N3-0, in v0.2.75) in the seed | **v0.2.77** |
| **G3** | delete `BorrowedWalk`/`BorrowedWalkMut`, their 12 std impls, `__borrow_guard`, `__yo_borrow_check` and its readers (runtime.yo, `_expr.yo`, `vc.yo` `_for_read_walk_loop`, `codegen/exprs/generation.yo:937`), `g_for_desugar_sites`' 7 readers, the old prelude `for` macro remnant, E0610's walk notes | a seed whose PARSE-TIME desugar no longer emits `walk_*` for src's 133 loops: v0.2.77 | **v0.2.78** (the first post-campaign release; schedule §7) |

**Why G2 cannot be v0.2.76.** Stage 1 is the seed compiling the tree's std. The tree std cannot spell `impl(&ArrayList(T), IntoIterator(…))` under v0.2.75 (`values/impl.yo` rejects a `&` receiver as "a borrow mode, not a type"), nor a cursor whose `next` puts a projection result into `Option(&(T, p))`. And the desugar retarget cannot be a v0.2.76 Gen A piece on its own: a retargeted tree desugar needs `impl(&C, IntoIterator)` in the tree std it compiles at stage 2, which the v0.2.75 seed cannot type-check at stage 1. A conditional desugar ("call `into_iter` on `&c` if the impl exists, else `walk_*`") is a coercion-class patch and is rejected: two protocols under one keyword in one release.

**Why G3 cannot be v0.2.77.** VERDICTS-14 Q2 placed the `BorrowedWalk` deletion in v0.2.77 on the assumption that the retarget shipped in v0.2.76's seed. That assumption fell with N1f-2 missing v0.2.75 (VERDICTS-14 Q1 named N1f a hard v0.2.75 gate; only its `FnMut` half made it). Three seed steps are forced by construction — a seed accepting `impl(&C, …)` (v0.2.76) → the tree spells the impls and retargets the desugar while std KEEPS the `BorrowedWalk` impls for that seed's parse-time `walk_*` (v0.2.77) → a seed whose desugar calls `into_iter` lets std delete the protocol (v0.2.78). **VERDICTS-14 Q2 is amended:** G3 is the first post-campaign release, recorded in schedule §7 beside the other out-of-campaign items; it carries no `--migrate` mode and no README gate, so the count stays 10. `BorrowedWalk` stays undocumented and E0610's note is rewritten in v0.2.77 to name `impl(&C, IntoIterator)` (unchanged from VERDICTS-14).

### 2. The schedule

**v0.2.76 (FORCED #3, last migrations; cut bound to part B per §5f decision 29), in this order:**

1. V5 part B (the must-have), then the `--migrate deref` adoption over std/src with `is_deref_rule_exempt` deleted, REGENERATED on the tip after part B (lane76's "no sweep beside part B" stands; VERDICTS-14's condition (iii) still requires it before v0.2.77 retires the mode).
2. The N3 Future PR (`vbd/d43-n3-future`, ready): first after the cut; independent of everything below.
3. **N1e-2b — HARD** (VERDICTS-23 R1 + R2; R2 first on its own PR). What v0.2.77's G2 needs from it, stated as the acceptance test: in a file outside the exempt trees, `next :: (fn(generic(T : Type, p : Origin), self : &mut Cursor(T, p)) -> Option(&(T, p)))(.Some(self.xs.index(self.i)))` type-checks, and so does `.Some(self.r)` for a reference field and `.Some(r)` for a reference binding — a `&T`-typed expression is a reference value wherever a `Reference` is expected (slot, payload, field, holder constructor). Plus a `Drop` impl on a struct holding `&(T, p)` (the guard shape), dropped at statement end as a temporary and at scope end when bound, on unwind too — the N3 PLAN's untested gap, closed by a test in `tests/origins/`.
4. **N1f-2 = P2 — HARD** (Q2/Q4 below), after N1e-2b.
5. **G1**, the `FnMut` slots PR (std, Gen B on the v0.2.75 seed) — independent; rebase over part B (both touch the collection files).
6. P1 (element places `&xs(i)`), N2c (VERDICTS-23 §5/§6): soft; a slip costs nothing in v0.2.77.

**v0.2.77 (retirement; parser drops `ref`/`atomic`; Gen B on the v0.2.76 seed):** G2's PRs, each `ref`-free (part B went first): (a) holders — `iter`/`slice`/`entry`/guards/`Rc.get_mut`/JsonValue accessors, one PR per family, the 2 `.iter()` src sites and the 11 codegen `walk_*` loops rewritten onto cursors; (b) **`impl(&C, IntoIterator)` ×7 + `impl(&mut C, IntoIterator)` ×5 + the desugar retarget + the test/fixture impl rewrites, ONE PR** (the retarget without the impls breaks every borrowed loop; the impls without the retarget are dead); (c) the blanket `&T` impls. Then the parser PR, then the retirement PR last (it deletes every `--migrate` mode after its last in-tree use). (a), (b), (c) are written and gated NOW on a tree binary built from the v0.2.76 branch stack, as drafts (the standing "stack drafts, never idle" rule), and merge after the v0.2.76 seed bump.

**v0.2.78:** G3.

### 3. Rejected

- **"Cut v0.2.76 early as a Gen A seed, then the std half."** v0.2.76's cut is bound to part B (decision 29: not cut without it). A Gen-A-only cut before part B adds a release (count 11) and gains nothing: G2 would land in the release after that cut either way, which is v0.2.77 under the plan above. A cut WITH part B is just v0.2.76 on its planned date.
- **A mid-cycle patch release.** Nothing forces one. The only thing a mid-cycle seed could buy is G2 merging before v0.2.76 ships, and G2's gating already runs on a tree binary; only its merge waits. Patch releases stay available for a seed-gated FIX found while migrating (schedule §3's standing +1), not for this.
- **G2 on raw pointers in v0.2.76** (the `*C` interim): rejected again, B8-Q6's reason (VERDICTS-14 Q1).
- **G1 held back to v0.2.77 "to keep N3 together."** The slots need nothing G2 needs; holding them would ship one more release of the honest-`Fn`-through-a-`&mut`-pointer phase for no reason.

### 4. If a v0.2.76 hard gate slips

N1e-2b or N1f-2 missing v0.2.76 moves the dependent G2 items to v0.2.78 as post-campaign feature work (VERDICTS-14's rule: a std half whose gate misses does not hold the retirement). The count stays 10; the cost is that the retirement release ships without borrowing iterators. That is the risk to defend: N1e-2b and N1f-2 start now, on stacked branches, ahead of P1/N2c.

---

## Q2 — `impl(&T, Trait)` method resolution: candidates are RECEIVER-SLOT TYPES, probed by value, then autoref, then one deref at a time; an owned receiver auto-borrows uniformly; nothing auto-moves

### 1. The rule (R-PROBE)

For a call `e.m(args)` with `e : R` (R the expression's type; after N1e-2b a reference binding has `R = &C` or `&mut C`), the probe lists candidate self types in this order and stops at the FIRST step that has at least one applicable method:

- step 0: `R` (by value);
- step 1: `&R`, then `&mut R` (autoref; `&mut R` only if `e` is a mutable place — else E0917 as today, or E0908 through a shared borrow);
- step 2: one deref `R → R'` (`&C`/`&mut C` → `C`; `Box(C)` → `C`; a cell handle view → its payload under decision 46's read-only rule), then `R'`, `&R'`, `&mut R'`; repeat until no deref remains.

A method `m` is applicable at a candidate self type S iff its declared receiver slot, with `Self` substituted by the impl's receiver type, equals S: `self : Self` on `impl(X, …)` has slot type `X`; `self : &Self` has `&X`; `self : &mut Self` has `&mut X`. Origins are erased from the comparison (O1); the mode is not. At one step, inherent methods come before trait methods; two or more trait methods applicable at the same step is E0616 (§3). A later step is never consulted once an earlier one applies.

**Consequences, spelled out.**

- `r : &C`, `r.m()`:
  - `impl(&C, Tr(m : fn(self : Self)))` has slot `&C` → step 0. `impl(C, Tr'(m : fn(self : &Self)))` also has slot `&C` → step 0. If both exist in different traits (or one is inherent and the other a trait method), step 0 holds two trait candidates → E0616, or inherent wins. They cannot both be the SAME trait: a trait fixes its method's receiver mode (`IntoIterator.into_iter : fn(self : Self)`, `Eq.(==) : fn(lhs : &Self, …)`), so for one trait exactly one of `impl(C, Tr)`/`impl(&C, Tr)` is applicable at step 0 — Rust's rule, where `Self` is inferred from the method's declared self type against the candidate.
  - `impl(&C, Tr(m : fn(self : &Self)))` has slot `&&C` → step 1 (autoref of `r`). `impl(C, Tr(m : fn(self : Self)))` has slot `C` → step 2 by value: for a `Copy` C a copy of the referent, for a move-only C E0901 with B6's caller-attributed text ("cannot move out of what `r` refers to"), never a silent move — Rust's E0507.
  - `impl(C, Tr(m : fn(self : &mut Self)))` has slot `&mut C` → step 2 `&mut C'`: requires a writable place; `r.*` through `&` is not → E0908.
- `c : C` owned, `c.m()` where only `impl(&C, Tr(m : fn(self : Self)))` provides `m`: step 0 `C` has nothing; step 1 `&C` matches → **auto-borrow, `(&c).m()` is implied.** This is the same step that already serves `impl(C, Tr(m : fn(self : &Self)))` (decision 43's Access bullet: "a method whose receiver is `&Self`/`&mut Self` auto-borrows an owned receiver"). The two impl spellings have the SAME receiver slot type, and the call site cannot tell them apart; requiring `(&c).m()` for one and not the other would leak the impl's spelling into every caller for no semantic content. So: autoref is uniform; `(&c).m()` stays legal as the explicit form.
- `c : C` owned and move-only, with BOTH `impl(C, Tr(m : fn(self : Self)))` and `impl(&C, Tr2(m : fn(self : Self)))`: step 0 applies (`C`), `c` is CONSUMED, step 1 is never reached. The borrowing one is reached only by `(&c).m()` — exactly `xs.into_iter()` (consume) versus `(&xs).into_iter()` (borrow), which is what the `for` desugar emits (Q3). Resolution never auto-moves and never prefers a borrow over a declared by-value self: the by-value step comes first because the exact type comes first.
- `r : &mut C`, `r.m()` with `impl(C, Tr(m : fn(self : &Self)))`: step 0 `&mut C` no; step 1 `&&mut C`, `&mut &mut C` no; step 2 `C` no (slot is `&C`), `&C` yes → a shared reborrow of `r` for the call. Rust's rule.
- `rr : &&C` (a `&r` or a generic `T := &C` instantiation): step 0 `&&C` → `impl(&C, Tr(m : fn(self : &Self)))`; step 2 → `&C` → `impl(&C, Tr(m : fn(self : Self)))` / `impl(C, …(&Self))`; step 4 → `C`.
- The blanket `impl(generic(T), where(T <: Eq(T)), &T, Eq(&T))` is reached by TRAIT SELECTION on an operand type, not by probing: `a == b` with `a, b : &T` instantiates the prelude pair's `lhs : &X` slot at `X := &T` (VERDICTS-23 R1: a bare reference at a binder slot IS the reference) and selects `Eq(&T)` for `&T`. Its body is the type-qualified call `T.(==)(lhs.*, rhs.*)` (`lhs : &&T`, `lhs.*` a `&T` into the `&T` slot) — never `lhs.*.(==)(…)`, whose probe would re-select the `&T` impl and recurse. Q8 A's "comparisons dispatch, arithmetic does not" follows: no `Add` over `&T` exists, so `n + 1` with `n : &i32` is E0610 for `Add` on `&i32`, and that message gains the `.*` hint (`n.* + 1`) — the only diagnostic consequence of R1 at the operator pair.

### 2. Rejected

- **"`impl(&T, M)` wins over `impl(T, M)` for a `&T` receiver" as a rule about IMPL receivers** (decision 43's Access bullet, L4080). It is true only when the trait's method takes `self : Self` (the `IntoIterator` case it was written for). For a `self : &Self` method, `impl(C, M)` is the step-0 match for `r : &C` and `impl(&C, M)` is reached at step 1 — Rust's behaviour, and the one that keeps `r.len()` on `r : &ArrayList(T)` resolving to the collection's own method rather than a hypothetical `impl(&ArrayList(T), …)` copy of it. **Decision 43's sentence is refined to R-PROBE** ("Resolution probes receiver slot types: the exact type, then `&`/`&mut` of it, then each deref; an impl whose method's slot is the exact type wins").
- **No autoref for `impl(&C, …)` methods, `(&c).m()` required.** A spelling distinction with no semantic content (above). It would also make every `impl(&C, Tr)` in std a caller-visible oddity.
- **Autoref before the by-value step** ("prefer borrowing when both apply"): auto-moves would then depend on which impls exist; the exact type first is the only order under which adding an impl never changes an existing call's meaning except by E0616.
- **A combined "nearest impl" score.** Not a Rust rule, not a slot rule; it needs a tie-break table nobody can predict.

### 3. Diagnostics

- **E0616 (ambiguous method), text extended** to name the step and the impls' receivers: `The call to "m" is ambiguous: impl(&C, A) (m : fn(self : Self)) and impl(C, B) (m : fn(self : &Self)) both take the receiver as &C, and nothing says which one is meant.` Help: `Name the trait: A.m(r, …) or B.m(r, …), or call it where a where(T <: Trait) bound selects one.` (The existing repair line, with the impl receivers added.)
- **E0901 at step 2 by value on a move-only referent** keeps B6's caller-attributed text; the help names `(&r.*).m()` only when a `&Self` method of that name exists — else "`m` takes `C` by value; call it on an owned `C`".
- **E0610 (no method)** when every candidate fails: list the slot types probed (`&C`, `&&C`, `&mut &C`, `C`, …) in one line after the existing note; no other change.
- **Coherence** (`TRAIT_COHERENCE.md` rules 1-4, extended by N1f-2): the key of a `Reference` receiver is `(&|&mut, pointee key)` with the origin erased, so `impl(&C, Tr)`, `impl(&mut C, Tr)` and `impl(C, Tr)` are three keys and `impl(&(C, p), Tr)` = `impl(&(C, q), Tr)` = `impl(&C, Tr)` (E0612 on the second). Rule 3's blanket overlap covers reference patterns: `impl(generic(T), &T, Tr)` overlaps `impl(&C, Tr)`; the bare-variable blanket `impl(generic(T), T, Tr)` overlaps `impl(&C, Tr)` too (it covers every type, `&C` included) — E0612 in either order. The std blanket impls over `&T` must therefore check that no bare-variable blanket of `Eq`/`Ord`/`Hash`/`ToString` exists (none found in the prelude on `6ca498191`; the `std/string` `ToString` impls are per type).

### 4. Tests (N1f-2's PR, `tests/impl_ref.test.yo`, non-exempt, tree binary)

(i) `impl(&Bag, IntoIterator)` + `impl(Bag, IntoIterator)`: `bag.into_iter()` consumes, `(&bag).into_iter()` borrows and `bag` is usable after; (ii) `impl(&C, A(m : self))` + `impl(C, B(m : &Self))`, `r.m()` → E0616 naming both; `A.m(r)` and `B.m(r)` each dispatch; (iii) `impl(&C, Tr(m : &Self))` alone: `r.m()` resolves at step 1 (`&&C`), `c.m()` on an owned `c` resolves at step 2 — same impl; (iv) owned move-only `c` with `impl(C, Tr(m : self))` and `impl(&C, Tr2(m : self))`: `c.m()` consumes, a later use is E0901; (v) `r : &C`, move-only C, `impl(C, Tr(m : self))` only → E0901 caller-attributed; (vi) `&&T` through a generic `id(&r)` reaching an `impl(&T, M)`; (vii) a user blanket `impl(generic(T), where(T <: Show), &T, Show(show : (fn(self : &Self) -> String)(T.show(self.*))))` — the std blanket shape proven before std spells it; (viii) `impl(&(C, p), Tr)` twice → E0612; a bare-variable blanket beside `impl(&C, Tr)` → E0612; (ix) `tests/internal/type_key`: `&T` ≠ `T`, `&T` ≠ `&mut T`, `&(T, x)` = `&(T, y)`.

---

## Q3 — The borrowed `for` desugars through `impl(&C, IntoIterator)` / `impl(&mut C, IntoIterator)`; the element is a reference binding; no built-in walk survives

### 1. The rule (R-FOR), effective with the v0.2.77 retarget PR

`for(&xs, x => body)`, `for(&mut xs, x => body)` and the map forms lower to the VALUE form with the collection expression replaced by the lend:

```yo ignore
// for(&xs, x => body)                     for(&mut xs, x => body)
__it := (&xs).into_iter();              // __it := (&mut xs).into_iter();
while(true, {
  match(__it.next(), .Some(x) => body, .None => break)
});
```

- `(&xs)` / `(&mut xs)` resolve by R-PROBE at step 0 to `impl(&C, IntoIterator)` / `impl(&mut C, IntoIterator)` (`into_iter : fn(self : Self)`, `Self = &C`). An rvalue collection keeps today's hidden `src := make()` local and lends that (`_fd_source_is_place`).
- `__it` is an origin-carrying holder (`Cursor(T, p)`, N2b): its `:=` binding freezes `xs` — shared under `&`, exclusive under `&mut` — for its live range, which is the whole loop (`freeze_origin_carrying_binding`). A write to `xs` in the body is E0911 at the write with the loop named; under `&mut` a read of `xs` is E0911 too. The statically frozen place replaces `__borrow_guard`'s run-time flag (§3).
- **The element binding.** `x` is the payload binding of `Option(&(T, p))` (#1771): a reference binding of type `&(T, p)` — `x.*` reads, `x.field`/`x.m()`/`x(i)` auto-deref, `f(x)` lends — and under `&mut xs` of type `&mut(T, p)` with `x.* = v` writing in place. Observable semantics are today's (`x.*`, `x.* = …`) with the type text changing from the pointee to the reference under N1e-2b. **Its origin `p`** is the lent place: `xs` for `for(&xs, …)`; the hidden local for an rvalue; for a collection reached through a reference binding `r : &(C, q)`, `q` (O3 substitution at `into_iter`). A `&mut T` element reached through a `&` walk is read-only (decision 43's reborrow rule).
- **The map forms.** `impl(&HashMap(K, V), IntoIterator(Item : (&(K, p), &(V, p))))` and `impl(&mut HashMap(K, V), IntoIterator(Item : (&(K, p), &mut(V, p))))`; `for(&map, (k, v) => …)` is the ordinary tuple pattern over that payload (`k : &K` read-only in both forms). The same for `OrderedMap`/`BTreeMap`; `HashSet`/`PriorityQueue` implement only the `&` form (a write would break the order).
- **A collection behind a reference binding.** `for(r, x => …)` with `r : &C` is the borrowed walk (step 0: `impl(&C, IntoIterator)`; Rust's `for x in v` with `v : &Vec<T>`), with `r : &mut C` the in-place walk (a reborrow for the holder's life); `for(&r.*, x => …)` is the explicit shared reborrow of a `&mut`. `for(&r, x => …)` with `r : &C` is ALSO accepted: the collection is a receiver position, `&r` is `&&C`, and R-PROBE reaches `impl(&C, …)` at step 2 by one deref — ordinary resolution, not a coercion. (§11's E0926 kind 2 on `&r` is about a SLOT position, where `&&T` mismatches `&T`; a receiver auto-derefs, as `(&r).len()` does today.) No migration is attached: the mode retires in v0.2.77, the same release the retarget lands in, and the spelling is legal.
- **Through an `Rc`:** `for(&h.*, x => …)` is O9's borrow through the handle deref, origin `h`, the handle frozen; `for(&mut h.*, …)` is E0919 (decision 46). The old "pin on an `Rc`-rooted container" (decision 39) is subsumed: there is no second handle to pin against.
- **The invariant split** (`_fd_invariant_split`), the hidden-name hygiene, E0911's token placement at the `for` keyword (`g_for_desugar_sites`, until G3) and the value form itself are unchanged.

### 2. Without an impl

`into_iter` on `&C` finds nothing → E0610 with the walk note rewritten (replacing `function.yo:7939-7940`):

- no reference impl at all: `` `for(&xs, …)` walks a value whose reference implements `IntoIterator`: `impl(&C, IntoIterator(…))`. `C` has only the value form `for(xs, …)`, which consumes it. `` — plus, while `BorrowedWalk` still exists (v0.2.77 only), `` `BorrowedWalk` no longer drives the loop; rewrite the impl as `impl(&C, IntoIterator(Item : &T, IntoIter : …, into_iter : …))`. ``
- `&mut` on a read-only collection: `` `for(&mut xs, …)` writes each element in place and needs `impl(&mut C, IntoIterator(…))`; `HashSet(T)` implements the read walk only (writing an element in place would break its order): write `for(&xs, x => …)`. ``
- `String`: the note keeps "walk a `String`'s characters with `for(s.chars(), c => …)`" — there is no `impl(&String, IntoIterator)` (Rust has none either).

### 3. Rejected

- **A built-in borrowed walk** (keeping `BorrowedWalk` or a compiler-known cursor beside `IntoIterator`): a second iteration protocol that only the `for` keyword can use, the exact thing N3 exists to retire (decision 43: "the borrowed `for` by `impl(&C, IntoIterator)`"; VERDICTS-14 Q2 B).
- **The element as a by-value copy of `T`** (Rust's old `for x in v.iter().cloned()`): a hidden copy per element, the class this campaign removes.
- **An auto-deref'd element** (`x` typed `T`, reading without `.*`): decision 43's Access bullet; one spelling for reads through references.
- **Keeping `__borrow_guard` as a belt-and-braces run-time flag.** Its one job was a mutating method reached through a SECOND handle of a `ref` collection, which the static rule cannot see. After decision 46 (an `Rc` payload is read-only; writes go through `RefCell`'s own marks) and part B (no `ref` declarations) that handle cannot exist; a flag that can never fire is scaffolding. The six `inout-for-*-panics` and `inout-self-method-under-borrow-panics` cli cases pin that flag over `ref` fixtures: part B rewrites the fixtures in v0.2.76, and the retarget PR converts each case to a `check` golden (E0911) where the shape survives as a value program and deletes it where it cannot be written.

### 4. Tests (the retarget PR; `tests/for_macro_borrow.test.yo`, `for_macro_borrow_user_collection.test.yo`, `for_read_walk.test.yo` rewritten in place)

Positive: `for(&xs, x => total = total + x.*)`; `for(&mut xs, x => x.* = x.* * 2)` observed after the loop; the map forms both modes; a user `impl(&Bag, IntoIterator)` driving `for(&bag, …)` and `for(&mut bag, …)`; `for(r, …)` with `r : &ArrayList(T)` and with `&mut`; `for(&r, …)` accepted; `for(&h.*, …)` through an `Rc`; a move-only `T` walked by reference with `x.name.len()` (proves no copy); `for(xs, …)` on an owned list still consumes; an element lent to `f(x)` with `f(v : &T)`. Negative: `xs.push(…)` inside `for(&xs, …)` → E0911; `xs.len()` inside `for(&mut xs, …)` → E0911; `for(&mut set, …)` on `HashSet` → E0610 with the read-only note; `for(&p, …)` on a type with no reference impl → E0610 with the impl note; a `&mut` element through a `&` walk written → E0908; `x` returned from the loop's enclosing fn → E0912. Emit gate: the C of the 149 test loops changes (cursor instead of re-derivation) — compare run output, not bytes; `--sanitize address` over the three files.

---

## Q4 — P2 IS N1f-2's compiler half, as one Gen A PR in v0.2.76; the std items listed under N1f PLAN §0.4 are G2 (v0.2.77), never part of P2

**Verdict.** `d43-n1f/PLAN.md` §2 "N1f-2" (receiver evaluation of `&T`/`&mut T`/`&(T, p)` with impl-level origin parameters only, O1; the coherence key arm; the `type_key` `Reference` arm; the probe order; `Self` inside a reference impl; the blanket `impl(generic(T), &T, Tr)` form) and the lane76 lane's "P2" are the same piece. §0 item 4 of that plan — `impl(&C, IntoIterator)` ×7 and the blanket `Eq`/`Ord`/`Hash`/`ToString` over `&T` — is std code (Gen B), cannot be in a Gen A PR, and is G2 in v0.2.77 (Q1). The plan's §0.4 wording ("the second half") conflated the two; it is amended.

**Shape of the PR (P2 = N1f-2, Gen A, empty emit-diff over `src/main.yo`, v0.2.76, HARD):**

1. `values/impl.yo` (~4987, ~5425): the impl receiver evaluates `&T`, `&mut T`, `&(T, p)`/`&mut(T, p)` with `p` declared in the impl's `generic(…)` (a concrete place is E0922: an impl may not name one, O1) to a `Reference` receiver; `Self` binds to it.
2. `_decl_identity_key_of` (`values/impl.yo:2184`): the `Reference` arm — mode in, origin out; rule 3's overlap extended to reference patterns (Q2 §3).
3. `types/type_key.yo`: the `Reference` arm (mutability in, origin out) with the three internal cases.
4. R-PROBE in receiver-method lookup (`calls/function.yo` ~247/~1157 "pointer auto-deref … chain"), the E0616 text, the E0610 probed-slots line.
5. `tests/impl_ref.test.yo` (Q2 §4) + the `type_key` cases; `yo context`/LSP hover print `impl(&C, …)` receivers as spelled.

**Order and owner.** After N1e-2b (R-PROBE needs reference-typed receivers to be observable on bindings; `(&c).m()` on an owned `c` is observable before it, so items 1-3 and the owned-receiver tests can be written first on a branch stacked on N1e-2b, and the binding cases added when it merges). Owner: the lane76 agent (n1f stopped at the v0.2.75 handover; its `vbd/d43-n1f-impl-ref` branch was never opened — start from develop, not from the stale N1f branch). What P2 must NOT contain: the desugar retarget (v0.2.77, Q1), any std impl, the `FnMut` slot rewrites (G1, a std PR).

---

## Q5 — rb5 wording: APPROVED with replacement text for the two long helps; message heads unchanged

### 1. E0926, kind 0, referent not implicitly copyable

Message (keep): `` `r` is a reference (`&String`): reading the value it refers to is spelled `r.*` ``

Help, with `Clone` (replaces the one-sentence form; `${kind}` is `_explicit_copy_kind`'s phrase):

```
write `r.*` where the value is only read in place (an operand such as `r.* == other`). Where it would be copied — a by-value parameter, a `:=` binding, a return — `String` ${kind}, so pass `r` itself to a `&String` parameter, read through it (`r.field`, `r.method()`), or copy it explicitly with `r.*.clone()`. `yo fix --migrate deref` inserts the `.*` at the reads and lists the copies.
```

Help, without `Clone`:

```
write `r.*` where the value is only read in place (an operand such as `r.* == other`). Where it would be copied — a by-value parameter, a `:=` binding, a return — `P` ${kind}, so pass `r` itself to a `&P` parameter or read through it (`r.field`, `r.method()`). `yo fix --migrate deref` inserts the `.*` at the reads and lists the copies.
```

The `Copy` referent's help (`` write `r.*`; `r.field`, `r.method()` and `r(i)` read through it, and `f(r)` passes it to a reference parameter (`yo fix --migrate deref` inserts the `.*`) ``) and kinds 1-3 are approved as written.

What changed and why: the repairs are ordered by cost (lend, read through, clone) with the lend first — it is the repair the README bug actually needed (`_is_bad_protocol(url : &String)`); "a `&String` parameter that `r` itself is passed to" becomes the imperative "pass `r` itself to a `&String` parameter"; the nested parentheses are gone; "in place" names what distinguishes a read from a copy. The `r.* == other` example stays correct after Q8's blanket impl: with `other : String` the comparison is on `String`; two references compare as `r == o` by dispatch, which E0926 never sees.

### 2. E0901 on a written `r.*` copy (`_throw_reference_deref_copy`)

Message (keep; the `use of moved value: cannot copy …` head is the whole E0901 family's, `_throw_explicit_copy_violation`, and is not rb5's to change): `` use of moved value: cannot copy `r.*`, whose type `String` ${kind}: `r` is a reference, and the value it refers to stays with its owner. ``

Help, with `Clone`:

```
pass `r` itself to a `&String` parameter or read through it where the value is used (`r.field`, `r.method()`), or copy it explicitly with `r.*.clone()`
```

Help, without `Clone`:

```
pass `r` itself to a `&P` parameter or read through it where the value is used (`r.field`, `r.method()`); `P` has no `Clone`
```

### 3. Consequences

- `tests/local_borrows.test.yo` pins the E0926 help; `tests/move_only.test.yo` (4) and `tests/fn_once.test.yo` (1) pin the E0901 phrase "the value it refers to stays with its owner" — unchanged by the rewrite above (the message is kept; only the help moves). The cli case `fix-migrate-deref-move-only` re-records once.
- The E0926 and E0901 registry entries (`yo explain`, en + zh-CN) carry the new help verbatim; `diagnostics_registry_examples` is in rb5's Tier 1 already.
- The family head "use of moved value" on a copy that moved nothing is a standing nit for the whole E0901 family, outside rb5: filed as a question in `issues/questions/` by the rb5 agent, not fixed there.

---

## Amendments to earlier verdicts and docs

- **VERDICTS-14 Q1/Q2:** N3's std halves are G1 (v0.2.76) and G2 (v0.2.77); `BorrowedWalk`'s deletion is v0.2.78, the first post-campaign release (schedule §7), because the retarget cannot precede v0.2.77.
- **VERDICTS-23 §6:** N1e-2b is v0.2.76 HARD (a seed gate for G2), not "v0.2.77 at no count cost"; N2c stays soft.
- **Decision 43, Access bullet (L4080):** the "`impl(&T, M)` wins" sentence is refined to R-PROBE (Q2 §2).
- **`vbd-logs/d43-n1f/PLAN.md` §0.4 and §2 N1f-2:** the std items move to G2; P2 = N1f-2's compiler half.
- **Schedule rows:** v0.2.76 gains "N1e-2b, N1f-2 hard; the Future PR; G1"; v0.2.77 gains "G2 before the parser PR"; §7 gains G3 with the three-seed-step reason.
- **`REFERENCES_AND_ORIGINS.md` §8 N3 row:** the G1/G2/G3 split and R-FOR; O1's identity paragraph gains the reference-receiver coherence key.


**Amended 2026-11-10 by VERDICTS-49:** Q1 G2 item (c), the blanket `&T` impls, is v0.2.78. Q2 §1: an operator with no impl at the operands' reference type keeps E0926 (text unchanged), replacing "E0610 with a `.*` hint".
