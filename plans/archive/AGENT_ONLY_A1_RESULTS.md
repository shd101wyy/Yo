# AGENT_ONLY_POSITION stage A1: the RV-4 classification, the RV-6 audit and the TD-1 surface audit

> **Archived 2026-12-16 (a finished results record).** Stage A1's three measurements (RV-4, RV-6 and TD-1's run) are complete; their verdicts are in [`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md), "A1 results", which stays the plan. Nothing replaces this record.

**Status:** results, 2026-12-09 (v0.2.87, lane `rvaudit`) and 2026-12-10 (lane `td1`, §3). Reading, probing and an eval run on the released v0.2.86: no compiler, std or golden changed. The plan is [`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md) §3.1 (RV-4, RV-6) and §7 (stage A1); its "A1 results" subsection carries the verdicts, this note carries the tables (§1 and §2 the RV audits, §3 TD-1). No `plans/research/` directory exists and `plans/README.md` names none, so the note sits beside its plan.

## 1. RV-4: what the last 30 re-recorded goldens changed

### Method

- **The 30 PRs.** The newest 30 commits on `develop` (every PR is a squash commit) that **modify** an existing `expected_rc`, `expected_stdout`, `expected_tree` or `expected_home_tree` under `tests/cli-cases/`. A commit that only adds or deletes cases is not a re-record. The list: `git log --format=%h -- tests/cli-cases`, then `git diff-tree --name-status` per commit, keeping status `M`. They span #2273 to #2366 (2026-12-05 to 2026-12-09).
- **The unit** is a case re-recorded by a PR: 151 of them. Each is given one primary class, by this order: exit code (`expected_rc` differs); diagnostic code (an `error[E...]` or `warning[E...]` header added, removed or changed in `expected_stdout`); the `explain-list` catalogue; span (a `file:line:col` or LSP `"line"` differs, with no earlier class); repair (a `fix:` report line differs); number (a count, such as `io_cells=2` to `4`); text; tree only (`expected_tree` or `expected_home_tree` differ and nothing else).
- **Span is split three ways**, by reading each diff: a **std line shift** (the golden cites a line of `std/prelude.yo` or `std/fmt/` and the PR added or removed lines above it; nothing about the diagnostic changed), **fixture edited** (the same PR edited the case's input, so the position moved with it), and **real** (the diagnostic points somewhere new on purpose).
- **"Names the change"** is read from the PR title and body: whether it names the changed code (for the catalogue) or the case.
- The script is the `git show <sha>^:<file>` against `<sha>:<file>` comparison; it is not kept in the tree.

### The table

Counts are cases. "Tree only" rows are mostly a fixture's source hash (the case's input was edited by the sweep that is the PR) or a lock or store hash (#2278).

| PR | commit | cases | text | number | tree only | catalogue | span: std shift | span: fixture edited | span: real | repair | exit code | diag code | names the change |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| #2366 | `666973058` | 4 | 2 | · | · | 1 | · | · | 1 | · | · | · | yes (E0634) |
| #2365 | `b63bdc73f` | 10 | 5 | · | 5 | · | · | · | · | · | · | · | — |
| #2362 | `d349d45fd` | 1 | · | · | · | 1 | · | · | · | · | · | · | yes (E1107) |
| #2360 | `e75daa562` | 2 | 1 | · | · | · | 1 | · | · | · | · | · | — |
| #2359 | `e0cb42dac` | 2 | · | 1 | · | 1 | · | · | · | · | · | · | yes (E0940) |
| #2352 | `c7a8cfe47` | 2 | · | · | · | · | · | · | 2 | · | · | · | yes (named in the body) |
| #2351 | `0635d07a0` | 8 | 3 | · | 3 | 1 | · | 1 | · | · | · | · | yes (E0932, E0940, E0627) |
| #2346 | `bfadf49ba` | 1 | · | · | 1 | · | · | · | · | · | · | · | — |
| #2344 | `22e055080` | 14 | 5 | · | 5 | · | 3 | 1 | · | · | · | · | — |
| #2343 | `db260d1ad` | 3 | · | · | 2 | · | · | 1 | · | · | · | · | — |
| #2340 | `93a75d17e` | 3 | · | · | · | · | 3 | · | · | · | · | · | — |
| #2334 | `55d47060c` | 2 | · | · | · | · | 2 | · | · | · | · | · | — |
| #2333 | `b9ce676e7` | 2 | 2 | · | · | · | · | · | · | · | · | · | — |
| #2332 | `d52db8f1b` | 1 | · | 1 | · | · | · | · | · | · | · | · | — |
| #2329 | `0836d2c6d` | 2 | · | · | · | · | · | · | 2 | · | · | · | yes (named in the body) |
| #2325 | `e1360673d` | 8 | 1 | · | 5 | 1 | 1 | · | · | · | · | · | **no** (8 codes) |
| #2324 | `3e46a5751` | 1 | · | · | · | 1 | · | · | · | · | · | · | yes (E0633) |
| #2321 | `9c74baea3` | 3 | · | · | · | 1 | 2 | · | · | · | · | · | yes (E0011) |
| #2318 | `47d7c436d` | 2 | · | 1 | · | · | 1 | · | · | · | · | · | — |
| #2316 | `72524e1e5` | 42 | 2 | · | 35 | · | · | 4 | · | 1 | · | · | edit counts follow the fixture |
| #2315 | `ba922a1d2` | 6 | 2 | 1 | 2 | · | · | 1 | · | · | · | · | — |
| #2314 | `3d1042138` | 1 | 1 | · | · | · | · | · | · | · | · | · | — |
| #2278 | `7ca1bbc5c` | 19 | 1 | · | 18 | · | · | · | · | · | · | · | — |
| #2308 | `4d0e1d15c` | 3 | · | · | · | · | 3 | · | · | · | · | · | — |
| #2299 | `d2ef1a7f7` | 1 | · | · | · | · | · | 1 | · | · | · | · | — |
| #2298 | `d5a6b24aa` | 1 | 1 | · | · | · | · | · | · | · | · | · | — |
| #2286 | `188e6391d` | 2 | 1 | · | · | 1 | · | · | · | · | · | · | yes (E0629) |
| #2277 | `d4141d336` | 2 | · | · | · | · | · | 1 | · | 1 | · | · | edit counts follow the fixture |
| #2274 | `752a6bbc6` | 2 | · | · | 2 | · | · | · | · | · | · | · | — |
| #2273 | `beea7f49b` | 1 | 1 | · | · | · | · | · | · | · | · | · | — |
| **30 PRs** | | **151** | **28** | **4** | **78** | **8** | **16** | **10** | **5** | **2** | **0** | **0** | |

Not counted as re-records: five of the 30 PRs also deleted cases (16 in all, 11 of them #2351's, for the deleted `ctl` and `unwind`). #2316 changed 42 cases and 35 of them are one `expected_tree` line each.

### Counts

| Question | Answer |
| --- | --- |
| PRs, cases | 30 PRs, 151 re-recorded cases |
| Changed an exit code | **0 PRs, 0 cases.** Over the whole history only 5 commits modify an `expected_rc` (3 an existing case); the last is 2026-09-30 |
| Changed a diagnostic code in an existing case | **0 cases** by header. One case gained a warning (E0634 in `a-failing-specialization-names-the-instantiating-call`, #2366) that shows only as a new `--> main.yo:5:47` line, because the case's stdout filter drops warning headers; the PR body names E0634 |
| Changed the `explain-list` catalogue (a code added or retired) | 8 PRs, 8 cases; 7 PRs name the code, 1 (#2325, eight codes E0630 to E0632 and E0936 to E0940) does not: it caught up a stale golden that the earlier PRs of the batch had not re-recorded |
| Changed a span | 31 cases in 17 PRs: **16 std line shifts** (15 in `std/prelude.yo`, 1 in `std/fmt/`; 8 PRs), **10 moved with an edited fixture** (7 PRs), **5 real** (3 PRs: the derive generator's `auto-generated://` source, the E0634 span, `yo fix`'s 1-based positions; all named in their PR) |
| Changed whether a repair applies | **0.** 2 cases changed a `yo fix` report's edit count (`8 to 11 edits`, `50 to 52`), both because the fixture changed |
| Changed a number the case prints | 4 (async cell counts, a function count, an await-graph tally) |
| Text only | 28 cases (help text, completion lists, `yo context` output, a message reworded) |
| Tree hash only | 78 cases (68 fixture or lock hashes, 10 `yo doc` and LSP output hashes) |
| PRs whose re-record was only text, numbers, hashes, or spans that moved with a std line or a fixture | 18 of 30 |

### What an `expect` file would have done

RV-4's `expect` (exit code, each diagnostic's code and span, repair applies) is read against the 30 PRs:

- **Exit code and diagnostic code**: it would have fired zero times in the window. Nothing it asserts moved except the catalogue, which is not a diagnostic.
- **Span**: it would have fired 31 times, and 26 of those (16 std shifts, 10 fixture edits) are churn a person confirms by reading the cause. Only the 5 real moves were intended changes, and each was named. A span assertion on a std path would have required an `expect` edit in 8 PRs for no change in the diagnostic.
- **Repair applies**: it would have fired zero times.
- **What the goldens did get wrong** is a different class: a column off by one (`issues/a-wrong-cli-golden-reached-develop-between-two-gates.md`) and goldens left stale by a merge (`issues/retired/five-cli-goldens-are-stale-against-the-current-compiler.md`, and #2325's `explain-list`). Both are text, not an asserted field. The one record in the window that approved wrong behaviour, two `Type mismatch for parameter "rhs"` lines printed next to `evaluator OK` with rc 0 (#2360, `check-generic-extern-called-with-a-callers-binder`), was found by reading the diff and filed in the PR (`issues/2026-12-08-ord-default-max-and-min-fail-their-trial-under-a-supertrait-ord-of-self.md`); an `expect` with an empty code list would have stopped that record, which is the one catch.
- **The recorder is already a filter**: 410 of 557 cases keep only the lines their `stdout_keep` pattern matches, so the file a golden stores is already a projection of the output.

### Caveat

The sample is the model's own re-records: every PR was written and gated by an agent that read each GOLDEN-DIFF before `--record`, and the PR text was written by the same agent. "Mentioned" therefore measures that the agent wrote it down, not that a second reader would have noticed. The window is also one busy week of one campaign (the std `&str` sweep, the handler deletion, the async embedding), so the span churn is heavier than a quiet week's.

## 2. RV-6: the exit-0 paths of each subcommand

### Method

Each subcommand in `src/main.yo`'s dispatch (`compile`, `build`, `test`, `fix`, `check`, `verify`, `fmt`, `doc`, `init`, `add`, `remove`, `install`, `update`, `cache`, `version`, `upgrade`, `effects`, `explain`, `lsp`, `unsafe-report`, `public-safe-report`, `context`) was run on tiny inputs under `tmp/rv6/` with the `yo 0.2.85`-labelled stage 1 built from develop at `c0f1d5d87` (`v86-p1p4-final`). The inputs were an empty directory, a directory of text files, a file with no function, no test or no export, an explicit path of the wrong kind, an excluded-everything filter, a pattern that matches nothing, an empty shard, and a verify file whose functions are all vacuous, assumed or outside the subset. `lsp` and `upgrade` need a client and a network and were not probed.

### Results

"Covered nothing" means the run looked at no file, test or function and says so only in a count or a notice.

| Subcommand | Input | Exit | Covered nothing and exit 0? | Filed |
| --- | --- | --- | --- | --- |
| `test` | a directory with no test file | 0 | yes | `2026-12-09-yo-test-exits-0-when-it-ran-no-test.md` |
| `test` | an explicit `plain.yo` that is not `*.test.yo` | 0 | yes | same |
| `test` | `--exclude` of the only file | 0 | yes | same |
| `test` | a file with no test (`(no tests)`, `0 total`) | 0 | yes | same |
| `test` | `--test-name-pattern` that matches nothing (also with `--json`) | 0 | yes | same |
| `test` | `--shard 5/9` over one file | 0 | yes (the one legitimate empty run) | same |
| `build test` | a test step over an empty tree | 0 | yes | same |
| `test --list` | nothing to list | 0 | a listing, not a gate; not filed | no |
| `test` | a nonexistent path, an invalid regex | 1 | no | no |
| `verify` | a file with no verify function (`no functions to verify`), also with `--strict` | 0 | yes | `2026-12-09-yo-verify-exits-0-when-it-proved-nothing.md` |
| `verify` | a directory of files with no verify pragma, with `--strict` | 0 | yes | same |
| `verify` | `--strict`, every `ok` vacuous (`1 of the ok vacuous`) | 0 | yes | same |
| `verify` | `--verify-mode runtime` over a pragma file | 0 | yes | same |
| `verify` | every function outside the subset | 0 (1 under `--strict`) | by design (`AGENTS.md`); `--strict` is the guard | same, listed |
| `verify` | every function `assumed()` | 0 (1 under `--strict`) | by design, as above | no |
| `verify` | an empty directory, a nonexistent path | 1 | no | no |
| `check` | no Z3 and a pragma file | 0 (1 under `--require-solver`) | proofs skipped, hint printed; the opt-in guard exists | `verify` issue, item 4 |
| `check` | an empty directory, only text, everything excluded | 1 | no | no |
| `fmt` | `--check` over an empty directory, a directory of text files (a checked file is also silent, so the two cannot be told apart) | 0, silent | yes | `2026-12-09-yo-fmt-check-exits-0-over-a-path-with-no-yo-file.md` |
| `fmt` | a nonexistent path | 1 | no | no |
| `doc` | an empty directory | 0 | yes | `2026-12-09-yo-doc-exits-0-when-it-finds-no-yo-file.md` |
| `build doc` | a doc step over an empty root | 0 | yes | same |
| `doc` | a module with no documented item | 0 | a report of an empty module; not filed | no |
| `unsafe-report`, `public-safe-report` | an empty directory | 0 | yes | `2026-12-09-unsafe-report-and-public-safe-report-exit-0-over-zero-files.md` |
| `context --list --path` | an empty directory (`0 modules`) | 0 | yes | same |
| `effects` | an empty directory | 1 | no | no |
| `effects` | a file with no exported function | 0 | a report of an empty module; not filed | no |
| `fix` | an empty directory, everything excluded | 1 | no | no |
| `fix` | nothing to repair (`no repairs applied`) | 0 | a valid answer | no |
| `compile --skip-c-compiler` | a file with no `main` | 0 | a library compile; not filed | no |
| `build` | a step with no dependency | 0 | an empty step; not filed | no |
| `install`, `update` | a manifest with no dependency | 0 | prints `No dependencies declared`; a valid answer | no |
| `cache gc`, `cache clean`, `version list` | an empty cache | 0 | valid | no |
| `explain` | an unknown code, no code | 1 | no | no |
| `remove`, `add` | an undeclared dependency, no spec | 1 | no | no |

**Subcommands that already refuse an empty path** (`check`, `fix`, `effects`, `verify`) are the model for the three that do not (`fmt`, `doc`, `unsafe-report`/`public-safe-report`); `test` has the batch-level guard (`0 of N tests in this batch ran`) but no run-level one.

A sixth issue came out of the probing and is not an RV-6 item: `2026-12-09-yo-test-prints-the-module-naming-warning-for-its-own-batch-file.md`.

### Also seen while probing (not RV-6)

`ensures(true)` verifies as `ok` and `--strict` accepts it (`1 obligation(s) proved`, rc 0): the `trivial` and `unspecified` grades of D11 are not in the driver yet (`grep trivial src/verifier/driver.yo` is empty). That is stage A2's RV-1 reading S6a's counts, not a defect of this audit.

## 3. TD-1: the surface audit

### Method

The harness is `scripts/eval/surface/` (`run.py` drives, `grade.py` grades, `summarize.py` writes the tables; its header comment is the README). It uses the released compiler (`yo` 0.2.86) and changes no compiler, std or golden. Results, logs and every session's transcript are outside the repo, in `research/td1/` of the coordinator's directory.

- **Items.** 29 small self-checking Yo items (`task.md`, `tasks.tsv`): each is a function (or a type with its methods) that a harness calls and whose printed output is compared with `expected/<item>.expected`. Every row of the plan's surface table has a primary item and most items touch several rows: function definition (`add3`, `announce`), control flow as calls (`classify`, `first_over`, `primes_below`, `count_pairs`), bindings (`fib`), trait impl (`total_area`, `show_twice`), compound assignment (`digit_sum`), generics (`largest`, `swap_pair`, `Stack`), typed literals (`widen_sum`, `mean`), record and deref (`swap_vals`, `incr_all`, `min_max`, `swap_at`), no precedence (`poly`, `is_leap`, `bit_mix`). Four more forms outside the table are also covered because the table's forms meet them at once: `match` (`shape_area`, `find_even`), `Result` and `try` (`safe_div_sum`, `div_chain`), closures (`apply_n`), std API discovery (`word_count`, `repeat_join`). The task text shows the call sites the harness uses (`i32(1)`, `&mut xs`, `Pair(i32)(first : …)`, `x => (x * i32(2))`), so call-site spellings are given to every arm and the audit measures what a model writes at definition sites.
- **Arms.** Identical task text and grader. *pack*: the session may run `yo context …` (and only that) and is told to start with the pack. *nopack*: no command at all, only the Write and Edit tools. *fix*: as pack, and the harness runs `yo fix` on the file between attempts, so the file that is graded and handed back for repair is the fixed one (the raw file's `check` verdict is kept).
- **Tiers.** `claude -p` aliases `haiku`, `sonnet`, `opus` (`claude-haiku-5-5`, `claude-sonnet-5-5`, `claude-opus-5-5`), each session fresh in an empty directory, `--setting-sources ""`.
- **Attempts.** A first attempt, then up to three repair rounds. A repair session gets the task, its previous file and the failing items' compiler diagnostics (the graded item's first error: `yo check` stops at the first error of a file) and writes the whole file again. A sample is one model on one arm; 5 samples per model and arm, 45 samples, 101 sessions.
- **Grading.** Each item is graded alone: its dependency closure plus the file's imports and the harness function go through one `yo check --error-format json` (shared prelude evaluation), then the items that check are built into one program and run once per item. An item passes when it checks, builds and prints the expected lines. The reference solution (`ref.yo`) passes all 29.
- **Attribution to a form.** A failing item is charged to a form by its first diagnostic: E0003 and E0010 name theirs (E0003 is split by what was mixed: an annotated binding `mut(i) : usize = …`, an arm's condition, an arithmetic mix); any other error is placed by the quoted source line (`.into(`, `if(c, x = v)`, a function head `name :: (…) -> T {`, a `struct {`/`enum {` body, a loop or `if`, …), else by the item's primary form; a program that checked and printed the wrong output goes to the item's primary form. The rules are `LINE_RULES` in `summarize.py`. **Ceiling** is the number of points of first-attempt pass a tier would gain if every item charged to the form had passed first time: an upper bound for TD-3, not a prediction of what moving the form would gain.
- **Frozen before the run.** Items, grader, arms and prompts were frozen at commit `fd7ce2e77` (`manifest.txt` of the run holds the sha256 of each; `summarize.py`, the analysis, is not part of the frozen set and was extended while the run was going); a 9-sample pilot of the 29-item version and a 3-sample pilot of an 18-item first draft (the draft's `haiku` pack sample passed all 18, so 11 items were added) are not part of the numbers.
- **Cost.** 15.71 USD for the measured run (101 sessions) and about 3.3 USD for the pilots, against the 80 USD limit.

### Arms and tiers

Per sample, 29 items each; "after repairs" is the end of the third repair round.

| model | arm | samples | first-attempt pass | all 29 first time | after repairs | repair rounds | output tokens, attempt 0 | output tokens, all rounds | USD |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| haiku | pack | 5 | 97% | 40% | 100% | 0.60 | 24,150 | 27,166 | 0.03 |
| haiku | nopack | 5 | 0% | 0% | 0% | 3.00 | 11,155 | 43,512 | 0.04 |
| haiku | fix | 5 | 99% | 60% | 100% | 0.40 | 23,219 | 25,014 | 0.03 |
| sonnet | pack | 5 | 95% | 40% | 100% | 0.60 | 5,986 | 8,338 | 0.24 |
| sonnet | nopack | 5 | 30% | 0% | 82% | 3.00 | 4,999 | 23,612 | 0.47 |
| sonnet | fix | 5 | 90% | 40% | 100% | 0.60 | 4,772 | 7,282 | 0.20 |
| opus | pack | 5 | 100% | 100% | 100% | 0.00 | 8,851 | 8,851 | 0.63 |
| opus | nopack | 5 | 39% | 0% | 94% | 3.00 | 6,554 | 26,311 | 0.99 |
| opus | fix | 5 | 100% | 100% | 100% | 0.00 | 7,094 | 7,094 | 0.50 |

- With the pack loaded every tier passes 95% or more of the items on the first attempt, and every sample ends at 100% within three repairs. The pack arm reaches that with 0.62 (haiku), 0.35 (sonnet) and 0.34 (opus) of the output tokens the no-pack arm spends and at 0.89, 0.51 and 0.64 of its cost.
- Without the pack the first attempt passes 0%, 30% and 39%; haiku never gets a single item through in three repairs (it never learns the function form from the diagnostics, the first table of "Diagnostics by code" below), sonnet ends at 82% and opus at 94%. The items still failing at the end for sonnet and opus are generics (`largest`, `Stack`, `show_twice`), `incr_all`/`swap_at` (E0926, the `.*` rule) and `uncoded` parse errors from `forall(T : Type)` and `compt(T)`, the generic-parameter spellings of other languages.
- The `fix` arm is the pack arm: `yo fix` repaired no item (§3 "`yo fix`").

### The forms, first-attempt pass and rounds to pass on the form's primary items

Each cell is first-attempt pass / mean round of the first pass (an item that never passed counts 4).

| form (items) | haiku pack | haiku nopack | sonnet pack | sonnet nopack | opus pack | opus nopack |
| --- | --- | --- | --- | --- | --- | --- |
| function definition (2) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 100% / 0.00 | 100% / 0.00 | 100% / 0.00 |
| control flow as calls (4) | 100% / 0.00 | 0% / 4.00 | 90% / 0.10 | 0% / 2.05 | 100% / 0.00 | 10% / 0.90 |
| bindings (1) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 0% / 1.80 | 100% / 0.00 | 0% / 1.00 |
| trait impl (2) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 50% / 1.60 | 100% / 0.00 | 50% / 1.40 |
| compound assignment (1) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 0% / 1.80 | 100% / 0.00 | 0% / 1.00 |
| generics (3) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 27% / 2.67 | 100% / 0.00 | 13% / 2.53 |
| typed literals (2) | 50% / 0.50 | 0% / 4.00 | 90% / 0.10 | 50% / 1.30 | 100% / 0.00 | 50% / 0.50 |
| record and deref (4) | 100% / 0.00 | 0% / 4.00 | 90% / 0.10 | 20% / 2.60 | 100% / 0.00 | 75% / 0.45 |
| no precedence (3) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 93% / 0.07 | 100% / 0.00 | 93% / 0.07 |
| pattern match (2) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 0% / 2.40 | 100% / 0.00 | 0% / 1.00 |
| errors as values (2) | 100% / 0.00 | 0% / 4.00 | 80% / 0.20 | 20% / 1.20 | 100% / 0.00 | 40% / 0.60 |
| std API (2) | 100% / 0.00 | 0% / 4.00 | 100% / 0.00 | 0% / 2.20 | 100% / 0.00 | 0% / 1.50 |

The `fix` arm's columns equal the pack arm's except `sonnet` (control flow 60%, record and deref 85%, pattern match 80%, std API 80%: the same `if(c, x = v)` failures in three of its five samples) and `haiku` typed literals (80%: 2 `x.into(T)` items). `no_precedence` primary items pass in the no-pack arm: the E0003s there come from other items (below).

### Diagnostics by code

First attempt, failing items (435 items per arm: 3 tiers, 5 samples, 29 items). An item shows only its first error.

| code | meaning | pack | nopack | fix | by tier |
| --- | --- | --- | --- | --- | --- |
| E0008 | paren-less call: `name :: (a : i32) -> i32 {`, `if c {`, `while(c) {` | 0 | 247 | 0 | nopack haiku 140, opus 74, sonnet 33 |
| E0003 | adjacent different operators | 0 | 53 | 0 | nopack sonnet 48, haiku 5 |
| E0601 | incompatible types: `if(c, x = v)` (18), `try(f(x))` as a tail (2) | 5 | 0 | 15 | sonnet only |
| E0610 | no method or no matching call: `x.into(T)` | 5 | 0 | 2 | haiku only |
| E0609 | pattern cannot match: a capture list on a `for` closure | 2 | 0 | 0 | sonnet |
| uncoded | parse errors: `forall(T : Type)`, `compt(T)`, `where` before a parameter | 0 | 18 | 0 | nopack sonnet 9, opus 9 |
| E0901 | move out of a reference (`match(s.*, …)`) | 0 | 9 | 0 | nopack sonnet 4, opus 5 |
| E0611 | `unwrap` | 0 | 5 | 0 | nopack sonnet |
| E0926 | an operator on a reference (`n + 1` with `n : &i32`) | 0 | 2 | 0 | nopack sonnet |

- **E0003, the no-precedence rate** ([`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md) §3.5 asks for it): 0 items of 870 with the pack (the `pack` and `fix` arms), 53 of 435 (12%) without it, all of them `sonnet` (48; 33% of its items) and `haiku` (5); `opus` wrote 0. What sonnet mixed: 23 annotated bindings (`mut(i) : usize = usize(0);`, whose hint is "Parenthesize the annotated binding: `(name : Type) = value`"), 21 arithmetic mixes (19 of them the right side of `=` or `:=`: `i = i + usize(1);`, `t := a + b;`) and 4 cond-arm conditions (`n < i32(0) => …`). The primary no-precedence items (`poly`, `is_leap`, `bit_mix`) passed 93% or more in every arm.
- **E0010, compound assignment: 0 items in 1,305, in any round.** No model wrote `x += 1`: with the pack it reads "no compound assignment", and without it the first error of an item was another one. E0010 does not stand as a TD-3 candidate on this audit.
- **Syntax-band codes (E0001 to E0011) lead the first-attempt failures of the middle tier only without the pack**: sonnet nopack, 81 of 101 first-attempt failures (E0003 48, E0008 33). With the pack, sonnet's 7 first-attempt failures in the pack arm are E0601 (5) and E0609 (2), and none is in the syntax band.
- Over every round (item-rounds, not first errors) E0008 is 693, uncoded 93, E0003 75, E0601 34, E0610 16, E0611 16, E0926 14, E0901 9; E0010 never appears.

### Forms ranked by cost

**With the pack** (the `pack` and `fix` arms pooled, 870 items; 29 of them failed the first attempt, 3.3%). Every row is a failure no unique repair exists for.

| rank | form | items | tier | ceiling on that tier, pack / fix (points) | what the model wrote |
| --- | --- | --- | --- | --- | --- |
| 1 | `if(c, x = v)`: an assignment as the branch of a one-armed `if` (control flow) | 18 | sonnet, 4 of 10 samples | 2.1 / 10.3 | `if(v < lo, lo = v);` is E0601 "Previous: i32, Current: unit" |
| 2 | `x.into(T)` for `T(x)` (typed literals: numeric conversion) | 7 | haiku, 5 of 10 samples | 3.4 / 1.4 | `a.into(i64)`, `xs(i).into(f64)` is E0610 |
| 3 | `try(f(x))` as the tail of a `Result` function (errors as values) | 2 | sonnet | 1.4 / 0.0 | E0601 "Expected `Result(i32, DivError)`, actual `i32`": the tail is `.Ok(try(f(x)))` |
| 4 | a capture list on a `for` closure (control flow, closures) | 2 | sonnet | 1.4 / 0.0 | `for(xs, { &mut lo }(x) => …)` is E0609 |

Per arm the rows are: pack 12 items (typed literals 5, control flow 5, errors as values 2), fix 17 (control flow 15, typed literals 2). No other form fails first time in any of the 870 items: function definition, bindings, trait impl, compound assignment, generics, record and deref, no precedence, `match`, std API and closures all pass 100% with `haiku` and `opus`, and 100% with `sonnet` except as listed.

**Without the pack** (the `nopack` arm: 435 items, 15 samples of 29; 334 of them failed the first attempt):

| rank | form | items charged | haiku / sonnet / opus ceiling (points) | repair-token share | what the failure is |
| --- | --- | --- | --- | --- | --- |
| 1 | function definition | 118 | 71.7 / 2.1 / 7.6 | 37.4% | `name :: (a : i32) -> i32 {` and `-> unit {`: E0008, no help |
| 2 | control flow as calls | 97 | 0.0 / 18.6 / 48.3 | 11.3% | `return x;` (opus 38 of its 70), `return .Err(…);`, `if (c), {`: E0008 |
| 3 | no precedence | 53 | 3.4 / 33.1 / 0.0 | 5.2% | E0003: annotated binding 23, `i = i + 1` 19, other 11 |
| 4 | struct and enum bodies | 31 | 20.0 / 1.4 / 0.0 | 6.8% | `struct {`, `enum {`, `struct(T) {`: E0008 |
| 5 | trait and impl | 15 | 4.1 / 4.8 / 1.4 | 4.0% | `Describe :: trait {` (haiku), `impl(generic(T : Type), Stack(T), …)` and a `where` before a parameter (sonnet, opus) |
| 6 | pattern match | 10 | 0.0 / 3.4 / 3.4 | 1.1% | `match(s.*, …)`: E0901 (a match by value through a reference) |
| 7 | bindings | 6 | 0.0 / 4.1 / 0.0 | 3.8% | `x := a.get(i).unwrap();`-style moves out of a borrowed place (E0901, E0611) |
| 8 | generics | 4 | 0.7 / 2.1 / 0.0 | 4.0% | `[T: Ord]` (haiku), `where(T <: Ord(T))` first (sonnet) |
| 9 to 14 | record and deref, std API, typed literals, closures, compound assignment, errors as values | 0 first-attempt | 0.0 | 0.0% to 1.5% | their failures come after a first error of another form |

The first error hides the rest: the ranking charges the first error of each item. The repair rounds show what came after (over all rounds: `forall(T : Type)` and `compt(T)` parse errors 93 item-rounds, `unwrap` E0611 16, E0926 14, E0623 5). With the pack gone, sonnet needs on average 2.05 to 2.80 repairs for control flow, closures, generics, record and deref, pattern match and std API (the D0 cells above); opus needs 0.5 to 2.5.

### `yo context` queries (DM-3)

Pack and fix arms, 30 samples, 327 Bash calls. Tokens are reply characters divided by 4.

| query kind | calls | mean tokens | median | max | calls over 2,000 tokens |
| --- | --- | --- | --- | --- | --- |
| `yo context` (the pack) | 30 | 6,131 | 6,131 | 6,131 | 30 |
| `--doc NAME` | 63 | 623 | 119 | 5,945 | 4 |
| `--search QUERY` | 19 | 641 | 244 | 3,985 | 1 |
| `<module> [name]` | 22 | 1,204 | 179 | 4,145 | 8 |
| `--list` | 3 | 3,219 | 3,956 | 3,955 | 2 |
| several queries chained in one Bash call (`;`) | 190 | 700 | 426 | 4,873 | 14 |

- Per sample (the first attempt and its repairs) the replies add up to 18,199 tokens for haiku, 7,743 for sonnet and 14,505 for opus, in 32.4, 10.2 and 28.4 `yo context` invocations. 190 of the 327 Bash calls chain several invocations, so a per-invocation size exists only for the 137 single-query calls.
- The `--doc` calls asked mostly for `DATA_TYPES` (23 calls, mean 901 tokens, max 5,946) and `SYNTAX` (10, mean 1,015, max 5,594); the other names are `GRAMMAR`, `TRAITS`, `ADVANCED_TYPES`, `FUNCTIONS`, `STRINGS`. 4 of the 63 single `--doc` replies exceeded 2,000 tokens, and 29 of the 297 non-pack Bash calls (10%) did; the largest reply of any query was 5,946 tokens.
- The bare pack is 183,938 of the 404,470 tokens the queries returned (45%): 30 loads in the 41 sessions of the pack and fix arms; the 297 other calls returned 220,532.

### `yo fix` between attempts

In the `fix` arm `yo fix` ran on every written file (20 runs: the 15 first attempts and 5 repair rounds): it repaired 0 items. The 580 graded items (20 files of 29) have the same `check` verdict before and after (haiku 201 of 203 check, sonnet 217 of 232, opus 145 of 145 either way). The failures a pack-loaded model makes are E0601 and E0610, and neither carries a repair (`--error-format json` has `"repair":null`); E0010, which does carry one, was never written. The fix arm's first-attempt pass (99%, 90%, 100%) is the pack arm's (97%, 95%, 100%) within five samples' noise.

### Which forms cross TD-3's thresholds

TD-3's thresholds (Q7, set before the run): ten points of first-attempt pass on the weakest tier, or equal pass at 0.80 of the tokens. A form crosses only if the ceiling above is at least ten points on the weakest tier (here `haiku`) or the repair tokens charged to it are at least 20% of the output tokens, because moving a canonical form can at best remove that cost. Reported, not decided.

- **With the pack, no form crosses either threshold.** The largest ceiling on the weakest tier is 3.4 points (`x.into(T)`, pack arm; 1.4 in the fix arm), the largest repair-token share 6.8% (`x.into(T)`, pack arm). The grammar rows of the surface table (function definition, control flow as calls, bindings, trait impl, generics, typed literals, record and deref, no precedence) pass 100% with haiku and opus and 90% to 100% with sonnet with the pack loaded; the trigger of [`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md) §9 ("syntax-band codes leading first-attempt failures on the middle tier with the pack loaded") do not hold: zero of sonnet's pack-arm failures are in E0001 to E0011.
- **Without the pack**, function definition (ceiling 71.7 points on haiku, 37.4% of repair tokens) crosses both thresholds and struct and enum bodies (20.0 points) cross the first; on the middle tier the ceilings are no precedence 33.1 and control flow 18.6, and on the strongest tier control flow 48.3. These are the costs of writing Yo the way other languages are written, and every one of them is an E0008 or E0003 whose message names no Yo form (issues below): TD-2's coded diagnostic with a unique repair is the measured remedy, and no failure here needs a grammar move to be cured. The second trigger there ("evidence that deployed agents do not load the pack") is not measured here: if it holds, the no-pack ranking is the one that decides.
- **Not a thresholds question but a finding for TD-2/FL-4:** with the pack, 29 of 870 first attempts fail, and all 29 are three reflexes that `yo fix` cannot repair: `if(c, x = v)`, `x.into(T)` and `try(f(x))` in a tail; the first two are filed below.

### Caveats

- Five samples per model and arm; the pack arms' failure counts (12 and 17) are single-digit events and one sample can carry 4 to 5 of them (sonnet fix sample 4 and 5). Ranks below the first two or three rows are not stable.
- The task text shows the harness's call sites, which spell typed literals, `&mut`, constructors and closures in Yo; the audit measures definition-site forms, and the typed-literal and reference rows are lower bounds on their cost.
- A model's training data may contain Yo (sonnet and opus write the function form `(fn(a : i32) -> i32)(…)`, which the task text does not show, with no pack; haiku never does), so the no-pack arm is not a no-knowledge arm.
- `yo check` stops at the first error of a file, so the table charges one error per item per round; the repair rounds expose the next.
- Attribution by source line is a heuristic (`LINE_RULES`); the per-code tables are exact.
- The `fix` arm's prompt carries one extra sentence about `yo fix`; sonnet's 15 vs 3 `if(c, x = v)` items between the fix and pack arms is as likely sampling noise as that sentence.

### Filed

- [`issues/2026-12-10-an-assignment-as-the-branch-of-a-one-armed-if-is-e0601-with-no-help.md`](../../issues/2026-12-10-an-assignment-as-the-branch-of-a-one-armed-if-is-e0601-with-no-help.md) (S3).
- [`issues/2026-12-10-an-integer-into-t-is-e0610-with-the-preludes-overload-text.md`](../../issues/2026-12-10-an-integer-into-t-is-e0610-with-the-preludes-overload-text.md) (S3).
- [`issues/2026-12-10-e0008-on-a-foreign-function-head-names-no-yo-form.md`](../../issues/2026-12-10-e0008-on-a-foreign-function-head-names-no-yo-form.md) (S3).
