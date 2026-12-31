# What Yo could take from Aeneas and Verus

> **Trued 2026-12-22 (with the 0.3.x plan, against `origin/develop` `3a4b8df9ab`):** Nothing here has landed except the census's small item (the verifier accepts the three-argument `while`). AV1 and AV2 were slotted for v0.2.88 and v0.2.89 and are not built; AV9 (triggers inferred and reported) lost its premise with the solver. AV7 (specs run under `yo test --props`) is on [`ROADMAP`](../ROADMAP.md), v0.3.2. The census commands below call `yo verify`, which left the product at PROOF_KERNEL K0 (v0.2.92).

**Status: BACKLOG — research (Fable, 2026-12-09); nothing adopted until the maintainer decides each
item. The census spike (Q1) ran on 2026-12-10: its results and the order it fixes are in "Census spike results (2026-12-10)" after §9.** Written at the maintainer's request of 2026-12-09: "Should we also audit what we can adopt
from Aeneas and Verus? I don't remember if we have ever done so." The answer to the second sentence
is §1: neither tool had a catalogue, and four plans cite them in passing. This document is the
catalogue. Every "Yo today" claim was checked on `origin/develop` `49773e099` by reading the cited
file, by a probe program run through `yo verify` (§4.2), or by a count over the census VERDICTS-104
recorded (§4.1). Every claim about a tool cites a primary source read on 2026-12-09 at a recorded
commit (§10); a claim not read is marked *(from memory)*. *Judgment* marks an assessment.

Companions, which this document builds on and does not repeat:
[`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md) (FV),
[`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md) (D11a, D13, S5 to S6c),
[`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md), [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) (L1 to L7),
[`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) (TPD; AV6 amends its R3),
[`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (T1 to T4),
[`AGENT_ONLY_POSITION.md`](AGENT_ONLY_POSITION.md) (RV-1 to RV-6, FL-3),
[`ADA_SPARK_LESSONS.md`](../archive/ADA_SPARK_LESSONS.md), [`PROVEN_CORE.md`](PROVEN_CORE.md),
[`VALUES_AND_OWNERSHIP.md`](../reference/VALUES_AND_OWNERSHIP.md) (decisions 42, 43, 46),
[`VERDICTS-104`](../verdicts/VERDICTS-104.md), and the format precedents
[`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) and
[`EFFECT_TS_ADOPTION_CANDIDATES.md`](EFFECT_TS_ADOPTION_CANDIDATES.md). The sibling audit of
google/anneal is [`ANNEAL_ADOPTION_CANDIDATES.md`](ANNEAL_ADOPTION_CANDIDATES.md); its §1 compares
the three tools from Anneal's side and reaches the same next step (structs as datatypes).
The decision registry's query script (AGENT_ONLY_POSITION DC-3) is not on develop yet, so each
candidate's `Affects:` line comes from a grep over `plans/`.

## 0. The verdict in six sentences

1. **The coverage gap is structs and library types, not `&mut`.** Of the 1,578 std functions whose
   first obstacle is a parameter type, 1,016 stop at the receiver (`self`), 158 at a `String` or
   `str`, 140 at another named struct or enum, and 199 at a raw pointer or slice. Only 230 stop at
   a `&mut` parameter, and 21 std functions return one (§4.1).
2. **For references, Yo is where Verus was in 2023; for aggregates it is behind.** A reference to
   a scalar is the scalar and a `&mut` parameter is a value in and a value out with `old`. A
   struct has no sort at all: a struct parameter, a field write, a struct construction, a local
   `&mut` and a list element write are each a subset error today (§4.2, twelve probes).
