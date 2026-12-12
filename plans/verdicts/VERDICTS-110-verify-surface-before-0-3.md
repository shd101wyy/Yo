# VERDICTS-110 — erasure is the build's, 0.3 ships no verification pragma, and S6b becomes a default flip (D14) (Fable 5.2, 2026-12-11; revised the same day)

Status: the verdict as delivered. The maintainer asked "Can we do S6b before v0.3.0?" on 2026-12-11, then lifted the release-count limit the same day ("feel free to even have v0.2.1XX patch releases"). The coordinator's answer was: not as planned, but erasure can be decoupled from the pragma name. This verdict confirms the decoupling, moves the pragma collapse from S6b to S6a, restates S6b's gates, and does not pull S6b before the freeze.

**Adopted 2026-12-11, as revised.** The decisions are the maintainer's (maintainer, 2026-12-11): 0.3.0 does not wait for erase by default (Schedule B is not taken); S6c moves before the freeze, behind its eval, and v0.3.0 is cut right after S6c; and 0.3 ships no verification pragma (`Pragma.Proved` and `Pragma.SkipProofs`, which the first text proposed, never ship). After [`VERDICTS-112`](VERDICTS-112-delete-allow-unsafe.md) (the deletion of `Pragma.AllowUnsafe`, maintainer, 2026-12-11) the staged plan below carries UA-A in v0.2.92 and UA-B in v0.2.93, and the freeze moves to v0.2.94. The amendment text is applied in `plans/backlog/DEFAULT_ON_VERIFICATION.md` (D4, D7, D14, the pragma table, §3, §3.1, §4, §5), the ROADMAP edits in `plans/ROADMAP.md`, and the registry rows in `plans/DECISIONS.tsv`. The two findings are filed: `issues/fixed/2026-12-11-under-verify-plus-an-ensures-proved-from-a-false-assumed-clause-is-stripped.md` (probe A: `issues/repros/2026-12-11-under-verify-plus-an-ensures-proved-from-a-false-assumed-clause-is-stripped.yo`) and `issues/fixed/2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file.md` (probe B: the three `issues/repros/2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file-*.yo` files). Below, the verdict as delivered and revised; "probe" names those files.

**Revised 2026-12-11, twice decided by the maintainer after the first text was adopted.** VERDICTS-111 set the end state as no verification pragma at all, and the maintainer then ruled: "I suggest we drop pragmas like Proved and SkipProofs." The first text froze 0.3 with `Pragma.Proved` (the strict claim) and `Pragma.SkipProofs` (the opt-out); both would have been deleted at VERDICTS-111's flip. They are removed here before they ship. Changed parts are marked *Revised* or *New*. Unchanged: erasure in the build, the one erasure rule, the collapse at S6a, the freeze waiting for S6a, S6c before the freeze, S6b after 0.3, and the gates G1a and G1b.

Fact base: `origin/develop` `10b987a4d`, read. **measured** = run today with the installed `yo 0.2.86` and Z3 5.1.0, or counted on that commit; **read** = from source; **cited** = another plan's number; *Judgment* = an assessment. The lanes `origin/v0288/sf` (5 commits) and `origin/v0288/s2b` (11 commits) are built and are taken as landing in v0.2.88 unchanged.

## Verdict

**0.3 freezes with no verification pragma and one build setting. Every module is proved leniently. S6b stays after 0.3, and it deletes nothing.** (*Revised:* it read "two verification pragmas".)

