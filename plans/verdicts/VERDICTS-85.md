# VERDICTS-85 — `<:` stays and is named "implements"; `impls(...)` is the runner-up and the fallback; no other operator is worth adopting (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: origin/develop `34359627e`, read only. Probes in `v85-probes/` (`MEASURED.txt`, `run.sh`, `out/`, `bin/`), run with the `v0280-p12` worktree's binary (yo 0.2.79 + develop). Nothing in a repository was edited and no issue was filed. This builds on VERDICTS-84, which stands.

## 1. Headline

- **Decision 1: keep `<:`.** Confidence 70%. `impls(T, A, B)` is second and is a sound design; on merits alone the two are close (§5), and the migration and the witness form decide it.
- **The subtype connotation is a real cost, but a small one, and the repository causes most of it.** Nothing a subtype reader writes is accepted silently (`s1a`–`s1h`). The misreading is taught by Yo's own text: four doc sites write real subtyping as `fn <: ctl`, and the compiler names the operator `subtype` in four source files. Confidence 80%.
- **Decision 2: remove the misreading with a name, four doc edits and three hints** (§6). No migration, no seed staging; it fits VERDICTS-84's PR 2 in v0.2.81. Confidence 85%.
- **No other operator.** Among symbols only `:` and `<:` carry a "bound" prior; the others either mean subtyping proper elsewhere (`:>`, `extends`, `as`) or have no prior. Among words `impls` is the best, and as a call, not as an infix word (§4).
- **New fact that bears on the proposal: the predicate already exists.** `Type.impls(T, Tr)` is a comptime `bool`, answers for any trait (`i1`), and is written 550 times on develop. Yo's own word for the relation is already `impls`. That is the best argument for the call form and also its main hazard: `where(impls(T, Tr))` would sit one prefix away from a call that returns a `bool`, while a bound is not a boolean test.

## 2. Measured

| Probe | Written | Today |
| --- | --- | --- |
| `s1a`, `s1f`, `s1h` | a `Circle` (or a bounded `T`) where a `Dyn(Shape)` is expected | E0601, Expected/Given only; no mention of `dyn(&c)` |
| `s1b` | `comptime_assert((Circle <: Shape), …)` | E1101 "Expected bool value … Value: Shape"; no mention of `Type.impls` |
| `s1c`, `s1d` | `where(T <: Circle)`, `(i32 <: i64)` | uncoded "Expected trait type for right-hand side …" |
| `s1e` | `(Solid <: Shape)`, both traits | uncoded `Type "Solid" does not implement trait "Shape".` |
| `s1g`, `d2b` | `W :: (Circle <: Shape); W.area(&c)` | works; the witness is a comptime value that can be named |
| `i1`, `i1b` | `Type.impls(i32, Eq(i32))`; `cond(Type.impls(T, Shape) => …)` in a generic body | works; prints `1 0` |
| `i2a`, `i2b`, `h1a`, `h1b` | `where(impls(T, Shape))`, `where(Type.impls(…))`, `where(impl(…))`, `where(Shape(T))` | one uncoded text: `Expected constraint in the form "T <: Trait" …` |
| `g1a`, `g1b` | `where(T impls Shape)`, `(Circle as Shape).area(&c)` | E0008: paren-less calls are not supported |
| `d1b`, `d1c`, `d1f` | `x.get()` under `where(T <: (G1, G2))`, both declare `get` | accepted; one is picked silently (§8) |

Census (develop, std + src + tests + docs): `<:` 1,637 occurrences; witness form `(X <: Tr).` 99; tuple bounds 132; grouped function-trait bounds `<: (Fn(…) -> …)` 39; negative bounds `<: !Tr` 8. Every `where(...)` entry in the tree is a `<:` form. `?Sized` is a kind in the `:` slot, not a bound, so no spelling here touches it.

## 3. Is the subtype connotation a real cost?

