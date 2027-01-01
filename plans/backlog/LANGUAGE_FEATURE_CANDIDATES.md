# Language feature candidates (2026-10-08)

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** §5 is closed: trait-method contracts landed (V6 task 1, #685). N13 is closed: the `entry` question found a library answer (the stored-loan `HashMapEntry`, built in v0.2.91). N5 and N9 are built in part (containers and tuples up to four, and integer `TryFrom`/`TryInto`: #2541), and the rest of §2, §4, §6 and §8 is not built. The samples in §2, §4 and §6 use `imm(a)` and `mut(p)` modes: read `a : &T` and `p : &mut T`. §9 is new: it holds the open candidates of six catalogues archived today.
>
> **Trued 2026-11-07 (plans audit after VBD):** Status: BACKLOG — four live candidates (§2 SIMD, §4 rest/prefix patterns, §5 V6 sequencing, §6 Soa). Superseded in part 2026-11-07: §1 is BORROW_CHECKER_COMPLETENESS P6 (scoped threads), §3 is decision 43 + FnMut (N1f/G1) + G2 cursors + P7; §0 rows 'FnMut' and 'lifetimes or borrow types' are retracted.

**Status: BACKLOG — six candidates, none adopted.** Proposed 2026-10-08 in a
design conversation with the maintainer ("what other language features would
you suggest?", then SoA), the same session as
[`RUST_REFERENCE_PATTERNS.md`](../archive/RUST_REFERENCE_PATTERNS.md) and
[`CODEGEN_PERFORMANCE.md`](CODEGEN_PERFORMANCE.md). Every candidate was
checked against what exists in `std/`/`src/`, what is already designed in a
plan, and what the maintainer has ruled out; the checks are cited per item.
Nothing here drives a phase. A candidate leaves this file only by becoming
its own plan.

## 0. The filter, and the standing rejections

A candidate must fit the house philosophy, which is also the LLM-era bet
(`plans/ROADMAP.md` "Positioning"): **explicit over inferred, locally
checkable over whole-program, visible costs, one canonical spelling**.
Features whose value comes from hiding work (implicit conversion chains,
inference puzzles, hidden aliasing) are out even when they are ergonomic.

Rejected again here, per standing rulings — do not re-propose:

| Feature | Where it was rejected |
| --- | --- |
| order-free named arguments | `plans/archive/LLM_AUTHORING_AUDIT_2026-09-19.md` §1 (2026-09-19, final) |
| integer-literal inference through bindings | same, §1 (final) |
| a third closure call trait (`FnMut`) | `plans/reference/VALUES_AND_OWNERSHIP.md` decision 37 — `mut` captures cover it |
| `Pin` | `plans/reference/VALUES_AND_OWNERSHIP.md` decision 40 |
| operator precedence / overloading | `plans/reference/OPERATOR_SET_AND_PRECEDENCE.md`, `plans/reference/FUNCTION_OVERLOADING_POLICY.md` |
| lifetimes or borrow types | `plans/ROADMAP.md` non-goals; `plans/reference/VALUES_AND_OWNERSHIP.md` decision 30 |

## 1. Scoped parallel iteration — the std layer the machinery already built for

**What.** A user-facing parallel-map/join API: `xs.par_map(body)` and a
two-way `par_join`, with the bodies `Sync`-bounded and checked by the
compiler — rayon's ergonomics as std, spelled in Yo's modes.

**The ground, checked 2026-10-08.** The prerequisites all landed with the VBD
`Send`/`Sync` split (#1254, #1268): `Sync`-bounded closure slots are enforced
(D1's reach walk covers them — decision 38 E calls exactly this "a
prerequisite of any scoped parallel API"), D1–D9 data-race soundness holds
with a standing TSan proof (`plans/reference/PARALLELISM_RULES.md`), the lowering
runtime exists (`src/codegen/parallelism/`), and `ThreadPool` is in
`std/thread.yo`. What does not exist anywhere: `par_map`/`par_for`/a scoped
fork (verified by grep; `std/thread.yo` has no scoped spawn).

```yo
// sketches; nothing is adopted
totals := xs.par_map(v => v.score); // body slot: Impl(Fn(imm(v) : T) -> R, Sync)
(a, b) := par_join(() => crunch(&left), () => crunch(&right));
```

**Why it fits.** In Rust this is a third-party crate with
`IntoParallelIterator` trait gymnastics; in Yo it is std, proved by the same
`Sync` bounds `yo check` already verifies, with the sharing visible in the
signature. It is the one domain where Yo can be *more* ergonomic than Rust
without giving up explicitness.

**Open question (the honest semantic difference).** Rayon *borrows* the
collection it iterates; Yo borrows are never `Send` (decision 38 E), so a
Rust-shaped scoped-thread API over stack locals is impossible by design. The
Yo shapes are: `Arc(ArrayList(T))` read-only sharing (already legal,
`plans/archive/VALUES_BY_DEFAULT.md` §3.8), or owned chunks moved in and results joined.
Whether that covers rayon's real workloads — or whether the answer needs the
borrow-mode machinery of §3 — is the design question, and it should be
answered with workload examples before an API is chosen.

## 2. A portable SIMD layer — `std/simd`

> **Scheduled 2027-01-01 in theme 5 of [`SERIES_0_3`](SERIES_0_3.md), after the range pass**
> ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §B3; registry: `VERDICTS-142.simd`). The first step is one kernel of std, measured
> against clang's own vectors; `f16` is two conversions and no type, and vector and matrix math is a package's.
> The wait below ended with v0.2.99.
>
> **Waited for one code generator** (maintainer, 2026-12-28; registry:
> `LANGUAGE_FEATURE_CANDIDATES.simd-waits`): no work on `std/simd`, a library
> version included, before v0.2.99 deletes the old C emitter, so that a vector
> type is lowered once, into YIR. The four riders MJ27 to MJ30
> ([`MOJO_ADOPTION_CANDIDATES`](MOJO_ADOPTION_CANDIDATES.md)) are read then. It is
> not a way to a faster compiler: in a profile of `check src/main.yo` of the same
> day, lexing is 0.9%, parsing 1.3% and SipHash 0.6% of the samples.

**What.** Fixed vector types (`f32x4`, `i32x8`, …) with the arithmetic
operators, lanes, loads/stores, lowering to clang/gcc vector extensions.

**The ground.** Nothing in `std/` or `src/codegen/` touches vectors today
(verified 2026-10-08; the C compilers Yo drives — clang, gcc, zig cc — all
support `__attribute__((vector_size))`, and emscripten lowers it to wasm
SIMD). The existing escape hatches (inline asm, `ptr()` under the pragma)
cover the corners this would not.

```yo
// sketch; the emitted C is float __attribute__((vector_size(16)))
{ f32x4 } :: import("std/simd");
dot :: (fn(imm(a) : f32x4, imm(b) : f32x4) -> f32)((a * b).sum()));
```

**Why it fits.** A language claiming C-comparable speed needs an answer for
the code that most needs it (kernels, codecs, hashing, crypto — all already
in `std/`), and Rust's `std::simd` is still nightly. The cost is visible in
the type, the C stays readable, and it composes with
`CODEGEN_PERFORMANCE.md` CP1a: SIMD where you spell it, autovectorization
(`restrict`-unlocked) where you do not.

**Open questions.** The target matrix (every supported triple must either
lower the extension or take a scalar fallback path); whether lanes/extract
are methods, operators, or builtins; the `--sanitize` interplay.

## 3. Pre-design the stateful call and borrow-mode fields — treat the parked trigger as *when*, not *if*

**What.** Not the feature now — the design note now. Decision 37 already
sketches "the planned addition, if it is ever made" (a `mut(self)` closure
call) and decision 39 parks "borrow-mode struct fields" beside it, with one
shared trigger: lazy adapter chains over borrowed containers proving common
enough. The prediction recorded here: **that trigger will fire**, because
agents and Rust-trained writers reflexively produce `xs.map(...).filter(...)`
chains, and today's answers ("write the loop", or `xs.clone().into_iter()`)
are the weakest rows of `RUST_REFERENCE_PATTERNS.md` §5.

**The candidate.** Promote those two paragraphs into their own designed
backlog doc — the way `SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md` answered
`plans/backlog/SAFE_MODE.md` §8 — settling the shape (`struct(imm(xs) : ArrayList(T),
i : usize)` with `next(mut(self)) -> imm(T)`), the escape rules it reuses
(decision 38 A's structural second-classness was practically built for it),
and the trigger's measurement. Then adoption, when it comes, is a review
away instead of a campaign.

**Why it fits.** It is the first dividend of the VBD machinery rather than a
fight against it, and it retires the largest ergonomic gap the value-semantics
model created.

## 4. Rest and prefix patterns with second-class bindings

**What.** Array rest patterns and string-prefix patterns in `match`, where
the tail binding is a **borrow** (decision 26's binding modes), never a
storable view.

**The ground.** The `Pattern` IR has nested, literal, or, string, range,
guard, `:=`, tuple/struct and `Box` patterns
(`plans/reference/MATCH_PATTERN_MATCHING.md`); rest and prefix shapes are absent.
Fixed `Array(T, N)` makes array rest patterns exact — Rust needed const
generics for this; Yo's comptime value parameters already have it.

```yo ignore
// sketch; array rest is exact on Array(T, N), and `rest` binds as imm
match(&xs, .Some([first, ...rest]) => f(&first, &rest), .None => ());
// a str prefix pattern ("GET " then the remainder) — the spelling is the
// open question; the remainder would bind as a borrow of the scrutinee
```

**Why it fits.** The lexer-shaped code that `RUST_REFERENCE_PATTERNS.md`
§2.1 writes with manual index arithmetic gets its pattern form back, and the
feature *exercises* the new borrow machinery (a binding that borrows, lives
for its arm, and cannot be stored — decision 38 A) instead of fighting it.

**Open questions.** The prefix spelling (a candidate token must not collide
with `+`/`++`-free operator set); exhaustiveness — the usefulness lattice
needs a rest node beside the interval and string nodes; `ArrayList` has no
fixed shape, so rest patterns are `Array(T, N)`-only by exactness.

## 5. Trait-method contracts — a prioritization, not a new feature

**Closed 2026-12-22: landed (FORMAL_VERIFICATION V6 task 1, #685).** The text below is the record.

**The ground, checked.** This is already designed and queued:
`plans/backlog/FORMAL_VERIFICATION.md` Phase V6 ("Traits, generics, refinements")
carries trait-method contract tables with a named hook
(`register_trait_method_contracts`,
`src/evaluator/values/type_trait_methods.yo`), and type-level laws already
landed (B0–B1, `plans/archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`). **The
candidate recorded here is only sequencing**: pull V6 forward in the FV
queue relative to later phases, because it is the roadmap's own stated
differentiator ("humane verified systems programming",
`plans/ROADMAP.md` Positioning) and it closes contracts at the abstraction
boundary — where most real contracts live and where `Dyn(Trait)` dispatch is
currently unverifiable. It is also the item on this list no other systems
language has.

## 6. `Soa(T)` — a comptime-generated columnar container (std, not a keyword)

**What.** Structure-of-arrays storage generated at compile time from an
element struct's fields — the Zig `std.MultiArrayList` model — not a
Jai-style `SOA[]` layout keyword and not an automatic compiler transform
(both hide layout; a hidden transform breaks the readable-C identity and
pointer reasoning). The columns are public fields; the wrapper owns exactly
the operations that must stay consistent.

**The ground, checked 2026-10-08.** The reflection surface exposes struct
fields (`TypeInfo`'s `fields : ComptimeList(TypeFieldInfo)`,
`plans/reference/TYPE_REFLECTION.md`), and the derive system is precedent
for comptime codegen over fields — the container is writable today with no
language change. The place machinery its row access needs arrives with V2b
(below).

```yo
// sketch
Particle :: struct(x : f32, y : f32, vx : f32, vy : f32, alive : bool);
parts : Soa(Particle); // one column ArrayList per field
parts.push(Particle(...)); // scatters into the columns
parts.with(i, mut(p) => {
  p.vx = (p.vx + ax);
}); // a row: sibling element places of one root
for(parts.vx, mut(v) => { ... }); // the hot loop: a flat, contiguous column
```

**Why it fits — three convergences.**

- **A row is sibling places, not a new borrow kind.** A row *looks* like a
  multi-root borrow (one logical entity spread across N buffers), but the
  container is one value root and its columns are sibling fields, so
  decision 18's sibling rule already gives `with(i, …)` the right
  exclusivity: two fields of one row coexist; two borrows into one column
  conflict. Zero new language rules — a VBD dividend (it needs V2b's
  element places, decision 18's `mut(e) := xs(i)`).
- **It is where this file's other items meet.** The arena shape of
  `RUST_REFERENCE_PATTERNS.md` §4.1 (`usize` ids) is half an ECS by
  construction; candidate 2's `std/simd` eats contiguous columns directly;
  `CODEGEN_PERFORMANCE.md` CP1a's `restrict` loves single-column loops;
  candidate 1's parallel iteration splits cleanly over column index ranges.
- **The verifier can own the invariant.** What hand-rolled SoA corrupts is
  the length invariant (`len` equal across columns). The wrapper's methods
  maintain it, and a field-equality invariant over a struct is `std/spec`
  territory — a *verified* `Soa(T)` is something neither Rust's `soa_derive`
  nor Jai's `SOA` offers, and a small flagship for the roadmap's "humane
  verified systems programming".

**Design notes.** Column access is the generated field itself (`parts.vx`
*is* the column — public, so the cost shape stays visible); row iteration
lowers to a hoisted walk like `CODEGEN_PERFORMANCE.md` CP2b's (one bounds
check hoisted per loop, not N per row — safe-mode per-column checks would
otherwise eat the cache win); deletion is swap-back across every column, in
the wrapper, once. ECS proper (archetypes, sparse sets, queries) is a
package on top of `Soa(T)` + indices + `Sync` iteration, not std — Bevy and
flecs are libraries in Rust too.

**Perf honesty.** SoA wins where hot loops touch few fields across many
entities (2–10× in the ISPC/Jai literature) and loses on random
whole-entity access and scatter-heavy insert; public columns keep that
trade visible rather than hidden in a transform.

**Open questions.** Whether v1 ships minimal (`push`/`with`/`len`/columns)
or with `sort_by`/gather helpers; the interaction with candidate 4 (a
gathered row is a normal struct value once copied out, so patterns compose);
whether the verifier invariant lands with the container or after it.

## 7. Maintenance

This file is the parking lot. A candidate that is adopted becomes its own
plan (active or backlog with a design), and its line here turns into the
pointer. A candidate rejected gets its reason recorded in §0's table so it
is not re-proposed. Re-verify each item's "ground" section before acting:
the tree moves fast (item 5's "gap" was already a designed phase when
checked — the reason every claim here carries its citation).

## 8. 2026-12-16 gap audit (Fable)

**Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot in §8.1 written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change. [`ROADMAP`](../ROADMAP.md) says where each of N1 to N16 is placed, and which are unscheduled.

**Status: BACKLOG — sixteen candidates, none adopted.** The design advisor's answer to the maintainer's 2026-12-16 question, "what other language feature not in backlog would you suggest to bring to Yo?", as an audit of the tree at `92858b5c8` (v0.2.90 release candidate): `~/Workspace/Yo-wt/v0273/fable/AUDIT-2026-12-16-language-feature-gaps.md` (the probes were `yo check` runs, not committed). Labels in that audit: *measured* (a probe or a count), *read* (a tree path), *Judgment*. Nothing here drives a phase; a candidate leaves this file only by becoming its own plan, and no separate plan doc is written for N1 to N3 until the maintainer adopts them.

**The finding in brief.** The backlog is close to saturated: thirteen catalogues (Rust, Zig, Jai, Kotlin, Effect, F\*, Aeneas and Verus, Lean, goose, Anneal, Dafny, logic programming, Ada/SPARK) already cover most of what the audit would have named, and the languages not catalogued before (Swift, OCaml/F#, Haskell, Scala 3, Go, C#, Koka/Effekt/Unison, Mojo, Vale, Hylo, Austral, Pony) mostly repeat what Yo has or has refused. What survives from them: Austral's linear types and capability security, F#'s units of measure, Haskell's typed holes, and the orphan rule Rust and Haskell learned they needed. Thirteen candidates are in no plan; N9 restates a stalled backlog item, and N14 and N16 reopen something refused in passing.

Rulings the audit respected: VERDICTS-120 keeps `for`; verification overhead does not gate a feature (`DEFAULT_ON_VERIFICATION.D16`); the language is never frozen (`AGENTS.never-freeze`), so every slot is an order of work.

### 8.1 The candidates, in the audit's rank order

Ranks 1 to 10 are the audit's top ten; N11 to N16 are unranked. "Slot" is the audit's.

| Rank | Id | Candidate | Source | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- |
| 1 | N1 | **Contracts for closures** (higher-order verification): a callback's contract as spec terms `pre(f, args)` and `post(f, args, r)`, plus unfolding a literal into a transparent combinator | Verus (`f.requires`, `f.ensures`), Dafny, Prusti | Adopt into the backlog as a design doc | design doc 0.3.x; build 0.4 (PD stage C) |
| 2 | N2 | **A package boundary**: a public-module list in `yo.toml`, and an orphan rule for library packages | Rust, Haskell, Go `internal/`, Kotlin `internal`, Swift `package` | Adopt into the backlog; decide before the registry. Question: [`issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md`](../../issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md) | decide 0.3.x; land before the registry |
| 3 | N3 | **Must-consume (linear) types**: a `MustConsume` marker, E0938's rule generalized | Austral, Vale ("Higher RAII"), ATS, Linear Haskell | Investigate (reopens two rejections). Question: [`issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md`](../../issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md) | investigate 0.3.x; 0.4 |
| 4 | N5 | **Structural trait coverage**: `Debug`, `Eq`, `Ord`, `Hash` for tuples and std containers; tuples need a compiler builtin | Rust (macro-stamped tuple impls), Swift (variadic generics), Haskell | Adopt. Issues: [`derive Debug`](../../issues/fixed/2026-12-16-derive-debug-fails-for-a-field-of-option-result-array-slice-or-collection-type.md), [`tuples`](../../issues/fixed/2026-12-16-tuples-implement-no-eq-ord-hash-default-or-debug.md), [`containers and bool`](../../issues/fixed/2026-12-16-std-containers-and-bool-lack-eq-ord-hash-and-default-impls.md), [`tuple E0601`](../../issues/fixed/2026-12-16-a-tuple-comparison-without-an-eq-impl-is-e0601-expected-bool-given-unit.md) | containers and tuples of 2 to 4: built in v0.2.91 (std filler); [tuples of 5 or more](../../issues/2026-12-17-a-tuple-of-five-or-more-elements-implements-no-eq-ord-hash-default-or-debug.md): a builtin, 0.3.1 |
| 5 | N9 | **Checked narrowing**: `TryFrom` for integers, `x.narrow(T)`, `x.truncate(T)`, and a ruling on whether `T(x)` traps | Ada, Swift (`Int8(x)` traps), Zig (`@intCast` against `@truncate`) | Adopt the methods; file the question. Issue: [`TryFrom`](../../issues/fixed/2026-12-16-integer-types-have-no-tryfrom-or-tryinto-impl.md); question: [`issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md`](../../issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md) | `TryFrom`/`TryInto` built in v0.2.91 (std filler); methods 0.3.1; ruling before 0.4 |
| 6 | N4 | **Typed holes**: `todo()` reports the expected type and the in-scope values that fit, as JSON | Haskell, Idris, Lean (`?_`, `exact?`) | Adopt into the backlog, as a rider on RUST L4 (`todo()`). The E0401 help for `_` is noted on [`the did-you-mean issue`](../../issues/2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md) | 0.3.x, with L4 |
| 7 | N6 | **Computed generic values in user type constructors** and `impl` headers: `Q(M + usize(1))` | F# units of measure, Rust `generic_const_exprs`, C++ | Adopt the fix; `std/units` as its proof. Issue: [`computed generic value`](../../issues/2026-12-16-a-user-type-constructor-rejects-a-computed-generic-value.md) | 0.3.x |
| 8 | N7 | **A restricted `Io`** (capability attenuation: `io.restrict(...)`) | Austral, Pony (`AmbientAuth` to `TCPAuth`), WASI | Investigate as an EX-3 rider | 0.3.3 to 0.4 |
| 9 | N8 | **Tests that expect a trap** (`expect_panic`) | Rust `#[should_panic]`, GoogleTest death tests, Zig `expectPanic` proposals | Adopt into the backlog | 0.3.x |
| 10 | N10 | **A static stack bound**: `yo stack-report --max N`, with ADA's `--deny recursion` | SPARK/GNATstack, Zig proposals, `-fstack-usage` | Investigate | 0.4 |
| - | N11 | `Secret(T)` and constant-time discipline | HACL\*/Low\*, Jasmin, Rust `subtle`/`zeroize` | Investigate | 0.5+ |
| - | N12 | Lock ranks (deadlock freedom) | Verus/IronSync, Clang thread-safety, lock-level types | Investigate, after N1 | 0.5+ |
| - | N13 | Scoped projections with an epilogue (**closed 2026-12-22**: the `entry` question found a library answer, the stored-loan `HashMapEntry` built in v0.2.91) | Hylo subscripts, Swift `_read`/`_modify` | Investigate only if the `entry` question (`issues/fixed/hashmap-entry-has-no-sound-post-v2b-shape.md`) finds no library answer | 0.4+ |
| - | N14 | Half-open ranges `(a ..)`, `(.. b)`, patterns first | Rust, Swift, C# | Investigate (reopens a refusal for indexing, `INDEX_TRAIT.md:370`; VERDICTS-88 keeps the spelling free) | 0.4 |
| - | N15 | `Wrapping(T)`, `Saturating(T)` | Rust `std::num` | Adopt as std filler | any |
| - | N16 | Borrowed walk over `Array(T, N)` | Rust | Adopt. Issue: [`borrowed for over an array`](../../issues/fixed/2026-12-16-a-borrowed-for-over-an-array-is-e0610-so-an-array-of-move-only-values-has-no-for.md) | 0.3.1 |

The audit's eight unintended gaps are filed: G1 to G4 and G6 (G2 split in two: tuples are a compiler builtin, containers are std impls); G5 under N6; G7 as [`container method parity`](../../issues/fixed/2026-12-16-container-method-parity-stops-at-arraylist-and-hashmap.md) (built in v0.2.91 with G1's impls, G2 and G4); G8 as a second occurrence on the existing E0401 issue. One observation was not run to ground: `comptime_print(...)` in a function body printed nothing under `yo check`, where `comptime_assert` in the same position fired; it may be by design.

### 8.2 Rejections the audit says to revisit

| Rejection | Where | Disposition |
| --- | --- | --- |
| Linear types | `REFERENCES_AND_ORIGINS.md:1056`; `plans/archive/ATS_LESSONS_BEYOND_INDEXED_TYPES.md:36,88` | N3 and the [must-consume question](../../issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md): both were written with `unwind` and compile-time RC in the language |
| Integer narrowing truncates | `plans/backlog/SAFE_MODE.md:560`; not in `SAFE_MODE.traps` | N9 and the [narrowing question](../../issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md) |
| An orphan rule, per module since v0.2.97 | `plans/reference/TRAIT_COHERENCE.md` rule 5 | N2 and the [package-boundary question](../../issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md) |
| "`Fn` types carry no clauses" | `plans/backlog/LEXICAL_HANDLERS.md:690` (Q6) | Right for handlers; with N1 the `Fn` type stays clause-free and the spec terms are added, so no question doc |
| Half-open ranges | `plans/reference/INDEX_TRAIT.md:370` | Only for patterns (N14, low priority), so no question doc |

### 8.3 The top three: design shape and first steps

#### N1. Contracts for closures

PROVED_BY_DEFAULT schedules "closures" for stage C with no design, and LEXICAL_HANDLERS Q6 says `Fn` types carry no clauses (`LEXICAL_HANDLERS.md:690`; "closures stay out", `plans/archive/SELF_VERIFICATION.md:216`). Yo chose closure doors over guards (`with_lock`, `with_mut`, every combinator), so the verifier cannot follow the most common std calls: without a design, "proved by default" stops at every `opt.map(...)`.

**Shape.** Two mechanisms, in this order.

1. *Unfold a literal into a transparent combinator.* Every closure literal has its own type and an `Impl(Fn…)` callee is specialized per call, so for a callee whose body is spec-transparent (`Option.map`, `unwrap_or_else`, `Result.map_err`, `and_then`) the verifier can substitute the literal's body and walk the result: `opt.map(v => (v + 1))` is the `match` it lowers to. No new syntax, no annotation at the call. The rule that decides transparency is the one `logic` and observers already use: one expression, a value on every path.
2. *Spec terms for a contracted callee.* For a function that cannot be unfolded (`with_lock`, `with_mut`, `fold`, `sort_by`), two builtin spec predicates name the callback's contract: `pre(f, args)` and `post(f, args, r)`. They are legal only in `requires`, `ensures`, `invariant` and `logic` bodies. The callee is proved once against them as uninterpreted predicates; at a call with a literal, the verifier defines them from the literal's body. A closure that writes a `&mut` capture gets a third term, the capture record before and after, which is decision 43's alias model applied to the record. The `Fn` type stays clause-free (LH Q6 holds for types); a callback that needs a *declared* contract is still a one-method trait.

```yo ignore
apply :: (fn(generic(F : Type), f : &mut F, x : i32, where(F <: (FnMut(x : i32) -> i32)), requires(pre(f, x)), ensures(post(f, x, r))) -> (r : i32))(f(x));
```

**What it does not cover.** A closure stored in a `Dyn(Fn…)` or returned and called elsewhere: there the literal is not in view, and the answer stays "a trait with a contract". The design doc says so. `gen`, `coro` and `io.async` bodies are separate (COROUTINES CV-1b already proves per-step clauses).

**Cost and risk.** Verifier only; no evaluator or codegen change; `FnMut` state needs a frame rule. It reverses LH Q6 for the spec side only.

**First steps.**

- (a) A census on `std/` and `src/`: of the calls that pass a closure literal, how many go to a callee mechanism 1 can unfold, how many need mechanism 2, how many pass a stored closure. AENEAS_VERUS's census spike already names it: "The third obstacle is loops and closures, not types", with 141 `io.async` or closure bodies among them (`AENEAS_VERUS_ADOPTION_CANDIDATES.md:815-817`).
- (b) Twelve probes in the style of AV §4.2, one per closure shape.
- (c) A backlog doc `CLOSURE_CONTRACTS.md` with the census, cross-linked from PROVED_BY_DEFAULT stage C and VERIFIED_FOR_LOOPS (an `Iterator` adapter chain is the same problem).
- (d) Mechanism 1 alone is small and could ride stage B.

#### N2. A package boundary

**The second rule is decided** (`TRAIT_COHERENCE.impl-module`, 2026-12-28), stricter than below: per module, with no exception for the root package. The first is open.

Today every `export` of every module of a dependency is its API (`import("dep/...")` reaches any module, `pack/context.md`), and coherence is whole-program with no orphan rule (`plans/reference/TRAIT_COHERENCE.md:25`). Both are harmless with one user and become unfixable habits once a registry exists.

**Shape.** Two rules, both keyed on "the package that declares it", a notion `yo.toml` already gives.

1. *Public modules.* `[package] public = […]` lists the modules another package may import; the entry module (`src/lib.yo`, DEPENDENCY_MANAGEMENT §8.3) is always public. `import("dep/x")` of an unlisted module from outside the package is an error naming the public list. Inside the package and inside a workspace member's own tree nothing changes. A missing `public` key means "entry module only", the strict default, which costs today's single user nothing because std is not a dependency package.
2. *Coherence by package.* A library package may write `impl(T, Tr(…))` only if it declares `T` or `Tr`. The root package (the one being built into a program) may write any impl, since nothing is downstream of it. This keeps what TRAIT_COHERENCE rule 2 wanted (derive a foreign trait for a foreign type locally, the Jai catalogue's answer to runtime reflection) and removes the case no one can fix.

```toml
[package]
public = ["lib", "codec/json"]   # every other module is internal to the package
```

Tools then read one definition of "API": `yo effects`, `yo doc`, RV-5's spec page, FL-3's `yo diff`, D11a's spec duty and SG-2's allow list. Cost: S to M (manifest field, a resolver check, one coherence check keyed on the defining package); no interaction with origins, the verifier, codegen or suspendable bodies. It amends TRAIT_COHERENCE rule 2; `MEMBER_VISIBILITY.underscore-private` is unchanged.

**First steps.**

- (a) One probe: two path dependencies that each implement `Display` for a std type, imported by one program; record what happens today.
- (b) A census of `vendor/` and the published packages (`markdown-yo`, `raylib-yo`, …) for deep imports and orphan impls.
- (c) The question is filed (link in 8.1); adoption adds a `DECISIONS.tsv` row for TRAIT_COHERENCE.
- (d) Put a line in PACKAGE_MANAGER_DISTRIBUTION: the registry does not open before both rules land.

#### N3. Must-consume types

Rejected twice when Yo had unwinding and compile-time RC. Both are gone: after E-5 a function leaves only through `return`, which is the hard part of linearity in Rust. The compiler already runs this analysis for one type (E0938), and it is the declared form of three rules the compiler already has: E0938 (a `ScopedJoinHandle` is "consumed on every path out of its block"), E0617 (a dropped `Result` or future), decision A1 (a future is awaited once).

**Shape.** A compiler-known marker, `MustConsume`, that a type opts into. The rule is E0938's, generalized: a value of such a type is moved on every path out of the block that owns it, and a path that would drop it is an error whose help lists the functions that take the type by value. Consuming is passing it by value or destructuring it, which `_` privacy limits to the declaring module (E0405). The type may not implement `Drop`.

```yo ignore
Txn :: struct(_id : u64);
impl(Txn, MustConsume()); // no implicit drop: every path out of the owner's block moves it
commit :: (fn(t : Txn, io : Io) -> Impl(Future(Result(unit, DbError))))(…);
```

The first version avoids the three hard cases by refusing them:

- *Generics.* A must-consume type fills a type variable only where the variable is declared `generic(T : ?Drop)`, mirroring `?Sized` (decision 49). std opts in `Option`, `Result`, `Box` and tuples, which become must-consume when their payload is. `ArrayList(Txn)` is refused in v1.
- *Abort.* A must-consume local may not be live across an `io.await` in a body that can be aborted, the same shape as E0942 for borrows across `yield`. A scoped child is fine.
- *`gen` and `coro`.* Not live across a `yield`.

A panic needs no rule: it ends the process. The verifier needs no rule either, and gains something: AV12's linear ghost state (`tracked`) could later reuse the same checker for ghost permissions.

**What it retires.** E0938 becomes a declaration on `ScopedJoinHandle`. `File` could drop its `_is_closed` flag and its blocking close inside `Drop` if `close(self, io)` is the only way out, though that is an API ruling for later, not part of the feature. It reverses the Austral row of `REFERENCES_AND_ORIGINS.md` §6 and ATS §3's "take must-use, not linearity".

**First steps.**

- (a) Read `E_SCOPED_TASK_NOT_JOINED`'s implementation (`src/diagnostics.yo:584`, raised from `src/evaluator/utils.yo`) and state what keys it to one type.
- (b) A census: std types whose `Drop` discards a `Result` or blocks (`std/fs/file.yo`, `std/net/tcp.yo`, `std/net/udp.yo`, `std/fs/temp.yo`), and types documented as "call `x` before dropping".
- (c) Ten probes of the v1 rule written against E0938 today, using a `ScopedJoinHandle` as the stand-in.
- (d) The question doc reopening the two rejections with the E-5 argument is filed (link in 8.1); a design doc only if the census finds more than a handful of types.

### 8.4 The per-language studies that followed the audit

The audit named languages it had not catalogued; seven were then read in depth (Fable, 2026-12-16 and 2026-12-17) and each has its own candidate catalogue. They build on the audit and repeat none of it; where an item is a rider on one of N1 to N16, its row says so.

| Language | Catalogue | What it adds to §8 |
| --- | --- | --- |
| Whiley and Why3 | [`WHILEY_WHY3_ADOPTION_CANDIDATES.md`](WHILEY_WHY3_ADOPTION_CANDIDATES.md) | Verifier items (counter-example reports, a proof budget ledger, ghost assignment, type-invariant inhabitation, closure transparency) checked against `yo verify` |
| Hylo | [`HYLO_ADOPTION_CANDIDATES.md`](HYLO_ADOPTION_CANDIDATES.md) | The history of Yo's adoption of Hylo's model, then H1 to H14 (subscripts, `sink`, `set`, remote parts, `Deinitializable`), riders on N3 and N13 |
| Roc | [`ROC_ADOPTION_CANDIDATES.md`](ROC_ADOPTION_CANDIDATES.md) | Sealed dependencies and a restricted `Io` (riders on N2 and N7), 32 ideas in all, and measured diagnostics and `check`-time findings |
| Austral | [`AUSTRAL_ADOPTION_CANDIDATES.md`](AUSTRAL_ADOPTION_CANDIDATES.md) | AU1 to AU6 correct N3's first version; a panic ends the process (AU22) |
| Mojo | [`MOJO_ADOPTION_CANDIDATES.md`](MOJO_ADOPTION_CANDIDATES.md) | Origins, argument conventions and a shipped linear-type implementation (MJ15, N3), a compiler-evaluated precondition (MJ20), who checks a foreign declaration (MJ42) |
| Unison | [`UNISON_ADOPTION_CANDIDATES.md`](UNISON_ADOPTION_CANDIDATES.md) | The hash as a key and identity in the flow relation (UN1, UN2), caching by hash, renames, the agent workflow (UN19 to UN22) |
| Silk | [`SILK_ADOPTION_CANDIDATES.md`](SILK_ADOPTION_CANDIDATES.md) | The effect system judged mechanism by mechanism (four checks taken, no effect types): the blocking-await roots (SK1, rider on K6), `main` returning a `Result` (SK5), `yo test --timeout` (SK10), `yo check --replay` (SK12), two warnings (SK3, SK13) |
| Blood | [`BLOOD_ADOPTION_CANDIDATES.md`](BLOOD_ADOPTION_CANDIDATES.md) | Read on 2026-12-23. No language feature taken (its rows, derivers and inferred origins stay rejected). A refinement checked where a value becomes refined (BL1), a test that checked nothing (BL2), riders on `yo test --props` (BL3, BL4), on the generated-program job and the borrow checker's second opinion (BL9, BL10), on CP2f (BL29) and on UN8 (BL12, BL13); a rider on N3 (BL28) and on N4 (BL20) |

## 9. Carried from the archived catalogues (2026-12-22)

The backlog cleanup of 2026-12-22 archived six catalogues whose text had fallen behind the tree:
[`RUST_ADOPTION_CANDIDATES`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`JAI_ADOPTION_CANDIDATES`](../archive/JAI_ADOPTION_CANDIDATES.md),
[`GOOSE_ADOPTION_CANDIDATES`](../archive/GOOSE_ADOPTION_CANDIDATES.md),
[`SICP_IN_YO`](../archive/SICP_IN_YO.md) and
[`RUST_REFERENCE_PATTERNS`](../archive/RUST_REFERENCE_PATTERNS.md). Each row below is a candidate of
theirs that is still open, with its state on `origin/develop` `3a4b8df9ab`. The archived file keeps the
argument and the sketch; where its "Yo today" paragraph disagrees with this table, this table is right.
Nothing here is adopted, and nothing here has a release. A candidate that landed, lost its premise or
was rejected is named in its catalogue's banner and has no row.

| Id | Candidate | State today | Rides on, or owner |
| --- | --- | --- | --- |
| Rust L3 (Zig Z9) | Labeled `break` and `continue`, and `break` with a value; labeled blocks fold in | Not built; the spelling is open | none |
| Rust L4 | `unreachable()`, `todo()`, `unimplemented()` | Not built. The solver half ("a rule the verifier proves") waits for PROOF_KERNEL K6; the three functions do not | N4 and AUSTRAL AU27 ride on `todo()` |
| Rust L7 | `matches(x, pattern)` | Not built; with no macros it would be a builtin form | none |
| Rust L8 | FFI manual: a section on C enums; `extern` taking a payload-free enum | The manual half is not written; whether `extern` accepts such an enum today is unverified | `docs/en-US/FFI.md` |
| Rust L9 | TRAITS manual: a section on compile-time trait members | Not written | `docs/en-US/TRAITS.md` |
| Rust S1 | `try_fold`, `cycle`, `rposition` | Not built; on demand (`min_by`, `max_by`, `unzip` landed in v0.2.90) | std filler |
| Rust S2 | `ArrayList.rotate_left` / `rotate_right` | Not built; on demand | std filler |
| Rust S3 | `LazyLock`, `LazyCell`, a single-thread `OnceCell` | Not built | std filler |
| Rust S4 | `.context()` / `with_context` on `Result` | Not built | std filler |
| Rust S5 | `yo bench` subcommand | In part: the harness exists (`std/testing/bench.yo`), the subcommand does not | [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md) CP0 |
| Rust T2 | `--deny warnings`, and an allow at one site | Not built; no `--deny` flag exists today | none |
| Rust T3 | LSP inlay hints | Not built | none |
| Rust T4 | Fuzzing (`--sanitize fuzzer`) | Not built | none |
| Rust T5 (Jai J1) | `YO_BACKTRACE=1`; a compiler-emitted call chain on a panic | Not built | Zig Z2's question, [`an error return trace`](../../issues/questions/2026-12-11-should-an-error-carry-a-return-trace.md) |
| Zig Z5 | Packed structs, bit fields, `aligned` | Not built | none |
| Zig Z6 | `volatile_load` / `volatile_store` | Not built; question open: [`no volatile`](../../issues/questions/no-volatile-so-black-box-needs-inline-asm.md) | none |
| Zig Z7 (Jai J6) | `comptime_for`; a registry built from a module's exports is its gate test | Not built | [`COMPTIME_METAPROGRAMMING_AUDIT`](COMPTIME_METAPROGRAMMING_AUDIT.md) C8 |
| Zig Z8 | A CTFE budget, `comptime_budget(n)` | In part: a `while`-loop cap and `--compile-timeout-ms` exist; no API | [`COMPTIME_METAPROGRAMMING_AUDIT`](COMPTIME_METAPROGRAMMING_AUDIT.md) C7 |
| Zig Z11 (rest) | Allocation sites and a sized-free check in the debug allocator | Not built; the `caller_location` it waited for has landed | [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) §3.5 |
| Zig Z12 | `InlineList(T, N)` | Not built | std filler |
| Zig Z13 (Jai J4) | `EnumSet`, `EnumMap`, `EnumArray`; J4 adds the criteria for a flag set | Not built; whether `Type.variant_index` is enough underneath is unverified | std filler |
| Zig Z14 | `ComptimeStringMap(V)` | Not built | std filler |
| Zig Z16 | A replaceable panic handler | Not built | ROC RO6 and AUSTRAL AU24 ride on it |
| Zig Z17 | Assert diffs for slices and strings | In part: `assert_eq` prints both operands; no index of the first mismatch | std filler |
| Zig Z18 | A large-return copy as a benchmark workload | Not built | [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md) CP0 |
| Zig Z19 | `yo targets` | Not built | none |
| Zig Z20 | A test that skips at run time, `skip(reason)` | Not built | none |
| Jai J2 | Arena mark and release, and a high-water mark | Not built; A4's `Arena` (`std/heap/bump.yo`) landed without it | [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) A4 |
| Jai J8 | Module parameters (`options` on `Executable`) | Not built; whether a `-D` value can reach a module's `cond` another way is unverified | none |
| goose G1 | Guaranteed in-place construction, written as a rule | Not built; no `DECISIONS.tsv` row states it | none |
| goose G2 | A checked relative offset `Rel(T)` and a checked `from_bytes` loader | Not built; a proved loader waits for PROOF_KERNEL K4, a run-time-checked std type does not | none |
| goose G3 | A zero-allocation benchmark ratchet for a data-transfer program | Not built; unverified whether an existing ratchet covers a user program (the memory ratchets cover the compiler) | none |
| goose G6, G7 | An escape-free data-stack profile; variable-size enums | Not built; the study's own verdict is long-term | none |
| SICP G2 | `Rc.ptr_eq`, `Arc.ptr_eq` | Not built; only `Weak` and `ArcWeak` have `ptr_eq` | std filler |
| SICP G7 | Exact `Rational` and `BigInt` | In part: `BigNat` landed (`std/big-nat.yo`) | std filler |
| SICP G8 | Reading and printing s-expressions | Not built; optional | std filler |
| SICP G10 | A REPL, or `yo run` | Not built | none |
| SICP Q1 | Manual: a callable field of an enum | Not written | `docs/en-US/TRAIT_OBJECTS.md` |
| Rust patterns | "Coming from Rust": the Yo form of each Rust reference-in-structure shape, checked against today's std | Not written. `docs/en-US/OWNERSHIP_AND_BORROWING.md` has a concept table and none of the 32 shapes; of the archived file's sections 11 hold, 6 use old spellings and 15 are wrong | both manuals |

Zig's Z1 (`defer`, `errdefer`) and Z2 (error return traces) are open questions, not rows:
[`defer and errdefer`](../../issues/questions/2026-12-11-should-yo-have-defer-and-errdefer.md),
[`an error return trace`](../../issues/questions/2026-12-11-should-an-error-carry-a-return-trace.md). Zig's Z3
(`comptime_int` of any size) landed in v0.2.92
([`COMPTIME_METAPROGRAMMING_AUDIT`](COMPTIME_METAPROGRAMMING_AUDIT.md) C5). SICP's
one open bug stays in `issues/`:
[`the E0401 help suggests operator names`](../../issues/2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md).