| Part | Ruling | Confidence |
| --- | --- | --- |
| Where erasure lives | **In the build.** `yo compile --proved-checks keep\|erase` and `proved_checks` on the artifact configs of `std/build.yo`. Default `keep`. Both erasures follow it: the `ensures` strip and guard elision | 80% |
| The pragmas at the freeze | *Revised.* **None.** From S6a every module is proved leniently (D6's default column). No pragma claims strictness and none opts out. `Pragma.AllowUnsafe` is the memory-safety gate; *amended by VERDICTS-112:* the maintainer decided to delete it too, before the freeze | 80% |
| What replaces the strict pragma | *New.* Three things that need no name. **No fallback, no pass:** a `law`, a `lemma`, the `decreases` of a recursive `logic` function and an `ensures` clause that cannot run fail the build unless proved, in every module (D13 item 3, widened from `law`). **The harness:** a fixture's expected outcomes are asserted from `yo verify --format json`. **The ratchet:** RV-1's count of functions that are not `ok` may not rise, and a package that reaches 0 stays there | 70% |
| What replaces the opt-out | *New.* Nothing in source. In a `*.test.yo` file only the proof-only constructs are proved; its `test(...)` bodies and functions are run, not proved. A program built to fail a contract at run time is compiled with `--no-verify`, which exists, or takes the failing value from input. At S6a the tree passes the lenient mode whole: a module that does not is fixed, not marked | 65% |
| When today's three pragmas go | *Revised.* `NoContracts` in SE-A (v0.2.89). `Verify` and `VerifyOrAssert` in S6a (v0.2.91): until then a file with no pragma is not proved by `check` or `compile` at all, so they cannot go earlier | 80% |
| When the pragmas collapse | **At S6a, not S6b** (D4 amended), and *revised:* to none, not to one. Once erasure is the build's, `VerifyOrAssert` after S6a restates the default exactly, so D4's own reason deletes it there | 80% |
| `Pragma.NoContracts` | **Deleted** (*revised:* in SE-A, with no seed gate: one test file uses it). It is the one construct that removes the assert of an unproved clause, it works only in the entry file, and S6c leaves it unusable | 70% |
| `--no-guard-elision`, `yo verify --verify-mode`, `VerifyConfig.mode`, `build.VerifyMode` | **Deleted**, no alias. The first is `--proved-checks keep`. The other three pick the mode of a file with no pragma, and their only non-default value makes a module strict by invocation, which D13 forbids | 75% |
| The erasure rule | **One rule for both kinds of check, from the day the setting exists:** SAFE_MODE_5B §5.1. A check is removed only when its proof has no unenforced assumption on its path. The `ensures` strip does not follow it today (probe A) | 75% |
| The freeze | **It waits for S6a.** No earlier surface is final (*revised reason*): before S6a a file must carry `Verify` or `VerifyOrAssert` to be proved at all, and S6a is where both stop being needed | 80% |
| S6c | **Before the freeze** (it was v0.3.1), behind its eval. It is the one verification step scheduled inside 0.3.x that fails programs 0.3.0 accepts | 65% |
| S6b before 0.3 | **No, and not because of the release count.** Under this verdict S6b is one default value. Its honest gate needs evidence that cannot exist while std states nine contracts | 70% |
| S6b's gates | **G1 is restated in two halves** (the rule, and std's models and contracts checked). S3 no longer gates the flip. It decides how much the flip removes | 70% |

## What was measured

| Fact | Result | Label |
| --- | --- | --- |
| `assumed()` in `std/` | 10 lines, all in `std/collections/array-list.yo`: nine functions and one comment. "Most std bodies are `assumed()`" (§2, third bullet) is not the tree: most std bodies are uncontracted | measured |
| What std states | 2,090 functions owe a spec, 9 carry an `ensures`, all `assumed()`. 86 of 2,135 walked functions are `ok`, 81 of them vacuous | cited (VERDICTS-104) |
| Probe A: `Pragma.VerifyOrAssert`, a caller's `ensures` proved from an `assumed()` clause that is satisfiable, false and not runnable | `ok … rests on assumed: fn@a_plus.yo:3`; the binary prints `f(1) = 1` and exits 0. With no pragma: `ensures failed: r == i32(7)`, rc 134. S2's probes pass it, because the contract is satisfiable | measured |
| Why: the two erasures use different rules | Guard elision needs `obl.elidable` (`record_elidable_guard_sites`, `src/verifier/driver.yo:1205`; `src/verifier/vc.yo:1613–1645`), and every callee `ensures` counts as unenforced (`vc.yo:7775–7778`; SAFE_MODE_5B line 508). The strip takes any `Proved` clause (`_proved_ensures`, `driver.yo:1138`; the call at `:1524`) | read |
| Strict mode never splices its `ensures` asserts | `if((mode == "verify") && ensures_proved_by_task, { splice_ensures = … })`, `src/evaluator/builtins/contracts.yo:4261` | read |
| A pragma erases in the entry file only | `yo compile` arms the entry file (`src/main.yo:5719–5723`), and the mode dispatch is inside `_is_verify_target` (`contracts.yo:4242`). VERDICTS-105 measured it for `array-list.yo`: the same asserts under either pragma | read; cited |
| Probe B: `Pragma.NoContracts` | Entry file: the assert is gone (`h(1) = 1`, rc 0). Imported module: `ensures failed`, rc 134. Entry file with `--no-verify`: `ensures failed`, rc 134 | measured |
| Half of erasure is a build flag already | `--no-guard-elision` (`src/main.yo:5224`, passed at `:5799`). `yo test` compiles with `--no-verify` (`:8207`) | read |
| Lines that are a pragma (`^pragma(Pragma.X);`) | `Verify`: 198 in `tests/`, 2 in `std/` (both leave it in SF), 1 template in `src/init.yo`. `VerifyOrAssert`: 24 in `tests/`. `NoContracts`: 1 test file | measured |
| `build.VerifyMode` | An enum with the variants `Verify` and `VerifyOrAssert` (`std/build.yo:569–590`); SF keeps it and changes the default | read |
| `Optimize` | Maps to `-O` levels only. `ReleaseSafe` is documented "Optimized with safety checks" (`std/build.yo:40`) | read |
| 5B Phase 3 (erasure in an imported module) | Not started | cited (SAFE_MODE_5B line 3) |
| R1, the raw-buffer model S3 depends on | 2 to 4 weeks, elements in the integer and bool subset | cited (THEOREM_PROVING_DIRECTION R1) |
| Release cadence | v0.2.77 on 2026-11-13, v0.2.86 on 2026-12-09: 2 to 3 days a release | measured |

