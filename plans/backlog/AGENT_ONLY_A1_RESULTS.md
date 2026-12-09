# AGENT_ONLY_POSITION stage A1: the RV-4 classification and the RV-6 audit

**Status:** results, 2026-12-09 (v0.2.87, lane `rvaudit`). Reading and probing only: no compiler, std or golden changed. The plan is [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) §3.1 (RV-4, RV-6) and §7 (stage A1); its "A1 results" subsection carries the verdicts, this note carries the tables. No `plans/research/` directory exists and `plans/README.md` names none, so the note sits beside its plan.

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
- **What the goldens did get wrong** is a different class: a column off by one (`issues/a-wrong-cli-golden-reached-develop-between-two-gates.md`) and goldens left stale by a merge (`issues/five-cli-goldens-are-stale-against-the-current-compiler.md`, and #2325's `explain-list`). Both are text, not an asserted field. The one record in the window that approved wrong behaviour, two `Type mismatch for parameter "rhs"` lines printed next to `evaluator OK` with rc 0 (#2360, `check-generic-extern-called-with-a-callers-binder`), was found by reading the diff and filed in the PR (`issues/2026-12-08-ord-default-max-and-min-fail-their-trial-under-a-supertrait-ord-of-self.md`); an `expect` with an empty code list would have stopped that record, which is the one catch.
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
