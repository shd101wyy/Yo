# The agent-only position: a model writes, the machine checks, a model reviews

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Landed: DC-1 and DC-3 (#2383), RV-6 (#2387), TD-1 (#2395); RV-1 in part (the name baselines `std/spec-baseline.tsv` and `spec-baseline.tsv`; no ratchet on the counts). Every other row of §3 (DC-2, RV-2 to RV-5, SG-1 to SG-4, FL-1 to FL-5, TD-2, TD-3, DM-1 to DM-5) is not built. Two statements in §3.1 are old: S6a is not "planned for v0.2.90", it landed in v0.2.91; and `--strict` is deleted. The body is otherwise left as written.

**Status: Adopted 2026-12-09 (maintainer: the position and Q1–Q10 of §8 as recommended). Proposed by Fable the same day. Stage A1 (DC-1, DC-3, the RV-4 classification, the RV-6 audit, TD-1's run) starts in v0.2.87; DC-1 and DC-3 landed there (§3.2); §5's words land at v0.3.0's docs pass; A2–A4 are scheduled in §7.** Written at the maintainer's request of 2026-12-09: change Yo's position from "an LLM writes, a human reads and reviews" to "an LLM writes, an LLM reads and reviews, and no human is in the loop", and design the seven directions the coordinator proposed. This document keeps all seven, reorders them (§7), and overrules two sub-items: contracts required on every public function (§3.1) and ambient effects as types (§3.3). It schedules nothing and edits no ROADMAP row.

**Amended 2026-12-09 (maintainer, D11a).** The first of those two overrulings is reversed the day it was adopted: written specs are mandatory, for every function with a body ([`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) D11a and §2.4; mechanics and measurements in [`VERDICTS-104`](../verdicts/VERDICTS-104.md)). §3.1's ruling, recommendation 2, RV-1 to RV-3, FL-3, §7, Q2 and §9's first bullet are edited below; each says what it replaced.

Fact base: `origin/develop` `13eb199ee` (seed v0.2.85), read only. A count is a `grep` or `wc` on that tree on 2026-12-09 unless a source is named. Labels: **measured** (counted or read today), **cited** (another plan's number), *Judgment* (an assessment).

## 1. The position

Three sentences state today's position:

- `README.md:11`: "Written by models. Checked by the compiler. Read by people."
- `docs/about/en-US/PHILOSOPHY.md:14`: "LLM-friendly to write, human-friendly to read."
- `plans/ROADMAP.md:10`: "designed for the LLM era".

**Proposed.** Yo is designed for a loop with no person in it. A model writes, the toolchain checks, and a model reads what the toolchain reports. People set goals, rule on decisions and can audit anything. No change waits for a person to read it.

What follows from it:

- **The reader is a model with no memory of the session.** It reads a diff and the reports beside it. Whatever it needs must be in the file or one query away.
- **A model's review is advice. Only a mechanical check gates.** A second model shares the writer's blind spots, so the independent checks are the type checker, the solver, generated inputs, mutants and differential oracles (§3.1).
- **A green result says what it covered.** "A human learns to distrust a green light. A model reads green and moves on" ([`LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX`](../archive/LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX.md) §0, whose six "lies" were each "caught by a person who happened to look"). With no person looking, `vacuous`, `assumed`, `trivial` and a hollow test batch must fail or be counted.
- **One artifact stays written for people: the spec** (exported contracts, `logic` functions, laws). A drift from intent is the failure no tool catches.

What it does not mean:

- **Not a claim about today.** The verifier walks few functions (§2), so "the machine reviews" is a target. Every public sentence changes only when its gate holds (§5).
- **Not a terse or encoded language.** Source stays plain text a person can read (§4).
- **Not the end of human docs.** They stay in the repository (§6).

| # | Recommendation | Confidence |
| --- | --- | --- |
| 1 | Adopt the position as the design target; people audit the spec | 75% |
| 2 | Written specs are mandatory, for every function with a body (DEFAULT_ON_VERIFICATION D11a, maintainer 2026-12-09). *Replaces:* "stay graded (D11); add a ratchet, do not make them mandatory", 80% | 75% for D11a's mechanics |
| 3 | Code outside the verifier's subset is checked by contract-derived property tests and mutants, before any claim that review is mechanical | 75% |
| 4 | A decision registry with a `check` column, enforced in CI | 85% |
| 5 | Ambient effects are a checked report and a per-package allow list, not types; a panic is declared by a `requires` | 75% |
| 6 | A resident checker behind the one-shot commands, then `yo diff`, are the first build items | 70% |
| 7 | No grammar move without the surface audit; mainstream reflexes are met by coded diagnostics with unique repairs | 80% |
| 8 | The en-US manuals stay in the bundles; zh-CN parity moves from every PR to every release | 85%, 70% |
| 9 | Human readability stops being a target and stays a floor | 80% |
| 10 | The slogan becomes "Auditable by people", in the PR that changes PHILOSOPHY | 75% |

## 2. The facts that shape the plan

| Fact | Number | Label |
| --- | --- | --- |
| Models already write Yo correctly at task scale | 119 of 120 first-attempt passes in each arm, three model tiers, each run given only `yo context` and a guide of 183 or 303 words. Both failures were semantic (E0901 on a non-`Copy` value, a wrong answer) | cited: [`GENERATORS`](../reference/GENERATORS.md) §9, Stage E-a |
| The one syntactic failure on record | Haiku, E0003 (adjacent operators), 1 of 6 pilot runs | cited: the coordinator's `v97-probes/eval/pilot-results.txt` |
| What costs time is the loop, not the syntax | "the syntax errors were few and all of one kind"; the costs were false greens and the build loop | cited: [`LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX`](../archive/LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX.md) §0 |
| The loop | `yo check ./src` 261–284 s on one core (the coordinator reports about 700 s of CPU today and about 1 h for a stage-1 build); a resident `check --watch` re-checks a leaf edit in 2.75 s; one `tests/internal` file 4–7 min; a Tier 1 gate 30–45 min | cited: [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) §1, [`INCREMENTAL_COMPILATION`](../reference/INCREMENTAL_COMPILATION.md), `testing.instructions.md` |
| The verifier's reach | outside the subset: 175 of 179 functions in `std/string`, 78 of 78 in `std/fmt`, 52 of 52 in `src/parser.yo`; 0 solver queries on each | cited: [`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) §2.2 |
| Written contracts | std's non-test files: 9 `ensures(` lines, 7 `requires(`, 10 `assumed()`, against 4,418 `(fn(` sites; 2 std files carry a verify pragma (`array-list.yo`, `hash-map.yo`) | measured |
| A precondition in prose | 164 `///` lines in std say "panics"; 7 lines are a `requires` | measured |
| Goldens | 557 CLI cases, four recorded files each; two open issues are wrong or stale goldens (`issues/a-wrong-cli-golden-reached-develop-between-two-gates.md`, `issues/retired/five-cli-goldens-are-stale-against-the-current-compiler.md`) | measured |
| Decisions | about 350 numbered rows (`D7`, `G4`, `Q3` and the like) in `plans/`; 103 verdict files; 10 `scripts/check-*` scripts | measured |
| The surface a model must load | `pack/context.md` is 24,542 bytes of a 24,576 cap; the full syntax rules are 1,348 lines | measured |
| Two languages | `docs/en-US` 38 pages, 20,000 lines; `docs/zh-CN` 18,407 lines, held equal by a blocking gate (`scripts/check-docs.py`, `parity`); 911 source lines of Chinese text in 6 `src/` files | measured |

## 3. The directions

Each table row is one item: what it is, its cost (S: days, M: one or two lane-weeks, L: a campaign), the plans it depends on, and the measurement that decides it.

### 3.1 Review moves into the machine (RV)

**Today.**

- Verification is opt-in per module. Report by default (S6a) is planned for v0.2.90 behind G3, G5 and G6. Erase by default (S6b) is out of 0.3 ([`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) D7, §4).
- **Written specs were ruled on the day before this plan: graded, not mandatory** (D11, 2026-12-08, `issues/fixed/2026-12-08-should-every-function-carry-a-written-spec.md`). An exported function with no `ensures` is `unspecified`, an `ensures` that holds for any body is `trivial`, and `--strict` denies both. **Superseded 2026-12-09 by D11a:** every function with a body owes a spec, and both are errors by default.
- G4 (the subset covers real code) is unmet and has no number yet (§2).
- A mutation gate is planned over `src/verifier` only ([`SELF_VERIFICATION`](SELF_VERIFICATION.md)). The tree has no property testing. One differential oracle exists: the borrow checker against rustc (`scripts/origins-diff-rustc.sh`).
- A golden is approved by the model that recorded it (`AGENTS.md`: "read each GOLDEN-DIFF before `--record`").

**What counts as independent.** A check is independent of the writer when the writer did not also write its oracle in the same change. The type checker, the solver, a differential oracle, generated inputs and mutants qualify. A test or a golden written with the code does not, and is trusted only as far as mutants show it can fail.

**Ruling on "contracts are required": yes, on every function with a body (D11a; maintainer, 2026-12-09).** *It replaces this plan's ruling of the same morning:* "no; keep D11. Its reason is stronger with no person in the loop: 'a rule a model can meet with `ensures(true)` measures compliance, not correctness', and where the subset cannot state the property a mandatory rule produces `assumed()`, a trusted claim every caller builds on."

What changed (VERDICTS-104):

- **The position itself.** D11 asked for a spec "where it changes an outcome". That is a judgment made case by case, and §1 removes the person who made it. A count nobody must lower does not fall.
- **The trusted-claim argument was wrong for runnable clauses.** Measured: an `ensures` on a body the solver cannot walk is an assert at every return, and a caller whose proof used a false one stops inside the callee. Only a clause that cannot run is trusted, and D11a does not count it as a spec.
- **The verifier needs a helper's contract.** A contracted callee is used through its contract only, and an uncontracted one that is not transparent puts its caller outside the subset: the first obstacle for 375 of the 2,035 std functions outside it.

What D11a does not answer, and RV-2 and RV-3 must:

- **The `trivial` probe and RV-3a reach code inside the subset,** which is 4.7% of the std functions the verifier walks. Outside it only tests run the asserts until RV-2 exists.
- **A contract written from the body restates the body** and kills every mutant by construction. It is still the callee's meaning to its callers, a check on the next change, and RV-2's oracle. It is not evidence of intent.
- **A spec written with the code shares its blind spot.** No rule can check that the spec was written first. `yo diff` classes a change that edits a function's contract and body together (FL-3), and a sweep writes each contract without the body in context.

A written contract is already an executable oracle. In `runtime` mode this `ensures` is an assert at every return, so generated inputs test it whether or not the solver can prove it:

```yo
{ ArrayList } :: import("std/collections/array-list");

/// The position of the first `x` in `xs`, or `xs.len()` when there is none.
find :: (fn(xs : &ArrayList(i32), x : i32, ensures(r <= xs.len())) -> (r : usize))({
  mut(i) := usize(0);
  while((i < xs.len()) && (xs(i) != x), {
    i = (i + usize(1));
  });
  i
});
export(find);
```

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **RV-1** A ratchet on the verify summary | A package keeps a baseline. For `unspecified` it is D11a's list of function names, which may only shrink, and it lands with S6a. For `assumed`, `runtime-checked`, `unproven`, `unprobed`, `restated`, vacuous and waivers it is a count: `yo build` fails when one grows and the baseline was not edited in the same change. *Amended 2026-12-11 (DEFAULT_ON_VERIFICATION D14 and D15, [`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md)):* it also counts functions that are not `ok` (a package's count may not rise, and a package that reaches 0 stays there), unsafe functions per module (a module the file does not list has 0, so a module's first `unsafe(...)` needs an edit: VERDICTS-112), unproved `requires` at call sites (the `unwrap` sites among them), `assumed()` clauses and `brittle` queries. It read "the number of modules with the strict pragma is counted the other way and may not fall"; the strict pragma is deleted at S6a. The baseline edit is one line that `yo diff` (FL-3) shows | S | S6a's JSON counts | Policy. Measure the false-failure rate on one release of `std/` |
| **RV-2** `yo test --props` | For every function with a `requires` or `ensures`, whatever its verify outcome: generate inputs by type, keep those that meet `requires`, run, and let the `ensures` assert. It reaches exactly what the solver does not: `assumed()` bodies and functions outside the subset. Generators for integers, `bool`, arrays, `String`, `ArrayList` and structs and enums of them are built into the runner by type reflection. Any other type writes an impl; no new derive (REMOVE_MACROS D7). **This row owns the design** (2027-01-01, VERDICTS-142 §B6), and takes in BLOOD's BL3 and BL4: a run draws from a recorded tape of choices, where choice 0 is the simplest; shrinking edits the tape and never a value, so no type needs a shrinker; a failure prints a token that replays it, and its smallest case is appended to a regression file as a Yo test; a function for which no input met `requires` is a failure, not a pass | M–L. **The first A3 item under D11a:** it is the only check on the quality of a contract outside the subset | [`EXTENSIBLE_DERIVE`](EXTENSIBLE_DERIVE.md) RF-1b (`Type.build`) for user types | Seeded contract violations in std's `assumed()` functions (10 `assumed()` lines) and the `tests/spec` valid fixtures: found per CPU-minute |
| **RV-3a** Contract mutants | For an `ok` function, mutate the body (swap a comparison, a constant by one, drop a statement or an arm) and re-verify that function alone. A mutant that still proves marks the contract `weak`. D11's `trivial` probe is the mutant with the body dropped; this is the next one. Under D11a it skips a `restated` clause, which kills every mutant by construction, and reports a spec-transparent function whose mutants no caller's contract kills as `unobserved` | M | S2b, S4's per-function cache | The share of `ok` functions in `std/collections` and `tests/spec` with a surviving mutant |
| **RV-3b** Test mutants | `yo test --mutants <path>`: the same operators, run against the tests that name the function; survivors are listed. A report first, a ratchet later | L | FL-2; the operators from SELF_VERIFICATION's mutation gate | Mutation score on `std/collections`; the share of survivors that are equivalent mutants |
| **RV-4** An `expect` of the exit code and the diagnostic codes | *Demoted from M on 2026-12-09 by the A1 classification ([`AGENT_ONLY_A1_RESULTS`](../archive/AGENT_ONLY_A1_RESULTS.md) §1: 0 of 151 re-recorded cases changed an exit code or a diagnostic code, 26 of 31 span changes were churn).* A case gains an `expect` file that `--record` never writes: the exit code and the list of diagnostic codes, nothing else (no spans, no repair field). Bytes stay as the change detector. A re-record that changes an asserted field fails until `expect` is edited | S | `--error-format json` | Settled by the classification. Its one catch in the window is the case that printed `Type mismatch` beside `evaluator OK` with rc 0 (#2360) |
| **RV-5** The spec page | `yo context --spec <package>`: exported signatures with their contracts, the `logic` functions and laws they use, and the capability summary of §3.3, in a stable order. It is what a person audits and what `yo diff` reports first. No new syntax. How a contract is rendered, there and in `yo doc`: CR-1 to CR-4 below | S–M | [`YO_CONTEXT`](../reference/YO_CONTEXT.md), the `spec/` convention | The maintainer reads the page for `std/collections` once and says whether it states the intent |
| **RV-6** No green without coverage | Every gate prints what it covered and fails at zero: tests run against tests declared, obligations discharged against functions walked. The strict pragma (DEFAULT_ON_VERIFICATION D13, which deletes `yo verify --strict`), the hollow-batch gate and `vacuous` are the existing instances. *Amended at S6a (D14):* the strict pragma is deleted and so is `yo verify`'s `NothingProved` floor — a run whose functions are all `outside-subset` or vacuous exits 0; the floor left is `sum.total == 0` (the target holds no function at all) | S each | — | An audit of each `yo` subcommand's exit-0 paths |

#### RV-5: how a contract is rendered (2026-12-22, VERDICTS-128)

One renderer serves `yo doc` (HTML, Markdown, JSON) and `yo context --spec` (CR-4). The reasons are in [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md), "The contract as a person reads it".

| Item | What is shown | Release |
| --- | --- | --- |
| **CR-1** The contract section | Under each function: Requires, Ensures and Decreases, one clause per line in its exact Yo text, each with a status word (*runs*, *cannot run* with S6c's reason, *assumed*; *proved* after K6); "no contract" where there is none; the doc comment headed as prose that nothing checks. JSON gets a `contract` object with the same fields | v0.3.1 with `yo audit`, whose walk it shares; v0.2.94 may take it |
| **CR-2** The structure in words | For a clause with a quantifier, `==>` or `cond`: its connective tree as an indented outline under the code line. The words are a fixed table (for every, there is, when, then, otherwise, and, or, not, at entry, the result) in en-US and zh-CN; every atom stays in Yo. No sentences, and nothing a model wrote | v0.3.3 |
| **CR-3** Consequences | The degenerate bodies that also satisfy the contract, up to three small inputs with the result the body gave, and one result the contract refuses. Read from the committed results of `yo test --strength` and `--props`; `yo doc` runs nothing | v0.3.3, finishing with step 4 |

A `logic` function keeps its name in the clause and links to its own entry (signature, body, first line of its doc comment); it is not expanded in place. `old(e)` reads "`e` at entry" in the outline and stays `old(e)` in the code line. A named result `(r : T)` reads "the result `r`". Clause text and doc comments are never translated.

#### A1 results (2026-12-09)

Stage A1's two reading-only items and the TD-1 run took place in v0.2.87; the tables, the method and the caveats are in [`AGENT_ONLY_A1_RESULTS`](../archive/AGENT_ONLY_A1_RESULTS.md). None changed compiler behaviour.

- **RV-4's classification** (the last 30 PRs that re-recorded a CLI golden, 151 cases, #2273 to #2366): exit codes changed in **0** PRs and 0 cases; a diagnostic code changed in **0** existing cases (the `explain-list` catalogue gained or lost a code in 8 PRs, and 7 PR texts name it); spans changed in 31 cases in 17 PRs, **26 of them churn** (16 shifted with a line of `std/prelude.yo`, 10 moved with a fixture the PR edited) and 5 intended and named; no repair changed whether it applies. 18 of the 30 PRs re-recorded nothing but text, numbers, hashes or such spans. This is the finding §9 names for goldens: re-records almost never change a code or an exit code unannounced. **Verdict: RV-4 as written (an M-sized `expect` of exit code, codes and spans) is not worth M**: it would have fired zero times on the fields that carry meaning and 26 times on churn. Its one catch in the window, a recorded `Type mismatch` line beside `evaluator OK`, is what an `expect` holding rc and an empty code list gives. The coordinator accepted the verdict on 2026-12-09: RV-4 is now S-sized (rc plus the list of diagnostic codes, no spans, bytes kept as the change detector), and its table row says so.
- **RV-6's audit** (every subcommand's exit-0 paths, probed on a develop-built binary): **five subcommand families exit 0 over a run that covered nothing**, each filed as an issue (fixed in v0.2.87, see below). `yo test` (a directory with no test file, a non-`*.test.yo` file, an excluded-everything filter, a file with no test, a pattern that matches nothing, an empty shard, `yo build test` over an empty tree; S2: `issues/fixed/2026-12-09-yo-test-exits-0-when-it-ran-no-test.md`); `yo verify` ("no functions to verify" also under `--strict`, `--strict` over a run whose every `ok` is vacuous, `--verify-mode runtime`, and `yo check` with no solver; S2: `issues/fixed/2026-12-09-yo-verify-exits-0-when-it-proved-nothing.md`); `yo fmt --check` over a path with no `.yo` file (S3); `yo doc` and the `build.doc` step over an empty root (S3); `yo unsafe-report`, `yo public-safe-report` and `yo context --list --path` over an empty path (S3). `check`, `fix`, `effects` and `verify` already refuse an empty path and are the model. **Verdict: RV-6 is S each, as costed; the work is to give each gate a floor at zero and print "N of M".** **Fixed in v0.2.87 (lane `rv6`):** every family above except `yo check` with no solver (a design question for `DEFAULT_ON_VERIFICATION`) now exits non-zero with a message that says what matched nothing; the one empty run left at exit 0 is a `yo test --shard i/n` past the end of the file list, and `yo verify` prints `N of M functions covered`. One non-RV-6 bug turned up and is filed: `issues/fixed/2026-12-09-yo-test-prints-the-module-naming-warning-for-its-own-batch-file.md` (S3).
- **TD-1's surface audit** (2026-12-10, [`AGENT_ONLY_A1_RESULTS`](../archive/AGENT_ONLY_A1_RESULTS.md) §3; 29 items, 3 tiers, 3 arms, 5 samples each, 15.71 USD on v0.2.86): with the pack loaded the first attempt passes 97% (haiku), 95% (sonnet) and 100% (opus) of the items, every sample reaches 100% within three repairs, and no surface form crosses TD-3's thresholds (largest ceiling 3.4 points on haiku; E0003 0 items of 870, E0010 never). The 29 first-attempt failures with the pack are three reflexes with no unique repair: `if(c, x = v)` (E0601), `x.into(T)` (E0610) and `try(f(x))` as a tail. Without the pack the first attempt passes 0%, 30% and 39%, and function definition (E0008 on `-> T {`, 71.7 points on haiku, 37% of repair tokens) and struct and enum bodies cross the thresholds; E0003 is 33% of sonnet's items there. Three S3 diagnostics are filed. TD-3 is not decided here.

### 3.2 Decisions become checks (DC)

**Today.** A decision is a table row in a plan. Some are enforced: E0009, E0010 and E0011 are permanent diagnostics for retired or refused spellings, and `scripts/check-*` scripts run as guards in `test.yml` (Io guard rails, allocator tables, origin sinks, guard elision, the docs gates). Most are prose. The evidence is from today: FX1 was recommended and adopted as `derive(E, From(A, B))` while REMOVE_MACROS D7 (the derivable list is closed at seven) and RM-3 (`derive_rule` is deleted) said otherwise in another plan. VERDICTS-103 re-decided its form the same day (2026-12-09; in the coordinator's directory, not yet under `plans/verdicts/`).

*Judgment:* two different failures need two tools. A change to code that breaks a decision needs a failing check. A proposal that contradicts a decision cannot be compiled, so it needs retrieval: one place to ask "what is already decided about `derive`".

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **DC-1** The registry | `plans/DECISIONS.tsv`, one row per binding decision: id (`REMOVE_MACROS.D7`), status (decided, void, superseded by), subject tags (`derive`, `operators`, `capabilities`), the rule in one line, the doc anchor, and `check`: the test, script or diagnostic code that enforces it, or `none` with a reason. `scripts/check-decisions.sh` in `tree-hygiene` verifies that each `check` path exists and that the count of `none` rows did not grow | S, then backfill on touch (start with `reference/` language policy, VALUES_AND_OWNERSHIP §10, REMOVE_MACROS, DEFAULT_ON_VERIFICATION) | — | Replay the last ten verdicts that corrected a recommendation: does a tag query return the decision that was missed? |
| **DC-2** Pinned checks | A check that guards a decision names it in its failure: "the derivable list is closed by REMOVE_MACROS.D7; amend the decision first". First pins: the seven derivable traits, the operator token set, the ambient table against std's tags (SG-1) | S each | DC-1 | The count of `decided` rows with `check: none` |
| **DC-3** A proposal names what it touches | A plan or `issues/questions/` doc that proposes a change carries `Touches: <ids>`, and the script checks that the ids exist and are not void. `scripts/decisions-for.sh <tag>` prints the rows; an advisor's brief runs it first | S | DC-1 | The same replay as DC-1 |

A row, with tabs shown as ` | ` (the `check` column is an illustration):

```text
REMOVE_MACROS.D7 | decided | derive | The derivable list is closed: Copy, Clone, Eq, Hash, Ord, Default, Debug | plans/reference/REMOVE_MACROS.md (D7) | tests/derive.test.yo
```

`plans/` then holds the reasons, and the registry and its checks hold the rules.

**DC-1 and DC-3 as landed (v0.2.87).** `plans/DECISIONS.tsv` holds 162 rows. They are backfilled from the starting set: `reference/` language policy, VALUES_AND_OWNERSHIP §10's index and the verdicts its sections cite, REMOVE_MACROS D1–D15 with VERDICTS-99, DEFAULT_ON_VERIFICATION D1–D11, ERRORS_AS_VALUES, FX1 with VERDICTS-103, and AGENTS.md's "Design decisions" bullets. After the first replay they also take the binding rules of `.github/instructions/` (yo-design's naming table, error style, strings, hashing, indexing, allocators, safe-mode traps, parallelism D1–D8, std layout; yo-syntax's coded rules). 31 `decided` rows have `check: none`, the count in `plans/DECISIONS.none-baseline`. `scripts/check-decisions.sh` runs in `tree-hygiene` with its self-test; `scripts/decisions-for.sh <tag>…` prints the rows, and `--tags` lists the vocabulary.

The replay, over the last ten verdicts that corrected a recommendation (measured 2026-12-09):

| Verdict | It corrected | The decision that was missed | Query | Returned |
| --- | --- | --- | --- | --- |
| VERDICTS-103 | FX1's `derive(E, From(A, B))` | REMOVE_MACROS.D7, D6 | `derive` | yes |
| VERDICTS-102 | the trait name `AsPath` | `as_` is a free view and `to_` allocates (STD_API_AUDIT.D2-conversions) | `naming` | yes, second pass |
| VERDICTS-99 | M2's ten traits; RF-2 | VALUES_AND_OWNERSHIP.36: a `Copy` type needs `derive`, a written `Clone` beside it is rejected | `derive` | yes |
| VERDICTS-96 | VERDICTS-95's "keep" | none: the maintainer re-weighed | — | n/a |
| VERDICTS-95 | VERDICTS-94's "delete" | none: a new goal from the maintainer | — | n/a |
| VERDICTS-93 | VERDICTS-82 §3.1's by-value callback slot | VALUES_AND_OWNERSHIP.37 as VERDICTS-28 Q1 rewrote it | `closures` | yes |
| VERDICTS-92 | VERDICTS-91's `spec_fn` | the reserved builtin names (RESERVED_BUILTIN_NAMES.binders) | `naming` | yes, first pass |
| VERDICTS-89 | a lane's option 1 for a generic-resume `ctl` | the 2026-10-01 ruling that such a handler only diverges (EXCEPTION_HANDLER_RESUME.diverges, superseded since E-5b) | `handlers` | yes, second pass |
| VERDICTS-88 | a lane's bare `.V` sweep | none: a new rule (now a row) | — | n/a |
| VERDICTS-83 | a lane's scoped wait | none: a cost and seed argument | — | n/a |

Six of the ten missed a decision. Over those six, a tag query returns it:

- 3 of 6 (50%) from the starting set alone;
- 4 of 6 (67%) after the first pass, which added the reserved builtin names and VERDICTS-28;
- 6 of 6 now, after the second pass took the instruction files' rules and the superseded `issues/fixed/` ruling.

The two that the first pass missed were rulings kept outside `plans/`: a table in an instruction file and a decided question in `issues/fixed/`. Those places are part of the registry's source set from now on. The second pass's rows were written knowing which decisions the replay needed, so 6 of 6 measures coverage of these cases, not retrieval on unseen ones; the next correcting verdict is the real test.

### 3.3 What a function does is in its signature (SG)

**Today.** I/O, allocation in a chosen allocator, failure and user capabilities are parameters or results (`docs/en-US/CAPABILITIES.md`). `yo effects` reads exported signatures "without reading bodies" (`CAPABILITIES.md:30`). The ambient set is a closed table of twelve rows on branch `v0287/fx1-fx6` (not on develop): standard output, the environment, clocks, blocking sleep, the thread's generator, logging, the terminal, signal handlers, process facts, `exit` and `panic`, starting a thread, and the global allocator. A report over bodies is planned as "M, after 0.3" ([`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md) FX6 step 2). "No runtime error" is already every function's spec through the automatic obligations (D11).

**Ruling on "ambient effects become checked types": no. They become a checked report and an allow list.**

- **The library built on a requirements channel keeps these out of it.** Effect's `Clock`, `Console`, `Random`, `Tracer` and `ConfigProvider` leave `R` at `never`, with inference paying for the rest (EFFECT_TS §1.2, item 1). Yo has no effect inference: each ambient kind in a type is a parameter on every function between the use and `main` (§1.2, "Where it cuts against Yo").
- **Two rows would mark nearly every function:** `panic` with `assert`, and the global allocator.
- **The value design already types what a program wants to control:** a seeded `Rng`, an `Io` decorator, a clock behind a trait. The ambient set is what was judged not worth a value.
- **A model reviewer needs the fact checked and present where it reads,** not spelled in a parameter list. The API index and `yo diff` can show `ambient(env, clock)` beside the signature at no cost to any caller.

**Ruling on "panics are declared": by a `requires`, not by an effect.** A partial operation's declaration is its precondition. The first line below hides it in prose and the second states it where the solver, RV-2 and the caller all read it:

```yo
/// The quotient, rounded toward zero. PANICS when `d` is zero.
div_prose :: (fn(n : i32, d : i32) -> i32)(n / d);

/// The quotient, rounded toward zero.
div_checked :: (fn(n : i32, d : i32, requires(d != i32(0))) -> i32)(n / d);
export(div_prose, div_checked);
```

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **SG-1** The ambient report | FX6 step 2 as designed: kinds per function over bodies, from tags on std's leaf functions. The tags make the docs table a registry (DC-2) | M | FX6 step 1; the reach walk of `src/evaluator/effects/mutation-summary.yo` | FX6's own gate |
| **SG-2** An allow list, per package | `yo.toml`: a package, and each dependency, lists the ambient kinds it may use (default: all). `yo build` fails when the computed set is larger. It answers "what may this dependency do" in the build | M | SG-1; `yo.toml` ([`DEPENDENCY_MANAGEMENT`](../reference/DEPENDENCY_MANAGEMENT.md)) | After SG-1, a census: how many std and example packages would need more than `stdout` and `alloc` |
| **SG-3** Totality in the index | Per function, from S6a's report: proved free of runtime errors, guarded at N sites, or outside the subset; and whether it calls `panic` explicitly. Shown by `yo context` and `yo effects` | S | S6a | — |
| **SG-4** The summary in `yo context` | The index prints capabilities, ambient kinds and totality beside each signature, so a reader needs no body | S | SG-1, SG-3 | Tokens per query before and after |

A sketch of SG-2 (names are not final):

```toml
[capabilities]
ambient = ["stdout", "alloc"]

[dependencies.parser-lib]
ambient = ["alloc"]
```

### 3.4 The feedback loop over the syntax (FL)

**Today.** The measured costs are in §2. A resident checker exists (`yo check --watch`, the LSP), but an agent calls one-shot commands and pays the cold cost each time; reuse across processes is deferred behind the env-graph snapshot problem ([`INCREMENTAL_COMPILATION`](../reference/INCREMENTAL_COMPILATION.md)). Diagnostics are coded (about 106 codes), printable as JSON, explained offline, and `yo fix` applies a repair only when it is unique (`src/diagnostics.yo:601`). Nothing reports which behaviours a change altered; an emit diff is run by hand as evidence (REMOVE_MACROS D12). `yo mcp`, `yo gate` and repair tiers are unstarted ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md), "Toolchain ideas").

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **FL-1** A resident checker behind the one-shot commands | `yo check`, `yo test` and `yo verify` reach a per-project process that holds the evaluated state (the `--watch` machinery), so each call is an incremental query. State stays in one process, which avoids the snapshot problem. The same process serves `yo mcp` | M–L | INCREMENTAL_COMPILATION phases B and C; YO_CONTEXT D6 | Replay a recorded agent session's edits: median CPU and wall per check, cold against resident. Target: a leaf edit in `src/` under 5 s |
| **FL-2** Results keyed by function | Diagnostics, verify outcomes and "which tests reach this function" are stored per function. It makes RV-3b and test selection cheap | L | [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md), [`EVALUATOR_MEMORY_REDUCTION`](EVALUATOR_MEMORY_REDUCTION.md), S4 | FL-1's replay, per function |
| **FL-3** `yo diff <rev>` | Three mechanical layers, text and JSON. **API:** exported names, signatures, contracts, capability and ambient summary, unsafe surface, verify outcome. **Behaviour:** the functions whose normalized emitted C changed; a refactor claims the empty set. **Checks:** tests, goldens, `expect` files and baselines added, removed or re-recorded. Under D11a the API layer also classes a change that edits both the contract and the body of an existing function (`contract+body`): its body was not checked against a standing contract, so it is an intent change (Q6) | M (API), M (behaviour), S (checks) | `yo context`'s index, [`CHUNKED_C_EMISSION`](../reference/CHUNKED_C_EMISSION.md), RV-1, RV-4 | Twenty refactors with one seeded behaviour change each: a reviewing model's detection rate with the textual diff alone and with `yo diff` |
| **FL-4** Repair tiers | `unique`, `candidate`, `placeholder` on a repair. `yo fix` applies `unique`; JSON carries the rest. E0003 gains a candidate: the grouping C's precedence gives | S–M | [`ERROR_DIAGNOSTICS_OVERHAUL`](../reference/ERROR_DIAGNOSTICS_OVERHAUL.md) | The share of first-attempt diagnostics in eval logs that carry a repair |
| **FL-5** `yo gate` | One verdict for check, codegen and verify, naming the first failing stage | S | — | — |

A sketch of FL-3's text output (the entries are invented):

```text
$ yo diff origin/develop
api       std/collections/array-list: truncate  ensures added: self.len() <= n
api       std/fs/file: read_all                 ambient gained: env
behaviour 3 functions changed: ArrayList.truncate, ArrayList.clear, _shrink
checks    tests +2; goldens re-recorded 1 (text only); baseline unspecified 41 -> 40
```

The batch numbers belong to [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md), [`CODEGEN_MEMORY_REDUCTION`](CODEGEN_MEMORY_REDUCTION.md) and PARALLEL_COMPILATION; this plan adds no item to them. *Judgment:* for an agent the latency of one incremental query matters more than batch throughput, so FL-1 comes before any of them is finished.

### 3.5 Stay near the training distribution (TD)

**Today.** Yo's surface is far from Rust and TypeScript: a function is `name :: (fn(a : A) -> R)(body);`, control flow is calls, a generic type is a compile-time function. The evidence in §2 says this distance is not what fails at task scale once the pack is loaded. Its standing costs are the pack (about 6,000 tokens a session, at its cap) and weaker models (the E0003 failure). The tree already answers three things a model writes from habit with a permanent diagnostic instead of grammar: E0009 (a retired spelling), E0010 (`x += 1`) and E0011 (a macro signature, "a diagnostic for a thing models will try", REMOVE_MACROS D2). No data exists for a model with no pack, for tasks larger than a file, or for diagnostics by code across real sessions.

**Ruling: do not move the grammar on argument.** Measure, meet the reflex in the parser, and move a canonical form only on a measured residue.

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **TD-1** The surface audit | On the harness in `scripts/eval/generators/`: three arms (pack, no pack, pack with `yo fix` between attempts), three model tiers, tasks that exercise each row of the table below. Measures: first-attempt pass, repair rounds, output tokens, diagnostics by code. Output: the surface forms ranked by cost | S–M | BEND B4 (the evals corpus) | It is the measurement |
| **TD-2** Foreign spellings repaired | Each mainstream form a model writes by reflex gets a coded diagnostic with a `unique` repair to the Yo form: `fn f(a: A) -> R { … }`, `let` and `let mut`, `if c { … } else { … }`, `impl Tr for T { … }`, `Option<T>`, `match x { … }`, `return x;`, a `?` suffix. `yo fix` then turns a Rust-shaped file into Yo with no model tokens, and the language keeps one form | M | FL-4 | A corpus of Rust-shaped programs: the share that check clean after `yo fix` |
| **TD-3** Move a canonical form | Only where TD-1 shows a residue TD-2 cannot remove, the meaning is identical, and `yo fix` migrates the tree (340,150 lines in `src/`) | L each | TD-1, TD-2 | Thresholds set by the maintainer before TD-1 runs. *Judgment:* ten points of first-attempt pass on the weakest tier, or equal pass at 0.80 of the tokens |

| Form | Yo | Same meaning as the mainstream form? | Prior |
| --- | --- | --- | --- |
| Function definition | `f :: (fn(a : A) -> R)(body);` | Yes for a named function; the form also serves a function as a compile-time value | Measure first: the largest distance and the largest migration |
| Control flow as calls | `cond(c => a, true => b)`, `while(c, body)`, `return(v)` | Yes | TD-2 |
| Bindings | `::`, `:=`, `mut(x) :=` | Yes | TD-2 |
| Trait impl | `impl(T, Tr(m : …))` | Yes | TD-2 |
| Compound assignment | none (E0010) | Yes for scalars | A TD-3 candidate if E0010 ranks high |
| Generics | `generic(T : Type)`, `where(T <: Tr)`, `Option(i32)` | No: a type is a value | Keep |
| Typed literals | `i32(1)` | No: integer types never mix | Keep |
| Record and deref | `.{ x : 1 }`, `p.*` | `.{` is what separates a record from a block | Keep |
| No precedence | E0003 | No, and kept (§3.7) | Keep. FL-4's candidate repair removes the writing cost. I found no measurement in `plans/` that it helps models, so TD-1 reports E0003's rate |

### 3.6 Demoted and dropped (DM)

**Today.** The numbers are in §2. `yo context` serves the pack, the API index (`--list`, `<module> [name]`, `--search`) and the bundled manuals (`--doc`). Doc comments are free Markdown with no tags ([`DOC_TAGS_AND_IDE`](../reference/DOC_TAGS_AND_IDE.md)). `yo fmt` is canonical, and a few synonyms remain that it does not choose between: a two-arm `cond` and `if`, positional and curly variant patterns (`yo-syntax.instructions.md` says "Prefer the curly form"), `h.clone()` and `Rc.clone(h)`, `xs(i)` and `.index(i)`.

| Item | Proposal | Cost | Depends on | Decided by |
| --- | --- | --- | --- | --- |
| **DM-1** The primary docs are the pack, the index and `yo explain` | A change's documentation duty is those three first. The manuals are reference: their examples stay gated | S (rules text) | [`AGENT_KNOWLEDGE_CONSOLIDATION`](../reference/AGENT_KNOWLEDGE_CONSOLIDATION.md) D2 | — |
| **DM-2** zh-CN parity per release | The parity check runs at the release's docs pass and stops blocking each PR; the translation is regenerated then. `--lang zh-CN` and the bilingual registry do not change | S | `scripts/check-docs.py` | The share of PRs in one release that edit `docs/zh-CN` only to satisfy parity |
| **DM-3** Manuals answer by section | `yo context --doc NAME#section`, and `--search` over the manuals' headings, so a query returns a section and not a page (FORMAL_VERIFICATION is 1,163 lines) | S–M | YO_CONTEXT | Tokens returned per query in TD-1's logs |
| **DM-4** One way to write each construct | A census of synonyms; each is settled by `yo fmt` where the meaning is identical, or by a lint with a unique repair | S each | [`FMT_CALLEE_PREFIX_CANONICALIZATION`](../reference/FMT_CALLEE_PREFIX_CANONICALIZATION.md) | The count of synonym pairs before and after |
| **DM-5** Doc comments are a summary, contracts and fixed notes | The one-line summary stays (the index and `--search` read it). A sentence that restates a checkable fact becomes the fact: "PANICS when" a `requires`, a result bound an `ensures`. A lint flags "panics" in a doc comment of a function with no `requires` and no explicit `panic`. On touch, not a sweep | M | SG-3 | How many of std's 164 "panics" lines can be a `requires` inside the subset |

### 3.7 Kept

Full signatures, no operator precedence, no overloading, no macros, exhaustive `match`, errors as values, coded diagnostics. Also no shadowing, explicit copies, the closed operator set and the closed derive list. Each is a DC-1 row, and most already have their diagnostic as the check. Two more are kept by this plan: source is plain text (§4), and the emitted C stays readable.

## 4. Is human readability still needed?

**Ruling: it stops being a design target and stays a floor.** The coordinator's three points are confirmed, the second with an amendment, and a floor is added.

- **It mostly comes free.** The properties that make code readable to a person (explicit names, locality, no hidden control flow) are the ones a reader without session memory needs, and a reviewing model is such a reader. PHILOSOPHY's present sentence already argues this alignment.
- **Amendment 1: where the two conflict, the measurement decides, not "explicit beats brief".** In Stage E-a the shorter arm (`gen`) passed as often as the longer one at 0.63 of the lines and 64% to 74% of the output tokens. Brevity that stays local helps a model too. The order is: first-attempt pass, then repair rounds, then tokens. A person's taste breaks no tie.
- **Where the model wins outright:** required bounds, contracts and capability parameters that a person finds noisy; parentheses over a precedence table; a queryable index over a narrative manual; JSON beside prose in diagnostics.
- **Amendment 2: the floor is stated.** The canonical source is plain text that a person holding the pack can read. No minified, encoded or tree-only form becomes canonical. Auditing depends on it, and models are trained on text people wrote, so a form people cannot read is also far from the distribution (§3.5).
- **Kept legible on purpose:** the spec layer (RV-5), for setting goals and for auditing an incident; diagnostic text; and the emitted C.

## 5. The words

Change them in one docs PR when the maintainer adopts §1. The earliest natural slot is v0.3.0's docs pass.

**PHILOSOPHY, replacing the paragraph at `PHILOSOPHY.md:14`:**

> **Written by models, checked by the machine, auditable by people.** Yo is designed for a loop with no person in it: a model writes, the compiler, the verifier and the tests check, and a model reads what they report. The design lever is still explicitness. Every effect, parameter and capture is visible where it is used, so a reader with no memory of the session, a model or a person auditing later, sees what runs. People keep one artifact, the specification, and it stays legible on purpose: a drift from intent is the failure no tool catches.

> **模型来写，机器来查，人可审计。** Yo 为一个没有人参与的回路而设计：模型编写，编译器、验证器和测试检查，模型再阅读它们的报告。设计的杠杆仍然是显式性：每一个效应、参数和捕获都在使用处可见，因此不记得会话上下文的读者（模型，或事后审计的人）看到的就是实际运行的代码。人保留一件产物，即规约；它被有意保持可读，因为偏离意图是任何工具都查不出的失败。

`PHILOSOPHY.md:8` and `:10` ("simple to learn … for C and JavaScript programmers", "easy to learn") describe a human learner. They become one sentence: a model that has read `yo context` writes Yo.

**The README slogan (`README.md:11`, `docs/zh-CN/README.md:11`).**

| | English | zh-CN |
| --- | --- | --- |
| Today | Written by models. Checked by the compiler. Read by people. | 模型来写，编译器来查，人来读。 |
| Proposed | Written by models. Checked by the compiler. Auditable by people. | 模型来写，编译器来查，人可审计。 |

> **Adopted 2027-01-02** (the maintainer left the choice to the coordinator): the README has the proposed slogan from v0.3.0 on, as the
> maintainer's site and blog had it already. "When" below no longer holds.

- **When:** in the PR that changes PHILOSOPHY, not before. "Read by people" stays true while a person reads; changing it alone would announce a position the project has not adopted.
- **Why "auditable":** "read by" claims a review step people no longer are. "Auditable" claims a property the project can keep: source, spec, reports and C that a person can inspect. It is true today.
- **"By people", not "by anyone":** the three clauses name three parties, and the third is the one the reader worries about.
- **Not "Proved by the compiler"** until erase by default (S6b) has landed and G4 carries a stated share. With §2's coverage the word would be false.
- The sentence under it (`README.md:13`) becomes: "… designed for LLMs to write safe, correct and fast programs, for its toolchain to check them, and for people to audit the result." zh-CN: "其设计目标是让 LLM 写出安全、正确、快速的程序，由工具链检查，并可供人审计。"

`plans/ROADMAP.md:10` ("designed for the LLM era") stays true and needs no edit.

## 6. The human docs and the release bundles

**They stay in the repository. The bundles do not change.**

- **What a bundle ships** (`.github/workflows/release.yml:869-894` and `:1164-1189`): `bin/yo`, `std/` without its tests, `vendor/mimalloc`, `pack/`, `docs/en-US/` and `LICENSE.md`. `docs/zh-CN/` and `docs/about/` are not shipped today.
- **`docs/en-US` is in the bundle as agent input.** `yo context --docs` and `--doc <name>` print the copy that matches the installed toolchain (`src/context-command.yo:134`), and the pack sends a model there (`pack/context.md:264`, `:527`, `:579-582`). Removing the directory breaks those pointers and makes the command report a packaging bug.
- **It is small:** 307 KB compressed, in bundles of 10 to 18 MB.
- **When it leaves:** when DM-3 has replaced page-sized manuals with sections served from the index, and an eval arm with `--doc` disabled shows no loss (§9).

## 7. Staged order

Nothing here adds language surface before the v0.2.90 freeze, and no ROADMAP row changes. (D11a, 2026-12-09, does change rows: it edits S2b in v0.2.88 and S6a in v0.2.90, and adds S6c to v0.3.1.) The directions are reordered by evidence: decisions as checks first (cheapest, and today's failure), then the loop, then review, with the grammar last.

**Placed 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md), [`ROADMAP`](../ROADMAP.md)):** there is no v0.4.x, and the roadmap names the release or the theme of each row of §3. A row that needs a proof in the build (RV-1's counts, RV-3a, SG-3's proved column) waits for PROOF_KERNEL K6. The "When" column below is the order.

| Stage | When | Items | Why then |
| --- | --- | --- | --- |
| **A0** Decide | Any time; a docs-only PR | The maintainer rules on §1 and §8. If adopted, §5's wording lands in v0.3.0's docs pass | It changes no code |
| **A1** Early pieces | v0.2.87–v0.2.90, beside the lanes | DC-1 and DC-3 (a file and a script in `tree-hygiene`); TD-1's run (it uses a released compiler); RV-4's classification and RV-6's audit (reading only) | No compiler change, no golden churn, no lane touched |
| **A2** Measure | v0.3.1–v0.3.2 | RV-1's counts (its name baseline lands with S6a in v0.2.91, and D11a's default, S6c, in v0.2.94, before the freeze (VERDICTS-112 moved it): DEFAULT_ON_VERIFICATION D14, 2026-12-11), SG-1 (FX6 step 2 is already "after 0.3"), SG-3, FL-4, FL-5, DM-2, DM-3, the evals corpus (BEND B4) | S6a has landed; lane A is on async generators, and these are lanes D and E |
| **A3** Build | v0.3.x | RV-2 first (v0.3.1), FL-1, FL-3, RV-3a, RV-4 (S, demoted), RV-5, TD-2, SG-2, SG-4, DC-2, DM-4, DM-5 | Each waits for an A2 number |
| **A4** Claim | 0.3.x, after the agent-loop theme (it read "v0.4.0 and after") | FL-2, RV-3b, TD-3 if its thresholds are met; public sentences about verified code once S6b and G4 hold | Erase by default waits for PROOF_KERNEL K6 |

## 8. Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| Q1 | Adopt the position, and when do the words change? | Adopt it as the design target now. Change PHILOSOPHY and the slogan together at v0.3.0's docs pass |
| Q2 | Does D11 stand, one day after it was decided? | *Adopted as "Yes", then reversed by the maintainer the same day:* no. Written specs are mandatory for every function with a body (D11a). RV-1 to RV-3 are still what the position adds, and RV-2 moves first |
| Q3 | Ambient effects: types, or a report and an allow list? | The report and the allow list (SG-1, SG-2). No optional per-function declaration until SG-2 shows that a package is too coarse |
| Q4 | Where do RV-2's generators come from? | The runner, by reflection, for the shapes it knows; a written impl otherwise. Not an eighth derive |
| Q5 | Does a reviewing model gate anything? | No. It reads `yo diff` and the spec page and reports. Whatever it would block on becomes a check |
| Q6 | Who approves a change to the spec? | `yo diff` classes a change to an exported contract or a law as an intent change. That class alone is routed to whoever set the goal; with nobody there it goes to an append-only log in the repository |
| Q7 | TD-3's thresholds | Set before TD-1 runs. Ten points on the weakest tier, or equal pass at 0.80 of the tokens |
| Q8 | zh-CN: per PR or per release? | Per release (DM-2). Keep `--lang zh-CN` |
| Q9 | Where does the registry live? | `plans/DECISIONS.tsv`, checked by `tree-hygiene`. It is repository state, not part of the toolchain |
| Q10 | Is a ratchet baseline edit allowed in the same change? | Yes, and it must appear in `yo diff`'s checks layer. A CI rule may forbid it per package |

## 9. What would change my mind

- **Mandatory contracts (Q2).** *Decided without this evidence (D11a).* The bar I set was an eval where models asked to specify every exported function write contracts that kill at least 80% of RV-3a's mutants. It is now a measurement the rule reports, with the gates of VERDICTS-104: the default (S6c) waits if first-attempt pass falls more than ten points on the middle tier or more than half the clauses written are `restated` or `trivial`; the scope narrows if std's first 300 blind contracts find fewer than five real disagreements.
- **Ambient types (Q3).** Seeded diffs in which a function gains an environment read: if a reviewing model catches it at least ten points more often from a changed signature than from `yo diff`'s summary.
- **The grammar (TD-3).** TD-1 showing syntax-band codes (E0001–E0011) leading first-attempt failures on the middle tier with the pack loaded; or evidence that deployed agents do not load the pack, which makes the no-pack arm the real one.
- **The loop first (§7).** FL-1's replay showing that agents already wait mostly on the model and not on `yo`.
- **Goldens (RV-4).** The classification finding that re-records almost never change a code or an exit code unannounced. Found by the A1 classification (0 of 151); RV-4 is demoted to S accordingly.
- **Mutants (RV-3).** Equivalent mutants taking more triage than the weak contracts and tests they expose.
- **The bundles (§6).** An eval arm with `--doc` disabled showing the same pass rate and no attempted calls.
- **The position itself.** A person who does review Yo code by reading it, in which case "Read by people" is still true; or an incident whose audit needed code outside the spec layer and could not be done from the reports.

## 10. Carried from the Bend study (2026-12-22)

[`BEND_LAWS_AND_AGENT_LOOP_LESSONS`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md) was archived on 2026-12-22: B0, B1 and the first slice of B2 landed, B3 became `yo context`, and its Z3 programme (Z1 to Z5) lost its premise when the solver left the product. Its open items, with their state on `origin/develop` `3a4b8df9ab`:

| Id | Item | State today | Rides on, or owner |
| --- | --- | --- | --- |
| B4 | An evals corpus with a harness manifest and a public table | Not built as specified: there is no `evals/` directory; four per-feature kits exist (`scripts/eval/surface`, `coroutines`, `generators`, `async-generators`); its `--strict` oracle is gone | the oracle is now the hidden tests of the verification audit's eval design; any model run needs an approved spend |
| corpus | A corpus of idiomatic Yo examples, published for pretraining (from the archived `POST_VBD_PLAN` phase 5, recorded here 2026-12-25) | Not built, not scheduled | none |
| B5 | A repo-shape gate with token caps | In part: the pack's byte cap only (`scripts/check-docs.py`) | none |
| B6.1 | `par2`, structured fork-join in std | Not built | BORROW_CHECKER_COMPLETENESS P6 (scoped threads) |
| queue | `yo gate <paths>` | Not built | FL-5 |
| queue | Repair tiers: unique, candidate, placeholder | Not built (`Repair` has no tier) | FL-4 |
| queue | `yo mcp` | Not built | UNISON UN19 |
| queue | `yo test --repro <out.yo>` | Not built | none |
| queue | `--test-bodies` in `yo check --help` | Not done | none |
| Z1 | A proof must not flip under machine load | Open until Z3 leaves CI at K4: [`insertion sort flips to unproven`](../../issues/2026-10-25-spec-insertion-sort-flips-to-unproven-under-machine-load.md) | PROOF_KERNEL K4 |
