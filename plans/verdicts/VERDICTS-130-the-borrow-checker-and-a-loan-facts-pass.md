# VERDICTS-130: the borrow checker, what it is, why it leaks, and whether Polonius helps

> **Record, committed 2026-12-22 with the 0.3.x plan ([`VERDICTS-128`](VERDICTS-128-the-0-3-x-series.md)).** The text below is the audit as its author delivered it, unedited apart from this note and the title. The coordinator accepted its ruling (§0) and its plan (§5) on 2026-12-22, under the maintainer's standing instruction to adopt the adviser's recommendations on design matters. Three things to hold while reading it:
>
> - **Its numbers are judgment, and say so.** The classing of the 39 S1s (§2), "about 18 of 28 could not have been written", the sizes and the lane-weeks of §5 are estimates about a pass that does not exist. §8 lists what was not verified: no program was compiled or run, and the probes ran on v0.2.91, not on develop.
> - **One sentence of it is not decided.** What v0.3.1's notes may say (the end of §5) is the maintainer's: `issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md`.
> - **Where it is placed.** A0 in v0.2.93, A1 through v0.3.0, B0 in v0.2.94 beside the freeze, B1 to B3 in v0.3.1, B4 as the start of the theme "Rust-parity borrows", B5 not scheduled ([`ROADMAP`](../ROADMAP.md)). The rule "no new accepted origin surface until B3 runs" is the row `VERDICTS-130.no-new-origin-surface-until-b3` of [`DECISIONS.tsv`](../DECISIONS.tsv). The design doc of B0 gets its own row when it is written.
>
> The probes it cites (`fable/borrow-audit/probes/`, about 80 files and a `README.md` table) are in the coordinator's working directory and not in the tree; A0 adds the nine ledger rows of §1 with their twins. The bugs of §7 were not filed by the audit.

**Audit with a ruling, 2026-12-22.** Design adviser. Read on `origin/develop` at `21176debac` (the evaluator is
unchanged up to `7ceecd1efd`). Probed with the released v0.2.91 (`yo check` only) and rustc 1.97.1. Nothing was
filed, no plan was changed, no tree was edited. Probes: `fable/borrow-audit/probes/` (its `README.md` has the table).

The maintainer asked: "Can we also audit our borrow checker. If I am correct we are now basically Rust's NLL. Can we
use Rust's Polonius like Rattle did? Or adopt good parts from Polonius. Will that also improve Yo's borrow checker
performance?"

**New unsound programs found by this audit: none.** 20 soundness probes aimed at the weak points named in §2 were
all rejected by v0.2.91. Two new false rejections were found (§7). No program was compiled or run here, so every
"sound" below is by reading.

## 0. The answers

1. **"Basically NLL" is not right.** Yo's checker has Polonius's *model* and a pre-NLL *mechanism*. The model: an
   origin is a set of loans (places with a mode), a loan matters only while something that holds it is live, and a
   copy takes the set as it is at that point. The mechanism: a loan is live over an interval of source text, found
   by scanning later statements for the holder's name, and the checks run inside AST evaluation in one pass in text
   order. So Yo already accepts programs that only Polonius accepts, and rejects programs that NLL accepts (§1).
2. **Do not "use Polonius". Keep its three ideas, which Yo already has, and give them a real control-flow
   analysis.** What Rattle did is not Datalog and not rustc's code. It is one walk that turns a body into steps,
   places, loans and flows, and a small solver that reads only those. That split is the part to adopt (§2, §3).
3. **It will not make `yo check` faster.** Borrow checks are 3.9% of the CPU of `check src/main.yo`. Polonius does
   "strictly equal or more work compared to NLL" by the Rust project's own words. What is slow is elsewhere (§4).

**Ruling.** Build a per-body *loan facts* pass and its solver. Run it first as a second opinion in CI, beside the
checker that decides today. Let it decide only after its disagreements are classified. Freeze new accepted surface
for origins until it runs. The holes of the last four days come from where and how the checks run, not from the
choice between NLL and Polonius (§2). *Judgment*, with the evidence under each section.

## 1. What the checker is today (question 1)

