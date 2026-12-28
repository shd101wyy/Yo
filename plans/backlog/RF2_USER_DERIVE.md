# RF-2: `derive(T, MyTrait)` for a user's own trait, without macros

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Still parked; nothing of RF-2a to RF-2c is built. Read "the builtin ten" as the builtin seven (`REMOVE_MACROS.D7`). §1's conditions 1 and 2 are met (RF-1b and GCM-3 landed), and condition 6's "a bounded generic helper's body is a subset error today" is no longer true: GCM-4 landed (#2455). The findings of §9 are fixed (`issues/fixed/`).

**Status: Design record, not scheduled (parked; re-decided 2026-12-06, [VERDICTS-99](../verdicts/VERDICTS-99.md) Q2).** Adopted earlier the same day (M-a to M-h, §8) and scheduled for v0.3.1 to v0.3.2; the maintainer then unscheduled RF-2. It stays in `backlog/` as the design to use if it is reopened, which happens only when a named real trait with many implementing types shows that the one-line shape-form impl ([`EXTENSIBLE_DERIVE`](EXTENSIBLE_DERIVE.md) RF-1) is too heavy. M-a to M-d and M-f remain the design for that case; M-e and M-g are moot (§8). **M-h (the privacy rule) and the §9 findings are unchanged**: M-h lands with REMOVE_MACROS RM-2a in v0.2.86. The `derive` list is closed at seven traits (`Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default`, `Debug`); where this record says "the builtin ten", read the list as it was when it was written. Verdict of the feasibility study (Fable 5.2): FEASIBLE WITH CONDITIONS.

Fact base: main checkout `8dcba322d`; binary `yo-e3d-271e3ef99` (develop-built) with the tree's `std`; Z3 5.1.0 from the solver cache. Probe sources were in `/tmp/rf2-probes/` and are not in the tree; the two §9 findings carry their reproducers in `issues/`. Evidence labels: **measured** (run today), **read**, **estimated**.

## 1. Verdict

**FEASIBLE WITH CONDITIONS.** Nothing probed blocks it. The code `derive(T, MyTrait)` has to write already checks, compiles and runs today when written by hand, for three traits of different shapes (`p1`, `p2`, `p3`), including an enum, a generic type and a recursive type. What is missing is three compiler pieces of size M each (§6), all on top of RF-1.

Conditions:

1. **RF-1b has landed** (the shape forms and the field and variant walker shared with RM-2). RF-2 adds no new way to walk a type.
2. **GCM-3 has landed.** The derivation is a generic `impl` body, and "checked once" is GCM-3's rule applied to it. Before GCM-3 a generic impl that forgets a bound is accepted silently (`p8`).
3. **One new builtin bound, `Fields(B)`** ("every field type of `T` implements `B`"). It takes a concrete trait at each use, so the limitation `s2` found (a trait-valued parameter in a bound is rejected; re-measured for both the `Type` and the `Trait` kind) does not apply.
4. **The derivation is declared beside the trait, not inside it.** A trait declaration cannot name itself or a helper bounded by itself: both are `cyclic definition` today (`p4`, `p5`).
5. **A privacy rule for `derive`** (§2.4): today a `derive` in another directory reads and constructs a type with a private field (`priv/main3`). A user derivation would turn that into a way to read any type's private fields, so the rule must exist before RF-2c.
6. **For the "verified" claim only:** GCM-4 (a bounded generic helper's body is a subset error today, `v13`) and the verifier's struct subset (a struct receiver is a subset error today, `v12`). Neither blocks the feature; they bound what `yo verify` can prove about a derived impl.

It does not gate the 0.3 freeze (§7).

## 2. The design

```yo ignore
// total.yo: the trait author's module.
Total :: trait(total : (fn(self : &Self) -> i32));

// The per-field code: an ordinary bounded generic function, checked once (RF-1, unchanged).
total_field :: (fn(generic(F : Type), acc : i32, name : &str, f : &F, where(F <: Total)) -> i32)((acc + f.total()));

// NEW: the derivation. A generic impl whose receiver is `derive(T)`.
// It applies to a type only where `derive(T, Total)` is written.
impl(
  generic(T : Type),
  where(T <: Fields(Total)),
  derive(T),
  Total(total : (self -> Type.fold_fields(self, i32(0), total_field)))
);

// The type's module: the user's side. One word, as for the builtin ten.
Point :: struct(x : i32, y : i32);
derive(Point, Total);
derive(generic(U : Type), where(U <: Total), Wrapper(U), Total);
```

### 2.1 Where the logic lives, and how `derive` finds it (question 1)

- **It lives in a derivation impl:** an `impl` with generic binder `T` and receiver `derive(T)`, in the module that defines the trait. Its member bodies use `self` only through RF-1's shape forms and ordinary bounded calls.
- **`derive` finds it through the trait value.** `derive(P, Total)` evaluates `Total` to a trait, takes its base trait key, and looks up the derivation stored under that key. The key exists today: `get_base_trait_key` (`src/evaluator/values/impl.yo:503`) is the trait's nominal id, or the constructor's function id for `Eq(K)`. So `MyTotal :: Total; derive(P, MyTotal);` works, and a second trait that happens to be named `Total` has its own key. Nothing is keyed by spelling, which was `derive_rule`'s flaw (`derive.yo:10`: "resolved by expression-level name").
- **The storage is the existing record.** A generic impl is a `GenericImplEntry` (receiver pattern, trait type, member values, `definition_env`, where constraints). A derivation is the same record in a second table that method dispatch never reads. `derive` is its only reader.
- **RM-2's entry point already has the slot.** `REMOVE_MACROS` §3.3: `derive` resolves the trait to an identity and selects a derivation source; the closed table is the first source, and "a second derivation source is needed only by RF-2". This is that source, consulted when the identity is not in the table.

Why this and not the alternatives:

| Alternative | Why not |
| --- | --- |
| A member of the trait declaration (a `?=`-like "derive default") | **Blocked today, measured.** The body must call a helper bounded by the trait (`where(F <: Total)`), and a trait whose declaration reaches such a helper is `cyclic definition: Total → total_field → Total` (`p4`). A trait naming itself in a member's `where` is cyclic too (`p5`). Lifting that means lazy trait bodies, a larger change than RF-2 |
| A real blanket impl bounded by a marker (`where(T <: Derive(Total))`), with `derive` asserting the marker | Same meaning, more solver: a generic target needs a conditional marker (`Wrapper(U) <: Derive(Total)` under `U <: Total`), and `Derive(Total)` would be a bound that means something in exactly one place. Writing an ordinary impl per `derive` reuses RF-1 as it is |
| A new head word, `derivation(Total, where(Self <: Fields(Total)), total : …)` | Works. It needs its own grammar for binders, trait arguments and associated types, which `impl` already has. Kept as the second choice (M-a) |
| A user-level `Fields(Tr)` trait with a visitor (serde's model) | Rejected at the definition for a `Type`-kinded and a `Trait`-kinded parameter (`s2_type_kind`, `s2_trait_kind`); mutually recursive traits are cyclic (`s1`) |
| `duck(T)` on the template | Per-instantiation errors and contagion, which GCM-3 exists to remove |
| No stated bound; the requirement is read off the helper's signature | Implicit. GCM's rule 7 says the caller's bounds must entail the callee's, so the derivation states them |

Rules for a derivation impl:

1. The receiver is `derive(T)` with `T` a declared binder of kind `Type`. `Self` is `T`.
2. It is in the trait's defining module, and there is at most one per trait (a second is a coherence error). This is what makes lookup by identity single-valued.
3. `duck(T)` is not allowed on its receiver binder (the same rule as a trait default's `Self`).
4. It provides every member the trait requires and no default covers.
5. For a trait constructor the derivation's trait application names its binders, `derive(T), Approx(T)(…)`, and the site names the trait applied, `derive(P, Approx(P))`. That is today's rule for the builtin ones: `derive(P, Eq)` is E0603, "a derive names the trait applied" (`priv/main3`, first run). `derive` unifies the site's trait with the derivation's.

### 2.2 The structural bound, and how the template is checked once (question 2)

**Definition.** `T <: Fields(B)` holds when `T` is a struct or an enum and every field type `F` of `T` (each struct field; each payload field of each variant) satisfies what `B` names:

- `B` a trait: `F <: B`. `Fields(Total)`, `Fields(Display)`.
- `B` a tuple of traits: all of them. `Fields((Display, Clone))`.
- `B` a function from a type to a trait: `F <: B(F)`. A trait constructor is such a function, so `Fields(Eq)` reads "every field type `F` implements `Eq(F)`". A comptime function from a type to a trait is accepted as a bound today (`p9`).

A type with no fields satisfies it. `Fields` is compiler-known and never implemented by hand. That class exists: `Sized` ("derived from a type's structure and is never implemented by hand", `impl.yo:164`). It is a trait in no other sense: no `impl(P, Fields(…))`, no `Dyn`, no `Impl`.

**Does it need traits as first-class comptime parameters? No.** `s2` failed because a bound `where(F <: Tr)` named a parameter. Here no bound names a parameter: the helper says `F <: Total`, the derivation says `T <: Fields(Total)`, and `Total` is a concrete trait in both. `Fields` is a builtin bound form whose argument is evaluated at the derivation, where it is a value.

**The definition-time check (GCM-3, no `duck`).** Inside the derivation, `T` is a type variable that provides only what its bounds declare. The `derive(T)` receiver and its `Fields` bounds add one thing: shape forms.

- A shape form on a value of type `T`, `&T` or `&mut T` is legal when `T` is a `derive(T)` receiver. On any other type variable it stays the GCM error ("no bound of `T` provides it").
- The form is typed from the helper's signature alone, by the same signature function RF-1 runs before it lowers: the helper has one field binder `F`; `init` has the accumulator type; the result is the accumulator type (`fold`), `T` (`map`, `build`) or the form's fixed type.
- **Entailment:** every bound the helper puts on `F` must follow from a `Fields(…)` bound on `T`, supertraits included. A helper that asks `F <: Display` under `Fields(Total)` is an error at the derivation, naming the helper and the missing bound. A helper with no bound on `F` (a field counter) needs no `Fields` bound.
- Everything else in the body is checked by GCM-3 as in any generic impl.

This is sound for the reason a method call through a trait bound is: the helper is parametric in `F`, so `helper(acc, "x", &self.x)` type-checks for a field type exactly when that type meets the helper's bounds on `F`, and `Fields(B)` promises that for every field. What can still fail at a `derive` is listed next, and each is a property of the type, not of the template.

**The check at the `derive` site.** In order:

1. The target is a struct or an enum, else an error at the target.
2. Privacy (§2.4): every field is accessible from the module that writes the `derive`.
3. For each field, the field's type meets `B`. The failure names the field: "cannot derive `Total` for `Tree`: field `kids : ArrayList(Tree)` does not implement `Total` (required by `Fields(Total)`, total.yo:9)", anchored at the trait argument of the `derive`, with a note at the field. This replaces today's E0602, which points at the helper's `where` clause with no note at the call (`f2`).
4. The derivation's other `where` bounds (`T <: Eq(T)` for an `Ord`-like trait) are checked as impl bounds.
5. Coherence: a written `impl(P, Total(…))` beside `derive(P, Total)` is E0612 (`p10` shows the text).

**Enums.** The bound covers every payload field of every variant. The form lowers to a `match` with one arm per variant; `p1`, `p2`, `p3` wrote that by hand for `&Self` and `&mut Self` receivers.

**Generic types.** The surface is the builtin ten's, unchanged (`REMOVE_MACROS` D10): the user writes the binders and the bounds, `derive(generic(U : Type), where(U <: Total), Wrapper(U), Total)`. Nothing is propagated silently. The field `value : U` meets `Total` because the `derive`'s own `where` says so; if the bound is missing, the error is step 3's with the help "add `where(U <: Total)` to this `derive`". The impl written is `impl(generic(U : Type), where(U <: Total), Wrapper(U), Total(…))`, the shape `f1` and `p1` measured, and GCM-3 checks it at the `derive`.

**Recursive types.** `List :: enum(Nil, Cons(head : i32, tail : Box(Self)))` needs `Box(List) <: Total`, which needs `List <: Total`, the impl being derived. The written impl works today (`p1` prints 3 for a two-element list): impl registration is order-independent, so the impl's head is visible when its body is checked. Step 3 therefore runs after the derived impl's head is registered. No coinductive search is needed, because the bound is discharged once per `derive` and never searched for.

**Where `Fields` is legal.** In a derivation's `where` clause only, in the first version. A generic function over `where(T <: Fields(Total))` would be a compatible later widening. A bare blanket impl over it would be derivation without opt-in and would need the coinductive search, so it stays an error.

### 2.3 Lowering and verification (question 3)

**What exists after `derive(P, Total)`.** An ordinary impl of `Total` for `P`, registered through the same path as a written one. Its members are the derivation's members evaluated with `T := P` in the derivation's `definition_env`, which is how every generic impl is instantiated. The shape forms then lower through RF-1's walker to nested helper calls, or to a `match` for an enum. No text is built or parsed and no function receives or returns syntax. Names in the body resolve in the trait's module, not the caller's, so the hygiene problem of `REMOVE_MACROS` (`p6`) cannot occur. Dispatch, `Dyn`, coherence, codegen and the LSP see an impl.

**What the verifier sees.** The lowered body, through the lowering channel, as for `for` and `try`.

| Question | Answer | Evidence |
| --- | --- | --- |
| Does the generated impl owe `MyTrait`'s contracts? | Yes. An impl member with no clauses of its own inherits the trait member's, and its own task proves them against its body | read, `FORMAL_VERIFICATION.md` "Trait contracts"; `v6`, `v7`, `v9` refute a violating impl |
| Can it be proved? | Yes, modularly: each helper call discharges the helper's `requires` and assumes its `ensures`. A lowered enum impl over a contracted generic helper is `ok`: three `requires` and the trait's `ensures` proved | measured, `v13` |
| Is the helper proved once? | Not today. A bounded generic helper that calls `f.flag()` is a subset error, "call to an uncontracted, untyped callee". This is GCM-4 (v0.2.88): bound members in a generic body's abstract scope | measured, `v13`, `v3` |
| A struct receiver? | Subset error today ("parameter outside the integer/bool/array subset"); the verifier's struct subset is in progress | measured, `v12`, `v2` |
| Is the template proved once for all types? | No, and it is not claimed. A form over an opaque `T` has no verification condition; the derivation is *type-checked once and proved per `derive`*. A fold rule (the helper preserves `I` and `init` satisfies `I`, so the result does) is what `v13` proved by hand, and could later be a proof at the derivation | design |
| A derivation member with its own contracts | Stronger `ensures` or weaker `requires` than the trait's: each derived impl gets the usual `impl-variance` task | read |

**One requirement on the lowering, from a bug found here.** The generated member is written with the full signature (`(fn(self : &Self) -> i32)(…)`), which the compiler has from the trait. A member written as a bare `self -> …` lambda on an enum or struct receiver gets **no** `impl-inherits` task: a body that violates the trait's `ensures` passes `yo verify` with exit code 0 and no row (`v10`, `v11`, `v5`, `v8`), while the same body with a full signature is refuted (`v7`, `v9`) and a lambda on `i32` is refuted (`v6`). This is a verifier bug independent of RF-2 (§9).

**Errors.**

| Situation | Message (anchor) |
| --- | --- |
| A field lacks the trait | Step 3's text, at the `derive`'s trait argument, note at the field |
| A generic target lacks a bound | The same, with the help "add `where(U <: Total)`" |
| A private field, `derive` outside the type's module | E0405's class, at the `derive`, naming the field |
| The trait has no derivation and is not builtin | "`Total` has no derivation: write `impl(P, Total(…))`, or declare one beside the trait", replacing today's "does not have a derive rule. Use derive_rule()" (`p7`) |
| The helper needs more than `Fields` gives | At the derivation: "`describe_field` requires `F <: Display`; no `Fields` bound of `T` provides it" |
| A derivation outside the trait's module, or a second one | At the derivation, coherence class |
| A written impl beside the `derive` | E0612, unchanged (`p10`) |
| The target is not a struct or an enum | At the target |

**Compile-time cost (estimated from measurements).** A `derive` costs RF-1's impl plus one generic-impl instantiation. `EXTENSIBLE_DERIVE`'s `t_*300` measured about 1.6 ms for an impl whose body is three calls of one bounded generic helper, about 0.4 ms for a written impl with no helper, and about 24 ms for a `derive_rule`. The instantiation adds an environment frame and one member evaluation, so the estimate is about 2 ms per `derive`: twelve times cheaper than a rule, and two to three times the target RM-2 sets for a builtin derivation (at most twice the written impl). The derivation itself is checked once. RF-2c's gate re-measures with the 300-type probe.

### 2.4 Interactions (question 4)

**The builtin ten.** They stay where RM-2 puts them, with one exception.

| Trait | As a std derivation under RF-2? | Recommendation |
| --- | --- | --- |
| `Copy` | No: its meaning is the compiler's (bitwise copy, the `Drop` exclusion), not a member body | Compiler |
| `Error` | No: it takes per-`derive` arms (`Error(.A => …)`), which a derivation has no place for | Compiler. Void: `Error` left the list (VERDICTS-99 Q3) |
| `Clone`, `Eq`, `Hash`, `Ord`, `Default`, `Debug` | Expressible once RF-1b's forms exist (`Fields(Clone)`, `Fields(Eq)`, …) | **Compiler for 0.3.** `Clone` alone is 950 of the tree's 1,680 derivations; at an estimated extra 1 ms each that is about 1 s on the tree's check. The six also keep a fixed meaning for future verifier laws (`REMOVE_MACROS` Q5), and the prelude would need a seed that carries the forms. Revisit after RF-2 has a release behind it |
| `ToJson`, `FromJson` | Yes | **Move to std derivations (M-2, RF-J).** With RF-2 the move keeps the spelling `derive(T, ToJson)`; without RF-2 it would force a written shape-form impl per type. This is RF-2's first real user and its acceptance test. **Void** (VERDICTS-99 Q4, J3): JSON is never builtin; it is std's per-field helpers over RF-1b's forms (`EXTENSIBLE_DERIVE` RF-J) |

The compiler's builtin derive therefore does not shrink to the mechanism in 0.3. RF-1b's acceptance test (each builtin rewritten over the forms gives the same C) stays the proof that the mechanism could carry them.

**GCM's `duck`.** Not used, and not allowed on the receiver binder. A helper cannot be `duck` in its field binder either: a checked variable cannot be passed to a `duck` binder (GCM's contagion rule), and every field type arrives through `Fields`.

**Coherence, orphans and privacy.** Three separate questions:

- *Who may declare the derivation:* the trait's module only (rule 2).
- *Who may write `derive(T, MyTrait)` for a type defined elsewhere:* the module that declares `MyTrait`, `T` or a type argument of one of them (E0642, `TRAIT_COHERENCE.impl-module`, 2026-12-28), if every field is public. A derived impl is an impl.
- *A type with a private field:* only its declaring module (the directory unit of E0405) may derive for it. A `derive` reads every field and, for a `build` or `map` form, constructs the type; both are E0405 for written code outside the module (`priv/main2`). The owner writing `derive(Counter, Describe)` is the explicit grant of its private fields to `Describe`'s helper. **Today the builtin path has no such check:** `derive(Counter, Clone, Eq(Counter))` from another directory is accepted and runs (`priv/main3`). With user derivations that hole would let any module read any type's private fields through a `Describe`-like trait, so the rule is a precondition of RF-2c and should apply to the builtin ten as well (§9, M-h).

**Marker traits.** A user marker needs no member: `impl(generic(T : Type), where(T <: Fields(Sendable)), derive(T), Sendable())`. Then `derive(P, Sendable)` is exactly the field check, which is the whole content of a structural marker. Without a derivation a marker is one written line anyway.

**RF-1's written form stays.** `impl(P, Total(total : (self -> Type.fold_fields(self, i32(0), total_field))))` remains the way to give one type a shape-form body, for a trait that has no derivation or a type that needs a different one.

## 3. The lowered form, written by hand (question 5)

| Trait | Shape | Result |
| --- | --- | --- |
| `Total` (`p1`) | Fold over `&Self`; struct, enum with struct payloads, `Wrapper(T)` under `where(T <: Total)`, recursive `List` through `Box(Self)` | Accepted; prints `3`, `10`, `18`, `3` |
| `Describe` (`p2`) | A `String` builder; the per-field bound is a different trait (`Display`); field and variant names used | Accepted; prints `Point x=1 y=2`, `Shape.Seg a=3 b=4`, `Shape.Empty`, `Wrapper value=hi n=7` |
| `Zeroize` (`p3`) | `&mut Self`; the helper takes `&mut F`; enum payloads bound mutably by `match` | Accepted; prints `0`, `0`, `0` |

All three work today as written code. What each needs to become `derive(T, MyTrait)`:

| Step | Exists today | New piece |
| --- | --- | --- |
| The per-field helper | Yes | None |
| The lowered body for a known shape | Yes, by hand | RF-1 (the forms) |
| One template, checked once, over an unknown shape | No | RF-2a (`Fields`), RF-2b (the derivation impl), GCM-3 |
| `derive` writing the impl from the template | No (`p7`: "no derive rule") | RF-2c |
| The missing bound on a generic target reported | No (`p8`: accepted silently) | GCM-3 |
| Privacy at the `derive` | No (`priv/main3`: accepted) | The rule of §2.4, in RF-2c or earlier in RM-2 |
| The proof of the derived impl | Yes for a value enum with a full signature (`v13`) | GCM-4 for the helper; the struct subset; the lambda bug (§9) |

## 4. Risks

1. **The rigid checker is new.** GCM's own risk 1 ("the trial is not a checker yet") applies: RF-2a adds a construct to it. RF-2 must not start before GCM-3 is an error in the tree.
2. **Form set drift.** `Fields` is only as general as RF-1b's forms. A form whose helper has two type binders (`Hash`'s `F` and `H`) or an early exit (`Ord`) must be fixed in RF-0's design round before RF-2a types it.
3. **Instantiation-time residue.** A reference field under a `&mut self` form, an origin-parameterized struct and an unsized last field are properties of the type that the template cannot see. Each must be covered by the form's typing rule or reported at the `derive` with the field named; RF-2c's tests list them.
4. **Two positions for the word `derive`.** The statement `derive(P, Total)` and the receiver `derive(T)`. They are told apart by position, and the second exists only as an impl receiver. M-a offers the alternative.

## 5. What changes elsewhere

**Not made** (VERDICTS-99): RF-2 is parked, so none of these edits was applied; `GENERIC_CONTRACT_MODEL` carries no derivation-impl text.

- **`EXTENSIBLE_DERIVE`:** RF-2's row becomes RF-2a to RF-2c below; its "L, design first" becomes three M pieces; "a trait-valued parameter in bounds (`s2`)" is no longer a dependency. M-1 is recorded as decided for the one-word spelling.
- **`REMOVE_MACROS` §3.5:** "the structural bound RF-2 needs is design-open" becomes "`Fields(B)`, per this plan". §9.1's sentence, at RF-2c: "`derive` writes a trait `impl`, from the compiler's list or from the trait's own derivation".
- **`GENERIC_CONTRACT_MODEL`:** "Bodies covered" gains the derivation impl; "An operation on `T`" gains "a shape form, provided by a `derive(T)` receiver and bounded by `Fields`".

## 6. Pieces

| Piece | Content | Size | Depends on |
| --- | --- | --- | --- |
| **RF-2a** | `Fields(B)`: the compiler-known name, its three argument forms, where it is legal, its entry in a type variable's bounds; the typing rule for a shape form on a `derive(T)` receiver, sharing RF-1's signature function; the entailment check and its diagnostic | M (about +400, estimated) | RF-1b, GCM-3 |
| **RF-2b** | The derivation impl: the `derive(T)` receiver, rules 1 to 5, the second table keyed by `get_base_trait_key`, the definition-time check through GCM-3's path | M (about +350, estimated) | RF-2a |
| **RF-2c** | `derive`'s second source: lookup, the privacy and per-field checks with field-named errors, instantiation into a registered impl with full-signature members, the generic-target path, the "no derivation" error; `DERIVE_TRAITS.md` and `TYPE_REFLECTION.md` in both languages, the pack, `yo explain`, cli-cases, the `PHILOSOPHY.md` clause | M to L (about +500 and docs, estimated) | RF-2b, RM-2 (the entry point) |
| **RF-J** | Void here: JSON is never in the compiler's table; RF-J is `EXTENSIBLE_DERIVE`'s, after RF-1b (VERDICTS-99 Q4) | | |

About 1,250 compiler lines for RF-2a to RF-2c, after RF-1's 800.

**Gates.** The three probes `p1` to `p3` rewritten as derivations give the same C as their hand-lowered impls, modulo names; `yo verify` gives the same per-function outcomes for both; a derivation with a helper bound outside its `Fields` is an error at the derivation with no `derive` in the file; each row of §2.3's error table is a cli-case; the 300-type probe costs at most 2.5 ms per `derive`.

## 7. Schedule

**Void** (VERDICTS-99): RF-2 has no release. The table is the schedule as first adopted; RF-1a and RF-1b are now firm for v0.2.88 and v0.2.89.

| Release | Piece |
| --- | --- |
| v0.2.86 to v0.2.87 | RM-2, RM-3, GCM-3 (unchanged). The privacy rule for the builtin ten (M-h, adopted) lands in RM-2 |
| v0.2.88 to v0.2.89 | RF-1a, RF-1b if a lane is free (unchanged); GCM-4 in v0.2.88 |
| v0.2.90 | The 0.3 freeze. **RF-2 does not gate it** |
| v0.3.1 to v0.3.2 | RF-2a and RF-2b, then RF-2c; RF-J one seed later |

Why it does not gate the freeze: RF-2 adds surface (one receiver form, one bound, one more source for `derive`) and removes or changes none, so a program valid at the freeze stays valid. v0.2.89 and v0.2.90 are busy, RF-2 cannot start before RF-1b and GCM-3, and checker work should not land in the release that freezes. What 0.3.0 says about a user trait is the error for `derive(P, UserTrait)`, which reads "write the `impl`" until RF-2c changes it. The one item that should be decided before the freeze is M-h, because it rejects programs that are accepted today.

If the maintainer wants `derive(T, MyTrait)` inside 0.3.0, the path is RF-1 in v0.2.88 and RF-2 across v0.2.89 and v0.2.90 with a dedicated lane. Not recommended.

## 8. Maintainer-level decisions

| # | Question | Recommendation | Decided |
| --- | --- | --- | --- |
| **M-a** | How is the derivation declared: a generic impl with the receiver `derive(T)`; a new head word `derivation(Total, …)`; or a member of the trait | The impl with `derive(T)`. It reuses `impl`'s grammar and record, and GCM-3 covers it as written. In-trait is blocked by `cyclic definition` (`p4`, `p5`) | Adopted, as recommended (maintainer, 2026-12-06) |
| **M-b** | The bound's spelling: `T <: Fields(Total)`, or a left-side form `fields(T) <: Total` | `Fields(B)`, compiler-known like `Sized`. It also takes a tuple and a trait constructor (`Fields(Eq)`), which the left-side form cannot say | Adopted, as recommended (maintainer, 2026-12-06) |
| **M-c** | Must the `Fields` bound be written when the helper's signature already implies it | Yes. Explicit over implicit, and GCM's entailment rule | Adopted, as recommended (maintainer, 2026-12-06) |
| **M-d** | Who may declare a derivation | The trait's defining module, once | Adopted, as recommended (maintainer, 2026-12-06) |
| **M-e** | Do the builtin traits become std derivations | Not for 0.3. `ToJson` and `FromJson` move at RF-J (M-2) and keep their `derive` spelling; `Copy` and `Error` never move; the other six are revisited after RF-2 ships | Adopted, as recommended (maintainer, 2026-12-06). **Void** (VERDICTS-99): RF-2 is parked, `Error` and JSON left the list |
| **M-f** | Is `Fields` legal outside a derivation (a generic function over any type whose fields implement `Tr`) | Not in the first version. Never on a bare blanket impl | Adopted, as recommended (maintainer, 2026-12-06) |
| **M-g** | Does RF-2 gate the 0.3 freeze | No. v0.3.1 to v0.3.2 | Adopted, as recommended (maintainer, 2026-12-06). **Moot** (VERDICTS-99): RF-2 has no release |
| **M-h** | May a `derive` be written outside the declaring module of a type that has a private field? Today it may, for the builtin ten (`priv/main3`) | No, for builtin and user derivations alike: E0405 at the `derive`. Decide before the freeze, since it rejects code accepted today; land it with RM-2 | Adopted, as recommended (maintainer, 2026-12-06); unchanged by VERDICTS-99, lands in RM-2a |

## 9. Findings (filed; not RF-2's to fix)

1. **A trait `ensures` is not checked for an impl member written as a `self -> …` lambda on an enum or struct receiver.** `impl(E, Flag(flag : (self -> i32(7))))` against `ensures((result == i32(0)) || (result == i32(1)))` gives no `impl-inherits` row and `yo verify` exits 0 (`v10`; `v11` with a `match`; `v8` for a struct). With `(fn(self : Self) -> i32)(i32(7))` it is `refuted` (`v7`), and the lambda on `i32` is `refuted` (`v6`). A silent pass on a violated contract. Filed: `issues/fixed/2026-12-06-a-lambda-impl-member-on-an-enum-or-struct-receiver-is-never-proved-against-the-trait-s-ensures.md` (S1; fixed in v0.2.86: the member gets its own `fn@` verify task).
2. **`derive` bypasses field privacy.** `derive(Counter, Clone, Eq(Counter))` in another directory than `Counter`'s, which has a private `_count`, is accepted; the binary clones and compares (`priv/main3` prints `true`). The written equivalent is E0405 (`priv/main2`). M-h makes it a bug. Filed: `issues/fixed/2026-12-06-derive-reads-and-builds-a-type-s-private-fields-from-another-module.md` (S2).
3. **E0602 for an unsatisfied helper bound has no note at the call** (`f2` in `EXTENSIBLE_DERIVE`, its O5). RF-1a needs the site anchor either way. Fixed by RF-1a: `issues/fixed/2026-12-04-an-unmet-bound-at-a-call-to-a-user-generic-never-names-the-call.md`.

## 10. Probe log (measured, 2026-12-06)

| Probe | Question | Result |
| --- | --- | --- |
| `p1_total` | The lowered `Total` impls: struct, enum, generic, recursive through `Box(Self)` | Accepted; prints `3`, `10`, `18`, `3`. (`tail : Box(List)` is `cyclic definition`; the spelling is `Box(Self)`) |
| `p2_describe` | A `String` builder with a `Display` field bound and names | Accepted; prints the four lines of §3 |
| `p3_zeroize` | `&mut Self`, helper over `&mut F`, enum payloads | Accepted; prints `0`, `0`, `0` |
| `p4_intrait` | A trait default body that calls a helper bounded by the same trait | Rejected: `cyclic definition: Total → total_field → Total` |
| `p5_selfref` | A trait member whose `where` names the trait | Rejected: `cyclic definition: Total → Total` |
| `p6_emptyimpl` | `impl(P, Total())` with a required member missing | E0602 "member "total" is not provided and has no default" |
| `p7_norule` | `derive(P, Total)` with no rule | "trait 'Total' does not have a derive rule. Use derive_rule() to register one." |
| `p8_missing_bound` | The lowered generic impl with `where(T <: Total)` forgotten | Accepted silently by `check` (before GCM-3) |
| `p9_alias` | A comptime function from a type to a trait used as a bound, `where(F <: SelfEq(F))` | Accepted |
| `p10_dup` | Two impls of one trait for one type | E0612, naming the first impl |
| `s2_type_kind`, `s2_trait_kind` | `where(F <: Tr)` with `Tr` a comptime parameter of kind `Type`, then `Trait` | Both rejected: "Expected trait type for right-hand side of where clause constraint" |
| `priv/main` , `priv/main3` | `derive(Counter, Clone)` then `derive(Counter, Clone, Eq(Counter))` from another directory, `Counter` having a private field | Accepted; `main3` runs and prints `true`. `derive(Counter, Eq)` is E0603 "a derive names the trait applied" |
| `priv/main2` | A written impl reading `self._count` from another directory | E0405 |
| `v1`, `v2` | `yo verify` on lowered impls over a struct receiver | The `i32` impl's inherited `ensures` proved; a struct parameter is a subset error; the struct impls written as lambdas get no row |
| `v3` | A value-enum function over a non-generic and a generic contracted helper | Both callers `ok`; the generic helper's own body is a subset error ("call to an uncontracted, untyped callee") |
| `v4`, `v5`, `v10`, `v11` | A violating enum impl written as a lambda | No row, exit code 0 |
| `v6` | A violating `i32` impl written as a lambda | `refuted` |
| `v7`, `v9` | A violating enum impl with a full signature, without and with `match` | `refuted` |
| `v8`, `v12` | A violating struct impl: lambda, then full signature | No row and exit code 0; then `subset-error` |
| `v13` | The derived shape end to end: value enum, full signature, contracted generic helper | The impl's task is `ok`: three `requires` and the trait's `ensures` proved. The helper's body is a subset error (GCM-4) |

Not probed: the definition-time check itself (it needs the forms and GCM-3, neither in the binary), and the cost of the instantiation step (estimated in §2.3).