3. **Aeneas is the model to copy for coverage, and it asks the writer for nothing.** Its forward
   translation reads a struct as a datatype, a reference as the value, a field write as an update
   and an unknown type as an opaque one. Each is a rule of the verifier's walk, with no new syntax
   (AV1, AV2, AV5, AV6's first tier). Under the agent-only position that is the best kind of
   candidate: coverage grows and the model writes the same Yo.
4. **Verus is the model to copy for the library, with one refusal.** Take the view (a type's
   meaning declared once, in the library: AV3), `returns` (AV4), specifications that run (AV7),
   inferred triggers (AV9) and its cheat list made mechanical (AV8). Refuse its vocabulary for
   borrows in time (`final`, `after_borrow`, `has_resolved`: AV13). Verus itself shipped without
   it until 2025, and its own guide calls it "a little unintuitive".
5. **"Verus handles `&mut` without prophecies" is out of date.** That was the 2023
   design ("a pair of constants"), limited to parameters. From August 2025 (PR #1812 onward) Verus
   models `&mut T` as a current value and a prophesied final one (`vstd/mut_ref.rs`: `current`,
   `future : ProphecyGhost`). The prophecy-free tool today is Aeneas: its paper says backward
   functions obviate "the need for prophecy variables".
6. **Do first: a one-day census spike** (§9, Q1). Make `_type_sort` answer an opaque sort for every
   type and re-run VERDICTS-104's census. It tells what the second obstacle is, which no document
   can, and it orders AV1, AV2 and AV3 by measurement.

## 1. What had been done before this audit

| Plan | What it says about the two tools | Gap |
| --- | --- | --- |
| [`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) §2.3, §9 | Verus's `spec fn` / `proof fn` / `fn`, mode checking, `recommends`, `open`/`closed`; `spec_fn` and `proof_fn` rejected as spellings | Modes only. Nothing on `&mut`, views, `tracked`, triggers |
| [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §3, §4 | The Vericoding, AlgoVeri and Vermilion numbers; `broadcast use` and `group_vstd_default` as the lemma-scoping recommendation; `assert … by` for E2 | The tool itself is not audited. Row 7 of its low-level table says "Parallel Verus audit", which did not exist |
| Same, "Low-level references" row 5, R3 | Aeneas in one row ("Borrows become values; a returned `&mut` gets a backward function"), marked "Audited by Yo? No"; R3 proposes release contracts | One row and one proposal |
| [`PROVEN_CORE.md`](PROVEN_CORE.md), References | Aeneas in the reference list | A citation |
| [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), "Foundations" | "Prusti/Verus" as members of the SMT-contract tradition; ownership-based framing "settled by VBD" | A classification |

So: no catalogue, no source read at a commit, and nothing on what either tool would let the
verifier walk.

## 2. What the two tools are

| | Aeneas | Verus |
| --- | --- | --- |
| Shape | A translator. Rust MIR → Charon → LLBC (a borrow calculus) → pure functional code for Lean (the mature backend), F\*, Coq, HOL4 | A verifier. Rust with specifications in a `verus!` macro → VIR → SMT (Z3) |
| Who proves | A person or an agent, in the proof assistant, with tactics (`step`, `agrind`, `scalar_tac`); the kernel checks | Z3, guided by assertions, lemmas and triggers the author writes |
| `&T` | "turn references into plain values" | "to Verus, a `&u32` is the same as a `u32`" |
| `&mut T` parameter | The function returns the updated value: `fn incr(x: &mut i32) -> i32` becomes `incr (x : I32) : Result I32` | 2023: "a pair of constants, `pre%a@` and `a@`". Today: `*old(x)` and `*final(x)` |
| Returned `&mut` | A **backward function**: the call returns the value and a closure that, given the value written through the borrow, rebuilds the arguments | 2023: "not supported". Today: a **prophecy**: `ensures *final(pair) == (*final(ret), old(pair).1)`, plus `after_borrow(x)` and `has_resolved(r)` |
| Structs, enums | Inductive types of the backend | SMT datatypes; fields readable in specifications |
| Panics, overflow | The `Result` monad: `ok v`, `fail e` (panic, overflow, out of bounds), `div`. A specification `f x ⦃ post ⦄` includes "does not fail" | An obligation at every arithmetic operation in executable code; `no_unwind when c` says when a function cannot panic |
| Loops | A `_loop` function, recursive or through a fixed-point combinator; the invariant is the pre- and postcondition of its theorem | `invariant` and `decreases`; `loop_isolation` chooses whether outer facts are visible |
| Library types | Hand-written **models** in `backends/lean/Aeneas/Std` (the Lean library under `backends/lean` is 50,157 lines), each with the Rust documentation's examples as tests and `@[step]` specification theorems | `vstd` (64,531 lines of Rust): mathematical `Seq`/`Set`/`Map`/`Multiset`, the `View` trait (`v@`), 638 `assume_specification` items over `core`/`alloc`/`std`, 713 `broadcast` lemmas and axioms in 83 groups |
| Unsafe, cells | Out: "do not rely on interior mutability or unsafe code"; separation logic is ongoing work | In: `tracked` linear ghost permissions (`PointsTo`, `PCell`), checked by Rust's borrow checker |
| Trust | Charon, the translation (formalized, ICFP 2022; the symbolic semantics proved to be a sound borrow checker against a pointer-based semantics, ICFP 2024), the kernel | rustc's borrow checker ("does not attempt to recheck these results in the SMT solver"), the encoding, Z3, every `assume_specification` |
| Largest result | SymCrypt: 16.7 KLOC of Rust, 237 KLOC of Lean; "Agents autonomously write formal proofs, which are independently verified by the Lean kernel" | SOSP 2024: five systems, "6.1K lines of implementation and 31K lines of proof"; a page table at 400 lines of code and 5,329 of proof (13.3:1) |

Two facts shape the verdicts.

**Aeneas has no specification language.** A Rust function becomes a pure function, and a
specification is a theorem about it in Lean. Everything Aeneas knows about borrows it must
*compute* from the body, so its ideas transfer to a verifier's walk as rules and need no keyword.

**Verus has only a specification language**, and every hard case becomes a thing to write:
`final`, a trigger, `reveal`, a `tracked` permission, `use_type_invariant`. The evidence in the tree
says that surface is hard for models: the same specifications verify 82.2% in Dafny and 44.3% in
Verus (Vericoding), and 49.4% against 14.3% for one model (AlgoVeri; both cited in TPD §3). Verus's
own guide (`llmforverusproof.md`) lists where models fail: "Inductive invariants", "Heavy
abstraction" ("understanding closed/opaque spec functions and selecting the right lemmas to reveal
their properties"), "Procedural macro expansion" and "Very large tasks". *Judgment:* the gap to
Dafny is the surface Verus adds on top of contracts, and Yo's contract surface is the Dafny-shaped
part. The rule this audit applies: take from Verus what the machine does, and be slow to take what
the author writes.

## 3. Where Yo, Aeneas and Verus already agree

Listed so nobody proposes it again.

| Tool feature | Yo today | Where |
| --- | --- | --- |
| `&T` to a scalar is the scalar | a `&i32` parameter verifies as an `i32` (probe P2) | `src/verifier/vc.yo`, `_type_sort` |
| A `&mut` parameter is two values (Verus 2023) | "the one REASSIGNABLE binding in the subset"; `old(v)` reads the entry snapshot (P4) | `docs/en-US/FORMAL_VERIFICATION.md` §The verifiable subset |
| `spec fn` / `proof fn` / `fn`, mode checking, erasure, `decreases a, b`, mutual recursion | `logic` / `lemma` / `fn`, E0928; ghost code erased; `decreases(a, b)`; cliques from the call graph | SPEC_AND_PROOF §4.2; FV V4, V5, V6 |
| A trait method's contract is inherited; an impl may only strengthen `ensures` | inheritance onto clause-less impl methods, variance obligations (`impl-variance@…`) | FV V6 task 1 |
| `assume_specification`, `external_body` | `assumed()` on std's trusted contracts; a body outside the subset keeps its `ensures` as an assert at every return, which is stronger than either (VERDICTS-104, probe B) | D11a item 6 |
| `--no-cheating` | the strict pragma means proved; `assumed` is counted | DEFAULT_ON_VERIFICATION D13 |
| `#[verifier::rlimit(n)]`, deterministic budgets | `:rlimit` 5,000,000 per query, `--rlimit <n>`, fixed seed | `src/verifier/encode.yo:763`; FV D7 |
| `#[verifier::spinoff_prover]` (a fresh solver per function) | always: one fresh Z3 process per obligation | `src/verifier/driver.yo` |
| `loop_isolation(false)` (outer facts about unmodified variables stay) | the havoc rule havocs only the names the loop assigns | FV V4 |
| `assert … by { }`, `broadcast use`, `calc!`, `assert forall … by` | planned: E2, TPD §4 item 3, T3, E7 | TPD §4 |
| `recommends`; `open`/`closed` | rejected; parked as "hiding a body" with a trigger | SPEC_AND_PROOF §9, §10 item 4 |
| A `for` loop names the elements consumed so far (`iter.index()`, `iter.seq()`) | `produced(xs)`, over an `ArrayList` only | FV R2 |

## 4. The coverage question, measured

### 4.1 What the first obstacle is

VERDICTS-104 measured that 2,035 of the 2,135 std functions `yo verify` walks are outside the
subset, and that the first obstacle is "a parameter type the encoder does not know" for 1,578 of
them. This audit re-read its recorded JSON (`v104-probes/verify/std_*.json`, develop `246dee3ee`)
against the signatures at that commit. The census is lexical: a signature is split at top-level
commas and the first parameter with no sort is classed. 6 of the 1,578 did not parse.

| The first parameter with no sort | Functions | Share |
| --- | --- | --- |
| The receiver, `self` (`&Self` 657, `Self` 178, `&mut Self` 181) | 1,016 | 64% |
| A raw pointer or slice (`*u8`, `*Self`, `[u8]`) | 199 | 13% |
| `String` or `str` (152 of them behind `&`) | 158 | 10% |
| Another named struct or enum (`&Path`, `&mut _Parser`, …) | 140 | 9% |
| `Io` | 27 | 2% |
| A collection of non-scalars (`&mut ArrayList(CharRange)`, …) | 23 | 1% |
| A float, an `Rc`, a function value | 9 | under 1% |

By mode: `&` 880, by value 462, `&mut` 230. 291 functions have a `&mut` parameter outside the
subset somewhere in the signature. Functions that *return* a `&mut`: 21 in std's non-test files and
30 in `src/` (a grep for `-> &mut`), 13 of the 21 being `index_mut`, `deref_mut` or a map's
`get_or_insert`.

805 of the 1,578 are inside an `impl` and match the census by line. What their type is made of
(one level deep, by the field types written in the `struct(...)`):

| The owning type | Functions | Types |
| --- | --- | --- |
| A struct with a `String`, collection or `Option` field and no pointer | 399 | 47 |
| A struct whose fields are other named types | 134 | 28 |
| `String` or `str` itself | 82 | 3 |
| `f64` or `f32` | 81 | 2 |
| A struct with a raw pointer, cell or `Rc` field | 42 | 5 |
| A struct whose every field has a sort today | 36 | 7 |
| An enum, a scalar-like type, or a definition in another file | 31 | 11 |

Three readings.

- **A struct sort alone reaches little.** Only 36 of the 805 are methods of a struct the encoder
  could model completely today. The other structs hold a `String`, a list of records or another
  struct. A struct sort needs a companion: either the field's type has a model (AV3) or the field
  is carried opaquely (AV2).
- **`String` is everywhere by containment.** 158 functions stop at a string parameter and 399 more
  are methods of a struct that holds one. S5's order (strings first) is supported, with a limit:
  strings without a struct sort reach the 158 and not the 399.
- **The census names the first obstacle only.** Behind the parameter there is a body. P11 shows
  one case: a struct *construction* is reported as "call to an uncontracted, untyped callee", so
  part of the 212 functions in that class are the same missing struct sort. Nobody knows the
  distribution of second obstacles; Q1 measured it on 2026-12-10 ("Census spike results" after §9).

### 4.2 Twelve probes

Run on 2026-12-09 with `~/Workspace/Yo-wt/v87-rv6/yo-out/x86_64-unknown-linux-gnu/bin/yo`
(`yo 0.2.85`, built from develop `49773e099` plus that lane's five-file change to the exit codes of
empty runs), Z3 5.1.0, `--std-path` this tree. Files: `~/Workspace/Yo-wt/v0273/fable/aeneas-verus-probes/p/`.

| Probe | Shape | Outcome |
| --- | --- | --- |
| P2 | `x : &i32`, read | `ok`, 1 obligation |
| P4 | `x : &mut i32`, written, `ensures(x.* == (old(x.*) + i32(1)))` | `ok` |
| P7 | `o : Option(i32)`, matched | `ok` |
| P1 | `p : Point` by value, two `i32` fields, read | `subset`: "parameter outside the integer/bool/array subset" |
| P3 | `self : &Self` on that struct | `subset`, the same |
| P5 | `p : &mut Point`, `p.x = v` | `subset`, the same |
| P9 | `t : Tuple(i32, bool)` | `subset`, the same |
| P8 | `s : &str`, `s.len()` | `subset`, the same |
| P11 | scalar parameters; `p := Point(x : a, y : b); p.x` in the body | `subset`: "call to an uncontracted, untyped callee" |
| P10 | `mut(a) := i32(0); p := &mut a; p.* = i32(5); a` | `subset`: "assignment to a non-name (field writes are outside the subset; index writes need a bound array)" |
| P6 | `first :: (fn(p : &mut Pair) -> &mut i32)(&mut p.a)` and a caller | both outside, at the parameter |
| P12 | `xs : &mut ArrayList(i32)`, `xs(usize(0)) = v` | `subset`: the same reason as P10. A list element write is `IndexMut.index_mut`, a returned `&mut` |

P4 is the shape of `tests/spec/fixtures/valid/inout-two-state.yo`. P3 and P5, which are legal Yo
and a subset error once the module carries the verify pragma:

```yo
Point :: struct(x : i32, y : i32);
impl(
  Point,
  x_of : (fn(self : &Self, ensures(r == self.x)) -> (r : i32))(self.x)
);

set_x :: (fn(p : &mut Point, v : i32, ensures(p.x == v, p.y == old(p.y))) -> unit)({
  p.x = v;
});
export(Point, set_x);
```

P10, P11 and P12 are refused under the name of another construct. That is filed, with a reproducer:
`issues/fixed/2026-12-09-a-struct-construction-and-a-local-mut-borrow-are-refused-under-another-constructs-name.md`
(S3). P7's first draft called `o.is_none()` and met the reason already filed as
`issues/fixed/2026-12-05-a-clause-calling-a-contract-free-method-blames-a-recursive-logic-function.md`.

## 5. Candidates

| Id | Candidate | Source | Verdict | Size | Touches | Earliest |
| --- | --- | --- | --- | --- | --- | --- |
| AV1 | Structs and tuples are datatypes; a field write is an update | Aeneas (forward translation); Verus (datatypes) | **Adopt** | M–L | FV subset table; S5; G4; SELF_VERIFICATION L3, L6, D2; decisions 42, 43 | v0.2.89 |
| AV2 | A type with no model is an opaque sort, not a subset error | Aeneas (external types); Verus (`external_body` types) | **Adopt** | S–M | decision 46; FV subset table | with AV1; the census spike in v0.2.88 |
| AV3 | A library type's model is declared in std, not in `vc.yo` | Verus (`View`, `assume_specification`); Aeneas (std models) | **Adapt** (it is L1 and L4, with the declaration moved) | L | SELF_VERIFICATION L1, L4; TPD R1; FSTAR F2 | v0.3.1 to v0.3.2 |
| AV4 | `returns(e)`: a contracted function that a specification can call | Verus (`returns`, `allow_in_spec`, `when_used_as_spec`) | **Adopt** | S, seed-gated | SPEC_AND_PROOF §4.2 (E0928); D11a item 2; VERDICTS-104 | v0.3.1 |
| AV5 | A local `&mut` to a fixed place is that place | Aeneas | **Adopt** | S–M | decision 43; SELF_VERIFICATION L6 | after AV1, with SELF_VERIFICATION |
| AV6 | A returned `&mut`: the put-back is derived from the body, declared otherwise | Aeneas (backward functions) | **Adapt** (amends TPD R3) | M | TPD R3; decision 43; `issues/retired/modifies-clause-for-callee-side-effects.md` | v0.3.2 |
| AV7 | Specifications run under `yo test --props` | Verus (`exec_spec`); Aeneas (examples as tests of a model) | **Adopt** | M | D11a item 4; RV-2; TPD R2 | with RV-2 (v0.3.2) |
| AV8 | The proof-only change: same erased program, same contracts | Verus (the cheat list, `--no-cheating`); Aeneas (the statement gate) | **Adopt** | S | FL-3; Q6; RV-1; D13; VERDICTS-104 "Independence" | the std sweep (v0.3.1) |
| AV9 | Triggers are inferred and reported, not written | Verus | **Adapt** | S–M | TPD §4 item 3; T4a, T4b; FSTAR F3 | with T1 |
| AV10 | Type invariants at the `_` boundary | Verus | **Later** (amends ADA_SPARK §4 item 3) | L | FV D11 (type invariants), FV Open Question 6; FSTAR F1(c) | after AV1 |
| AV11 | A panic is an obligation; integers as bounded mathematical integers | Aeneas, Verus | **Later** (evidence for an open question) | L | `issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`; D6; ADA_SPARK item 5; TPD E3 | on that question |
| AV12 | Linear ghost state (`tracked`) and permissions | Verus | **Later** | L | TPD R1; FSTAR F2; `plans/reference/MEMORY_SAFETY.md` | with R1 |
| AV13 | Prophecies: `final`, `after_borrow`, `has_resolved` | Verus (2025 on); Creusot | **Reject** | — | TPD R3 | — |

Each section: the tool's fact, Yo today, the proposal, what a model has to write, the verdict and
what would decide it. Sketches of syntax that does not exist are fenced `yo ignore`.

### AV1 Structs and tuples are datatypes; a field write is an update

**The tools.** Aeneas: "Rust's borrow checker guarantees that mutable references are unique. Aeneas
exploits this to turn references into plain values … no heap model needed"
(`documentation/aeneas-overview.md`). A struct is a record, `p.x = v` is the record with `x`
replaced, and `&Self`, `&mut Self` and `Self` receivers are the same value. Verus does the same
inside one function: "to Verus, a `&u32` is the same as a `u32`", and structs are SMT datatypes.

**Yo today.** The subset table says "structs / tuples / ref enums: in progress". On develop a struct
has no sort: `_type_sort` (`src/verifier/vc.yo:535`) knows integers, `bool`, `ArrayList` of those,
`Array(T, N)`, value enums, a type parameter and a boxed `Dyn`. P1, P3, P5, P9 and P11 are subset
errors. The machinery a struct sort needs is present for its neighbours: value enums are
`declare-datatypes` with testers and accessors; an index write `a(i) = v` already rebinds the name
to `store(a, i, v)`, "the same SSA discipline as every other `=`". SELF_VERIFICATION
L3 plans "trees as datatypes" for the compiler's `Rc` trees; no lever names the plain struct.

**Proposal.** A struct or tuple whose fields have sorts is a one-constructor datatype.
`p.f` is the accessor. `p.f = v` on an owned binding or through a `&mut` parameter rebinds `p` to
the constructor applied to the old fields with `f` replaced, and `p.a.b = v` nests two such
updates. `T(f : e, …)` is the constructor. A method call with a `&mut Self` receiver is today's
`&mut` parameter rule applied to a struct. Decision 42 is what makes this sound without a heap:
a copy is a new value, and the origin checker guarantees one writer per place.

**What a model writes:** nothing new; `ensures(p.x == v, p.y == old(p.y))` is already legal Yo.
**What it lets the verifier walk.** Directly: the 36 methods of the 7 std structs made of scalars,
any tuple of scalars, and the constructions inside the 212 "untyped callee" functions. With AV2: the
parameter obstacle of the struct receivers and struct parameters that reach no cell or raw
pointer: by §4.1's two tables, roughly 900 of the 1,578 (the receivers and named types, less the
string, float and pointer-holding ones; the second obstacle is not measured).

**Cost and risk.** M–L, in `vc.yo` only. A loop that writes `p.x` havocs all of `p` unless the
havoc set is per field; start with whole-value havoc and an invariant, as arrays do today.

**Verdict: adopt, as the first S5 lever, in the same release as AV2. Confidence 85%.** What would
decide it: Q1's spike. If structs-with-opaque-fields moves fewer than a third of the 1,578 to
`ok` or to a callee obstacle, strings (L1) stay first.
Affects: FV's subset table; DEFAULT_ON_VERIFICATION S5 and G4; SELF_VERIFICATION L3, L6, D2;
VALUES_AND_OWNERSHIP decisions 42 and 43.

### AV2 A type with no model is an opaque sort, not a subset error

**The tools.** Aeneas translates a crate whose dependencies it cannot see by emitting opaque
declarations (`TypesExternal_Template.lean`, `FunsExternal_Template.lean`) that the user fills with
models or leaves abstract. Verus marks a type `#[verifier::external_body]`: the verifier knows the
type exists and nothing about its inside.

**Yo today.** One unknown parameter type puts the whole function outside the subset, even when the
body never looks inside the value. The mechanism for the alternative exists and is used twice: a
generic `T` verifies as an uninterpreted sort ("values of it are passed through and never
compared", DEFAULT_ON_VERIFICATION.D18), and a `Box(Dyn(...))` is "opaque, passed on and matched
around but never read or compared".

**Proposal.** `_type_sort` answers an uninterpreted sort, one per type, for every type that has no
model and reaches no interior mutability and no raw pointer. Reading a field of it, or calling a
method on it, is then judged where it happens: a contracted method is used through its contract
(D11a makes that the common case), an uncontracted one is today's callee obstacle. A struct with
one such field is still a datatype (AV1); the field's sort is opaque.

**The boundary is decision 46.** An opaque value is assumed unchanged between two reads unless
something the walk sees writes it. That is false for a `RefCell`, a `Cell`, an atomic, and anything
behind a raw pointer. Aeneas excludes them by construction; Verus gives a cell a permission. Yo's
rule already exists: "A `RefCell`-reaching value is the subset error" (L3). `Io` is the open case
(Q2): 27 functions stop at it.

**What a model writes:** nothing. The report gains a count (`opaque` types per function), so a
green that rests on never looking inside a value says so (RV-6).

**Verdict: adopt with AV1, S–M. Confidence 75%.** What would decide it: the spike is this
candidate with the soundness boundary left out, run as a count. The risk is the one D11a names for
contracts outside the subset: an `ok` that proved little. The `vacuous` and `trivial` probes
already report that.
Affects: VALUES_AND_OWNERSHIP decision 46; FV's subset table; AGENT_ONLY_POSITION RV-6.

### AV3 A library type's model is declared in std, not in `vc.yo`

**The tools.** Verus: "Types used in executable code can implement View to provide a mathematical
abstraction of the type" (`vstd/view.rs`); `v@` is a `Seq`. The standard library is not verified,
it is *specified*: `pub assume_specification<T>[Vec::<T>::new]() -> (v: Vec<T>) ensures v@ ==
Seq::<T>::empty();`, 638 such items, all in the library and none in the verifier. Aeneas: a model
per std item in Lean, "Follow Rust where it matters: the same calls in the same order, and `fail`
where Rust panics" (`documentation/std-models.md`).

**Yo today.** One model exists and it lives in the verifier: `ArrayList(T)` for an integer or
`bool` `T` is recognized by its field names (`_is_array_list_shape`, `vc.yo:398`: `_ptr`,
`_length`, `_capacity`) and encoded as a `(contents, len)` pair; `get`, `pop` and `len` are
hard-wired. `seq_of(xs)` and `ms_of(a)` are builtins. `String` is outside ("string content" in the
table's last row) and is planned for v0.2.88. L4 plans `HashMap` and `HashSet` the same way. Each new
type is an edit to `vc.yo`.

**Proposal.** A type states its model once, in its own module, as a `logic` function to a ghost
collection, and its methods' contracts are written against it. The verifier's sort for the type is
the model's sort. `ArrayList(T)` for any `T` with a sort (opaque ones included) is `Seq(T)`,
`String` is `Seq(u8)`, a map is an array to `Option(V)`. The bodies that touch the raw buffer stay
`assumed()` until TPD R1 proves them.

```yo ignore
// std/string.yo. The spelling is open; the point is where it is written.
impl(String, Model(of : Seq(u8), view : logic((fn(self : &Self) -> Seq(u8))(...))));

push_str : (fn(self : &mut Self, s : &str,
  ensures(self.view() == seq_append(old(self.view()), s.view())), assumed()) -> unit)(...)
```

**What a model writes.** For a user type built from std types: nothing, the fields carry their
models. For a type over a raw buffer: one `logic` function.
**What it lets the verifier walk.** The 158 string-parameter functions, the 82 methods of `String`
and `str`, the 23 collection-of-records parameters, and it is what turns the 399 methods of
string-holding structs from "walked with an opaque field" (AV2) into "proved about that field".

**Verdict: adapt, L. It is L1 and L4 as planned, with one change: the model is declared in std.
Confidence 70%.** What would decide it: whether v0.2.88's string work can take the declared form
without slipping. If not, land strings hard-wired as planned and move both models to std with
`HashMap`. *Judgment:* the hard-wired form does not scale past three types, and a user's type over
a raw buffer has no way in at all.
Affects: SELF_VERIFICATION L1 and L4; TPD R1; FSTAR_ADOPTION_CANDIDATES F2.

### AV4 `returns(e)`: a contracted function that a specification can call

**Verus.** "The `returns` clause is syntactic sugar for an `ensures` clause": `returns e` is
`ensures r == e`. With `#[verifier::allow_in_spec]` such a function "can be used in spec mode,
where it is interpreted as equivalent to the specified return-value". `when_used_as_spec(f)` and
`dual_spec` are older forms of the same bridge.

**Yo today.** "A contracted executable function is not callable from a specification or a proof.
Its contract was proved for runs that return, and nothing runs it here" (SPEC_AND_PROOF §4.2; E0928).
So VERDICTS-104 has a fourth class of specified function, "by its definition", and a consequence it
flags: "A function used in specifications stays uncontracted". That works for `sq`. It does not
work for a function with a loop, a `requires`, or a body over a raw buffer (`len`, `is_empty`,
`contains`), which are the functions contracts mention most.

**Proposal.** `returns(e)` in a signature, with `e` an expression legal in a specification. To the
function it is `ensures(r == e)`. In a specification, a call to the function *is* `e` at the
arguments. That is sound for the reason E0928 exists: nothing assumes the executable function
returns; the specification reads a total `logic` expression. A function with `returns` counts as
specified by a contract under D11a.

```yo ignore
len : (fn(self : &Self, returns(seq_len(self.view()))) -> usize)(self._length)
```

**What a model writes.** One clause, in the shape models write best: Dafny's `function`, whose body
is its specification, is the form behind the 82.2%.

**Verdict: adopt, S, seed-gated (a new signature clause: Generation A/B). Confidence 75%.** What
would decide it: the count of E0928 hits in the std contract sweep. If the sweep never wants to
name a non-transparent function in a clause, do not build it.
Affects: SPEC_AND_PROOF §4.2 (E0928); DEFAULT_ON_VERIFICATION D11a item 2; VERDICTS-104.

### AV5 A local `&mut` to a fixed place is that place

**Aeneas.** Inside a body a borrow is a loan on a value; when it ends the value is given back.
For `let r = &mut p.a; *r = 7;` the translation is `p` with `a` replaced. No annotation exists for
it, because there is no specification language to put one in.

**Yo today.** P10: `p := &mut a; p.* = i32(5);` is a subset error. The alias model decision 43
describes ("a bound reference as an alias of its root", SELF_VERIFICATION L6) is not built for
locals. Verus was here in 2023: "explicit borrows on the right-hand side of assignments are not
supported".

**Proposal.** When a `&mut` is bound to a place written as a fixed path (a local, fields of it,
an index by a value that does not change while the borrow lives), the binding is a second name for
the path: a write through it is AV1's update of the root, a read is the accessor. The origin
checker already proves the root is not touched while the borrow lives, so the substitution needs no
side condition. A `&mut` that is rebound to a deeper place inside a loop (`cur = &mut cur.next`)
has no fixed path and stays a subset error, with its own reason (AV13 is that case).

**Verdict: adopt, S–M, after AV1; nothing for a model to write. Confidence 75%.** What would
decide when: std binds no local `&mut` at all (0 lines match `= &mut ` in its non-test files) and
101 lines match in `src/`. So this is a SELF_VERIFICATION item, and std's coverage does not wait
for it.
Affects: VALUES_AND_OWNERSHIP decision 43; SELF_VERIFICATION L6.

### AV6 A returned `&mut`: the put-back is derived from the body, declared otherwise

**The tools.** Aeneas: for `fn choose<'a, T>(b: bool, x: &'a mut T, y: &'a mut T) -> &'a mut T`
the translation is

```lean
def choose {T : Type _} (b : Bool) (x : T) (y : T) : Result (T × (T → T × T)) :=
  if b then ok (x, fun z => (z, y)) else ok (y, fun z => (x, z))
```

"The forward function is a 'get' … The backward continuation is a 'put'". The paper: backward
functions obviate "the need for prophecy variables (as in RustHorn), or after clauses (as in
Verus)". One backward function per lifetime in the result; the caller applies it where the borrow
ends, which the borrow checker knows. Verus today writes the same fact as a relation between two
unknowns: `ensures *ret == old(pair).0, *final(pair) == (*final(ret), old(pair).1)`.

**Yo today.** P6 and P12: outside the subset, and P12 is an everyday mutation, an element write
on a list. TPD R3 proposes a `released(r, …)` clause ("Assume the contract where the borrow's last
use ends, over the places in the returned origin"), gated on the first verified caller of
`index_mut`. Origins already do the grouping Aeneas does by lifetime:
`-> &mut(V, self)` names the parameter the result is carved from.

**Proposal.** Two tiers, and R3 becomes the second.

- *Derived.* A spec-transparent function whose result is a path into a parameter (`&mut p.a`,
  `&mut self._items(i)`, a `cond` or `match` of such paths) has its put-back read off the body:
  the AV1 update along that path. Its caller is AV5 with the path supplied by the callee. 13 of
  std's 21 are `index_mut`, `deref_mut` or a map's `get_or_insert`. For a modelled list,
  `xs(i) = v` is the special case the verifier can answer itself: a `store` on the contents under
  `index-in-bounds`, as a bound `Array` has today.
- *Declared.* A contracted or non-transparent one states the put-back. R3's clause is the right
  shape; this audit adds only that its content is always "the argument afterwards, as a function of
  the value written", so it can be an `ensures` over `old` and one new name for the written value,
  and needs no temporal operator.

**Verdict: adapt, M, after AV1; the list element write first (S), then the derived tier, where a
model writes nothing. Confidence 65%.** What would decide it: Q1's spike counts the functions
whose obstacle is an element write; for the rest, R3's own gate (the first verified caller of a
returned `&mut`) stands.
Affects: TPD R3; VALUES_AND_OWNERSHIP decision 43;
`issues/retired/modifies-clause-for-callee-side-effects.md`.

### AV7 Specifications run under `yo test --props`

**The tools.** Verus `exec_spec_unverified!` compiles spec functions to executable code, "ideal
for scenarios where the compiled code is not invoked in a verified project (e.g., testing
specifications on example inputs)". Aeneas requires of every std model "every example of the
documentation of the new items" as a test that the Lean build *evaluates*
(`#guard (test_…).reducesTo ()`) and that `cargo test` runs on the real function.

**Yo today.** A contract outside the subset is an assert at every return, which is D11a's
foundation. But "a clause that cannot run (it quantifies, uses `==>` or a ghost collection, or
calls a `logic` function) is trusted outright when it is not proved" (VERDICTS-104), and D11a item
4 says such a clause "does not count". Those are the clauses that say the most: every clause over a
view (AV3) is one. TPD R2 would lower bounded quantifiers to loops.

**Proposal.** In the props runner only, specification code is compiled: `logic` functions as
ordinary functions, `Seq`/`Set`/`Multiset` as plain runtime collections, a `forall` over an integer
range as a loop (R2). A clause with an unbounded quantifier stays unrunnable and is reported so.
Release and debug builds erase exactly what they erase today.

**What it checks, with nothing more for a model to write.** Std's `assumed()` contracts and every
view-based clause, against the body, on generated inputs. It is the check a model of a library
needs and Verus's 638 assumed specifications do not have.

**Verdict: adopt, M, as part of RV-2. Confidence 70%.** What would decide it: the share of
clauses in the std sweep that are unrunnable for a reason other than an unbounded quantifier. A
small share means RV-2 alone is enough.
Affects: DEFAULT_ON_VERIFICATION D11a item 4; AGENT_ONLY_POSITION RV-2; TPD R2.

### AV8 The proof-only change: same erased program, same contracts

**The tools.** Verus's guide lists how a model cheats: `assume`/`admit`, `external_body`, `axiom`,
"Changing specifications: strengthens preconditions or weakens postconditions", and "Changing
executable code … to make verification easier". Its answer is a prompt, a diffing script and
`--no-cheating`. Aeneas's campaign rules split the work in phases: statement agents write theorem
statements with `sorry` and "DO NOT attempt the mechanized proof"; a review gate checks every
statement ("Is the postcondition strong enough?"); only then do proof agents run.

**Yo today.** The first three cheats are counted or denied (`assumed`, D13). The last two are
FL-3's `contract+body` class, planned for A3. VERDICTS-104 rules that "the sweeps write each
contract without the body in context" and has no check that a later proof pass left contracts and
code alone.

**Proposal.** A change declares its class and a gate checks it:

- *contract-only:* no function body changes; the emitted C is identical with contracts off.
- *proof-only:* no `requires`, `ensures`, `returns`, `logic` body or `law` changes, and the erased
  program is identical. Yo can check the second half exactly, because ghost code, `invariant`,
  `assert` in verify mode and lemma calls are erased: the normalized C before and after must be
  byte-equal. Verus needs "parser support" for this; Yo needs `diff`.

**Verdict: adopt, S. A script for the std sweep first, then a class in `yo diff`. Confidence
85%.** What would decide it: nothing to measure. It makes D11a's "Independence" ruling a check.
ANNEAL AN2 finds a *weakened* contract with the solver; this is the cheaper gate that a proof pass
changed none.
Affects: AGENT_ONLY_POSITION FL-3, Q6 and RV-1; DEFAULT_ON_VERIFICATION D13; VERDICTS-104.

### AV9 Triggers are inferred and reported, not written

**Verus.** Every quantifier gets triggers chosen by the compiler: by default "a single trigger
group that is judged as optimal by various heuristics"; `#[trigger]` is the override. When unsure
it prints "automatically chose triggers for this expression" and asks the author to accept with
`#![auto]`; when it cannot choose, it is an error. A `broadcast` lemma is a quantifier and follows
the same rule. `--profile` ranks quantifiers by instantiations after an rlimit failure, and
`-V axiom-usage-info` lists the broadcast lemmas a proof used.

**Yo today.** User quantifiers go to MBQI ("explicit `:pattern` triggers are deferred until a
benchmark needs them", `vc.yo:4571`); three families of internal axioms carry patterns. TPD §4
item 3 builds T1, T4a, T4b and F4 together, and T4b is "a user-facing `trigger(...)`".

**Proposal.** When T1's lemmas become ambient, the trigger of a lemma is chosen by the verifier
with Verus's conservative rule and printed in `--explain` and the JSON; T4b's `trigger(...)` is the
override; "no trigger covers every bound variable" is an error at the lemma, not a timeout at a
client. T4a reports per obligation which ambient lemmas fired.

*Judgment:* a trigger is the least learnable annotation in the SMT tradition, because its effect
is a timeout somewhere else. By default a model writes none.

**Verdict: adapt, S–M, inside T1/T4. Confidence 70%.** What would decide it: T1's first twenty
lemmas. If the inferred trigger is the one a person would write for at least eighteen, inference is
the default.
Affects: TPD §4 item 3; THEOREM_PROVING_NEXT T4a and T4b; FSTAR_ADOPTION_CANDIDATES F3.

### AV10 Type invariants at the `_` boundary

**Verus.** `#[verifier::type_invariant]` on a `spec fn(self) -> bool`, only for a type with "no
fields public outside of the crate". Proved "for any constructor expression", "after any
assignment to a field" and "after any function call that takes a mutable reference". It "is not
provided to the user automatically": `use_type_invariant(&x)` asks for it. "There is no support for
'temporarily breaking' a type invariant."

**Yo today.** A non-goal of FV's first phases (its D11, Open Question 6); ADA_SPARK §4 item 3
proposes `type_invariant(T, ghost_fn)` checked at boundary exits.

**What this adds to ADA item 3.** Under D11a every method owes a contract, and without an
invariant each restates the representation's validity; with AV3 the invariant is where a view's
well-formedness lives. Keep Ada's checking points (exits of the `_` boundary): a functional update
has no "after each field assignment" moment worth an obligation. Take Verus's on-demand use only
if a quantified invariant is measured to slow clients.

**Verdict: later, L, after AV1. Confidence 60% that it is the next item after AV1 to AV4.** What
would decide it: the std sweep's count of clauses repeated across the methods of one type.
Affects: FV's D11 (type invariants) and Open Question 6; ADA_SPARK_LESSONS §4 item 3;
FSTAR_ADOPTION_CANDIDATES F1(c).

### AV11 A panic is an obligation; integers as bounded mathematical integers

**The tools.** Aeneas: every function returns `Result`; a specification says it returns `ok`.
Verus: "Whenever Verus executable code performs a mathematical operation on concrete (non-ghost)
variables, Verus makes sure that it doesn't overflow", and it "maps Rust's integer types … to SMT
integers", sending bit operations to a separate `by(bit_vector)` query because mixing them
"often fails or, worse, produces fragile proofs" (SOSP 2024 §3.3).

**Yo today.** The model wraps where safe code traps, and trap-freedom "is not an obligation yet";
the question is open with a recommendation. Integers are exact-width bit-vectors.

**Verdict: later.** Both tools made the choice the open question recommends, and D11a's first
consequence ("inside the subset a partial operation is proved or declared by a `requires`") is the
same choice for indexing and division. This audit appends that evidence to the question and
proposes nothing of its own.
Affects: `issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`;
DEFAULT_ON_VERIFICATION D6; ADA_SPARK_LESSONS item 5; TPD E3.

### AV12 Linear ghost state (`tracked`) and permissions

**Verus.** A `tracked` value is ghost and linear, checked by the borrow checker: "proof and
executable code are checked for linearity and borrowing". A `PointsTo` permission makes a raw
pointer read or write provable, which is how Verus verifies allocators and concurrent structures.

**Yo today.** No ghost parameter or field (FSTAR F2), no linear ghost. Raw pointers are `unsafe`
and outside the subset; 199 functions stop there. TPD R1 proposes a cell model for the one buffer
behind `ArrayList`.

**Verdict: later, L.** Yo's origin checker could check ghost values as Verus's borrow checker
does; the expensive half is a model writing permission-passing code. Trigger: R1 lands and a
second raw-buffer type wants the same proof.
Affects: TPD R1; FSTAR_ADOPTION_CANDIDATES F2; `plans/reference/MEMORY_SAFETY.md`.

### AV13 Prophecies: `final`, `after_borrow`, `has_resolved`

**Verus.** Since 2025 a `&mut T` is a pair of a current value and a prophesied final one.
Specifications relate them (`*final(x)`); a variable under a borrow may not be read even in a
specification; `after_borrow(x)` reads "the value `x` *will* have after its outstanding borrows
expire" and is "a little unintuitive"; `has_resolved(r)` says the reference will not be written
again; loop invariants carry `after_borrow(a) == *final(a_ref)`; prophetic values "cannot soundly
be used for termination reasoning". Creusot's `^x` is the same device, from RustHorn *(from
memory)*; Prusti uses pledges *(from memory)*.

**Why Verus needs it and Yo does not yet.** Prophecies pay for `&mut` as a first-class value: in a
`Vec<&mut T>`, in a struct, rebound in a loop to walk a list. Measured in Yo: no `&`-typed struct
field in std or `src/` (VERDICTS-37), 21 returned `&mut` in std. AV5 and AV6 cover a fixed path and
a path returned by a call without any temporal vocabulary.

**Verdict: reject. Confidence 80%.** Reopen when a function that must be verified rebinds a
`&mut` inside a loop or stores one in a holder (`Cursor(T, p)`), and the count is more than a
handful.
Affects: TPD R3.

## 6. Rejected, with the reason

| Item | Source | Why |
| --- | --- | --- |
| Translate Yo to pure Lean and prove there | Aeneas | TPD's "Do not adopt" list already declines "Lean as the primary proof path (the SymCrypt model)". New data, same verdict: 237 KLOC of Lean for 16.7 KLOC of Rust is 14:1, and agents now pay it. The gate that makes that safe is the Lean kernel; Yo's is one pinned solver. If the Lean question in `issues/questions/` is ever answered yes, Aeneas's unit (one pure function per source function) is the export shape, not a VC |
| Loops as recursive functions | Aeneas | It serves induction in a proof assistant. The havoc rule is the SMT form of the same thing |
| A serialized, borrow-explicit IR for outside tools (Charon's LLBC) | Aeneas | No consumer. PROVEN_CORE's core is the in-tree analogue |
| The `Result` monad as the reading of every function | Aeneas | It is AV11's question in another notation |
| `tracked`/`ghost`/`exec` modes on variables; `Ghost<T>`, `Tracked<T>` wrappers | Verus | SPEC_AND_PROOF chose one door, `ghost(...)`. Three variable modes are the surface models get wrong |
| `open`/`closed` on spec functions | Verus | Parked in SPEC_AND_PROOF §10 item 4. If hiding is ever built, build `opaque`/`reveal` only: Verus's guide names closed and opaque functions as a place models fail |
| `assume_specification` as an item apart from the function | Verus | Yo owns its std, so the contract sits on the function. On a declaration with no body D11a makes a contract an error |
| The `obeys_*` guard on external trait contracts | Verus | It exists because unverified impls of `PartialEq` exist. In Yo an impl inherits the trait's contract and owes the variance obligations |
| `no_unwind when c` | Verus | One way to declare a panic: its negation as a `requires` (D6) |
| EPR mode | Verus | For distributed-protocol invariants. Note for T1: Yo sends *every* user quantifier to MBQI, the procedure Verus reserves for EPR modules |
| A per-function budget attribute (`#[verifier::rlimit]`) | Verus | Verus's guide: models "tend to give Verus huge resource limits (e.g., 2000) … and hence wait for many hours". Yo's budget is one CLI value and should stay out of source |
| VerusSync, atomic invariants | Verus | Parallelism is outside the subset and async is single-threaded |
| Float specifications (`vstd/float.rs`) | Verus | 86 std functions stop at a float. No measured need |

## 7. Lessons that are not features

1. **Both tools trust the borrow checker, so a hole in Yo's is a hole in the verifier.** Verus
   "trusts the results of Rust's borrow checker"; Aeneas proves its value-based reading sound for
   programs its symbolic semantics accepts. AV1, AV5 and AV6 lean on the same fact: one writer per
   place. An unsound accept in the origin checker
   ([`BORROW_CHECKER_COMPLETENESS.md`](BORROW_CHECKER_COMPLETENESS.md)) becomes a false proof once
   structs are in the subset. This is the statement TPD's follow-up asks for ("write the
   'functional reading' down as the subset's soundness statement"): *a proof holds for a program
   the origin checker accepts without `unsafe`*. `scripts/origins-diff-rustc.sh` is then a
   verifier soundness test.
2. **Verus does not verify its standard library either.** vstd reaches `core`, `alloc` and `std`
   through 638 assumed specifications, `Vec`'s among them. Yo's ten `assumed()` lines are the same
   posture, and D11a's asserts on
   runnable clauses are a stronger one. AV7 extends that to the clauses that cannot run today.
3. **Write the statement before the proof, with a gate between.** Aeneas's campaign rules are
   D11a's "Independence" ruling with two additions worth copying into the std sweep's brief. The
   review is "a loop, not a one-shot check". And the *composability test*: "could the caller derive
   its own [functional-correctness] equality knowing only this postcondition? If not, it's too
   weak", applied to helpers and loop functions too. RV-3a's `unobserved` is the mechanical form.
4. **Give the model the library and the checker.** Verus's guide: without `vstd` in reach a model
   invents lemma names (its log shows four guesses in a row); AlgoVeri found the same for Lean
   (TPD §3). T1's lemmas must be in `yo context`, by name and statement, the day they land.
5. **Query size is a number to track.** Verus attributes its speed (others 3 to 28 times slower
   on a singly linked list, 24 to 61 on a doubly linked one; SOSP 2024 §4.1) to "queries that are
   simpler and smaller by orders of magnitude". Yo is already per obligation. Put bytes and rlimit
   used per function in the verify JSON (ANNEAL AN8's receipt), so RV-1 can ratchet them as AV1
   and AV3 grow the context.
## 8. Order

*Superseded by the order in "Census spike results (2026-12-10)" after §9, which the spike's measurements fix. This section is the order as planned before the spike.*

Step 0 is the census spike (Q1): S, a measurement, and no tree change lands. Step 1 is AV1 with AV2
and AV6's list element write (L together), sized by step 0. Step 2 is AV8 as a script and AV4 (S
each; AV4 waits for a seed). Step 3 is AV3 (L), starting from the string model of v0.2.88. Step 4
is AV7 (M), inside RV-2. Step 5 is the rest of AV6 (M) and AV9 (S–M, inside T1). AV5 goes with SELF_VERIFICATION.
AV10, AV11 and AV12 wait for their triggers.

Every step keeps the landed invariants: one pinned Z3, deterministic budgets, ghost erasure, and a
subset error instead of a guess for anything the walk cannot model.

## 9. Open questions, with recommendations

1. **What is the second obstacle?** *Recommendation:* before any of AV1 to AV3 is scheduled, run
   the spike: in a scratch worktree make `_type_sort` answer an uninterpreted sort for every type
   it does not know, and re-run VERDICTS-104's `verify-std.sh` and `summarize_verify.py` (651 s).
   The patch is not sound and does not land; the output is the next table of reasons, which sizes
   AV1, AV2 and AV3 against each other. One day.
2. **Which types may be opaque?** *Recommendation:* a type that reaches no `RefCell`, `Cell`,
   atomic, raw pointer or `Rc` of those (decision 46's line). For `Io`: opaque, on the ground that
   the verifier never reads through it and every `io` method is a contracted or uncontracted callee
   judged at the call. Confirm against `docs/en-US/CAPABILITIES.md` before building.
3. **Does a struct sort come before strings in S5?** *Recommendation:* decide from Q1; without it,
   the same release, because §4.1 shows each reaches little alone.
4. **AV3's spelling.** A trait with an associated model type, a `model(...)` clause on the type,
   or a naming convention (`view`)? *Recommendation:* a trait, so a generic function can be
   specified over "any type with a `Seq` model"; ask the surface audit AGENT_ONLY_POSITION
   requires before a grammar move.
5. **Should B4 include a Verus arm?** *Recommendation:* yes, a small one. The same twenty tasks
   in Yo, Dafny and Verus is the only way to learn where Yo's surface sits between 82% and 44%,
   and AV4, AV9 and AV13 are bets on that position.
6. **May Yo port lemma statements from `vstd`?** Verus is MIT-licensed. *Recommendation:* yes for
   T1's sequence and multiset lemmas: statements only, each proved by Yo's verifier and credited
   in the file header. vstd's default group answers "which lemmas are worth being ambient".

## Census spike results (2026-12-10)

Q1 was run: a measurement, and nothing landed. The tree was `origin/develop` `0fc20602d` (#2375),
stage 1 built with seed `yo 0.2.85` and `--std-path ./std`, Z3 5.1.0, and
`yo verify <dir> --std-path ./std --format json --jobs 4 --no-cache` over VERDICTS-104's 35 std
targets (2,135 walked functions). The patch (about 230 diff lines, `vc.yo` only), the scripts and
the raw JSON are in the scratch tree `~/Workspace/Yo-wt/v0273/research/` (`opaque-sorts-spike.md`,
`opaque-sorts-spike.diff`, `opaque-spike/`). The repository has no `plans/research/` directory, so
this section carries the write-up and the write-up is not copied in.

### The three modes

One knob, `YO_SPIKE_OPAQUE`:

- **0, baseline.** Unchanged develop. It reproduces VERDICTS-104 exactly: 2,135 functions, 2,035
  outside the subset, 1,578 "parameter outside", 163 + 212 callee, 5 refuted, 86 ok (81 vacuous).
- **1, opaque sorts.** This is AV2 with no soundness boundary. `_type_sort` answers one
  `declare-sort` per type for every non-unit type with no sort (structs, tuples, `String`, `str`,
  floats, raw pointers, cells, `Io`, collections of non-scalars). Nothing else changes: a field
  read, a construction or a method call on an opaque value meets whatever the walk does today.
- **2, opaque sorts plus uninterpreted callees.** A call to an uncontracted callee, and an
  "untyped" call (construction, `unsafe(...)`, a cast, `io.async`, a field read), becomes an
  uninterpreted function of its walked arguments. Argument writes are ignored. This is roughly
  AV2 plus AV1's accessors plus every callee specified by an opaque contract, and it is unsound
  for raw pointers and cells by design. It is a bound on what specifying the callees could buy,
  not a design.

### Summary

The first subset obstacle of each function, else its outcome:

| Class | baseline | opaque sorts | + uninterpreted callees |
| --- | ---: | ---: | ---: |
| parameter type with no sort | 1,578 | 2 | 2 |
| uncontracted callee (contract-free, not transparent) | 163 | 907 | (uninterpreted) |
| untyped callee: extern, `unsafe`, `__yo_as`, `addr_of`, closure value | 89 | 387 | (uninterpreted) |
| untyped callee: other (`io.async` 87, deref, `size_of`) | 2 | 184 | (uninterpreted) |
| untyped callee: struct or tuple construction | 121 | 171 | (uninterpreted) |
| untyped callee: field read `p.f` | not counted | 149 | (uninterpreted) |
| field or method access (`io.ctx`, `T.m` static path, other fields) | 10 | 38 | 141 |
| field or place write (`p.f = v`, `xs(i) = v`) | 2 | 37 | 86 |
| loop with no leading `invariant` | 25 | 57 | 160 |
| loop in the 3-argument `while(c, step, body)` form | in the rows above | in the rows above | 122 |
| closure, `io.async` body or labeled argument | 26 | 37 | 195 |
| module global or constant (`SIZE_MAX`, `_log_mutex`) | 8 | 9 | 85 |
| operation over an opaque value (float, rune compare) | not counted | 18 | 43 |
| enum construction with a payload | 11 | 19 | 39 |
| `&mut` argument that is not a plain name (`&mut self._args`) | not counted | not counted | 15 |
| other (struct pattern, cast, computed callee, mutated parameter) | not counted | 5 | 19 |
| **outside the subset, total** | **2,035** | **2,020** | **907** |
| ok-vacuous / ok (non-vacuous) | 81 / 5 | 96 / 5 | 1,146 / 40 |
| refuted / infeasible / contradictory / assumed | 5 / 0 / 0 / 9 | 5 / 0 / 0 / 9 | 9 / 24 / 3 / 6 |

### The second obstacle

Of the 1,578 functions whose first obstacle was a parameter type, opaque sorts remove it for 1,576.
Where they go next:

| Next obstacle with opaque sorts (mode 1) | n | share | With uninterpreted callees (mode 2) |
| --- | ---: | ---: | --- |
| uncontracted callee | 744 | 47% | 394 walk complete, 333 meet a third obstacle, 17 infeasible or ok |
| `unsafe`, extern, cast or `addr_of` call | 298 | 19% | 251 walk complete, only because the uninterpreted call hides raw code |
| `io.async` and other untyped | 182 | 12% | 144 meet a third obstacle (closure bodies) |
| struct operation: field read 149, construction 50, field write 35, field access 28, pattern 4 | 266 | 17% | 115 walk complete; the writes stay |
| loop 32, float or rune operation 18, untyped 11, enum 8, other 5 | 74 | 5% | almost all stay |
| walk complete already | 14 | 1% | not applicable |

The 744 uncontracted callees, by method name (a lexical split): 330 are `String` or collection
methods (`len` 93, `clone` 44, `new` 39, `as_str` 30, `as_bytes` 29, `to_owned` 17, `is_empty` 15 and
others), 67 are atomic `load`s, and 348 are the module's own helpers and methods (`fmt`,
`ticket_of`, `enter` and others). 555 of the 744 fail transparency with "recursive logic function
without a resolvable body".

### Opaque sorts alone change no verdict

With mode 1 there are 0 new `ok` and 0 new refutations; 14 more functions are ok-vacuous. An
opaque sort removes a subset error and proves nothing. Mode 2 gives 35 new non-vacuous `ok` and 4
new refutations; every one of the 35 obligations is an arithmetic guard (44 divisor, 28 shift, 9
index) over terms the function computes. No false proof was seen. The `ok-vacuous` count of 1,146
in mode 2 overstates reach: 251 of them rest on an uninterpreted `unsafe` call.

The 4 new refutations are std functions that can fail at run time with nothing in their contract
that excludes the input. They are filed as
`issues/2026-12-10-four-std-functions-fail-at-run-time-for-an-argument-their-contract-does-not-exclude.md`:
`h1_hash` (`hash-map.yo:78`, `% capacity` with capacity 0), `JsonValue` `Index.index` and
`IndexMut.index_mut` (`json.yo:480`, `:500`, `assert(idx < items.len())`), and `ThreadPool.new`
(`thread.yo:245`, `assert(num_threads > 0)`). The other five refutations are the baseline's rotate
helpers (`sha256.yo:96`, `sha512.yo:113`, `sha1.yo:30`, `md5.yo:163`, `hash.yo:65`,
`shift-in-width`), unchanged. The shape that AV1 removes was seen once, in a probe: P11
(`p := Point(x : a, y : b); p.x`) is refuted under uninterpreted callees because the construction
and the accessor are unrelated symbols. No std function hit it first.

### The soundness requirement AV2 inherits

An opaque `&mut` parameter has no post-state. `old(self.len())` and `self.len()` are then the same
term, so `ensures(self.len() == old(self.len()) + 1)` is unsatisfiable, and every caller's path
after `kids.push(..)` on an `ArrayList(RegexNode)` is dead. The solver's own feasibility probes
reported it: **24 `infeasible` and 3 `contradictory`** results (`std/regex/{unicode,node,parser}.yo`
and `ArrayList.insert`, lines 572, 723, 761). A proof of a dead path is vacuous, and the probes were
the only thing standing between the spike and vacuous proofs.

**AV2 must give an opaque `&mut` parameter, and an argument that a callee writes through, a
pre/post pair**: the rule lists already follow (`mutated_names`), generalized from lists to every
opaque sort. Without it the probes are the only guard. Decision 46's exclusion list stays part of
AV2 as the plan says: 298 of the 1,578 (19%) reach `unsafe`, `__yo_as` or `addr_of` next, and 67
reach an atomic.

### What it says about AV1, AV2 and AV3

1. **AV2 is the gate, and alone it proves nothing.** It is small in code (one fallback in
   `_type_sort`), and its work is the `&mut` pre/post pair above and decision 46's boundary.
2. **The second obstacle is the callee, not the struct.** 744 (47%) stop at an uncontracted callee
   and 266 (17%) at a struct operation. Q1's threshold for AV1 (fewer than a third of the 1,578
   moving to `ok` or to a callee obstacle keeps strings first) is passed: 758 (48%) move to a
   callee obstacle or a complete walk. But they move to callees, and 330 of those calls are
   `String` or collection methods. AV1 does not unlock them; models for `String`, `str` and
   `ArrayList(T)` with an opaque `T` do (L1, in AV3's declared-in-std form), together with D11a's
   contracts on std's own helpers (348).
3. **AV1 covers about 266 functions on the second obstacle, plus every field write.** Field reads
   are the bulk (149), then constructions (50) and writes (35 now, 81 once callees are specified).
   Reads alone do not need datatypes (an accessor symbol is enough to walk), but P11 shows that a
   read of a constructed value does. Writes (`self._pos = ...`, 81) and `&mut self._args` places
   (15) need AV1's update rule, and AV5 and AV6.
4. **The third obstacle is loops and closures, not types.** With callees specified, 160 loops lack
   a leading `invariant`, **122 use the 3-argument `while(c, step, body)` form the encoder rejects
   as "while with unexpected arity"**, 141 are `io.async` or closure bodies, and 66 read `Io.ctx`
   (Q2). The 3-argument `while` is a small encoder gap that no AV item names; it is filed as
   `issues/2026-12-10-the-verifier-rejects-the-three-argument-while-as-unexpected-arity.md`
   (`_while_term`, `src/verifier/vc.yo:4252`, accepts only two arguments).
5. Floats and runes (43) and globals (85) are each under 5%.

Confidence: 70% on "callees before structs". The method-name split is lexical, and mode 2's
uninterpreted callees hide raw code.

### The order (coordinator's decision, 2026-12-10)

1. **AV2, with the `&mut` pre/post pair**, in the same release as the `String`, `str` and
   `ArrayList(T)` verifier models (L1, in AV3's declared-in-std form). They go together because
   AV2 exposes calls into strings and lists and the models are what makes the calls walkable; if
   only one of them fits, it is the strings, because AV1's reads can be walked through accessor
   symbols in the meantime and string calls cannot.
2. **AV1 next.** About 266 functions on the second obstacle, mostly reads; writes after.
3. **D11a contracts on std's own helpers** (348 functions) as the third lever. It is not an AV
   item: it is the work D11a already requires, and the census says it is worth as much as AV1.
4. **A new small item: the 3-argument `while(c, step, body)` form in the verifier encoder** (122
   functions; the issue above). It is S in size, independent of AV1 to AV3, and can land at any
   point.
5. **AV3's general form** (a trait with an associated model type, for `HashMap` and the rest) at
   v0.3.1 or later.

This order replaces §8 where they differ: §8 put AV1 and AV2 together first and the string model
at step 3.

## 10. Sources

Read on 2026-12-09. Clones are shallow and read-only, under `~/Workspace/Yo-wt/v0273/research/`;
nothing in them was built or run.

- **Aeneas**, [AeneasVerif/aeneas](https://github.com/AeneasVerif/aeneas) at
  `0a8562fa5bf989a4ecfd7d89af51f6b70509142b` (2026-12-07): `README.md`, and under
  `documentation/`: `aeneas-overview.md`, `std-models.md`, and the skills
  `launching-proof-agents` and `verification-campaigns` (in part).
- **Charon**, [AeneasVerif/charon](https://github.com/AeneasVerif/charon) at
  `6bb4297d7e86a59e57a804d729e0820467eaca0d` (2026-12-08): `README.md` only.
- **Verus**, [verus-lang/verus](https://github.com/verus-lang/verus) at
  `3c691b20b53303266952c27a75e6abbaa9b3f9dd` (2026-12-08): thirty pages of the guide's sources
  under `source/docs/guide/src/` (the modes, `mutable-references.md`, `broadcast_proof.md`,
  `opaque.md`, the `reference-*.md` pages on type invariants, `assume_specification`, `returns`,
  the unwinding signature and attributes, `tcb.md`, `verus-guarantees.md`, `llmforverusproof.md`,
  `exec_spec.md`, `trigger-annotations.md`, `profiling.md`, `checklist.md`, `features.md`); in
  `vstd`: `view.rs`, `mut_ref.rs`, `vstd.rs` (the default group) and counts by `grep`; the
  prophecy diagnostics in `source/vir/src/modes.rs`.
  The date of the prophecy model is from the PR list (`gh api search/issues`, #1812 "add several
  key building blocks for general mut ref support", merged 2025-08-06, and its `new-mut-ref`
  successors).
- Ho and Protzenko, *Aeneas: Rust Verification by Functional Translation*, ICFP 2022,
  [arXiv 2206.07185v2](https://arxiv.org/abs/2206.07185): the abstract, and §1, §3 and §4 in a text
  scrape of the PDF (quotes checked against it; figures not read).
- Abstracts only: Ho, Fromherz and Protzenko, *Sound Borrow-Checking for Rust via Symbolic
  Semantics*, ICFP 2024, [arXiv 2404.02680](https://arxiv.org/abs/2404.02680); Ho et al., *Scaling
  Verification of Cryptographic Software with Aeneas, Rust, and Lean*,
  [arXiv 2609.15648](https://arxiv.org/abs/2609.15648) (2026-09-14).
- Lattuada et al., *Verus: Verifying Rust Programs using Linear Ghost Types*, OOPSLA 2023,
  [arXiv 2303.05491v2](https://arxiv.org/abs/2303.05491): §1, §2, §4, §5, §7 to §9 through the
  HTML rendering (the first 100,000 of 138,018 characters; related work not read).
- Lattuada et al., *Verus: A Practical Foundation for Systems Verification*, SOSP 2024,
  [doi:10.1145/3694715.3695952](https://doi.org/10.1145/3694715.3695952): §3.1, §3.3 (in part),
  §4.1, §4.2 in a text scrape of the authors' PDF. The scrape drops some glyphs: "3 to 28" and
  "24 to 61" are read from "328" and "2461", consistent with the "3–61×" a search result reports
  for the abstract. Figures 7 to 9 were not read.
- Creusot and Prusti: *(from memory)*, used only as the comparison in AV13.
- The census spike (2026-12-10): `~/Workspace/Yo-wt/v0273/research/opaque-sorts-spike.md`, its patch
  `opaque-sorts-spike.diff` and the raw data in `opaque-spike/` (`run.sh`, `census.py`,
  `census-out.txt`, `mode{0,1,2}/`).
- In-tree: the companions in the banner; `src/verifier/vc.yo` and `encode.yo`;
  `docs/en-US/FORMAL_VERIFICATION.md`; VERDICTS-104's census in
  `~/Workspace/Yo-wt/v0273/fable/v104-probes/`. This audit's census scripts and probes are in
  `~/Workspace/Yo-wt/v0273/fable/aeneas-verus-probes/`.