| | NLL (rustc) | Polonius alpha | Yo, develop `21176debac` | Evidence |
| --- | --- | --- | --- | --- |
| An origin is | a set of CFG points | a set of loans | a set of `(place, mode)` entries, or a parameter's name | `BORROW_CHECKER_COMPLETENESS.md` §2; `LocalBorrowInfo.places`, `src/evaluator/utils.yo:8436` |
| Where it runs | one pass over MIR | the same MIR | inside AST evaluation: the access check is called from 33 sites and the sinks span 20 files; state in about 28 process-wide tables (`g_local_borrows`, `g_local_borrow_joins`, `g_lb_loops`, …) | `git grep` counts |
| A loan is live | at the points in its region | where an origin that holds it is live | at a token whose offset lies in `(start, end]` of a holder's record | `_lb_live_at`, `utils.yo:9816` |
| Liveness comes from | dataflow over the CFG | the same | a scan of the later statements of the binding's block for the holder's **name** | `local_borrow_range_of` `:10925`, `_lb_mentions` `:10760` |
| Subset between two holders | holds at every point (one region per variable) | holds from the point it is made | a copy takes the source's set as it is then | probe `a4` |
| Kill | an assignment to a local ends the loans reached through it | the same | only entries of the join table, and only those every path passed (`local_borrow_joins_clear` `:16946`); a loan taken by an initializer, and a reference binding's declared place, are never killed | probes `a3`, `a7`, `a8`; the field comment of `places` |
| Join | union at a CFG merge | the same | union over arms (R-ARM); sequence numbers per region say what a kill may remove | `local_borrow_flow_region_begin` `:16981` |
| Loop | fixpoint | fixpoint | **one pass in text order, then a replay**: the accesses of the body are recorded and, at the loop's end, judged against the entries the loop made; a second log handles copies (#2604) | `utils.yo:17024–17031` (quoted below), `local_borrow_loop_end` `:17435` |
| Reborrow | outlives constraints along the deref chain | the same | the reborrow takes the handle's entries ("grounding", `_origin_ground_root` `:17604`, bounded at depth 8), plus a pin on the handle in the forms rule P names (`handle_pin`, added 2026-12-21) | `LocalBorrowInfo` field comments |
| Two-phase | method receivers by autoref only | the same | every `&mut` argument: reserved when evaluated, active when the call begins | `_lb_live_at_activation` `:9833`; `DIVERGENCES.tsv` row 2 |
| Call | fresh regions for the signature, constraints by subtyping | the same | `lend_through` (`calls/function.yo:12652`): substitute, unify exactly under `&mut` or a cell, write the solved set back into the caller's holder | read |
| Return | universal regions | plus subset errors between them | `return_check` `:17945`: every root is a parameter's place or an origin parameter | read |

The code says the loop rule in its own words (`utils.yo`, above `LbLoopAccess`): "The evaluator walks a loop's
condition and body once, in text order, so an entry its body GENs late in the text is unknown to the accesses made
earlier in the text, and a root declared in the body looks alive to the end of the loop. Both are what the back edge
carries."

The design never asked for this mechanism. `REFERENCES_AND_ORIGINS.md` §4 says: "Per body, a flow-inferred set is an
inference variable unified at a `&mut` lend, joined at control-flow merges and iterated to a fixpoint over loops —
the NLL-sized half, which Yo has as Rust does." The build has a text-order pass with a replay instead of that
fixpoint. The gap between the two is where §2's classes L, F, I and W live.

### Where Yo is stricter than NLL (all measured today)

| Probe | Program | Yo | rustc |
| --- | --- | --- | --- |
| `a2-arm-order-rev` | `r := &mut x; if(c, { x = 3; }, { r.* = 2; });` | E0911 | accepts |
| `a1-arm-order-fwd` | the same with the arms swapped | accepts | accepts |
| `a3-kill-repoint` | `mut(r) := &a; r = &b; a = 5; r.*` | E0911 | accepts |
| `a7-kill-holder-init` | `mut(h) := Option(&i32).Some(&a); h = .Some(&b); a = 5;` then read `h` | E0911 | accepts |
| `a8-kill-holder-join` | the same, `h` starts as `.None` and takes `&a` by `=` | accepts | accepts |
| `e1-cursor-unwrap` | a list cursor in a loop, `cur = step(cur)` | E0911 | accepts (`cur = cur.next.as_mut().unwrap()`) |

Two of these are worth a sentence each. `a1`/`a2`: **the verdict depends on the order in which two arms are
written**, because liveness is an interval of text. `a7`/`a8`: **the verdict depends on whether a loan came in by
the initializer or by an assignment**, because the two live in different tables with different rules. Neither is a
design position. Neither is in `DIVERGENCES.tsv`.

Also stricter, by design or by a wall, and already known: declared origins are rigid (`swap-different-origins`); a
re-point behind a `.*`, an index or a call (P1b-2, not designed); the container, `Rc(&T)` and closure walls.

### Where Yo is looser than rustc

| Probe | Program | Yo | rustc | Sound? |
| --- | --- | --- | --- | --- |
| `pol/pc3`, `a5-case3-match` | NLL problem case #3: return the `get_mut` result in one arm, push in the other | accepts | E0499 | yes: no holder of the loan is live in the other arm |
| `pol/pc4` | `b := &mut a.*; if(c, b, a)` | accepts | E0499 | yes, same reason |
| `a4-subset-at-point` | `q := p; p = &y; … y = 3; q.*` | accepts | E0506 | yes: `q` never holds the loan of `y` |
| `e2-cursor-rec` | the list cursor by recursion, `n` returned in the `.None` arm | accepts | E0505 | yes |
| `DIVERGENCES.tsv` row 2 | two-phase for an explicit `&mut xs` argument | accepts | rejects | by design (decision 28); read, not probed |

