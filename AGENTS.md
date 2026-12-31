---
mode: agent
---

You are a programming language and compiler expert.

Detailed instructions live in `.github/instructions/`. Read the relevant file before working in that area.

| Area                             | Instruction file                                     |
| -------------------------------- | ---------------------------------------------------- |
| C code generation                | `.github/instructions/c-codegen.instructions.md`     |
| Debugging evaluator / C output   | `.github/instructions/debugging.instructions.md`     |
| Running / writing tests, gates   | `.github/instructions/testing.instructions.md`       |
| Yo language design & std library | `.github/instructions/yo-design.instructions.md`     |
| Yo syntax rules                  | `.github/instructions/yo-syntax.instructions.md`     |
| Documentation                    | `.github/instructions/documentation.instructions.md` |
| Releases                         | `.github/instructions/release.instructions.md`       |

## Reading historical documents

`plans/`, `issues/` and `code-reviews/` are records and are not rewritten. When one names something the tree does not have (`bun`, `./yo-cli`, `yo-self/`, `sink`, `imm`, `ctl`, `quote`, `Dispose`, …), look it up in [`plans/OLD_NAMES.md`](plans/OLD_NAMES.md). A PR that renames or deletes something the records use adds its row there.

---

## Architecture

The compiler is **written in Yo**, lives in `src/`, and is self-hosting. It compiles Yo to LLVM IR and C (Linux, macOS), or to C11 alone (every other target, and `--backend c`), and hands them to a system C compiler:

```
Yo source → Lexer → Parser → AST (expr.yo)
                                  ↓
                             Evaluator   ← compile-time evaluation, type checking, CTFE
                                  ↓
                             Codegen     ← emits LLVM IR and C, or C11
                                  ↓
                          C compiler (clang/gcc/zig)
```

Building it needs an existing `yo`: a **seed release** (`SEED_VERSION` in `.github/workflows/test.yml`) or the published single-file `yo.c` (`scripts/make-portable-c.sh`). `build.yo` at the repo root builds the compiler (`yo build`). Record: `plans/archive/BOOTSTRAPPING.md`.

| Path | Role |
| --- | --- |
| `src/` | The compiler; [`src/README.md`](src/README.md) maps its files. Entry: `src/main.yo` (heap and `main`), `src/cli.yo` (subcommands) |
| `src/evaluator/`, `src/codegen/`, `src/verifier/` | Type checking and CTFE; C11 emission; the verifier (`check`, `compile` and `build` count unchecked clauses with it, and prove with `--report` alone) |
| `src/expr-info.yo` | `ExprInfo`: the per-expression side table the evaluator fills and codegen reads |
| `std/` | Standard library; `std/build.yo` is the build API, `std/spec/` the verification vocabulary |
| `tests/` | Language tests (`*.test.yo`); `tests/spec/` the verifier's fixtures (its tests reach Z3 in CI only, under `YO_TEST_Z3=1`); `tests/internal/` the compiler's own (each file compiles the compiler) |
| `tests/cli-cases/`, `scripts/cli-diff-test.sh` | CLI goldens, each case sandboxed (own project dir and `HOME`), comparing rc + stdout + trees; `--record` writes goldens |
| `scripts/bootstrap/` | Gate batteries: `gates_fast.sh`, `fixpoint_only.sh`, `hollow_sweep69.sh`, `known-failing.tsv` |
| `plans/` | Design docs: root = active, `reference/` = landed (authoritative), `backlog/` = not started, `archive/` = closed, `verdicts/` = rulings, `DECISIONS.tsv` = the registry. `plans/README.md`, `plans/ROADMAP.md` |
| `issues/` | Root = open bugs (each with `**Severity:**`); `questions/` = design decisions awaiting a verdict; `fixed/`, `retired/`, `repros/`, `patches/` (`issues/README.md`) |
| `docs/en-US/`, `docs/zh-CN/` | User docs, always both languages |
| `pack/context.md` | The language pack that `yo context` prints (size-capped) |
| `vscode-extension/` | The only npm tree: a plain-JS LSP client spawning `yo lsp` |