Probe A, as formatted by `yo fmt`:

```yo
pragma(Pragma.VerifyOrAssert);
{ println } :: import("std/fmt");

g :: (fn(x : i32, ensures((x > i32(0)) ==> (r == i32(7))), assumed()) -> (r : i32))(x);

f :: (fn(x : i32, requires(x > i32(0)), ensures(r == i32(7))) -> (r : i32))(g(x));

main :: (fn() -> unit)({
  v := f(i32(1));
  println(`f(1) = ${v}`);
});
export(main);
```

## Why erasure belongs to the build

1. **A pragma's erasure is already a property of the compile, not of the module.** It reaches the entry file and nothing else (read, and measured twice). A library that writes `pragma(Pragma.VerifyOrAssert);` "to ask for erasure" gets none in any consumer's binary.
2. **Erasure states no requirement.** VERDICTS-105 kept strictness in source because "a requirement lives in the code and fails the build when broken". Removing a proved check changes neither what compiles nor what the program means. What it changes is how much one binary trusts the verifier, and the party that builds the binary decides that. `yo check` builds nothing, so the setting has one home.
3. **A two-valued setting survives its own default flip.** A pragma that names a behaviour must be deleted when that behaviour becomes the default (D4). `--proved-checks keep|erase` has both values before and after S6b.
4. **`keep` is permanent, not transitional.** A check the verifier proved and that still fires is a verifier bug found at run time. Under `erase` the same bug is silent. With no person reading a change (AGENT_ONLY_POSITION), the mode that makes a false proof observable has to stay selectable after the flip.
5. **Half of it is there already**, under a negative name (`--no-guard-elision`), and `yo test` already decides by invocation.
6. **Not an optimization level.** `ReleaseSafe` promises safety checks, and tying erasure to `-O` would make it implicit. With `NoContracts` gone, VERDICTS-104's "no optimization level removes the assert of an unproved clause" holds with no exception: nothing in the language removes one.

**Why not keep a per-module switch.** No measurement asks for one, and it would be a second home for one fact. A per-module or per-dependency key can be added later; adding is not what the maintainer's question rules out.

## Why S6b is not pulled before the freeze

The release count is not the reason. Three things are:

1. **Nothing about 0.3's surface depends on it any more.** After D14, S6b changes `proved_checks`' default from `Keep` to `Erase`. No name goes.
2. **Its gate needs evidence that does not exist yet.** G1 reads "std reports no `assumed` outcome". Today that is nine functions, on a std that states nine contracts. A gate that holds because std claims nothing is not the gate the plan meant. The honest version needs std's contracts to exist (the D11a sweep, 2 to 3 lane-weeks, cited) and something that checks them and the encoder's built-in list model against std's bodies: R1 (2 to 4 weeks, integer and bool elements only) or RV-2 (M to L, first A3 item). That is 5 to 8 lane-weeks after S6a, about v0.2.105 to v0.2.115 at today's cadence. *Judgment.*
3. **A label that waits on a soundness gate puts pressure on the gate.** The freeze should wait for names and rules. A default value can follow when its evidence is in.

