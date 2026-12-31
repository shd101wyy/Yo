# VERDICTS-122 — two questions: a ghost binding is never assigned, and `clone` takes one reference off (design advisor Fable, 2026-12-17)

Status: **adopted by the maintainer 2026-12-17; the registry rows are `VERDICTS-122.clone-takes-one-reference-off` and `VERDICTS-122.type-parameter-is-not-read-through` in `plans/DECISIONS.tsv`** (Q1's row, `SPEC_AND_PROOF.ghost-binding-never-assigned`, lands with its lane). Q2's v0.2.91 part (the rule, `tests/ref-of-ref.test.yo`, the cli-case, the doc sentence) is in; rule 5 and the `n3` alignment are v0.2.92. The advisor's ruling, as delivered: Slots: Q1 v0.2.91 (the lane `v0291/s2-verifier` already carries it); Q2's rule, its pinning tests and its doc sentence v0.2.91, its two code changes v0.2.92. Both are before the freeze (v0.2.94): each refuses or re-dispatches a program v0.3.0 would otherwise accept.

The two questions: what `ghost(mut(g) := e)` and `ghost(g = e)` are (the fixed-issue doc `2026-12-17-a-ghost-binding-declared-mut-is-immutable-and-its-assignment-is-e0917.md` on `origin/v0291/s2-verifier` (its `issues/fixed/` path is not on develop until that lane merges); WY4 of `plans/backlog/WHILEY_WHY3_ADOPTION_CANDIDATES.md` on `origin/v0291/studies`), and what `x.clone()` means when the static type of `x` is `&U` (`issues/fixed/2026-12-17-a-shared-reference-receivers-clone-reads-through-to-its-referents-clone.md` on `origin/v0290/sf-clone`).

Trees read: `origin/v0291/s2-verifier` at `de2e6d39a` (worktree `v91-s2-verifier`), `origin/v0290/sf-clone` at `596e4d2c8` (worktree `v90-sf-clone`), `origin/v0291/studies`. Probes: `v122-probes/` beside this file. Q1's ran on the lane's own binary (`v91-s2-verifier/yo-out/x86_64-unknown-linux-gnu/bin/yo`, built after `de2e6d39a`) with that tree's `std`; Q2's on `v90-sf-clone-logs/yo-596e4d2c8` with that tree's `std`. No compiler was built and nothing in `~/Workspace/Yo` was edited. **measured** = run today; **read** = from the source. DECISIONS rows are given with real tab characters between their six columns.

| # | Question | Ruling | Slot | Surface before the freeze |
| - | -------- | ------ | ---- | ------------------------- |
| 1 | a ghost binding written `mut` | E0929 for both `ghost(mut(g) := e)` and `ghost(g = e)`. Ghost assignment is not in 0.3.0 and is not scheduled; it is built only when its trigger fires, and it is then additive | v0.2.91 | refuses one accepted spelling (`ghost(mut(g) := e)`) |
| 2 | `x.clone()` with `x : &U` | (c), which is (b) without its "else": **`clone` takes one reference off.** It is `U`'s `clone` and has type `U`; a `U` that is not `Clone` is E0610, never the copy of the reference. In a generic body a receiver typed by a type parameter `F` is `F`'s own `clone` at every instantiation | rule, tests, doc v0.2.91; two code changes v0.2.92 | no spelling changes; one accepted shape becomes E0610, one rejected program compiles, one re-dispatches |

Q1 differs from the study on one point: WY4 says "adopt, build in 0.3.x"; this says "not scheduled, built on a trigger". Q2 picks neither (a) nor (b) as written; it keeps what the tree does at every call site in `src/`, `std/` and `tests/` today.

---

## 1. A ghost binding written `mut`

### Ruling

**A ghost binding names one value and is never assigned.** `ghost(mut(g) := e)` and `ghost(g = e)` are both E0929, as the lane's three commits make them (`9c3425754`, `0ae4631ce`, `de2e6d39a`). That is the rule of 0.3.0.

Ghost assignment (WY4's form: `ghost(mut(g) := e)`, then `ghost(g = e)`) is **not adopted and not scheduled**. `SPEC_AND_PROOF.md` §10 item 7 stays open with a sharper trigger: a proof in `std/` or `tests/spec/` whose loop needs a value that (1) is not a `logic` function of the loop's program variables and (2) an `exists` in the `invariant` leaves `unproven`. When it fires, the form is WY4's, in a 0.3.x release; it is additive because 0.3.0 refuses both spellings.

A loop's ghost value is written one of three ways today: an `invariant` over the loop's variables; a `logic` function of them (`produced(xs)` in a list `for` is the built-in one); a name bound in the iteration, `ghost(k := e)` inside the body.

### Reasons

- The lane's rule holds on its own binary (**measured**): `g1.yo` (`ghost(mut(steps) := u32(0))`) is E0929 at the binder, `g2.yo` (`ghost(steps = …)`) is E0929 at the statement, and neither mentions `mut(g)` as a fix.
- A ghost binding is a name for a term, not state (**read**: `src/verifier/vc.yo:7555-7583` inserts the right-hand side's term into `ctx.vars`). Assignment makes ghost names members of every loop's havoc set and of every branch join. The havoc set is a shape scan over the body (`_scan_assigned`, `vc.yo:5498`), and a ghost target it misses keeps its pre-loop value after the loop: a proof of something false, in trusted code. The study's "S" is the size of the diff, not of the risk.
- The assignment adds nothing a verified loop can use without an invariant. After the havoc the verifier knows of `steps` only what the invariant says, so the study's example still needs `invariant(steps == i)`, and with that line the ghost variable is redundant. `g3.yo` (**measured**: `ok`, 4 obligations proved) is the same loop with an invariant and two per-iteration ghost names.
- The trigger has not fired. The study reports no proof that failed for want of ghost state, only that "models reach for a ghost counter by reflex". An error that names the alternative answers a reflex; a feature is for a proof that cannot be written.
- The freeze argument runs one way. Accepting an inert `mut` in 0.3.0 freezes a spelling whose meaning would change; refusing it reserves the spelling. Relaxing E0929 later breaks no program.
- One sentence for readers and models: "a ghost binding names one value". `logic` and `lemma` already carry everything else erased code does.

### Rider for the lane (same PR)

The message says "bind a new name for a new value". In a loop that is half the answer. Add to both E0929 messages and to `yo explain E0929`: "a value that changes across a loop is stated by an `invariant` over the loop's variables, or by a `logic` function of them".

### DECISIONS.tsv row

```text
SPEC_AND_PROOF.ghost-binding-never-assigned	decided	verification,spec,ghost	A ghost binding names one value and is never assigned: `ghost(mut(g) := e)` and `ghost(g = e)` are E0929; a loop's ghost value is an `invariant`, a `logic` function or a name bound in the iteration; ghost assignment is not in 0.3.0	plans/backlog/SPEC_AND_PROOF.md §10 item 7	E0929, tests/internal/verifier-ghost.test.yo
```

The two tests are the lane's: "a ghost binding takes a plain name — `ghost(mut(g) := e)` is E0929" and "a ghost statement cannot assign — `ghost(g = e)` is E0929, not E0917" (fixtures `tests/spec/fixtures/negative/ghost-binding-declared-mut.yo`, `ghost-binding-assigned.yo`).

### Doc and plan edits

- `plans/backlog/SPEC_AND_PROOF.md` §10 item 7: "**Mutable ghost state.** Decided (VERDICTS-122): `ghost(mut(g) := e)` and `ghost(g = e)` are E0929 in 0.3.0. Trigger to build WY4's form, in 0.3.x: a proof in `std/` or `tests/spec/` whose loop needs a value that is not a `logic` function of the loop's variables and that an `exists` invariant leaves `unproven`."
- `plans/backlog/WHILEY_WHY3_ADOPTION_CANDIDATES.md`, WY4's row and section: the verdict cell becomes "E0929 landed in v0.2.91; the form waits for `SPEC_AND_PROOF.md` §10 item 7's trigger (VERDICTS-122)". §0 and the "Next" line drop WY4 from the build queue.
- `docs/{en-US,zh-CN}/FORMAL_VERIFICATION.md`: the lane's sentence stays; after "a new value takes a new name" add the loop sentence of the rider.

### Slot and surface

v0.2.91, with the lane. It refuses `ghost(mut(g) := e)`, which the seed accepts and ignores. No std, src or test file writes it outside the lane's negative fixture (`git grep 'ghost(mut('` on the lane finds the fixture only; its `final-check-src.log` and `final-check-std.log` pass 268 of 268 and 206 of 206 files).

---

## 2. `clone()` on a value of reference type

### Ruling

**`clone` takes one reference off.** `clone` is declared `fn(self : &Self) -> Self`, and a receiver of type `&U` is that argument as written:

1. `x.clone()` with `x : &U`, `U` sized, is `U`'s `clone` and has type `U`, whatever `x` is: a parameter, a local borrow, a `for` or `match` binding, a field of reference type, a call's result, a written `p.*`. `x.*.clone()` is the same call.
2. When `U` is not `Clone` it is **E0610**. It does not fall back to copying the reference (Rust's "else"). A reference is copied by naming it: `y := x`.
3. So `x : &&U` gives a `&U` (rule 1 at `U := &U`; every shared reference is `Clone` as its copy), and `x : &mut U` gives a `U`.
4. An unsized referent has no value to clone: `s.clone()` on a `&str` stays the view's copy (the 2026-11-17 fix); a slice follows the same clause.
5. **A type parameter is not read through.** In a generic body a receiver whose type is the parameter `F` resolves a method at `Self = F` before the probe looks inside `F`'s instantiation. `v.clone()` with `v : F` is an `F`, and `f.clone()` with `f : &F` is an `F`, at every instantiation, `F = &U` included. This holds for every bound's method, not only `clone`.

   > **Amended 2026-12-22 (VERDICTS-127).** The receiver is any expression typed by `F`, not only a binding, and it is lent as written, the same way at every instantiation: a place (a binding, a field, a tuple element, a subscript element, each also as `(&e)`) lends its own storage, and a value lends a hidden statement local. `Self = F` is taken from the specialization's binding of `F`; a receiver whose type disagrees with it is a compiler error, not the read-through path.

The result type of `x.clone()` is then a function of the static type of `x` alone, and of nothing else in the program.

Option (a) is rejected. Option (b) is adopted without its fallback.

### Reasons

- **Rules 1 to 3 are decided already, and they are what the tree does.** `VALUES_AND_OWNERSHIP.33` says "an exact-receiver method wins", and VERDICTS-75 rider r2 ranks an exact slot above every autoref candidate. `c.clone()` with `c : &Foo` is the exact match: no deref and no borrow is inserted. Option (a) is the reading that inserts a hidden `&` and overrides the exact match, so "explicit over implicit" argues against it, not for it. **Measured**, with `Foo : Clone`: a `Foo` from a parameter, a local borrow, a `match` and a `for` binding (`s1`), a call result (`s2`), a reference field (`s3`), `pp.*` (`s4`), `c.*.clone()` (`s6`), `(&b).clone()` (`n11`), `Foo.clone(&b)` and `Foo.clone(c)` (`n12`), a `&mut Foo` (`n7`); a `&Foo` from `pp : &&Foo` (`s5`, `n4`).
- **It is not Deref forwarding.** VERDICTS-73/74 stopped `.` on a handle from reaching the payload's members. Here nothing is reached through: the reference is the parameter. `r.clone()` on an `Rc` is the handle's clone for the same reason, an autoref of the receiver's own type, and `rr.clone()` on a `&Rc(T)` is a second handle (`n14`, **measured**).
- **(a) breaks the method-call identity.** Under (a) `c.clone()` and `Foo.clone(c)` would differ, `clone` alone among methods; `self.clone()` in a `&Self` method would be a `&Self`; and the shape-form helper VERDICTS-116 printed (`field : &F`, `field.clone()`) would need `field.*.clone()`.
- **(a) does not close the generic hole either.** It fixes `v : F` and breaks `f : &F`. No rule that reads only the instantiated type can serve both: `v : F` at `F = &Foo` and `f : &F` at `F = Foo` are both a `&Foo`, and must give a `&Foo` and a `Foo`. The parameter has to stay opaque, which is rule 5. The type already carries what is needed (**read**: `TypeValueNode.SomeT` keeps the parameter's id, bounds and `resolution`).
- **The hole is wider than `clone`** (**measured**, `r6.yo`): with `impl(Foo, Rd(...))` returning the field and `impl(&Foo, Rd(...))` returning 100, `viag :: (fn(generic(F : Type), v : F, where(F <: Rd)) -> i32)(v.rd())` called at `F = &Foo` prints 1. The bound says `F`'s impl; the body runs `Foo`'s, silently. `q2d.yo` is the `clone` face of it: `v.clone()` at `F = &Foo` is E0601 (`"Foo"` and `"&Foo"`). At `F = &NoCl` it works (`n5`), because nothing is found on the referent. This is a bug to file, below.
- **No fallback (rule 2)**, for three reasons. With it the type of `x.clone()` depends on whether some impl exists elsewhere, and removing a `derive(U, Clone)` silently retypes every `x.clone()` on a `&U`; Rust carries a lint (`noop_method_call`) against exactly that. It is nearly the status quo: a binding (`q2e`, `n10`), a field (`n1`) and a call result (`n2`) are E0610 today; only the written deref `pp.*.clone()` with `pp : &&NoCl` returns the copy (`n3`), by an accident of which receivers the structural fallback sees. And refusing before the freeze can be relaxed later; accepting cannot be withdrawn.
- **`derive` and the shape forms need nothing.** The helper's `field : &F` is the `f : &F` shape: one reference off gives an `F` at every field type, a reference field included (`n6`, and `tests/ref-of-ref.test.yo`'s test on `v0290/sf-clone`). `derive(Holder, Clone)` with a `&Foo` field checks (`q2g`, **measured**).
- **Models write Rust's `x.clone()`** on a `&T` and get a `T`. Where Rust would hand back a reference that only looks cloned, Yo reports E0610 at the call.

`v0290/sf-clone`'s fix is right, and its sentence is not: "a shared reference receiver's `clone()` is its own copy" describes the `&&U` case only. The rule to print is this section's first line.

### Migration impact

- **Call sites that change meaning: none.** `.clone()` occurs 14,020 times in `src/`, 333 in `std/`, 2,329 in `tests/` (`git grep -o '\.clone()' -- <dir> | wc -l`). Rules 1 and 3 are today's behaviour at each.
- **Rule 2's one changed shape** is a written deref whose result is a reference to a non-`Clone` type. Candidates: `git grep -o '\.\*)\?\.clone()' -- <dir> | wc -l` gives 705, 4 and 29; a sample of 14 in `src/` are all `Rc` payload reads (`tok.*.value.*.clone()`), which rule 2 does not touch. The exact count is the E0610s a stage 1 with the change reports over `check ./src`, `check ./std` and the language suite. Expected: 0.
- **Rule 5** turns `q2d`'s E0601 into a program that compiles, and re-dispatches a call only where one trait is implemented for both `C` and `&C` and reached through any receiver typed by the parameter. `git grep -n -E '^\s*impl\((forall\([^)]*\), *)?&' -- src std tests`: 0 in `src/`, 0 in `std/`, 18 in `tests/` (`impl-ref.test.yo`, `ref-of-ref.test.yo`).
  **Correction, 2026-12-22 (lane `v92-v122q2`):** that search matches only an `impl` whose reference receiver is on the same line, so its 0 for `std/` is wrong. A multi-line search finds 0 in `src/`, 18 in `std/` and 71 in `tests/`. The 18 are the blankets over `&T` for `Display` and `Debug` (`std/fmt/display.yo`) and `Eq`, `Ord` and `Hash` (`std/prelude.yo`), and 13 `IntoIterator` impls over `&C` and `&mut C` for the containers. So the reach of rule 5 is wider than this bullet says: a generic body that calls one of those five traits' methods on a receiver typed `T` re-dispatches at every `T = &U`.
- **What (a) would have cost**, for the record: every `x.clone()` on a reference binding becomes `x.*.clone()`. `v122-probes/census.py` counts bare-identifier receivers named like a `name : &T` declaration in the same file: about 5,100 in `src/`, 70 in `std/`, 760 in `tests/` (an estimate: it misses `for` and `match` bindings and over-counts reused names).

### Bug found: a receiver typed by a type parameter is probed through its instantiation

Filed as `issues/fixed/2026-12-17-a-receiver-typed-by-a-type-parameter-is-probed-through-its-instantiation.md` (fixed in v0.2.92). **Severity: S1**: a valid program calls the wrong impl with no diagnostic (`r6.yo`: prints 1, the bound's impl returns 100), and a valid generic function fails at one instantiation (`q2d.yo`: E0601 in `dupv` with `F = &Foo`). Root cause (**read**): R-PROBE (`_find_receiver_method_of`, `src/evaluator/calls/function.yo`) ranks slots of the receiver's resolved type, so `v : F` at `F = &Foo` is a `&Foo` receiver and `Foo`'s `&Self` method is the exact match at step 0. The fix is rule 5: when the receiver's type is a `SomeT`, the candidates with `Self` equal to the parameter (slots `F`, `&F`, `&mut F`) come first, and only a miss reads through the resolution. Both probes are the failing tests.

### DECISIONS.tsv rows

```text
VERDICTS-122.clone-takes-one-reference-off	decided	clone,borrows,calls	`x.clone()` with `x : &U` is `U`'s `clone` and has type `U` (the receiver is the method's `&Self` argument as written; `x.*.clone()` is the same call); a `U` that is not `Clone` is E0610, never the copy of the reference, which is written `x`; a `&&U` gives a `&U`; an unsized referent (`&str`) gives the view	plans/reference/VALUES_AND_OWNERSHIP.md §3	E0610, tests/ref-of-ref.test.yo, tests/cli-cases/check-a-clone-through-a-reference-to-a-type-that-is-not-clone-is-e0610
VERDICTS-122.type-parameter-is-not-read-through	decided	generics,traits,calls	In a generic body a receiver whose type is a type parameter `F` resolves a method at `Self = F` before the probe reads through `F`'s instantiation: a bound's method is `F`'s own at every instantiation, `F = &U` included	plans/reference/VALUES_AND_OWNERSHIP.md §3	none: lands in v0.2.92 as two tests in tests/impl-ref.test.yo (v122-probes/q2d.yo, r6.yo); until then the issue's reproducers are the check
```

The second row raises `plans/DECISIONS.none-baseline` by one until v0.2.92; the implementing PR swaps in the test file and lowers it.

### Tests

- v0.2.91, pass today, in `tests/ref-of-ref.test.yo`: "clone takes one reference off" over the shapes of `s1` to `s6`, `n7`, `n11` and `n12`, each binding annotated with its type; and the cli-case of the row with a binding receiver (`q2e.yo`: E0610).
- v0.2.92, fail today: `pp.*.clone()` with a non-`Clone` referent is E0610 (`n3`, added to the cli-case); `v.clone()` with `v : F` at `F = &Foo` is a `&Foo` (`q2d`); `v.rd()` at `F = &Foo` calls `&Foo`'s impl (`r6`, expects 100).

### Doc and plan edits

- `docs/{en-US,zh-CN}/OWNERSHIP_AND_BORROWING.md`, "`.*` reads and writes through a reference", after the method-call sentence: "`r.clone()` on a `r : &T` is `T`'s `clone` and returns a `T`: the reference is the method's `&Self` argument. It is `r.*.clone()` written short. A reference itself is copied by naming it, `q := r`; when `T` is not `Clone`, `r.clone()` is E0610." The table at the end keeps `x.clone()`.
- `plans/reference/VALUES_AND_OWNERSHIP.md` §3, beside decision 33: the same sentence and rule 5.
- `yo explain E0610`: one line for a reference receiver whose referent is not `Clone` ("a reference is copied by naming it").
- `pack/context.md`: "`x.clone()` on a `&T` gives a `T`" (one line).
- `issues/fixed/2026-12-17-a-shared-reference-receivers-clone-reads-through-to-its-referents-clone.md` is a record and stays; the comment on `_is_shared_reference_type` (`src/evaluator/calls/function.yo`) is reworded to "a `&&U` receiver's `clone` is `&U`'s, the copy".

### Slot and surface

- v0.2.91: the first row, the passing tests, the doc sentence. No behaviour changes; `v0290/sf-clone` ships in v0.2.90 as it is.
- v0.2.92: rule 5 in R-PROBE and the `n3` alignment, one PR, with the issue. It must be in before v0.2.94: it changes which impl `r6` calls and refuses `n3`.
- Not opened: `s.clone()` on a `&str` (rule 4 keeps it), and R-PROBE's order outside a parameter-typed receiver (decision 33 stands).

---

## Probes

`v122-probes/`; each is `yo check <file> --std-path <tree>/std` unless a run is named.

| Probe | Binary | What | Result |
| ----- | ------ | ---- | ------ |
| `g1` | s2-verifier | `ghost(mut(steps) := u32(0))` | E0929 at the binder |
| `g2` | s2-verifier | `ghost(steps = (steps + u32(1)))` | E0929 at the statement |
| `g3` | s2-verifier | the same loop with an invariant and two ghost names bound in the body | `ok`, 4 obligations proved |
| `s1` to `s4`, `s6` | sf-clone | `clone()` on a `&Foo` parameter, local borrow, `match` and `for` binding; call result; field; `pp.*`; `c.*` | a `Foo` |
| `s5`, `n4` | sf-clone | `pp.clone()` with `pp : &&Foo`, `&&NoCl` | a `&Foo`, a `&NoCl` |
| `n7`, `n11`, `n12` | sf-clone | a `&mut Foo` receiver; `(&b).clone()`; `Foo.clone(&b)`, `Foo.clone(c)` | a `Foo` |
| `n14` | sf-clone | `rr.clone()` with `rr : &Rc(i32)` | an `Rc(i32)` |
| `q2e`, `n10`, `n1`, `n2` | sf-clone | `clone()` on a `&NoCl` binding, field, call result | E0610 |
| `n3` | sf-clone | `pp.*.clone()` with `pp : &&NoCl` | accepted, a `&NoCl` (rule 2 makes it E0610) |
| `n8` | sf-clone | `s.clone()` on a `&str` | a `&str` |
| `q2d` (`q2a`) | sf-clone | `v.clone()`, `v : F`, `F <: Clone`, at `F = &Foo` | E0601, `"Foo"` and `"&Foo"` (rule 5) |
| `n5`, `n6` | sf-clone | the same at `F = &NoCl`; `f : &F` at `F = &NoCl` | accepted, a `&NoCl` |
| `r6` | sf-clone, compiled and run | `v.rd()`, `v : F`, `F <: Rd`, at `F = &Foo`, both `Foo` and `&Foo` implement `Rd` | prints 1; the bound's impl returns 100 (rule 5). `viar(&c)` prints 100, `viar(c)` prints 1: the `f : &F` shape is right |
| `r1` | sf-clone | `d := c` with `c : &Foo` | accepted: a reference is copied by its name |
| `q2g` | sf-clone | `derive(Holder, Clone)` with a `&Foo` field | accepted |
| `census.py` | none | bare receivers named like a `name : &T` declaration | 5,122 / 67 / 764 in `src/`, `std/`, `tests/` |

Not measured: a slice receiver (`&[T]`); rule 4 states it by the `&str` clause.

## Recording

- `plans/verdicts/VERDICTS-122.md`: this file, with the adoption line.
- `plans/DECISIONS.tsv`: the three rows above.
- `issues/`: the R-PROBE bug, with `q2d.yo` and `r6.yo` as its reproducers.
- `plans/ROADMAP.md`: one line under v0.2.92 for rule 5.
