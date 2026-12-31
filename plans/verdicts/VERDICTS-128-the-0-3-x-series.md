# VERDICTS-128 — the 0.3.x series: no v0.4.x, the correctness of a model-written program as its main theme, the order of work after v0.3.0, and the rule for a breaking change inside it (Fable 5.2, 2026-12-22)

> **Amended 2026-12-25 by the maintainer**: "lets not freeze the language. We should never freeze". The rule for
> a breaking change below holds for every release, v0.2.x included (`AGENTS.never-freeze`).

> **Amended 2026-12-29 by the maintainer**: "For v0.3.x roadmap, lets make the proof related work the highest
> priority, then the compilation performance, after that the correctness and other aspects". This replaces rulings 2
> and 3 (the firm releases built on the audit's steps, the kernel track beside them, the three ranks). The items are
> the same; [`SERIES_0_3`](../backlog/SERIES_0_3.md) has them in the new order (`SERIES_0_3.order`).
> The same day they asked for K6, S6d and S7 to have releases, which this record had refused them: they are v0.3.4,
> v0.3.5 and v0.3.8, as targets behind their gates (`SERIES_0_3.k6-s6d-s7`).

Status: **Proposed 2026-12-22 by the roadmap planner (Fable 5.2), at the coordinator's request, on the maintainer's three instructions below. "No v0.4.x" and the main theme are the maintainer's and are decided. The order of the releases, the rule for a breaking change, the choices between the audit and the S6c ruling, and the list of what is left out are this record's, and are the maintainer's to overturn ("Choices the maintainer may want to overturn"). Nine questions of the verification audit are the maintainer's alone (Q1 to Q9 below); the plan follows the audit's recommendation for each and marks the item "pending Q*n*".** The plan itself is [`plans/ROADMAP.md`](../ROADMAP.md), "After v0.3.0: the 0.3.x series"; the registry rows are `VERDICTS-128.0-3-x-only` and `VERDICTS-128.breaking-changes-in-0-3-x` in `plans/DECISIONS.tsv`. The number 129 is held by the S6c ruling of the same day (VERDICTS-129), which its lane checks in.

Fact base: `origin/develop` `3a4b8df9ab`, read only. Every file of `plans/backlog/` was checked item by item against that tree (the backlog cleanup of the same day, which this plan is built on). Two documents outside the tree are inputs: the S6c ruling (`~/Workspace/Yo-wt/v0273/fable/VERDICTS-S6C-2026-12-22.md`, adopted, to be checked in as VERDICTS-129) and the verification audit (`~/Workspace/Yo-wt/v0273/fable/VERIFICATION-AUDIT-2026-12-22.md`, Fable 5.2, an audit that decides nothing; the coordinator reproduced its main measurement). Counts are from the tree or from those two on 2026-12-22. Nothing was built or run by this record. *Judgment* marks an assessment.

## The instructions

The maintainer, 2026-12-22, verbatim:

> Can we also start planning the roadmap for the future v0.3.x? I suggest we take things from backlog for v0.3.x. Lets not consider having v0.4.x

> Please let the agent working on v0.3.x plan know that some backlog could be incorrect or outdated. So please also help clean up the backlogs

> The goal is to guarantee the correctness of program written by LLm

The coordinator's reading of the third, which this record follows: that goal is the main theme of the series, not one item among many.

## Ruling

1. **Every future item is in a v0.3.x release, in the unscheduled list, or closed.** Nothing is assigned to v0.4.x or to any later series. The patch number counts up, as 0.2's did to v0.2.94. What the plans gave to v0.4.0 and later moves as follows:

   | It said | Where | Now |
   | --- | --- | --- |
   | "v0.4.0's theme is no libc" | ROADMAP, POST_VBD_PLAN §4 | the fifth ordered theme of 0.3.x, after v0.3.3; its two std-only phases (P3, P7) are in v0.3.1 and v0.3.2 because they close four open S2s |
   | Erase by default at v0.4.0, stage C "v0.4.x", stage D "v0.5.x on", S7 "about v0.6.0" | PROVED_BY_DEFAULT §9, DEFAULT_ON_VERIFICATION | no release: each waits for PROOF_KERNEL K6 and its own gates, as PROOF_KERNEL already ruled on 2026-12-19; erase by default is also question Q5 |
   | `src/`'s spec baseline holds only waivers "by v0.4.0" | DEFAULT_ON_VERIFICATION §2.4, PROVED_BY_DEFAULT §4 | no release, and not planned (Q4) |
   | Stage A4, "v0.4.0 and after" | AGENT_ONLY_POSITION §7 | after the agent-loop theme, on the thresholds it already names |
   | A slot "0.4", "0.4 or later", "0.5+" | LANGUAGE_FEATURE_CANDIDATES §8 and the catalogues of December 2026 | not a release: the item is unscheduled until ROADMAP names it |

2. **The main theme is the correctness of a program that a model wrote, and the firm releases are built on the audit's steps.** Each of v0.3.1, v0.3.2 and v0.3.3 adds one check that the author model did not write: what the package assumes, inputs nobody chose, the strength of the contract. Soundness of the compiler is the other half of v0.3.1, because the compiler is the largest part of what has to be trusted. The kernel track runs beside every release and has no date.

3. **Beside the theme the order is by three ranks**, each in its own lane: what lets a model write correct Yo in fewer rounds; then the compiler's own time and memory; then reach (targets, packages, no libc). Inside a rank, a started item goes before a new one, and an item with a decided design before one that needs a verdict. Six themes follow the firm releases in order, with no number and no date.

4. **A release's theme gates a sentence, not the cut.** ROADMAP's rule stands: a row is a target, not a gate. What a theme gates is the sentence the release notes may say, and each sentence has an acceptance test written before the work. A release cut without it leaves the rest of the theme to the next row.

5. **No release says "correct".** Until K6 a release may say a program is consistent with its stated contracts on every input that was tried, and stops where it is not. After K6 it may say a proved clause holds for every input, on every call that returns, for code the walk reaches. "Correct" needs a person who read the spec (Q1).

6. **A breaking change is allowed in 0.3.x, under a stated rule** (below).

## What the audit found, and where each step is placed

The audit's main correction: in Yo a proof does not close code against spec, it closes "if the call returns"; and from K0 to K6 the gap is not spec against intent, it is inputs. Its measurements, as it reports them: a linear search whose loop never advances is `ok` with 11 obligations proved, and hangs; `max_of(a, b)` with `ensures(r >= a)` that returns `i32.MAX` is `ok`; after K0 a `find` that returns 0 for every input passes `yo check` with one line, "2 clause(s) unchecked", because both clauses that say something use `forall` or `==>`; the tree has no generated input of any kind; 14 S1 are open and every false proof on record came from the walk, which the kernel will not check.

| Hole | What it is | What closes it | Where |
| --- | --- | --- | --- |
| H1, H4, H9 | A weak, body-copied or vacuous contract passes | Step 4: degenerate bodies and mutants against the contract | v0.3.3 |
| H2 | Only the author's tests run the asserts | Step 3: `yo test --props` | v0.3.2 |
| H3 | After K0 the strongest contract is the least checked | Step 2: every clause runs under `yo test` | v0.3.1 to v0.3.2 (pending Q3) |
| H5 | Non-termination, a stub and a trap satisfy a contract | A step budget under generated inputs (step 3); trap-freedom as an obligation at K6 | v0.3.2; the kernel track |
| H6 | The trusted base: the compiler, the walk, the encoder, the kernel | Claim (S) and step 5 (generated programs against the compiler); a proved function keeps its asserts under test | v0.3.1 and standing; the kernel track (pending Q5) |
| H7 | Evasion under a repair budget: an `assumed()`, a weakened clause, a deleted test | Step 1: the assumptions manifest and its ratchet | v0.3.1 |
| H8 | What no contract can say (what a program may not do) | The ambient report and a capability allow list per package (SG-1, SG-2) | the agent-loop and packages themes |
| intent | The spec does not say what was asked | Nothing mechanical. The spec page (RV-5) makes a person's review the size of the spec | v0.3.3 (the tool); Q1 (the reader) |

Step 6 (the eval of escaped bugs) is not scheduled: it calls models and its spend is not approved (Q8). Its seeded half is the acceptance test of steps 3 and 4. Step 7 is the kernel track, with K3 after K4 (Q6).

**The nine questions, and what the plan assumes for each.**

| | Question | The plan assumes | If the answer is the other one |
| --- | --- | --- | --- |
| Q1 | Does a person read the spec page? | Nothing: it decides the public sentence only | no row changes |
| Q2 | The order of v0.3.x | Steps 1 to 4 in v0.3.1 to v0.3.3, ahead of executors and beside async generators | swap as "Choices" 1 and 2 say |
| Q3 | Clauses run in test builds (amends SPEC_AND_PROOF §4) | Yes | step 2 is dropped; step 3 checks only the clauses that run today, and H3 stays open until K6 |
| Q4 | Stop the `src/` sweep; narrow std's to its exported API, each contract admitted with its strength number | Yes | std's sweep covers its 2,090 owing functions as VERDICTS-129 planned, and `src/`'s goes back to "before SELF_VERIFICATION M4" |
| Q5 | Erase by default is dropped as a goal; no setting removes a check under `yo test` | Yes | S6b returns to the kernel track as a default, after K6, on G1a, G1b and G2 |
| Q6 | K3 (Mathlib) after K4 | Yes (the coordinator's instruction) | K3 stays beside the freeze in v0.2.94's row |
| Q7 | `assumed()` only on a function that holds `unsafe(...)`, now | Listed as a breaking change waiting for a verdict | it stays at PROVED_BY_DEFAULT's stage C |
| Q8 | The eval's spend (about 100 USD, limit 150) | Not approved: the eval is not scheduled | it runs after step 4 and decides T3, the `weak` floor and the pack's protocol |
| Q9 | S6d's condition T3 gains the escaped-bug rate | Yes | T3 stays as VERDICTS-129 wrote it |

## Where the audit and the S6c ruling disagree, and the choice

The S6c ruling (VERDICTS-129, adopted the same day, before the audit) and the audit agree on the main point: a gate on the presence of a spec is not the default before K6. They differ in four places.

1. **The scope of std's contract sweep.** The ruling: the sweep starts in v0.3.1 over std's owing functions under the form rule (VERDICTS-104 counted 2,090, of which 1,372 exported and 718 private), and the run-time cost is measured on its first hot module. The audit: only the exported API, in order of use, each contract admitted with its strength number; private helpers are specified by their callers' tests. **Choice: the ruling's start, the audit's scope.** std's sweep starts in v0.3.1 on the exported API, with the cost measurement the ruling asks for, and the private helpers stay as baseline lines (pending Q4). The reason is the ruling's own: without the form rule "std's sweep writes about a thousand clauses of the shape `ensures(r == self._len)`, each asserted on every call in every user's build". The same argument applies to a helper's clause, and the lane's sample found 12 of 45 contracts restating the body.

2. **When a std contract is admitted.** The audit wants a strength number at admission; the tool that gives it is step 4, in v0.3.3. **Choice: write from v0.3.1, re-admit in v0.3.3.** Contracts written before the tool exists are measured when it lands, and a `weak` one is strengthened or removed. Waiting two releases would leave step 3's acceptance test without std contracts to run, and the ruling's cost measurement without a module.

3. **S6d's condition T2.** The ruling: std's baseline holds only waivers, at most 15% of std's owing functions. With the sweep narrowed, the private helpers stay in the baseline as debt, so T2 as written can never hold. **Choice: T2 is read over std's exported owing functions** (pending Q4): its baseline lines for exported functions are all waivers, at most 15% of them. The 15% limit and its meaning (above it, the residue is a class and is named first) are unchanged.

4. **S6d's condition T3, and what makes a clause count.** The ruling's T3 is the eval of VERDICTS-104 on the K6 binary: first-attempt pass falls by at most ten points, at most half the clauses are restated or trivial, a clause stops at least 3 of 12 seeded wrong bodies. The audit adds the escaped-bug rate (Q9) and observes that the last two criteria are what step 4 measures with no model. **Choice: T3 keeps its three criteria and gains the escaped-bug rate** (pending Q9); its second and third criteria are read from `yo test --strength` once that exists, so only the first and the new one need a model run. The ruling's own "what would change my mind" already allows T1 to be met by generated inputs if K6 slips past 2027; this plan does not use that, and notes that steps 2 and 3 are what it would rest on.

Two smaller points. The ruling's E0928 change says a quantifier, `==>` and a `logic` call have no run-time meaning; step 2 makes that "none outside a test build" (Q3), and an ordinary build is unchanged, so the ruling's rule for it stands. And the ruling counts the cost of a clause "until S6b"; if erase by default is dropped (Q5), that cost is permanent in ordinary builds, which is one more reason for the narrow sweep and for measuring the cost in v0.3.1.

## How the other items were ranked

**Soundness, in v0.3.1.** Fourteen S1 docs are open in `issues/` today (11 on 2026-12-23), ten of them filed on 2026-12-21 and 2026-12-22; `OWNERSHIP_BORROWING_ORIGINS_AUDIT` §3 still cites fifteen open docs; v0.3.0's row says claim (S) "only if the open S1s are closed, and that is not a gate". The audit counts the trusted base as the largest term in what a green build leaves unsaid. So the first release after v0.3.0 is the one whose sentence is claim (S), on the test `VALUES_AND_OWNERSHIP` §10 already defines: `scripts/test7.sh` passes and no S1 is open. TYPE_SYSTEM_SOUNDNESS's tail and the uninstantiated std bodies are in the same row because each is a place where `yo check` passes a program that is wrong. Step 5 is there because it is the only step that covers the emitted C, and it needs no design time from a lane.

**Fewer rounds, beside v0.3.2.** The evidence is TD-1 (AGENT_ONLY_POSITION §3): with the pack loaded, first attempts already pass 95% to 100%, so the gain left is in the repair loop and in the forms a model writes by reflex. The lane takes the items whose studies measured a failure and rated them *Adopt*: TD-2, FL-4, FL-5, RO17, RO14 with SK14, SK13 with UN18, SK3, N4, N8, RO22, UN26, SK5, and the three gaps filed as issues (N16, N5, N6). It has no sentence of its own, because its measure is a model run and none is approved.

**The compiler's time and memory, beside v0.3.3.** EVALUATOR_PERFORMANCE measured that a 12-line program's `yo check` is 73% std loading, and that EP12 would make it 2 to 2.5 times faster; that is the latency every user and every agent feels. `check ./src` and the self-build are what every lane on the box waits for. The lane takes the items with a decided direction (D3, D4) and a measured share, and leaves the long representation work (EP9, EP10) to start there and continue. The cleanup found that #2551 already landed EP1 (a) to (c), EP2 and part of EP3, and that §6's v0.2.92 row is not built; what is left of it is in v0.3.1.

**The kernel path.** K4 to K6 is "quarters" by PROOF_KERNEL's own estimate. A plan that gave it a release would invent a date. Everything that was scheduled behind a prover (S6d, stages B to E of PROVED_BY_DEFAULT, the SELF_VERIFICATION ladder) keeps its gate and loses its version. The audit's steps 2 to 4 are not thrown away at K6: PROVED_BY_DEFAULT's G1b and K5's own gate ("no assert of an `ok` function fires") need the same machinery.

**Reach.** No libc is twelve phases with nothing started, and the registry stages wait for packages by other people that do not exist. Both are placed last. The package boundary and the orphan rule are the exception inside reach: they must be decided before the first outside package, so "Packages" has a gate that reads "before one exists".

**The ordered themes.** Rust-parity borrows is first because a rejection of a program Rust accepts costs a model a round and because P6 and P7 are approved designs. The agent loop is second: FL-1 needs the fast-check work under it. Executors, fast programs, no libc and packages follow.

## The rule for a breaking change inside 0.3.x

The roadmap called v0.3.0 "the final 0.3 surface". With a v0.4 to come that sentence had a meaning: breaks wait for the next series. Without one it would mean either that the surface is frozen for good, or nothing. Three facts decide it:

- Yo has no user outside this repository and its example projects, and `AGENTS.no-compat-shims` already rules that a change lands in one PR with no window, alias or shim.
- Soundness work rejects programs that were accepted. Ten S1 docs were filed in the last two days, and each fix is a breaking change.
- The S6c ruling already plans a break after v0.3.0: S6d will fail a package with no baseline, repaired by one `yo fix` command. Step 1 of the audit plans another: a build fails when its assumptions file is stale.

So: **v0.3.0 starts the 0.3 surface and does not close it.** A change that rejects a program v0.3.0 accepts, or changes what it means, lands in a 0.3.x release when it has:

1. a `decided` row in `plans/DECISIONS.tsv`;
2. a `yo fix` migration where the rewrite is mechanical, and otherwise a coded diagnostic that names the repair;
3. the pack, both manuals and `yo explain` changed in the same PR;
4. a bullet under `### Breaking changes` in that release's notes.

The fix of an S1 needs only (4) and waits for nothing. An addition to the surface answers the three admission questions of AUSTRAL_ADOPTION_CANDIDATES §5.3 (AU16: what second way it adds, what the pack loses for it, which eval task shows its worth) and raises the surface baseline in the same PR. The rule is decided again when the first package or C consumer from outside exists. A compatibility promise, and the version number that would carry it, belong to that decision.

What this rule does not do: it sets no window in which breaks are batched. *Judgment:* batching protects a user who upgrades rarely, and there is none; it would delay soundness fixes for the sake of a number.

## What was left out, and why

The list is ROADMAP's "Not in 0.3.x". Four groups:

- **What the audit says to stop**: a sentence that calls a program correct with no reader; the contract sweep of `src/` and of std's private helpers (Q4); a gate on the presence of a spec; erase by default as a goal (Q5); a second model's review as a gate; prover-judged contract mutants before K6; proofs about interleavings; validated C.
- **Trigger-gated reach**: the public mirror, the index and `yo publish`; the package-manager channels; the stable C ABI; Linguist. Each plan names a trigger that needs outside users.
- **Surface with no evidence yet**: must-consume types, `defer`, error return traces, half-open ranges, `Secret(T)`, lock ranks, a static stack bound, a restricted `Io`. Each is an open question or an "investigate". The studies gave most of them the slot "0.4", which read as "after the freeze"; with no v0.4 the true statement is that they are unscheduled.
- **Research with no verdict**: the direct WebAssembly backend, composable effects beyond the error channel, the SICP edition, user derive, a threaded evaluator, a migrating executor.

The backlog cleanup closed what was done: GENERIC_CONTRACT_MODEL, GENERATORS, COROUTINES and ALLOCATION_FREE_ASYNC are in `plans/reference/`, and scoped projections (N13) left the list because the `entry` question found a library answer. STD_RUST_ALIGNMENT follows when P-5 lands.

## The contract as a person reads it (added 2026-12-22)

The maintainer asked whether `yo doc` should render a function's contract as readable text, "so human can better examine". Today it does not: on v0.2.91 the clauses appear only inside the one-line signature, the JSON carries them only inside that string, and `src/doc/` has no code that names a clause. The answer is yes, in four parts. It is not an answer to Q1: it builds the page Q1 asks about, and RV-5's trial (the maintainer reads the page for `std/collections` once) judges it.

- **CR-1, the contract section (v0.3.1; v0.2.94 may take it).** Under each function: Requires, Ensures and Decreases, one clause per line in its exact Yo text, each with a status word, and "no contract" where there is none. The words are the manifest's and come from the walk `yo audit` makes: *runs*, *cannot run* (S6c's class, with its reason), *assumed* (the function carries `assumed()`), and after K6 *proved*. The doc comment is headed as prose that nothing checks. `--format json` gets a `contract` object with the same fields. S6c's checker (v0.2.94) is what classifies a clause, so a status word printed earlier would be a second classifier; v0.2.93 could show the clause list only.
- **CR-2, the structure in words (v0.3.3, with the spec page). Not sentences.** A sentence from a template loses the parentheses Yo makes mandatory ("for every k, if A then B and C" has two readings, the clause has one), and fluent English makes a weak contract sound complete. So a clause that holds a quantifier, `==>` or `cond` gets its connective tree as an indented outline under the code line: the words are a fixed table (for every, there is, when, then, otherwise, and, or, not, at entry, the result) and every atom (a comparison, a call, an index) stays in Yo. A clause with no connective gets no outline, which would only repeat it. The outline is a function of the AST and nothing in it is model-written. The cost is the table and one tree walk. If the maintainer's read of `std/collections` finds it no better than the code, it is deleted.
- **CR-3, consequences (v0.3.3, finishing with step 4).** This is the part that helps a reader most. Under a contract: the degenerate bodies that also satisfy it ("also satisfied by a body that returns `usize(0)`"), up to three small inputs with the result the body gave, and one result the contract refuses (a killed mutant's). `yo doc` runs nothing: it reads the committed results that `yo test --strength` and `--props` write, and prints nothing where there are none.
- **CR-4, one renderer.** `yo doc` (HTML, Markdown, JSON) and `yo context --spec` call the same contract renderer, so the page a person audits and the API docs cannot disagree.

For `ArrayList.push` (`std/collections/array-list.yo`) the section would read as below. The layout and the status words are an illustration, not a format.

```text
Ensures
  self.len() == (old(self.len()) + usize(1))                                  runs
  forall(k : usize, (k < self.len()) ==> cond(...))                           runs in a test build
      for every k : usize
        when  k < self.len()
        then  when       k == (self.len() at entry)   then  self(k) == value
              otherwise                                     self(k) == (self.* at entry)(k)
Assumed: the function carries assumed()
```

How the rest reads. A `logic` function keeps its name in the clause and links to its own entry (signature, body, the first line of its doc comment). It is never expanded in place: the name is the vocabulary the author chose, and a recursive one has no expansion. The spec page lists the closure of those a package's exported contracts use (ANNEAL AN1). `old(e)` reads "`e` at entry" in the outline and stays `old(e)` in the code line. A named result `(r : T)` reads "the result `r`". zh-CN: the headings, the status words and the outline's table exist in both languages and follow `--lang` and `YO_LANG` (`src/cli-lang.yo`); clause text and doc comments are never translated. The `rust` fence in `yo doc`'s Markdown output is deliberate (GitHub highlights it; `src/doc/render-markdown.yo`) and is not changed by this.

## The borrow checker's second opinion (added 2026-12-22, VERDICTS-130)

The borrow-checker audit ([`VERDICTS-130`](VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md)) was accepted by the coordinator after this plan was written, and is placed as it asks.

- **Its steps.** A0 in v0.2.93 and B0 in v0.2.94 (in the rows of those releases since 2026-12-23), A1 through v0.3.0, B1 to B3 in v0.3.1's theme, B4 as the start of the theme "Rust-parity borrows", B5 not scheduled: it is a decision of its own, taken from B3's data, and nothing in this series waits for it.
- **The rule.** No new accepted origin surface until B3 runs (`VERDICTS-130.no-new-origin-surface-until-b3`). It moves P1b-2, P4 to P7, the rest of P2, the rest of N2 and Origin projection (#2404) behind B3. All of them were already in theme 1, after v0.3.3, so no firm row loses an item; what the rule changes is the weeks before v0.3.0, where the N2 lanes stop widening and close holes by walls.
- **Whether v0.3.1 holds it.** B1 and B2 are estimated at one lane-week each and B3 at three days, by the audit's own judgment. The rule frees lane A of every origin feature, which is the room. If the release is still too full, TYPE_SYSTEM_SOUNDNESS's tail (ArrayLen, Phase 6 step 4, trial fidelity) moves to v0.3.2 first, and NO_LIBC P3 after it. B1 to B3 do not move: they are the theme. Nothing goes to a v0.4.
- **B3's 14 nights are B4's gate, not v0.3.1's.** v0.3.1 ships when the job runs. Whether its notes may say (S) before the 14 nights are clean is the maintainer's and is open: `issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md`, with the audit's recommendation (the claim waits; the notes say "(S) pending the second opinion" if B3 is late). Ruling 5 above and the row's sentence keep their two conditions until then.
- **Step 5 and B3 are one job with two instruments.** The generator finds programs; the sanitizers and the pass judge them independently, and the drop cross-check is the first check of any kind on the 11 codegen holes of the audit's class C.

## Choices the maintainer may want to overturn

1. **Three releases of lane E go to checks that need no prover** (steps 1 to 4), ahead of anything that waits for the kernel. This is Q2. The audit's argument is that these checks are needed with or without a prover and that the window from K0 to K6 is long.
2. **Executors move back.** EX-3 had the target v0.3.2 to v0.3.4 and `global_io` v0.3.3. They are now the third ordered theme. To keep the old target, swap it with the *Fast check* lane of v0.3.3.
3. **Async generators stay first.** AG-1 keeps v0.3.1, as the maintainer decided on 2026-12-08, although it is a feature and v0.3.1's theme is soundness and the manifest. It is beside the theme and behind its own three gates.
4. **Claim (S) does not hold the cut of v0.3.1.** New S1s arrive daily, so a hard gate could hold the release without limit. The alternative is the maintainer's rule for v0.2.91, "slips nothing".
5. **std's contract sweep is narrowed to its exported API, and T2 is re-read for that**, against the S6c ruling as adopted (the section above; Q4).
6. **Fewer rounds has no sentence**, because its measure needs model spend. `main` returning a `Result` (SK5), `expect_panic`, `dbg` and `todo()` add surface there; each was rated *Adopt* by its study and none has a verdict of its own.
7. **Five breaking changes are listed as waiting for a verdict**, not scheduled: `T(x)` trapping, `Shl(Self)`, the call-result deref, label-only defaulted arguments, and `assumed()` only beside `unsafe(...)` (Q7).
8. **No libc is fifth of six.** It was the next series' headline. If a Zig-style hello-world matters more than the agent loop or executors, it moves up; its phases P0 to P2 are independent of everything above it.
9. **PROVEN_CORE has no row.** It is a decided goal with its own track, and its first rung needs no compiler change.
10. **A contract is not rendered as sentences** (CR-2). The outline with atoms left in Yo is the most this plan generates. If full sentences are wanted, they come from the same fixed table and stand beside the outline, never in place of the clause.

## What would change this plan

- **KS closes more than half of std's quantifier-free obligations with short terms, and K4 to K6 fit in one quarter.** Then step 4 could wait for the prover. Steps 1 to 3 stand either way (the audit's own condition).
- **The S1 count does not fall** across v0.3.1 and v0.3.2, or step 5's job finds more than people do. Then the checker's design is the item, as the 2026-11-11 audit was, and the lanes beside the theme wait.
- **An approved eval shows that a contract written with the body halves escaped bugs.** Then the sweep's reach grows again (Q4's other answer).
- **The census ends EP11 (b) or EP12** (fewer than half of the specializations qualify). Then *Fast check* is the representation work and takes more than one release.
- **KS decides under a quarter** of std's quantifier-free obligations. PROOF_KERNEL then puts a question to the maintainer, and the kernel track's order after K4 is that answer's.
- **An outside user appears.** The breaking-change rule is decided again, and *Packages* moves up.

## For v0.2.93, which this record does not edit

The cleanup and the audit found four things that belong before v0.3.0, and the `yo doc` question adds a fifth that may. These are proposals to the coordinator. Read again on 2026-12-23, after v0.2.92: the third is fixed (#2653, v0.2.93) and so is the last one's false sentence (PROOF_KERNEL K0, #2636); the first two have a v0.2.93 lane each.

- `io.state(&f)` is still in the prelude (`std/prelude.yo`, `state : __yo_io_state`) and in the manual, although ALLOCATION_FREE_ASYNC Q4 adopted its deletion (`JoinHandle.state()` stays). It is a surface deletion, so it is cheapest before v0.3.0.
- About a dozen Generation B steps of the SEED_VERSION_AUTOMATION ledger are already allowed by the v0.2.91 seed and were never run (the list is in the cleanup's record).
- A function with a run-time `ensures` whose body is only a `panic(...)` is rejected with E0901 on a hidden binding (the audit, §8; reproduced there on v0.2.91 and on the K0 lane's binary; not filed). A stub is the first thing a model writes.
- CR-1, the contract section of `yo doc`, is small and could land in v0.2.94 beside S6c's checker instead of v0.3.1 (the section above).
- The pack's contracts section says contracts "are proved by `yo check` and `yo build`", which is false from K0. The audit proposes a page, `yo context --doc CONTRACTS`, with a two-line pointer in the pack.

## What this record changed

`plans/ROADMAP.md` (the section, the v0.3.0 paragraph, three lane lines); status notes in the plans that named v0.4 or later (`POST_VBD_PLAN`, `PROVED_BY_DEFAULT`, `AGENT_ONLY_POSITION`, `NO_LIBC_BY_DEFAULT`, `USER_DEFINED_IO_EXECUTORS`, `LANGUAGE_FEATURE_CANDIDATES`, `EVALUATOR_PERFORMANCE`, `CODEGEN_PERFORMANCE` and the catalogues of December 2026) and in two question docs; a row in `plans/OLD_NAMES.md`; three rows in `plans/DECISIONS.tsv` and the reason of `DEFAULT_ON_VERIFICATION.D15`; one bullet each in `yo-design.instructions.md` and `release.instructions.md`. A fourth commit places the borrow-checker audit: it is committed as [`VERDICTS-130`](VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md), with a paragraph and three cells of ROADMAP, theme 1's first step, a DECISIONS row and an open question in `issues/questions/`. A third commit adds the contract rendering (CR-1 to CR-4): its section here, `AGENT_ONLY_POSITION` RV-5, two cells of ROADMAP and the third DECISIONS row. A second commit archives the verification studies whose solver half has no premise and carries their open items into `FORMAL_VERIFICATION` and `AGENT_ONLY_POSITION`. The rows v0.2.93 and v0.2.94 of ROADMAP gain only VERDICTS-130's steps A0, A1 and B0 (2026-12-23), and untouched is everything the S6c ruling gives to its own lane (the S6c and S6d rows of DEFAULT_ON_VERIFICATION, its DECISIONS rows, `PROOF_KERNEL.md`). The audit's steps have no plan document of their own yet: the first lane that starts one writes it, from the audit's §6. `docs/en-US` and `docs/zh-CN` name no release after v0.3.0 and needed no edit.
