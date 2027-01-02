# One lowered form (YIR): what every reader after the evaluator reads

**Status: BUILT. The lowering, the loans pass over it, the C printer (the default from v0.2.98) and the LLVM printer
read one form, and the emitter that walked the evaluated tree is deleted (v0.2.99, step 4b). What is open is L8 and L9
(§8.1). What follows was written before the work: §15 lists the decisions of an emitter that is gone, and
`YO_EMIT_VIA`, `DROPS.tsv` and `YO_CHECK_RECORDS` are gone with it.**

**DECIDED 2026-12-23 and SCHEDULED BEFORE v0.3.0 by the amendment of the same day (§14).
The first decision is the design audit's that the maintainer asked for on issue #2681 ("adding IR to Yo"), adopted
with the PR that added this file, under the standing instruction to take the adviser's recommendation on a design
matter. The maintainer then asked for the whole form before v0.3.x, and §14 is that plan: the lowering, the loans
pass as the checker (B1 to B4), the C emitter printing YIR and the tree emitter deleted, in v0.2.95 to v0.2.99,
with v0.3.0 cut after them.** Registry rows: `LOWERED_IR.L-D1` to `L-D8` (§13); L-D5 is superseded by L-D6.

> **Amended 2026-12-23, second decision (§14).** Where §14 and an earlier section differ, §14 holds. It replaces
> the releases of §8.1, the gate of §8.3, the sentence of §8.2 that the printer waits for the lowering's gate, and
> the 10% bound of §8.5, and it marks each of those places. The form (§5), the dump (§6), the validator (§7), the
> oracles (§8.2), the sizes (§8.4) and the case against (§9) stand.
>
> **Amended 2026-12-25 (§16; [`LLVM_BACKEND`](LLVM_BACKEND.md), VERDICTS-137).** The form has a second printer, of
> LLVM IR, written beside the campaign as a reader. §16 says on what terms, what the form gains for it (A1 to A4) and
> what the printer lanes keep as data (R1 to R4). The rows it binds in §14.4 are marked. Nothing of the campaign's
> gates, zones or releases changes.

Touches: LOAN_FACTS_PASS.B0, VERDICTS-130.no-new-origin-surface-until-b3

The first row's rule stands. What changes is where its tables live and what its size limit means (§4, §10). The
second row's rule stands too, and §14.6 says how an open S1 is handled under it until the pass decides.

The form is internal. It adds no syntax, no type and no diagnostic code a user meets.
Read on `origin/develop` `f61a86e46a`; every count below is from that tree and §13 has the commands.
Nothing was built or run. *Judgment* marks an assessment, and every size and every lane-week in this file is one.

## 1. The decisions

