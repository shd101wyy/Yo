# VERDICTS-84 — the trait bound stays `<:`; a bare trait never follows `:`; the wrong spellings become coded errors at definition (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: origin/develop `fc89e3195`, read only. Probes in `v84-probes/` (`MEASURED.txt`, `run.sh`, `out/`), run with the `v0280-p12` worktree's binary (v0.2.79 + develop; the parser, `evaluator/types/{function,trait}.yo` and `exprs/subtype-of.yo` equal develop's). `ToString` stands in for `Display`, which is not on develop yet. Nothing in a repository was edited and no issue was filed.

## 1. Headline

- **Decision 1: keep `<:`. Do not adopt `:`.** Confidence 80%. Yo writes the kind (`generic(T : Type)`), so `:` on a type binder is already the typing judgment. The languages that spell a bound `T: Trait` never write the kind; the ones that write `(T : Type)` keep constraints out of `:` (§3).
- **Decision 2: one rule, two new codes.** A bare trait never follows an annotation `:`. A trait in a type binder's slot or a `:` in `where(...)` is E0624; a trait as a value's type is E0625. Both fire at definition, and `yo fix` rewrites the unambiguous ones (§4). Confidence 90% on the shape, 75% on the numbering.
- **Decision 3: no migration and no seed staging.** Two diagnostics PRs, neither touching std. The first is small and can land in v0.2.80 (§5). Confidence 85%.
- **A colon-spelled bound is silently dropped on an impl and on a derive today** (`c1`, `c3`). `impl(generic(T : Type), where(T : T1), W(T), Marker())` registers an unbounded impl: `W(i32)` passes `where(X <: Marker)` though `i32` has no `T1` impl. The `<:` control is E0602. With `Send` as the trait, `Holder(Rc(i32))` is `Send` (`d1`, `e1`).
- **Outside the question, and it touches v0.2.80's safety claim: the `AllowUnsafe` gate on a manual `Send` impl is not applied to a generic impl header.** A file with no pragma writes `impl(generic(T : Type), Holder(T), Send());` and moves an `Rc(i32)` clone into `Thread(unit).spawn` (`e4`, check rc=0; without the impl it is E0602; the concrete `impl(H2, Send())` is rejected, `e3`). I ran `check` only, not the race itself, and did not trace why the gate at `values/impl.yo:6373–6404` is skipped.

## 2. Measured

| Probe | Spelling | Today |
| --- | --- | --- |
| `a1` | `where(T : Eq(T))`, fn never called | accepted, silent |
| `a2`, `a13` | the same, called (also `T: ToString`) | uncoded, at the call: `Expected constraint in the form "T <: Trait" …` |
| `b9`, `c1`, `d1`, `e1` | `where(T : Tr)` on an impl header | accepted; **the bound is dropped** |
| `c3` | `where(T : Clone)` on a derive | bound dropped; E0610 inside auto-generated code |
| `a9`, `c4`, `c2` | `where(Self : Sup)`, `where(Self.Iter : …)`, a type constructor's | uncoded, at definition |
| `a5`, `a7`, `b8` | `generic(T : ToString)`, `comptime(T) : T1` | uncoded, at definition; 12 lines naming `<:`, its example has an unbalanced paren |
| `a3` | `generic(T : Eq)` | uncoded: `(3) Failed to evaluate type expression: Eq` |
| `a4` | `where(T <: Eq)` | uncoded: `Expected trait type for right-hand side of where clause constraint.` `Eq` is `Eq(Rhs)`; the text does not say so |
| `b4`, `f2` | `generic(T : (T1, T2))`, `generic(T <: T1)` | uncoded: `Cannot store a type value in tuple…`; `Expected a label for function parameter` |
| `a6`, `b11`, `f4` | `a : T1`, `a : &T1` (a value) | uncoded: `Parameter marked as runtime but type is not available at runtime: T1`; no mention of `Impl` |
| `b7`, `b3`, `a12` | `(x : T1) = v`, `(T : T1);`, `(P : T1).get(&p)` | uncoded: `Expected "comptime" for compile-time known value binding: T1` |
| `f3`, `b6` | `struct(v : T1)`, `trait(Item : ToString, …)` | accepted, silent |
| `a8`, `a10` | `T <: A + B`, `F <: Fn(x : i32) -> i32` | E0003 near `<:`, no hint |
| `a11` | `(T <: T2).get(a)`, `(P <: T1).get(&p)` | works; prints `2 1` |
| `b1` | `T2.get(a)` | check passes, C does not compile (filed 2026-11-11) |