1. **Behaviour: no.** A reader who assumes subsumption passes a value for a `Dyn`, uses the bound as a boolean, or bounds by a struct. Each is an error at `check`. The cost is one roundtrip, made longer because three of the errors carry no hint.
2. **In bound position the two readings give the same program.** Scala's `[T <: Ordered[T]]`, Julia's `where {T <: Real}` and Kotlin's `<T : Comparable<T>>` let the body use the bound's members on a `T`, which is all a Yo bound does. Subsumption is a fact about value positions, and Yo never writes `<:` there. Rust (`T: Trait`, `'a: 'b`, `trait A: B`) and Swift (`T: P`, `T: Base`) use one symbol for conformance and for real subtyping, and neither is known for confusion over it. "Bound" is Scala's name for `<:` in this position and Rust's name for the concept.
3. **The sources of the misreading are in the tree.** `docs/en-US/ALGEBRAIC_EFFECTS.md:302` and `docs/zh-CN/…:276` head a rule "Subtyping `fn <: ctl`"; `yo-design.instructions.md:197` writes `fn(T) -> R <: ctl(T) -> R`; `std/error.yo:277` repeats it. So Yo's docs use the glyph for a one-way coercion in prose and for "implements" in code. The compiler says `BK_SUBTYPE_OF`, `subtype-of.yo`, `evaluate_subtype_of`; an issue is titled "subtype-dispatch…".
4. **No measured confusion.** VERDICTS-84 found none in 587 transcripts. I could not rescan them (the read was denied to this agent).
5. **Conceded.** Scala, the one mainstream language with both relations, spells subtyping `<:` and "has an instance" `:`. Yo's `<:` is the first of the two glyphs with the second one's meaning. A reader who knows type theory will notice. That is a cost in first impressions, not in programs.

## 4. The design space

