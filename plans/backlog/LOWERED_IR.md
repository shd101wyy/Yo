# One lowered form (YIR): what every reader after the evaluator reads

**Status: DECIDED 2026-12-23, not built, and SCHEDULED BEFORE v0.3.0 by the amendment of the same day (§14).
The first decision is the design audit's that the maintainer asked for on issue #2681 ("adding IR to Yo"), adopted
with the PR that added this file, under the standing instruction to take the adviser's recommendation on a design
matter. The maintainer then asked for the whole form before v0.3.x, and §14 is that plan: the lowering, the loans
pass as the checker (B1 to B4), the C emitter printing YIR and the tree emitter deleted, in v0.2.95 to v0.2.99,
with v0.3.0 cut after them.** Registry rows: `LOWERED_IR.L-D1` to `L-D8` (§13); L-D5 is superseded by L-D6.

> **Amended 2026-12-23, second decision (§14).** Where §14 and an earlier section differ, §14 holds. It replaces
> the releases of §8.1, the gate of §8.3, the sentence of §8.2 that the printer waits for the lowering's gate, and
> the 10% bound of §8.5, and it marks each of those places. The form (§5), the dump (§6), the validator (§7), the
> oracles (§8.2), the sizes (§8.4) and the case against (§9) stand.

Touches: LOAN_FACTS_PASS.B0, VERDICTS-130.no-new-origin-surface-until-b3

The first row's rule stands. What changes is where its tables live and what its size limit means (§4, §10). The
second row's rule stands too, and §14.6 says how an open S1 is handled under it until the pass decides.

The form is internal. It adds no syntax, no type and no diagnostic code a user meets, so the 0.3 freeze does not
bind it. Read on `origin/develop` `f61a86e46a`; every count below is from that tree and §13 has the commands.
Nothing was built or run. *Judgment* marks an assessment, and every size and every lane-week in this file is one.

## 1. The decisions