Census (`git grep`, develop): `<:` 589 std, 238 src, 437 tests, 157 docs. The expression form `(X <: Tr).m` is 99 of them. A `where` whose left side is `Self` (95), a projection (9) or an application (5) cannot move into a binder. No `where(L : R)` exists in std, src, tests, docs, the pack or `.github` (a scan over balanced `where(...)` groups). In 587 session transcripts under the project directory, the where-clause error text appears only as source or emitted C: no agent hit it before this consultation.

## 3. Decision 1: `<:` stays

Reasons, strongest first:

1. **The kind slot is taken.** A type binder's `:` already takes `Type`, `Type.Struct`, `?Sized`, a constructor kind `(fn(comptime(T) : Type) -> comptime(Type))` and `Trait` (`comptime(marker) : Trait`). With `:` as the bound, `generic(M : Trait)` ("M is a trait") and `generic(T : Clone)` ("T implements Clone") share one slot and differ only in what the right side evaluates to. `generic(T : Type), where(T : Display)` gives `T` two types. Rust, Swift, Kotlin, C# and Scala's context bound never write the kind. Lean, Idris, Agda and Coq do write `(T : Type)`, and all four keep class constraints out of `:`.
2. **`<:` allows a uniform rule; `:` does not.** With `<:`, a trait reaches a signature through exactly three forms: `T <: Tr`, `Impl(Tr)`, `Dyn(Tr)`. With `:`, `generic(T : Display)` is legal and `item : Display` two tokens later is an error. That second shape is also a strong prior (Swift, Go, TypeScript, Java), so the prior argument cuts both ways.
3. **The bound and the impl selection are one operator.** `(T <: T2).get(a)` selects `T2`'s impl; `derive` generates it and E0616's help names it. `(P : T1)` is a declaration today (`a12`, `b3`), so `:` cannot take that over. The result would be two operators for one relation, or a third spelling. The plain `T2.get(a)` does not compile (`b1`).
4. **`:` inside an argument list is `label : value`** (named arguments, records, construction, impl members). `where(T : Display)` parses as a labeled argument, so every AST walker that reads labels needs a `where` exception. `<: Send` is one grep for every `Send` bound; `: Send` is not.
5. **`T : (A, B)` puts a tuple where a type is read.** After a `:`, `(A, B)` is already an error ("Cannot store a type value in tuple", `b4`); the tuple type is `Tuple(A, B)`.
6. **The fold `generic(T : Display)` is a second spelling.** `where` must stay for the 109 `Self`, projection and application bounds, for `!Trait` and for supertraits. Every single-binder bound would then have two forms that `yo fmt` cannot canonicalize. `generic(T <: Display)` gives the same fold without touching `:`, and I decline it for the same reason.
7. **The prior is real but its cost is unmeasured and small.** Zero occurrences in 587 transcripts (agents with the instruction files loaded; a pack-only cold start is not measured). `where {T <: Real}` is Julia's spelling and `[T <: Bound]` Scala's, so models know the form. Once E0624 carries a `yo fix` rewrite, a wrong first draft costs one roundtrip. That buys most of the benefit for two PRs, against a 1,340-site sweep over two releases.
8. **Conceded: `<:` is not subtyping in Yo.** Fix the name. Docs read it "implements"; `BK_SUBTYPE_OF` and `subtype-of.yo` can be renamed later (internal, optional).