What the flip would buy today: at 4.7% of std inside the subset and five non-vacuous `ok` functions, almost no binary changes.

**S3 leaves S6b's gate list.** Under the rule below an erased check rests on no callee clause at all, so it cannot rest on an unproved std contract. S3 (and 5B Phase 3) widen what `erase` removes; each widening re-derives the rule with its own kept twins.

## D14, the text

1. **Erasure is the build's.** `yo compile --proved-checks keep|erase`; `(proved_checks : ProvedChecks) ?= ProvedChecks.Keep` on `Executable`, `StaticLibrary` and `SharedLibrary`. The value is in the artifact's input stamp. `check`, `verify` and `test` take no such option.
2. *Revised.* **No pragma states a verification mode.** From S6a every module is proved leniently: D6's default column. A function is never strict by a mark on its module.
2a. *New.* **No fallback, no pass.** The lenient mode means proved or checked at run time, never neither. A `law`, a `lemma`, the `decreases` of a recursive `logic` function and an `ensures` clause that cannot run (it quantifies, uses `==>` or a ghost collection, or calls a `logic` function) have no run-time check to keep, so each fails the build unless proved, in every module. An `assumed()` function is the one exception, and it is counted.
2b. *New.* **A test file is run, not proved.** `check`, `compile` and `build` do not prove the `test(...)` bodies and the functions of a `*.test.yo` file. Its `law`, `lemma` and `logic` definitions are proved wherever they are written. It closes DEFAULT_ON_VERIFICATION §5 item 2 the other way.
3. **One erasure rule.** Under `erase` a check is removed only when SAFE_MODE_5B §5.1 holds for it: the function is `ok`, the obligation is `Proved`, no unenforced assumption is on its path, and the body was not verified abstractly. That covers the `ensures` strip as it covers guards (rule 4, the pointer width, stays the guards' own). Under `keep` nothing is removed in any module: until S6a deletes it, strict mode splices its `ensures` asserts like every other mode.
4. **The collapse is at S6a** (D4 amended), *revised:* to no pragma. S6a's "report mode" is not a mode: it is the one module mode under the build's default. `Pragma.VerifyOrAssert`, `Pragma.Verify` and `Pragma.NoContracts` do not exist at the freeze, and nothing replaces them.
5. **No invocation picks a module's mode**, *revised:* and after S6a there is one mode to pick. `yo verify --verify-mode`, `VerifyConfig.mode` and `build.VerifyMode` are deleted. `build.verify` takes `name` and `root`. The report's `mode` key goes with the modes. `yo compile --no-verify` stays: it proves nothing, and `yo test` uses it.
6. **S6b is a default flip** (D7 amended): `proved_checks` defaults to `Erase`. Gates: G1a, G1b, G2 and S6a's. It is tied to no version and deletes nothing.
7. **The freeze waits for S6a**, and for SE before it.

```yo ignore
// build.yo: the artifact decides what happens to proved checks. No source line does.
app :: build.executable(.{ name : "app", root : "./src/main.yo", proved_checks : build.ProvedChecks.Erase });
```

## Amendment text for DEFAULT_ON_VERIFICATION

The header gains one "Amended 2026-12-11 (D14)" paragraph. The D-rows:

> | D4 | **The two pragmas are deleted at S6a.** *Amended by D14 (2026-12-11):* it read "collapse to one at the flip", meaning S6b. With erasure in the build, `VerifyOrAssert` restates the default from S6a on, and no strict pragma replaces `Verify` |
>
> | D7 | **The flip is two steps.** *Amended by D14:* report by default (S6a) is the default module mode under `proved_checks : Keep`; erase by default (S6b) changes that default to `Erase` and deletes nothing |
>
> | D14 | **Erasure is the build's; no pragma states a verification mode** (2026-12-11; [`VERDICTS-110`](../verdicts/VERDICTS-110-verify-surface-before-0-3.md)). `--proved-checks keep\|erase` and `proved_checks` decide whether a proved check is removed, by one rule (SAFE_MODE_5B §5.1) for `ensures` asserts and guards. 0.3 freezes with no verification pragma: `NoContracts` goes in v0.2.89, `Verify` and `VerifyOrAssert` at S6a. A proof with no run-time fallback (a `law`, a `lemma`, a clause that cannot run) must succeed in every module. `--no-guard-elision`, `--verify-mode`, `VerifyConfig.mode` and `build.VerifyMode` are deleted. The freeze waits for S6a |

The pragma table of §1 becomes:

> | | Today | After SE (v0.2.89–90) | After S6a | After S6b |
> | --- | --- | --- | --- | --- |
> | No pragma | `runtime` | `runtime` | proved leniently (D6); a refuted written contract fails; a proof with no run-time fallback must succeed | the same |
> | `Pragma.VerifyOrAssert` | `verify+`, erases in the entry file | proved leniently, erases nothing | deleted: it restates the default | — |
> | `Pragma.Verify` | strict, never splices `ensures` asserts | every function `ok` or the build fails (D13, SF); erases nothing | deleted (*revised*): no pragma claims strictness | — |
> | `Pragma.NoContracts` | erases every clause, in the entry file only | deleted, in SE-A | — | — |
> | `proved_checks` / `--proved-checks` | — (`--no-guard-elision` for guards) | `keep` (default) or `erase` | the same | default `erase` |

The step rows (*revised*): a new **SE** row; **SF**'s Generation B takes the two-argument builtin; **S6a** loses "an opt-out pragma is added", "the strict pragma is renamed", "the tree sweep … gets the opt-out pragma" with its ratchet, and "`--verify-mode` … settled here", and gains "deletes `Pragma.Verify` and `Pragma.VerifyOrAssert`: about 230 files lose the line; every module the tree's commands reach passes the lenient mode; test files are run, not proved (D14 item 2b)"; **S6c** reads "before the freeze"; **S6b** reads "`proved_checks` defaults to `Erase`. S; gates G1a, G1b, G2 and S6a's". §3.1's "What S6b contains" loses its second bullet. §5 item 1 is closed: no name is needed. D13 keeps items 1, 3 (widened by D14 item 2a), 5, 6 and 7; items 2 and 4 end with the strict pragma at S6a. AGENT_ONLY_POSITION RV-1 loses "the number of modules with the strict pragma … may not fall" and counts functions that are not `ok`.

§4's G1 row becomes two:

> | **G1a** erasure rests on nothing unchecked | every check `erase` removes has a proof with no unenforced assumption on its path (SAFE_MODE_5B §5.1 rule 3), for guards and `ensures` asserts; the FV job runs a kept twin for each unenforced kind (an `assumed()` clause, a callee's clause, a refinement, a `requires` that cannot run, a generic body) and `scripts/check-guard-elision.py` covers both kinds of check. **Holds from SE.** A step that lifts rule 3 (5B Phase 3; D11a's "proved or asserted at run time") adds its own twins |
> | **G1b** std's contracts and models are checked | std's baseline holds only waivers; and for each std type the encoder models natively and each std clause a lifting admits, S3 proves the body against it or RV-2 runs it under `keep`, with no disagreement and the count of proved clauses exercised stated. It replaces "no `assumed` outcome", which nine functions satisfy on a std that states nine contracts |

"Which gate holds which step": S6b needs G1a, G1b, G2 and S6a's. G4 gates the sentence "Yo code is verified by default", not the flip: a narrow erasure is safe at any coverage.

## The lanes

**SE-A (Generation A).**

| File | Change |
| --- | --- |
| `src/main.yo` | `--proved-checks keep\|erase` on `compile`, default `keep`; it replaces `no_guard_elision` (4996, 5224, 5799) and both help texts (11453, 11514). `yo verify --verify-mode` deleted (2461–2470, 2583–2595, the usage string) |
| `src/evaluator/builtins/contracts.yo` | The strict-mode suppression at 4261 goes: every proving mode splices, and the strip pass decides |
| `src/verifier/vc.yo`, `driver.yo` | The path test of `vc.yo:1613–1645` is computed for every obligation, not only for one with a guard site. `_proved_ensures` (1138) takes a clause only under §5.1. The strip (1493, 1524) runs for both proving modes and only under `erase` |
| `std/prelude.yo`, `src/evaluator/builtins/pragma.yo`, `contracts.yo` | *Revised.* No name is added. `NoContracts` is deleted with its `ignore` mode (`resolve_verify_mode`, 2259; the splice arm, 4246) and `tests/spec/pragma-no-contracts.test.yo` |
| `src/evaluator/builtins/build.yo`, `src/build-runner.yo` | The three artifact builtins accept one more argument and pass `--proved-checks`; the value joins the stamp |
| Tests | Probe A as a fixture: under `erase` the binary still stops with `ensures failed`. The elision fixtures and `scripts/check-guard-elision.py` pass `--proved-checks erase` and compare with `keep`. The CLI case `help-compile` |
| Docs | FORMAL_VERIFICATION §Modes and the elision section, BUILD_SYSTEM, both languages; `yo-syntax.instructions.md:1337`; the `AGENTS.md` line "verify-mode binaries carry no runtime asserts" and a translation row |

The lane reports one number: how many `ensures` asserts of `tests/spec/fixtures` are removed under `erase` before and after rule 3. Unchanged: a `Pragma.Verify` module with no solver still fails `compile` until S6a (its claim is unchecked), and `yo verify --elision`.

**SE-B (Generation B, on the seed that carries SE-A).** *Revised: no rename and no sweep.* `std/build.yo` gains `ProvedChecks` and the field. `__yo_build_verify` takes exactly two arguments. D14 item 2a lands here: an unproved `lemma`, `logic` termination or `ensures` clause that cannot run fails in `verify+` as an unproved `law` does since SF, and the false note "the runtime assert stays" goes for all of them. The fixture harness asserts each fixture's expected outcomes from the JSON, so that from here the strict pragma gates nothing the harness does not.

**SF Generation B, amended (v0.2.89).** `VerifyConfig.mode` and `build.VerifyMode` are deleted there. The v0.2.88 seed wants three arguments, so the wrapper passes the literal `"verify+"` and the builtin accepts two or three.

**S6a, as amended by this revision.** No opt-out pragma is added and no pragma is renamed. `Pragma.Verify` and `Pragma.VerifyOrAssert` leave the prelude and the compiler, and their lines leave about 230 files (198 and 24 test files, the nine of SF, `src/init.yo`'s template); no seed gate, because the seed reads a file with no pragma as `runtime`. `scripts/verify-both-modes.py` is deleted: one mode is left. D14 item 2b is how test files stay out. The sweep that gave failing modules the opt-out becomes a condition: every module that `check ./src`, `check ./std` and `yo build` reach passes the lenient mode. *Not measured:* how many do not today. std's 2,135 walked functions hold no failing outcome (5 `refuted` automatic obligations in uncontracted functions, which D6 keeps and reports; cited, VERDICTS-104).

## Staged plan

| Release | Verification content | Seed |
| --- | --- | --- |
| v0.2.88 | SF Generation A and S2b, as built. Unchanged | — |
| v0.2.89 | SF Generation B as amended. **SE-A** (*revised:* no pragma name added; `NoContracts` deleted) | SF-B needs v0.2.88 |
| v0.2.90 | **SE-B** (*revised:* the build field, "no fallback, no pass", the harness asserts; no rename). G3's numbers measured on `check ./src` in the default mode. VERDICTS-111's wrap rule (every raw operation inside `unsafe(...)`) belongs before the freeze too, because it changes what compiles; *amended:* it lands as VERDICTS-112's UA-A | needs v0.2.89 |
| v0.2.91 (v0.2.90 if G3, G5 and G6 hold by then) | **S6a** (*revised*): no pragma proves; `Verify` and `VerifyOrAssert` deleted; no opt-out; test files run, not proved; D10; D11a's plumbing and the baselines | none |
| v0.2.92 | *Amended by VERDICTS-112.* **UA-A**: the wrap rule and the pointer-passing rule in the compiler, `Pragma.AllowUnsafe` ignored, the `unwrap` ban replaced by a `requires`; the tree's wraps swept | none: the pragma lines stay |
| v0.2.93 | *Amended.* **UA-B**: the pragma lines and the variant deleted; docs, the pack and the CLI cases | needs v0.2.92 |
| v0.2.94 (it was v0.2.92) | **S6c**, if its eval passes; the docs, the pack and the CLI cases specified. **The 0.3 feature freeze** | — |
| v0.3.0 | The label release | — |
| after 0.3 | std's sweep, RV-2, R1 and S3, 5B Phase 3. **S6b** at the first release where G1a, G1b and G2 hold; the target stays v0.4.0 | no gate: a default value |

The non-verification content of the v0.2.90 row stays there. Only the freeze moves, by about two releases; *amended:* and by two more for VERDICTS-112's deletion of `Pragma.AllowUnsafe`.

**Schedule B, if the maintainer wants 0.3.0 itself to erase by default.** The design is the same and only the order changes: std's sweep, RV-2 or R1, and the G1b run go before the freeze, then S6b, then the freeze, at about v0.2.105 to v0.2.115 and a label in February 2027. I recommend against it for reason 3 above.

## ROADMAP edits

- **v0.2.89** (*revised*): "SF Generation B (`build.verify` takes a name and a root; `--verify-mode` deleted); SE Generation A (D14: `--proved-checks keep|erase` decides both erasures by one rule; `Pragma.NoContracts` deleted)".
- **v0.2.90** (*revised*): "SE Generation B (`proved_checks` in `std/build.yo`; a `lemma` or a clause that cannot run fails unless proved)". "The 0.3 feature freeze" and the S6a clause leave this row.
- **New rows v0.2.91 to v0.2.94** as in the table above; the freeze is in v0.2.94's (*amended by VERDICTS-112*). *Revised:* v0.2.91's S6a reads "report by default; `Pragma.Verify` and `Pragma.VerifyOrAssert` deleted: 0.3 has no verification pragma".
- **The paragraph under the table:** "Out of 0.3: … DEFAULT_ON_VERIFICATION S6b" becomes "S6b, which after D14 is `proved_checks` defaulting to `Erase` and deletes nothing". "DEFAULT_ON_VERIFICATION S6c in v0.3.1" becomes "std's contracts swept by v0.3.2".
- **Lane E:** "then report by default … then erase by default" gains "(erasure is a build setting, D14)".

## What would change my mind

- **The build as the home.** A measured need for one module to erase inside a build that keeps. It would add a key, and the setting would stay.
- **Rule 3 on the `ensures` strip.** SE-A's number: if `erase` then removes under a third of what `verify+` strips in `tests/spec` today, the lifting for a callee clause that can run (it is asserted, or erased under this same rule) belongs in SE and not in S6b.
- **Checks kept under `keep` in a strict module** (until S6a deletes the mode). A benchmark in the tree that regresses and cannot pass `--proved-checks erase`.
- **The freeze waiting for S6a.** G3 failing on `check ./src` for more than about three releases, or (*revised*) S6a's whole-tree condition doing so. I would still hold, because every earlier surface carries a pragma S6a deletes. That choice is the maintainer's.
- **S6c before the freeze.** Its eval failing (VERDICTS-104's thresholds). It then returns to after the label, and 0.3.0's notes say that 0.3.1 will reject an unspecified function.
- **`NoContracts`.** The `src/` sweep missing its 5% run-time gate. Unproved asserts would then need a build mode, which is a new setting and not this pragma.
- **S6b after 0.3.** RV-2 or R1 landing before the freeze for other reasons, with G1b holding. The flip is one line and can go in the same week.
- *Revised, replacing "the names":* **no opt-out.** S6a's condition failing on modules that are not bugs: code that must hold a statically false contract outside a test file. I found none in `std/` or `src/`; the lane must look in `tests/cli-cases`. **No strict pragma.** A spec module whose strictness rests on clauses that can run, which "no fallback, no pass" does not reach. Its gate is then RV-1's count, and if a per-module count is needed RV-1 keys it by module.

## Findings

- **To file (S2):** in a `verify+` module a proved `ensures` that rests on a satisfiable, false, non-runnable `assumed()` clause is stripped; the program returns the wrong value where runtime mode stops (probe A). It is the residue of `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md`: S2 catches a contradiction only. SE-A's rule closes it.
- **To file (S3):** `Pragma.NoContracts` removes asserts in the entry file only, and in no file under `--no-verify` (probe B). Closed by the deletion in SE-A.
- *New.* **To check and file:** VERDICTS-105 measured that an unproved `law` in a `verify+` module passes with the note "the runtime assert stays" and no assert. The same reasoning (read, not probed) holds for a `lemma` and for an unproved `ensures` clause that cannot run on an ordinary function. D14 item 2a closes all of them.
- **Data:** §2's "Most std bodies are `assumed()`" and TPD's "9 of its 13 functions" describe `array-list.yo`; std holds no other `assumed()`.
- **Not ruled here:** std's sweep adds `requires` clauses to std through 0.3.x, which can fail a contracted caller that 0.3.0 accepted. The same principle reaches it. Whether the sweep belongs before the freeze is a separate question.