Every looser case I found is sound by the design's own invariant: a loan constrains accesses only while a live
holder can reach it. These are the programs Polonius exists to accept. The coordinator's three unsafe variants
(`bad1`–`bad3`) are E0911. I found no case that is looser on purpose and unsound. The unsound acceptances are the
holes of §2, and they are gaps of the build.

So the maintainer's sentence needs two corrections. Yo is **beyond NLL** on conditional returns and on subsets at a
point. Yo is **short of NLL** on kills, on liveness along the real control flow, and on the loop cursor.

### P16 and the ledger

P16 of `BORROW_CHECKER_COMPLETENESS.md` §7 is stale in three ways. It says Yo "accepts the subset Rust accepts":
Yo accepts case #3 itself. It names a row `polonius-case-3`: no such row or twin exists (`git grep -i polonius --
tests` finds only the ledger script's own comment). It says the ledger records the divergence: the ledger has two
rows, and its `polonius` kind has none. The older design text was right: `VALUES_BY_DEFAULT.md` (archive) says
"after substitution an origin is a ground set of places, so the Polonius class of accept problems does not arise".

The ledger compares only the 75 twins that exist, so it cannot see these. Rows it should gain, each with a twin:

| Twin to add | yo | rustc | kind |
| --- | --- | --- | --- |
| `pol/pc3`, `a5-case3-match` | ACCEPT | REJECT | polonius |
| `pol/pc4` | ACCEPT | REJECT | polonius |
| `a4-subset-at-point` | ACCEPT | REJECT | polonius |
| `e2-cursor-rec` | ACCEPT | REJECT | polonius |
| `a2-arm-order-rev` | REJECT | ACCEPT | parity (liveness by text) |
| `a3-kill-repoint`, `a7-kill-holder-init` | REJECT | ACCEPT | parity (no kill) |
| `e1-cursor-unwrap` | REJECT | ACCEPT | parity (P1b-2; the plan calls it "a recorded divergence", it is not recorded) |

## 2. The holes of 2026-12-19 to 2026-12-22, by root cause (question 2)

Source: every `issues/` and `issues/fixed/` doc of those dates marked S1, on develop and on the six lane branches,
with its root-cause section read. 39 S1s touch ownership: **28 in the checker, 11 in codegen**. Three issues say
"not traced" themselves; I classed those by the behaviour they describe. One row is the coordinator's report of
today and was not verified by me. The classing is mine (*judgment*).

| Class | Count | What went wrong | Examples (issue stems) |
| --- | --- | --- | --- |
| **O. A value's origin computed wrong, or not compared, at one AST form or one type shape** | 13 | each sink and each type walk has its own code; an empty result reads as "borrows nothing" | `a-generic-containers-spelled-origin-value-slot-is-not-paired…` (no `ValueSlot` arm in two walks), `a-box-over-a-locals-reference-returned…`, `a-reference-read-out-of-a-parameters-referent…` (an early return before the subset check), lanes: `a-match-binding-does-not-hold-what-its-payload-holds`, `a-store-through-a-lent-element…`, `the-origins-of-an-arrays-element-type-are-named-nowhere`, `a-cell-in-an-element-of-a-list…`, `a-by-value-holder-parameter-is-returned…` |
| **L. Liveness read from syntax** | 4 | the live range comes from a look-ahead keyed on the binding statement | `a-binding-more-than-64-armed-statements-back…`, `a-binding-of-an-operators-result-has-no-live-range`, `a-mutable-pattern-binding-has-no-live-range…`, half of H1 (a field read armed no look-ahead) |
| **R. A reborrow does not keep its source borrowed** | 3 | "grounding" replaces the handle by what it holds | `a-stored-reborrow-through-a-mut-reference-binding…`, `a-stored-reborrow-of-an-arena-handle…`, H2 `a-mut-reborrow-stored-through-another-mut-parameter…` |
| **S. A link lost at specialization** | 1 | `lend_through` reads a specialized method's slots, which no longer spell the type variable, so `dst.take_from(&src)` is accepted where the free function is E0911 (ten store forms) | coordinator's report, lane `deref-store-root`, fix not pushed |
| **F. A loop without a fixpoint** | 1 | the replay did not reach a copy made at the loop's head | `a-holder-copied-at-a-loop-head…` |
| **P. The place model** | 1 | `&r` on a slot that holds a reference is tracked as a borrow of the referent | `a-borrow-of-a-place-that-holds-a-reference…` |
| **A. An access the check does not see** | 1 | the exclusivity check sees a place spelled in an argument, not the origin of a call's `&mut` result | `an-argument-lent-through-a-call…` |
| **I. Identity by name in a global table** | 1 | the callee's `f` found the caller's `f` in `g_local_borrows` | `a-caller-local-named-like-a-callee-parameter…` |
| **W. A bounded walk that fails open** | 1 | six bounds (8 to 16 levels) return "no loan" on overflow | `the-origin-walks-stop-at-a-fixed-depth…` |
| **E. The evaluator folded the node** | 1 | a `match` on a compile-time-known scrutinee lends its payload untracked | lane `ref-place-origins` |
| **X. A privilege that was too wide** | 1 | any `*` hop in an `AllowUnsafe` file registered no borrow | `in-an-allow-unsafe-file-a-reborrow…` |
| **D. A rule the design lacked** | 1 | what a `&self` method of a cell-holding type may store (rule U) | `an-arena-alloc-drops-the-origins…` |
| **C. Codegen disagrees with the checker's model** | 11 | drops chosen by name or by a pending list; a temporary released early; an ABI choice read from a side table; a task slot not kept across an await | `a-match-scrutinees-temporaries-are-released…`, `a-short-circuit-drops-a-binding…`, `an-exit-inside-a-binding-s-initializer…`, `an-early-return-in-a-match-arm…`, `a-returned-closure-over-a-reference-parameter…`, lanes: `a-temporary-with-nothing-to-drop-lent-across-an-await…` |

H1 is counted in O and in L, so the checker rows sum to 29.

**None of the 28 is an NLL-versus-Polonius question.** No hole is "the analysis is too coarse and accepted too
much". Each is a place where the analysis was not run, was run on a stale or empty set, or was told a wrong range.
The history says the same: VERDICTS-30 found 8 such holes on 2026-11-06, the audit of 2026-11-11 cites 82 issue
docs, and 28 more arrived in four days after N2 opened containers, boxes and cells. Each new accepted surface
multiplies the sinks. `REFERENCES_AND_ORIGINS.md` §4 named the class before it happened: "every lowering is an
escape route".

### Would a separate pass over lowered facts have prevented each class?

By "facts" I mean the form of "The smallest sound version" below: a body as steps on a control-flow graph, with explicit locals (temporaries included),
places, loans and flows.

| Class | In a facts pass | Why |
| --- | --- | --- |
| L (4) | impossible | liveness is a backward dataflow over locals; there is no look-ahead, no cap, no special case for a pattern or an operator |
| F (1) | impossible | the solver iterates to a fixpoint; a copy at a loop's head sees the back edge like any step |
| I (1) | impossible | locals are indices of one body; no table is shared between two bodies |
| W (1) | impossible | no expression is walked recursively: every sub-expression is a temporary local, and the solver's loops are over finite tables |
| P (1) | impossible | `r` and `r.*` are different places by construction |
| A (1) | impossible | every operand of every step is an access; a call's `&mut` result is a temporary that is live at the next argument |
| E (1) | impossible if the facts are built after evaluation | a folded `match` is straight-line steps; its bindings are locals like any other |
| R (3) | closed by one rule | a reborrow is a loan of the place `a.*…`; while its origin is live the loan is live, and an origin of the caller is live to the body's end. This is the textbook rule; "grounding" was a shortcut around not having it |
| S (1) | closed by one rule | a call's constraints are read from the definition's signature, in one function, not once per lowering of the call form |
| O (13) | about 8 impossible, about 5 reduced | every sink is the one step `assign(place, value)`, which relates two types once. What remains is one total walk over type constructors (the `ValueSlot`, array, cell-in-element and partly-spelled-field holes), instead of about twenty walks. It still needs a totality gate: a `match` with no `_` arm |
| X (1), D (1) | no | a policy bug and a missing design rule; no architecture fixes those |
| C (11) | only if codegen reads its drops and temporaries from the same facts | see "Reuse" below |

So of the 28 checker holes, about 18 could not have been written, 4 are closed by one textbook rule, 5 become one
function instead of many, and 2 are outside (H1 is counted twice). *Judgment*: I did not build the pass, and a new pass has its own bug class, which is that the
facts must describe what the C really does (evaluation order, where each temporary dies, where each drop runs). The
second-opinion phase exists to find those before the pass decides anything.

### Does the five-function design (BCC §3) reach the same end more cheaply?

No, and the last six weeks are the evidence.

- §3 is built as far as it can be: `origin_of`, `bind`, `access`, `lend_through` and `return_check` exist. The
  plan's own log says `origin_of` is "computed on demand and memoized", three binding forms still register their
  own entries, and "none of the four is dead yet" of the tables it meant to delete.
- §3 keeps the five functions inside AST evaluation, called once per lowering (§5 of that plan has 17 rows, and "a
  new lowering adds a row"). It does nothing for L, F, I, W, P or E. Liveness stays "decision 18's, computed once
  per holder from `bind`'s range".
- Its completeness gate, G-E, counts values whose origin was **never computed**. 13 of the 28 holes are values
  whose origin was computed and was wrong. The plan says so itself: "a value whose rule computed ∅ by mistake …
  passes it with a count of 0". The grep gate asks that each file "calls `access`/`bind`/`lend_through` at least
  once".
- The cost of going on is not small either. The borrow half of `utils.yo` is about 10,700 lines (line 8,407 to the
  end), with about 224 functions named for borrows or origins in `src/evaluator`.

The five functions stay as the *rules*. What changes is where they run: on facts, not on AST nodes.

### The smallest sound version

Rattle's checker is the existence proof, and it is smaller than "build MIR". Its README: "One walk checks moves,
and another turns the body into steps, flows and loans. The other analyses read only those." Its facts table says
the steps "are in written order, so a scope is a range of them and only a loop jumps backwards". It runs on the
typed body, not on Rattle's MIR. About 26,000 lines of source, most of it Rust's lifetime and trait rules that Yo
does not have.

For Yo:

1. **Facts, per body instantiation**, built by a walk over the evaluated body. It reads what codegen reads:
   `ExprInfo`, `lowered_to`, the move decisions and the drop lists.
   - *locals*: parameters, named bindings, and one temporary per sub-expression whose type carries an origin or
     that is lent; each with its type and its storage range;
   - *places*: a local and a path of field, `.*`, index and payload steps;
   - *steps*: `assign(place, use | move | ref(mode, place) | aggregate | call)`, `drop(place)`,
     `storage_dead(local)`, `branch`, `jump`, `return`; a call marks its `&mut` arguments as reserved until the call
     step (two-phase, decision 28);
   - *loans*: one per `ref` step;
   - *origin variables*: one per origin position of each local's type; a spelled or parameter origin is a named
     one;
   - *flows*: `from ⊆ to` at a step, made by relating the two types of an `assign` or of an argument and its
     slot, once, with variance (exact under a `&mut` pointee or a cell).
2. **A solver** that reads only the facts.
   - liveness of locals by backward dataflow; a local whose type reaches a user `Drop` is live to its drop (O-4);
   - a loan is in scope at a step if it is reachable from where it was issued along edges where some origin it
     has flowed into is live, and no step in between assigned the local its place goes through (the kill);
   - a conflict is an access of an overlapping place while such a loan is in scope (E0911, E0910);
   - the return rule and E0923 are flows into, and between, the body's named origins.
3. **What stays in the evaluator**: origins in types and signatures, elision (O2), well-formedness (O1),
   `Escapable` and `Send` (E0909), the walls. These are type rules, not flow rules.

`tests/origins/model.yo` (1,453 lines) is already this solver over a toy language, with origins as bit sets: "The
model is not the compiler's checker and shares no code with it". The pass is the model run on real bodies.

Size, *judgment*: builder 4,000 to 5,000 lines, constraints and solver 3,000 to 4,000, against roughly 10,000 to
15,000 lines deleted when it takes over.

One open choice in step 1, to settle in the design doc: build the facts in the evaluator after each body (so
`yo check` reports the errors, and every body is covered), not from codegen's walk (which sees only reachable
instances and does not run under `check`). I recommend the first, with the cross-check below for codegen.

### First as a second opinion

Run the pass beside the present checker before it decides anything.

- A knob (`YO_BORROW_FACTS=1`) makes `yo check` print, per body instantiation, the pass's verdict beside the
  checker's.
- **Gate before CI trusts it:** on the 893 files of `tests/origins/unsound`, the 152 corpus rows and the 75 rustc
  twins, the pass's verdict equals the row's `expect`. Then three verdicts exist per program: checker, pass,
  rustc.
- **The nightly job** runs both over `./src`, `./std`, the language tests and the generator's programs (G-D).
  Each disagreement gets a row in a ledger with one of four kinds:
  - *the checker accepts, the pass rejects*: a candidate hole. The G-B runner compiles it under the sanitizer.
    This is the direction that matters for claim (S);
  - *the checker rejects, the pass accepts*: precision the pass adds (`a2`, `a3`, `a7`, `e1` must land here), or a
    bug of the pass. A twin and, in the job only, a sanitizer run under the pass's verdict tell which;
  - *facts wrong*: the builder described a step the C does not make;
  - *design*: a rule the two read differently, sent for a verdict.
- **Cross-check with codegen (class C).** Under a second knob codegen prints where it emits each drop and where
  each temporary dies. The job compares that list with the facts' `drop` and `storage_dead` steps on the corpus. A
  difference is a bug in one of them. This is cheap and it is the first check of any kind on class C.

### Reuse beyond borrows

Five walks over the evaluated AST exist today, each re-deriving what a lowering emits: codegen (3.0 MB), the
verifier's `vc.yo` (0.49 MB), `effects/mutation-summary.yo` (0.20 MB), the await and suspension analyses, and the
checker. AGENTS.md's pitfalls list is mostly about keeping them in step ("a tree walk over evaluated code must
follow `ExprInfo.lowered_to`").

- **Drop elaboration.** All 11 class-C holes are a drop or a storage end that codegen decided by its own means. If
  codegen took its drop and storage-end points from the facts, the checker and the C would read one schedule.
- **Await slots.** "A temporary lent across an await is read from a dead C local" is liveness across a step. The
  solver computes that liveness.
- **The verifier and PROOF_KERNEL K4.** K4 keeps "the walk" and turns its obligations into Lean propositions. A
  body as steps over explicit places is the form a VC generator wants, and "`&` means unchanged" is what it
  assumes of this checker.

*Judgment*: design the facts so that their ids (local, place, step) can become that shared form later, and do not
make the first version wait for it. Moving codegen onto a shared IR is a rewrite of months, and its case should be
made from the second opinion's data, not from this audit.

## 3. Polonius: whole, parts, or neither (question 3)

**Not whole.** Polonius alpha is, in the Rust blog's words (2026-08-04), "a new formulation of a Polonius-style
borrow checker" that "required minimal rearchitecture of the existing NLL implementation". It is a change inside
rustc's region inference over MIR. Yo has neither. There is nothing to port. The older Datalog engine is not
needed either: `LOGIC_PROGRAMMING_ADOPTION_CANDIDATES.md` already closed that.

**The parts, by name:**

| Part | Status in Yo | Ruling |
| --- | --- | --- |
| Loans as the contents of an origin | has it (the design's choice since decision 43) | keep; it is the pass's domain |
| A loan is live where an origin holding it is live | has it, over text intervals | keep the rule, compute it over steps |
| Subset relations that hold from a point | has it, by copying sets | keep: the pass must record a flow *at its step*. A pass with NLL's one-region-per-variable rule would newly reject `a4`, `pc3`, `pc4`, `a5` and `e2` |
| Kill on assignment | missing for initializer loans and re-points | add with the pass (this is NLL's, not Polonius's) |
| Lazy, per-loan reachability | not applicable today | adopt from Rattle: "Each loan is first checked as if every flow held at every step, which is fast. Only a loan that fails is followed path by path" |
| Work in proportion to the borrows | partly (`loans_active` gate) | adopt from Rattle: no facts for a local that "holds no loan and can't be lent"; liveness "only for a local that holds a loan" |
| Nothing recurses | no: class W | adopt |
| Full input and output facts, Datalog | no | do not adopt |

**What a user gains in accepted programs.** Nothing from Polonius: those programs are accepted today. The gain is
from the two NLL pieces Yo lacks:

```yo ignore
// a2: accepted when the arms are written in the other order; E0911 as written.
r := &mut x;
if(c, { x = i32(3); }, { r.* = i32(2); });