**The rule.**
- `L <: R` says type `L` implements trait `R`. `L` is a binder, `Self`, a projection `Self.X` or an application `F(A)`. `R` is a trait, an applied trait (`Eq(T)`, `Iterator(Item := A)`), a grouped `(Fn(x : A) -> B)`, `!Tr`, or in `where` a tuple `(A, B)`.
- It is written in `where(...)` of a function, a type constructor, a `trait(...)` (supertraits, associated-type bounds), an `impl` and a `derive`; and as the expression `(T <: Tr)`, the impl used as a namespace.
- A type binder's `:` takes a kind and nothing else. A value's `:` takes a type: `Impl(Tr)`, `&Dyn(Tr)`, `Box(Dyn(Tr))`, never `Tr`.

**What would change this.** After §4 ships, measure a cold start: a pack-only prompt, 50 or more generated programs that need a bound. Reopen if more than 10% of first drafts spell `:` and the fix does not converge in one roundtrip.

**If the maintainer overrules.** Take `:` in `where(...)` only (C#'s `where T : I`): the kind slot unchanged, no fold, the tuple for several bounds, and `(T <: Tr)` kept for impl selection. It answers reasons 1 and 6 only. Staging: Generation A in v0.2.83 (both accepted), B in v0.2.84 (`yo fix` sweep of about 1,240 sites, `<:` in `where` becomes the E0624 case), C deletes the old path.

## 4. Decision 2: the diagnostics

One check on the **form** of every `where` entry, run where the clause is first read (function type, type constructor, trait body, impl header, derive), before any reader filters on `<:`. Today `prepare_where_clause_variables` (`types/function.yo:3900`) and the impl reader (`values/impl.yo:5338`) skip a non-`<:` entry without a word.

| Site | Code and text | `yo fix` |
| --- | --- | --- |
| `where(T : Tr)`, any of the five clauses | **E0624** A trait bound is written `T <: Tr`. `:` gives a name its type or kind; `<:` says a type implements a trait. | `:` → `<:` (syntactic; `where` takes no labels) |
| `generic(T : Tr)`, `comptime(T) : Tr` | **E0624** `Tr` is a trait, not a kind. Write `generic(T : Type)` and the bound `where(T <: Tr)`. | both edits; the bound joins an existing `where` |
| `generic(T : (A, B))`, `generic(T <: Tr)` | **E0624**, the same text with `where(T <: (A, B))` | both edits |
| `generic(T : Eq)` | **E0624** `Eq` is a trait constructor, not a kind. Write `generic(T : Type)` and `where(T <: Eq(T))`. | none (the argument is the author's) |
| `trait(Item : Tr, …)` | **E0624** An associated type is declared `Item : Type`; its bound is `where(Self.Item <: Tr)`. | both edits |
| `a : Tr`, `a : &Tr`, `(x : Tr) = v`, `struct(v : Tr)`, `-> Tr` | **E0625** `Tr` is a trait, not a type. A value of one implementing type is `a : Impl(Tr)`; a value whose type is chosen at run time is `a : &Dyn(Tr)` or `Box(Dyn(Tr))`. | none (three candidates) |
| `where(T <: Eq)` | **E0603** `Eq` takes one type argument (`Rhs`) and none was given: `T <: Eq(T)`. | none |
| `T <: A + B` | E0003 hint: several bounds are a tuple, `T <: (A, B)`. | none (does not parse) |
| `F <: Fn(x : A) -> B` | E0003 hint: group the function trait, `F <: (Fn(x : A) -> B)`. | none |

E0624 and E0625 are the next free E06xx on develop `fc89e3195` (E0623 is the Deref code); take whatever is free at merge. Each needs its registry entry in English and Chinese with a before/after pair. Use `Clone` or `Hash` in the examples, so the Display rename does not touch them.

## 5. Decision 3: staging

- **PR 1, the form check.** E0624 for the first row, at all five clause readers. It closes the three silent accepts (`a1`, `c1`/`d1`/`e1`, `c3`). Its tests fit an existing file (`tests/where-clause-fn-inference.test.yo` or `tests/negative-impl.test.yo`); a new test file needs the maintainer's word. No std change and no seed dependency: the tree spells the form nowhere, so the seed-built stage 1 and the fixpoint see no new error. It fits **v0.2.80** if a develop battery runs on it before the cut (forecast 11-28 to 12-02); otherwise it is the first PR of v0.2.81.
- **PR 2, the rest of the table** (binder and value sites, E0603, the E0003 hints, the `yo fix` rewrites, `yo explain`, docs). v0.2.81. It touches `types/function.yo`, the registry and the parser's hint table, not std, so it stays clear of the Display/Debug rename and the dup/drop deletion. It needs a `scripts/cli-diff-test.sh` run (diagnostics text).
- No Generation B or C exists for this verdict. Nothing is added to v0.2.82 or v0.2.83.

## 6. Decision 4: docs, pack, instructions

Confidence 90%.

- `pack/context.md`, after the `describe` example: one bullet. "A bound is `where(T <: Tr)`, several `T <: (A, B)`; read it 'implements'. A name's `:` takes a type or a kind, never a trait: `x : Impl(Tr)`, `x : &Dyn(Tr)`. Rust's `T: A + B` is `generic(T : Type), where(T <: (A, B))`."
- `yo-syntax.instructions.md`, "Generics and traits": the rule of §3 and the list of kinds a binder's `:` accepts. Line 814 writes `where(F <: Fn(..) -> R)`, which is E0003 (`a10`); write the grouped form.
- `docs/en-US/TRAITS.md` and `docs/zh-CN/`: a short "Bounds" section (implements, no subtyping, `dyn(...)` is explicit, kinds against bounds). Line 137 shows `impl(generic(T), …)`; a kind-less binder is rejected on a function (`f1`), so check that line on an impl.
- `plans/reference/OPERATOR_SET_AND_PRECEDENCE.md`: the `<:` row reads "implements: trait bound and impl selection".
- `yo explain E0624`, `E0625`; the `AGENTS.md` old-names table needs no row.

## 7. For the coordinator to file

Reproducers are in `v84-probes/`; I filed nothing.

1. **A `where` entry that is not `L <: R` is skipped without a diagnostic** on an impl, a derive and an uncalled function (`c1`, `c3`, `a1`). Suggested S1 for the impl case: the bound the author wrote is not applied, and nothing says so. PR 1 fixes it.
2. **The `AllowUnsafe` gate on a manual `Send`/`Sync` impl is skipped for a generic impl header** (`e2`, `e4`; concrete control `e3`). Suggested S1. It bears on v0.2.80's safety claim and is independent of this question.
3. S3: a struct field or a trait member typed by a bare trait is accepted (`f3`, `b6`). PR 2.
4. S3: `idt(generic(T : i32), i32(3))` reports E0601 "it is unit from the explicit generic(...) argument" (`b2`).

## 8. Not checked

- No cold-start measurement of what a model writes from the pack alone. Reason 7 rests on local transcripts and on which languages spell `<:`.
- `e4` is a `check` result. I did not build or run it, and did not search every issue for an existing report of item 2 (a grep on "Manual 'impl" and "Send()" found none).
- The `yo fix` rewrites are specified, not prototyped. I did not read how `src/main.yo` registers a fix that needs evaluator knowledge (the E0616 rewrite is the precedent).
- Whether `c2` fires at the constructor's definition or at its first application.

## Adoption (2026-11-25 21:33, maintainer + coordinator)
ADOPTED: keep `<:` for trait bounds; ':' is not adopted. PR 1 (definition-time form check at the five where readers) and the generic-impl Send gate fix go to lane bound-s1, v0.2.80 if a develop battery covers them before the cut, else first in v0.2.81. PR 2 (E0625, E0603 naming Eq(T), E0003 hints, docs/pack "Bounds" section, the operator plan's <: row reads "implements", and fixing the ungrouped Fn example at yo-syntax.instructions.md:814) goes to v0.2.81.
