# One lowered form (LIR): what every reader after the evaluator reads

**Status: DECIDED 2026-12-23, not built. Backlog. The decision is the design audit's that the maintainer asked
for on issue #2681 ("adding IR to Yo"), adopted with the PR that adds this file, under the standing instruction to
take the adviser's recommendation on a design matter; §9.4 lists what the maintainer may want to overturn. L1 is
step B1 of [`LOAN_FACTS_PASS`](LOAN_FACTS_PASS.md) (v0.3.1), L3 is beside v0.3.2 and L4 beside v0.3.3. The C
emitter moves onto the form only through the gate of §8.3, and the stages after it are a theme of
[`ROADMAP`](../ROADMAP.md) with no release.** Registry rows: `LOWERED_IR.L-D1` to `L-D5` (§13).

Touches: LOAN_FACTS_PASS.B0

That row's rule stands. What changes is where its tables live and what its size limit means (§4, §10).

The form is internal. It adds no syntax, no type and no diagnostic code a user meets, so the 0.3 freeze does not
bind it. Read on `origin/develop` `f61a86e46a`; every count below is from that tree and §13 has the commands.
Nothing was built or run. *Judgment* marks an assessment, and every size and every lane-week in this file is one.

## 1. The decisions

| # | Question | Decision |
| --- | --- | --- |
| L-D1 | Does Yo get an IR? | **Yes, one.** LIR is the evaluated body made explicit: typed, with every place, move, copy, borrow, drop, storage end, run-time check and jump spelled. It is built once per evaluated body, and the borrow facts, the C emitter, a later WebAssembly emitter, the analyses and the proved core read it. No reader lowers the tree again |
| L-D2 | One form or several? | **One data structure with three phases** (`built`, `checked`, `emit`). A body is *open* (its types name type variables: a generic body's definition-time trial) or *closed* (one instantiation). Loans, liveness and the control-flow graph are tables derived from it, not forms of their own. Core Yo ([`PROVEN_CORE`](PROVEN_CORE.md)) is the fragment of LIR that has a Lean specification, and the LIR of [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) D3 is this one |
| L-D3 | In which order? | **B1 builds LIR's first slice.** The loan-facts builder writes LIR's body tables (`src/lir/`), and the pass derives its loans and flows from them. Nothing waits: B1 to B3 stay in v0.3.1 with their gates. The ruling's limit of 8,000 lines on the builder no longer sends the facts to codegen's emission points (§4.3) |
| L-D4 | What guards the form? | **A validator after the lowering and after every pass**, with a rule per invariant and a refused body per rule (§7), and **a deterministic text dump** (§6). From L7 the C emitter prints only a body the validator passed |
| L-D5 | When does the C emitter move? | **Only through a gate read from B3's data** (§8.3). Until it passes, LIR is the form of the analyses and the tree emitter stays. After it: a function-by-function switch, both emitters compared on every test, and the tree emitter deleted at the flip (§8.2) |

Not decided here: [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) §3 (the backend itself), any rung of
[`PROVEN_CORE`](PROVEN_CORE.md), and B4 of [`VERDICTS-130`](../verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md).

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
P1, and the LIR of DIRECT_WASM_BACKEND W2. Issue #2681 found that the last two do not cite each other. The first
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
| A cache across processes | a body as flat tables with no environment graph, keyed and hashed | any | not planned here (*judgment*: LIR is the first artefact of a body that could be stored; INCREMENTAL_COMPILATION's cross-process phase stopped at the environment graph) |

One form serves them because of three facts about Yo.

- **A body is evaluated per instantiation.** A generic body gets a definition-time trial with its type variables
  abstract, and each specialization is a clone of the body evaluated again (`calls/comptime-fn.yo`; 23.3% of
  `check`'s CPU, EVALUATOR_PERFORMANCE §2). The checker checks each of those evaluations today. So one hook serves
  both sides of the split that Rust has to bridge: the body's end, where the trial gives an open LIR body and a
  specialization a closed one. LIR is not instantiated by substitution: a compile-time `cond` or `match` on a type
  and an unrolled loop give two instantiations different statements. If EVALUATOR_PERFORMANCE D3 stops `check`
  from evaluating a bounds-checked body per instantiation, the loans pass reads the open body, and `compile` still
  evaluates each instantiation that is emitted.
- **Compile-time execution is not a consumer.** The evaluator is the interpreter, and it makes the types the IR
  needs. LIR starts where no compile-time value is left.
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
| **(a) B1 builds LIR's first slice** (chosen) | The tables are named and placed as LIR's; the dump and the structural validator rules come with B1: 1,000 to 1,800 lines outside the builder and about three lane-days (*judgment*) | Nothing if the form holds. If the emitter never moves (§8.3 says no), the regret is those three days: the dump and the checks serve the pass anyway | B1 to B3 keep their release and gates |
| (b) The complete IR first, the emitter moved, then the pass on it | 11 to 15 lane-weeks before any second opinion exists | Nothing | B3 leaves v0.3.1 by two to three months. Claim (S) keeps one instrument fewer, and "no new accepted origin surface until B3" holds theme 1 for as long |
| (c) B1 as designed, re-based on an IR later | Nothing | The builder's tables and its in-line `relate` calls are rewritten (1,500 to 3,000 lines), B2's corpus gate and ablation run again and B3's 14 nights again (three weeks at least). If B4 has landed by then, the checker the builder was compared with is deleted, and a re-based builder has no second opinion | None now. One more independent reader until then, which is the fault issue #2681 names |
| (d) The facts from the emitter's emission points (the ruling's fallback) | The emitter prints facts as it emits. It removes `LOAN_FACTS_PASS` §4.4 and the state-machine row (at most 1,000 to 1,400 lines of the builder) "and nothing else that is certain" | Everything, when the tree emitter is replaced | `yo check` must run the emitter's walk on every body, rejected ones included. Emission is 29.3% of a self-compile (PARALLEL_COMPILATION §1, measured 2026-10-16), so the pass stays a CI job |

The argument that decides between (a) and (c) is B4. The pass is validated against the checker for 14 nights and
then the checker is deleted. The builder's output must have its final shape before those nights start.

### 4.3 What L-D3 changes in B1, exactly

1. **The tables `local`, `place` and `step` are LIR's** (§5), in `src/lir/`, and the builder is
   `src/evaluator/lir-build.yo`. `loan`, `origin variable`, `flow`, `equality`, `known`, `bound` and `recorded
   rejection` stay the pass's, in `src/evaluator/loans/`, keyed by LIR's ids.
2. **The pass derives its facts from the body.** `relate` is called by a function over a finished LIR body
   (`loans/derive.yo`), not by the builder. So a `call` statement carries the definition's id and the type
   arguments it was instantiated with, and "two types of different shapes" is validator rule V4. The loans
   directory imports `src/lir/` and `src/types/` and nothing of the evaluator; `scripts/check-origin-sinks.sh`
   gains that line in place of the one LOAN_FACTS_PASS §2 planned.
3. **The builder lowers any body.** "No facts for a body that holds no loan" becomes a value of the knob
   (`YO_LIR=loans`, the default under `YO_BORROW_FACTS`), not a property of the builder. `YO_LIR=all` lowers every
   body, for the drop comparison and for L2's coverage number. B1's CPU gate (at most 5% on `check ./src`) is
   measured under `loans`.
4. **A temporary per effect.** B1 gives a temporary to a sub-expression whose type has an origin position or that
   is lent. LIR adds: one that owns a value with drop glue, and one whose evaluation calls or can trap. The value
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
become `src/lir/body.yo` and `dump.yo`, and the `relate` glue leaves the builder for `derive.yo`).

## 5. The form

Per body. Every id is a dense index of its body, as B1 has it.

### 5.1 The body

| Field | Content |
| --- | --- |
| `key` | the function's id, the specialization's id, the impl's generic bindings (`LOAN_FACTS_PASS` §2) |
| `kind` | `fn`, `closure`, `async`, `gen`, `coro`, `init` (a module-level initializer), `test` |
| `phase` | `built`, `checked`, `emit` |
| `closed` | no type of a local names a type variable |
| `complete` | no `opaque` rvalue (§5.3) is left |
| `signature` | the parameter locals in order, the result local, the named origins and what is `known` between them; the written clauses (`clauses`: kind, index among its owner's clauses, token, whether it runs, the loop's region for a loop's clause) and `assumed` (PROOF_KERNEL §11.4, Y4). Two kinds are not clauses the program wrote as such and are rows for one reason, that a body uses them without checking them: `refinement`, the promise of a refined parameter (`about` names the parameter's local), and `lemma`, the fact of a lemma the body cites with `ghost(lem(…))`. With a `requires` that cannot run they are all a body assumes, so a reader answers "refuted" only for a body in which it used every such row (ruling of 2026-12-25). Rows that are missing say nothing: `clauses_recorded` is set by the builder once every clause, refined parameter and cited lemma of the body has its row, and the dump prints `clauses not recorded` for a body that does not say so |
| `loops` | one row for a `loop` region whose loop is named: the region, the loop's node and token (Y5). Its `invariant` and `decreases` clauses are the signature's clauses whose region it is |
| `locals`, `places`, `stmts`, `regions` | the tables below |
| `rejections` | what the checker rejected in this body under the knob. A body with one is never emitted |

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
operand    copy(place) | move(place) | const(node)
           from L3:  fn(instance) | static(id)

rvalue     use(operand)
           ref(mode, place)                  mode: & | &mut; a two-phase &mut names its activation statement
           addr_of(place)                    a raw pointer; no loan
           aggregate(kind, type, operands)   kind: struct | variant(v) | tuple | array | captures
           call(callee, operands)            callee: the definition's id and type arguments; from L3 the instance;
                                             or indirect(operand) | dyn(member, operand) | closure(Fn|FnMut|FnOnce)
           discriminant(place) | len(place)
           from L3:  prim(op, operands)      total operators only; a trapping one is a check, then a prim
                     cast(kind, operand, type)
           until L3: opaque(node, operands)  "the value this node computes from these operands"

statement  assign(place, rvalue)
           read(place)                       an access whose value no statement uses
           drop(place, why, uses-origins)    why: scope | exit | old-value | arm | statement | consume
           storage_dead(local)
           check(kind, operand, clause)      kind: requires | ensures | invariant | assert | bounds | overflow |
                                             div-zero | shift | narrow; false ends the process
           suspend(await | yield)
           branch(operand, targets) | jump(target) | return | diverge
```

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
- A statement no source node asked for names its reason: `drop-scope`, `drop-exit`, `drop-arm`, `old-value`,
  `try`, `contract`, `clone-expansion`, `step-pin`, `guard-rebind`, `frame` (L6).
- A local has its declaration token. A temporary has the token of the sub-expression it holds.
- A diagnostic of a pass over LIR is reported at the token. From L4 the C carries `#line` from the same tokens.

### 5.6 Phases

| Phase | Holds | Who makes it |
| --- | --- | --- |
| `built` | V1 to V7, V9 to V12 | the builder |
| `checked` | V8 too; from B4, the loans pass accepted the body | the validator, then the pass |
| `emit` | closed, complete, no rejection, no `suspend`, no two-phase mark | the frames pass (L6) and the emitter's own preparation |

### 5.7 The tables, as Yo

For the engineer who starts L1. The names are a proposal; the fields are the design.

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

`YO_LIR=dump` (and `YO_BORROW_FACTS=dump`) prints each lowered body. `YO_LIR=dump:<name>` prints the bodies whose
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
`src/lir/body.yo`. From L3 the same text is `yo check --emit-lir <function>`, a flag of the compiler and not of
the language, and PROVEN_CORE P1's `--emit-core` is that flag restricted to the Core fragment (§10).

## 7. The validator

`src/lir/validate.yo`. It runs on every body the builder returns and again after every pass that changes a body.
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
| V6 | A local is accessed only between its first assignment (a parameter: the entry) and its `storage_dead`. On every path that leaves the region owning it there is exactly one `storage_dead`, unless the path ends in `diverge` | L1 |
| V7 | A place is read, moved, lent or dropped only where it is initialized on every path. After a `move` it is not used until it is assigned whole. `copy` only at a `Copy` type, and never where the statement's form takes the operand whatever its type: the receiver of `closure(FnOnce, …)` (decision 37), the value `runtime(future-start)` starts, the future `suspend(await)` polls. While the tree exists, each `move` or `copy` equals the evaluator's decision (`consumed_at_token`): B1's check | L1 |
| V8 | **Dropped once.** For every local whose type has drop glue, and every part of it moved out separately: on every path from its initialization to a `return`, it is moved out or dropped exactly once. The capture record of a body that does not own it (`captures` without `owned`) is not the body's to end and is not asked for. A closure has the drop glue of its captures and none of its own | L2, reported; L3, enforced |
| V9 | A two-phase `ref` names a `call` that takes its temporary as an operand, and only operand evaluation lies between them, or the end of the temporary's storage on a path that leaves before the call | L1 |
| V10 | `suspend` only in an `async`, `gen` or `coro` body. After the frames pass (phase `emit`): each has its state number, the numbers are distinct, and every local that is live across one is a `frame` local | L1; L6 |
| V11 | The flags are true: `complete` has no `opaque`, `closed` no type variable, and phase `emit` is closed, complete and without a rejection | L1 |
| V12 | In a complete body every `call` names an instance that exists or an `extern`, and every indirect call has its exact function type (DIRECT_WASM_BACKEND D9) | L3 |

- **Each rule has a refused body.** `tests/internal/lir-validator.test.yo` builds, for each rule, a body that
  breaks it and nothing else, and the validator must refuse it under that rule's name. A rule with no refused body
  fails the test file's own count. This is PROVEN_CORE §8 item 2 ("every gate has a registered mutation that makes
  it fail") applied from the first line.
- **V8 is the rule with the most to find.** A leak and a double drop are today found by a sanitizer on a test
  that happens to take the path. V8 looks at every path of every body. It starts as a report because its exact
  statement has to be confirmed against the evaluator's drop elaboration (§12), and each finding is a row of
  `DROPS.tsv`: a builder fault, or a leak or double drop of the compiler, which is filed.
- **The Core checker of PROVEN_CORE P2 grows from this file**: V3, V4, V6, V7 and V8 over the Core fragment are
  its typing and ownership rules, and the loans solver its borrow rules.

## 8. The stages

### 8.1 The table

Sizes are lines of new code, *judgment*, with the anchors in §8.4.

| Stage | What is built | Deleted | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **L0** | This document; `LOAN_FACTS_PASS.md` amended (§4.3) | | the coordinator's adoption | docs | v0.2.94, beside B0 |
| **L1** = B1 | `src/lir/` (`body.yo`, `dump.yo`, `validate.yo` with V1 to V7 and V9 to V11); the builder (`src/evaluator/lir-build.yo`) writes LIR; `loans/derive.yo`; the routed rejections; `YO_DROP_TRACE` at the checkpoint | | B1's gate (`LOAN_FACTS_PASS` §8.3) with V1 to V7 in it; `lir-validator.test.yo` refuses a body per rule; the dump of a fixed set of bodies is byte-equal across two runs | B1's 6,400 to 8,550, plus 1,000 to 1,800 | v0.3.1 |
| **L2** = B2, B3 | The solver reads the loans tables and LIR's graph; the nightly job also runs `YO_LIR=all` over `./src`, `./std` and the language tests, with V8 as a report | | B2's and B3's gates; under `all`, every body lowers or is counted under a reason, and the share is published; every V8 finding and every drop difference has a row | B2's 3,000 to 4,000 | v0.3.1 |
| **L3** | The lowering is complete for bodies without `suspend`: `prim`, `cast`, resolved callees, `check` statements for clauses and guards, constants, statics, module-level initializers. `yo check --emit-lir`. Goldens in `tests/lir/` | | no `opaque` in any body of `./src`, `./std` and the tests but the suspending ones, which are counted; V8 enforced and V12 on, clean for a week of nights; PROVEN_CORE P1's fragment coverage of `tests/` published | 4,000 to 6,000 | v0.3.2, beside the theme |
| **G** | The go or no-go of §8.3 | | B3's 14 nights | a decision | when B3's nights end |
| **L4** | The C printer for closed bodies without `suspend`, closures or `dyn`; the function-by-function switch (`YO_EMIT_VIA=tree\|auto\|lir`); a CI leg under `auto` | | oracles O2 to O4 on that leg; the share of functions printed from LIR published and never falling | 6,000 to 9,000 | v0.3.3, behind the knob |
| **L5** | Closures, `dyn`, `FnOnce` captures, the test harness's `main`, the parallelism entry points | | `lir` mode (no fallback) compiles every non-suspending function of the corpus; O4 | 2,000 to 3,000 | theme "One lowering" |
| **L6** | Frames: `async`, `gen` and `coro` as a pass from LIR to LIR. Liveness across a `suspend` is the solver's; the resume dispatch is regions | | `lir` mode on the whole suite, std and the compiler; O5; the sanitizer and thread batteries | 5,000 to 7,000 | theme |
| **L7** | The flip: `lir` is the only emitter | `src/codegen/exprs/` (27,183 lines), `async/state-machine.yo` and its three helpers (2,958), the two collectors (2,514), the suspension analyses (2,666), and the bridge tables of `expr-info.yo` that only the emitter read | O2 to O5 green for 14 nights before; the published numbers of §8.5 | a deletion | theme |
| **L8** | The analyses read LIR: mutation summaries, the generator's liveness, the move checker's E0901 and E0907 as V7 | `mutation-summary.yo`'s walk (4,654), `_live_before` | each analysis's corpus gives the same verdicts before and after | 2,000 to 3,000 | theme, any time after L3 |
| **L9** | The verifier's walk reads LIR | `vc.yo`'s tree walk | the parity table of PROOF_KERNEL K5 is equal before and after | not sized | after PROOF_KERNEL K6 |

Consumers, each in its own plan and none a stage here: B4 (the pass decides; theme 1), CP2f (a range pass over
`check` statements; "Fast programs", after L7), W3 (a WebAssembly printer), P2 (the Core checker).

**Each stage pays for itself.** L1 and L2 are the second opinion that v0.3.1 promises, with a validator under
it. L3 gives the drop-once check on every body, a dump a person or a model can read when an ownership error is
unclear, and P1's Core with no printer of its own. L4 to L7 remove class A at its source and end with a net
deletion. L8 and L9 remove walks.

### 8.2 How the two emitters are compared

Byte-equal C between the tree emitter and the LIR printer is not a goal: LIR names every effectful temporary and
the tree emitter nests them. What is compared:

| | Oracle | From |
| --- | --- | --- |
| O1 | Per body, the tree emitter's drop trace equals LIR's `drop` and `storage_dead` statements (`DROPS.tsv`) | L1's checkpoint |
| O2 | Every test file runs under both emitters and gives the same verdict per test | L4 |
| O3 | The generated-program job (v0.3.1's step 5) compiles each program under both and compares output and exit code | L4 |
| O4 | **Twin compilers.** The compiler built through the tree emitter and the one built through LIR are the same program, so for the same input and the same mode they must print byte-identical C. A difference is a miscompilation by one of the two | L5 |
| O5 | The fixpoint under `lir`: stage 2 and stage 3 emit identical C | L6 |
| O6 | The switch is per function. Under `auto` a body that is incomplete, fails the validator or holds a kind the printer lacks goes to the tree emitter and is counted; under `lir` it is an error | L4 |

Both emitters share declarations, type definitions and names (`functions/declarations.yo`, `types/generation.yo`),
so a program may mix them function by function. The compiler never needs LIR to build itself before L7: the new
code is ordinary Yo that the seed compiles through the tree emitter.

**Two emitters cost twice.** From L4 to L7 a fix in the tree emitter needs its twin in the lowering, and 215
fixes cited `src/codegen/` in nine weeks. So: L4 does not start before L3's gate, L4 to L7 run as one campaign
with no other emitter feature beside it (DIRECT_WASM_BACKEND §4 says the same of W2), and a PR that fixes the
tree emitter in that window adds the `tests/lir` row that fails under `lir` without its twin.

### 8.3 The gate before the emitter moves (G)

VERDICTS-130 put the shared form at "its own decision, from B3's data". These are the data, read when B3 has run
14 nights:

- **Faithful.** `DROPS.tsv` has no open `facts-wrong` row and no difference whose cause the evaluator does not
  record. Without this the lowering does not describe the C and nothing is printed from it.
- **Needed.** From the tag of v0.3.0 to that night, at least one of: a `codegen-bug` row in `DROPS.tsv`; a V8
  finding that is a fault of the compiler; S1 docs that cite `src/codegen/` filed at one a week or more (the last
  four weeks: 4, 8, 7 and 10).

Faithful and needed: L4 starts. Faithful and not needed (no such row, and under one S1 a week): the emitter has
converged, L4 to L7 stay unscheduled, and LIR remains the form of the pass, the validator, the dump and Core.
Not faithful: §9.2.

*Judgment:* the gate will pass. It is written so that the months of L4 to L7 are spent on evidence from the
frozen tree and not on this audit's sample of a tree in motion.

### 8.4 Sizes

Anchors: B1's own count (`LOAN_FACTS_PASS.md` §8.4); the emitter's 45,377 lines outside the runtime templates;
Hylo's three ownership passes at 1,802 lines and Blood's verifier at 10,844 (the catalogues).

| | New | Deleted |
| --- | --- | --- |
| The complete lowering (B1's builder, then L3 and L5) | 12,000 to 18,000 | |
| `src/lir/` (tables, dump, validator, graph and liveness) | 2,000 to 3,000 | |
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
  `YO_LIR=all` beside the plain run.
- **From L7** a body's tree and `ExprInfo` can be released when it is lowered. That is the lever
  CODEGEN_MEMORY_REDUCTION §6 measured and rejected in the form "drop the environments, keep records", because the
  records cost more than they freed. LIR is a set of such records, so this is a question to measure, not a promised
  gain.
- **No release waits for any of it.** A stage whose numbers are bad stays behind its knob and the release is cut
  with the tree emitter. The flip itself waits until `compile src/main.yo` under `lir` is within 10% of the tree
  emitter in time and in peak, measured on one commit.

## 9. The case against

### 9.1 What Yo loses

- **Months of the compiler lanes.** 11 to 15 lane-weeks that do not go to the kernel track, the agent loop or
  executors.
- **A rewrite of the part with the most history.** The emitter's rules for drop order across `match`, for state
  machines and for closures were each paid for with an S1. `LOAN_FACTS_PASS.md` shows what re-deriving by reading
  costs: five wrong rules in a text a reviewer had read.
- **Flatter C.** "Compiles to readable C11" is in the positioning. C printed from LIR has a named temporary per
  call. L4 publishes the C of DIRECT_WASM_BACKEND §1's probe program under both emitters.
- **A window with two emitters** (§8.2).
- **Memory before it is recovered**, if it is (§8.5).

### 9.2 What would make the answer "not in 0.3.x"

- **G says not needed** (§8.3).
- **The lowering is not faithful.** `DROPS.tsv` keeps gaining `facts-wrong` rows after 14 nights, or B1's
  checkpoint finds decisions that only the emitter knows. Then the evaluator's records do not determine the C. The
  remedy is to move each such decision into a record first (the tree emitter reads its drop points from LIR,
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
   lane, so it delays the agent loop only where the two would share people.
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
- **[`PROVEN_CORE`](PROVEN_CORE.md)**: Core Yo is LIR's fragment with a Lean specification; P1 builds no printer
  (`--emit-core` is `--emit-lir` restricted to the fragment); P2's checker grows from the validator; P4 has two
  preconditions and says that it is outside 0.3.x; three references; registry rows for V1, V2 and V4 (§11).
- **[`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md)**: D3's LIR is this form and W2 is L3 to L7, so Q5 is
  answered yes; D14 says what validating a module does not show.
- **[`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md)**: CP2f is a pass over LIR's `check` statements, after L7.
- **[`ROADMAP`](../ROADMAP.md)**: v0.3.1's B1 to B3 name L1 and L2; L3 beside v0.3.2; L4 beside v0.3.3; the theme
  "One lowering"; "Fast programs" after it; DIRECT_WASM_BACKEND's row.

## 11. Issue #2681

The issue audited PROVEN_CORE and DIRECT_WASM_BACKEND from the question "should Yo compile to a bytecode first and
verify it". Its counts were re-derived at its commit `da0abf7ea8` and hold. What it did not read is VERDICTS-130,
which was in that tree: the loan-facts tables are a third definition of the lowered program, and the only one with
a release.

| # | Finding | Verdict | Applied |
| --- | --- | --- | --- |
| 1 | Core and LIR are two lowered forms and neither plan cites the other | **Confirmed, and it is three.** High stands | L-D2; both plans amended. "Whichever is built first" is known: the builder of B1 |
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

- Nothing was built or run. No line of LIR exists.
- **The classing of §2.2 is one reader's**, over a sample of 48. The interval is the sample's, not the classing's.
- **Whether the evaluator ever places a drop under a run-time flag** (a value moved on one path only) was not
  read. If it does, V8 reads the flag's `branch` as paths; if a path can drop twice by design, V8 as written is
  wrong. That is why it starts as a report.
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

`LOWERED_IR.L-D1` to `L-D5`, and `PROVEN_CORE.V1`, `V2` and `V4`, in [`DECISIONS.tsv`](../DECISIONS.tsv). The
five rows of this plan have the check `none` until L1 exists; L-D4's becomes `tests/internal/lir-validator.test.yo`
then.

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