| # | Question | Decision |
| --- | --- | --- |
| L-D1 | Does Yo get an IR? | **Yes, one.** YIR is the evaluated body made explicit: typed, with every place, move, copy, borrow, drop, storage end, run-time check and jump spelled. It is built once per evaluated body, and the borrow facts, the C emitter, a later WebAssembly emitter, the analyses and the proved core read it. No reader lowers the tree again. *Amended 2026-12-25: an LLVM IR printer reads it too (§16)* |
| L-D2 | One form or several? | **One data structure with three phases** (`built`, `checked`, `emit`). A body is *open* (its types name type variables: a generic body's definition-time trial) or *closed* (one instantiation). Loans, liveness and the control-flow graph are tables derived from it, not forms of their own. Core Yo ([`PROVEN_CORE`](PROVEN_CORE.md)) is the fragment of YIR that has a Lean specification, and the YIR of [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) D3 is this one |
| L-D3 | In which order? | **B1 builds YIR's first slice.** The loan-facts builder writes YIR's body tables (`src/yir/`), and the pass derives its loans and flows from them. Nothing waits: B1 to B3 stay in v0.3.1 with their gates. The ruling's limit of 8,000 lines on the builder no longer sends the facts to codegen's emission points (§4.3) |
| L-D4 | What guards the form? | **A validator after the lowering and after every pass**, with a rule per invariant and a refused body per rule (§7), and **a deterministic text dump** (§6). From L7 the C emitter prints only a body the validator passed |
| L-D5 | When does the C emitter move? | *Superseded by L-D6 on 2026-12-23.* It read: "Only through a gate read from B3's data (§8.3). Until it passes, YIR is the form of the analyses and the tree emitter stays." The switch function by function, the comparison of both emitters on every test and the deletion at the flip (§8.2) stand |
| L-D6 | When, after the maintainer's request? | **Before v0.3.0** (§14). "Needed" is decided. The lowering's faithfulness is a state measured on a commit, not 14 nights (§14.5). The flip is two releases: the default changes, then the tree emitter is deleted. v0.3.0 is cut after the deletion |
| L-D7 | What is frozen meanwhile? | **The tree emitter takes fixes only, and each fix has its twin** (§14.7): its test passes under `YO_EMIT_VIA=yir`, or a row of `tests/yir/known-failing.tsv` says why not, and the flip needs that file empty. `src/yir/` has one owner. No head, recorded lowering or emitted form lands without its lowering |
| L-D8 | And the borrow checker? | **B1 to B4 come before v0.3.0 too** (§14.6), a release ahead of the flip. Until the pass decides, an S1 that needs a new rule in the tree checker waits for the pass with its issue doc and its corpus row; a wall that fails closed and a fix already in its gate land; what the pass never owns is fixed where it is |

Not decided here: [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) §3 (the backend itself) and any rung of
[`PROVEN_CORE`](PROVEN_CORE.md). B4 of [`VERDICTS-130`](../verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md)
was in this list until L-D8.

## 2. The need

### 2.1 Who reads the evaluated tree today

The tree has two node types, `Atom` and `FnCall` (`src/expr.yo`), and 265 head constants (61 `BK_*`, 204 `BF_*`).
What a node means at run time is in `ExprInfo` and in 80 process-wide tables of `src/expr-info.yo`. Each reader
below dispatches on the heads again and follows the recorded lowerings itself.

| Reader | Where | Lines | What it re-derives |
| --- | --- | --- | --- |
| The C emitter | `src/codegen/exprs/`, `functions/`, `utils/` | 27,183 in `exprs/` alone; 45,377 outside the C runtime templates | evaluation order and hoisting (`sequence_operand`), C temporaries, places as C text, where each drop list is emitted (16 files read `deferred_drop_expressions`), calling conventions. It makes 305 `get_expr_info` calls, uses 75 of the 321 top-level names of `expr-info.yo` and imports 20 evaluator modules |
| Reachable functions and types | `codegen/functions/collection.yo`, `types/collection.yo` | 2,514 | which calls a body makes |
| Async state machines | `codegen/async/state-machine.yo` and three helpers; `codegen/exprs/async.yo`, `await.yo` | 2,958 + 4,834 | what is live across an `await`, by `evaluator/shared/suspension-analysis.yo` and `async/await-analysis.yo` (2,666) |
| Generators and coroutines | `evaluator/builtins/gen.yo`, `codegen/exprs/gen.yo` | 5,479 + 1,044 | liveness across a `yield`, by a walk of its own (`_live_before`) |
| The verifier's walk | `src/verifier/vc.yo` | 12,285 | the body as terms; reached only by tests since PROOF_KERNEL K0, and the base of K4 |
| Mutation summaries | `evaluator/effects/mutation-summary.yo` | 4,654 | which places a callee may write |
| The borrow checker's look-ahead | `local_borrow_range_of`, `_lb_mentions` (`evaluator/utils.yo`) | part of about 10,700 | liveness, by scanning later statements for a name |

The lowerings: `if` and `for` are rewritten before evaluation; 10 evaluator files record a rewritten node
(`expr_info_set_lowered_to`, `record_lowering`: `try`, the clone expansion, casts, the rewritten assignments, the
contract checks, the arm tests, the step pin), and 22 files read or name the record. The evaluator's drop elaboration is a
lowering too: it writes `__yo_drop` call nodes into per-block lists.

Three more lowerings of the same tree are planned, each as its own walk: the loan-facts builder (B1, v0.3.1,
estimated at 6,400 to 8,550 lines by its own design, `LOAN_FACTS_PASS.md` §8.4), the Core printer of PROVEN_CORE
P1, and the YIR of DIRECT_WASM_BACKEND W2. Issue #2681 found that the last two do not cite each other. The first
was not in its reading list, and it is the one with a release.

### 2.2 Which bugs come from readers that disagree

**Method.** The population is the 983 files of `issues/fixed/` whose name starts with a date from 2026-10-24 to
2026-12-23 (405 S2, 340 S1, 211 S3, 27 with no severity line). 48 of them were drawn with Python's
`random.sample` under seed 2681, and for each the title, the severity line and the root-cause section were read
and put in one class. The classing is mine.

| Class | Meaning | Of 48 | S1 among them |
| --- | --- | --- | --- |
| A | A later reader, or a lowering, derived a fact again and got it wrong: the emitter's evaluation order, a temporary's life across an `await`, a place spelled as C text, a type resolved per site; an analysis walk that missed a form; a lowering written as surface syntax that a surface rule then refused | 17 | 6 |
| B | A borrow or origin rule applied per AST form (the classes of VERDICTS-130 §2) | 4 | 3 |
| C | The emitter alone, with no second reader (a declaration's order, a type matched by its name) | 2 | 1 |
| M | The evaluator's own drop schedule | 1 | 1 |
| E | One rule of the evaluator or the type system | 9 | 1 |
| R | Runtime, std, CLI, formatter, CI, docs, tests, performance, a design question | 15 | 0 |

Class A is 35% of the sample (17 of 48; the 95% interval is about 22% to 49%), so between about 220 and 480 of
the 983. Within A: 11 are the emitter's own derivations, 4 are analysis walks (the generator's liveness, the
mutation summary, and two in the verifier's walk, one of them repeated in the contract lowering), 2 are
lowerings written as surface syntax. Of the 12 S1 in the sample, 6 are class A and 3 class B.

**Without reading:** 215 of the 983 cite a file under `src/codegen/` (96 of the 340 S1); 87 say that `yo check`
passed and the C was invalid, was refused or failed to transpile (28 S1); 18 name a dead C local or a value across
an `await` (14 S1). By week of filing, open docs included, the S1s that cite `src/codegen/` were 17, 14, 14, 14, 8,
4, 8, 7 and 10. The count fell while VALUES_BY_DEFAULT closed and has not gone to zero.

**What this does not show.** These nine weeks hold the largest change the compiler has had (values by default,
the deref flip, fat references, allocation-free async), so the rate overstates a quiet tree. And a form does not
make a class A bug impossible. It moves the fact to one place, where a validator can refuse a body that breaks an
invariant. A missed case in one lowering is still a bug.

## 3. One form, and what each consumer needs of it

| Consumer | Needs | Phase | Open bodies |
| --- | --- | --- | --- |
| Borrow facts (B1 to B4) | places with their paths, the mode of each `ref`, every access in evaluation order, storage ends, drops with `uses-origins`, a call's definition signature, types for the origin positions | `built` | yes, later (a generic body checked once, the v0.3.1 item on uninstantiated std bodies) |
| Moves and drops | every move and copy, every drop and storage end on every path | `built` | yes |
| Contracts | a `check` statement per run-time clause and per implicit guard, with its clause's id | `built` | yes |
| The C emitter | all of it, and each computation: the operator, the resolved callee, constants, layouts | `emit` | no |
| Optimization (CODEGEN_PERFORMANCE CP2f) | the `check` statements and the control-flow graph: its range pass removes a guard it proves | `checked` | no |
| A WebAssembly emitter (W3) | structured regions, typed indirect calls, frames for `await` and `yield` | `emit` | no |
| An LLVM IR printer (*added 2026-12-25*, [`LLVM_BACKEND`](LLVM_BACKEND.md)) | all of it, as the C emitter; and what the C compiler would otherwise supply: an extern named as one, a frame as data, the meaning of every operator (§16, A1 to A4) | `emit` | no |
| The proved core (P1, P2, P4) | a small closed fragment with a written semantics; the validator's rules as the start of the Core checker | `checked` | no |
| A cache across processes | a body as flat tables with no environment graph, keyed and hashed | any | not planned here (*judgment*: YIR is the first artefact of a body that could be stored; INCREMENTAL_COMPILATION's cross-process phase stopped at the environment graph) |

One form serves them because of three facts about Yo.

- **A body is evaluated per instantiation.** A generic body gets a definition-time trial with its type variables
  abstract, and each specialization is a clone of the body evaluated again (`calls/comptime-fn.yo`; 23.3% of
  `check`'s CPU, EVALUATOR_PERFORMANCE §2). The checker checks each of those evaluations today. So one hook serves
  both sides of the split that Rust has to bridge: the body's end, where the trial gives an open YIR body and a
  specialization a closed one. YIR is not instantiated by substitution: a compile-time `cond` or `match` on a type
  and an unrolled loop give two instantiations different statements. If EVALUATOR_PERFORMANCE D3 stops `check`
  from evaluating a bounds-checked body per instantiation, the loans pass reads the open body, and `compile` still
  evaluates each instantiation that is emitted.
- **Compile-time execution is not a consumer.** The evaluator is the interpreter, and it makes the types the IR
  needs. YIR starts where no compile-time value is left.
- **The contracts stay source.** A clause that runs is a `check` over places. A clause that cannot run (`logic`,
  a quantifier, `ghost`) has no statement, and its text stays with the function's signature, where the verifier's
  walk finds it.

**How others cut it**, where it decided something here:

- **Rust.** One MIR with phases, and a validator that knows the phase. The borrow check reads the MIR that drop
  elaboration and code generation then read, so they cannot disagree about a move. Taken: one structure, phases,
  facts as an analysis of it. Not taken: a polymorphic MIR instantiated at code generation (the first bullet).
- **Swift.** SIL has a text form in which its tests are written, and a verifier that checks after every pass that
  each owned value is consumed exactly once. Taken: the dump and the validator are stage 1, and rule V8.
- **Zig.** Semantic analysis evaluates compile-time code and emits AIR per function instance: typed, structured
  (blocks, loops and breaks to a block), with liveness beside it, and its C backend prints AIR. It is the closest
  precedent: an IR built after compile-time evaluation, per instance, printed as C. Taken: regions, not a free
  graph.
- **Hylo.** The ownership checks are three passes, 1,802 lines, over one IR with explicit access instructions
  (HYLO_ADOPTION_CANDIDATES H12, parked "when a lowered IR exists for another reason").
- **Blood.** A second pass re-checks the lowered program with its drops in place (14 rules, 10,844 lines), and the
  emitter accepts only a unit that pass has passed (BLOOD_ADOPTION_CANDIDATES BL10). Taken: L-D4's last sentence.
  Not taken: an interpreter of the IR for compile-time code.
- **Rattle.** Its borrow checker reads the typed body and its MIR is separate, and that is safe there because a
  kernel rechecks every ownership derivation. Yo has no kernel behind its checker, so a second lowering that
  nothing compares with the first is a risk Rattle does not carry.
- **Austral.** No IR: the linearity check runs on the typed tree, and the compiler is small on purpose. That is
  the honest alternative for a language without compile-time evaluation, closures, `dyn`, `async` and `gen`. Yo has
  them, and 11 recorded lowerings.

## 4. The order

### 4.1 The three facts of B1's design

`LOAN_FACTS_PASS.md` as merged (2026-12-23) says three things that bear on the order.

1. **B1's builder is estimated at 6,400 to 8,550 lines**, against the ruling's 4,000 to 5,000 and its limit of
   8,000, above which "the facts should come from codegen's own emission points". A checkpoint at 4,500 lines
   sends it back to the adviser.
2. **It re-derives what the emitter also derives**: places and their types, moves and copies, drops, the recorded
   lowerings. Four rules of its first text were unsound by hand, and a fifth after the corrections, until a program
   was run against the checker.
3. **It sees only bodies that evaluate**, so about 90 rejection sites must record and go on. That is needed with
   or without an IR.

Read for an IR: (1) and (2) say that B1 is already a lowering of the whole body, about a quarter the size of
`codegen/exprs/`. A walk that large is worth writing once. If only the loans pass reads its output, the same 30
forms are lowered again for Core and again for the C emitter. If the emitter is to read it one day, the months in which
two lowerings exist are not waste: comparing a second lowering with the incumbent over the corpus every night
(`DROPS.tsv`) is the test a replacement needs.

Read against an IR: (2) is the warning. A lowering written by reading the evaluator was wrong in five places in
a text a reviewer had already read. The complete lowering is about twice that surface (§8.4). And (1) says
the first slice alone may slip v0.3.1. An IR does not make B1 smaller or safer. It gives its output more readers.

(3) is neutral on the order and is the part that can start first: it touches only the evaluator, it changes
nothing without the knob, and every option below needs it.

### 4.2 The options

| Option | Cost now | Thrown away later | Effect on v0.3.1 |
| --- | --- | --- | --- |
| **(a) B1 builds YIR's first slice** (chosen) | The tables are named and placed as YIR's; the dump and the structural validator rules come with B1: 1,000 to 1,800 lines outside the builder and about three lane-days (*judgment*) | Nothing if the form holds. If the emitter never moves (§8.3 says no), the regret is those three days: the dump and the checks serve the pass anyway | B1 to B3 keep their release and gates |
| (b) The complete IR first, the emitter moved, then the pass on it | 11 to 15 lane-weeks before any second opinion exists | Nothing | B3 leaves v0.3.1 by two to three months. Claim (S) keeps one instrument fewer, and "no new accepted origin surface until B3" holds theme 1 for as long |
| (c) B1 as designed, re-based on an IR later | Nothing | The builder's tables and its in-line `relate` calls are rewritten (1,500 to 3,000 lines), B2's corpus gate and ablation run again and B3's 14 nights again (three weeks at least). If B4 has landed by then, the checker the builder was compared with is deleted, and a re-based builder has no second opinion | None now. One more independent reader until then, which is the fault issue #2681 names |
| (d) The facts from the emitter's emission points (the ruling's fallback) | The emitter prints facts as it emits. It removes `LOAN_FACTS_PASS` §4.4 and the state-machine row (at most 1,000 to 1,400 lines of the builder) "and nothing else that is certain" | Everything, when the tree emitter is replaced | `yo check` must run the emitter's walk on every body, rejected ones included. Emission is 29.3% of a self-compile (PARALLEL_COMPILATION §1, measured 2026-10-16), so the pass stays a CI job |

The argument that decides between (a) and (c) is B4. The pass is validated against the checker for 14 nights and
then the checker is deleted. The builder's output must have its final shape before those nights start.

### 4.3 What L-D3 changes in B1, exactly

1. **The tables `local`, `place` and `step` are YIR's** (§5), in `src/yir/`, and the builder is
   `src/evaluator/yir-build.yo`. `loan`, `origin variable`, `flow`, `equality`, `known`, `bound` and `recorded
   rejection` stay the pass's, in `src/evaluator/loans/`, keyed by YIR's ids.
2. **The pass derives its facts from the body.** `relate` is called by a function over a finished YIR body
   (`loans/derive.yo`), not by the builder. So a `call` statement carries the definition's id and the type
   arguments it was instantiated with, and "two types of different shapes" is validator rule V4. The loans
   directory imports `src/yir/` and `src/types/` and nothing of the evaluator (no script
   checks it).
3. **The builder lowers any body.** "No facts for a body that holds no loan" becomes a value of the knob
   (`YO_YIR=loans`, the default under `YO_BORROW_FACTS`), not a property of the builder. `YO_YIR=all` lowers every
   body, for the drop comparison and for L2's coverage number. B1's CPU gate (at most 5% on `check ./src`) is
   measured under `loans`.
4. **A temporary per effect.** B1 gives a temporary to a sub-expression whose type has an origin position or that
   is lent. YIR adds: one that owns a value with drop glue, and one whose evaluation calls or can trap. The value
   of a sub-expression with none of these stays an operand of its statement (§5.3).
5. **The place-type check and the `move`/`copy` check of B1's gate are validator rules V3 and V7.**
   `YO_BORROW_FACTS=dump` prints the dump of §6 and then the pass's tables.
6. **The limit of 8,000 lines is re-read.** It was the size above which a walk beside the emitter's is not worth
   having. Under L-D1 the builder is the first part of the one lowering (§8.4 puts the whole at 12,000 to 18,000
   lines), so its size alone stops nothing, and option (d) is closed. The checkpoint stays, and reports two
   things: the line count, and for the bodies of `./std` lowered at that point, how many have the same drops and
   storage ends as the emitter's trace. `YO_DROP_TRACE` therefore moves from B3 to the checkpoint (a day or two of
   B3's work, done earlier). **B1 stops for the adviser on the other half of the ruling's reason, disagreement:**
   when a difference's cause is a decision the emitter takes from state the evaluator does not record. A list the
   builder misread is a bug of the builder and stops nothing. A decision only the emitter knows must first move
   into a record both read, and from L4 into the lowering.
7. **The routed rejections may land first**, as their own PR, before the builder.

The line count of `LOAN_FACTS_PASS.md` §8.4 is unchanged by 1 to 5 (*judgment*: `facts.yo`'s 500 to 700 lines
become `src/yir/body.yo` and `dump.yo`, and the `relate` glue leaves the builder for `derive.yo`).

## 5. The form

Per body. Every id is a dense index of its body, as B1 has it.

### 5.1 The body

| Field | Content |
| --- | --- |
| `key` | the body's root node, printed `<module>:<row>:<col>#<node>`, and beside it the instance: the specialization and the impl's generic bindings (`LOAN_FACTS_PASS` §2, corrected 2026-12-23: it was "the function's id", which the evaluator's hook and codegen do not share). `body_key` in `src/yir/body.yo` is the one function that makes and prints it |
| `kind` | `fn`, `closure`, `async`, `gen`, `coro`, `init` (a module-level initializer), `test` |
| `phase` | `built`, `checked`, `emit` |
| `closed` | no type of a local names a type variable |
| `complete` | no `opaque` rvalue (§5.3) is left |
| `signature` | the parameter locals in order, the result local, the capture record's local when the body is a literal's, the named origins and what is `known` between them. What a local is to its body (a parameter, the result, the capture record, a global, or a local whose storage the body owns) is read from here, also after the frames pass has made the local a `frame` one. Further the written clauses (`clauses`: kind, index among its owner's clauses, token, whether it runs, the loop's region for a loop's clause) and `assumed` (PROOF_KERNEL §11.4, Y4). Two kinds are not clauses the program wrote as such and are rows for one reason, that a body uses them without checking them: `refinement`, the promise of a refined parameter (`about` names the parameter's local), and `lemma`, the fact of a lemma the body cites with `ghost(lem(…))`. With a `requires` that cannot run they are all a body assumes, so a reader answers "refuted" only for a body in which it used every such row (ruling of 2026-12-25). Rows that are missing say nothing: `clauses_recorded` is set by the builder once every clause, refined parameter and cited lemma of the body has its row, and the dump prints `clauses not recorded` for a body that does not say so (a body with a loop unrolled at compile time that wrote an `invariant`) |
| `loops` | one row for a `loop` region whose loop is named: the region, the loop's node and token (Y5). Its `invariant` and `decreases` clauses are the signature's clauses whose region it is |
| `headers`, `c_objects`, `externs_named` | **an extern is named as one in the body** (asked by the LLVM reader, 2026-12-25, A1). A callee's `FnRef` has a `linkage`: `yo` (a body of the program), `c symbol` (`extern("c", …)`: the linker's name), `c header` (`c_include`: the spelling and the headers that declare it, a range of `headers`; it may be a macro, an inline function or an enumerator, so it is no linker symbol) or `runtime` (`extern("Yo", …)`). A C object the body names (`errno`, `stdout`, `EAGAIN`, `SIZE_MAX`) is a `global` local with a row in `c_objects` that gives its linkage; to the loans pass it stays a global. `externs_named` is the builder's word that every extern callee has its linkage and every C object its row: until it is set, a `yo` linkage and a global with no row say nothing. No reader looks a name up in the evaluator's registries to learn any of this |
| `slot_literals` | **a literal that is judged by its slot is named in the body** (asked by the loans pass, 2026-12-25, O3-tv). The locals that hold the record of a closure literal which stands where a parameter of the callee wants a function value, or the reference to it where the parameter is a `&mut Impl(FnMut(...))`: the pass judges such a literal by the slot as the callee's definition writes it (LOAN_FACTS_PASS §4.6), and a record with no row by the literal's own body, as before. The lowering of the call says it (`BodyBuilder.judge_by_slot`), since only it sees that the argument is a literal; the dump prints `slot literal _N`. No other reader uses the table |
| `data`, `data_items`, `Static.value` | **what a static holds is data in the body** (asked by the LLVM reader, 2026-12-25). A static's `text` is what the dump prints in the operand and no reader's input. Its `value` is a row of `data`, a value known before the program runs, with its type: `scalar` (an integer, a float, a boolean or a raw pointer's bits, the text read in the type as a constant's is; at a type of a C header, `atomic_size_t`, the number that initializes the object), `bytes` (the bytes of a `str` or a compile-time string as they are in memory), parts (a struct, a tuple, an array, a variant or a union's field, built as the `aggregate` of that kind builds it, from earlier rows), `fn` (a function's address), `address` (the address of a static of the body, or of a part of it by a path; a wide one carries the object's length: bytes of a `bytes`, elements of an array) and `zeroed`. The value's type is the pointee of the static's type. The lowering fills them when the walk is done (`yir-build/static-data.yo`), from the value the evaluator has at the place that entered the static. A value with no row leaves the static without one: the run's report counts it (`static without data: …`), and a reader that must write the object does not print that body. A constant that holds the address of another one, or of a part of one, has an `address` row with that object's static and the path. `addr_of(NAME)` of a constant is the `addr_of` rvalue of its place, not a constant. A program may write a constant's object through `addr_of`, so a reader may not take one for read-only memory. The dump prints `data dN  <type>  <what>` and `static <id>  dN` |
| `Static.id` | **one id is one object, and a body has one row for it** (ruled 2026-12-26; families-19 gave `&P.b.n` an id of its own, so two ids named one object). A row is always a whole constant. A part of one is the whole's row and a path into it. In a statement the path is a place's: `t = use(static P)`, then `ref(&, t.*.b.n)`, or `addr_of(t.*.b.n)` for a raw pointer; an element is `index(i)` with `i = use(const 1)`, and no check, since the evaluator had the index. The loans pass reads it as any place through a `&(T, static)`: the part is `static` too, and no loan is of the frame. In data it is the path of `address`: at each step the index of a field or of an element (`address P.1.0` in the dump). The id is `constant_object_key` (`src/constant-object.yo`), which the C backend shares: imports and re-exports have the exporter's, an instance and an unrolled turn have their own. An object has one type: a constant with no type of its own (a number, or an array of numbers), which each slot gives one, is one object for each type it is lent at, and its id ends in that type. The shared function makes the whole id, the type in it; no backend spells one by hand, since under `YO_EMIT_VIA=auto` the tree emitter and the printer write one C file. V1 refuses a second row with one id, and V4 a path that leads to no part or to one of another type. No rule can see a part that was given a new id: the lowering must not make one |
| `Const.value`, `consts_valued` | **a constant that is no scalar is data in the body** (asked by the LLVM printer, 2026-12-25). A constant's `value` is a row of `data` of the constant's own type: a struct, a tuple, an array, an enum (one without fields too), a string. A scalar has none, its `text` is its value; a `()` has none, and an asm template has none (its `asms` row has it in pieces). The lowering fills them when the walk is done, before the statics, at the type each constant has then, and sets `consts_valued`; with that set V1 refuses such a constant without a row. It refuses a scalar with one always. The run's report says why one has none (`constant without data: …`) |
| `OriginKind.Item` | **what a body's `yield`s hand out has a named origin of its own kind** (asked for the suspend lane, 2026-12-25): one for the item type of the body, live for the rest of the body as a result's is. A `coro`'s final value has a `result` (LOAN_FACTS_PASS §5.4) |
| `locals`, `places`, `stmts`, `regions` | the tables below |
| `rejections` | what the checker rejected in this body under the knob. A body with one is never emitted |

**`init`.** The root is the statement and the result is `()`. The binding is a `global` local: no `storage_dead`, no
drop. A binding finishes its right side before the store, because what it calls may read the global, which is zeroed
until then; an assignment saves the old value as everywhere. The bodies run in the order the evaluator recorded them,
before `main`, and a `thread_local`'s at its first use on each thread: that order is the program's, not a body's, so an
emitter reads it from the list. The C `main` wrapper is not a body. The evaluator refuses a top-level statement that
would run and is none of these (`f();`, `p.a = v;`, `if`, `while`, `{ a, b } := f();`), from v0.2.94 on; one that
reaches the builder is a statement the evaluator should have refused, the fault `module-statement`.

**`test`.** One parameter, the `io` the evaluator puts in its scope. The batch `yo test` compiles holds the same bodies
as arms of its `main`, an ordinary function.

### 5.2 Locals and places

- **A local** has an id, a kind, a type (the evaluator's `TypeValue`, the slot type for a reference binding), the
  source name if it has one, its declaration token, and the region that owns its storage. Kinds: `param`, `named`,
  `temp`, `hidden`, `old`, `captures`, `result`, `global`, `global-mut` (as `LOAN_FACTS_PASS` §3), and `frame`
  from L6.
- **A name the program did not write is no name of the body.** A variable the parser or the evaluator minted
  (`__yo_tpl_<n>`, `__yo_try_s_<n>`, `__yo_contract_ret_<n>`, `__yo_contract_old_<n>`, `__yo_discard_<n>`, …) is a
  `hidden` local with no name, entered in one place, `Lower.declare`; an `old` local keeps its kind and has no name
  either. Minted means: the name is in the `__yo_` namespace and the lexer did not make its token
  (`TokenData.written` is false), the fact E0407 is judged by. The prefix alone would be the same test in a user
  module, where no binder of any form may be spelled `__yo_` (`tests/reserved-yo-namespace.test.yo`), and it is not
  the same in std, which may bind one. A counter in a name would make two dumps of one program differ, and a minted
  local with a name would be read as a written position by the bound rows of the loan facts; without one it is an
  inferred position.
- **A place** is a local and a path. Steps: `field(i)`, `payload(variant, i)`, `index(local)`, `deref-ref(&)`,
  `deref-ref(&mut)`, `deref-own(Box|Rc|Arc)`, `deref-raw`. `index` names the local that holds the index, which the
  loans pass ignores and an emitter needs. A user `Deref` or `Index` impl is a call, not a step. Places are
  interned per body: two statements that name one place name one id.
- **The type of a place** is computed from its local's type and its path. It is never stored beside the path, so
  it cannot disagree with it.

### 5.3 Operands, rvalues and statements

```text
operand    copy(place) | move(place) | const(id) | fn(id) | static(id)

rvalue     use(operand)
           ref(mode, place)                  mode: & | &mut; a two-phase &mut names its activation statement
           addr_of(place)                    a raw pointer; no loan
           aggregate(kind, type, operands)   kind: struct | variant(v) | tuple | array | array-fill | captures | future-of
                                            (future-of: `io.async(f)` over a function or closure VALUE; one operand, `f`, which the future holds and calls)
           call(callee, operands)            callee: direct(fn) | indirect(operand) | dyn(member, operand) |
                                             closure(Fn|FnMut|FnOnce, operand) | runtime(f)
                                             indirect and closure carry the callee's type twice: as it is
                                             here, and as the DEFINITION writes it when the callee is a
                                             parameter of a generic body (`f : (fn(x : &T) -> T)` says the
                                             result is `T`; at `T := H` the type here says `H` twice)
           discriminant(place)               the variant's index in declaration order, a usize
           len(place)
           prim(op, type, operands)          total operators only; a trapping one is a check, then a prim
           cast(kind, operand, type)
           opaque(node, type, operands)      "the value this node computes from these operands"; the body is
                                             then not complete

statement  assign(place?, rvalue)            with no place: evaluated for its effect, of type unit or never
           read(place)                       an access whose value no statement uses
           drop(place, why, uses-origins)    why: scope | exit | old-value | arm | statement | consume
           storage_dead(local)               not for a parameter, the result, the capture record or a global
           check(kind, operand, clause)      kind: requires | ensures | invariant | assert | bounds | overflow |
                                             div-zero | shift | narrow; false ends the process
           suspend(await(io) | yield, state?, value?, place?)
                                             kind: await | yield. value: the future, moved, or the item.
                                             place: the await's result, or the next resume's argument.
                                             The state number is the frames pass's
           asm(template, ins, outs, noreturn)
           branch(operand, targets)          two-way on a bool, or n-way on a discriminant's index
           jump(target) | return | diverge
```

**As built, 2026-12-23.** The block above is `src/yir/body.yo` as the interface lane drafted it, and that file is
the authority from here on. It differs from the first decision's block in these places: nothing is "from L3"
(§14.12); `const` names an entry of a per-body table that says what the constant is (a value, or the size, the
alignment or the type id of a type, which only the C compiler may know); a callee may be a function of the run
time (the counts of a counted cell, a cell's allocation, a generator's steps, `Panic`, the C library calls of the
builtins), and a `panic` is that call followed by `diverge`; `fn(id)` names a table entry with the definition's
id and signature, the type arguments, the instantiated signature and the instance; `discriminant` is the index
and `branch` may be n-way (its operand is then a temporary that a `discriminant` assigned, with one target a
variant, which the validator checks); `suspend` carries the value it hands over and the place that takes what
comes back, and an `await` the `io` it runs under, read before the value, so that an emitter and the loans pass read
one statement and no pair; a table gives, for a local
and a position of its type, the named origin or the bound that position has, so that no reader redoes the
elision of a signature or resolves an origin by its name; `assign` may have no destination; `asm` is a statement; `array-fill` is an aggregate
of N elements from one operand.

**An operator means one thing, and it is written at the operator** (asked by the LLVM reader, 2026-12-25, A4): the
comments of `PrimOp` and `CastKind` in `src/yir/body.yo` state each meaning, and no reader takes one from its target
language except for `Foreign` and for the size and alignment of an extern type. Three of them were decided where the
C path had another answer. A floating-point operator rounds once and two are never fused. A float cast to an integer
is taken from the value it has, also when that is a C `long double`. Pointer arithmetic counts in elements of the
pointee's size (ruling of 2026-12-25): over a pointee of size 0 (`*unit`, which generic code reaches, since
`HashSet(T)` is `HashMap(T, unit)`) `PtrAdd` and `PtrSub` leave the address as it is and still evaluate the count,
and `PtrDiff`, which has no answer there, stands behind a `check` of kind `div-zero` that fails with "pointer
difference over a zero-sized type", never a silent 0; over a pointee with no size at all (`*void`, an opaque extern
type) the three are refused by the evaluator and are in no body.

**An `asm` statement is whole in the body** (asked by the LLVM reader, 2026-12-25, A2). Beside the values it reads and
the places it writes, the row of `asms` that names its template has: the operands in written order, each with its
direction (`in`, `out`, `lateout`, `inout`, `inlateout`, `const`, `sym`), its name, where it lives (a register class
by the program's name, a register, a raw constraint, or nowhere for a `const` and a `sym`) and which value and which
place of the statement are its; the template as pieces (literal text, or an operand with the modifier the program
wrote), parsed once by `asm_pieces`; the clobbers (a name, or a calling convention's set); the options. What a class,
a register or a convention's set is on the target is a reader's table. No reader goes back to the `asm` node, so the
tree can be freed once the body is lowered (§8.5).

- **Evaluation order is the statement order.** An operand is a place read, a constant or, until L3, an `opaque`
  value of other operands. Whatever calls, can trap, owns a value with drop glue or carries an origin is a statement
  with its own temporary. No emitter chooses an order.
- **A move is written `move`**, at the statement that moves. `copy` is legal only at a `Copy` type.
- **A drop is a statement**, placed by the builder from the evaluator's lists (`LOAN_FACTS_PASS` §4.4), and so is
  the end of a local's storage. `drop(x, consume)` is `consume(x)` and `drop(x)`. A scope ends local by local, in
  reverse declaration order: each local's `drop`, when it has one, and directly after it that local's
  `storage_dead`, so a local declared later is dead before an earlier one is dropped (ruling of 2026-12-24; H6).
  A statement's temporaries end after their statement; a by-value parameter is dropped last and has no
  `storage_dead`.
- **A run-time check is a statement of its own kind**, not a branch to a `panic`, so that a pass can find, count,
  prove or remove it, and so that it carries its clause. A contract clause that runs is recorded today as
  `cond({ P } => (), true => panic)` (`builtins/contracts.yo`); the builder may lower it that way in L1 and must
  write `check` from L3. `diverge` is a `panic` or a call of type `never`: no drop runs, the process ends.
  Past the tests of the last arm of an exhaustive `match` it says that no run comes there.
- **`opaque` is L1's allowance.** The loans pass needs which places a computation reads and in what order, not
  which operator it is. So L1 may leave the operator in the tree (`node`) and list the operands. A `complete` body
  has none (rule V11), and no emitter reads an incomplete body.
- **A returned reference is a `ref`** (reported by the spine lane, 2026-12-24). The evaluator hands the builder a
  returned reference as its own `addr_of(place)` node, and the `builtins` family lowers that node as
  `ref(&, place)`, not as the raw `addr_of` rvalue above. So the result's origin and its `known` rows are first
  exercised on a tree that has `builtins`.
- **The start of a future is a statement, and no store starts one** (interface ruling of 2026-12-24, census row
  AS9). The cell of an `io.async` instance's future is made by `t = call runtime(future-start)(move value)`, with
  the allocator as a second operand when the start is placed (`alloc : a`). `BoxFuture.new(f)` is that call, with
  the result `BoxFuture(T)`. `io.spawn(f)` of a value is that call into a temporary of type `BoxFuture(T)`, which
  the spawn then takes: the box is the cold block a spawn makes the task. A store or a `return` that puts a value
  where a cell is held would be that call into a temporary and then an ordinary `use(move t)`; E0630, E0631 and
  E0632 refuse every program that was tried for one, and the builder counts the stores where it writes a start.
  Only `suspend(await)` takes a value that is not started, and starts it as part of the await; where that cell
  lives is the frames pass's. The builder's test is the evaluator's own: the value is an instance
  (`await_graph_instance_of`), and the slot is a future type that is not one (`type_implements_future`;
  `future_slot_identity` says which: a box, an extern future, or an `Impl(Future(T))` that names no one future).
  The call's signature goes from the value's type to the cell's, so the validator types it like any call (V4), the
  dump shows the allocation, and the loans pass and the C printer have no special case for a store. For the
  facts, a start into `BoxFuture(T)` sends every origin position of the value into `static`: a box or a task may
  outlive every place of the frame, and its type can name no borrow (today E0909 refuses a borrowing future there
  first). Test: "a store of a future's value into a slot that erases it is the start, a call of the run time,
  and then the store" (`tests/internal/yir-dump.test.yo`).

### 5.4 Control flow

Statements are stored in emission order, and a body is also a tree of **regions**, each a range of consecutive
statements: `body`, `block` (a `{ … }`, a one-expression block, or a whole `cond`, `match`, `&&` or `||`: it owns
the storage of the locals declared in it), `arm` (what a `branch` enters: a `cond` or `match` arm, the right
operand of `&&` or `||`) and `loop`.

A `branch` or `jump` may go to exactly three kinds of target:

1. forward inside the current region: the first statement of an `arm` nested directly in it, or the statement
   after that arm (the test failed);
2. the statement after the last one of an enclosing region (a forward exit: the end of an arm leaving its `cond`
   or `match`, a failed guard leaving its arm for the next test, `break`, `continue` leaving the loop's body for
   its step);
3. the first statement of an enclosing `loop` (the back edge).

So the solver sees a graph whose only backward edges are loops (B1's "only a loop's `jump` goes backwards"), the
C printer sees nested blocks, and a WebAssembly printer sees `block`, `loop` and `br` (DIRECT_WASM_BACKEND D7's
first option). The resume points of `await` and `yield` are not jumps: they are `suspend` statements until L6
makes the frame.

### 5.5 Where each statement came from

- Every statement has the id of the node it lowers and that node's token (module, row, column). For a recorded
  lowering it has both ids: the node as written and the node it became.
- A statement no source node asked for names its reason: `drop-scope`, `drop-exit`, `drop-arm`, `drop-stmt` (the
  drop of a temporary right after the statement that lent it), `old-value`, `try`, `contract`,
  `clone-expansion`, `step-pin`, `guard-rebind`, `guard-lend`, `guard-path`, `frame` (L6).
- A local has its declaration token. A temporary has the token of the sub-expression it holds.
- A diagnostic of a pass over YIR is reported at the token. From L4 the C carries `#line` from the same tokens.

### 5.6 Phases

| Phase | Holds | Who makes it |
| --- | --- | --- |
| `built` | V1 to V7, V9 to V12 | the builder |
| `checked` | V8 too; from B4, the loans pass accepted the body | the validator, then the pass |
| `emit` | closed, complete, no rejection, no `suspend`, no two-phase mark | the frames pass (L6) and the emitter's own preparation |

### 5.7 The tables, as Yo

For the engineer who starts L1. The names are a proposal; the fields are the design. *Since 2026-12-23
`src/yir/body.yo` is the authority for both; the sketch below is the first decision's.*

```yo
LocalId :: u32;
PlaceId :: u32;
StmtId :: u32;
RegionId :: u32;
OperandId :: u32;
LocalKind :: enum(Param, Named, Temp, Hidden, Old, Captures, Result, Global, GlobalMut, Frame);
Local :: struct(kind : LocalKind, ty : TypeValue, name : Option(String), decl : Token, storage : RegionId);
OwnKind :: enum(Box, Rc, Arc);
Step :: enum(
  Field(i : u32),
  Payload(variant : u32, i : u32),
  Index(at : LocalId),
  DerefRef(is_mut : bool),
  DerefOwn(handle : OwnKind),
  DerefRaw
);
Place :: struct(local : LocalId, first_step : u32, step_count : u32);
Operand :: enum(Copy(place : PlaceId), Move(place : PlaceId), Const(node : ExprId));
RegionKind :: enum(Body, Block, Arm, Loop);
Region :: struct(kind : RegionKind, first : StmtId, last : StmtId, parent : Option(RegionId));
DropWhy :: enum(Scope, Exit, OldValue, ArmEnd, Statement, Consume);
Provenance :: struct(node : ExprId, written : Option(ExprId), token : Token, synthesized : Option(String));
```

`Rvalue` and `Stmt` are enums with the arms of §5.3. An operand list is a range of one `operands` array of the
body, as a path is a range of one `steps` array, so a body is a handful of arrays and frees as one.

## 6. The dump

`YO_YIR=dump` (and `YO_BORROW_FACTS=dump`) prints each lowered body. `YO_YIR=dump:<name>` prints the bodies whose
function name matches. The text is a function of the body alone: ids are printed as stored, a type through the
type printer the diagnostics use, a token as `file:row:col`. Two runs give the same bytes, and a golden file is a
test. For `pick` of `LOAN_FACTS_PASS.md` §5.7:

```text
body pick  kind=fn  closed  complete  phase=built
  key t.yo:1:1
  params _1 _2  result _0
  named 'xs(param) 'ret(result)
  known 'xs <= 'ret
  _0 result    : &mut i32             r0  t.yo:1:52
      position 0 = 'ret
  _1 param  xs : &mut ArrayList(i32)  r0  t.yo:1:13
      position 0 = 'xs
  _2 param  c  : bool                 r0  t.yo:1:39
  _3 named  r  : &mut i32             r0  t.yo:2:3
  _4 temp      : &mut ArrayList(i32)  r0  t.yo:2:8
  _5 temp      : &mut ArrayList(i32)  r0  t.yo:6:3
  _6 temp      : &mut ArrayList(i32)  r0  t.yo:7:3
  r0 body s0..s14
    s0   _4 = ref(&mut, _1.*mut) two-phase s1                 t.yo:2:8
    s1   _3 = call first_mut(move _4)                         t.yo:2:8
    s2   storage_dead _4                                      t.yo:2:8
    s3   branch copy _2 -> s4 | s7                            t.yo:3:3
    r1 arm s4..s6
      s4   _0 = use(move _3)                                  t.yo:4:5
      s5   storage_dead _3                      [drop-exit]   t.yo:4:5
      s6   return                                             t.yo:4:5
    s7   _5 = ref(&mut, _1.*mut) two-phase s8                 t.yo:6:3
    s8   call push(move _5, const i32 0)                      t.yo:6:3
    s9   storage_dead _5                                      t.yo:6:3
    s10  _6 = ref(&mut, _1.*mut) two-phase s11                t.yo:7:3
    s11  _0 = call last_mut(move _6)                          t.yo:7:3
    s12  storage_dead _6                                      t.yo:7:3
    s13  storage_dead _3                        [drop-scope]  t.yo:8:1
    s14  return                                               t.yo:8:1
```

This text is `tests/lir/dump/pick.lir`. No builder exists yet to lower `pick`:
`tests/internal/lir-dump.test.yo` builds the body through the constructors, compares its dump with that file
byte for byte, and dumps it twice.

The layout, top to bottom (`src/lir/dump.yo`):

- the header: the name, the kind, `closed` or `open`, `complete` or `incomplete`, the phase;
- `key`: the position of the body's root node, then `instance <text>` for an instance. The node's id is per
  process and is not printed, and neither is the key's `function`, the function id a caller's `FnRef.instance`
  names the body by (how a reader of two bodies finds a callee's);
- `params`, `result` and `captures`: the signature's locals; `captures _N owned` when the body owns its capture
  record (an `FnOnce` literal's body; every other literal's body is lent the record of the closure it is called on);
- `named`: the signature's origins, each with its kind; `known`: what the signature grants between them;
  `assumed` for an `assumed()` function; `clause c1  ensures 1  runs  <position>` for each written clause, with
  `cannot-run` for one nothing runs and `loop r3` before the position for a loop's; `loop r3  <position>` for each
  named loop; `rejected <code> <position>` for each rejection the evaluator recorded;
- one line a local: its id, kind, name, type, the region that owns its storage and where it is declared, then
  one row for each reference position of its type that the signature names (`position 0 = 'xs`) or bounds
  (`position 0 bound <places>`);
- the regions, nested: `r1 arm s4..s6` is the range of its statements, both ends included (`(empty)` for none),
  and under it one line a statement: its id, its text, its reason in brackets when it has one, its position. A
  contract's check that names its clause prints it after the kind: `check(ensures c1, copy _8, "…")`.

Three names are the same in every process (`src/yir/dump.yo`; PROOF_KERNEL §11.4, Y1 and Y4). `function_id` is
`<position of the body>:<name>`, then `[<instance>]` for an instance. `clause_name` is `<kind>#<index>` for a
clause of the signature and `<kind>#<index>@<the loop's position>` for a loop's. `check_ids` gives each `check`
`<function_id>/<clause_name>` when it names its clause and `<function_id>/<kind>@<position>` otherwise (a guard,
or a contract's check no clause was recorded for), with `.1`, `.2` for a second and a third check of one clause or
of one kind at one position, in statement order. `body_hash` is the SHA-256 of the dump (Y6): the dump prints no
node id and no function id, so the hash is the same in two processes. A position spells its module relative to
the working directory, as diagnostics do, so two machines agree on the modules under it; a module outside it (an
installed std) carries its absolute path, and a name for it that is the same on every machine is not designed.

A path prints as `.f0` (a field), `.v1.0` (a payload), `[_7]`, `.*` and `.*mut` (`deref-ref`), `.*box`, `.*rc` and
`.*arc` (`deref-own`), `.*raw`. A target no statement answers to (a label that was never bound) prints as `s?`.
The dump has no reader in L1: a test that needs a body no program lowers to builds it through the constructors of
`src/yir/body.yo`. From L3 the same text is `yo check --emit-yir <function>`, a flag of the compiler and not of
the language, and PROVEN_CORE P1's `--emit-core` is that flag restricted to the Core fragment (§10).

## 7. The validator

`src/yir/validate.yo`. It runs on every body the builder returns and again after every pass that changes a body.
A failure is an internal compiler error that names the rule, the body's key and the statement. Under the knobs of
L1 and L2 it aborts the run as B1's builder aborts today. From L7, when the emitter depends on it, a body that
fails is not emitted.

| Rule | Invariant | From |
| --- | --- | --- |
| V1 | Every id is in range. Regions are nested or disjoint, each child inside its parent, and the `body` region covers every statement. A loop row names a `loop` region, one row a region; a clause is the signature's or a named loop's, its index is its place among its owner's clauses, and a `decreases`, a `refinement` and a `lemma` do not run; a `refinement` is the function's and is about a parameter local, a `lemma` is the function's, and no other kind is about a local. A linkage fits the header table, and a header's name has one header at least; a callee that is an extern by its linkage names no instance and has an extern's signature; once the body says its externs are named, a callee with an extern's signature has a linkage that says so; a C object's row names a `global` local, once, and its linkage is not the program's. An `asm` statement has a row, and a row names the template of one `asm` statement, one row a statement; each value and each place of the statement is one operand's, in order; an operand has what its direction has (a value, a place, a register); a `const` operand's value is a constant and a `sym`'s a function; a placeholder names an operand of the block; the row's `noreturn` is the statement's. A slot literal's row names a local of the body, once, and some statement fills the whole of that local with a `captures` record, or with a reference to a local that one fills. The parts of a known value are earlier rows, the function and the static it names are the body's, and what a static holds is a row | L1 |
| V2 | Every `branch` and `jump` target is one of the three kinds of §5.4. Every path ends in `return` or `diverge` | L1 |
| V3 | Each step of a path fits the type it is applied to: `field(i)` exists, `payload` names a variant of an enum, `deref-ref(&mut)` goes through a `&mut`, `deref-own` through that handle, `index` over an array or slice with an integer local. B1's place-type check is this rule, compared with the node's `ExprInfo.ty` while the tree exists | L1 |
| V4 | Each statement is typed: the rvalue's type is the place's (origins aside: they are the pass's subject; a refinement is what it refines, also behind a reference); `ref(m, p)` is a reference of mode `m` to `p`'s type; an aggregate has one operand per field, each of its type; a call's operands have the instantiated parameter types and its result the result type, and a closure call's slot as the definition writes it (`def_sig`) has the parameters of the instantiated one, and so has the type of an indirect call's target as the definition writes it; a `branch` operand is a `bool` or a discriminant; a `check` operand is a `bool`, and the clause it names is one of its kind that runs; a `drop` place has drop glue | L1 |
| V5 | Every statement has a token, and a synthesized one its reason | L1 |
| V6 | A local is accessed only between its first assignment (a parameter: the entry) and its `storage_dead`. On every path that leaves the region owning it there is exactly one `storage_dead`, unless the path ends in `diverge`. A parameter, the result, the capture record and a global are initialized on entry (the result: assigned before `return`) and have no `storage_dead` (as built, 2026-12-23) | L1 |
| V7 | A place is read, moved, lent or dropped only where it is initialized on every path. After a `move` it is not used until it is assigned whole. `copy` only at a `Copy` type, and never where the statement's form takes the operand whatever its type: the receiver of `closure(FnOnce, …)` (decision 37), the value `runtime(future-start)` starts, the future `suspend(await)` polls. While the tree exists, each `move` or `copy` equals the evaluator's decision (`consumed_at_token`): B1's check | L1 |
| V8 | **Dropped once.** For every local whose type has drop glue, and every part of it moved out separately: on every path from its initialization to a `return`, it is moved out or dropped exactly once. The capture record of a body that does not own it (`captures` without `owned`) is not the body's to end and is not asked for. A closure has the drop glue of its captures and none of its own | L2, reported; L3, enforced |
| V9 | A two-phase `ref` names a `call` that takes its temporary as an operand, and only operand evaluation lies between them, or the end of the temporary's storage on a path that leaves before the call. Or it gives a pattern's binding its place in an arm with a guard, and names the `read` of the whole binding after the guard | L1 |
| V10 | `suspend` only in an `async`, `gen` or `coro` body. After the frames pass (phase `emit`): each has its state number, the numbers are distinct, and every local that is live across one is a `frame` local | L1; L6 |
| V11 | The flags are true: `complete` has no `opaque`, `closed` no type variable, and phase `emit` is closed, complete and without a rejection | L1 |
| V12 | In a complete body every `call` names an instance that exists or an `extern` (by its linkage; by its signature's mark while the body has not named its externs), and every indirect call has its exact function type (DIRECT_WASM_BACKEND D9) | L3 |
| V13 | The statements that a `check` names as its own (`CheckFail.from`: from there up to the check) are there for it alone: control enters at the first and leaves at the check, with no way back; a local that they write, move or drop is used by them and the check and nowhere else; and the body is not left or suspended there. They may lend a place outside as `&mut` or take its address, and a write through a pointer, to a global or to what a closure captured is no violation: `Ranges.holds` names it, and such a check stays. Taking the check out takes them with it (`src/yir/erase.yo`) | KE |

- **Each rule has a refused body.** `tests/internal/yir-validator.test.yo` builds, for each rule, a body that
  breaks it and nothing else, and the validator must refuse it under that rule's name. A rule with no refused body
  fails the test file's own count. This is PROVEN_CORE §8 item 2 ("every gate has a registered mutation that makes
  it fail") applied from the first line.
- **V8 is the rule with the most to find.** A leak and a double drop are today found by a sanitizer on a test
  that happens to take the path. V8 looks at every path of every body. It starts as a report because its exact
  statement has to be confirmed against the evaluator's drop elaboration (§12), and each finding is a row of
  `DROPS.tsv`: a builder fault, or a leak or double drop of the compiler, which is filed. *Confirmed 2026-12-23
  by the interface lane: the evaluator places no drop under a run-time flag and no path drops twice
  (`merge_and_check_envs`, case 3, `src/evaluator/utils.yo`), so V8 holds as written. It still reports before it
  is enforced, because its first findings will be the builder's faults.* *Since 2026-12-29 a finding of the class `leak` is
  a fault of the builder in every phase (`_validated`): the loans pass reads a drop as a use, so a drop that only the
  C has is a hole in the borrow check. An enum the body takes apart without stating its variant is still a report
  (`tests/yir/V8-KNOWN.tsv`).*
- **The Core checker of PROVEN_CORE P2 grows from this file**: V3, V4, V6, V7 and V8 over the Core fragment are
  its typing and ownership rules, and the loans solver its borrow rules.

## 8. The stages

### 8.1 The table

Sizes are lines of new code, *judgment*, with the anchors in §8.4.

> **Amended 2026-12-23 (§14.3, §14.4).** The last column is the first decision's. The releases are now: L1 and
> L3 together in v0.2.95 (the lowering is written complete, §14.12), L2 with them, L4 and L5 in v0.2.96 behind the
> knob, L6 in v0.2.97, L7 in v0.2.98 (the default) and v0.2.99 (the deletion). G is replaced by the gates of
> §14.5. L8 and L9 keep their rows.

| Stage | What is built | Deleted | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **L0** | This document; `LOAN_FACTS_PASS.md` amended (§4.3) | | the coordinator's adoption | docs | v0.2.94, beside B0 |
| **L1** = B1 | `src/yir/` (`body.yo`, `dump.yo`, `validate.yo` with V1 to V7 and V9 to V11); the builder (`src/evaluator/yir-build.yo`) writes YIR; `loans/derive.yo`; the routed rejections; `YO_DROP_TRACE` at the checkpoint | | B1's gate (`LOAN_FACTS_PASS` §8.3) with V1 to V7 in it; `yir-validator.test.yo` refuses a body per rule; the dump of a fixed set of bodies is byte-equal across two runs | B1's 6,400 to 8,550, plus 1,000 to 1,800 | v0.3.1 |
| **L2** = B2, B3 | The solver reads the loans tables and YIR's graph; the nightly job also runs `YO_YIR=all` over `./src`, `./std` and the language tests, with V8 as a report | | B2's and B3's gates; under `all`, every body lowers or is counted under a reason, and the share is published; every V8 finding and every drop difference has a row | B2's 3,000 to 4,000 | v0.3.1 |
| **L3** | The lowering is complete for bodies without `suspend`: `prim`, `cast`, resolved callees, `check` statements for clauses and guards, constants, statics, module-level initializers. `yo check --emit-yir`. Goldens in `tests/yir/` | | no `opaque` in any body of `./src`, `./std` and the tests but the suspending ones, which are counted; V8 enforced and V12 on, clean for a week of nights; PROVEN_CORE P1's fragment coverage of `tests/` published | 4,000 to 6,000 | v0.3.2, beside the theme |
| **G** | The go or no-go of §8.3 | | B3's 14 nights | a decision | when B3's nights end |
| **L4** | The C printer for closed bodies without `suspend`, closures or `dyn`; the function-by-function switch (`YO_EMIT_VIA=tree\|auto\|yir`); a CI leg under `auto` | | oracles O2 to O4 on that leg; the share of functions printed from YIR published and never falling | 6,000 to 9,000 | v0.3.3, behind the knob |
| **L5** | Closures, `dyn`, `FnOnce` captures, the test harness's `main`, the parallelism entry points | | `yir` mode (no fallback) compiles every non-suspending function of the corpus; O4 | 2,000 to 3,000 | theme "One lowering" |
| **L6** | Frames: `async`, `gen` and `coro` as a pass from YIR to YIR. Liveness across a `suspend` is the solver's; the resume dispatch is regions | | `yir` mode on the whole suite, std and the compiler; O5; the sanitizer and thread batteries | 5,000 to 7,000 | theme |
| **L7** | The flip: `yir` is the only emitter | `src/codegen/exprs/` (27,183 lines), `async/state-machine.yo` and its three helpers (2,958), the two collectors (2,514), the suspension analyses (2,666), and the bridge tables of `expr-info.yo` that only the emitter read | O2 to O5 green for 14 nights before; the published numbers of §8.5 | a deletion | theme |
| **L8** | The analyses read YIR: mutation summaries, the generator's liveness, the move checker's E0901 and E0907 as V7 | `mutation-summary.yo`'s walk (4,654), `_live_before` | each analysis's corpus gives the same verdicts before and after | 2,000 to 3,000 | theme, any time after L3 |
| **L9** | The verifier's walk reads YIR. *Amended 2026-12-24 ([`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md)):* it is PROOF_KERNEL's step KY, a new generator of obligations over the `check` statements, written beside the campaign and not a port of the walk | `vc.yo`'s tree walk of bodies; its translation of a clause that cannot run stays | under Z3, KY gives the recorded outcome for every fixture function the walk judges (PROOF_KERNEL §11.2) | *estimate:* 3,000 to 4,500 lines | started 2026-12-24 on the kernel track (it read "after PROOF_KERNEL K6") |

Consumers, each in its own plan and none a stage here: B4 (the pass decides; theme 1), CP2f (a range pass over
`check` statements; "Fast programs", after L7), W3 (a WebAssembly printer), P2 (the Core checker).

**Each stage pays for itself.** L1 and L2 are the second opinion that v0.3.1 promises, with a validator under
it. L3 gives the drop-once check on every body, a dump a person or a model can read when an ownership error is
unclear, and P1's Core with no printer of its own. L4 to L7 remove class A at its source and end with a net
deletion. L8 and L9 remove walks.

### 8.2 How the two emitters are compared

Byte-equal C between the tree emitter and the YIR printer is not a goal: YIR names every effectful temporary and
the tree emitter nests them. What is compared:

| | Oracle | From |
| --- | --- | --- |
| O1 | Per body, the tree emitter's drop trace equals YIR's `drop` and `storage_dead` statements (`DROPS.tsv`) | L1's checkpoint |
| O2 | Every test file runs under both emitters and gives the same verdict per test | L4 |
| O3 | The generated-program job (v0.3.1's step 5) compiles each program under both and compares output and exit code | L4 |
| O4 | **Twin compilers.** The compiler built through the tree emitter and the one built through YIR are the same program, so for the same input and the same mode they must print byte-identical C. A difference is a miscompilation by one of the two | L5 |
| O5 | The fixpoint under `yir`: stage 2 and stage 3 emit identical C | L6 |
| O6 | The switch is per function. Under `auto` a body that is incomplete, fails the validator or holds a kind the printer lacks goes to the tree emitter and is counted; under `yir` it is an error | L4 |

**Where the lowering and the emitter differ, the emitter can be the wrong one** (added 2026-12-23). O1 to O3
compare with the incumbent, and the incumbent has open S1s. So a difference is classed before anything is
changed: the builder misread a record (`facts-wrong`: the builder is fixed), or the tree emitter is wrong
(`codegen-bug`: an issue is filed, the tree emitter is fixed, and the lowering keeps the right behaviour). The
lowering is never bent to reproduce a fault. The first case arrived before any code: the tree emitter saved an
assignment's old value before the right side for a plain place, which frees twice in
`s = { s = String.from("b"); String.from("c") }`, and `LOAN_FACTS_PASS.md` §4.1 had copied that order. "The same
verdict as the tree emitter" in a gate therefore reads "or the difference is a filed fault of the tree emitter".

Both emitters share declarations, type definitions and names (`functions/declarations.yo`, `types/generation.yo`),
so a program may mix them function by function. The compiler never needs YIR to build itself before L7: the new
code is ordinary Yo that the seed compiles through the tree emitter.

**Two emitters cost twice.** From L4 to L7 a fix in the tree emitter needs its twin in the lowering, and 215
fixes cited `src/codegen/` in nine weeks. So: L4 does not start before L3's gate (*amended 2026-12-23, §14.5: the printer's code is written from the
interface's merge, and what waits for the lowering's gate is its CI leg*), L4 to L7 run as one campaign
with no other emitter feature beside it (DIRECT_WASM_BACKEND §4 says the same of W2; *amended 2026-12-25, §16.1: a
second reader of finished bodies is not such a feature, since no fix needs a twin in it*), and a PR that fixes the
tree emitter in that window adds the `tests/yir` row that fails under `yir` without its twin.

### 8.3 The gate before the emitter moves (G)

> **Superseded 2026-12-23 by §14.5.** The maintainer's request decides "needed". "Faithful" is kept and is
> measured on a commit, before the printer's CI leg turns on and again before the default flips. The text below
> is the first decision's.

VERDICTS-130 put the shared form at "its own decision, from B3's data". These are the data, read when B3 has run
14 nights:

- **Faithful.** `DROPS.tsv` has no open `facts-wrong` row and no difference whose cause the evaluator does not
  record. Without this the lowering does not describe the C and nothing is printed from it.
- **Needed.** From the tag of v0.3.0 to that night, at least one of: a `codegen-bug` row in `DROPS.tsv`; a V8
  finding that is a fault of the compiler; S1 docs that cite `src/codegen/` filed at one a week or more (the last
  four weeks: 4, 8, 7 and 10).

Faithful and needed: L4 starts. Faithful and not needed (no such row, and under one S1 a week): the emitter has
converged, L4 to L7 stay unscheduled, and YIR remains the form of the pass, the validator, the dump and Core.
Not faithful: §9.2.

*Judgment:* the gate will pass. It is written so that the months of L4 to L7 are spent on evidence from the
frozen tree and not on this audit's sample of a tree in motion.

### 8.4 Sizes

Anchors: B1's own count (`LOAN_FACTS_PASS.md` §8.4); the emitter's 45,377 lines outside the runtime templates;
Hylo's three ownership passes at 1,802 lines and Blood's verifier at 10,844 (the catalogues).

| | New | Deleted |
| --- | --- | --- |
| The complete lowering (B1's builder, then L3 and L5) | 12,000 to 18,000 | |
| `src/yir/` (tables, dump, validator, graph and liveness) | 2,000 to 3,000 | |
| The frames pass (L6) | 5,000 to 7,000 | |
| The C printer and its layout and calling-convention preparation (L4) | 6,000 to 9,000 | |
| The tree emitter, its collectors and analyses (L7, L8) | | about 40,000 |
| The checker's tables, look-ahead, replay and pins (B4, VERDICTS-130's count) | | 10,000 to 15,000 |

L3 to L8 are 11 to 15 lane-weeks, about two calendar months with two lanes on separate constructs.

### 8.5 Compile time and memory

- **L1 and L2: nothing** with no knob. Under the knob B1's gate is 5% of `check ./src`.
- **From B4**, the lowering of loan-holding bodies is in `yo check`: VERDICTS-130 estimates 3% to 6% against the
  3.9% the present checks cost, and keeps the pass a CI job above 10%.
- **L4 to L6** add a walk and a table per emitted body while the tree and its `ExprInfo` are still held. Not
  measured. The anchors: emission was 29.3% of a self-compile on 2026-10-16, and the compile's peak is 5,945,536 kB
  (`scripts/bootstrap/memory-ratchet.tsv`). L3 publishes the peak and the time of `compile src/main.yo` under
  `YO_YIR=all` beside the plain run.
- **From L7** a body's tree and `ExprInfo` can be released when it is lowered. That is the lever
  CODEGEN_MEMORY_REDUCTION §6 measured and rejected in the form "drop the environments, keep records", because the
  records cost more than they freed. YIR is a set of such records, so this is a question to measure, not a promised
  gain.
- **No release waits for any of it.** A stage whose numbers are bad stays behind its knob and the release is cut
  with the tree emitter. The flip itself waits until `compile src/main.yo` under `yir` is within 10% of the tree
  emitter in time and in peak, measured on one commit. *Amended 2026-12-23 (§14.5): the two numbers are published
  and do not gate; the flip waits only if the compile does not fit the smallest machine that builds the compiler.*

## 9. The case against

### 9.1 What Yo loses

- **Months of the compiler lanes.** 11 to 15 lane-weeks that do not go to the kernel track, the agent loop or
  executors.
- **A rewrite of the part with the most history.** The emitter's rules for drop order across `match`, for state
  machines and for closures were each paid for with an S1. `LOAN_FACTS_PASS.md` shows what re-deriving by reading
  costs: five wrong rules in a text a reviewer had read.
- **Flatter C.** "Compiles to readable C11" is in the positioning. C printed from YIR has a named temporary per
  call. L4 publishes the C of DIRECT_WASM_BACKEND §1's probe program under both emitters.
- **A window with two emitters** (§8.2).
- **Memory before it is recovered**, if it is (§8.5).

### 9.2 What would make the answer "not in 0.3.x"

- **G says not needed** (§8.3).
- **The lowering is not faithful.** `DROPS.tsv` keeps gaining `facts-wrong` rows after 14 nights, or B1's
  checkpoint finds decisions that only the emitter knows. Then the evaluator's records do not determine the C. The
  remedy is to move each such decision into a record first (the tree emitter reads its drop points from YIR,
  VERDICTS-130's "drop elaboration"), one decision at a time, and L4 waits for it.
- **B1 misses v0.3.1 by more than a release because of §4.3.** Then items 3 and 4 of §4.3 move to L3 and B1 goes
  on as its own design has it; items 1 and 2 cost nothing to keep.
- **L3's coverage stalls**: after two releases more than a tenth of the non-suspending bodies of `./src` are
  incomplete.

### 9.3 What would make it "never"

- **A kernel rechecks ownership.** If PROOF_KERNEL's path came to check a body's ownership derivation (Rattle's
  arrangement), a second lowering would be checked instead of trusted, and the case for one form would rest on
  maintenance alone.
- **The tree stops changing.** If v0.3.x's soundness work empties the S1 list and the generated-program job runs
  a quarter with no emitter finding, a compiler with seven readers that agree is cheaper than a migration.

*Judgment:* neither is likely in 0.3.x. K4 to K6 do not touch ownership, and three new walks of the tree are
already planned.

### 9.4 Choices the maintainer may want to overturn

1. **B1's stop rule changes** (§4.3 item 6): the ruling of VERDICTS-130 said 8,000 lines, then the emitter's
   emission points. This plan closes that fallback.
2. **`YO_DROP_TRACE` moves from B3 to B1's checkpoint.**
3. **A theme "One lowering" is placed second** in the ordered themes, ahead of the agent loop, because the
   emitter's S1s are part of the series' main theme and "Fast programs" is built on it. It runs in the emitter's
   lane, so it delays the agent loop only where the two would share people. *Amended 2026-12-23: the theme is now
   v0.2.95 to v0.2.99, and what is left of it after v0.3.0 is L8 and L9.*
4. **CP2f waits for L7.** A range pass over a control-flow graph the tree emitter does not have would be built
   twice.
5. **PROVEN_CORE P1 builds no printer.**

## 10. What changes in other plans

- **[`LOAN_FACTS_PASS`](LOAN_FACTS_PASS.md)**: an amendment note and the seven items of §4.3 (§2 "Files", §3,
  §8.3's B1 row, §8.4).
- **[`VERDICTS-130`](../verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md)** is a record and is
  not edited. Its B5 ("codegen's drops, the await slots, the mutation summary and K4's walk read the same form",
  "its own decision, from B3's data") is this plan's L4 to L9 with G as that decision. Its second reason to stop
  is re-read as §4.3 item 6. The ROADMAP rows say both.
- **[`PROVEN_CORE`](PROVEN_CORE.md)**: Core Yo is YIR's fragment with a Lean specification; P1 builds no printer
  (`--emit-core` is `--emit-yir` restricted to the fragment); P2's checker grows from the validator; P4 has two
  preconditions and says that it is outside 0.3.x; three references; registry rows for V1, V2 and V4 (§11).
- **[`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md)**: D3's YIR is this form and W2 is L3 to L7, so Q5 is
  answered yes; D14 says what validating a module does not show.
- **[`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md)**: CP2f is a pass over YIR's `check` statements, after L7.
- **[`ROADMAP`](../ROADMAP.md)**: v0.3.1's B1 to B3 name L1 and L2; L3 beside v0.3.2; L4 beside v0.3.3; the theme
  "One lowering"; "Fast programs" after it; DIRECT_WASM_BACKEND's row. *Amended 2026-12-23: the rows v0.2.95 to
  v0.2.99 carry B1 to B4 and L1 to L7, v0.3.0 follows them, and the v0.3.x rows and themes lose what moved.*

## 11. Issue #2681

The issue audited PROVEN_CORE and DIRECT_WASM_BACKEND from the question "should Yo compile to a bytecode first and
verify it". Its counts were re-derived at its commit `da0abf7ea8` and hold. What it did not read is VERDICTS-130,
which was in that tree: the loan-facts tables are a third definition of the lowered program, and the only one with
a release.

| # | Finding | Verdict | Applied |
| --- | --- | --- | --- |
| 1 | Core and YIR are two lowered forms and neither plan cites the other | **Confirmed, and it is three.** High stands | L-D2; both plans amended. "Whichever is built first" is known: the builder of B1 |
| 2 | P4 would compare C with a Core the emitter does not consume | **Confirmed, with one correction.** The plan has a bridge, P1's differential (the reference evaluator against the binary on observed results); it is a test, and P4 needs the emitter to print the form. P2's sentence needs the same: a checker that validates a Core the binary was not made from says nothing of the binary | P4's precondition "after LOWERED_IR L7"; P1 and P2 reworded |
| 3 | PROVEN_CORE does not say P4 is outside 0.3.x | **Confirmed.** Low | one sentence in P4 |
| 4 | A verified form adds a trusted statement-maker, and may put kernel evaluation on the build path | **Half.** (a) is right and is now P4's second precondition. (b), a validator-shaped workload in K3's measurement, is declined: P4 is research-grade with no release and K3 is in flight. P4 records that the route is decided at its trigger | P4 |
| 5 | No mention of proof-carrying code, nor of the tree's own calibration of the alternative | **Confirmed.** Low | three references |
| 6 | No registry row for V1 to V4 | **Confirmed** | rows `PROVEN_CORE.V1` and `V2`; `V4` as superseded by `PROOF_KERNEL.K-D3`. V3 was a start condition that v0.2.80 met and gets no row |
| 7 | "Every emitted module is validated" does not say what validation cannot see | **Confirmed** as a sentence. Its aside that no production engine is verified was not checked and is not needed | D14 |

Its six questions:

1. **One artefact?** Yes. No reason was found for a printer of P1's own: P1 has no release, and neither it nor W2
   lands before v0.3.0.
2. **Is the reading of P4 right?** Yes, with the correction in row 2.
3. **Is finding 7 worth a sentence?** Yes.
4. **Kernel-evaluated definitions, or a checker in Yo whose rules carry proofs?** *Judgment:* the second, by the
   arrangement PROVEN_CORE §5.3 already has for the Core checker: a copy in Yo inside the compiler and a reference
   copy that is the Lean definition the soundness proof is about. A kernel evaluating a checker over 126 MB of C
   on every build is not a build step. K-D1 is not amended by it, because the per-build run is of the checker and
   the kernels check its proof once; a result must say which copy ran. It is decided at P4's trigger.
5. **Are findings 5 and 6 worth a PR?** They are in this one.
6. **Severities and evidence.** The severities stand, with 4 lowered to Low. No count was wrong. Missing: VERDICTS-130 §2
   ("Reuse beyond borrows") and B5, and `LOAN_FACTS_PASS.md`, merged the same day.

## 12. Not verified

- Nothing was built or run. No line of YIR exists.
- **The classing of §2.2 is one reader's**, over a sample of 48. The interval is the sample's, not the classing's.
- **Whether the evaluator ever places a drop under a run-time flag** (a value moved on one path only) was not
  read. If it does, V8 reads the flag's `branch` as paths; if a path can drop twice by design, V8 as written is
  wrong. That is why it starts as a report. *Answered 2026-12-23 (§7): it does not, and no path drops twice.*
- **That the loans tables can be derived from a body alone** (§4.3 item 2) is by reading `LOAN_FACTS_PASS.md` §3
  to §5: each input of `relate` is a type, a signature or a statement. It was not tried.
- **That both emitters can share declarations function by function** (§8.2) is by reading the module list of
  `src/codegen/functions/` and `types/`. A state machine's frame type is named by its callers, and whether that
  holds across the two emitters before L6 was not traced.
- **The sizes** of §8.4 and the lane-weeks. The emitter's rules were counted in lines, not read rule by rule.
- **How other compilers cut it** (§3) is from memory and from this tree's catalogues, not re-read at the sources.
  The references added to PROVEN_CORE (Necula and Lee 1996, Necula 1997, Appel 2001) are from memory too.
- **Where the lowering runs in `compile`**: at the body's end for every evaluated body, or when a function is
  collected. The first is this plan's (one call site); L3 measures how many bodies are lowered and never emitted.

## 13. The registry rows

`LOWERED_IR.L-D1` to `L-D8`, and `PROVEN_CORE.V1`, `V2` and `V4`, in [`DECISIONS.tsv`](../DECISIONS.tsv). L-D5
is superseded by L-D6. The rows of this plan have the check `none` until the code exists: L-D4's becomes
`tests/internal/yir-validator.test.yo` with step 0 (§14.4), and L-D7's becomes `scripts/check-yir-kinds.sh` and
`tests/yir/known-failing.tsv` with step 1.

To re-derive §2's counts, from a checkout of `f61a86e46a`:

```sh
grep -c -E '^BK_[A-Z_0-9]+ ::' src/expr.yo; grep -c -E '^BF_[A-Z_0-9]+ ::' src/expr.yo      # 61; 204
grep -c -E '^\(g_[a-z_0-9]+ : RefCell\(' src/expr-info.yo                                   # 80
cat src/codegen/exprs/*.yo | wc -l                                                          # 27183
cat $(find src/codegen -name '*.yo') | wc -l                                                # 65412
cat src/codegen/async/runtime*.yo src/codegen/parallelism/runtime.yo src/codegen/c/*.yo \
    src/codegen/functions/gc-runtime.yo | wc -l                                             # 20035
grep -rc get_expr_info src/codegen | awk -F: '{s+=$2} END{print s}'                         # 305
grep -rl deferred_drop_expressions src/codegen | wc -l                                      # 16
grep -rlE 'expr_info_set_lowered_to|record_lowering\(' src | wc -l                          # 11, expr-info.yo's own included
grep -rlE 'expr_info_lowered_to|lookup_lowering|\.lowered_to' src | wc -l                   # 22
ls issues/fixed | grep -cE '^2026-(10-2[4-9]|10-3|11|12)'                                   # 983
```

The sample of §2.2 and its classes, in the sample's order:

```sh
python3 -c "
import os, re, random
pop = sorted(f for f in os.listdir('issues/fixed') if re.match(r'2026-(10-2[4-9]|10-3|11|12)', f))
random.seed(2681)
print('\n'.join(random.sample(pop, 48)))"
```

```text
 0 E   1 A   2 R   3 B   4 E   5 E   6 A   7 A   8 A   9 R  10 B  11 R  12 R  13 E  14 R  15 A
16 R  17 E  18 R  19 R  20 E  21 A  22 R  23 R  24 M  25 E  26 A  27 C  28 A  29 A  30 E  31 R
32 E  33 A  34 A  35 R  36 A  37 A  38 R  39 R  40 B  41 A  42 A  43 A  44 A  45 B  46 R  47 C
```

The S1s among them are 3, 6, 8, 10, 15, 17, 24, 33, 37, 40, 41 and 47.

## 14. Amended 2026-12-23, second decision: the whole form before v0.3.0

The maintainer read this audit and asked, the same day: "Can we get the whole IR implemented as soon as possible?
If yes lets do it before v0.3.x. Feel free to plan more v0.2.9x". This section is the answer and the plan. The
coordinator adopted it on 2026-12-23, with the maintainer's message as the authority for moving v0.3.0 and adding
v0.2.95 to v0.2.99; §14.14 lists what the maintainer may want to overturn.

"The whole IR" is L1 to L7: the lowering complete, the C emitter printing YIR, the tree emitter deleted. B1 to B4
of VERDICTS-130 come with it (§14.6). L8 and L9 stay after v0.3.0. Nothing was built or run for this section
either; every number of days is *judgment*, and §14.2 says what it rests on.

### 14.1 The answer

**Yes.** v0.3.0 is cut after the tree emitter is deleted, and that is 4 to 8 weeks from 2026-12-23: v0.3.0 between
about 2027-01-22 and 2027-02-20, where the roadmap had "early January". No date before 2027-01-20 can be
supported.

"As soon as possible" means two things. Every part that can be written in parallel starts now. And the release
waits only for the chain of §14.2, where each link needs the one before it *verified*, not written.

| | v0.3.0 holds | v0.3.0 moves by | What the release that starts the 0.3 surface carries |
| --- | --- | --- | --- |
| **A** (chosen) | the loans pass as the checker (B4), one lowering, the C printed from YIR, the tree emitter and the tree checker deleted | 4 to 8 weeks | a checker that has decided for about three weeks and an emitter that has been the default for about one |
| B | the loans pass as the checker; YIR is the form of the analyses; the tree emitter | 3 to 4 weeks | the new checker only. Class C stays, compared by O1 on every battery |
| C | what was planned on 2026-12-22 | nothing | nothing new. B4's change of which programs are accepted, and the window with two emitters, fall inside 0.3.x |

**The choice between A and B is made at the checkpoint CK1** (§14.4, about 8 to 12 days in), on data: whether the
evaluator's records determine the C. Up to CK1 the work is what v0.3.1 planned as B1 to B3 and L1 to L3, done
now and off by default. So what is committed on 2026-12-23 is only that v0.3.0 does not follow v0.2.94 directly.

### 14.2 What the range rests on

| Measure | Value | From |
| --- | --- | --- |
| PRs merged to develop a week, last ten weeks | 82 to 195 | `git log --first-parent origin/develop`, weeks ending 2026-10-21 to 2026-12-23 |
| Lines added under `src/` a week, same weeks | 10,524 to 46,725 | the same, `--shortstat -- src` |
| A new subsystem with a written design and an outside oracle | PROOF_KERNEL K2: 7,075 lines in one PR, decided 2026-12-19, merged 2026-12-23 | #2657 |
| A feature across the evaluator and the emitter | GENERATORS G-1b 3,062 lines; COROUTINES C-1 2,922 | one PR each, 2026-12-11 and 2026-12-15 |
| PRs a day that touch `codegen/exprs`, `functions` or `async` | 1 to 14, from 2026-12-10 to 2026-12-23 | the same log |
| Releases | 24 in 62 days (v0.2.68 to v0.2.92) | the tags |

**Writing is not the limit.** §8.4 with the solver is 29,000 to 42,000 new lines, about one week of what the
lanes add to `src/`. A lane-week of §8.4 is 4,000 to 5,000 new lines (VERDICTS-130 sized B1 so); K2 wrote more
than that in four days. The limit is this chain, which more lanes do not shorten:

| Link | Why it is serial | Days |
| --- | --- | --- |
| 1. The interface: `src/yir/` with its constructors, dump and validator | one author; every other lane codes against it | 1 to 2 |
| 2. The builder's spine, then the lowering converged over `./src`, `./std` and the tests | the spine is one author's (2 to 3 days); convergence is rounds of build, run, read the differences, and each round costs a compiler build | 6 to 12 |
| 3. The printer converged: every non-suspending function printed from YIR, twin compilers equal | the printer is written beside link 2, but only a body the builder lowers complete can be compared | 5 to 10 |
| 4. Frames: `yir` with no fallback on the suite and on the compiler, the fixpoint | needs link 3. `src/cli.yo` alone has 131 `io.async` and `io.await` sites, so the compiler is not its own test before this | 5 to 12 |
| 5. The window before the default flips (§14.5) | evidence | 4 to 6 |
| 6. One release with YIR as the default, then the deletion | a soak with the fallback still in the tree | 4 to 7 |

That is 25 to 49 days. "4 to 8 weeks" adds the S1 work that goes on beside it and the machines (§14.10). The
ranges of links 2 to 4 have no measurement behind them. What speaks for the short side: a replacement has the
incumbent as its oracle on every test and on the compiler's own C, which a new feature never has. What speaks for
the long side: `LOAN_FACTS_PASS.md` had five wrong rules in a text a reviewer had read, and the emitter took 215
fixes in nine weeks.

### 14.3 The releases

A row is a target, as in the roadmap. A release that only bumps the seed, or carries a batch of S1 fixes, takes
the next number and the rows below move by one; after v0.2.99 comes v0.2.100.

| Release | Scope | Cut when |
| --- | --- | --- |
| v0.2.93 | unchanged. Nothing of this plan merges before its tag, except documents | as planned |
| v0.2.94 | unchanged (S6c, UA-B, O2-d with O2-e, static in holders). Beside it, **step 0**, all off by default: `src/yir/`, the routed rejections, `YO_DROP_TRACE`, the head census, `relate`. Its notes list, as known issues, the S1s that wait for the pass (§14.6) | as planned |
| v0.2.95 | **Lowered** (step 1: L1 with L3, B1, B2). Every body that does not suspend lowers complete; the validator with V8 enforced; `yo check --emit-yir`; the solver passes B2's gate; the second opinion and the drop comparison run on every develop battery (B3). The waiting S1s are still known issues in its notes, each now with the pass's verdict on its corpus row | CK1 |
| v0.2.96 | **The pass decides** (B4): the tree checker's tables, look-ahead, loop replay and pins are deleted, and each waiting S1 is closed by a row the pass rejects. **Printed, behind the knob** (step 2: L4, L5): `YO_EMIT_VIA=auto` prints every non-suspending function from YIR, closures and `dyn` included, and the twin compilers agree | B4's gate (§14.6); step 2's exit |
| v0.2.97 | **Frames, behind the knob** (step 3: L6). `YO_EMIT_VIA=yir` with no fallback compiles the suite, std, the example projects and the compiler; the fixpoint holds under it | step 3's exit |
| v0.2.98 | **The default flips** (step 4a): YIR is the emitter; the tree emitter stays behind `YO_EMIT_VIA=tree` for this one release | gate G-b |
| v0.2.99 | **The tree emitter is deleted** (step 4b: L7), with its collectors and the suspension analyses | gate G-c |
| v0.3.0 | The notes and the docs pass, as the roadmap has them, on v0.2.99's compiler | after v0.2.99 |

v0.2.96 changes one thing a user sees (which programs are accepted), v0.2.98 one (the C), and no release changes
both.

### 14.4 The steps: lanes, files, gates

A lane owns files, and no two lanes of a step write one file. "The interface" of a step is written and merged by
one author before the other lanes of that step merge anything.

**Step 0, the base.** Starts 2026-12-23 on branches. Interface: `src/yir/`.

| Lane | Builds | Owns |
| --- | --- | --- |
| `yir-iface` (one author; the hardest piece of the step) | the tables of §5.7 complete from the start (`prim`, `cast`, `check`, `fn`, `static` beside `opaque`), the constructors a test builds a body with, the type of a place, the dump, the validator with V1 to V7 and V9 to V11 enforced and V8 and V12 as reports, one refused body per rule | `src/yir/`, `tests/internal/yir-validator.test.yo`, `tests/internal/yir-dump.test.yo`, `tests/yir/` |
| `yir-kinds` | each of the 266 head constants classed (61 `BK_*`, 205 `BF_*` on `177afb9393`; the first count here was 265), with the three heads the dispatch names by a literal (`->`, `=>`, `assert`) (no step, a place, a statement, a `prim`, a call, a builtin with the function that spells its C today), and the script that fails on a head in no list | `src/evaluator/yir-build/kinds.yo`, `scripts/check-yir-kinds.sh` |
| `ir-decisions` | by reading: every choice the tree emitter makes from state the evaluator does not record (an order, a temporary, a drop point, a calling convention), each with the record it would need | an appendix of this file, §15, by its own PR |
| `ir-drop-trace` | `YO_DROP_TRACE=1` (`LOAN_FACTS_PASS.md` §8.2) | one helper in `src/codegen/utils/` and its calls in `src/codegen/` |
| `ir-routing` | under `YO_BORROW_FACTS`, a rejection of an owned code is recorded and evaluation goes on (`LOAN_FACTS_PASS.md` §2) | one mechanical PR over the 16 files of `src/evaluator` and `src/types` that raise E0910, E0911, E0912, E0923 or E0942, merged at an announced hour |
| `loans-relate` | `positions(T)` and `relate(A, B, variance)` over types alone | `src/evaluator/loans/relate.yo`, `facts.yo`, their internal test |
| `ir-records` (added 2026-12-23, §14.15) | the two facts the census found that only the emitter knows: a temporary whose scheduled drop must not run, and the concrete type of a specialization's opaque result | one new file for the two records, and the lines that write them in `evaluator/utils.yo`, `exprs/begin.yo`, `calls/comptime-fn.yo` and `calls/function.yo` |

Rule for the interface: `src/yir/` imports `src/expr.yo`, `src/token.yo` and `src/types/` and nothing of the
evaluator or of codegen. Two files of `src/types/` are excepted, because they reach `env.yo`, `value.yo`,
`expr-info.yo` and the evaluator: `env-lookup.yo` and `flowability.yo` (the coordinator checked every file of
`src/types/` on `177afb9393`; the others are clean). The same holds for `src/evaluator/loans/`. A body no program
lowers to is built through the constructors, so its tests do not evaluate the compiler and run on the seed with
no stage 1.

Exit: the validator's test refuses one body per rule and the dump test is byte-equal across two runs; with no knob
the C of `src/main.yo` is byte-identical before and after the trace (an emit-diff with `YO_STD` pinned), and the
verdicts of `tests/origins/unsound` and the two corpora are unchanged after the routing; with `YO_BORROW_FACTS`,
the share of rejected bodies whose evaluation completes after the recorded rejection is published
(`LOAN_FACTS_PASS.md` §9 names it as the risk).

**Step 1, lowered.** Interface: the builder's spine. The builder is a directory, `src/evaluator/yir-build/`, not
the one file §4.3 named, so that each family of forms has an owner.

| Lane | Lowers | Owns |
| --- | --- | --- |
| `spine` (one author; the second interface) | the hook and the knob `YO_YIR`; the walk and its dispatch over `kinds.yo`; regions, temporaries, provenance; a block with its drops and storage ends; identifiers with their three readings; places; a literal's body when its capture record exists | `yir-build/walk.yo`, `places.yo`, `drops.yo`; the hook lines in `exprs/begin.yo` and `values/anonymous-function.yo` |
| `bind` | `:=`, typed bindings, destructuring, `p = e` with its old value, re-points, a reference assignment | `yir-build/bindings.yo` |
| `control` | `cond`, `while` and unrolled loops, `&&` and `\|\|`, `return`, `break`, `continue`, `panic` and `never` | `yir-build/control.yo` |
| `match` | the scrutinee; per arm the test, the bindings, the guard, the `branch`; the arm's drops; a scrutinee known at compile time | `yir-build/match.yo` |
| `calls` | calls, methods, operators, defaults, two-phase operands, indirect, `dyn` and closure calls, each with the definition's id, its type arguments and the instance | `yir-build/calls.yo` |
| `aggregates` | constructors, tuples, arrays; closure, `io.async`, `gen` and `coro` literals as capture records, `io.async` of a function value as `future-of`; `dyn`, the casts | `yir-build/aggregates.yo` |
| `builtins` | the `BF_*` builtins as `prim`, `cast`, calls of the runtime, `asm`, the parallelism entries | `yir-build/builtins.yo` |
| `lowered` | the recorded lowerings (`LOAN_FACTS_PASS.md` §4.2): `try`, the clone expansion, the rewritten assignments, a run-time clause as `check`, the step pin | `yir-build/lowered.yo` |
| `roots` | module-level initializers, statics, test bodies and the harness's `main` | `yir-build/roots.yo` |
| `suspend` | `io.await` in an `io.async` body and `yield` as `suspend` statements; the argument of a resume. An await that blocks (`io.await` in any other body, a join handle's await) is a call of the run time's function and no `suspend` (V10). No frame. (An assignment has one order everywhere since `LOAN_FACTS_PASS.md` §4.1 was corrected, so a state machine has no save order of its own) | `yir-build/suspend.yo` |
| `derive`, `solve` | the pass's tables from a finished body; the solver, a port of `tests/origins/model.yo` to §5 of `LOAN_FACTS_PASS.md` | `src/evaluator/loans/derive.yo`, `solve.yo` |
| `ledger` | the knob's lines, `report.yo`, `DISAGREEMENTS.tsv` and `DROPS.tsv` with their compare scripts, B2's corpus gate and its ablation run, the CI jobs | `src/evaluator/loans/report.yo`, `tests/origins/facts/`, `scripts/yir-*.sh`, the jobs in `.github/workflows/` |
| `mirror` | `scripts/yir-gate.sh`, `tests/yir/known-failing.tsv`, and the twin of every fix that lands in the tree emitter or the drop elaboration (§14.7) | those two files |

A family lane owns three things beside its file: the dump goldens of its forms in `tests/yir/`, the validator
failures and the drop differences of its forms over the corpora, and the rows of `LOAN_FACTS_PASS.md` §4.1 that
describe them (a row found wrong is corrected in the same PR).

Entry: step 0's `yir-iface` merged. Family lanes merge after `spine`.

**Exit, which is CK1.** On one develop commit:

1. `YO_YIR=all` over `./src` and `./std` (`check`) and over the language tests and `tests/origins` (`yo test`):
   every body lowers or is counted under a reason of `LOAN_FACTS_PASS.md` §2, and no body of `./src` or `./std`
   that does not suspend holds an `opaque`.
2. V1 to V12 pass, V8 enforced. Every V8 finding was classed: a fault of the builder is fixed, a leak or a double
   drop of the compiler is filed.
3. O1: the drop trace equals the body's `drop` and `storage_dead` statements, or the difference has a row. No
   `facts-wrong` row is open. **No row says that the emitter decided from state the evaluator does not record.**
4. B2's gate with its ablation (`LOAN_FACTS_PASS.md` §8.3).
5. Published, not gating: the builder's line count; the time and the peak of `compile src/main.yo` under
   `YO_YIR=all` beside the plain run.

If item 3's bold sentence fails for more than a few decisions, each needing a new record in the drop elaboration,
choice A becomes choice B: the printer waits, the records are added one at a time (§9.2), and v0.3.0 is cut after
B4. The `ir-decisions` lane of step 0 exists to know this by reading, days before the trace shows it.

**Step 2, printed.** Interface: the printer's spine. Its code may be written from `yir-iface`'s merge, against
bodies built by hand; its CI leg turns on at gate G-a.

| Lane | Prints | Owns |
| --- | --- | --- |
| `p-spine` (one author; the third interface) | a function from its body: the prologue (from `functions/declarations.yo`, shared), locals, statements, regions as nested blocks, `#line`; the switch `YO_EMIT_VIA=tree\|auto\|yir` per function and its count of fallbacks by reason. *Amended 2026-12-25 (§16.3, R4): the switch picks from a list of printers and has a third entry, the LLVM printer; the count is per printer and per reason.* *Written 2026-12-25: the rules every lane keeps are the head of `core.yo`, what a printer may ask of the C program is the trait in `names.yo`, and each lane's file holds one worked example* | `src/codegen/yir/core.yo`, `names.yo`, `context.yo`, `printer.yo`, `switch.yo`; `src/codegen/shared/`; the switch lines in `functions/generation.yo` |
| `p-places` | a place as a C lvalue: fat references, slices, owning handles, indices. *Amended 2026-12-25 (§16.3, R2): a step maps to a field through the type's field list, never through a name built here* | `codegen/yir/places.yo` |
| `p-calls` | the calling conventions: a parameter passed by pointer, `Fn`, `FnMut` and `FnOnce`, `dyn` tables, indirect calls, `extern`. *Amended 2026-12-25 (§16.3, R1): the C prototype of a function is data from one function, and the prologue and every call site spell from it* | `codegen/yir/calls.yo` |
| `p-ops` | `prim`, `cast` and the builtins. The functions of `codegen/exprs/` that spell one operator's C are changed to take operand text, and both emitters call them; they move to `codegen/yir/` at the deletion. *Amended 2026-12-25 (§16.3, R3): the runtime entries are a table: C name, signature, a macro over a type name or not.* *Written 2026-12-27: the conversions have a file of their own* | `codegen/yir/ops.yo`, `casts.yo`; those leaf functions |
| `p-values` | aggregates, constants (through `exprs/comptime-value.yo`, shared), `check`, `drop` through the drop glue of `functions/`. *Amended 2026-12-25 (§16.3, R5): the glue of a type is one C function, which both emitters call.* *Written 2026-12-27: constants and statics are printed from `Body.data` (#2793), not through `comptime-value.yo`, and a static object is keyed by the id both emitters read (`src/constant-object.yo`)* | `codegen/yir/values.yo`, `constants.yo` |
| `p-reach` | reachable functions and types from YIR, beside the two collectors | `codegen/yir/collect.yo` |
| `b4` (three lanes at most) | the pass's verdicts become the errors, with the notes the CLI goldens have; then the deletion in `evaluator/utils.yo`, `calls/function.yo`, `exprs/match.yo`, `builtins/gen.yo` | the tree checker's functions, by a list the `ledger` lane writes |

Exit: under `auto` the only fallback reason left in `./src`, `./std` and the tests is "the body suspends"; O2 on
the language suite and std, with a sanitizer leg; O3 (§14.5); O4 under `auto` on Linux and macOS.

**Step 3, frames.** Three lanes: the frame layout as a pass from YIR to YIR over the solver's liveness
(`src/yir/frames.yo`, `liveness.yo`); the printer of a step function, its resume dispatch and an embedded child
frame (`codegen/yir/suspend.yo`); `gen` and `coro` (`codegen/yir/gen.yo`). §14.12 says what L6 no longer has to
do for C. *Amended 2026-12-25 (§16.2, A3): the frames pass writes the frame into the body as data, its header, its
frame locals in field order and the shape of each slot; no printer orders, pads or sizes a frame.* Exit: `yir` with no fallback on the language suite, std, the `tests/internal` files in CI, the CLI
cases and the example projects; O5; O4 under `yir` on every native leg; the sanitizer and thread batteries.

**The cut of step 3** (2026-12-28, one lane, one PR a piece; each keeps the knob at `tree`).

| Piece | What it prints | What turns from fallback to printed | Depends on |
| --- | --- | --- | --- |
| F1 `gen` | `src/yir/frames.yo` (the pass) and a `gen` body: its step, its literal, `next` and `drop` | the step of every `gen`; "a step of a generator" and the literals of the 22 language test files with a `gen` (`generators`, `generic-suspendable-instances`, `contracts-inherited-steps`, `generic-recursive-suspendables`, `trait-default-instances`, `ref-payload-binding`, …), and std's iterators written with `gen` | |
| F2 `coro` | the parameter, the argument of a resume, the result, `resume` | the 13 files with a `coro` (`coroutines`, `contracts-exit-after-drops`, `operand-order`, `opaque-impl-member`, …) | F1 |
| F3 starts and waits | in an ordinary body: the literal of an `io.async`, `future-start`, and `__yo_io_await`, `__yo_io_spawn`, `__yo_join_handle_await`, `__yo_box_future_new`. The futures' own code is still the tree emitter's. **Done 2026-12-29** (`src/codegen/yir/starts.yo`): with F1 the 131 test files with an `io.async` go from 18,632 to 21,371 printed functions of 21,403 | 1,778 literals and 191 calls of the 509 files' run: the functions of the 132 files with an `io.async` that do not themselves suspend | |
| F4 `async`, no await | an `io.async` body that never waits: it is the C function that its future's step calls, so F1 prints it like a closure's body | "an async body" (318) | F1, F3 |
| F5 `async`, awaits | `suspend(await)`: a child in the frame, a cell in the await slot, an operation of the loop; the abort of each state and the walk | the steps of the 197 files that await; the 41 files of `tests/async` | F4 |
| F6 the rest | `spawn_scoped` and the operation's slot, `future-of`, the future of a function value, the `recur` of a future or a generator | the last 16 rows with the reason `suspend` | F5 |
| F7 no fallback | nothing new: `yir` on the language suite, std, the CLI cases, `src/main.yo`; the frames' sizes and the generator and await benchmarks beside the tree emitter's | step 3's exit | F2, F6, the other fallback kinds |

The gate of a piece: its dump and frame goldens (`tests/yir/dump/suspend/`), a CLI case that runs a program under
`YO_EMIT_VIA=yir` and refuses a fallback, the files of its row under `auto` with the address sanitizer, one full
list of the language suite under `auto`, and with the knob off the C of `src/main.yo` byte for byte.

Decided with the cut:

- **What is outside a step stays one text for both emitters**: the frame's C type, the cell, its vtable, the
  constructors, `next`, `resume`, the task's resume function. A new frame is zeroed and gets its captures, whichever
  emitter prints the literal. What changes hands is the list of frame fields, the step, what a state holds, and
  what a state waits for.
- **The frame is chosen before the step is printed**, since the C type of a `gen` stands before every function. The
  pass says at that point whether the body can be printed. A body it accepted and the printer refuses is an error of
  the compiler, under `auto` too.
- **No move flag.** What a suspended frame holds is known for each state (rule V8: no drop stands under a run-time
  flag), so the pass writes, for each `suspend`, the places that hold a value with drop glue, and the release of a
  frame drops those of its state, newest first. Before the first step a frame holds its captures, and after a
  `return` nothing: the body has dropped them (`captures_owned`).
- **A local is in the frame** when its value is live across a `suspend`, or when its address was taken and its
  storage has not ended there. It is a field from its first store to its last read: no local moves between the
  frame and the stack.
- **Captures the body does not own** (F6). A literal without a capture list is lent its record (`Signature`), so its
  body neither ends it nor holds it in a state. The frame of a task drops it, last, whatever the state is and after
  the end too. A `gen` or a `coro` like that has no frame yet: the corpus has none.
- **A task that runs holds nothing for its own abort** (F5). What a body calls can abort the body's own task. The
  step stores `STATE_RUNNING` before the body goes on, and the abort walk drops nothing in that state: the body
  drops what it owns, and what it holds at its next `suspend` the release drops. The tree emitter drops the locals
  under the running body (`issues/fixed/2026-12-28-a-task-that-aborts-itself-loses-its-locals-while-it-runs.md`).
- **An await whose future runs to its end when it starts has no state** (F5): the frame pass is given those
  `suspend`s, so nothing is live "across" them and no field is made for them.
- **The future of a function value** (F6) is a handle whose instance the body cannot name. The lowering calls it
  open for the loans pass, as before; the copy codegen takes is closed, each such future a type of its own, and
  codegen spells it as the handle a call through the function value returns.
- **The functions that run a frame are `static`, and a small body with one suspension is `always_inline` in its
  parents** (F7). It takes the place of the tree emitter's fusion of an await with its wrapper: the C compiler puts
  the wrapper's step, its frame's making and its release in the parent's step. Without it `yield_now` awaited in a
  loop cost 11 % more instructions than the fused form with clang and 20 % more with gcc. `static` alone is in the
  tree emitter's C too, where it saves up to 20 % (gcc) on `scripts/bench/async-chain.yo` and 5 % of its code.
- **A check that fails passes one string and its position** (F7, v0.2.99) when its report is known at build time. With
  eleven arguments the failing path alone kept clang from inlining a small function with four checks. A static record
  for each check, the first repair, made the compiler's binary 4.2 MB larger than the tree emitter's by its relocations.
- **A task's `Io` ends with the first suspension where no later code reads it** (F7, `Frame.param_ends`). Its field
  then has the memory of the children that the frame embeds, and a wrapper of a wait has little else. The cell of a
  task holds the `Io` too, since a join asks a running task for it. With this no frame of the async tests is larger
  than the tree emitter's.
- **A new frame is not cleared, and the release of a finished one is a test** (F7). The step writes a field before it
  reads it, so the constructor writes only the state and what a release reads in every state. The drop of what an
  aborted task left is a cold function: as an inline copy in the dispose it made each decrement of a count dearer.
- **How the bar of 3 % is read** (F7). It holds for each cell of the benchmarks with clang, and for each mode of
  `scripts/bench-async-chain.sh` with gcc. For gcc's cells of `scripts/bench-generators.sh` and
  `scripts/bench-coroutines.sh` it holds for the sum of a column, and no coroutine cell is more than 15 % over. All of
  it holds: the generator columns with gcc go from 408 to 351 instructions an item (hand-written, inlined) and from
  1,839 to 1,589 (generators), and every coroutine cell is at or under the tree emitter's. Four of gcc's 16 inlined
  generator cells are over 3 %: the hand-written tree walks W5 (63 to 99) and W8 (63 to 101), the hand-written W4
  (45.5 to 48.5) and the generator W6 (21 to 26). W4 was not traced.
- **Cycles beside instructions** (amended 2026-12-30, for G-b). A division counts as one instruction, so the bar above
  did not see W6 take 1.6 to 5 times the cycles. For the generator and the coroutine benchmarks, with clang and gcc
  alike: no column's sum is more than 3 % over the tree emitter's in cycles, and no cell more than 15 %. A cell over
  that is allowed only with its cause written here and a line in the release notes. A benchmark's setup is a cell of
  its own: the figures leave it out, and it is a plain loop of `ArrayList.push`. A column with one cell is a cell, so
  15 % is its limit. The setups of all columns together are one sum per compiler, with the limit of 3 %.
  `scripts/bench-cycles.py` measures
  it on binaries that `yo compile` built: the median of 7 or more runs of `cycles:u`, both programs in turn on one
  core. A cell is over when all its paired differences point the same way. When they disagree it is measured again
  with more pairs and more items, and one that still disagrees is undecided, which is no pass. A cell near the limit
  is confirmed on the Mac mini.
- **A step reads a capture once** (`Frame.kept`, v0.2.98). The generator W6 computes `i % k`, and `k` is a capture, 64
  in the benchmark. `ArrayList.push(&frame.buf)` stays a call, so the C compiler takes every field of the frame as
  changed after it: it no longer knew that `k` is 64 and divided twice an item, where the tree emitter's build has
  `and $0x3f`. The frame pass lists the fields of the capture record that a step may keep: scalars that no statement
  assigns or lends (by `&`, to a closure or by `addr_of`), read in a loop that suspends. A capture with drop glue is
  no scalar, so the frame stays its one owner. A step of a `gen` or a `coro` reads each into a C local where it is
  entered. It also stores it back before it suspends: the frame has the value already, but without the store the next
  resume reads a field that the call may have changed, and W6 stays at 14.6 cycles. W6 went from 12.9 to 8.5 cycles
  with clang (the tree emitter's: 8.1) and from 14.9 to 3.8 with gcc (3.9).
- **Two arms that lie next to each other are `if` and `else`** (v0.2.98). A `branch` whose next statement begins an
  arm, and whose other target follows that arm, needs no `goto`; where the other target begins the second arm, the
  jump over it goes too. gcc takes a branch that ends in a `goto` for one that is seldom made, so it held the path
  of `ArrayList.try_push` that grows the list for the likely one (66 %; 50 % in the tree emitter's C).
- **Why gcc at `-O2` calls `ArrayList.try_push` in a loop** (traced 2026-12-30; an earlier text here blamed `push`,
  which gcc does inline). Its limit for a function declared `inline` is 70 units, and twice that when it reckons that
  the call gets 30 % faster (`--param inline-min-speedup`). The tree emitter's `try_push` is the larger one (98 units
  against 69) and goes in by that rule. The lowered one is cheaper by itself, so inlining it saves less than 30 %.
  `if` and `else` bring back the hand-written tree walks W5 (77.7 to 59.7 cycles; 56.5 for the tree emitter) and W8
  (76.4 to 50.8; 58.5), and W5 as a generator takes 63.3 against 100.9. Plain loops of `push` are still over: the
  setups of W4 (84.6 against 59.2), W5 (68.7 against 27.0) and of the coroutines (14.8 against 7.5). A shorter call
  for a failed check is not the way: it took a coroutine cell from 23 to 65 cycles. No `always_inline` is written for
  gcc's sake and std is not changed for one inliner.
- **gcc's value of `-O3` for that parameter, 15, is not passed** (decided 2026-12-30). It brings every setup to the
  tree emitter's figure or below. But a compiler built with it crashed in `check ./src`: more inlining met a fault of
  gcc 11 to 15, whose points-to analysis lets it delete the increment of a cloned count
  (`issues/fixed/2026-12-30-gcc-deletes-the-increment-of-a-cloned-count.md`). The setups are a listed exception to
  the bar.
- **The bar with gcc's points-to analysis off** (v0.2.97, for a gcc with a known fault in it; gcc 14.3, both programs
  with the pragma). Without the analysis the tree emitter's C loses more than the lowered one. Over are two setups,
  W5 (38.3 to 68.5) and the coroutines' (8.6 to 14.2). All setups together take 30 % fewer cycles, and every other
  column takes between 33 % and 0.6 % fewer. One cell is undecided: the hand-written coroutine of 256 bytes (2.1 to
  2.9, pairs from -113 % to +296 %).
- **Cells of a few cycles with a gcc that keeps the analysis** (14.4 and later; measured with gcc 14.3 without the
  pragma). As built, over are W1 hand-written (2.2 to 2.8, out of line 8.4 to 10.8), the generator W3 out of line
  (11.2 to 13.2) and the hand-written coroutines of 256 and 4096 bytes (1.7 to 3.3, 2.0 to 2.7). With loops aligned
  and jumps off 32-byte boundaries in both programs, W1 inlined alone is over (2.5 to 3.6), and the coroutine columns
  stand at +0.8 % and -18.2 %. Three coroutine cells are undecided there (2.4 to 2.9, 1.7 to 2.0 and 1.6 to 2.2; their
  pairs run from -115 % to +134 %). In W1 the loop has two blocks and two taken jumps an item, and the answer of
  `__builtin_add_overflow` goes through a register.
- **Not copied from the tree emitter**: the fusion of a small wrapper into its caller, the late entry of a
  generator's local, one field for two locals. Each is an optimization; F7 measures what it is worth.

**Step 4, the flip.** 4a: one PR makes the lowered form the default (gate G-b): `YO_EMIT_VIA=auto`, so that a
function the printer leaves is written by the tree emitter and stops nobody's build, while CI runs `yir`. `yo compile`
lowers every body for it (`yir_emit_c`); a `check` lowers what the loans pass judges, as before. 4b: one PR deletes what §8.1's L7 row lists
and moves the shared leaf functions (gate G-c). Each is one commit, so each can be reverted as one.

### 14.5 The gates that replace G

"Needed" is the maintainer's decision of 2026-12-23. "Faithful" was to be read from 14 nights. Nights stood for
two things: enough different inputs, and time for a rare failure to show. Develop takes 15 to 40 merges a day, and
every battery can compile the compiler twice and compare about 126 MB of C, so different inputs arrive by the
battery, not by the night.

**No gate waits for time to pass** (maintainer, 2026-12-30; `AGENTS.no-soak-time`). A gate is a state of one commit: every
check it names is green in one complete run. The counts of batteries and days that stood here until then are gone. What
they stood for, a rare failure, is looked for by running the parts that can be flaky many times side by side.

| Gate | Before | What must hold |
| --- | --- | --- |
| **G-a** | the printer's CI leg (`auto`) turns on | CK1's items 1 to 3 on one develop commit. A state, with no waiting period |
| **G-b** | the default flips (v0.2.98) | (1) `YO_EMIT_VIA=yir`, no fallback, on the language suite, `yo test ./std`, every `tests/internal` file, the CLI cases and the example projects: the same verdict per test as the tree emitter, or the difference is a filed fault of the tree emitter (O2, §8.2). (2) O4 and O5 under `yir` on Linux x86-64, macOS, Windows and Linux arm64, and the wasm tests. (3) The address, undefined-behaviour and thread sanitizer batteries under `yir`. (4) O3 with what exists: every accepted program of `tests/origins/unsound` (461 today) and of the two corpora, and one full run of the generator G-D (`scripts/origins-gen.py`), compiled under both emitters with the address sanitizer, with the same output and exit code. (5) `tests/yir/known-failing.tsv` is empty. (6) All of it green on one commit. (7) `compile src/main.yo` under `yir` fits the smallest machine that builds the compiler (the 16 GB Mac mini, a GitHub runner); its time and peak are published. (8) Each gcc cell of `scripts/bench-generators.sh` that is more than 15 % over at `-O2` (W5 and W8 hand-written, the generator W6; §14.4, "How the bar of 3 % is read") has its cause in one paragraph: which pass of gcc gives up, and whether another spelling of the same body avoids it. gcc is a compiler that users have. (9) The cycles of §14.4 hold (`scripts/bench-cycles.py`) |
| **G-c** | the tree emitter is deleted (v0.2.99) | v0.2.98 is published, so one release has the fallback. The deletion is green in one complete run: the suites, the fixpoint, the example projects and the native legs, with no function on any target left without a lowered form. No miscompile that made somebody set `YO_EMIT_VIA=tree` is open |

The loans pass has the same shape of gate (§14.6): a state, for B2 and for B4.

**The state of G-b** (2026-12-31; edit the row when it changes). Under `yir` a function without a lowered form is an
error, so a green run is one without a fallback:

| Item | Result |
| --- | --- |
| 1 | the language suite, `yo test ./std`, `tests/internal`, the CLI cases and the five example projects: green at 9a080939e4 (the suite and std, 18 and 16 tests of the examples). At 6c13ff6958 the CLI cases and 10 of 12 shards of `tests/internal`: a function was left only in the three cases that compile twice in one process (repaired); the other reds were goldens that other changes of v0.2.98 moved, and the line of the knob itself in the output |
| 2 | macOS arm64 and x64, Windows x64 and arm64, Linux arm64, wasip1 and emscripten, their test files under `yir`: 28 jobs green at f3743c0935. At 652133e4e3 red in two test files, both repaired in v0.2.98: `tests/size-of-declared-types.test.yo` (`derive` refused a constant field, every platform) and `std/heap/stack-fallback-raw.test.yo` (it depended on the address of the stack, Windows arm64) |
| 3 | the address sanitizer in item 4 and in the generator below, the undefined-behaviour sanitizer over the language suite, the thread sanitizer over `tests/sync` and the thread programs: green at 9a080939e4 (242 thread tests) |
| 4 | the accepted programs of `tests/origins/unsound` and of the two corpora by both printers with the address sanitizer: 900 of 902 the same at 6c13ff6958; the tree emitter passes an address for a number in one, which is right from its lowered body, and the other reads the memory of a function that has ended |
| 5 | no list of known failures was needed: a file that failed was repaired |
| 6 | four commits of one branch and not one: the table names them. The last, 652133e4e3, had `test.yml` with the default printer and `native.yml` under `yir`. Red in `test.yml` there: the same first file, goldens of other changes of v0.2.98, and one unformatted file; all repaired |
| 7 | `compile src/main.yo`: 177,875,986 bytes of C by the tree emitter and 187,427,082 from the lowered bodies (+5.4 %); peak 5,806,580 and 5,947,060 kB (+2.4 %). The compiler of the second C is the faster one: 376 s against 420 s for the emission of itself on a GitHub runner |
| 8 | W6: a step keeps the captures that nothing changes. W5 and W8: `if` and `else` for arms side by side (§14.4) |
| 9 | clang: every column holds. gcc: the two tables below, with their exceptions (accepted 2026-12-30), which go into the release notes |

Beside the gate: `scripts/match-fuzz.py` writes random `match` programs, computes their answers itself and compares each printer with them. It was
written after an or-pattern inside an alternative of another one took the wrong arm, which no test had.

**Item 9 with gcc** (2026-12-30, gcc 14.3 at `-O2`, cycles an item, the median of 9 runs; the sum of a column's
cells). Yo ships clang, so a gcc column does not hold up the flip: only a wrong result does, or a clang column over
the bar. gcc is not measured again for G-b.

With its points-to analysis off, as v0.2.97's C has it for every gcc with the fault:

| Column | Tree emitter | YIR | |
| --- | --- | --- | --- |
| generators, setup | 255.8 | 171.0 | -33.2 % |
| coroutines, setup | 8.6 | 14.2 | +65.5 %, exception |
| generators inlined, hand-written | 257.7 | 180.3 | -30.0 % |
| generators inlined, `gen` | 721.3 | 649.6 | -9.9 % |
| generators out of line, hand-written | 286.4 | 235.7 | -17.7 % |
| generators out of line, `gen` | 307.1 | 256.8 | -16.4 % |
| coroutines, hand-written | 27.1 | 26.9 | -0.6 % |
| coroutines, `coro` | 26.1 | 23.5 | -9.9 % |

With the analysis on, loops aligned and jumps off 32-byte boundaries in both programs:

| Column | Tree emitter | YIR | |
| --- | --- | --- | --- |
| generators, setup | 120.8 | 167.3 | +38.5 %, exception |
| coroutines, setup | 6.9 | 15.0 | +117.0 %, exception |
| generators inlined, hand-written | 281.3 | 242.8 | -13.7 % |
| generators inlined, `gen` | 864.5 | 804.4 | -7.0 % |
| generators out of line, hand-written | 330.7 | 281.3 | -14.9 % |
| generators out of line, `gen` | 344.3 | 299.1 | -13.1 % |
| coroutines, hand-written | 24.5 | 24.7 | +0.8 % |
| coroutines, `coro` | 31.5 | 25.8 | -18.2 % |

The exceptions, with their causes in §14.4: loops of `ArrayList.push`, which are the setups W4 (58.2 to 85.0), W5
(26.8 to 68.7) and the coroutines' (6.9 to 15.0); and the hand-written W1 inlined (2.5 to 3.6). Coroutine cells whose
pairs disagree count under their columns. As built, without the alignment, the two coroutine columns stand at +13.1 %
and +9.9 %.

What these gates do not see, and why that is accepted: a miscompile on a path no test, no generated program and
no line of the compiler takes. The tree emitter has the same blind spot today, and after the flip the validator
checks every path of every body for the drop rules (V6 to V8), which no test did.

### 14.6 The borrow checker

**The order.** B1 and B2 are step 1. B3 is not nightly: the second opinion and the drop comparison are jobs of
every develop battery from v0.2.95. B4 is v0.2.96, a release before the default flips. B4 is not on the flip's
chain, so a late B4 holds v0.3.0 and not the printer.

**Why B4 belongs before v0.3.0.** It changes which programs are accepted, in both directions: `a2`, `a3`, `a7`
and `e1` of VERDICTS-130 become legal and the open holes become errors. v0.3.0 starts the 0.3 surface. And the
lanes on the tree checker are writing code that B4 deletes, at several S1s found a day.

**B4's gate.** B2's gate and ablation; no open row of kind `hole`, `pass-bug`, `facts-wrong` or `design` in
`DISAGREEMENTS.tsv`, and `code` and `site` empty; G-A to G-D green, all on one commit; VERDICTS-130's cost rule (above 10% of `check ./src` the pass stays a CI job). If B2 fails for a
structural reason, the pass stays a second opinion and the flip goes on without B4.

**Until B4: what happens to an S1.** From the v0.2.93 tag. This is the rule of
`VERDICTS-130.no-new-origin-surface-until-b3` made specific; it also frees the lanes and the build slots that
steps 1 and 2 need (§14.10).

| The S1 | What is done |
| --- | --- |
| The pass never owns it: method resolution, a compile-time value, a contract, `asm`, an internal error; a rule about a signature, a trait or a type (O1, O2, O7, an associated type's bound, `static` in a type, `Send` and `Escapable`) | fixed now, where it is |
| The pass will own it, and a wall that fails closed is a few lines with no new rule | the wall now; the pass lifts it |
| The pass will own it, and a fix is written and READY before v0.2.94 is cut | it lands; no successor is started |
| The pass will own it, and the fix would be a new rule in `origin_of`, `return_check`, the look-ahead, the loop replay, the join table or the capture join | **it waits for the pass**: the issue doc, and a row in `tests/origins/unsound/` with its `expect`, which is B2's gate. It is a known issue in the notes of every release until the pass closes it |

The 23 S1 docs open on develop at `177afb9393` are classed in `LOAN_FACTS_PASS.md` §12: ten are fixed now (eight
the pass never sees, two rules about a signature), two get a wall, six are in flight and land if they are READY
by the cut, five wait. **The five that wait**, by their stems: `a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call`,
`a-closure-called-twice-moves-a-loan-between-its-captures-unseen`,
`a-loan-stored-into-a-borrowed-cell-ends-at-the-cells-own-last-use`,
`a-mut-in-a-tuple-lent-to-a-call-keeps-the-store-from-its-target`, and
`a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have` unless a fix for it is READY by the
cut. An in-flight fix that misses it joins them.

**What the pass closes by construction**, in VERDICTS-130's classes: L, F, I, W, P, A and E cannot be written; R
and S are one rule each; most of O becomes one total walk of types. It does not close X and D, nor a signature
rule. Class C, the emitter's 11 of the 39, is closed by the flip and not by the pass.

**The lanes that probe go on**, against the pass once B2's gate holds. A hole found in the tree checker then
costs a corpus row and no fix.

### 14.7 What is frozen, and how a fix is mirrored

| Zone | Files | From | Rule |
| --- | --- | --- | --- |
| Z1, the form | `src/yir/` | `yir-iface`'s merge | one owner. A lane asks the owner for a change; the owner's PR carries the new goldens |
| Z2, the builder and the printer | `src/evaluator/yir-build/`, `src/codegen/yir/` | their spines' merges | one lane a file; the spines are their authors' |
| Z3, the tree emitter | `src/codegen/exprs/`, `src/codegen/async/state-machine*.yo`, `state-code-gen.yo`, `fsm.yo`, `functions/collection.yo`, `generation.yo`, `types/collection.yo`, `evaluator/shared/suspension-analysis.yo`, `evaluator/async/await-analysis*.yo` | the v0.2.95 tag, until the deletion | **fixes only**: no feature, no refactor, no performance work. A fix has its twin (below) |
| Z4, what the builder reads | the drop elaboration (`_schedule_scope_end_drops` and the lists of `LOAN_FACTS_PASS.md` §4.4), the lowering records and the marks of `src/expr-info.yo` | the `spine`'s merge | a new record, list or head lands with its lowering; `scripts/check-yir-kinds.sh` fails a head in no list |
| Z5, the tree checker | the borrow half of `evaluator/utils.yo`, `lend_through` in `calls/function.yo`, the registrations of `exprs/match.yo`, the E0942 sites of `builtins/gen.yo` | the v0.2.93 tag, until B4 deletes it | the table of §14.6. The routing lands in one PR at an announced hour and the lanes rebase on it |

**The twin of a fix.** From the v0.2.95 tag a PR that touches Z3 or Z4 runs `scripts/yir-gate.sh` in its Tier 1:
the PR's own tests under the knob (the drop comparison in step 1, `YO_EMIT_VIA=auto` from step 2, `yir` from step
3). If they pass, there is nothing to mirror. If they do not, the PR carries the change to the builder or the
printer, or adds a row to `tests/yir/known-failing.tsv` naming the test and its issue doc, and the `mirror` lane
closes the row within two days. G-b needs the file empty. Develop's battery runs the same comparison on every
test, so a twin that Tier 1 missed is a red job there and is fixed forward like any other.

**Handing over.** A lane on the tree checker or the emitter finishes what is in its gate, files what is not as
rows and docs, and takes the IR lane nearest to what it knows: the `match` payload lanes take `match`, the capture
lanes `aggregates`, the lanes on exits and drops `control` and `lowered`, the lanes on `static` and holders
`loans-relate` and `derive`, the lanes on a parameter's calling convention `p-calls`, the authors of the
allocation-free async and of `gen` step 3.

### 14.8 What waits for the campaign, and what goes on beside it

*Amended 2026-12-25.* This section froze the syntax, the types, std and the contract rules at v0.2.94 and the
accepted programs at v0.2.96. The maintainer: "lets not freeze the language. We should never freeze". The language
is frozen at no release (`AGENTS.never-freeze`), and a change to it lands when it is ready, during the campaign too.
What is left here is the order of work.

- **Which programs the borrow rules accept** (E0910, E0911, E0912, E0923, E0942) changes with B4, in v0.2.96. Its
  notes list, under "Breaking changes", the programs it newly rejects (each waiting S1) and the shapes it newly
  accepts (`a2`, `a3`, `a7`, `e1`). P1b-2, P4 to P7, the rest of N2, Origin projection and VERDICTS-132's step 2
  are built on the pass, so they come after B4; the roadmap places them after v0.3.0 because the campaign has the
  lanes, and one may start earlier when a lane is free.
- **The C the compiler prints** changes in v0.2.98, and nothing is promised of it
  ([`STABLE_C_ABI`](STABLE_C_ABI.md) is not in 0.3.x). The notes show the same function under both emitters.

**What waits for v0.2.99, because it would be written in two emitters and one of them is then deleted**: a new
emitted form, a new builtin head, a change to where drops are scheduled that is not an S1 fix, a feature of the
async runtime's step code, and the performance items that touch `expr-info.yo` or codegen. It is a limit on double
work: an item worth the cost is let through, with its twin (§14.7).

**What goes on beside it.**

- **S6c** lands in v0.2.94 as planned, before the campaign's first merge of code that depends on it. It is in the
  evaluator's contract code, outside Z3 and Z5. Its one meeting point is the `lowered` lane, which reads the
  contract lowering S6c leaves (`cond({ P } => (), true => panic)`) and writes a `check`. Every function the
  campaign adds to `src/` has its written `ensures`, like any other.
- **The kernel track** (KS, K3, then K4 onward) goes on with the lanes it has. `src/kernel/` and `src/verifier/`
  are outside every zone, and K4 keeps the verifier's walk of the tree (L9 moves it, after K6). *Amended
  2026-12-24 (VERDICTS-136):* L9 starts now as PROOF_KERNEL's step KY, which reads YIR bodies and writes none, and
  it asks this campaign for six additions to the body record (PROOF_KERNEL §11.4, Y1 to Y6: a stable id on a
  `check`, the clause range and its validator rule, the `old` snapshot's kind, the function and its clause table on
  the body, the loop's clauses, a content hash). They belong to the `lowered` lane and the interface's author, none
  is needed for v0.2.95's cut, and two steps of the kernel track may ride a release of this window (K-D13: the
  report KR and the setting KE). It may not add a lowering record or change one (Z4) without the builder's lane. It does not wait for the campaign, and the
  campaign does not wait for it.
- **v0.3.1 to v0.3.3's theme items** (`yo audit`, `--props`, `--strength`) are tools over the CLI and std. One
  may start when a lane is free and its files are outside the zones; none is owed before v0.3.0.
- **When lanes or build slots are short**, the order is: the serial link the chain is on (§14.2), then the S1s
  that are fixed now, then the kernel track, then everything else.

### 14.9 The seed

- **Every step is ordinary Yo.** `src/yir/`, the builder, the solver and the printer are compiled by the last
  release through its tree emitter. They use no builtin, no std function and no syntax the seed lacks, and they
  add nothing to `std/`. The knobs are environment variables, so no CLI case or std wrapper changes.
- **v0.2.98 is built by v0.2.97's seed.** Its stage 1 is C from the tree emitter of the seed; stage 1 prints
  stage 2 from YIR; the published binary is the first one whose C came from YIR. O5 is exactly this chain, and
  G-b has it green on every release platform before the tag.
- **v0.2.99 is built by v0.2.98**, a binary printed from YIR, compiling a tree that has no tree emitter. Until
  v0.2.99 is tagged a miscompile of the seed has a remedy in the tree: a v0.2.98 patch release with `tree` as the
  default again. After the deletion the remedy is the revert of one commit, which stays mechanical while Z3 is
  frozen.
- **The portable `yo.c`** is printed from YIR from v0.2.98. It must compile under every C compiler the release
  and `native.yml` use; G-b item 2 covers them.
- **B4 and the seed.** The pass decides from v0.2.96. The tree at that tag must be accepted by v0.2.95's checker
  (the seed) and by the pass (stage 1), so a program the pass newly accepts is not written in `src/` or `std/`
  until v0.2.96 is the seed.

### 14.10 The machines

They are the limit today. On 2026-12-23 the Linux box ran at load 57 with 16 heavy slots, a lane's stage 1 came
from the Mac mini, which builds one compiler at a time in 13 to 16 minutes, and the Mac's one big test slot had
55 jobs queued. At a build every quarter of an hour the Mac gives about 90 compilers a day to all lanes together.

- **Most of step 0 and of the solver needs no stage 1.** `src/yir/`, `kinds.yo`, `relate.yo` and the solver
  import no evaluator, so their tests run on the seed on the Linux box. That is why the interface's import rule
  is a rule (§14.4).
- **A family lane's inner loop is one internal test file of its family**, which evaluates programs in-process
  through the evaluator and the builder (4 to 7 minutes, up to 6.5 GB, on the seed). It asks for a stage 1 for the
  gate of the head it hands over, not for a trial.
- **The runs over a whole corpus are not a lane's.** `YO_YIR=all` over `./src`, `./std` and the suite, the drop
  comparison, the suite under `auto` or `yir` (about 30 more minutes a run), the twin compile and the fixpoint
  under `yir` are jobs of develop's battery, about eight more on a battery of about 70, and one train a day that
  the coordinator runs. With 20 concurrent jobs at GitHub the battery's wall time grows by a tenth to a seventh
  (*judgment*).
- **Lanes are capped by build slots, not by work.** Step 1 has 15 lanes. With the lanes of v0.2.94, the kernel
  track and the S1s that are fixed now, that fits 25 lanes and 90 builds a day only because the table of §14.6
  retires most of the 15 lanes on the tree checker.
- **The Mac mini** also has what only it can do: the macOS leg of O4 and O5, and the C for Windows.
- **Memory is a question of feasibility, not of performance.** From step 2 a compile holds the tree, its
  `ExprInfo` and the YIR of every body. CK1 publishes the peak. If `compile src/main.yo` under `yir` does not fit
  16 GB, the body's tree is released when it is lowered (§8.5) before step 3, not after the flip.

### 14.11 The case against doing it now, and where to stop

**The strongest argument against.** The two parts of the compiler that decide memory safety are both replaced in
the six weeks before the release that starts the 0.3 surface, each judged mostly against the part it replaces,
which is then deleted. v0.3.0 ships a checker with three weeks of deciding and an emitter with one week as the
default, where the tree emitter has nine weeks and 215 fixes behind it and its S1 rate was falling (17 a week to
between 4 and 10). The same lanes are finding several S1s a day in the incumbent checker, and the machines are
already full. And v0.3.0 moves by one to two months for a form no user sees.

What answers it: after v0.3.0 the campaign shares the tree with the 0.3.x features, where today it has most of the
lanes; no user outside the
repository exists; every fix made to the tree checker and the tree emitter from now on is paid twice or thrown
away; and the oracles are the strongest the project will ever have for this, because the incumbent still exists.

**Where the project can stop and still ship.**

| After | The tree holds | Ship as |
| --- | --- | --- |
| step 0 | the form, its validator, the trace, the routing; nothing on | v0.3.0 at once, and this plan returns to the first decision's releases |
| step 1 (CK1) | the second opinion on every battery; "dropped once" checked on every body | v0.3.0 at once: v0.3.1's soundness half is already in |
| B4 | the pass is the checker | v0.3.0 as choice B |
| step 2 or step 3 | two emitters, the new one behind a knob | **not a place to rest.** One release at most; then go on, or delete `src/codegen/yir/` and stay at choice B. The lowering, the validator and the pass lose nothing |
| step 4a | YIR is the default, the tree emitter is the fallback | v0.2.98; the default goes back in a patch release if needed |
| step 4b | one emitter | v0.3.0 |

**What would make me stop halfway.**

- **At CK1**, the emitter's own decisions (item 3): more than a few, each needing a record in the drop
  elaboration. Then choice B.
- **At CK1 or later**, the compile under `yir` does not fit 16 GB after the trees are released as bodies are
  lowered.
- **B2 fails for a structural reason** (`LOAN_FACTS_PASS.md` §9: the kill with equalities), or step 0 shows that
  most rejected bodies do not evaluate to their end after a recorded rejection and no second way to see them is
  found. B4 leaves the plan; the flip goes on.
- **Frames.** Twelve days after the printer's spine merged, `yir` does not pass the async, `gen` and `coro`
  tests. The choice returns to the maintainer: wait, or cut v0.3.0 as choice B with the printer's leg removed.
- **After B4**, the probing lanes find holes in the pass at the rate they found them in the tree checker, for a
  week. Then the missing part is in the rules and not in where they run, claim (S) is not made at v0.3.0, and the
  flip is not affected.
- **After 4a**, a miscompile reaches a published seed and no oracle saw it. G-c is open again and the
  missing oracle is added first. A second one stops the deletion until the adviser has read both.

### 14.12 What this changes in the design

1. **L1 and L3 are one step.** The lowering is written complete: a family lane lowers its forms once, with their
   operators, and `opaque` is an allowance inside step 1 that CK1 brings to zero for bodies that do not suspend.
   The loans pass loses nothing: it reads places, `ref`s, calls and drops, which the `spine`, `bind` and `calls`
   lanes write first.
2. **The builder is a directory** (`src/evaluator/yir-build/`), and the head lists are its `kinds.yo`.
   `scripts/check-loan-facts-kinds.sh` of `LOAN_FACTS_PASS.md` §4 is `scripts/check-yir-kinds.sh`.
3. **L6 for C is the frame's layout, not the resume dispatch.** The tree emitter resumes by
   `switch (sm->__yo_fs) { case k: goto __yo_resume_k; }` (`codegen/async/state-machine.yo`), and C can jump to a
   label inside nested blocks. So in phase `emit` a `suspend` stays a statement, numbered by the frames pass, and
   the printer prints its label. The pass turns each local that is live across a `suspend` into a `frame` local.
   The dispatch as regions (§5.4, DIRECT_WASM_BACKEND D7) is a pass W3 needs and C does not; §5.6 and V10 read
   "no `suspend` without its state number". *Judgment:* this removes the riskiest rewrite from the flip's chain
   and leaves L6's size about where §8.4 has it, because the step function, the embedded child frame and the
   runtime's entries are most of it.
   *Amended 2026-12-25 (§16.2, A3):* the layout is written into the body as data, the header, the frame locals in
   field order and each slot's shape. Today a slot is C text over `sizeof` (`_Alignas(T) unsigned char
   slot[__YO_SCOPED_SLOT_SPAN(_Alignof(T)) + sizeof(T)]` and `__YO_IO_OP_SLOT_SIZE` in `exprs/async.yo`), which only
   a C compiler can size; the pass states the slot's size and alignment as a rule over types, and the C printer
   spells its macro from that rule.
4. **The printer shares the tree emitter's leaves** (the C of one operator, of a constant, of the drop glue,
   declarations and types). What the flip deletes is the walk: the order, the temporaries, the drop points and
   the control flow.
5. **Liveness is `src/yir/liveness.yo`**, read by the solver and by the frames pass.
6. **The second opinion and the drop comparison run on every develop battery**, not nightly.
7. **`YO_DROP_TRACE` and the routed rejections are step 0**, before the builder exists.
8. **A body's key is its root node and its instance**, not a function id (§5.1, corrected): the hook evaluates a
   concrete body under a throwaway function value, so an id does not join the lowering with the emitter's trace.
9. **An operand read from a place is copied or moved into a temporary at its own position when a later operand
   of the same statement lowers to a statement** (added 2026-12-23, from the census, §14.15). §4.3 item 4 gave a
   temporary only to what calls, traps, owns or carries an origin, so in `f(x, { x = 1; 2 })` the plain `copy(x)`
   would have been read at the `call`, after the second operand wrote `x`. The tree emitter decides the same
   thing from the C text (`sequence_operand`). The rule here needs no "may it change" analysis: a later operand
   with any statement is enough.
10. **The lowering does not copy a fault of the emitter** (§8.2). An assignment is the right side, then the save
   of the old value, then the store, for every kind of place (`LOAN_FACTS_PASS.md` §4.1, corrected).
11. **A constant prints from the body alone**: `const` names an entry of a per-body table with the node's id, the
   type and the text, so that §6's "a function of the body alone" holds. And a callee is ids, never a value of the
   evaluator.

### 14.13 Not verified

- **Every range of days.** §14.2 gives the measurements; the ranges of links 2 to 4 are not derived from them.
- **That the leaf functions of `codegen/exprs/` can take operand text** without their callers' context
  (`sequence_operand`, the hoisting state). `other-fn-call.yo` is 3,815 lines and was not read. If they cannot,
  `p-ops` writes them again and step 2's size grows towards §8.4's upper figure.
- **That the two emitters can be mixed function by function** (§12's bullet stands): a state machine's frame type
  is named by its callers.
- **How many programs the generator G-D yields**, and how long gate G-b's item 4 takes.
- **The peak of a compile that holds YIR beside the tree.**
- **The count of jobs and the battery's growth** (§14.10) are read from the workflow's job list, not measured, and
  "90 compilers a day" is 24 hours divided by the build time.
- **The classing of the 23 open S1s** is by their titles, severity lines and root-cause sections, not by running
  them; and "the pass closes it" is the rules of `LOAN_FACTS_PASS.md` applied by hand, as its §7 is.
- **The S1s that are on lane branches and not on develop** were not classed.
- **That muting a rejection lets evaluation complete** (`LOAN_FACTS_PASS.md` §9). Step 0's exit measures it.

### 14.14 Choices the maintainer may want to overturn

1. **v0.3.0 moves by one to two months.** §14.1's table has the two other choices.
2. **B4 before v0.3.0**, and with it v0.2.94 and v0.2.95 ship with S1s that wait for the pass (§14.6).
3. **The deletion one release after the default.** (The 20 batteries over 4 days in place of 14 nights were overturned on
   2026-12-30: no gate waits for time to pass.)
4. **The 10% bound on the compile under `yir` is published and does not gate** (§8.5), by the rule that no
   performance gate delays a release.
5. **Nothing else of the emitter or the drop elaboration changes for the length of the campaign** (§14.7, §14.8),
   which holds back the performance items of the roadmap's "Fast check" that touch them.
6. **The dispatch as regions is left to the WebAssembly emitter** (§14.12, item 3).

### 14.15 The census of the emitter's own decisions (added 2026-12-23)

The `ir-decisions` lane read the 14 files of the tree emitter that place drops, order operands and build frames,
at `177afb9393`, and listed every choice with what it reads: 203 rows, which are §15. Two later passes read
five more files to the end. Nearly every row is by reading, and no substitute below was tried in a builder.

| Class | Rows | What it means for the lowering |
| --- | --- | --- |
| recorded | 51 | the builder reads the same record |
| derived | 114 | the builder computes it from the body it walks. 18 need the walk's own set of what it has already placed (one drop a node, one flush a list); 31 are the frames stage's (L6) and not step 1's |
| emitter-only | 38 rows, 25 distinct facts | 23 have a substitute the builder can compute; **2 need a new record of the evaluator** |

**The two records** (lane `ir-records`, step 0):

1. **A scheduled drop that must not run.** The evaluator schedules a drop when it mints a temporary; the emitter
   leaves the drop out when the temporary never got a C declaration, which it knows by parsing its own output.
   The fact is "the consumer took this temporary's value, or the temporary was never made". Either the drop is
   not scheduled, or the temporary's variable says so. Three gates of the emitter read it (the census rows DD3,
   BE5, RE5, WL3). Measured afterwards (§15.2): of 1004 drops left out in five test files 654 belong to a node evaluated
   twice and 327 to a closure literal with no captures. One shape elsewhere is a leak: `_ := <owned value>` in a
   task that suspends.
2. **The concrete type of a specialization's opaque result.** The C type of a returned future comes from the
   callee's emitted return type; the call's own type can name the state machine of a trial that is never
   emitted (row OF11). The record is written once, when the specialization's body has been evaluated.

**The substitutes**, which the builder owes and the drop comparison checks. They are where CK1's risk now sits.

- **An exit's drops are the evaluator's list, less what is not initialized on that path or whose region has
  closed.** The evaluator attaches an exit's drops by source position, and the emitter filters them by which C
  declarations are open. The builder filters by definite assignment over its own statements, which is rule V7's
  dataflow (six rows).
- **A temporary's storage belongs to the region of the construct that made it**, not to the block the evaluator
  lists it on (a `while` step's old value, an inner operand of `&&`).
- **One drop for a variable on the path that made it.** One temporary's drop can reach the emitter through
  several drop nodes, and the emitter suppresses all but the first by name.
- **"The arm's end is reachable"** is the evaluator's `control_flow` record. The emitter reads the arm's C text
  for the word `return`.
- **Operands**: §14.12 item 9. And a capture is the variable it names, by its declaration, never by its label.

**What it does to CK1.** The sentence CK1 turns on, "no row says that the emitter decided from state the
evaluator does not record", was the plan's largest unknown. By reading it fails for two facts, one of them in
the drop elaboration, and both get their record in step 0. So the reason to fall back to choice B at CK1 is now
unlikely, and what remains is ordinary work: the five substitutes, each of which the drop comparison either
confirms on the three corpora or does not. The range of §14.2 does not move. The census also found faults of the
emitter while reading (the save of an assignment's old value, a call run twice as a receiver, a capture read
after a later entry wrote it, a drop decided by the C text of a task's `return`), which is §8.2's point: at each
of these the lowering does what is right and the difference is a filed fault.

## 15. Every decision of the tree emitter, with what it reads (2026-12-23)

The census §14.15 reports, by the `ir-decisions` lane. Every path and line number is of commit `177afb9393`
(#2701). A builder's author looks up here what the C emitter does at a form of his, and from which state.

**203 rows: 51 `recorded`, 114 `derived` (18 of them marked "walk"), 38 `emitter-only`.**

- Of the 38 `emitter-only` rows, 6 are **R** (a new record is needed) and 32 are **S** (the builder can compute the
  fact another way). Every place that takes a choice has its own row, so one fact can have several. Counted by fact:
  R is 2 (DD3, met again in BE5, RE5 and WL3; OF11, met again in UT2) and S is 23 (DD4 = AO5, CO2 = MA5 = FB2 = FB5,
  CL3 = AY5, RE4 = AT2, OF3 = GN6 = UT6, MA4 = CX1).
- 31 `derived` rows are marked L6: the state-machine stage settles them, not step 1.
- "Probed" in a row means that a program was compiled and its C or its output read. Every other row is by reading.
- Read to the end: the 14 files of the brief, and (second pass) `functions/generation.yo`, `exprs/generation.yo`,
  `functions/context.yo`, `functions/collection.yo`. `utils/index.yo` in a third pass
  (its registries, names and layout code hold no decision about order, drops or frames: UT10, UT11).
- An `R` or `S` is a judgement from reading. No builder was written to test one.

### 15.1 How a row is classed

- `recorded`: an evaluator record (an `ExprInfo` field, a `Variable` field, a table of `src/expr-info.yo`) decides it.
- `derived`: the emitter computes it from the tree, the types and the records, and a builder that walks the same body can
  compute the same. A `derived` row marked **(walk)** uses a set the emitter fills as it goes (what it already placed):
  the builder needs the same set for its own walk, but nothing of the C.
- `emitter-only`: it reads the C text, the C names, which C declarations were printed and which C blocks are open, or
  a state that no record holds and that a walk of the tree does not reproduce. Two kinds:
  - **S** (substitute): the decision stands for a fact the builder can compute another way (for example "is this local
    assigned on this path"). No new record is needed, but the substitute has to be checked against the C.
  - **R** (record): the fact is known nowhere outside the emitter; a record is needed before the lowering can copy it.
- "probed" means that a program was compiled with `--emit-c` and its C read; every other row is by reading only.

### 15.2 What the "declared in C" gate leaves out (rows DD3, BE5, RE5, WL3)

Counted on 2026-12-23 by a throwaway patch over five complete test files and the first part of `src/main.yo` (the
patch itself stopped that compile). Distinct scheduled drops left out: `try` 40, `match-nested` 33, `generators` 67,
`coroutines` 88, `async-await` 776, and 167 in the part of `src/main.yo` that ran.

| Why the drop was left out (the 1004 of the five test files) | Count | What the lowering does |
| --- | --- | --- |
| The node was evaluated again. The value is in the newer temporary, which is declared and dropped; the scope still lists the first one's drop | 654 | the record `ir-records` writes: the node a temporary was made for, and which one the node names now |
| A closure literal with no captures, passed inline to a call (all in `async-await`) | 327 | the drop does nothing |
| Left out at one point, emitted at a later one | 15 | at the first point the temporary is not made yet: definite assignment |
| Declared later and then returned (all in `async-await`) | 8 | the caller owns it: definite assignment, and a move |

None of these 1004 is a drop the program needed. The classes were told by name, position and type, and by reading the C
at samples. **`src/main.yo` has a fifth cause, and it is a leak** (S2, found on 2026-12-24 by the comparison under
`YO_CHECK_RECORDS`): `_ := <owned value>` in a task that suspends. The binding has a minted name and a slot of the
frame, so the gate takes it for a temporary never made, and its drop is left out when the discard is in a nested block
or a loop, or when a later exit leaves the body. The lowering has a local for the binding and drops it like any other.

### 15.3 `src/codegen/exprs/drop-dup.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| DD1 | Which values a node drops when its scope or statement ends, and in which order | `generate_deferred_drop_expressions` :634 | `ExprInfo.deferred_drop_expressions` | recorded | |
| DD2 | At which of several flush points a drop on a shared node is emitted: a one-expression block shares its node with its tail, so the call's own flush and the block's flush both see the list, and the first one wins | same, :674 | `FunctionGenerationContext.emitted_deferred_drop_ids` | derived (walk) | |
| DD3 | A scheduled drop of a temporary that never got a C declaration is **not emitted** | same, :696; the twin gates in `has_pending_emittable_drop` :591 | `CodeGenContext.declared_c_var_names`, which `Emitter` fills by **parsing the emitted line** (`_emitter_record_declared_temp`, `src/emitter.yo`), and the shape of the name (`_looks_like_minted_temp`) | emitter-only **R** | "this temporary's value was taken by its consumer, or was never made": the evaluator schedules the drop when it mints the temporary (`attach_temp_variable_to_expr`) and the emitter silently corrects it. The record belongs on the temporary's `Variable` (or the drop is not scheduled): `src/evaluator/utils.yo`, `exprs/begin.yo` (`_schedule_scope_end_drops`). **Measured** (15.2): a node evaluated twice, or a closure literal with no captures. One shape is a leak: `_ := v` in a task that suspends |
| DD4 | A drop is skipped once because a `&&`/`\|\|` already emitted it in its branch | same, :705 | `short_circuit_handled_drop_var_names`: a consume-once set of **names** | emitter-only **S** | same fact as AO5 |
| DD5 | A drop whose target is a capture of the closure is not the body's | same, :688 (`is_deferred_drop_for_closure_capture`, `utils/index.yo` :2580) | `is_fnonce_capture_drop`, `is_fnonce_post_call_release` (recorded, by drop node id), and for every other drop a **name** match against `current_closure_captures` | derived | The match is by spelling: a pattern binding with a capture's name is never dropped (probed, S2, filed; no other binding may shadow). The builder must match by declaration site |
| DD6 | A by-value parameter's drop is emitted only at the function's end, never at an expression's flush, although a one-expression body carries it on the expression's node | `_drop_target_is_parameter` :528, `skip_param_drops`/`only_param_drops` | `Variable.is_parameter`, `is_fnonce_capture_drop`, `is_fnonce_post_call_release` | recorded | |
| DD7 | A flush of a node's drops is held back until its owner releases it (a `match` subject that carries an origin) | same, :648 | `held_drop_carriers` (set by `match.yo`) | derived (walk) | see M rows |
| DD8 | An early-exit-only drop is emitted only if its target is declared and its C block is open at the exit | `generate_early_return_only_deferred_drop_expressions` :833 | `CodeGenContext.declared_scopes`, filled by scanning emitted lines for `<type> <name> = ` and braces (`_emitter_track_scope`, `src/emitter.yo` :173); a frame slot by `sm_slot_of` | emitter-only **S** | "assigned on every path to this exit, and its scope is open": definite assignment over the lowered statements. The evaluator attaches the drop by source position, which is before the assignment for `x := match(…)` whose arm returns |
| DD9 | The same early-exit drop is left out when another channel releases that value at the same exit | same, `_releases_a_released_value` :762 | `Variable.id` of both targets, else the two names | derived | |
| DD10 | What dropping a value of type `T` runs: the glue first, then fields; the tag switch; a NULL test for a nullable-pointer enum; nothing for a cell primitive | `generate_drop_code_for_value` :270 | the type, `get_type_trait_methods_by_name(type_key(T), DROP_GLUE_METHOD_LABEL)` | derived | A printer's matter: YIR says `drop(place)` only. The glue is registered by codegen's own collection (`_synthesize_and_register_dispose`, `functions/collection.yo`), not by the evaluator |
| DD11 | Whether the type of the dropped value is known: an unresolved `SomeT` that is not a future emits **nothing** | same, :277, :487; `resolve_some_type_param_type` :99 recovers a parameter's type from the enclosing signature **by the parameter's label** | `ExprInfo.ty`, `current_function_type` | derived | The builder takes a local's slot type from the signature, never from the atom. A drop at an open type must be an error in a closed body (V-rule) |
| DD12 | A cold `io.async` value drops its captures; a started or erased future is released by count | same, :303, :317 | `future_value_info`: is the type's **C name** in `CodeGenContext.future_values`, filled by codegen's pre-pass `_register_io_async_future_value` | derived | From the type: the future is an `io.async` instance (its `SomeT` resolution) or erased. The registration order must not matter; see AS rows |

### 15.4 `src/codegen/exprs/begin.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| BE1 | A block has a result temporary | `generate_begin` :298 | `ExprInfo.variable_name`, `ty`, `control_flow` | recorded | |
| BE2 | Statements after one that always exits are not emitted | same, :364; `live_block_statements` (`functions/context.yo` :675) | `ExprInfo.control_flow`, or a missing `ExprInfo` | recorded | |
| BE3 | A temporary the statement lent is dropped right after its statement, not at the block's end | `_flush_stmt_lent_temp_drops` :171 | `is_lent_temp_token` (a **token**), the temporary's `Variable.token`, the statement's and the next statement's tokens (a source-span test), the block's own drop list, and the name's shape for "is a temporary" | recorded | Keyed by token and decided by span: a builder that knows which node minted the temporary must still give the same answer. Not flushed for a block's **last** statement, nor when the statement's module is `auto-generated://` |
| BE4 | A scheduled drop whose temporary's C block has already closed is **not emitted** at the block's end | `_emit_one_deferred_drop` :93 | `declared_scopes` | emitter-only **S** | The temporary died in an inner construct (a `while` step's old value). In YIR the storage's owner region says it, if the builder puts the temporary in the region of the construct that made it; the evaluator lists it on the outer block |
| BE5 | A scheduled drop of a temporary never declared is not emitted | same, :75 | `declared_c_var_names` | emitter-only **R** | same fact as DD3 |
| BE6 | The drops of all enclosing scopes ride one list, innermost first, each once | :324, :403 (`concat_pending_drops`, `utils/index.yo` :2511) | the enclosing blocks' lists; node ids | derived (walk) | |
| BE7 | The block's result temporary counts as live for an exit only after the block has closed | :392 (`mark_declared_in_scope`) | order of emission | derived | the assignment to the result temp is the block's last statement |
| BE8 | A generator local moves from a C local to its frame field at the first statement that suspends, and an exit before that drops the C local | `late_frame_entry_before` :250 | `late_frame_entries` (computed in `gen.yo`) | derived | L6; see G rows |

### 15.5 `src/codegen/exprs/return.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| RE1 | The returned value is taken before any drop runs, and what is its temporary | `generate_return` :537 | `ExprInfo.variable_name`; no temporary when the argument is the variable itself (`is_self_named_atom`) or a reference binding (`source_variable.is_ref`) | recorded | |
| RE2 | The order at an exit: the `return`'s own drops, then its early-exit-only drops, then the open scopes' drops, innermost first | :797, :808, :863 | the three lists | recorded | |
| RE3 | A pending drop is skipped when its value was moved before this exit | `_variable_moved_before_cleanup_point` :146 | `Variable.consumed_at_token`, the flow log (`variable_moved_at_cleanup_point`), `arg_move_region_holds`, `is_arm_keep_drop`, compared as **source positions** with the last token of the exit's tree | recorded | The builder that emits `move` statements has the same fact as dataflow; the emitter has four position rules that have each needed a fix (the issue names stand in the comments). O1 will differ here first |
| RE4 | A pending drop is skipped when its target is not declared yet, or its C block is closed, at this exit | `_keep_pending_drop` :314, :351 | `declared_scopes` | emitter-only **S** | definite assignment, as DD8. The comment at :326 says why the recorded env cannot answer: it is the env at the scope's end |
| RE5 | A pending drop of a temporary the C never declared is skipped at an exit | same, :275 | `declared_c_var_names` | emitter-only **R** | same fact as DD3 |
| RE6 | Nothing of a binding is released at an exit inside its own initializer | same, :242 (`drop_target_is_being_initialized`, `functions/context.yo`) | `initializing_patterns`: the patterns being bound now, matched by declaration token | derived | the assignment comes after the initializer's statements |
| RE7 | An assignment's saved old value is not released at an exit inside its right side | same, :251 | `current_assignment_save_temp`, a **name** | derived | See AS-rows of `assignment.yo`: the old value is saved before the right side in C and is still owned by the place until the store |
| RE8 | A pending drop is skipped when the exit's own list has a drop of the same **name**, or when the returned atom is an owning local of the same **name** | same, :254, :257; `returned_own` :768 | the names of the drops; `Variable.is_owning_the_rc_value` | derived | By name, not by `Variable.id`. Only a pattern binding can shadow, and that shape was right when probed. The builder must go by variable |
| RE9 | A drop already emitted on the way here is not emitted again at the exit | `_pending_drops_to_emit` :386 | `emitted_deferred_drop_ids` | derived (walk) | the set is "placed before this point in the walk", which stands for "on this path" only because a lent temporary's flush dominates what follows |
| RE10 | In a state machine the returned value is copied out of its slot before the drops, and the exit completes the future | :737, :820 | `in_async_state_machine`, the future's type | derived | L6 |
| RE11 | The type of the returned value when the node's own type is unresolved | :598 (compares the C type with `"void*"`) | `ExprInfo.ty`, `current_function_type.result`, in a task the **argument's** type | derived | the `result` local has the signature's type |
| RE12 | The tail value of a one-expression body is materialized only when a drop runs after it | `generate_implicit_return_statement` :1005 (`has_pending_emittable_drop`) | the node's list and the two declaration sets | derived | in YIR always `result = …` first; no difference a program sees |
| RE13 | A body whose evaluation threw still gets a definition: `return (void*)0`, or the failure text itself | :886, :896 (tests the prefix `// Failed to transpile`) | the declared type, the C text | derived | the builder's "failed body" skip; such a body must have no caller |

### 15.6 `src/codegen/exprs/and-or.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| AO1 | C's own `&&`/`\|\|` or an `if` chain | `generate_op_and` :453, `generate_op_or` :606, `_expr_may_have_side_effects` :126 | `ExprInfo.variable_name`/`value` over the operand's tree, `lookup_skipped_operand_drops` | derived | **Not only a spelling**: AO4's early drop happens only in the chain form, so the predicate decides when the first operand's temporaries die |
| AO2 | A constant operand is folded, and what follows it is not evaluated; one after a run-time operand stays | :417, :572 | `ExprInfo.value` | recorded | |
| AO3 | A temporary that operand `k` made is dropped inside the branch that evaluates `k`, although the evaluator scheduled the drop on the enclosing block or body node | `_collect_created_var_names_from_expr` :166, `_emit_drops_for_conditional_branch` :306 | the operand's tree: every `variable_name` that has a temporary's shape; matched to the drops by **name** | derived | The evaluator's list alone puts the drop on the wrong path (the operand may be skipped). The builder computes the owner region from the node that mints the temporary |
| AO4 | The first operand's temporaries are dropped right after the whole operator, not at the statement's or block's end | :549, :689 | as AO3 | derived | only in the chain form (AO1) |
| AO5 | One temporary's drop reaches the emitter through two drop nodes with different ids (inner operator, outer operator, scope end); all but the first are suppressed | :240, :245, `note_short_circuit_handled`, `take_short_circuit_handled` (`functions/context.yo` :402, :415) | `short_circuit_emitted_drop_targets` (names, never cleared in a function) and `short_circuit_handled_drop_var_names` (names, removed at the first hit) | emitter-only **S** | One drop per `Variable`, on the path that made it. The names are also marked handled when nothing was emitted (:361), so the next flush is skipped on the strength of the mark |
| AO6 | An inner operand's temporary is not dropped at the outer operator, since its C block has closed | `_emit_node_list_drops` :255 | `declared_scopes` | emitter-only **S** | the region that owns the temporary's storage |
| AO7 | An operator nested in another looks for its operands' drops on the outermost operator's node | `short_circuit_root_node` :388, :478 | the innermost enclosing root, set by the walk | derived (walk) | |
| AO8 | A value the skipped operand would have moved is dropped on the skipping path | `_close_short_circuit_if` :63 | `lookup_skipped_operand_drops` | recorded | these drops are never marked as emitted: one per path |

### 15.7 `src/codegen/exprs/cond.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| CO1 | Which arms are lowered; a true first arm is lowered with no branch; nothing after a true arm | `generate_cond_expression` :368 to :415, :557 | `ExprInfo.value` of each condition | recorded | `case_executed` is not read here; the condition's value is |
| CO2 | Whether an arm ends in an exit, so that its value is not assigned | `_is_cf_code` :153 | the **C text** of the arm: equal to `continue` or `break`, starts with `goto`, or contains the word `return` outside a string literal | emitter-only **S** | `ExprInfo.control_flow` of the arm, or its type is `never` |
| CO3 | An arm's unit value is still a statement | `_emit_unassigned_arm_code` :163 | the arm's type; the text is not a temporary's name | derived | |
| CO4 | A folded `cond` whose recorded temporary is not the one its arm produced declares it | :492 (compares the C text with the recorded name) | `ExprInfo.variable_name`, the C text | derived | the arm's value is assigned to the result local. The comment says the evaluator's block finale mints the node's temporary a second time, so the recorded name can be one that nothing defines |
| CO5 | An arm of a `cond` in a function that returns a reference is the address of its value | `_maybe_address_of` :133 | `fn_result_is_ref(current_function_type)`, both types, `chain_leaf_pointer_code` (`is_chain_ref_binding_leaf`, by token) | derived | It asks about the enclosing **function**, not about this `cond`'s position |
| CO6 | A condition's temporaries die right after its value is read | `_emit_cond_if_head` :338 | the condition node's drop list | recorded | |
| CO7 | A block arm's locals die at the arm's end, and an arm with no block drops the temporaries of its value node | `_emit_begin_arm` :326, `_emit_value_arm` :202 | the value node's list | recorded | |

Note for O1: a block or arm that ends in an exit still prints its scope-end drops after the `return`
(`begin.yo` :384, `cond.yo` :326). They are unreachable. The trace must not count them as a path.

### 15.8 `src/codegen/exprs/assignment.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| AS1 | Whether an assignment has run-time code | `generate_assignment` :139, :159 to :190 | `is_compile_time_only_assignment`, `path_collection`, `Variable.is_compile_time_only`, `is_module_level` | recorded | |
| AS2 | Where the old value is saved. **Classed as it will be after the fix** on `v0293/assign-old-value-order`: after the right side, right before the store, for every place. At `177afb9393` a plain place is saved **before** the right side (:230 to :279), one whose evaluation runs a call after it (`_place_evaluation_runs_a_call` :83, :204), one in a frame slot after it (:228, tested on the **C text**: starts with `sm->` or `(*sm->`) | `generate_assignment` | `ExprInfo.variable_name` is set, the place's type is not unit | derived | Probed: `s = { s = b; c }` freed the first value twice (S1, filed). Before the fix this was an `emitter-only` **S** row, since the frame layout chose the order. `LOAN_FACTS_PASS` §4.1's row `p = e` has the old order |
| AS3 | A place whose evaluation runs a call is evaluated once, after the right side | `_place_evaluation_runs_a_call` :83, :204, :378, :430 | the place's tree, `index_method_value`, "is this method only the inline array index" | derived | |
| AS5 | When the operands of the place are evaluated: a call inside it that has a temporary runs before the right side; what has none is spliced into the store and read after it, and read once more in the save | :192, :378, :430, :454 | the C text of the place | derived | see the probe below |
| AS6 | Where the saved value lives in a state machine | :291 to :341 | `state_machine_variables`, searched by **name** | derived | L6 |
| AS7 | The old value is dropped right after the store, or with its block | :487 | `lookup_immediate_old_value_drop`, else the block's list | recorded | |
| AS8 | A right side that is a reference value stores the address of its place | `_reference_value_rhs` :125 | `converted_runtime_type`; strips `(*…)` from the C text | recorded | the text test only undoes the emitter's own spelling |
| AS9 | A store into an erased future's place starts the future first | :459 | `type_implements_future`, and the place's **C type** ends in `*` | derived | from the types: an `io.async` instance into an erased slot |
| AS10 | A store clears the "moved out" flag of a frame slot | :465 | the C text, `sm_move_flag_of` | derived | L6 |
| AS11 | A unit right side still runs | :472 | the type, and "the text is not a temporary's name" | derived | |

### 15.9 `src/codegen/exprs/init-assignment.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| IA1 | Whether `x := e` binds a value or a reference | `generate_initialization_assignment` :492 to :515 | the binder's form, `call_projection_mode`, `is_chain_ref_binding` (by **token**), the right side's type | recorded | one of `LOAN_FACTS_PASS` §4.2's token tables. `Variable.is_ref` of the bound variable says the same and is keyed by the binding |
| IA2 | A borrow through a counted handle takes a count, held by a hidden local | `_generate_inout_local_binding` :271, :282 | the binder's `source_variable` and `lowered_to`; `lookup_local_borrow_step_pin` | recorded | |
| IA3 | The order of a re-point: the new count, the old one's drop, the pin, then the pointer | `generate_local_borrow_repoint` :401 | fixed; `is_repoint_value_source` | recorded | |
| IA4 | What a destructuring binds, lends and drops, in which order | :517 to :551, `_emit_destructurings` :131 | `runtime_destructurings`; `lookup_destructure_lends` and `lookup_arm_entry_drops`, two tables of `src/pattern.yo`, not of `expr-info.yo` | recorded | add `src/pattern.yo` to the tables that `LOWERED_IR` §2.1 counts |
| IA5 | An initializer that reads a reference field binds the reference | `_reference_read_init_code` :475 | `is_reference_read_init` (by node id) | recorded | |
| IA6 | A right side whose callee returns nothing binds nothing, although both recorded types say otherwise | :677 (`static_dispatch_callee_return_type(…) == "void"`), `resolve_some_type_to_concrete` :574, :713 | the callee's C prototype | derived | the evaluator leaves the call's `ExprInfo.ty` at an unresolved `T`; the builder must instantiate the callee's result type itself, as `LOAN_FACTS_PASS` §4.6 does |
| IA7 | A binding writes its frame slot, or declares a C local | `_sm_binding_slot` :105, `_sm_local_slot` :218 | `state_machine_variables`, `Variable.id`, the alias owner (`sm_storage_id`) | derived | L6 |
| IA8 | A binding that shares its owner's slot stores nothing | :598 (compares two C texts) | the C text | derived | `is_owning_the_same_rc_value_as`: two names, one storage. YIR needs one local for both |

### 15.10 `src/codegen/exprs/other-fn-call.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| OF1 | A call, a constructor or an enum value is a statement with its own C local, or stays inside its parent's expression | `generate_other_function_call` :2142 and every exit in it; `bind_owning_result_temp` :289 | `ExprInfo.variable_name`; for an extern function also "does the result need a drop" (:3243) | recorded | An inline call runs where its text is spliced. A projection call never gets a local on three of its four paths, and a Dyn dispatch splices the receiver twice: **probed, the call runs twice** (S1, filed). In YIR it is one `call` and a place under its temporary |
| OF2 | An earlier operand is copied into a C temporary when a later one may change it | `sequence_operand` :626, `_operand_code_is_settled` :768, `_operand_local_root` :914, `_operand_may_write` :1041, `_operand_mentions` :999 | the **C text** of the operand (a literal, a minted name, `->` or `(*` inside), names, the trees of the later operands | emitter-only **S** | Every operand is read at its own position; no copy decision exists in YIR. What must be right is the emitter's claim that an operand it did not copy cannot change |
| OF3 | An operand lent by address is a place, or a value that is first stored in a temporary | `_apply_ref_amp` :1356, `_is_addressable_c_expr` :131, `_is_bare_literal` :439 | whether the **C text** parses as an lvalue | emitter-only **S** | place or value, from the node: a wrong answer lends a copy and loses the write (the comment at :167 names one). The temporary's own drop is the evaluator's |
| OF4 | An argument reuses a C local of the same name that is open in an enclosing block, instead of its own rendered code | `_materialize_arg` :557 | `declared_scopes`, `shadow_binding_c_name` | emitter-only **S** | the operand is the place of its `Variable` (by id). The comment lists two fixed miscompiles of this rule |
| OF5 | A call whose temporary was already declared in this function is **not emitted again** | :3244, :3382, :3704 | `declared_temp_vars`: a set of names, one per function, never popped | emitter-only **S** | a node is lowered once; a body emitted twice (an unrolled loop, a fused site) has to get its own locals |
| OF6 | Which function a method call names | :2495 to :2526 | `lookup_method_callee_value`; when it is empty, the **first** entry of the type's registry with that name | recorded | the fallback is a guess (the comment says it is wrong for overloaded and generic methods). The builder must treat a missing record as an error, and the count of such calls has to be measured |
| OF7 | A call's run-time operands and their order | :2195, :2234, :3108 | `runtime_arg_exprs_in_order` | recorded | **The record has holes**: empty for a constructor and for a closure-field call inside a specialized body, and longer than the field list when a field is compile-time only. The emitter rebuilds it from the labels (`_ctor_args_from_labeled` :1648, :3114). The builder needs the same repair, or the evaluator fills the record (`calls/type.yo`, `calls/function.yo`) |
| OF8 | How a parameter is passed: by value, as `T*`, or as a fat pair | `fn_abi_param_is_ptr`, `fn_param_is_ptr_borrow` (`src/types/utils.yo` :6151, :6125) at every operand loop | the callee's function **type** alone: the slot's mode, `Dyn` or unsized pointee, a `Box` of one, a cell inside, "may the result point into a parameter", "may a parameter store a reference", the `static` origin | derived | A printer's matter: YIR's operand is a `ref` in every case. The callee's **definition** and the call must read the same type (specialized or not) |
| OF9 | An operand that is itself a reference value goes through as it is, a place has its address taken | `reference_operand_is_value` :1574, `_reference_value_at_own_slot` :1178, `reference_slot_operand` :1603, `literal_element_operand` :1618, `_call_lends_its_reference` :1211 | `converted_runtime_type`, `ExprInfo.ty`, `is_reference_self_place`, `is_reference_read` (by node), `is_chain_ref_binding_leaf` (by **token**), the variable's `is_ref` | recorded | several predicates decide one thing. YIR's place-type rule V3 checks the result |
| OF10 | A shared lend of a compile-time constant is the address of one static object | `_lent_constant_address` :1328 | `ExprInfo.value`, "the root variable is compile-time only" | derived | a value that allocates keeps a temporary, although the checker typed the lend `static` |
| OF11 | The C type of the temporary that holds a returned future, and whether the callee returned a value that must be started | `_future_call_result_code` :2110, :3349 to :3381; `awaited_future_c_type_override`, `_async_override_return_type`, `emitted_return_type_string` (`functions/declarations.yo` :580, :479, :665) | the callee's **emitted** return type: the C struct name of the first `io.async` block found in its body, or codegen's name registry | emitter-only **R** | The call's own `ExprInfo.ty` can name the state machine of a definition-time trial that is never emitted (the comment at :3333). The record: the concrete type of a specialization's opaque result, written once when its body has been evaluated (`calls/comptime-fn.yo`, `calls/function.yo`), and the call's type taken from it |
| OF12 | A closure call goes to the closure's own function, with its capture struct as the context | :2670, :3443 | `impl_closure_call_map`: capture struct id to function, filled before any body is emitted (`register_impl_closure_call_mappings`, `closures.yo` :536) and again at each literal | derived | from `is_closure_fn` and `get_closure_capture_info` (`src/function-value.yo`), which the evaluator writes. The literal's second registration adds `call_type`, which :2751 reads before it falls back to the function's type: the order of emission can change which one is read |
| OF13 | A Dyn dispatch, a blanket method on a Dyn, or a call of a function-typed field | :2241 to :2284 | the receiver's type, "has the vtable a slot of this name" | derived | |
| OF14 | The temporaries a call node carries are dropped right after the call | `generate_call_deferred_drops` and :2158, :3220 | the node's list | recorded | not on the inline exits (projection, no temporary): there the next flush point takes them (DD2) |
| OF15 | A call to a function that will not be emitted becomes a comment | :3295 (`should_skip_function_codegen`) | the callee's registered type | derived | in YIR an error, never a silent hole |
| OF16 | A call's result is `void` although both of its types say otherwise | :3318, :3669 | the callee's emitted return type, or the **spelling** `void*` | derived | instantiate the callee's result, as IA6 |
| OF17 | Inside a state machine an operand is held in the frame when a later one suspends, and a lent temporary is read from its slot | :642, :668, `lent_operand` :1261, `_sm_lent_temp_slot` :353, `_store_temp_var_to_state_machine_if_needed` :311 | `sm_operand_holds`, `state_machine_variables` searched by **name**, the C text | derived | L6: a temporary live across a `suspend` |
| OF18 | A cell's payload is evaluated before its allocator; a unit operand still runs | :2855, :2018, :2828, :2985 | types | derived | statement order |

### 15.11 `src/codegen/exprs/closures.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| CL1 | A node builds a closure value: a literal, or a capture record made again | `is_closure_construction` | `ExprInfo.closure_function_value`, the node's value, its capture type | recorded | |
| CL2 | What each field of the capture record holds, for a capture list | `generate_closure_construction` | `capture_field_inits` | recorded | |
| CL3 | Where an implicit capture is read from: a C local of the function, a slot of the frame, or the enclosing closure's own context | same, :387 to :395 | the capture's **label** (a name), `state_machine_variables`, `current_closure_captures`, then `declared_scopes` or `declared_c_var_names` for "is there a C local of this name" | emitter-only **S** | the source `Variable` of the capture by declaration site: in YIR a capture is an operand that names a local of the enclosing body, or a field of its context parameter |
| CL4 | The order in which the entries of a capture list are evaluated | same | nothing: the entries' code goes into one literal without `sequence_operand` | derived | statement order. Probed: a plain entry is read after a later entry's call wrote it; S1, filed |
| CL5 | A capture that moves its source empties the frame slot, or sets its move flag | :190 | `Variable.consumed_at_token`, `variable_undone_moves` against the literal's token | recorded | L6; one of the token-keyed facts |
| CL6 | The name of the record's temporary | same | `ExprInfo.variable_name`, else a minted name | recorded | |
| CL7 | Calling convention: a closure's function takes `void* closure_context` first; a concrete closure is called directly (OF12), a `Dyn(Fn)` through its vtable; no captures gives an empty record | same, `register_impl_closure_call_mappings` :536 | types | derived | |
| CL8 | A borrow capture stores an address, or a fat pair for an unsized referent | `borrow_capture_stores_pair` | the captured type | derived | |

### 15.12 `src/codegen/exprs/match.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| MA1 | Which arms are emitted | `_case_executed` | `ExprInfo.case_executed` | recorded | |
| MA2 | Which lowering a match takes: primitive switch or `if` chain (floats), NULL test, tag switch, or the ordered test chain; and the switch through one `Rc` cell | :2705 to :2780, `_lookthrough_switch_cell` :2312 | `is_primitive_match`, `lookup_match_arms` (`Arm.classic`), `lookup_match_mode`, the enum's layout | recorded | the pattern tree is a record; the choice of C shape is the printer's or the builder's own |
| MA3 | A binding holds a copy of the part, a pointer to it, or the reference that the part holds | `_binds_by_ref`, :1999, :2189, `_emit_pattern_binding_decl` :70 | `lookup_match_mode`, the pattern atom (`mut(name)`), the part's type, "below a cell" | recorded | computed from the mode record and the pattern tree |
| MA4 | A binding is declared through a second temporary | `_emit_pattern_binding_decl` :88, `_emit_place_binding_decl` | the C text of the initializer contains the binding's name | emitter-only **S** | exists for C scoping only (`T x = x.data…`); YIR locals are ids and never clash |
| MA5 | The arm's value is stored to the result, or the arm's code is only a statement | `_is_control_flow_code` :301, used at :1210, :1258 and in the arm emitters | the arm's **C text** (`return`, `break`, `goto`, …) | emitter-only **S** | same fact as CO2: "the arm's end is reachable", `ExprInfo.control_flow` plus the builder's current block |
| MA6 | An arm whose tail leaves has already released its drops | `_tail_exit_released_drops` :370 | the tail's head, `current_loop_label`, `current_continue_label` | derived (walk) | the exit's edge owns the drops |
| MA7 | The arm's value is put in a temporary before the arm's drops run | :455, :504 | the arm's drop lists and the value's code | derived | YIR assigns the result, then drops |
| MA8 | The subject is copied into its own temporary, or stays a place | :2632 | `lookup_match_mode`, `ExprInfo.variable_name` of the subject, is it an atom, **and the C text equals the temporary's name** (the subject's emitter already made it) | emitter-only **S** | the text test asks "did the callee's lowering bind the result to this temporary already": the builder's own operand (a local, not text) says it. A `mut`/`&` match of a place is never copied |
| MA9 | The subject's temporaries die right after the subject, or after the whole construct | :2592, :2673, :2520 | `type_carries_origin` of the subject's type, MA8's answer, `held_drop_carriers` | derived (walk) | the region the builder gives these temporaries: the subject's, or the match's |
| MA10 | The parts that a consuming match leaves unbound are dropped at the arm's entry | :2436 | `lookup_arm_entry_drops` | recorded | after the guard, before the body |
| MA11 | A guard's temporaries die on both paths, before the test's jump | :2422 | the guard node's list | recorded | |
| MA12 | The last arm of an exhaustive match has no tests; an or-pattern's last alternative neither. In YIR a match that owns a scrutinee with something to drop tests the variants of the last of its arms, and a `diverge` stands past them, so that the body says which variant is left (rule V8) | :2407, :2152 | arm position, guard, exhaustiveness (the evaluator accepted the match) | derived | |
| MA13 | A place `trap` follows a match whose arms all leave | :2535 | `ExprInfo.control_flow` | recorded | `unreachable` in YIR |
| MA14 | The result temporary counts as declared (and in scope after the construct) for later drops | :2574, :2543 | writes `declared_c_var_names` and `declared_scopes` by hand | emitter-only **S** | the writer's side of DD3, DD8 and BE4: the result is a local of the enclosing region, assigned on the arms that reach the end |
| MA15 | A match binding's name means the arm's C local, the frame slot, or an outer variable | `_bind_pattern_name`, `_shadow_add`/`_shadow_remove`, `shadow_binding_decl_name`, `_place_add` | sets keyed by **name**, filled at the arm's entry and emptied at its end | derived (walk) | by declaration site. The capture case is a bug (S2, probed) |
| MA16 | In a frame, which slot a binding has | `_inline_binding_sm_field` :861; the older lookup by env then by name :1108 to :1197 | declaration site and name in `state_machine_variables` | derived | L6. The older branch is reached only if `sm_inline_lowering` is `.None` while a state machine is emitted; see SM rows |
| MA17 | A consuming match of a frame slot reads it once into a C local; a borrowing match of a temporary reads its slot | :2698 (text `/*yo_mv:`), :2689 | the **C text** carries a marker comment | emitter-only **S** | L6: "this read moves the slot", which is `match_mode == CONSUME` and the subject is a frame place |
| MA18 | `match(&C, …)` of a constant binds into the constant's static object | :2601, `_lent_constant_address` | the constant's value and type | derived | |

### 15.13 `src/codegen/exprs/async.yo` (read to its end)

"L6" marks what only the state-machine stage of the plan needs.

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| AY1 | A no-`await` body runs as a plain call; any other becomes a state machine | `io_async_await_analysis` :2758 | `get_closure_await_analysis` by the closure's id, `register_io_async_closure_fid` | recorded | |
| AY2 | The type of a future's result when its trait output is unresolved | :3105 to :3170, :3951 to :4038 | the closure function's return type, the body's `ExprInfo.ty`, then `g_async_block_result_types`, a table codegen writes and reads back at the await | derived | instantiate the closure's result, as IA6. The table must not be needed: whether it is filled depends on the order of emission |
| AY3 | Which operands get a frame slot because a later operand suspends | `collect_operand_holds` :231, `_collect_operand_holds_list` | the tree, the lowerings, `runtime_arg_exprs_in_order`, `expr_contains_await` | derived | L6: live across a `suspend`. It skips an `io.async` call whole, its capture list included: S1, probed, filed |
| AY4 | Which temporaries lent by address get a frame slot | `_collect_lent_holds` :329, `_lent_operand_may_be_temporary` :301 | the callee's type, `fn_abi_param_is_ptr`, the operand's place shape | derived | L6 |
| AY5 | Where a capture without a list entry is read from | `_build_async_capture_struct_literal` :1915 to :1936, and the no-`await` path :4341 to :4377 | the label (a name); `_generate_sm_atom`; `declared_scopes`, `declared_c_var_names`, `current_closure_captures`. The two paths ask in a **different order** | emitter-only **S** | same fact as CL3 |
| AY6 | The order in which the entries of its capture list are evaluated | same | nothing | derived | as CL4: S1, probed, filed |
| AY7 | A moved capture empties the enclosing slot or sets its flag, right after the line that has the read | `_sm_capture_moved_out` :1806 | `type_requires_explicit_copy`, the C text starts with `sm->` | derived | L6: a `move` out of a frame place |
| AY8 | The value of a no-`await` future is the closure's own temporary | :4390 (the C text starts with `__capture_`) | the **C text** | emitter-only **S** | the closure literal's lowering returns a local; "the closure has captures" (`get_closure_capture_info`) says the same |
| AY9 | A future keeps its own copy of a `&T` parameter that it captures whole | `_lent_param_capture_fields` :1288 | `capture_struct_borrows` (`root_is_value_param`, an empty path), the field's type | recorded | |
| AY10 | Which locals a finished, aborted or dropped frame still owns, and in which order they drop | `frame_local_drop_lines` :1367 | the analysis's variables (declaration order, read backwards), the slots of AY12, `state_machine_binding_ids`, a set that the **step's emission** fills (MA16) | derived (walk) | L6. "A pattern binding that borrows": `lookup_match_mode` of its match. The dispose is emitted after the step only because of this set |
| AY11 | A slot that was moved out, or never filled, is not dropped | `_unless_moved_out` :1162, the flags of :536, :724 | `sm_move_flag_of`; "is a named local", from the **shape of the name** (`is_any_temp_variable_name`) | derived | L6: a drop flag in YIR. Whether a binding is a temporary needs a bit on `Variable` instead of the name's shape |
| AY12 | Which locals live in the frame, a field each | `frame_cross_boundary` :3356, `frame_variables` :3451 | SM1; the closure parameters' declaration sites; the owner of a shared value | derived | L6 |
| AY13 | A capture is read through the capture struct, and a body binding of the same name is not one | `kind_frame_captures` :2927 | `is_capture_field_binding`, by declaration site | recorded | |
| AY14 | An `await` of a small wrapper runs the wrapper in the caller | `fused_await_site` :1994 | `await_fusion_candidate` (the evaluator's verdict), and then "was the wrapper's state machine **already emitted**" (:2044), the depth of the chain (4), the argument count, the `Io` type | emitter-only **S** | an optimization over YIR, not a decision of the lowering: a pass that inlines a callee's `coroutine` body needs none of these. As it stands, whether a site is fused depends on emission order |
| AY15 | A fused site's drops: the wrapper's own lists, with the caller's sets put away; the capture's fields at the site's end | `emit_fused_await` :2534, `_enter_wrapper_scope` :2513, `_emit_fused_site_end_releases` :2333 | the lists; the walk's sets | derived (walk) | follows from inlining YIR |
| AY16 | The temporary minted for a future that is started in place, or fused, holds nothing, so its drop is not emitted | :2555, `sm_lowering_note_moved_into_slot`; `src/codegen/async/state-machine.yo` :1790 | a set of C names (`moved_into_slot`) that the walk fills at each await | derived (walk) | `await` consumes its operand: a `move` in YIR |
| AY17 | The order in which struct definitions are printed; the frame's embedded children | :978, :631 | C type names | derived | the printer's |

Not a decision, noted for the builder: a field type of a capture struct has to come from the instantiated type.
`_capture_struct_fields` (:1188) exists for that, but :2349, :2426, :3521 and :4187 still read the registry
(`get_struct_fields`), which holds the first instantiation's types. The shape I ran (one generic `io.async` at two
types, dropped cold, awaited and spawned) was right.

### 15.14 `src/codegen/exprs/await.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| AW1 | An `await` outside a task blocks; inside one it suspends | `generate_await` :84 | `sm_inline_lowering` | derived | the kind of the body |
| AW2 | Order of evaluation: the future, then the `Io` receiver, which is generated once for `run_until` and once for the injection | :105, :210, :213; the same in `io.spawn` (`src/codegen/exprs/generation.yo` :612, :672, :676) | nothing | derived | statement order. Probed: the receiver runs twice and after its argument; S1, filed |
| AW3 | The result's type when the future's output is unresolved | :118 to :169 | `ExprInfo.ty` of the await, then the resolutions inside the types | derived | as AY2 |
| AW4 | Where the awaited cell lives: this C frame, or a block | :185 | `future_value_info`, by the type's C name | derived | same fact as DD12 |
| AW5 | A result with drop glue is moved out and the future is marked as taken; one without is copied | :227, :349 | the type | derived | YIR: `await` moves the result |
| AW6 | A joined handle is consumed, and its reference goes at the await | :373 | the handle's type, `is_scoped_join_handle_await_call` | recorded | |
| AW7 | The result is also stored into its frame slot | :381 | `sm_slot_of` | derived | L6 |

### 15.15 `src/codegen/exprs/gen.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| GE1 | The fields of a generator's frame | `_layout_gen_frame` :223 | `get_gen_yield_analysis`, SM1, the captures, `collect_operand_holds`; sorted by alignment | derived | L6 |
| GE2 | A coroutine's parameter: a frame field, or a C local when it does not cross a `yield`; by value or through its pointer | :245 to :277 | the parameter's local by declaration site; `fn_abi_param_is_ptr` | derived | L6 |
| GE3 | The snapshots of a resume's argument are never frame fields | :264 | the variable's **name** starts with `CORO_ARG_SNAPSHOT_PREFIX` | derived | L6; a bit on the variable is better than a prefix |
| GE4 | The order of the captures at `gen(…)`/`coro(…)` | `generate_gen_expr` :648 | nothing | derived | as CL4; probed for `coro` |
| GE5 | A `yield` stores the item, or lends the place by address | `generate_yield` :687 | the written argument's shape (`&x`, `&mut x`), the item's type | recorded | `LOWERED_IR`: `yield` takes an operand or a borrow |
| GE6 | What a resume's argument becomes: a place, an owned temporary, or dropped on the spot | :739 to :757 | `yield_reference_mode`, `is_discarded_yield`, `yield_entry_block`, by node id | recorded | |
| GE7 | The drop of an unfinished generator: its live locals, newest first, then the captures it did not move | :1019 to :1032 | as AY10 | derived (walk) | L6 |
| GE8 | Which step is not `always_inline` | `_recursive_gen_steps` :568 | the calls that the emitted steps made (`g_gen_step_callees`, `gen_step_calls`) | derived (walk) | the printer's: a cycle in the call graph of the YIR functions |

### 15.16 `src/codegen/async/state-machine.yo` (read to its end)

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| SM1 | Which locals cross a suspension | `compute_cross_boundary_variables` :913, `_lv_walk` :656 | the tree by **source position**, the lowerings, the records of patterns, pins and destructurings; every local when a node of another module is met; every local of a name when a read has no env | derived | L6: liveness over the YIR's blocks, which is exact where this is conservative. The frame will get **smaller**, so `--max-frame-size` and the frame-size goldens change |
| SM2 | A local whose address is taken lives to its scope's end | `_lv_mark_scope` :322, `_lv_mark_call_lends` :411, `_lv_mark_capture_list_borrows` :339 | `&x`, a capture list, the callee's pointer parameters | derived | L6: `borrow` statements |
| SM3 | A local with drop glue lives to its scope's end | `_lv_end` :291 | `type_contains_rc_cell_or_move_only` | derived | L6: its `drop` is a use |
| SM4 | A generator's local enters the frame late | :1103 to :1129, `_lv_address_free` :606 | types that may hold an address, moves by position | derived | L6; an optimization |
| SM5 | Two locals share a field | `compute_overlapping_slots` :1187 | SM1's ranges, **the C type's text**, temporaries only for owning types | derived | L6; the type itself is the key |
| SM6 | An `await`'s result is a C local, or a frame field when a later await comes before its use | :1018 to :1043, `inline_await_result_fields` :1638, `g_local_await_results` | positions; keyed by `module:row:col` of the call | derived | L6: liveness of the result local. Several awaits in one template literal keep their values (probed) |
| SM7 | A child future runs in the parent's frame, or in a block of its own | `_embeddable_child` :1892 | `frame_infos` by the future's **C type name**; every frame is registered before any body | derived | L6: the operand's type is an `io.async` instance |
| SM8 | The operand of an `await` read out of a field takes a reference of its own | `emit_future_store_into_slot`, `_await_future_expr_is_borrowed_place` (`src/codegen/async/state-code-gen.yo` :100, :126) | the shape of the operand's tree | derived | L6: `copy`/`move` of the operand. An `await` consumes its future, so a read out of a field is a `move` of a field |
| SM9 | An await's owned result is bound to the evaluator's temporary and stored in its slot | `_bind_await_result_to_temp` :2086 | `ExprInfo.variable_name`, the type, a comparison of two C texts | derived | done only so that the temporary is "declared" and DD3 does not skip its drop |
| SM10 | The end of a body completes the task unless its last statement is a `return` | :2314 | the tail's head | derived | the current block is reachable |
| SM11 | What an abort does in each state | `generate_async_block_cancel_pending_function_inline` :2396 | the list of suspensions the step's emission made | derived (walk) | L6: the `suspend` edges |
| SM12 | An await that is generated twice is an internal error | :1736 | the walk's set | derived (walk) | S1 bugs of this lane are of this kind: a value rendered twice as text. YIR cannot express it |

### 15.17 The other readers of the drop lists, and the shared files

`grep -rl deferred_drop_expressions src/codegen` names 16 files. The tables above have 9 of them. `atom.yo`,
`while-loop.yo` were read to their ends; of `functions/generation.yo` lines 150 to 470 and of `exprs/generation.yo` lines
600 to 760, 840 to 900 and 1025 to 1360 were read; `functions/context.yo` was read around its sets;
`functions/collection.yo`, `types/collection.yo` and `utils/index.yo` only at the lines that read the lists (they walk the drop
nodes to collect functions and types, and decide nothing).

| # | The decision | Where | What it reads | Class | The record, or the substitute |
| --- | --- | --- | --- | --- | --- |
| AT1 | Which locals a `break` or `continue` drops | `_emit_loop_body_drops_before_exit` (`src/codegen/exprs/atom.yo` :330) | the pending list above `loop_body_drops_baseline_count` (a **count** set at the loop's head) | derived (walk) | the edge out of the scopes up to the loop |
| AT2 | One of them is skipped when it is not declared, or its C block is closed | same, :417 | `declared_scopes` | emitter-only **S** | same fact as RE4 |
| AT3 | One of them is skipped when it was moved before the exit, or is declared after it | same, :394 to :415 | `consumed_at_token`, `variable_moved_at_cleanup_point`, `initialized_at_token`, as **character offsets** compared with the exit's token | recorded | same fact as RE3: the exit has the rule a second time, in other words |
| AT4 | One of them runs only while its frame slot's flag is clear | same, :458 | the slot's C text, `sm_move_flag_of` | derived | L6: a drop flag |
| AT5 | `continue` in a three-part `while` jumps to the step; `break` inside a `match` is a `goto` | :732 to :770 | `current_continue_label`, `inside_match` | derived | block targets |
| AT6 | At a bare `return` in a task, a pending drop's statement is printed only if its **C text** contains `sm->` | :801, :838 | the C text of the drop | emitter-only **S** | "the drop's target is live at this exit", the scope lists' own fact, which `return()` uses (`return.yo` has no such test). Today's choice is a bug, not a decision to copy: an `Option` local without a frame slot is not dropped at `return;` and is at `return()` (probed). A drop that writes its statement while it renders passes the test unseen (probed) |
| AT7 | A read that moves a value out of a frame slot empties the slot after the line that has the read | `_sm_consuming_read` :1127 | `consumed_at_token` and the undone moves, **equal by token** to the read; the text starts with `sm->`; a marker comment in the C | derived | L6: `move` of a frame place. One of the token-keyed facts |
| AT8 | What a name means: a pattern binding, a frame slot, a capture, an outer owner's slot, a C local, or a constant | `_generate_sm_atom` :72, `_generate_atom_read` :728 | sets by name first, then ids, then declaration site, then name alone | derived (walk) | the binding's `Variable` |
| AT9 | A name is read through its pointer, or is the value | `_var_read_code` :558, `param_storage_is_fat_reference` :629 | `Variable.is_ref`, the slot's type, the **prototype** for a parameter | derived | same fact as OF8: the C storage of a parameter comes from `fn_abi_param_is_ptr` |
| AT10 | A reference whose C storage is a value is lent by the address of that value | `_reference_self_place_code` :676 (reads the parentheses of the C text at :704) | the binding's kind, the C text | derived | from AT9's facts |
| WL1 | A `while` condition's temporaries die on both edges, before the branch | `_emit_while_cond_break` (`src/codegen/exprs/while-loop.yo` :248) | the condition node's list, `has_pending_emittable_drop` | recorded | as CO6 |
| WL2 | A step's temporaries die after the step, a loop body's locals at each iteration's end | :338 to :360, `generate_loop_body` :82 | the nodes' lists | recorded | |
| WL3 | A loop body skips the drop of a temporary that was never declared, or that a short circuit handled | :174, :189 | `declared_c_var_names`, the handled names | emitter-only **R** | same facts as DD3 (**R**) and AO5 (S): the third copy of the gate |
| WL4 | A `while` over constants is a sequence of bodies | :268 | `comptime_unrolled_bodies` | recorded | |
| FB1 | A body's result is taken before its scope-end drops | `generate_function_body` (`src/codegen/functions/generation.yo` :180), :323 | "has the body drops" | derived | as RE12 |
| FB2 | A tail that is already a `return` statement is not returned again | :316 | the **C text** starts with `return ` | emitter-only **S** | same fact as CO2 |
| FB3 | A one-expression body flushes its non-parameter drops before the body is rendered, on the strength that a temporary not declared yet is skipped | :436 | DD3's gate | emitter-only **S** | nothing dies before the body runs: the early flush does nothing but rely on the gate. In YIR the drops come after the expression |
| FB4 | The C local `__yo_scope_ret`'s type is the override of the signature | :340 | `override_return_type_str` | derived | the `result` local's type |
| GN1 | A constant that allocates is put in the evaluator's temporary, so that its drop is emitted | `_materialize_owned_rc_comptime_value` (`src/codegen/exprs/generation.yo` :858) | the value, `Variable.is_owning_the_rc_value` | recorded | |
| GN2 | A read of an argument's temporary after a suspension is its slot's | `_sm_arg_temp_read` :1331 | `is_arg_temp_across_suspension`, the text equals the name, `declared_scopes` | emitter-only **S** | L6: the frame decides where a local is; nothing asks whether the C local is open |
| GN3 | A spawned handle is bound to the evaluator's temporary | `_generate_io_spawn` :612 | `ExprInfo.variable_name` | recorded | |
| GN4 | A call to a `never` function is followed by a placeholder value | :1296 | the callee's type | derived | `unreachable` |
| FB5 | A value-returning function whose tail has no C ends in a trap | :371, :390 (`src/codegen/functions/generation.yo`) | the tail's **C text** is empty; for a statement before the tail, `ExprInfo.control_flow` | emitter-only **S** | same fact as CO2 (the end is not reachable) |
| FB6 | A tail that could not be emitted is printed as a comment with no `return` | :304 | the **C text** starts with `// Failed to transpile` | emitter-only **S** | the builder counts the node as unlowered and skips the body |
| FB7 | A statement whose value is only its own temporary prints nothing | :227, :280 | the C text is the temporary's name (`is_temp_variable_name`) | derived | a statement has no text in YIR |
| FB8 | The statements after one that always exits are not emitted | :255 | `ExprInfo.control_flow`, or the statement is a `return` | recorded | same fact as BE2 |
| GN5 | A rewritten call is emitted as its lowering | `generate_func_call` (`src/codegen/exprs/generation.yo` :1045) | `expr_info_lowered_to`, else `lookup_lowering`; `ast_rewritten_view` for every node | recorded | |
| GN6 | An indexed receiver that is a value is first stored in a C temporary | `_generate_index_trait_call` :729, the text at :750 | the callee's shape, `expr_info_index_trait_ptr_type`, `call_projection_mode`; and whether the **C text** is already the callee's temporary | emitter-only **S** | place or value from the node, as OF3; the text test is MA8's |
| GN7 | A compile-time value is printed as a constant, unless a run-time hole is in it | :1167 | the value, `runtime_arg_exprs_in_order`; and whether the rendered **C text** contains `/* skip generating value */` | emitter-only **S** | "the value is complete": a walk of the `EvalValue` for an unknown part |
| GN8 | An `io.async` becomes a state machine, or runs in one piece | :1097 | `io_async_await_analysis`, `io_async_closure_body` | recorded | same fact as AY1 |
| GN9 | The result of a `cond`, `match` or block in a task is stored in its slot too | `_store_result_temp_in_task` :899 | `ExprInfo.variable_name`, `state_machine_variables` | derived | L6: one local, one place |
| GN10 | A scoped child's block is a field of the caller's frame | `_generate_io_spawn` :662 | `is_io_spawn_scoped_call` | derived | L6 |
| GN11 | A primitive operator is a C operator, any other a call | :1246 | the operands' types and the resolved method | derived | `prim` or a call, by the callee |
| CX1 | A pattern binding gets a fresh C name when the name is open in an enclosing C block | `shadow_binding_decl_name` (`src/codegen/functions/context.yo` :505) | `declared_scopes` | emitter-only **S** | same fact as MA4: exists for C scoping, YIR locals are ids |
| CN1 | Which function bodies are emitted | `_find_function_calls_in_node` (`src/codegen/functions/collection.yo` :668) | a walk from the exports: callee values, `lookup_method_callee_value`, `lowered_to`, the drop lists, and **by method name** every method a receiver's type has | derived | the instances the calls of the lowered bodies name. The by-name step only adds functions |
| CN2 | A generic original is not emitted, its specializations are | `_is_generic_unspecialized_func` :389, :929 | the registered function type, `fn_has_specializations`, `expr_contains_unknown_value` | derived | the instance on the call |
| CN3 | What drop glue does: the user's `drop` first, then each owning field in declaration order; for an enum, the fields of its variant | `_synthesize_and_register_dispose` :1299, `_enum_dispose` :1418 | the type; the `Drop` impl found **by method name and trait id** | derived | same fact as DD10. The glue is written as Yo source text and evaluated |
| CN4 | Which `upcast` pairs get a vtable slot | :689 | the types of the `upcast` operand and result | derived | |
| UT1 | A call of a function that only forwards its parameters to an inline builtin is the builtin itself | `is_function_value_with_only_builtin_yo_inline_function_call` (`src/codegen/utils/index.yo` :1405) | the callee's body, by parameter **names** in order | derived | an inlining over YIR; the lowering keeps the call |
| UT2 | The function's returned future is the **first** `io.async` in its body | `find_returned_async_block` :2603 | the body's tree in argument order | emitter-only **R** | same fact as OF11, and wrong: a function that builds two futures and returns the second emits C that does not compile (probed). The hidden type of the returned value is what the record holds |
| UT3 | A future is a value to be started, or a cell already | `future_value_info` :2170, `future_start_code_of_c_type` | is the type's **C name** in `future_values` | derived | same fact as DD12: the type is an `io.async` instance's |
| UT4 | The C name of a variable: its own, the C symbol, or the module's global | `_codegen_name_of_variables` :2344 | the variables of that **name** in the recorded scope, the last one; any parameter among them wins | derived | the `Variable` by id |
| UT5 | An array or slice index is checked, unless it is proved or in range by reading it | `_checked_index_expr` :2713 | `guard_site_is_proved`; else the index's and the length's **C text** are decimal literals | emitter-only **S** | the index's known value: a constant operand and a constant length |
| UT6 | A place of an unsized type is folded back to its fat pointer | `unsized_place_fat_code` :2819, `thin_place_pointer_code` :2859 | the **C text** has the form `(*F)` or `((*p))` | emitter-only **S** | place or pointer from the operand, as OF3 |
| UT7 | A pointer is thin or fat; an enum is a bare pointer; a type variable is its resolution, else the type registered under its id | `pointer_c_type_string` :1770, `get_type_string` :1808 | the type; for an open type variable the C type **registry** | derived | the printer's business. An open type variable must not reach YIR (V-rule on types) |
| UT8 | A borrow capture stores the fat pair, or the address of the place | `borrow_capture_stores_pair` :2840 | the place's and the field's types | derived | |
| UT9 | Nested lists of pending drops hold each drop once | `concat_pending_drops` :2511 | node ids | derived (walk) | same fact as BE6 |
| UT10 | Which case of a nullable-pointer enum an arm's pattern selects, and the variable that holds the payload | `nullable_arm_selects_payload` :1505, `nullable_arm_payload_binder` :1527, `can_optimize_as_simple_enum` :1542 | the enum's type and the pattern's variant name | derived | the arm's test and its projection, in YIR as for any enum; the NULL form is the printer's |
| UT11 | The C name of a function, a type, a constant's static, a dispose id and a dyn instance; a type first met during emission is declared then, or the compiler stops | the registries of `CodeGenContext` :300, `register_function` :739, `_lookup_named_c_type` :1595 | order of first registration, and a suffix when two names meet | derived | A printer's matter: no order or drop depends on it. YIR names a function and a type by id |

## 16. Amended 2026-12-25: a second printer reads the form

The maintainer decided on 2026-12-25 that an LLVM backend becomes the default before v0.3.0 and that the C backend
stays ([`LLVM_BACKEND`](LLVM_BACKEND.md),
[`VERDICTS-137`](../verdicts/VERDICTS-137-llvm-is-the-default-backend-and-c-stays.md)). The printer of that backend
reads YIR. This section is what that means for the campaign: on what terms it runs beside it, what the form gains,
and what the C printer's lanes keep as data. Read on `origin/develop` `c2eb64adf8` against `src/yir/body.yo` and
`src/evaluator/yir-build/`. Nothing was built.

### 16.1 The terms

§8.2's sentence stands for what it was written against: a new emitted form, a head or a drop point, which the tree
emitter and the lowering would both have to learn. A reader of finished bodies adds no twin to any fix, and §14.8
admitted KY on 2026-12-24 for that reason. The LLVM printer has the same status:

1. It reads bodies in phase `emit` and writes none.
2. It lives in `src/codegen/llvm/` and `src/codegen/layout/`, outside Z1 to Z4. It asks the interface's author for a
   change to `src/yir/` and a lane for a change to its file. Three PRs of its own touch shared files, each announced:
   the type shape in `types/generation.yo` (gated on byte-identical C), the header's helpers made external in
   `chunk-assembly.yo` for an LLVM build only, and the third entry of the switch.
3. It is in no gate of the campaign: not CK1, G-a, G-b or G-c. A red LLVM leg holds none of v0.2.95 to v0.2.99.
4. For lanes and build slots §14.8's order reads: the serial link the chain is on, the S1s that are fixed now, the
   kernel track, the LLVM lanes, then everything else. From the merge of L6 the LLVM lanes go before the kernel
   track, because v0.3.0 then waits for them, except KR and KE: those two stay ahead of the LLVM lanes.
5. Its core (`src/codegen/llvm/{writer,text,places,ops,calls,control}.yo`) keeps the import rule of `src/yir/`: std,
   `src/types/`, `src/yir/` and the layout module, nothing of the evaluator and no `CodeGenContext`. So its tests
   build bodies with the constructors and run on the seed with no stage 1.

### 16.2 What the form gains (asked of the interface's author, Z1)

Each is a place where a body says "the C compiler will know", by a C name or by silence.

| Id | Addition | Why a reader that is not C cannot go on without it | When |
| --- | --- | --- | --- |
| **A1** | **An extern is named as one, in the body.** `FnRef` gains the callee's linkage: a Yo body; a C symbol (`extern("c")`: the symbol); a header's name (`c_include`: the spelling and the header; it may be a macro, an inline function or a renamed symbol); a symbol of the runtime (`extern("Yo")`). A C object (`errno`, `stdout`, `EAGAIN`, `SIZE_MAX`) gets a local kind of its own, or a row in a table of the body, with the spelling and the header | Today a C object is an ordinary `Global` local told apart by looking its *name* up in the evaluator's registry (`_is_extern_object` in `yir-build/places.yo`; the emitter asks the same), and the header is in no type (`FuncMeta` has `is_extern` and `extern_name` only). In C the name is enough. In IR a macro is no symbol, so the printer must know that this is a C thing and reach it through C | before `p-places` and `p-calls` fix their lookups; with Y1 to Y6 at the latest |
| **A2** | **`asm` carries its operands.** The statement has the template, `ins`, `outs` and `noreturn`. It gains each operand's direction, register or class and modifier, the clobbers and the options | They are read from the node today (`_lower_asm`: "whose node is the `asm` itself"). A reader with the body alone cannot print it, and §8.5 wants the tree freed once a body is lowered | before L7 |
| **A3** | **A frame is data.** The frames pass writes into the body the header the frame starts with, the frame locals in field order, and each slot's shape: what it holds, its size and its alignment as a rule over types, not as C text | Today the frame's fields are handed to the C type printer (`register_gen_frame_fields`) and its slots are C macros over `sizeof` (`_Alignas(T) unsigned char slot[__YO_SCOPED_SLOT_SPAN(_Alignof(T)) + sizeof(T)]`, `__YO_IO_OP_SLOT_SIZE`, in `exprs/async.yo`). Two printers would lay one frame out twice, and the runtime reads its header | in L6's design, before its first PR |
| **A4** | **The written meaning of every `prim` and `cast`** where the comment says or implies "as C does". `FloatToInt` saturates and NaN gives 0 (`docs/en-US/SYNTAX.md`; the comment says "convert a value"). `Shr` on a signed type is arithmetic. `Div` and `Rem` at `MIN / -1`, and `Shl` and `Shr` at a count of the width or more: the operand never reaches the operator, because its `check` stands before it or was erased as proved, and a reader may assume so only by a decision of its own. `PtrAdd`, `PtrSub` and `PtrDiff`: whether leaving the object is undefined or wraps. `Lt` to `Ge` on pointers compare addresses. One rule under them: **no operator has a meaning the target's C compiler chooses, except `Foreign` and `SizeOf` and `AlignOf` of an extern type**, which are marked as the ones the C boundary answers | The C printer inherits these from C and `-fwrapv`. An IR printer writes each one, and KY's operator table (PROOF_KERNEL N6) needs the same sentences | comments in `body.yo`, any day; no code |

Checked, and sufficient as they are: provenance (a token with module, row and column on every statement, a
declaration token on every local and the region that owns its storage, which is enough for debug locations, variables
and scopes); `SizeOf`, `AlignOf` and `TypeId` as symbolic constants; regions and `graph.yo` (LLVM takes any graph, so
it needs no dispatch as regions, and §14.12 item 3 stands); `check` as a statement; places as indexed steps; statement
order as evaluation order.

### 16.3 What the printer lanes keep as data (asked of Z2: a rule, not a refactor)

The class of fault this plan exists to end is two readers that each decide. The C printer is about to decide four
things in C text that a second printer needs as data. Deciding each once, in a function that returns data, costs
little now and a census later.

| Id | Rule | Lane and file |
| --- | --- | --- |
| **R1** | **The C prototype of a function is data.** One function takes the instantiated signature and the callee kind and returns the parameters that exist, in order, each with its C type and what it carries: a value, the address of the caller's copy, the address of the result's slot, the capture record, the caller's location, the allocator. The prologue and every call site spell C from that list and decide nothing themselves. The LLVM printer lowers the same prototype by the C ABI of the triple; it invents no convention | `p-calls`: `codegen/yir/calls.yo`, or a file beside it with no C text |
| **R2** | **A step maps to a field through the type's field list**, the one `types/generation.yo` prints the declaration from (`_c_struct_fields`, the enum's tag and payload, the fat pointer, the `Dyn` pair, the cell's header), never through a name built where the place is printed. The LLVM lanes lift those lists into one `type_shape(ty)` that both type printers read | `p-places`: `codegen/yir/places.yo` |
| **R3** | **A runtime entry is a row**: its C name, its signature, and whether it is a macro over a type name. `RuntimeFn` and the names of `is_builtin_yo_inline_function` are the table's keys | `p-ops`: `codegen/yir/ops.yo` |
| **R4** | **The switch picks from a list of printers.** For a function it tries, in order, the LLVM printer, the C printer from YIR, and the tree emitter while it exists; the first that can print the body does, and each one that could not is counted with its reason. Two knobs choose the list. `YO_EMIT_VIA=tree\|auto\|yir` is as §14.4 has it and chooses among the C printers: `tree` is the tree emitter alone, `yir` the printer from YIR alone, `auto` the printer from YIR and then the tree emitter. `YO_BACKEND=c\|auto\|llvm` says whether the LLVM printer stands in front: `c` (the default until LLVM_BACKEND's flip) leaves it out, `auto` puts it first, and `llvm` is the LLVM printer alone, where a body it cannot print is an error. After L7 the list is the LLVM printer and the C printer | `p-spine`: `codegen/yir/switch.yo` |
| **R5** | *Added 2026-12-25.* **The drop glue of a type is one C function**, `void <name>(T* place)`, printed on its first use and called by every printer, so what ends a value is written once. Its name is made in one place (`_drop_glue` in `codegen/yir/context.yo`) from the type and not from its C type, since two types may share one (`Box(T)` and `Option(Box(T))`). It is asked for a whole value only: the lowering drops what a move left part by part. Whether a type has glue is `has_drop_glue` (`src/yir/place-type.yo`), which prints nothing | `p-spine` made the name and the function; `p-values` makes the tree emitter call it and owns it from then |

**Why the two printers can share one switch.** LLVM_BACKEND's rule LB-D3: an IR-printed function has the symbol, the
signature after the C ABI and the layouts of the C that this plan's printer writes for the same body. So a program
may mix them function by function, as it may mix the tree emitter and the printer (§8.2), and inside the layout of
the chunked emission. What that mixing does not cover is in LLVM_BACKEND §3.1: the header's `static` helpers, a
runtime entry that is a macro, the names of a `c_include`, the wasm targets, and what the sanitizers see.

### 16.4 What it changes in this plan's dates

Nothing in v0.2.95 to v0.2.99. v0.3.0 is cut after v0.2.100, the release that makes LLVM the default on Linux and
macOS, and its range moves from "2027-01-22 to 2027-02-20" to "2027-02-01 to 2027-03-11" (LLVM_BACKEND §8). §14.1's
sentence "v0.3.0 is cut after the tree emitter is deleted" stands with that release between them.