| Family | Languages | In Yo | Verdict |
| --- | --- | --- | --- |
| Annotation colon | Rust, Swift, Kotlin, C#, Mojo, Haxe, Python, Scala context bound | `where(T : Tr)` | closed by VERDICTS-84: `:` is the kind judgment |
| Subtype symbol or word | Scala and Julia `<:`, F# `:>`, Java/TS/Dart `extends`, Hack `as` | `T <: Tr` | today; every alternative here means subtyping more literally than `<:` |
| The trait applied as a predicate | Haskell and PureScript `Display t =>`, Lean `[Display T]`, Coq, Agda, C++ `requires Display<T>`, D `if (isInputRange!R)`, Scala `using Ord[T]` | `where(Display(T))` | no: `Eq(T)` already means `Rhs := T`. It needs traits that take `Self` as a parameter, a different trait system |
| Word infix | Carbon `where .E impls Printable`, Roc `where a implements Eq`, Ceylon `satisfies`, Nim `T is Concept` | `where(T impls Tr)` | no: Yo has no word operators (E0008, `g1a`); `impls` would be reserved and is a local name in `src/doc/builder.yo`; the witness needs a second word (Carbon's `as`) |
| Call predicate | Odin `where intrinsics.type_is_numeric(T)`, Zig comptime checks, C++ `std::derived_from<T, B>`, Verse `subtype(…)`, Clojure `(satisfies? P x)` | `where(impls(T, Tr))` | the runner-up (§7) |
| Juxtaposition | Go `[T Stringer]` | not expressible | no |
| None | Gleam, Hare, Elm | | nothing to borrow |

The rejected four, re-checked. `~`: type equality in Haskell, "underlying type" in Go, bitwise-not in Yo; wrong relation three times. `is`: "is-a" is the slogan of subtyping, so it worsens the problem it is meant to fix; it is a runtime test in Kotlin, C#, Swift and Python, and a word infix. `impl(T, Display)`: the registration; a bound on a marker trait would differ from `impl(T, Send())` by `()`. `Display(T)`: see the table. All four rejections hold. New sigils (`<~`, `:~`, `@`) have no prior at all, so a model can neither guess nor recognise them.

## 5. Ranking

Scores 1–5, higher is better. Unweighted.

| Candidate | Says what it means | Fits the grammar | One form, every position | Reads in a signature | Model-writable, diagnosable | Grep | Migration | Total |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A. `T <: Tr` (after §6: 3 in the first column) | 2 | 5 | 5 | 4 | 4 | 5 | 5 | 30 |
| B. `impls(T, A, B)` + witness `impl_of(T, Tr)` | 5 | 4 | 3 | 3 | 4 | 4 | 1 | 24 |
| C. `implements(T, A, B)` | 5 | 3 | 3 | 2 | 4 | 5 | 1 | 23 |
| D. `T impls Tr` (word infix) | 5 | 1 | 4 | 4 | 3 | 4 | 1 | 22 |
| E. `T : Tr` in `where` only | 2 | 3 | 2 | 5 | 4 | 2 | 1 | 19 |

Without the migration column A leads B 25 to 23. Why A, beyond the migration:

1. **A bound is a judgment, not a computation.** A signature states two things: `x : T` and `T <: Tr`. Calls compute values, and the computation already exists as `Type.impls`. A bound binds (`where(I <: Iterator(Item := A))` infers `A`), selects dispatch, and is what `Impl(Tr)` abbreviates. Spelled as a call it reads as a boolean condition and imports the Odin, Zig, D and C++ prior, where `where` takes any comptime `bool`: `where(impls(T, A) || impls(T, B))`, `where(size_of(T) > 4)`, `where(Type.impls(T, Tr))`.
2. **One spelling states the fact and uses it.** `(T <: Tr)` is the witness, a comptime value (`s1g`, `d2b`), and the compiler's comments call it that. B needs a second new name for it.
3. **Distance between spellings.** B gives five forms within a letter or a case of each other: `impl(T, Tr(...))`, `Impl(Tr)`, `impls(T, Tr)`, `Type.impls(T, Tr)`, `impl_of(T, Tr)`. A model's likeliest slip is between near spellings.
4. **What B fixes that A cannot:** the name; the forced grouping of a function-trait bound and the tuple that is not a tuple (171 sites); the last operator in the trait vocabulary. These are real. They do not outweigh 1–3 plus a 1,600-site, three-release change.

## 6. Decision 2: what removes the misreading

- **Name it.** In docs, diagnostics and the pack, `<:` is "the bound operator", read "implements". Rename `BK_SUBTYPE_OF`, `exprs/subtype-of.yo` and `evaluate_subtype_of` to `…IMPLEMENTS` / `implements.yo` (4 src files; add the row to the `AGENTS.md` old-names table). Source-only, no seed dependency.
- **Stop writing real subtyping with the glyph.** The four sites in §3.3 become "a `fn(T) -> R` is accepted where a `ctl(T) -> R` is expected, not the reverse". No prose uses `<:` for anything but "implements".
- **Three hints.**
  - E0601 when the given type implements every trait of the expected `Dyn(…)`: "`Circle` implements `Shape`, and a value becomes a `Dyn` only where it is written: `dyn(&c)`" (`dyn(Box.new(v))` for a box; `s1i` confirms both).
  - E1101, and a `cond` or `if` condition, when the value is a witness: "`Circle <: Shape` names the impl. The test is `Type.impls(Circle, Shape)`."
  - A coded error (E0603's family) when the right side is not a trait: "`<:` says a type implements a trait, and `Circle` is a struct. Yo has no subtyping between types; to take a `Circle`, write `x : &Circle`." When the left side is a trait: "A supertrait is declared in the trait: `where(Self <: Shape)`."
- **One table in the "Bounds" section** VERDICTS-84 §6 adds to `TRAITS.md` (both languages): require `where(T <: Tr)`; ask `Type.impls(T, Tr)`; select `(T <: Tr).m(a)`; abstract `x : Impl(Tr)`; erase `dyn(&x)` to `&Dyn(Tr)`. One sentence under it: "Yo has no subtyping. A bound never lets a `T` stand where a `Dyn(Tr)` is expected."
- `TYPE_REFLECTION.md` says `Type.impls` checks "a marker trait"; it answers for every trait (`i1`).
- Staging: all of it in VERDICTS-84's PR 2 (v0.2.81); the rename any time. It touches no std code.
- **What would change this.** VERDICTS-84's cold-start test, plus a count of the `s1` errors in real sessions. Or a decision to write real subtyping in code (`fn`/`ctl`, origins), which would want the glyph back.

## 7. If the maintainer overrules: `impls(...)`

Confidence 75% on the bound's grammar, 55% on the witness's name.

- **Bound.** A `where` entry is `impls(L, R1, R2, …)`. `L` is as today (a binder, `Self`, a projection, an application). Each `R` is a trait, an applied trait, a function trait with no grouping (`impls(F, Fn(x : A) -> B)`), or `!Tr`. The same form serves a function, a type constructor, supertraits (`where(impls(Self, Summary))`), associated types (`where(impls(Self.IntoIter, Iterator(Item := Self.Item)))`), an impl header and a derive. The argument order is `impl`'s and `derive`'s.
- **Not reserved.** `impls` is recognised as an entry's head inside `where(...)` only, so locals named `impls` keep working. Keep `where`: it is the anchor every model looks for.
- **Witness.** `impl_of(T, Tr).m(a)`, a builtin that evaluates to what `(T <: Tr)` evaluates to today. Not `impls(T, Tr).m(a)`: it reads as a `bool`.
- **Diagnostics**, one code (VERDICTS-84's E0624), each with a `yo fix`: `T <: Tr` and `T : Tr` in `where`; `(T <: Tr).m`; `where(impl(T, Tr))` ("that registers an impl; the bound is `impls`"); `where(Type.impls(T, Tr))` ("that is the test; the bound drops `Type.`"); `impls(Tr, T)` with the arguments swapped; `impls(T, Tr)` outside `where` ("the test is `Type.impls`, the impl is `impl_of`"); `impls(A) || impls(B)` ("a bound is not a boolean").
- **`yo fix`** is syntactic, since `<:` has no other meaning: inside `where(...)`, `L <: (A, B)` becomes `impls(L, A, B)` and a grouped right side loses its parentheses; elsewhere `(L <: R)` becomes `impl_of(L, R)`. Compiler-synthesised source (`_destructor_call_code`, the derive templates) and every diagnostic that quotes `<:` change by hand.
- **Staging.** Generation A in v0.2.83: the compiler accepts both; the tree still writes `<:`, because the v0.2.82 seed rejects the new form. Generation B in v0.2.84, after the seed bump: the sweep (1,637 occurrences on about 1,420 lines: about 1,540 bounds and 99 witnesses), `<:` becomes the E0624 case, docs in both languages, pack, instructions, cli goldens. Generation C in v0.2.85: delete the token, its reserved-operator entry and the old reader. VERDICTS-84's PR 1 and PR 2 ship first either way; their texts are reworded in B.

## 8. For the coordinator to file

1. **Two bounds that declare the same method: the call is accepted and one is picked silently** (`d1b`, `d1c`; `d1f` shows the pick does not follow the order written). The same call on the concrete type is E0616 (`d1d`, `d1e`). Suggested S2. I did not trace the rule or search every issue; `issues/retired/the-wrapper-payload-clash-is-not-reported-inside-a-generic-body.md` is a different clash.
2. S3: `Type.impls(i32, (Clone, Copy))` reports "Cannot store a type value in tuple" (`i1c`).
3. Docs: `TYPE_REFLECTION.md`'s "marker trait" wording (§6).

## 9. Not checked

- The session transcripts, and so any fresh count of subtype-shaped mistakes. No cold-start measurement.
- Vale's bound syntax. Carbon's `impls` and `(Class as Interface).Method(value)` and Roc's `implements` were read from their docs today; Carbon's binder spelling (`T:! I`) was not confirmed by that fetch.
- §7 is a specification. Nothing was prototyped, and I did not check how the formatter wraps a long `impls(...)` entry.
- Whether a hint on E0601 can tell "implements every trait of the `Dyn`" cheaply at the point the error is raised.