### Design decisions to know before writing Yo

The linked doc is authoritative.

- **Ownership**: every type is a value with one owner; copies of owning values are `.clone()`; sharing is `Rc`/`Arc`; borrows are `&T`/`&mut T` with origins (`plans/reference/VALUES_AND_OWNERSHIP.md`, decisions 1–50 and A1–A6).
- **Brace groups**: `.{ … }` builds a record, `{ names }` on a binding side picks fields, every other `{ … }` is a block (`{ e }` yields `e`, `{}` is unit) (`plans/reference/BRACE_BLOCKS.md`).
- **No function overloading** (`plans/reference/FUNCTION_OVERLOADING_POLICY.md`); the prelude's operator pairs are the only exported multi-candidate `Call` tuples.
- **No operator precedence**: parenthesize mixed adjacent operators (`a && b || c` is a parse error). A chain of ONE operator left-associates (`a - b - c` is `((a - b) - c)`) and `yo fmt` drops the redundant parens; parens on a RIGHT operand are kept (`plans/reference/OPERATOR_SET_AND_PRECEDENCE.md`).
- **No macros** (`plans/reference/REMOVE_MACROS.md`): no value becomes code. A signature that takes unevaluated code (`quote(x) : Expr`) or returns code (`-> unquote(Expr)`) is E0011; `quote`, `Expr`, `gensym`, `comptime_eval` and `derive_rule` are unbound names (RM-3). `if(...)` desugars to `cond(...)` at parse time; `if`, `for` and `try` are builtin forms. `derive(T, …)` is a compiler builtin over seven std traits (`Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default`, `Debug`); any other trait is a written `impl` (E0635). Registry: `REMOVE_MACROS.D1`–`D15`.
- **`::` definitions and `impl` registration are order-independent within a module** (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`).
- **`--target` is the canonical Rust triple**, no aliases (`plans/reference/TARGET_TRIPLES.md`).
- **The root module's `global_allocator :: <value>;` chooses the heap**, no compile flag does: `std/heap`'s `System`, `Mimalloc`, `Tlsf` (TLSF over a root `::` static region) or `Debug` (`plans/backlog/ZIG_STYLE_ALLOCATORS.md`).
- **Dependencies live in `yo.toml`, not `build.yo`**; `import("dep")` resolves through the nearest manifest; only `yo build` fetches, so other commands need `yo install` first on a fresh clone (`plans/archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md`).
- **No runtime dependent types**; runtime properties go through the verifier (`plans/reference/DEPENDENT_TYPES_POSITION.md`).
- **Proofs: a kernel for Lean 4's type theory written in Yo, and no SMT solver in the product** (`plans/backlog/PROOF_KERNEL.md`, decided 2026-12-19). A contract is a check at run time, and a clause that cannot run is counted `unchecked`; `--report` (step KR) says which checks Yo's kernel proved, and a proved one still runs until step KE. Z3 is CI's oracle over `tests/spec`, `std/spec` and `std/collections` until K4. Do not add work that only a solver in every build needs. The clauses (`requires`, `ensures`, `invariant`, `decreases`, `logic`, `lemma`) do not change.
- **`match` is real pattern matching** (`plans/reference/MATCH_PATTERN_MATCHING.md`): exhaustiveness is usefulness (integer constants and ranges are intervals); an arm covered only collectively by earlier arms is a warning, single-arm subsumption an error; every infix pattern is parenthesized (`(p && (g))`, `(x := p)`); a bare identifier binds unless it names a literal/enum `::` constant.
- **The language is never frozen**, at any release (maintainer, 2026-12-25; registry: `AGENTS.never-freeze`): a breaking change lands when it is ready, with a `yo fix` migration or a coded diagnostic, the docs, and a bullet under `### Breaking changes`. Never schedule, rush or drop an item because of a freeze.
- **No backward-compatibility scaffolding** (no external users): no deprecation windows, aliases or shims; the only gate is the seed (`plans/backlog/SEED_VERSION_AUTOMATION.md`).
- **One kind of exit** (`plans/reference/ERRORS_AS_VALUES.md`, E-5): a function leaves only through its own `return` (`try` is one), so its `ensures` covers every value a caller receives; a failure is a `Result`, and a handler is a trait value passed as a parameter that cannot end its caller (`docs/en-US/CAPABILITIES.md`). `ctl` and `unwind` are ordinary unbound names (registry: `ERRORS_AS_VALUES.no-handlers`). An aborted async task (`JoinHandle.abort()`) enters `FutureState.Aborted`, state -2; C's `abort()` (process termination on panic) is unrelated. A panic ends the process in every thread and task; no join returns one.
- **Async is single-threaded per thread** (like JavaScript's event loop or tokio's `current_thread`, not C#): one event-loop thread owns all I/O submissions and completions, and a started task never migrates. No mutexes or atomics on async runtime variables. The parallelism runtime (`src/codegen/parallelism/`) is a separate, multi-threaded concern.

---

## Build & test

`yo` on `PATH` is the seed (`scripts/install.sh`, `--no-deps` on nix boxes; Windows: `scripts/install.ps1`, Git Bash needs `yo.cmd`). **Use the latest published release** (`yo --version`): the tree can need runtime symbols only the newest seed emits. Detail, timings and the incremental loop: `testing.instructions.md`.

```bash
yo check ./src --std-path ./std    # run FIRST: evaluates and counts the clauses nothing checks, no codegen. --std-path: without it the seed resolves its BUNDLED std
yo check ./std --std-path ./std
yo build --std-path ./std          # → yo-out/<target>/bin/yo; --std-path is load-bearing (CI builds stage 1 with the tree's std)
                                   # Linux/macOS: the C in 512 units (3.8% slower compiler), one file where the linker cannot; -Dunits=1: one file, to measure or release
yo compile src/main.yo --skip-c-compiler --std-path ./std   # catches what check cannot: a hollow `io.async` body (E0905) fires in codegen
nix develop . --command bash -c 'yo build --std-path ./std --cc clang'   # CI's C compiler; run the built binary inside the same wrapper

yo test ./tests/try.test.yo --bail -v --parallel 1 &> output.txt                   # one file; save verbose output
yo test ./tests/try.test.yo --test-name-pattern "try in a closure" --parallel 1
yo test ./tests --exclude tests/internal --exclude tests/cli-cases --bail          # language suite (both excludes required)
yo test ./std --bail
yo test ./tests/internal/parser.test.yo ./tests/internal/lexer.test.yo --together --parallel 1   # internal tests: the files you need in ONE binary, never the whole directory

yo check ./tmp/fixme.yo                                # tmp/ is the gitignored scratch area
yo compile tmp/fixme.yo --emit-c --skip-c-compiler --optimize 2
yo compile tmp/fixme.yo --optimize 2 --sanitize address -o test && ./test
```

- `yo compile` on a `*.test.yo` synthesizes no `main` (link fails). Extract the case into a standalone file with `main` and `export(main);`.
- Self-hosted gate batteries (`S1=<stage-1 binary> P=<prefix>`): `scripts/bootstrap/gates_fast.sh`, `fixpoint_only.sh`; `BIN=… OUT=… hollow_sweep69.sh` runs every language test through a built binary against `known-failing.tsv`.
- Project commands: `yo init`, `yo build [step] [--list-steps] [-Dname=value]`, `yo add|remove|install|update`, `yo cache path|clean|gc`, `yo version pin|install|list|clean`, `yo doc`, `yo explain E0xxx`, `yo fix <path>`, `yo context` (the language pack / API index). `yo <cmd> --help` for flags.

---

## Workflow rules

### Every change

- **Make sure it is legal before you act** (maintainer, 2026-12-30). Before you copy, vendor, port, ship, publish or upload something that others made (code, headers, tables, test data, binaries), or use a service or an SDK, read its licence or terms. Do it only when they allow it, and keep what they ask for: the notice, the licence text, the source. When they do not clearly allow it, leave it out, take a way that avoids the question, and ask the maintainer; your reading of a licence is not legal advice.
- Run `yo check ./src` before any longer command, and `yo compile src/main.yo --skip-c-compiler --std-path ./std` when async code changed.
- Run commands yourself instead of asking the user to. When one fails, fix the cause and run it again; if something outside the task blocks it, report the command and its error. If you have not modified code, do not re-run commands.
- No hardcoding, shortcuts or simplifications in the evaluator or codegen. A refactor covers everything: no placeholders, no TODOs.
- Create a new `.yo` file only for a test, a reproducer, or a module the task needs.
- **Every bug you find gets filed**, never skipped: `issues/YYYY-MM-DD-<name>.md` (filing date) with a `**Severity:**` line (S1–S3, `issues/README.md`), a minimal reproducer (`tmp/fixme.yo`), the verbatim error and the root cause, plus a test in `tests/` that fails before the fix and passes after. When fixed, move the doc to `issues/fixed/`. An open design/API/policy decision is not a bug: `issues/questions/` with a `## Recommendation`. `scripts/check-issue-refs.sh` enforces both (CI `tree-hygiene`, which also rejects committed `<<<<<<<` markers).
- `issues/TRIAGE.md` is generated locally (`python scripts/gen-issue-triage.py`) and gitignored; never `git add` it.
- **`yo fmt` every `.yo` file you create or modify.** Verify with the tree-built binary (`yo-out/<target>/bin/yo fmt --check <files>`), not the seed: the formatter changes between releases and CI's fmt gate uses the tree binary. A `cancelled` battery means fmt is unverified, not green.
- **Every Yo code block is fenced ` ```yo `** in Markdown and doc comments, everywhere (`plans/` and `issues/` included); ` ```rust ` only for Rust. CI fmt-checks `docs/`, `plans/`, `.github/`, `pack/`, `README.md` and `issues/**.md`, so a block must parse; fence fragments and invalid examples ` ```yo ignore `.
- Docs under `docs/` are written in both `docs/en-US/` and `docs/zh-CN/`. Plans go in `plans/` (`plans/README.md`).
- Review `git diff` before calling work done: debug leftovers, unused imports, cross-file consistency.
- After a change, update what it made stale: `.github/instructions/`, `pack/context.md`, plans, docs. **A fact about Yo learned by trial and error goes immediately into the pack, the manual or `.github/instructions/`**, whichever is its home (`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` D2).
- **An adopted decision gets a row in `plans/DECISIONS.tsv`** in the PR that adopts it: id, status, tags, the rule in one line, the anchor, and the test, script or E-code that enforces it (or `none: <reason>`, raising `plans/DECISIONS.none-baseline`). A void or superseded decision changes its row's status. `scripts/check-decisions.sh` checks it (CI `tree-hygiene`).
- **Keep `plans/ROADMAP.md` current**: a PR that lands, starts, slips, adds or drops a roadmap item (a release's scope, a plan adopted or finished) edits that item's one line in the same PR. Detail goes in the linked doc, never in the roadmap.
- **A PR that changes what the prover reaches edits its row in `plans/reference/VERIFICATION_COVERAGE.md`** (`scripts/check-verification-coverage.py`, CI `tree-hygiene`; `testing.instructions.md`, "Verifier tests").
- **Heavy steps take a slot of the machine-wide FIFO lock**: `source scripts/heavy-lock.sh; heavy_take "<who>: <job>"` … `heavy_drop` (`testing.instructions.md`, "The heavy lock").
- **Sub-agents**: ping each idle sub-agent every 40 minutes (its prompt cache lives 1 h) for a one- or two-line reply with no tool calls. Never message an agent inside a Workflow run: that resumes a duplicate writing the same worktree.

### Git

- **The main checkout `$HOME/Workspace/Yo` is shared: never `checkout -b`, `pull`, `stash` or edit there.** Never `git stash` in a worktree either (the stash list is shared).
- **Worktrees live under `$HOME/Workspace/Yo-wt/<name>`, never `/tmp`** (cleared on reboot): `git worktree add -b <branch> $HOME/Workspace/Yo-wt/<name> origin/develop`, then `git -c protocol.file.allow=always submodule update --init`. **Remove yours as soon as its PR is merged** (`git worktree remove --force <path>`, then `git branch -D <branch>`), after checking that it holds no uncommitted work.
- **Commit and push before every heavy step** (`git push -u origin <branch>` after the first commit). Only a pushed commit is a backup.
- **PR bodies follow `.github/pull_request_template.md`** (Summary, Verification, LLM attribution, Deferred); `gh pr create --body` does not apply it.
- **Squash-merge and delete the branch**: `gh pr merge <n> --squash --delete-branch`. If that errors on a worktree, check `git ls-remote --heads origin <name>` and finish by hand (`git push origin --delete <name>`, `git worktree remove`, `git branch -D`). Set `GIT_TERMINAL_PROMPT=0` for `git ls-remote` against possibly missing repos.

### Gating: three tiers

A PR is admin-merged as soon as its Tier 1 passes; develop's battery is the full check and its failures are fixed forward. (One local box covers no Windows, arm64, TSan, wasm or seed-with-tree-std build; that cost is accepted.)

- **Tier 1, the merge gate** (~20–30 min, local, before opening the PR). Selection recipe: `testing.instructions.md`, "Choosing a Tier 1 gate".
  - `yo build --std-path ./std` when `src/` changed (otherwise reuse a develop-built binary); `check ./src` and `check ./std`.
  - The feature's own tests and tests naming a changed identifier, one file per `yo test` call, plus the `tests/internal` files that import a changed `src/` module or name a changed identifier, all in one `yo test … --together`, capped at ~8 (list the rest under Deferred).
  - `scripts/cli-diff-test.sh` when std, CLI output, diagnostics text or a `yo fix` migration changed; read each GOLDEN-DIFF before `--record`.
  - A change to what parses or type-checks outside `src/`/`std/` also needs: seed-run `yo test` steps in `.github/workflows/` run with the seed; `scripts/check-embedded-yo.sh`; and the tree binary first on `PATH` as `yo` for programs embedded in test string literals (`issues/fixed/2026-10-18-the-fv-job-runs-generation-a-test-files-with-the-seed.md`).
  - A change that touches sizes, capacities, integer bounds or bit math: its tests on wasm32 too (`--target wasm32-wasip1`; `usize` is 32 bits there; `testing.instructions.md`, "WASM testing").
  - A new or stricter rejection: `scripts/check-std-targets.sh`, because `yo check ./std` never evaluates std's Windows, macOS or wasm branches on a Linux box.
  - A change to origins or borrows: `scripts/check-origin-sinks.sh`, and again with `--totality`.
  - fmt and `scripts/check-issue-refs.sh`, on the final rebased head.
  - Not Tier 1: the full language suite, `yo test ./std`, the fixpoint. **Never run the whole `tests/internal` directory locally**, for any purpose.
- **Tier 2, the PR's battery**: not waited for; cancel it once the PR merges.
- **Tier 3, develop's battery**: three workflows on every develop push, together the full check: `test.yml` (the core battery, `merge-gate`), `backend-c.yml` (the suite and std through C on Linux, `backend-c-gate`) and `native.yml` (macOS, Windows and Linux arm64 legs, `native-gate`; PRs do not run it, `gh workflow run native.yml --ref <branch>` does). `gh workflow run test.yml --ref <branch>` runs the core battery on a branch without a PR. They cover every merge since their last run. Watch them by run ID; on red, find the causing PR and fix forward in a `fix(develop): …` PR (merged on its own Tier 1).
- **A flaky job gets one rerun** (`gh run rerun <run-id> --failed`). A second failure is real: investigate and file an `issues/` doc, even if the job looks unrelated.

### Stacking

- Stack only dependent pieces. Branch the next piece off the waiting one and open it as a **draft** (`gh pr create --draft --base <parent-branch>`): a stacked PR runs no CI. It merges into its parent once its own local gates pass. After the parent squash-merges:

  ```bash
  git fetch origin
  git rebase --onto origin/develop <old-parent-tip-sha> <branch>   # the parent's head BEFORE its squash-merge
  git push -f origin <branch>
  gh pr edit <n> --base develop && gh pr ready <n>                 # the retarget fires the full battery
  ```

- **One battery for a whole stack**: merge each piece into its parent on local gates, retarget only the top PR to `develop`.

### CI runs

The question is always: does the battery I am about to trust cover the code I am about to act on?

- **Triggers.** A push to `develop` runs the full battery; the docs-only fast path (`code=false`: every changed file is Markdown, under `docs/`, or under `issues/` and named by no code) is PR-only. PRs run only when their base is `develop`. A skip count is not a diagnosis: read the `changes` job's log (`classification: code=…`). A PR with `mergeable=CONFLICTING` gets no runs: rebase. A `cancelled` PR run with no newer run means no verdict: `gh run rerun <id>`.
- **The one required check is `merge-gate`** ("Merge gate (all checks)"): skipped dependencies satisfy it, failed or cancelled ones fail it. "Require branches up to date" is OFF: a PR green on its own head may merge behind develop. Add every new CI job to merge-gate's `needs:` in `test.yml` (a `native.yml` job to `native-gate`'s), not to the ruleset. Build jobs restore compiler binaries from a cache keyed on the compiler's inputs (`.github/actions/compiler-cache-key`); the repository variable `YO_CI_NO_BUILD_CACHE=1` turns it off.
- **A push to `develop` replaces the `pending` run of each workflow and leaves a running one alone** (each tests its own commit). Do not hold a merge for a running battery; hold it only when the verdict you need, such as a release's, is on the pending run or on the exact tip. Park work by pushing the branch without opening a PR (an open PR runs on every push, draft or not).
- **Cancel runs a merge made pointless** (a squash-merged branch's runs gate nothing). Keep every open PR's runs, every running `develop` run of `test.yml` and of `native.yml`, **every `Release` run**, and every `ubsan.yml` and `fixpoint-arm64.yml` run (scheduled/dispatched on `develop`; 1–2 h to redo). Cancellation is asynchronous: re-list instead of cancelling twice. When in doubt about someone else's branch, leave it.

  ```bash
  # workflowName is NOT optional: a Release run's headBranch is `develop`.
  gh run list --limit 30 --json databaseId,headBranch,workflowName,status \
    --jq '.[]|select(.status=="queued" or .status=="in_progress" or .status=="pending")|"\(.databaseId) \(.status) \(.workflowName) \(.headBranch)"'
  gh pr list --state open --limit 50 --json headRefName --jq '[.[].headRefName]|join(" ")'
  gh run cancel <id>   # each run whose branch is not an open PR's head
  ```

- **"Yo-self" survives in two REQUIRED check names** ("Bootstrap fixpoint (yo-self self-compile)", "Self-hosted `test` subcommand (yo-self tier-1 gates)") and in artifact names like `/tmp/yo-self-bin`. Do not rename them.

### Releases

`.github/instructions/release.instructions.md` has the steps. Two rules bind everyone:

- **NEVER cancel a `Release` run**; its `headBranch` is `develop`, so check the workflow name before every cancel.
- **A release is cut only when `test.yml`, `native.yml` and `backend-c.yml` are green on the exact tip of develop.**

---

## Common pitfalls

- **`ExprInfo.value == .None`** is a runtime value; `EvalValue.UnknownVal` is a known type with an unknown value.
- **Never compare module paths with `==`**: a module's key is `std:/…`, `root:/…` (the project), `store:/<hash>/…` or `file://<abs>`, and a command without a project root (the LSP, `yo fix`) carries an entry's path as typed. Canonicalize (`canonical_module_path`) first; `module_fs_path` gives the file. Nothing that reaches the C, an id or a cache key may hold a checkout's directory (`COMPILE_TIME.path-free`, `scripts/bootstrap/worktree_gate.sh`). No text for a reader holds such a name: a message, a report or a debug line writes `module_text(&path)` or `site_text(&key)`, a text the user's program prints takes `source_display_path`, and `scripts/cli-diff-test.sh` fails a case whose output holds a name.
- **A `-O0` binary that SIGSEGVs (rc=139) on deep recursion is stack exhaustion**, not heap corruption: `main` runs on a worker thread with a 1 GiB stack and `-O0` evaluator frames are multi-MB. Use `--optimize 2`, or `YO_MAIN_STACK_MB=4096 <binary> check ./src`.
- **gcc and clang disagree on emitted-C warnings**: CI builds with clang; `-Werror=return-type` stays load-bearing under gcc, so C clean under clang can fail a gcc build. `--cc` takes only `cc|gcc|clang|zig|emcc`.
- **A tree walk over evaluated code must follow `ExprInfo.lowered_to` for lowered calls**: `try`, the clone and cast lowerings, a rewritten assignment, a `match` arm's test and the borrow pin record the nodes codegen emits there (`record_lowering` writes the durable `g_lowerings` table, `lookup_lowering` reads it when a re-evaluation overwrote the node's `ExprInfo`); the call keeps its own head in the AST, and only the recorded lowering shows the branches and carries their deferred dup and drop lists (`issues/fixed/where-constraints-arraylist-96b-leak.md`).
- **A single-expression begin block shares its AST node id with its tail expr**: the epilogue must concat, not replace, the tail's deferred lists; drop emission is idempotent through `FunctionGenerationContext.emitted_deferred_drop_ids`, never list removal.
- **A parameter is bound in three places** (`_build_def_time_body_env`, `_evaluate_funcval_runtime_call`, `check_if_function_parameter_matches_argument`). A `generic(...)` function defers its body to call time, so a new binding site must mirror the def-time binder's `own` flags; a leak reproducing only through a generic callee is this before it is codegen (`issues/fixed/dyn-box-dispose-is-emitted-with-an-empty-body.md`).
- **A new build builtin**: any use of it in `std/build.yo` (a `::` value or a wrapper body) fails the whole module under the seed (E0401, in `check ./std` and `yo build`). Land the builtin first (build files call `__yo_build_*` directly; a cli-case covers it), park the std wrapper in `plans/backlog/SEED_VERSION_AUTOMATION.md`, add it once `SEED_VERSION` carries the builtin. The repo's own `build.yo` waits for the seed too.
- **`yo install` auto-prunes stale lock entries**; the store is content-addressed (`<cache>/store/sha256/<integrity>`), reclaimed only by `yo cache gc`. Git children run with `GIT_TERMINAL_PROMPT=0` and `GIT_ASKPASS=echo`.
- **Plans state their status up top**; `plans/archive/` numbers are frozen, `plans/reference/` is authoritative.

---

## Karpathy-inspired coding guidelines

From [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills). For trivial tasks, use judgment.

1. **Think before coding.** State assumptions; if several interpretations exist, present them instead of picking silently; if a simpler approach exists, say so; if something is unclear, stop and ask.
2. **Simplicity first.** Minimum code that solves the problem: no speculative features, no abstractions for single-use code, no unrequested configurability, no error handling for impossible cases. If 200 lines could be 50, rewrite.
3. **Surgical changes.** Touch only what you must; match existing style; do not "improve" adjacent code; mention unrelated dead code instead of deleting it. Remove imports/variables your change orphaned. Every changed line should trace to the request.
4. **Goal-driven execution.** Turn tasks into verifiable goals ("fix the bug" → "write a failing test, make it pass"; "refactor X" → "tests pass before and after") and work until each one is verified.