| # | Question | Decision |
| --- | --- | --- |
| L-D1 | Does Yo get an IR? | **Yes, one.** YIR is the evaluated body made explicit: typed, with every place, move, copy, borrow, drop, storage end, run-time check and jump spelled. It is built once per evaluated body, and the borrow facts, the C emitter, a later WebAssembly emitter, the analyses and the proved core read it. No reader lowers the tree again |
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
   directory imports `src/yir/` and `src/types/` and nothing of the evaluator; `scripts/check-origin-sinks.sh`
   gains that line in place of the one LOAN_FACTS_PASS §2 planned.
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
           aggregate(kind, type, operands)   kind: struct | variant(v) | tuple | array | array-fill | captures
           call(callee, operands)            callee: direct(fn) | indirect(operand) | dyn(member, operand) |
                                             closure(Fn|FnMut|FnOnce, operand) | runtime(f)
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
           suspend(kind, state?, value?, place?)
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
comes back, so that an emitter and the loans pass read one statement and no pair; a table gives, for a local
and a position of its type, the named origin or the bound that position has, so that no reader redoes the
elision of a signature or resolves an origin by its name; `assign` may have no destination; `asm` is a statement; `array-fill` is an aggregate
of N elements from one operand.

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
- **`opaque` is L1's allowance.** The loans pass needs which places a computation reads and in what order, not
  which operator it is. So L1 may leave the operator in the tree (`node`) and list the operands. A `complete` body
  has none (rule V11), and no emitter reads an incomplete body.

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
  `clone-expansion`, `step-pin`, `guard-rebind`, `frame` (L6).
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
| V1 | Every id is in range. Regions are nested or disjoint, each child inside its parent, and the `body` region covers every statement. A loop row names a `loop` region, one row a region; a clause is the signature's or a named loop's, its index is its place among its owner's clauses, and a `decreases`, a `refinement` and a `lemma` do not run; a `refinement` is the function's and is about a parameter local, a `lemma` is the function's, and no other kind is about a local | L1 |
| V2 | Every `branch` and `jump` target is one of the three kinds of §5.4. Every path ends in `return` or `diverge` | L1 |
| V3 | Each step of a path fits the type it is applied to: `field(i)` exists, `payload` names a variant of an enum, `deref-ref(&mut)` goes through a `&mut`, `deref-own` through that handle, `index` over an array or slice with an integer local. B1's place-type check is this rule, compared with the node's `ExprInfo.ty` while the tree exists | L1 |
| V4 | Each statement is typed: the rvalue's type is the place's (origins aside: they are the pass's subject; a refinement is what it refines, also behind a reference); `ref(m, p)` is a reference of mode `m` to `p`'s type; an aggregate has one operand per field, each of its type; a call's operands have the instantiated parameter types and its result the result type, and a closure call's slot as the definition writes it (`def_sig`) has the parameters of the instantiated one; a `branch` operand is a `bool` or a discriminant; a `check` operand is a `bool`, and the clause it names is one of its kind that runs; a `drop` place has drop glue | L1 |
| V5 | Every statement has a token, and a synthesized one its reason | L1 |
| V6 | A local is accessed only between its first assignment (a parameter: the entry) and its `storage_dead`. On every path that leaves the region owning it there is exactly one `storage_dead`, unless the path ends in `diverge`. A parameter, the result, the capture record and a global are initialized on entry (the result: assigned before `return`) and have no `storage_dead` (as built, 2026-12-23) | L1 |
| V7 | A place is read, moved, lent or dropped only where it is initialized on every path. After a `move` it is not used until it is assigned whole. `copy` only at a `Copy` type, and never where the statement's form takes the operand whatever its type: the receiver of `closure(FnOnce, …)` (decision 37), the value `runtime(future-start)` starts, the future `suspend(await)` polls. While the tree exists, each `move` or `copy` equals the evaluator's decision (`consumed_at_token`): B1's check | L1 |
| V8 | **Dropped once.** For every local whose type has drop glue, and every part of it moved out separately: on every path from its initialization to a `return`, it is moved out or dropped exactly once. The capture record of a body that does not own it (`captures` without `owned`) is not the body's to end and is not asked for. A closure has the drop glue of its captures and none of its own | L2, reported; L3, enforced |
| V9 | A two-phase `ref` names a `call` that takes its temporary as an operand, and only operand evaluation lies between them, or the end of the temporary's storage on a path that leaves before the call | L1 |
| V10 | `suspend` only in an `async`, `gen` or `coro` body. After the frames pass (phase `emit`): each has its state number, the numbers are distinct, and every local that is live across one is a `frame` local | L1; L6 |
| V11 | The flags are true: `complete` has no `opaque`, `closed` no type variable, and phase `emit` is closed, complete and without a rejection | L1 |
| V12 | In a complete body every `call` names an instance that exists or an `extern`, and every indirect call has its exact function type (DIRECT_WASM_BACKEND D9) | L3 |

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
  is enforced, because its first findings will be the builder's faults.*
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
with no other emitter feature beside it (DIRECT_WASM_BACKEND §4 says the same of W2), and a PR that fixes the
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
   lands before the freeze.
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
| v0.2.94 | unchanged (S6c, UA-B, O2-d with O2-e, static in holders, the 0.3 feature freeze). Beside it, **step 0**, all off by default: `src/yir/`, the routed rejections, `YO_DROP_TRACE`, the head census, `relate`. Its notes list, as known issues, the S1s that wait for the pass (§14.6) | as planned |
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
| `aggregates` | constructors, tuples, arrays; closure, `io.async`, `gen` and `coro` literals as capture records; `dyn`, the casts | `yir-build/aggregates.yo` |
| `builtins` | the `BF_*` builtins as `prim`, `cast`, calls of the runtime, `asm`, the parallelism entries | `yir-build/builtins.yo` |
| `lowered` | the recorded lowerings (`LOAN_FACTS_PASS.md` §4.2): `try`, the clone expansion, the rewritten assignments, a run-time clause as `check`, the step pin | `yir-build/lowered.yo` |
| `roots` | module-level initializers, statics, test bodies and the harness's `main` | `yir-build/roots.yo` |
| `suspend` | `await` and `yield` as `suspend` statements. No frame. (An assignment has one order everywhere since `LOAN_FACTS_PASS.md` §4.1 was corrected, so a state machine has no save order of its own) | `yir-build/suspend.yo` |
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
| `p-spine` (one author; the third interface) | a function from its body: the prologue (from `functions/declarations.yo`, shared), locals, statements, regions as nested blocks, `#line`; the switch `YO_EMIT_VIA=tree\|auto\|yir` per function and its count of fallbacks by reason | `src/codegen/yir/printer.yo`, `switch.yo`; the switch lines in `functions/generation.yo` |
| `p-places` | a place as a C lvalue: fat references, slices, owning handles, indices | `codegen/yir/places.yo` |
| `p-calls` | the calling conventions: a parameter passed by pointer, `Fn`, `FnMut` and `FnOnce`, `dyn` tables, indirect calls, `extern` | `codegen/yir/calls.yo` |
| `p-ops` | `prim`, `cast` and the builtins. The functions of `codegen/exprs/` that spell one operator's C are changed to take operand text, and both emitters call them; they move to `codegen/yir/` at the deletion | `codegen/yir/ops.yo`; those leaf functions |
| `p-values` | aggregates, constants (through `exprs/comptime-value.yo`, shared), `check`, `drop` through the drop glue of `functions/` | `codegen/yir/values.yo` |
| `p-reach` | reachable functions and types from YIR, beside the two collectors | `codegen/yir/collect.yo` |
| `b4` (three lanes at most) | the pass's verdicts become the errors, with the notes the CLI goldens have; then the deletion in `evaluator/utils.yo`, `calls/function.yo`, `exprs/match.yo`, `builtins/gen.yo` | the tree checker's functions, by a list the `ledger` lane writes |

Exit: under `auto` the only fallback reason left in `./src`, `./std` and the tests is "the body suspends"; O2 on
the language suite and std, with a sanitizer leg; O3 (§14.5); O4 under `auto` on Linux and macOS.

**Step 3, frames.** Three lanes: the frame layout as a pass from YIR to YIR over the solver's liveness
(`src/yir/frames.yo`, `liveness.yo`); the printer of a step function, its resume dispatch and an embedded child
frame (`codegen/yir/suspend.yo`); `gen` and `coro` (`codegen/yir/gen.yo`). §14.12 says what L6 no longer has to
do for C. Exit: `yir` with no fallback on the language suite, std, the `tests/internal` files in CI, the CLI
cases and the example projects; O5; O4 under `yir` on every native leg; the sanitizer and thread batteries.

**Step 4, the flip.** 4a: one PR makes `yir` the default (gate G-b). 4b: one PR deletes what §8.1's L7 row lists
and moves the shared leaf functions (gate G-c). Each is one commit, so each can be reverted as one.

### 14.5 The gates that replace G

"Needed" is the maintainer's decision of 2026-12-23. "Faithful" was to be read from 14 nights. Nights stood for
two things: enough different inputs, and time for a rare failure to show. Develop takes 15 to 40 merges a day, and
every battery can compile the compiler twice and compare about 126 MB of C, so different inputs arrive by the
battery, not by the night. The time for a rare failure is kept, and most of it is spent with the fallback still in
the tree.

| Gate | Before | What must hold |
| --- | --- | --- |
| **G-a** | the printer's CI leg (`auto`) turns on | CK1's items 1 to 3 on one develop commit. A state, with no waiting period |
| **G-b** | the default flips (v0.2.98) | (1) `YO_EMIT_VIA=yir`, no fallback, on the language suite, `yo test ./std`, every `tests/internal` file, the CLI cases and the example projects: the same verdict per test as the tree emitter, or the difference is a filed fault of the tree emitter (O2, §8.2). (2) O4 and O5 under `yir` on Linux x86-64, macOS, Windows and Linux arm64, and the wasm tests. (3) The address, undefined-behaviour and thread sanitizer batteries under `yir`. (4) O3 with what exists: every accepted program of `tests/origins/unsound` (461 today) and of the two corpora, and one full run of the generator G-D (`scripts/origins-gen.py`), compiled under both emitters with the address sanitizer, with the same output and exit code. (5) `tests/yir/known-failing.tsv` is empty. (6) All of it green on **20 consecutive develop batteries that span at least 4 days**; a fix on the YIR side that changes the C of a function already printed, for correctness, starts the count again. (7) `compile src/main.yo` under `yir` fits the smallest machine that builds the compiler (the 16 GB Mac mini, a GitHub runner); its time and peak are published |
| **G-c** | the tree emitter is deleted (v0.2.99) | v0.2.98 is published and is the seed; develop has built with it for at least 3 days and 15 batteries; nobody had to set `YO_EMIT_VIA=tree` to get work done (the `mirror` lane logs each use, and one use for a miscompile starts the 3 days again); the example projects are pinned on it |

The loans pass has the same shape of gate (§14.6): a state for B2, a count of batteries for B4.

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
`DISAGREEMENTS.tsv`, and `code` and `site` empty; G-A to G-D green; held on 20 consecutive develop batteries over
at least 4 days; VERDICTS-130's cost rule (above 10% of `check ./src` the pass stays a CI job). If B2 fails for a
structural reason, the pass stays a second opinion and the flip goes on without B4.

**Until B4: what happens to an S1.** From the v0.2.93 tag. This is the rule of
`VERDICTS-130.no-new-origin-surface-until-b3` made specific; it also frees the lanes and the build slots that
steps 1 and 2 need (§14.10).

| The S1 | What is done |
| --- | --- |
| The pass never owns it: method resolution, a compile-time value, a contract, `asm`, an internal error; a rule about a signature, a trait or a type (O1, O2, O7, an associated type's bound, `static` in a type, `Send` and `Escapable`) | fixed now, where it is |
| The pass will own it, and a wall that fails closed is a few lines with no new rule | the wall now; the pass lifts it |
| The pass will own it, and a fix is written and READY before the v0.2.94 freeze | it lands; no successor is started |
| The pass will own it, and the fix would be a new rule in `origin_of`, `return_check`, the look-ahead, the loop replay, the join table or the capture join | **it waits for the pass**: the issue doc, and a row in `tests/origins/unsound/` with its `expect`, which is B2's gate. It is a known issue in the notes of every release until the pass closes it |

The 23 S1 docs open on develop at `177afb9393` are classed in `LOAN_FACTS_PASS.md` §12: ten are fixed now (eight
the pass never sees, two rules about a signature), two get a wall, six are in flight and land if they are READY
by the freeze, five wait. **The five that wait**, by their stems: `a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call`,
`a-closure-called-twice-moves-a-loan-between-its-captures-unseen`,
`a-loan-stored-into-a-borrowed-cell-ends-at-the-cells-own-last-use`,
`a-mut-in-a-tuple-lent-to-a-call-keeps-the-store-from-its-target`, and
`a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have` unless a fix for it is READY by the
freeze. An in-flight fix that misses the freeze joins them.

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

### 14.8 What freezes when, and what goes on beside the campaign

Three things freeze, at three releases. The 0.3 surface is the first two together.

| What | Freezes at | After that it changes only by |
| --- | --- | --- |
| Syntax, types, the std API, the diagnostics of every rule but the five borrow codes, the contract rules (S6c is the last item) | v0.2.94, as planned | the fix of an S1, as the roadmap's rule for 0.3.x has it |
| Which programs the borrow rules accept (E0910, E0911, E0912, E0923, E0942) | v0.2.96, with B4 | the fix of a hole. B4 itself is the last planned change: its notes list, under "Breaking changes", the programs it newly rejects (each waiting S1) and the shapes it newly accepts (`a2`, `a3`, `a7`, `e1`) |
| The C the compiler prints | v0.2.98 | nothing is promised of it ([`STABLE_C_ABI`](STABLE_C_ABI.md) is not in 0.3.x); v0.2.98's notes show the same function under both emitters |

So v0.2.95 to v0.2.99 add no feature. What origins accept does not widen with B4 beyond those four shapes:
P1b-2, P4 to P7, the rest of N2, Origin projection and VERDICTS-132's step 2 stay where the roadmap has them,
after v0.3.0, on the pass.

**Not started between the v0.2.94 freeze and v0.2.99**: a new emitted form, a new builtin head, a change to where
drops are scheduled that is not an S1 fix, a feature of the async runtime's step code, and the performance items
that touch `expr-info.yo` or codegen. The freeze already says most of this, which is one reason the window fits
here better than inside 0.3.x.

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

What answers it: after v0.3.0 the campaign shares the tree with the 0.3.x features, where today a feature freeze
is in place; B4 changes the accepted programs, which is cheapest before the surface release; no user outside the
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
- **After 4a**, a miscompile reaches a published seed and no oracle saw it. The count of G-c starts again and the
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
3. **20 batteries over 4 days in place of 14 nights**, twice, and the deletion one release after the default.
4. **The 10% bound on the compile under `yir` is published and does not gate** (§8.5), by the rule that no
   performance gate delays a release.
5. **Nothing else of the emitter or the drop elaboration changes for the length of the campaign** (§14.7, §14.8),
   which holds back the performance items of the roadmap's "Fast check" that touch them.
6. **The dispatch as regions is left to the WebAssembly emitter** (§14.12, item 3).

### 14.15 The census of the emitter's own decisions (added 2026-12-23)

The `ir-decisions` lane read the 14 files of the tree emitter that place drops, order operands and build frames,
at `177afb9393`, and listed every choice with what it reads: 176 rows. Its table becomes §15 by its own PR. Five
files were read only around their drop lists (`functions/generation.yo`, `exprs/generation.yo`,
`functions/context.yo`, `functions/collection.yo`, `utils/index.yo`), so rows can be missing there. Nearly every
row is by reading, and no substitute below was tried in a builder.

| Class | Rows | What it means for the lowering |
| --- | --- | --- |
| recorded | 48 | the builder reads the same record |
| derived | 98 | the builder computes it from the body it walks. 17 need the walk's own set of what it has already placed (one drop a node, one flush a list); 29 are the frames stage's (L6) and not step 1's |
| emitter-only | 30 rows, 22 distinct facts | 20 have a substitute the builder can compute; **2 need a new record of the evaluator** |

**The two records** (lane `ir-records`, step 0):

1. **A scheduled drop that must not run.** The evaluator schedules a drop when it mints a temporary; the emitter
   leaves the drop out when the temporary never got a C declaration, which it knows by parsing its own output.
   The fact is "the consumer took this temporary's value, or the temporary was never made". Either the drop is
   not scheduled, or the temporary's variable says so. Three gates of the emitter read it (the census rows DD3,
   BE5, RE5, WL3).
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