// a3: nothing points at `a` after the re-point; E0911 today.
mut(r) := &a;
r = &b;
a = i32(5);

// e1: the loop cursor; E0911 today, and P1b-2 has no design.
while(cur.next.is_some(), {
  cur = step(cur);
});
```

With kills, `e1` needs no new rule: assigning `cur` ends the loans that go through the old `cur`. That is how rustc
accepts it. P1b-2 can be designed on the pass instead of on the look-ahead. The blog's `while let` form of the
cursor is rejected by Polonius alpha too; Yo's recursive form (`e2`) is accepted today.

**What a model writing Yo gains.** A model writes the shapes it learned from Rust. Each of `a2`, `a3`, `a7` and
`e1` is a shape rustc accepts and Yo refuses, so each costs a repair round, and `a2` and `a7` refuse for a reason
no manual can state ("swap your arms"). The larger gain is not acceptance. A model cannot avoid a hole it cannot
see, so for programs written entirely by models the checker's soundness is the product. That is claim (S).

## 4. Performance (question 4)

- **Today.** `EVALUATOR_PERFORMANCE.md` §2.1: "Memory-safety and borrow checks 3.9%" of the samples of
  `check src/main.yo`, and 9.7% of its allocation calls. The 18.2% of "the static-origin-marks walk" is type
  identity inside the CTFE memo (16.3% of it), not loan solving. So a checker that cost nothing would save under
  4% of the time.
- **Polonius is not faster than NLL.** The blog: "Polonius Alpha currently does strictly equal or more work
  compared to NLL"; among the top 10,000 crates "relatively few 'significant' regressions" at a 1% threshold;
  outside them "the worst case we've seen is a 2-3x regression". It reports no memory figures.
- **NLL's own cost**, from memory and not re-read today: borrow checking on MIR is a single-digit to low
  double-digit share of a `cargo check`, with large generated functions as the outliers. Treat the number as
  unverified; the order of magnitude is what matters.
- **Estimate for Yo**, *judgment*, to be measured at step B1: building facts is one more walk of a finished body
  that reads `ExprInfo` by id, with no CTFE and no specialization, and the solver is near linear with bit sets.
  As a second opinion it adds 3% to 6% to `yo check` and little memory (the tables are per body and reused, as
  Rattle's `Scratch` "keeps its memory from one function to the next, and nothing else"). After it takes over,
  the net is about zero: 3.9% leaves and about as much comes in. Gate: at most 5% on `check ./src` while both run.

**What would really make the checker, and `check`, faster:**

1. Memoize the origin walks over types by type id. `a-struct-chain-holding-a-borrow-checks-in-time-exponential-in-
   its-depth` measures 199 s at 13 levels against 10 s without the borrow. This is the only borrow-side item with
   a large factor.
2. Interned ids for places and origins. Today a place carries its text and a token, identity is a string compare
   of name and module path (`_lb_same_decl`), and a `LocalBorrowInfo` with three lists is cloned per conflicting
   access. `n2-k1-and-p-3-views-raise-the-check-allocation-count-by-12-percent` is this cost showing.
3. Check a generic body once per definition, not once per type instantiation. Specialization is 23.3% of the
   samples. v0.3.1 already plans "std's generic bodies are checked uninstantiated"; a facts pass is the natural
   place for the borrow half of that.
4. No facts for a body that holds no loan.
5. Outside the checker, where the time is: the CTFE memo's comparison (25.8%), specialization (23.3%), trait
   resolution (9.4%). Those are `EVALUATOR_PERFORMANCE.md`'s own items and none is touched by this audit.

## 5. The plan (question 5)

| Step | What | Size (*judgment*) | Gate | Release |
| --- | --- | --- | --- | --- |
| A0 | Correct P16; add the nine ledger rows of §1 with their twins | half a day, tests and docs | `origins-diff-rustc.sh` green | v0.2.93 |
| A1 | Close the open S1s of classes L, F, W and I by **walls that fail closed**, not by new rules in the look-ahead or the replay | already in the lanes | G-B rows | v0.2.93 to v0.3.0 |
| B0 | The design doc: the facts, the lowering of each node kind, the solver's rules, the two ledgers; a `DECISIONS.tsv` row | 2 days, docs | adviser's verdict | v0.2.94, beside the freeze |
| B1 | The builder, behind a knob, no verdicts | 4,000 to 5,000 lines, one lane-week | every body of `./src`, `./std` and `tests/origins` lowers (an unknown node kind aborts); at most 5% on `check ./src` | v0.3.1 |
| B2 | The solver | 3,000 to 4,000 lines, one lane-week | its verdict equals `expect` on the 893 unsound files, the 152 corpus rows and the 75 twins | v0.3.1 |
| B3 | The nightly second opinion and the drop cross-check | 3 days, CI and scripts | 14 nights; every disagreement has a ledger row; no open row of kind "the checker accepts, the pass rejects" | v0.3.1, then permanent |
| B4 | The pass decides; the tables, the look-ahead, the replay and the pins are deleted; kills and step liveness arrive; P1b-2 is designed on it | one to two lane-weeks, a net deletion | G-A, G-B, G-C, G-D green; `a2`, `a3`, `a7`, `e1` accepted; the Polonius rows still accepted | the first release of theme "Rust-parity borrows" (after v0.3.3) |
| B5 | Codegen's drops, the await slots, the mutation summary and K4's walk read the same form | months | its own decision, from B3's data | not scheduled |

**How it fits.** v0.3.1's theme is "Sound, and nothing assumed silently", with "a nightly job [that] compiles
generated safe programs under the sanitizers". B3 is that job's second instrument: the generator finds programs,
the sanitizer and the pass judge them independently. Claim (S) then rests on three things that do not share code:
the checker, the pass, and the sanitizer run. Theme 1 (Rust-parity borrows) starts with B4, because P1b-2, the
rest of P2 and P4, P5 and N2c to N2e each add sinks, and on the pass a sink is an `assign`.

**What to stop doing.**

- Stop opening accepted surface for origins (the rest of N2, P1b-2, P4, P5, P6, P7) until B3 runs. VERDICTS-58
  said this on 2026-11-12 for the same reason, and the N2 merges of 2026-12-21 produced the wave of §2.
- Stop adding rules to `local_borrow_range_of`, the loop replay and the pin tables. B4 deletes them. A hole there
  gets a wall.
- Stop reading G-E's count of 0 as "complete". It counts origins never computed. Keep it as a regression gate.
- Stop writing bounded walks that return what they have. This is already filed.
- Stop saying "basically NLL", in the docs and the pack too. The true sentence is short: origins are sets of
  loans, as in Polonius; liveness is by last use.
- Do not port Polonius alpha, and do not build a Datalog engine.

**What would change my mind.**

- B2's gate fails for a structural reason: the facts cannot express a rule the design has (the `Rc` handle
  entries of O9, the cell-lent `shared_loan`, the capture rules). Then the pass is NLL-with-holes and the design
  doc must be redone before any code.
- The builder needs more than about 8,000 lines, or keeps disagreeing with codegen on where temporaries die.
  Then the facts should come from codegen's own emission points, and `check` runs that walk without emitting.
- B3 runs 14 nights and finds **no** hole the checker missed, while the generator and the re-probe also find
  none. Then the present checker has converged, B4 loses its soundness argument and stands only on `a2`, `a3`,
  `a7`, `e1` and the deletion. I would still do it, later.
- The pass costs more than 10% of `check ./src`. Then it stays a CI job and never becomes the decider.

**The one decision that is the maintainer's alone:** what v0.3.1's notes may say. The roadmap gates (S) on "every
S1 open at v0.3.0 is closed, and each one the re-probe finds". I recommend adding "and the second opinion has run
14 nights with no unclassified disagreement", and saying "(S) pending the second opinion" if B3 is late. That is a
sentence about the product, so it is not mine to rule. Everything else above is a design matter under the standing
"do what the adviser recommends".

## 6. What Rattle and the Rust blog actually say (read today, as data)

- Rattle's README: "our borrow checker follows Polonius". Its `rattle/compiler/borrowck/README.md` (commit
  `3237c149`, 2026-12-17) gives the how: the two walks quoted in §2; "A loan is alive where an origin that it
  flows to is live" (`src/loans.rt`); a flow is `from`, `to` and the `step` it happens at (`src/origins.rt`);
  liveness "is computed only for a local that holds a loan"; "Nothing recurses"; and "It isn't trusted: a mistake
  here costs a good program or a missing proof, never a false theorem", because a kernel checks what it produces.
  Yo has no such kernel behind its checker until K4 at the earliest, so in Yo a mistake costs a use-after-free.
  That is the reason for the second opinion.
- Rust blog, 2026-08-04: the quotes of §3 and §4; it accepts the `reborrow` and `get_mut_or_default` examples
  (`pol/pc4` and `a5` here); it still rejects a `while let` walk over `Option<Box<X>>`; "there are no known
  remaining issues with the subset coined Polonius Alpha that we intend to stabilize"; nightly now,
  stabilization aimed "prior to the end of the year". I read the post through a summarizing fetch, so the quotes
  are as that tool returned them.

## 7. Bugs found (none filed; none unsound)

**N1 (S2, new). `try` over a `Result` or `Option` whose payload is a reference is E0926, and the message names a
compiler-internal binding.** v0.2.91. `xs.get(0)?` is one of the commonest lines a model writes.

```yo ignore
len0 :: (fn(xs : &ArrayList(String)) -> Option(usize))({
  r := try(xs.get(usize(0)));
  .Some(r.len())
});
```

```text
error[E0926]: `__yo_try_v_0` is a reference (`&String`): reading the value it refers to is spelled `__yo_try_v_0.*`
```

Cause, read: `try` is lowered to the text `match(s, .Some(__yo_try_v_K) => __yo_try_v_K, …)`
(`src/evaluator/builtins/try.yo:436`, `:512`), and the arm's tail is a bare read of a reference binding, which the
read rule refuses. The typed form `(r : &String) = try(…)` and the receiver form `try(…).len()` fail the same way
(`probes/c1b-try-option-ref.yo`, `c1-try-result-ref.yo`). The lowering text is the same on develop; not run there.
It is one more "each lowering re-derives a rule" case.

**N2 (S2, new). A reference read out of a tuple by position is read as its referent.** v0.2.91.

```yo ignore
t := (s.as_str(), i32(1));
r := t.0; // E0619: `str` is not `Sized`
(q : &str) = t.0; // E0601: expected &str, given str
```

`probes/c3-tuple-field.yo`, `c3b-tuple-field-typed.yo`. P1b-1b says a reference field's read copies the `&T`; the
positional form does not. Not found in `issues/` by grep; not run on develop.

**N3 (known on a lane).** `pick :: (fn(generic(p : Origin), a : Option(&(str, p)), b : &(str, p)) -> &(str, p))`
with `match(a, .Some(x) => x, .None => b)` is E0912 (`probes/c4b-pick-spelled.yo`). Lane `binding-ranges` and
`deref-store-root` carry `a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have`, which is this
rule's unsound side.

**Documentation.** P16 and the ledger (§1). `repoint-call-mut-self-derived` is called "a recorded divergence from
Rust" in the P1b-2 row and has no ledger row.

## 8. Not verified

- No program was compiled or run. Every "sound" and every "use-after-free by reading" is unverified by a
  sanitizer.
- Probes ran on v0.2.91, not on develop. Develop has two more checker fixes (#2616, #2625) and the lanes have
  more. A verdict of §1 may differ there; the mechanism of §1 was read on develop.
- The classing of §2 is from the issues' own root-cause sections, not from re-deriving each bug. Three say "not
  traced". Class S is the coordinator's report.
- "About 18 of 28 could not have been written" is a claim about a pass that does not exist.
- The size and time estimates of §4 and §5 are judgment. The NLL share of `cargo check` is from memory.
- The two-phase extension, the `&mut` capture returned from an `FnMut` body, `may_dangle` for std containers and
  the cell-lent `shared_loan` were read, not probed.
- Rattle's `src/loans/paths.rt` and its `specs/` did not come down with the sparse clone; "followed path by
  path" is from its README and from `loans.rt`'s imports.
- I did not search for a multi-iteration loop chain that defeats the replay beyond reasoning that the freshest
  loan always has a holder at most one back edge away. That is an argument, not a proof, and it is the kind of
  argument the fixpoint makes unnecessary.
