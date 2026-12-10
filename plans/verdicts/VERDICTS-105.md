# VERDICTS-105 — the `--strict` flag goes; the strict pragma means "proved" (D13) (Fable 5.2, 2026-12-09)

Status: the verdict as delivered. The maintainer asked "Do we still need the `--strict` flag?" on 2026-12-09, the day [`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md) and D11a were adopted. The coordinator recommended dropping the flag and keeping strictness in source. This verdict confirms that, and adds what the recommendation needs before it is safe (six points below). The plan edits are applied in `plans/backlog/DEFAULT_ON_VERIFICATION.md` (D13), `plans/backlog/AGENT_ONLY_POSITION.md` (RV-1, RV-6) and `plans/ROADMAP.md`. One finding is filed under `issues/`. The probes are in `v105-probes/` beside this file's source.

Fact base: `origin/develop` `6fd6298e4`, read. **measured** = run today with `yo 0.2.85` built from develop `e76065f5b` against that commit's tree (the newest binary whose tree matches it; no worktree holds a binary built after #2371) and Z3 5.1.0. **read** = from source. *Judgment* = an assessment.

## Verdict

**No. The flag is deleted, and nothing replaces it on the command line.**

| Part | Ruling | Confidence |
| --- | --- | --- |
| `yo verify --strict` | **Deleted**, with no alias. It reaches one command: `check`, `compile` and `build` pass an empty deny set, so no artifact was ever built under it | 85% |
| The strict pragma | **It takes the flag's whole meaning: in a module that carries it, every function is `ok` or the build fails.** Today it is weaker than the flag (it passes `assumed` and `outside-subset`), so deleting the flag alone deletes the laws gate | 75% |
| `law` | **An unproved law fails in every proving mode, `verify+` included.** Nothing runs a law, so `verify+` has no assert to fall back to. The instructions say so today and leave it to the flag: "`unproven` has no assert fallback for a law (so `--strict` decides)". This also closes the one hole a per-file pragma opens: a new file in `spec/` that forgot it | 75% |
| `yo verify --deny` | **Deleted too.** It has no caller. "This count must be zero" is RV-1's ratchet, which lives in a file and fails `yo build` | 75% |
| `build.verify`'s `strict` field | **Deleted.** The builtin loses its fourth argument one seed later | 85% |
| The baseline | **No flag.** A baseline line that names a function of a strict module is an error. The summary splits the count into debt and waivers. From S6a to S6c a package that has a baseline file is under D11a's rule: that is how this tree is gated, with no switch | 70% |
| A package-level setting | **Not now.** No package is near "every module strict". When one is (SELF_VERIFICATION M4), it is a `yo.toml` key, read by every command | 65% |
| `--verify-mode`, `VerifyConfig.mode` | Their defaults change now (a file with no pragma is never strict). Whether they survive is S6a's, and I recommend they do not | 60% |
| Release | Generation A in v0.2.88, before S2b. Generation B in v0.2.89 | 70% |

## What was measured

| Fact | Result | Label |
| --- | --- | --- |
| What the flag adds over the pragma | `assumed` and `outside-subset` in every module; `unproven` and `infeasible` in a `verify+` module (`verify_report_is_failure`, `src/verifier/driver.yo:918`) | read |
| Where the flag applies | `yo verify` only. `_run_contract_verification` passes `ArrayList(String).new()` (`src/main.yo:947`) | read |
| Callers of `--strict` | CI: one step (`test.yml:857`), over a file that already carries the strict pragma and reports 7 `ok`. Build API: one pass-through (`src/build-runner.yo:2444`), used by one CLI case. `yo init`: a recipe line in the scaffolded `AGENTS.md`; the scaffolded `build.yo` has no verify step | measured; read |
| Callers of `--deny` | None in `.github/workflows/` or `scripts/`. One CLI case tests its usage error | measured |
| Files that carry the strict pragma, run with `--strict` | 86 files (81 valid fixtures, 3 `tests/spec` test files, 2 in `std/collections`): 76 pass, 1 refutes by design, **9 fail on what the flag adds** (13 `assumed` in 5 files, 5 `outside-subset` in 4). `array-list.yo` has 9 `assumed`, `hash-map.yo` 2 `outside-subset` | measured |
| `array-list.yo` under `Pragma.VerifyOrAssert` instead | A program that imports it compiles to the same checks: 7 `ensures failed` and 3 `requires failed` asserts in the C under either pragma. A dependency's pragma does not change its run-time checks | measured |
| A false law in a file with no pragma | `yo check` exits 0. Nothing checks it until S6a | measured |
| A law the solver gives up on, in a `verify+` module | `yo verify` and `yo check` exit 0, by design (`yo-design.instructions.md:165`: "so `--strict` decides"). `check` prints `(verify+ fallback: the runtime assert stays)`, and the C holds no assert for it. `--strict` exits 1 | measured; read |
| `yo verify` on a file with no pragma | Runs it in mode `verify`, the strict one (`src/main.yo:2589`) | read |

## Where the recommendation is sharpened

1. **"Its home is `pragma(Pragma.Verify)`" is not true of today's pragma.** The pragma fails a solver give-up and a contracted body outside the subset. It passes `assumed` and an uncontracted body the walk cannot enter, which is exactly what B0 added the flag to fail. So the pragma must take those two, in the same PR that deletes the flag. Nine files in the tree then stop being strict, and that is the honest reading: `array-list.yo` holds nine trusted bodies and is not a module that "claims to be fully proved" (D3).
2. **The strict pragma is not "the module that asks for erasure".** That is `VerifyOrAssert`. The strict pragma is a claim: every function here is proved. D13 makes the claim mean that.
3. **A forgotten pragma is the same failure as a forgotten flag.** A flag over `./spec` covers a file added tomorrow, and a per-file pragma does not. The answer is to put the rule in the construct: an unproved `law` fails in `verify+` too, and from S6a every file is proved. It is needed anyway: the flag is what decides an unproved law today, and `verify+` is the mode S6b makes the default.
4. **"`--strict` ignores the baseline" could never check that a baseline holds only waivers.** A waiver is a baseline line, so a package with one waiver fails `--strict` forever. The right statement is per module: the baseline does not reach a strict module. A function there is inside the subset (it states something or is transparent) or it fails anyway.
5. **S6a's "CI fails on an `unspecified` function outside the baselines" named no switch.** The flag could not be it (item 4). The baseline file's presence is: a package that has one is under the rule.
6. **The strict claim can be withdrawn by deleting one line.** RV-1 therefore counts strict modules, and the count may not fall without a baseline edit that `yo diff` shows. It also counts `unproven`, which with the flag gone is visible nowhere else outside a strict module.

**Why not keep `--deny` as a reporting tool.** Reporting is the summary line and the JSON, which carry every count. A flag only changes the exit code, and an exit code that depends on the caller is what the position rules out: "a requirement lives in the code and fails the build when broken". **Why `build.yo`'s field goes although `build.yo` is source:** it made a module strict under `yo build <step>` and not under `yo check`, `yo verify <file>` or the editor, and it gave one fact two homes.

## D13, the text

1. **No invocation makes a module strict.** `yo verify --strict`, `yo verify --deny` and `build.verify`'s `strict` are deleted, with no alias and no deprecation window.
2. **The strict pragma means proved.** In a module that carries it, a function whose outcome is not `ok` fails `check`, `compile`, `build` and `verify`: `assumed`, `outside-subset`, `unproven`, `infeasible`, `solver-error` and a contracted body outside the subset (`subset-error`, D11a's `runtime-checked`). `refuted` and `contradictory` fail in every module, as before. A `trivial` clause there is an error from S2b.
3. **An unproved law fails in every proving mode.** A `law` that is not `ok` (`unproven`, `infeasible`, `solver-error`; it cannot be `assumed` or `outside-subset`) fails the build in `verify`, in `verify+` and in S6a's report mode. Until S6a, `check` and `compile` do not prove a file with no pragma, so a law there stays unchecked; S6a closes that, not SF. A `lemma` keeps today's rule: unproved, it caps what cites it at `unproven`.
4. **The baseline does not reach a strict module.** A line that names one of its functions is an error.
5. **A file with no pragma is never strict.** `yo verify` runs it in `verify+` (report mode after S6a), and `VerifyConfig.mode` defaults to `VerifyOrAssert`.
6. **Reporting needs no flag.** Every summary and the JSON carry each outcome's count, and the baseline count split into debt and waivers. RV-1 ratchets them, with `unproven` and the number of strict modules added.
7. **From S6a to S6c a package that has a baseline file is under D11a's rule.** S6c extends it to a package with none.

## Amendment text for DEFAULT_ON_VERIFICATION

The D-rows:

> | D3 | **`verify` stays opt-in**, for `spec/` directories and modules that claim to be fully proved. *Amended by D13 (2026-12-09):* the opt-in is the strict pragma, in the module. It read "`verify` and `--strict` stay opt-in, for CI gates, …"; `--strict` is deleted |
>
> | D13 | **No invocation makes a module strict; the strict pragma means proved** (2026-12-09; [`VERDICTS-105`](../verdicts/VERDICTS-105.md)). `yo verify --strict`, `yo verify --deny` and `build.verify`'s `strict` are deleted, with no alias. In a module with the strict pragma every function is `ok` or the build fails, in `check`, `compile`, `build` and `verify`: `assumed`, a body the walk cannot enter, a solver give-up and `infeasible` all fail there. An unproved `law` fails in every proving mode, `verify+` included, because nothing runs it. The baseline does not reach a strict module. A file with no pragma is never strict. Counts need no flag: every summary and the JSON carry them, and RV-1 ratchets them |

The pragma table's row, and one new row:

> | `pragma(Pragma.Verify);` | `verify` (strict): a solver give-up or a contracted body outside the subset fails; `assumed` and an uncontracted body outside the subset pass | From v0.2.88 (D13): every function of the module is `ok`, or the build fails. Under a clearer name at S6a | the same |
>
> | `yo verify --strict`, `--deny` | the only way to fail `assumed` and `outside-subset` | deleted in v0.2.88 (D13) | — |

Also edited: the header (one "Amended" paragraph); §2.1 (two rows D13 adds to the strict column); §2.4 items 6 and 9 (`--strict` → the strict pragma; the baseline rule); the S2b and S6a rows of §3 and a new **SF** row; §6 ("`--strict` keeps its meaning" → the gate is the pragma); and §6's "(D12)", which is FORMAL_VERIFICATION's D12 and now says so. D11's superseded text is kept as decided.

## The lane (SF): what is deleted, and what replaces each caller

| File | Change |
| --- | --- |
| `src/main.yo` | Delete the `--strict` and `--deny` arms (2523–2565), the `strict` and `denied` locals (2438–2441), the usage string's two options (2570), the `strict —` line (2809–2816), the `strict` and `denied` JSON keys (2878, 2911–2914), and both help texts (11129–11136, 11141, 11165–11172, 11177). The default `--verify-mode` becomes `verify+` (2589). No fallback note for a law (947–958) |
| `src/verifier/driver.yo` | `verify_report_is_failure` and `verify_report_is_degraded` lose `denied`. Mode `verify` fails every outcome but `ok`. A law's report fails unless `ok`, in `verify+` too, by the report's kind and not by its id's text. `is_verify_outcome_name` goes with its last caller |
| `std/build.yo` | Delete `VerifyConfig.strict` (587–590). `mode` defaults to `VerifyOrAssert`. Generation A passes the literal `false` as the fourth argument (610) |
| `src/evaluator/builtins/build.yo`, `src/build-runner.yo` | Delete `BuildVerifyConfig.strict` (171) and the `--strict` pass-through (2444–2446). `__yo_build_verify` (1325) takes three arguments, and in Generation A a fourth that must be `false` |
| `src/init.yo` | The recipe and `spec/README.md` say `yo verify ./spec` (168, 172, 179, 219, 367). `spec/example.yo` already carries the pragma |
| `.github/workflows/test.yml:846–857` | The laws gate runs `/tmp/yo-stage1 verify ./tests/spec/verify-straight-line.test.yo` with no flag. Stage 1, because the seed's pragma is the lenient one |
| Nine files | `std/collections/array-list.yo`, `hash-map.yo` and the fixtures `assumed-body`, `assumed-satisfiable-callers-list-it`, `dml-list-get`, `result-any-error`, `spec-alias-generic`, `trait-impl-clauses`, `uncontracted-outside-subset` move to `Pragma.VerifyOrAssert`. Then re-run the 95 strict negative fixtures and `scripts/verify-both-modes.py` |
| Tests | `tests/internal/verifier.test.yo:705–745` rewritten for the rule; `init.test.yo:148–159`; `build-runner.test.yo:180, 213`; CLI case `build-verify-dry-run` loses `strict : true`; `verify-deny-unknown-outcome` is deleted. New: a strict module with an `assumed` function fails `check`; an unproved law fails in `verify+` (the filed issue's test) |
| Docs | `FORMAL_VERIFICATION` and `BUILD_SYSTEM` in both languages; `yo-design.instructions.md:162, 165`; an `AGENTS.md` translation row (`--strict`, `--deny`, `strict : true` → the strict pragma). One-line edits where a backlog plan names `--strict` as an exit: SELF_VERIFICATION, PROVEN_CORE, THEOREM_PROVING_NEXT, LOGIC_PROGRAMMING_ADOPTION_CANDIDATES, INIT_AGENT_SCAFFOLD, YO_CONTEXT |

## Release and seed split

- **Generation A, v0.2.88, before S2b** (S2b then builds no `--deny trivial`). Everything above. Three seed facts:
  - The seed of that release (v0.2.87) evaluates the tree's `std/build.yo`, and its `__yo_build_verify` wants four arguments. So the wrapper keeps passing four, with `false`. The `strict` field can go at once: the repository's own `build.yo` has no verify step.
  - The seed's pragma is lenient and the tree's is strict. The tree satisfies both, so the pragma needs no split. A seed-run CI step keeps the old rule until the bump, which is why the laws gate moves to stage 1.
  - The same PR removes the flag from the workflow, or the step breaks when v0.2.88 becomes the seed.
- **Generation B, v0.2.89, once `SEED_VERSION` is v0.2.88:** `std/build.yo` passes three arguments and the builtin takes exactly three. Parked in `SEED_VERSION_AUTOMATION.md` by the Generation A PR. If `yo check ./std --std-path ./std` with the v0.2.87 seed accepts the three-argument call, the lane collapses both into A.
- **S6a (v0.2.90)** settles `--verify-mode` and `VerifyConfig.mode`, renames the pragma, and carries items 4, 6 and 7.

## Other flags of the same kind

`yo test` and `yo build` have no `--strict` of their own. Flags and variables where the invocation decides how hard a gate is:

| Flag | What it does | Ruling |
| --- | --- | --- |
| `yo verify --verify-mode`, `VerifyConfig.mode` | Picks the mode of a file with no pragma; today's default is the strict one | Defaults change in SF. Delete at S6a (60%) |
| `yo check --test-bodies` | Off by default: errors in a test body are swallowed, because the trial has false positives | Same argument, not ruled here. Fix the trial, then make it the only behaviour |
| `--require-solver`, `YO_REQUIRE_SOLVER=1` | Without it a missing solver is one line and exit 0 | Same argument, about the machine and not the source. It belongs to RV-6 (`issues/fixed/2026-12-09-yo-verify-exits-0-when-it-proved-nothing.md`) |
| `--locked`, `--frozen` | Fail when the lock file would change | Listed only. The lock file is the requirement, and the flag says who may rewrite it |
| `compile --no-verify`, `YO_TEST_LEAK_VERDICT=0` | Weaken a default | Not the same kind. The default is the strict side |

## What would change my mind

- **The flag.** A caller that needs a different strictness than the source states and that a JSON count cannot serve. I found none in the tree.
- **The pragma taking `assumed`.** S3 reporting a real module that must fail on a solver give-up while it still holds an `assumed()` body, and RV-1's `unproven` count not being enough for it.
- **Unproved laws failing in `verify+`.** More than a handful of laws in the tree that are `unproven` by design. I found none; the 86-file census has no unproven law.
- **No package-level setting.** TD-1's harness showing that models leave the pragma off new modules of a package that is meant to be strict, or SELF_VERIFICATION reaching M4.
- **The two generations.** The seed check above.
- **Not measured, and the lane must:** the docs' examples and the 95 strict negative fixtures under the new rule.

## Findings

- **Filed:** `issues/fixed/2026-12-09-an-unproven-law-in-a-verify-plus-module-is-told-its-runtime-assert-stays.md` (S3). The note is false for a law. That the law passes is today's design, and D13 item 3 changes it.
- **Not a bug:** with a binary built before #2371 and the tree after it, `tests/spec/fixtures/valid/dml-list-get-pop.yo` reports two `subset-error`. With a binary and tree of the same commit (`e76065f5b`) it reports four `ok`. #2371's claim for the tip is not re-measured here.
- **Data:** every develop-built worktree binary I found predates #2371, including the one in the worktree whose head is `2c1dc51ab`. `v87-rm3-build`'s binary holds #2371 but is a branch build that cannot load develop's prelude.
