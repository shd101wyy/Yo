# Verification on by default

> **Amended 2026-12-19 (maintainer; [`PROOF_KERNEL.md`](PROOF_KERNEL.md)):** from K0 (v0.2.92) no build fetches or calls a solver: D9 is superseded, G3 and D16's overhead work are dropped, and a contract is a check at run time. S6a and S6c stand. S6b (erase by default) and D15 (proved by default) wait for the kernel path to reach parity (K6), and have no release until then.

> **Amended 2026-12-24 (design adviser; [`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md); PROOF_KERNEL §11):** proving and erasure no longer wait for K6. The builds report what they proved from step KR (target v0.2.98) and `--proved-checks erase` returns at step KE (target v0.2.99), with `keep` as the default. S6b is still "the default becomes `erase`" and has its own gates (G1a and G1b below, as restated), not K6. What waits for K6 is D17's rule (a clause nothing runs must be proved) and D15. Erasure is per check (PROOF_KERNEL §11.5), which replaces SAFE_MODE_5B §5.1's rule 2; a `requires` stays at its entry until KE2; no setting removes a check in a `yo test` build. The maintainer may overturn it.

> **Amended 2026-12-21 (maintainer; PROOF_KERNEL K-D7):** `yo verify` is deleted at K0, with `--proved-checks`, `proved_checks` and `build.verify`. Where this plan says `yo verify`, read `yo check` from K6; D10 and D14's rules stand and are dormant until then: no command proves, and erasure returns with S6b. Between K0 and S6c nothing enforces the written-spec rule in a build or in CI; the baselines still may only shrink.

> **Amended 2026-12-22 (design advisor's ruling, adopted by the coordinator; [`VERDICTS-129`](../verdicts/VERDICTS-129-written-specs-without-a-solver.md)):** S6c enforces the written-spec rule with no solver, in a package that has a `spec-baseline.tsv` and in no other. "Specified by its definition" is read from the body's form. Written specs become the default for every package at a new step, S6d, after K6. This replaces S6c's old title, its eval and its sweep of the docs, the pack and the CLI cases.

> **Where it stands (2026-12-29, after the audit of issue #2910).** Built: S0, S2, S2b, SD, SE, S4, S6a, S6c; K0 then took the
> solver out, and PROOF_KERNEL's KR has the builds report again. Open: S6b (v0.3.2) and S6d (v0.3.5). There are no
> verification pragmas and no solver in the product. No build fails on a refuted contract (D7, as amended there). G1b no longer asks
> that std's baseline be empty (§4). Text below that says otherwise is the record of its day.

**Status: DECIDED 2026-11-13 — backlog.** The maintainer accepted the staged path of §1. The default flips only when
the gates of §4 hold; what starts first is the work that makes them hold.

**Amended 2026-11-15 (D7–D10), after the measurement of §2.2 and §2.3:** the flip is
two steps (report by default, then erase by default), S1 waits for a new S0, the
solver's distribution is a step (SD) and a gate (G6), and `yo build` proves every
module of its package (D10).

**Amended 2026-11-27 (order with SPEC_AND_PROOF, maintainer):** soundness first, then
two tracks in parallel; see §3.0.

**Amended 2026-12-01 (S1 dropped, maintainer):** `yo init` does not scaffold
`pragma(Pragma.VerifyOrAssert);`. New projects get verification through S6a (report by
default), and S6b then deletes the pragma with nothing to remove from user projects.
See D1, D8 and the S1 row.

**Amended 2026-12-09 (D11a, maintainer):** written specs are mandatory, for every
function with a body. D11 (2026-12-08, "graded") is superseded one day after it was
decided, because the project adopted [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md)
that day: no person reads a change, so no person decides case by case where a spec
matters. The mechanics are [`VERDICTS-104`](../verdicts/VERDICTS-104.md); see D11a,
§2.4, and the S2b, S6a, S6b and S6c rows of §3.

**Amended 2026-12-09 (D13):** the `--strict` and `--deny` flags are deleted, and the
strict pragma takes the flag's meaning: in a module that carries it every function is
`ok` or the build fails. An unproved `law` fails in `verify+` as well. It answers the maintainer's
question of that day, "do we still need the `--strict` flag?". The reasons, the
measurements and the lane are [`VERDICTS-105`](../verdicts/VERDICTS-105.md); see D13,
§2.1, §2.4 items 6 and 9, and the SF, S2b and S6a rows of §3. (This plan has no D12:
§6 cites FORMAL_VERIFICATION's.)

**Amended 2026-12-11 (D14):** erasure is the build's, and no pragma states a
verification mode. `yo compile --proved-checks keep|erase` and `proved_checks` on the
artifact configs decide whether a proved check is removed, by one rule (SAFE_MODE_5B
§5.1) for `ensures` asserts and guards. 0.3 freezes with no verification pragma:
`NoContracts` goes in SE (v0.2.89), `Verify` and `VerifyOrAssert` at S6a, and nothing
replaces them. A proof with no run-time fallback (a `law`, a `lemma`, the `decreases` of
a recursive `logic` function, an `ensures` clause that cannot run) must succeed in every
module, and a test file is run, not proved. `--no-guard-elision`, `--verify-mode`,
`VerifyConfig.mode` and `build.VerifyMode` are deleted. S6b becomes the default value of
`proved_checks` (D7), a new step SE (Generations A and B) carries it, S6c moves before
the freeze behind its eval, and the freeze waits for S6a. The question of that day was
"Can we do S6b before v0.3.0?": not before the freeze, and 0.3.0 does not wait for it.
The reasons, the probes and the lanes are
[`VERDICTS-110`](../verdicts/VERDICTS-110-verify-surface-before-0-3.md) as revised the
same day. The decisions are the maintainer's (maintainer, 2026-12-11): 0.3.0 does not
wait for erase by default; S6c is before the freeze, and v0.3.0 is cut right after it;
and no verification pragma ships, neither a strict one nor an opt-out. See D4, D7, D14, the pragma table of §1, the SE, SF,
S6a, S6c and S6b rows of §3, §3.0, G1a and G1b of §4, and §5 items 1 and 2.

**Amended 2026-12-11 (D15):** after S6b the default becomes proved, at step S7 of
[`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) ([`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md)).
This plan ends at S6b; D2 is reversed there.

**SD built 2026-11-26, rebased and CI-built 2026-12-01** (branch `v0283/sd`, for
v0.2.83): the release builds the pin itself for its six targets and publishes it
next to the bundles; the installers, `yo version install` and `yo build` fetch it;
a missing or broken solver is one line per run; `--require-solver`; the solver is
in the build stamp. All six static builds are green in CI (`solver.yml`, run
46578727733). G6 is wired into the release and holds once the first release that
carries it has six green `solver-smoke` legs (§3, the SD row; §4, G6; §5 items 8
and 9).

**S6a built 2026-12-18** (branch `v0291/s6a`, for v0.2.91): report by default. Every
module a command proves runs the one proving mode, the two verify pragmas are E0402 and
`yo fix` deletes them, test files run and only their laws, lemmas and logic functions are
proved, `yo build` proves its package, and std and the compiler are gated against their
`spec-baseline.tsv` (§3, the S6a row).

**S4 ended 2026-12-12 (v0.2.88):** G3's two bounds are set from the first measurement on
the compiler's front end and re-derived by the `verify-src` job
(`scripts/verify-overhead-g3.sh`); S4-3 stays unbuilt because that measurement does not
call for it (§3.2, the last part; §4, G3).

**SE Generation A built 2026-12-12** (branch `v0289/se`, parked for v0.2.89):
`yo compile --proved-checks keep|erase` (default `keep`) replaces `--no-guard-elision`;
every proving mode splices its `ensures` asserts, and under `erase` the strip and guard
elision follow SAFE_MODE_5B §5.1, computed for every obligation; `Pragma.NoContracts` is
deleted; the three artifact builtins take `proved_checks` as one more argument and the
build passes it to every compile. `yo verify --verify-mode` stays for SF Generation B,
which deletes it with `VerifyConfig.mode` (§3, the SE row). The number the SE row asks
for, measured 2026-12-13 over `tests/spec/fixtures/valid` and `elision` (the fixtures
that existed before SE; compiler counts, one per clause per exit): `erase` removes 82
`ensures` asserts under §5.1, of the 136 whose clause proved at every exit, the set the
strip took before it (60%; VERDICTS-110's "under a third" condition for a lifting in SE
does not hold).

**SE Generation B built 2026-12-16** (branch `v0290/seb`, parked for v0.2.90): `build.ProvedChecks`
and `proved_checks` on the three artifact configs; `__yo_build_verify` takes exactly two arguments; "no
fallback, no pass" (D14 item 2a): an unproven `law`, `lemma`, recursive `logic` function or `ensures`
clause that cannot run fails in every mode (an `assumed()` lemma passes), with no "the runtime assert stays"
note; `scripts/verify-both-modes.py` asserts each valid fixture's expected outcomes. G3 measured on
`check ./src` in the default mode: 1.887 times the unverified work and 1.47 times its RSS, so G3 does not
hold on the whole compiler (the front end's 1.129× and 1.164× still hold); the measurement found and fixed
a `yo check` that proved only the targets no earlier target imported (§3.2, the last part; §4, G3). §3, the
SE row. By D16 the whole-compiler number does not gate S6a.

**Amended 2026-12-16 (D16, D17):** G3 does not gate S6a (D16, maintainer: "I want the feature shipped"). On
`check ./src` it is measured and reported by `scripts/verify-overhead-g3.sh --scope src`, and its 1.25× bound is
the target of an optimization after 0.3 (§4, G3); the front-end step in the `verify-src` job stays as it is.
"No fallback, no pass" covers every obligation nothing checks at run time (D17, Fable's ruling on the lane
`seb`'s questions): D14 item 2a is widened in v0.2.91, in one PR before S6a. See D16, D17, the S6a row of §3,
§3.0, "What S6a contains" and G3 of §4.

**D17 built 2026-12-16** (branch `v0291/d14w`, parked for v0.2.91): D14 item 2a widened to every
obligation nothing checks at run time. A call's obligation for a callee's `requires` that cannot run, or
a lemma's, carries `VcObligation.no_fallback` (`requires#N@row:col`); an unproved one fails the caller,
and a caller the walk cannot enter fails on such a call all the same (`unwalked_call_without_check`). An
`impl-variance@` report that is not `ok` fails (`no_fallback` `variance`). A coroutine's `yields` or
`completes` clause that cannot run is accepted under either verify pragma and fails unless proved at
every site (`yields#N`, `completes#N`); an `accepts` that cannot run stays E0948. Closes
`issues/fixed/2026-12-16-an-unproven-call-to-a-requires-that-cannot-run-is-told-its-runtime-assert-stays.md`.

**SF Generation B built 2026-12-13** (branch `v0289/sfb`, parked for v0.2.89; §3, the SF
row): `build.verify` takes `name` and `root` (`VerifyConfig.mode` and `build.VerifyMode`
deleted) and `yo verify --verify-mode` is deleted; a file with no pragma verifies in
`verify+`, and the wrapper passes the literal `"verify+"` while the v0.2.88 seed's
builtin still requires three arguments (the tree's accepts two or three; SE Generation B
makes it exactly two).

Filed the same day as a design question and promoted to a plan when the verdict was
given. (The file is not called `VERIFICATION_BY_DEFAULT`: that abbreviates to "VBD",
which already names VALUES_BY_DEFAULT.) Tree citations are to `origin/develop`
`0f82f79ee`; measurements were taken with `yo 0.2.77` and Z3 5.1.0 on 2026-11-13 unless
dated otherwise. *Judgment* marks an assessment.

## 1. The decision

When this was decided, a module was verified only when it carried `pragma(Pragma.Verify);` or
`pragma(Pragma.VerifyOrAssert);`, and with no pragma contracts and the automatic bounds, division and shift
checks were runtime assertions. The pragmas are gone since v0.2.91 (E0402).

Yo is written mostly by language models, and a model gains more from a counter-example
at compile time than a human does. So proving becomes the normal path, and a pragma
becomes how a module leaves it.

| # | Verdict (maintainer, 2026-11-13) |
| --- | --- |
| D1 | **Staged.** The language default flips later, behind gates. *Amended 2026-12-01 (maintainer):* the first stage, `yo init` scaffolding the pragma, is dropped (S1); new projects get verification through S6a |
| D2 | **The default mode is `verify+`, never `verify`.** A solver limit must not fail a build. *Reversed at S7 by D15: a give-up at the deterministic budget then fails the build* |
| D3 | **`verify` stays opt-in**, for `spec/` directories and modules that claim to be fully proved. *Amended by D13 (2026-12-09):* the opt-in is the strict pragma, in the module. It read "`verify` and `--strict` stay opt-in, for CI gates, …"; `--strict` is deleted. *Amended by D14 (2026-12-11):* the strict pragma is deleted at S6a with no replacement |
| D4 | **The two pragmas are deleted at S6a.** *Amended by D14 (2026-12-11):* it read "collapse to one at the flip. Until then both stay exactly as they are", meaning S6b. With erasure in the build, `VerifyOrAssert` restates the default from S6a on, and no strict pragma replaces `Verify` |
| D5 | **This track leads lane E after VBD** ([`POST_VBD_PLAN.md`](../archive/POST_VBD_PLAN.md) phase 0, archived) |
| D6 | **The default keeps the runtime guard of an unannotated partial operation and reports it; the strict pragma rejects it** (§2.1) |
| D7 | **The flip is two steps** (maintainer, 2026-11-15). *Report by default* (S6a): with no pragma the compiler proves what it can, fails the build on a refuted written contract, and keeps every runtime check. *Erase by default* (S6b): the default also removes the checks it proved, behind G1 and G2. D4's collapse to one pragma happens at S6b. *Amended by D14 (2026-12-11):* report by default (S6a) is the default module mode under `proved_checks : Keep`; erase by default (S6b) changes that default to `Erase` and deletes nothing, behind G1a, G1b and G2; D4's collapse happens at S6a. *Amended 2026-12-29:* "fails the build on a refuted written contract" went with the solver at K0. The report never says "refuted" (`PROOF_KERNEL.KR-report`); a contract is refuted by a run, and `yo test --props` looks for one (PROOF_KERNEL §11.2). So the "refuted" rows of §2.1's table are dormant |
| D8 | **S1 waits for S0** (maintainer, 2026-11-15): the `verify+` defect found by §2.2 is fixed and every valid fixture runs in both modes before `yo init` scaffolds the pragma. *Amended 2026-12-01 (maintainer):* S1 is dropped, so D8 no longer gates anything; S0 stays done and its both-modes sweep still guards the default |
| D9 | **The solver must run wherever `yo` runs before the default depends on it** (maintainer, 2026-11-15): step SD, gate G6 (§2.3) |
| D10 | **Which command proves which module** (maintainer, 2026-11-15; §5 item 11). `yo build` proves every module of the package it builds, once each. `yo check <file>` proves that file. A dependency, std included, is not proved by its consumer: its contracts are the consumer's assumptions. *2026-12-29:* a consequence for S6b is that std's own checks stay in a user's program; whether that stays so is [asked](../../issues/questions/2026-12-29-who-proves-the-checks-of-std-in-a-users-program.md) |
| D11 | *Superseded by D11a, 2026-12-09.* **Written specs are graded, not mandatory** (maintainer, 2026-12-08; §2.4, "D11, superseded"). The default requires no written spec: "no runtime error" is every function's spec, through the automatic obligations. `yo verify` marks an exported `ok` function with no non-trivial `ensures` as `unspecified`, and an `ensures` that holds for any body as `trivial`. Both are counted, `trivial` is a warning, and `--strict` denies both. Neither pragma changes, and D6's table stands |
| D11a | **Written specs are mandatory, for every function with a body** (maintainer, 2026-12-09; §2.4; mechanics: [`VERDICTS-104`](../verdicts/VERDICTS-104.md)). A function that returns a value or takes a `&mut` parameter is specified by a contract (an `ensures` clause that is not trivial and that the solver or a run-time assert checks), by its definition (its body would be a legal `logic` body, §2.4 item 2), by its trait, or by being specification (`logic`, `lemma`, `law`). Any other is `unspecified`. `unspecified` is an error in a package that has a baseline file, except for a function the file names, and in every package from S6d (amended 2026-12-22, [`VERDICTS-129`](../verdicts/VERDICTS-129-written-specs-without-a-solver.md)); the file may only shrink, and a stale line is an error. `assumed` stays a count. An `extern` or `c_include` declaration owes nothing and may not carry a contract; the function holding the `unsafe(...)` call owes one. D6's table stands |
| D13 | **No invocation makes a module strict; the strict pragma means proved** (2026-12-09; [`VERDICTS-105`](../verdicts/VERDICTS-105.md)). `yo verify --strict`, `yo verify --deny` and `build.verify`'s `strict` are deleted, with no alias. In a module with the strict pragma every function is `ok` or the build fails, in `check`, `compile`, `build` and `verify`: `assumed`, a body the walk cannot enter, a solver give-up and `infeasible` all fail there. An unproved `law` fails in every proving mode, `verify+` included, because nothing runs it. The baseline does not reach a strict module. A file with no pragma is never strict. Counts need no flag: every summary and the JSON carry them, and RV-1 ratchets them. *Amended by D14 (2026-12-11):* the strict pragma is deleted at S6a, so the rules that name it end there; the unproved `law` failing in every mode is widened to every proof with no run-time fallback |
| D14 | **Erasure is the build's; no pragma states a verification mode** (maintainer, 2026-12-11; [`VERDICTS-110`](../verdicts/VERDICTS-110-verify-surface-before-0-3.md)). `--proved-checks keep\|erase` and `proved_checks` decide whether a proved check is removed, by one rule (SAFE_MODE_5B §5.1) for `ensures` asserts and guards. 0.3 freezes with no verification pragma: `NoContracts` goes in v0.2.89, `Verify` and `VerifyOrAssert` at S6a. A proof with no run-time fallback (a `law`, a `lemma`, a clause that cannot run) must succeed in every module. A test file is run, not proved. `--no-guard-elision`, `--verify-mode`, `VerifyConfig.mode` and `build.VerifyMode` are deleted. The freeze waits for S6a |
| D15 | **After S6b the default becomes proved** (maintainer, 2026-12-11; [`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md); plan: [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md)). At S7 the lenient fallback is deleted: a function with a body is `ok`, or it contains `unsafe(...)` and its contract is asserted at run time, or the build fails. No pragma and no list exempts a function. A test file is run, not proved. S7 waits for `std/` and `src/` to be clean |
| D16 | **G3 is measured on `check ./src`, not a gate on S6a** (maintainer, 2026-12-16: "Let's not worry about the overhead? I think this is something we could optimize in the future. I want the feature shipped."). `scripts/verify-overhead-g3.sh --scope src` measures and reports the default mode's overhead on the whole compiler (1.887 times the unverified work and 1.47 times its peak RSS, 2026-12-16); S6a does not wait for it. The 1.25× bound is the target of an optimization after 0.3 (§4, G3). The front-end step in the `verify-src` job stays as it is. *Amended 2026-12-18 ([`EVALUATOR_PERFORMANCE`](EVALUATOR_PERFORMANCE.md) D2):* the profile D16 left for later found one function, the recursion-clique prepass, behind about 85% of the overhead, and its fix (EP14) lands in v0.2.91, ahead of S6a: measured on one copy with two binaries, the work factor went from 1.938× to 1.105× (13,535 G to 7,724 G instructions:u over 6,983 G unverified) and the RSS factor stayed at 1.47× (4,182 MB to 4,198 MB over 2,857 MB). Whether the 1.25× bound gates again is the maintainer's call; the RSS factor is still above it |
| D17 | **"No fallback, no pass" covers every obligation nothing checks at run time** (Fable ruling 2026-12-16 on SE Generation B, rulings 2–4; built in v0.2.91, before S6a). D14 item 2a also covers a call-site obligation for a callee's `requires` that cannot run (or a lemma's: nothing runs a lemma), a trait-variance obligation, a written `decreases` measure (of a recursive function or a loop: nothing checks termination at run time; amended 2026-12-18 by Fable's ruling on S6a's Q12, `~/Workspace/Yo-wt/v0273/fable/VERDICTS-S6A-Q11-14.md`), and a coroutine's per-step `yields`/`completes` clause that cannot run: each fails unless proved, in every proving mode. Such a per-step clause is accepted in every proving module, not only under the strict pragma; an `accepts` that cannot run stays E0948. A body the walk cannot enter owes its calls all the same (the walked-or-not parity an `ensures#N` has). The rule binds runs that have a solver; a solver-less run passes with G6's one line |
| D18 | **The frame of a call is its `&mut` arguments** (Fable ruling 2026-12-18 on S6a's Q13 and its amendment; built in v0.2.91, before S6a). No other value the caller owns or borrows is havocked, so a refutation never rests on a change the program cannot make: a value has one owner (VALUES_AND_OWNERSHIP), so a callee that is not passed a list cannot reach it. The open-frame havoc of every list in scope (`_callee_frame_open`, its classifier and the subset error for a call inside a contract clause that existed for it) and the rule that a body relates each list parameter it mutates with `old(...)` are deleted: both rested on "every `ArrayList` is a reference". The routes around the rule are outside the subset: a walked body reads no module-level global, a call through a closure or a function value is not walked, and a `&mut` argument must be a plain name. A value reached without a `&mut` argument — a cell's payload, a closure's `&mut` capture, a by-value holder whose type carries an origin — is not rebound, and that is sound only while each stays outside the subset; bringing one in must extend the frame to it (a by-value parameter whose type carries an origin, `type_carries_origin`; a closure's captured places). *Amendment (route 4):* a value of a type parameter is passed through and never compared: `==` and `!=` on a sort that holds one (an `Option(T)`, a tuple, a list element, a trait object, or a value enum with a payload the walk gives no sort, such as an `f64` or an `Rc`) are calls of an uncontracted member, outside the subset like any other, because an instance's `Eq` need be neither reflexive (`f64`) nor a function of its operands alone (a shared cell). A concrete call site evaluates a generic callee's clauses at its own types and proves through them as before. The frame havoc had hidden the shared-cell case; the reflexive case was a false proof on develop (`issues/fixed/2026-12-18-a-generic-a-eq-a-is-proved-and-is-false-at-f64-nan.md`) |

The pragma table, as amended by D14 (2026-12-11). 0.3 ships no verification pragma, and
erasure is the build's `proved_checks`:

| | Today | After SE (v0.2.89–90) | After S6a | After S6b |
| --- | --- | --- | --- | --- |
| No pragma | `runtime` | `runtime` | proved leniently (D6); a refuted written contract fails; a proof with no run-time fallback must succeed | the same |
| `Pragma.VerifyOrAssert` | `verify+`, erases in the entry file | proved leniently, erases nothing | deleted: it restates the default | — |
| `Pragma.Verify` | strict, never splices `ensures` asserts | every function `ok` or the build fails (D13, SF); erases nothing | deleted: no pragma claims strictness | — |
| `Pragma.NoContracts` | erases every clause, in the entry file only | deleted, in SE Generation A | — | — |
| `proved_checks` / `--proved-checks` | — (`--no-guard-elision` for guards) | `keep` (default) or `erase` | the same | default `erase` |

**Why two steps (D7).** The reason for the default is the counter-example at compile
time (the paragraph above the verdict table). Erasing proved checks is a separate
benefit with a separate risk: a proof may rest on an `assumed()` contract that nothing
validates (§2, third bullet). Report mode is exactly as
safe as `runtime` mode is today, so it does not have to wait for std to be proved (G1b)
or for the assumption probes (G2). It needs only that the default is stable and runnable
everywhere (G5, G6). *Amended by D16 (2026-12-16):* it read "cheap, stable and runnable
everywhere (G3, G5, G6)"; G3, the cost, is measured and reported and gates nothing.

The two modes differ in one case only:

| Solver's answer | `verify` | `verify+` |
| --- | --- | --- |
| Proved | runtime check erased | runtime check erased |
| Refuted, with a counter-example | build fails | build fails |
| Gave up (budget exhausted) | build fails | build succeeds, runtime check kept |

## 2. Why the default cannot flip today

- **It is a language policy, not a flag.** An unannotated function that indexes a list
  is a compile error under both pragmas:

  ```yo
  pragma(Pragma.VerifyOrAssert);
  { ArrayList } :: import("std/collections/array_list");

  get_unchecked :: (fn(xs : &ArrayList(i32), i : usize) -> (r : i32))(xs(i));
  ```

  ```text
    refuted  fn@user_demo_plus.yo:3 [verify+]
      fn@user_demo_plus.yo:3/index-in-bounds@4:69: REFUTED  counter-example: i = #xffffffffffffffff, …
  ```

  Flipped as it stands, every partial operation must be proved safe or guarded in the
  source, and every existing program breaks. D6 settles it (§2.1): that rule is the
  strict pragma's, not the default's.
- **Most code is outside the subset.** On the compiler's own tree, 3,992 of 4,049 verify
  targets were `outside-subset` and 57 were `ok`, 50 of those vacuous
  ([`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), baseline of 2026-09-18, before VBD).
- **A proving mode is the less safe mode when an assumption is wrong.** It erases
  runtime checks on the strength of proofs that rest on `assumed()` contracts nothing
  validates
  (`issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md`:
  the same program aborts in `runtime` mode and silently returns the wrong value in
  `verify` mode). *Corrected 2026-12-11 (VERDICTS-110, measured):* this read "Most std
  bodies are `assumed()`". `assumed()` occurs only in `std/collections/array-list.yo`
  (nine functions); most std bodies are uncontracted.
- **Memory at scale.** `yo verify ./src` peaked at 9.33 GB and 195 s (2026-09-18)
  against 1.72 GB for `check src/main.yo` ([`POST_VBD_PLAN.md`](../archive/POST_VBD_PLAN.md) §0).
  Incremental verification (SELF_VERIFICATION lever L8) is not built.
- **An obligation the solver cannot decide is slow once.** One nonlinear
  `ensures(r <= (a * c))` over `u32` made a cold `yo compile` take 102 s under
  `Pragma.Verify` (the build failed: `UNPROVEN unknown: rlimit exhausted`) and 108 s
  under `Pragma.VerifyOrAssert` (the build succeeded: "verify+ fallback: the runtime
  assert stays"). The verdict is cached: the second compile took 14 s.

What is *not* an obstacle: solver time on ordinary code. A three-function module checks
in about 7 s with or without the pragma; the time is the prelude, and its three queries
take 91 ms.

### 2.1 An unannotated partial operation under the default (D6)

The question was what a default-on build does with an index, a division or a shift in
a function that carries no contract. The two answers considered:

- **(a) A compile error**, as both pragmas behave today: every such operation is proved
  or guarded in the source. It turns the flip into a migration of every program.
- **(b) Keep the runtime guard and report it.** A refuted automatic obligation in an
  uncontracted function means "some caller could pass a bad value", which is not a bug
  in that function.

**Verdict (maintainer, 2026-11-13): (b) for the default, (a) for the strict pragma.**

| | Default (`verify+`) | Strict pragma (`verify`) |
| --- | --- | --- |
| Automatic obligation, proved | guard erased | guard erased |
| Automatic obligation, refuted, function has no contract | guard kept, site reported | build fails |
| Automatic obligation, refuted, function has a contract | build fails | build fails |
| A written `requires` / `ensures` / `invariant` / `assert`, refuted | build fails | build fails |
| Any obligation the solver gives up on | check kept, reported | build fails |

- The flip then changes no accepted program's behaviour: it erases the checks it can
  prove away and gives a counter-example for every contract the author wrote.
- Under D7's first step (S6a) the two "guard erased" cells of the default column read
  "guard kept". Nothing else in the table changes, and S6b restores them.
- The tree has this treatment already for overflow obligations, which are
  elision-only: "the compile still succeeds, the function is still `ok`, and the
  overflow guard stays" (`tests/spec/fixtures/elision/add_unbounded_kept.yo`). D6
  extends it to the other automatic obligations of an uncontracted function.
- "Has a contract" means the function writes at least one `requires`, `ensures` or
  refinement. An author who states a precondition has said what callers may pass, so a
  bad index under that precondition is a bug in the function.
- The kept guards are what the per-site report of
  [`PROVEN_CORE.md`](PROVEN_CORE.md) §8 item 4 lists, and the strict pragma is how a
  module claims it has none.
- A function with no contract is not refused for a partial operation it does not
  prove — the run-time check is kept and the report names the `requires` that would
  prove it; the same holds for a call's `requires`, whose check is the callee's entry
  assert. A `requires` that cannot run (D17) has no entry assert to keep and still
  fails.
- *Added by D13 (2026-12-09):* the strict column has two more failing rows. An
  `assumed()` function fails there, and so does a body the walk cannot enter, with a
  contract or without one. Before, only `yo verify --strict` failed them, and that flag
  is deleted. A `law` follows the strict column in every module that is proved: nothing
  runs it, so it has no check to keep.

### 2.2 What it costs, measured 2026-11-15

Measured with `yo 0.2.77` and Z3 5.1.0 on the 64 GB Linux box (32 cores, other
jobs running, so wall times carry a few seconds of noise). *Judgment* marks an
extrapolation.

**On today's code the cost is close to zero, because the coverage is.** `yo
verify --no-cache` against `yo check` on the same path:

| Path | `check` | `verify` | Functions | Outside the subset | Solver queries |
| --- | --- | --- | --- | --- | --- |
| `std/collections` | 19.3 s, 294 MB | 19.4 s, 351 MB | 13 | 3 (9 more `assumed`) | 0 |
| `std/string` | 5.6 s | 5.6 s | 179 | 175 | 0 (6 with `--elision`) |
| `std/encoding` (7,118 lines) | 46.2 s, 291 MB | 54.8 s, then 44.5 s, 344 MB | 281 | 250 | 0 (6 with `--elision`) |
| `std/fmt` | 10.5 s | 10.6 s | 78 | 78 | 0 |
| `src/lexer.yo` | 40.9 s, 316 MB | 38.2 s, 309 MB | 6 | 6 | 0 |
| `src/parser.yo` | 43.7 s, 322 MB | 64.2 s loaded, 46.2 s on the next run, 324 MB | 52 | 52 | 0 |
| `src/formatter.yo` | 41.8 s, 354 MB | 39.7 s, 356 MB | 57 | 54 | 0 |

The 31 `ok` functions of `std/encoding` have no obligation at all. The reasons
a function is outside the subset, in `std/encoding`: 148 "parameter outside
the integer/bool/array subset", 57 "call to a callee without contracts", 15
"untyped expression". The three compiler modules give the first of these for
110 of their 112 outside-subset functions. An unannotated `while` is outside
the subset too ("while loop without a leading invariant"). With no query to
send, a run's cache state does not matter, and the differences between the
two time columns are machine load.

**Inside the subset, the cost is per obligation.** A generated module of small
contracted functions (integer arithmetic, a `cond`, a counting loop with an
invariant, a loop over an `Array`, an `ArrayList` index, a division and a
shift), with and without `pragma(Pragma.VerifyOrAssert);`, and a fresh
`YO_CACHE_DIR` for the cold runs:

| Functions (lines) | Command | No pragma | Cold cache | Warm cache | Queries |
| --- | --- | --- | --- | --- | --- |
| 71 (453) | `check` | 10.4 s | +3.9 s | +1.0 s | 120 |
| 281 (1,773) | `check` | 11.8 s | +18.3 s | +1.2 s | 480 |
| 1,121 (7,053) | `check` | 16.8 s, 308 MB | +77.1 s, 490 MB | +7.5 s | 1,920 |
| 71 (453) | `compile --skip-c-compiler` | 9.7 s | +6.9 s | none measurable | 200 |
| 281 (1,773) | `compile --skip-c-compiler` | 12.3 s | +31.6 s | +0.5 s | 800 |
| 1,121 (7,053) | `compile --skip-c-compiler` | 16.2 s, 588 MB | +125.9 s, 774 MB | +12.5 s | 3,200 |

- **A cold obligation costs about 40 ms**, and they run one after another:
  one fresh `z3` process per query through `system(3)`. Starting `z3` on a
  trivial script is 12 to 14 ms of that.
- **A warm obligation costs about 4 ms**: the walk that builds the query, its
  hash, and one cache file read. About 10 s of each "no pragma" time is the
  prelude, so the largest module itself costs about 7 s to check, and a warm
  verification doubles it.
- `compile` asks more than `check` (3.3 against 2 queries per function here)
  because it also generates the overflow obligations that let it remove a
  guard.
- Memory grew by about 185 MB (60 %) on the largest module.

**The tail is heavy.** Most obligations took 25 to 200 ms. A product of two
`i32` values whose `requires` bounds include negative numbers took 3 to 5 s
for each of its three obligations (13.6 s for one function), all proved. A
lower budget turns that into a bounded give-up: `--rlimit 200000` answers
`unproven` in about 1.1 s each, `--rlimit 50000` in about 0.35 s. §2's 102 s
example is the far end of the same tail, at the default budget of 5,000,000.

**A line shift empties the cache for the rest of the file.** A 70-function
module verified twice answers all 140 queries from the cache in 14 ms. After
one comment line is added at line 2, the third run solves all 140 again
(3.3 s): the query text names its variables by the function's path and row
(`issues/fixed/2026-11-15-one-inserted-line-invalidates-the-verify-cache-for-every-function-below-it.md`).
So for the file being edited, today's "warm" cost is the cold cost. (Fixed by
S4-1, 2026-12-01: the third run answers all 140 from the cache; §3.2.)

**The compiler at full coverage: the count is measured, the times are
*Judgment*.** Each runtime guard the compiler emits is one obligation a
verifier at full coverage would try to discharge. Counted in a `yo.c` emitted
from a develop-based worktree on 2026-11-08 (2,081,860 lines of C):

| Guard | Sites |
| --- | --- |
| overflow checks (`__yo_add_chk_*`, `__yo_sub_chk_*`, `__yo_mul_chk_*`, `__yo_neg_chk_*`) | 18,166, of which 2,368 are multiplications |
| division guards (`__yo_div_guard*`) | 1,189 |
| shift checks (`__yo_sh_chk`) | 91 |
| array index checks (`__yo_idx_chk`) | 86 |
| calls into bounds-checked container index functions | not counted exactly; several thousand |

That is 20,000 to 30,000 obligations, as an upper bound: the C counts a
generic function once per instantiation where the source would be verified
once, and a constant case folds without a query. `src/` has about 5,800
function definitions and 75 written contract clauses, so the automatic
obligations are nearly all of it.

What "verifying `./src`" means matters here. `yo compile <entry>` arms only
the entry file as a verification target; `yo check <dir>` and `yo verify
<dir>` arm every file under the directory (§5 item 11). The estimate is for every module
of `src/` being verified, against a `compile src/main.yo --skip-c-compiler`
of about 3 minutes:

| Scenario | Added time |
| --- | --- |
| today's coverage | none: no query is sent (the table at the top of this section) |
| full coverage, today's verifier, cold | 15 to 20 minutes at 40 ms each, plus the tail: 1 % of the multiplications exhausting the default budget, at about 100 s each, is another 40 minutes |
| full coverage, today's verifier, warm and no line moved | 1 to 2 minutes at 4 ms each |
| full coverage, after S4, cold, a pool of 16 | 1 to 2 minutes |
| full coverage, after S4, nothing changed | a few seconds |
| full coverage, after S4, one function edited | under a second of solving |

"After S4" assumes its three parts (§5 items 5 to 7) and position-independent
cache keys (item 12). Items 5, 7 and 12 are built (§3.2); item 6 is measured
and not needed yet. Memory is the other open cost: `yo verify
./src` peaked at 9.33 GB in September (§2) with almost everything outside the
subset, and was not re-measured here.

### 2.3 A machine without a usable solver

What `yo 0.2.77` does with `~/.cache/yo/solvers/` empty and `YO_Z3_PATH` unset:

| | `yo check` | `yo compile` |
| --- | --- | --- |
| `verify+` module | passes, one `verify: no Z3 solver found …` line | passes, same line; every contract stays a runtime assert |
| `verify` module | passes, with the hint | fails: it claims every function is proved, and nothing checks that claim (in 0.2.77 its runtime asserts were also suppressed; since SE every mode keeps them) |

Only `yo verify` downloads the solver. Three facts that matter once `verify+`
is the default:

- **The same source then builds two different programs.** A module whose
  `ensures` is false fails the build on a machine with the solver (`REFUTED`,
  with the counter-example). Without it the build passes and the program
  aborts at run time (`ensures failed: r > x`). Both are sound; they disagree
  on when the author finds out.
- **A solver that is installed but cannot run is reported once per function.**
  A `z3` that exits with a loader error gives a `SOLVER-ERROR` block for every
  function, with the loader's message repeated. The official Linux assets the
  pin names need glibc 2.39 (x86_64) or 2.38 (arm64), while the `yo` binary is
  static musl and runs on older and musl systems, so this is the case a user
  on Debian 12, Ubuntu 22.04 or Alpine meets.
- **The install is 157 MB** for a 36 MB binary: the release archive also
  carries `libz3.a`, `libz3.so` and the Java and .NET bindings, and all of it
  is unpacked.

### 2.4 Written specs (D11a)

The question was whether every function must carry a `requires`/`ensures`, since models write most Yo (`issues/fixed/2026-12-08-should-every-function-carry-a-written-spec.md`).

**Verdict (maintainer, 2026-12-09): yes. Every function with a body carries a written spec, and a function without one is a compile error.** It supersedes D11 (below), decided the day before. The maintainer's reasons: with no person in the loop ([`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md)) nobody decides case by case where a spec matters, and with exported functions only, a private helper a model got wrong has no spec of its own. The mechanics, the measurements and the probes are [`VERDICTS-104`](../verdicts/VERDICTS-104.md).

What D11 argued, and what answers it:

- **"A model meets a mandatory rule with `ensures(true)`."** Item 4 below: such a clause does not count.
- **"Outside the subset the rule pushes `assumed()`, a trusted claim every caller builds on."** Measured 2026-12-09: a written `ensures` on a body the solver cannot walk is an assert at every return, in `runtime` mode and in `verify+`. A caller's proof that uses a false one never runs past it. Only a clause that cannot run is trusted, and item 4 says it does not count.
- **Still true:** a contract written from the body restates the body, and nothing in this rule measures whether a clause says enough (item 10).

How the verifier uses a callee decides who needs a contract (`_callee_call_term` in `src/verifier/vc.yo`). Export status plays no part:

| Callee | The caller's proof |
| --- | --- |
| Has a contract | proves its `requires`, assumes its `ensures`; never reads the body |
| No contract, spec-transparent (a body in the subset with no loop, no panic and no changed argument) | reads the body as a definition |
| No contract, anything else | the caller is outside the subset. This is the first obstacle for 375 of the 2,035 std functions outside it |

The rule:

1. **Who owes.** Every module-level function and inherent method with a body, exported or not, that returns a value or takes a `&mut` parameter. After item 3's shapes that was 2,090 functions in `std/` and 6,451 in `src/` on 2026-12-09, with 9 more that carried an `ensures`. *Under S6c's form rule (item 2), measured 2026-12-24:* 1,422 in `std/`, 180 of them in the prelude, which the first count left out, and 4,180 in `src/`.
2. **What counts as a spec.** One of four; anything else is `unspecified`.
   - *A contract:* at least one `ensures` clause that is not `trivial` and that something checks. Either the solver proves it, or it is an assert at every return.
   - *Its definition:* its body has the form SPEC_AND_PROOF §4.3 asks of a `logic` body: one expression, with `:=` bindings, and no loop, assignment, early return (`try` is one), `panic` or `assert`. It has no other contract clause, takes no `&mut` parameter, holds no `unsafe(...)`, and calls itself only under a `decreases`. The form alone decides, whatever the body calls and whatever a prover can encode (amended 2026-12-22; it read "the function is spec-transparent, so every caller's proof reads its body"). An observer (`LEXICAL_HANDLERS.md` §7.4: a contract-free `self : &Self` member that a clause of its own trait reads) is specified the same way, by its definition in each `impl`, which E0637 checks; the summary counts it as its own class. A contract would make it uncallable from the clause that reads it (E0928). A contract-free trait member that no clause reads owes as before ([`VERDICTS-114`](../verdicts/VERDICTS-114-lh2-observer-definition.md)).
   - *Its trait:* an `impl` method or a trait default inherits the trait method's contract when the trait's method has one. The debt is the trait's: a trait method owes a contract, or a law of its trait that names it, once. *Built in S6c:* the trait's declaration owes, under the name `Trait.method`, when the method returns a value or takes a `&mut` parameter, declares no `ensures` and is no observer; an `impl` member owes nothing itself. A law names no trait in the language yet.
   - *It is specification:* `logic`, `lemma`, `law`.
3. **Owes nothing, by shape, and is counted by class:**
   - a declaration with no body (item 7);
   - a derived impl;
   - every function in a `*.test.yo` file, a `test(...)` body, and `main`;
   - a closure, an `io.async`, `gen` or `coro` body, and a function bound inside a body: each is an expression of the enclosing function. *Built in S6c:* a module-level function literal bound another way (a `:=` binding, a field of a record, an arm of a module-level `cond`) is named by its binding and owes like any other;
   - a function that does not return (a `never` result): no return asserts its clause;
   - a function with no value to state: a `unit`, `Result(unit, E)` or `Option(unit)` result and no `&mut` parameter. D6 still asks it for a `requires`;
   - a function with a suspended result (`Impl(Future(…))`, a generator, a coroutine): `ensures` names the future, not the value it resolves to (§5 item 14);
   - a compile-time function (a `comptime(…)` result).

   A function that takes `io : Io` and returns a value is not in this list.
4. **A clause that does not count.**
   - A clause that names neither the result nor a `&mut` parameter outside `old(...)`: it states nothing about what the function did (amended 2026-12-22; the name inside `old(...)` counted before). It is not `trivial`, and no list of tautologies is kept: `ensures(r == r)` passes until a proof decides.
   - `trivial`: the `ensures-trivial` probe proves it for any body (D11's probe, unchanged). Dormant until K6. Unsatisfiable premises read `contradictory`, as before.
   - A clause nothing checks: not proved and not runnable (it quantifies, uses `==>` or a ghost collection, or calls a `logic` function), with or without `assumed()`. A runnable clause under `assumed()` is an assert and counts.
5. **Severity.** `unspecified` is an error (E0953) in `check`, `compile` and `build`, in a package that has a baseline file (item 9), and in every package from S6d; `trivial` joins it at K6. No flag turns it on or off. The one exception is a function named in the file. `assumed`, `runtime-checked`, `unprobed` (a clause the probe cannot encode) and `restated` (a clause that is `r == ` the body's own tail expression) are counts in every summary and in the JSON.
6. **Outside the subset.**
   - A contracted function whose body the walk cannot enter is `runtime-checked` and passes. The strict pragma keeps today's failing `subset-error`. (It read "`--strict` and the strict pragma"; D13 deletes the flag.)
   - An `ok` names the run-time checked contracts its proofs used, beside the `assumed()` ones (`assumes`).
   - No optimization level removes the assert of an unproved clause.
   - `pragma(Pragma.NoContracts);` leaves its module's functions `unspecified`.
7. **Declarations.** An `extern(...)` or `c_include(...)` declaration owes nothing and may not carry a contract: nothing could check its `ensures`, and today a clause there is accepted and inert (`issues/fixed/2026-12-09-a-contract-on-a-c-include-declaration-is-accepted-and-enforced-nowhere.md`). The function that holds the `unsafe(...)` call owes one, and its clause is asserted at every return.
8. **D6 stands.** Its row for a function with no contract now applies only to functions that owe nothing and to baseline entries. Inside the subset, every other partial operation is proved or declared by a `requires`.
9. **The baseline.** `spec-baseline.tsv` beside `yo.toml`, one line per function: module path, qualified name, and an optional reason. A line with a reason is a waiver, for a function with nothing checkable to state. A line without one is debt. **The file is the switch until S6d:** a package that has one is under the rule, and a package with none is not (amended 2026-12-22). `yo fix <path> --spec-baseline` writes it: with no file, every unspecified function as a sorted line; with a file, it removes the lines that name no unspecified function and adds none. **A stale line is an error** in each module the command read: it names a function that is specified, owes nothing or does not exist, and would excuse the next function of that name. A wildcard line is not judged, nor is the line of a function the target leaves out. A new line is a hand edit: it shows in `yo diff`'s checks layer (AGENT_ONLY FL-3), and until that exists `tree-hygiene` compares this repo's two files with `origin/develop`. There is no opt-out syntax.
10. **Not checked by this rule:** whether a non-trivial `ensures` says enough. Generated inputs against the assert (AGENT_ONLY RV-2) and mutants (RV-3) measure that. An always-true `requires` is not checked either.
11. **A file in no package owes nothing**, before and after S6d (2026-12-22): with no `yo.toml` above it there is nowhere to write the one exception, a baseline line. A code block of the manual or the pack is such a file.

The three ways a function with a body is specified (checked 2026-12-09: `sq` and `area` are `ok`, and `words` is today's `subset-error`, which D11a reports as `runtime-checked`):

```yo
{ String } :: import("std/string");

// Specified by its definition: the body is one expression.
sq :: (fn(x : i32) -> i32)(x * x);

// Specified by a contract, asserted at every return.
area :: (fn(side : i32, requires((side > i32(0)) && (side < i32(1000))), ensures(r == sq(side))) -> (r : i32))(
  side * side
);

// Specified by a contract checked at run time: a String body is outside the
// subset, so the clause is an assert at every return (`runtime-checked`).
words :: (fn(text : &String, ensures(r <= text.len())) -> (r : usize))({
  mut(n) := usize(0);
  for(text.split(" "), part => {
    if(part.len() > usize(0), {
      n = (n + usize(1));
    });
  });
  n
});
export(sq, area, words);
```

```text
verify: 9 ok, 31 runtime-checked, 2 assumed, … (1 of the ok vacuous; 0 unspecified, 4 in the baseline: 1 debt, 3 waived; 0 trivial, 3 unprobed, 2 restated; 12 transparent, 7 by trait) — …
```

Steps: S2b (v0.2.88), S6a (v0.2.90), S6c (v0.2.94) and S6d (after K6), in §3. The baseline is how develop stays green while 8,541 functions are swept, not a compatibility device: a new project has none. std's baseline holds only waivers for S6d (T2, v0.3.5); `src/`'s stays as recorded debt in the whole series ([`SERIES_0_3`](SERIES_0_3.md) §8). Each sweep writes a contract from the signature, the doc comment and the tests, without the body in context, so that a disagreement between contract and body means something.

#### D11 (2026-12-08), superseded

*Kept as decided. D11a replaces every rule below except the `ensures-trivial` probe.*

**Verdict (maintainer, 2026-12-08): no. A spec is asked for where it changes an outcome, and the cheap ways around the rule are made visible.**

- **Every function has a spec already:** it raises no runtime error. The automatic obligations state it and no annotation is needed.
- **A refuted automatic obligation asks for a `requires`.** D6's report for an uncontracted function carries the counter-example and names the precondition to write (S6a).
- **An exported function owes an `ensures`.** By D10 it is all a consumer may assume. `unspecified` marks an `ok` function that is named in its module's `export(...)` (or is an inherent method of a type named there) and has no non-trivial `ensures`.
  - Not counted: a function with a `unit` result and no `&mut` parameter, a `logic`, a `lemma`, a `law`, `main`, a test body, and a trait `impl` method (its contract is the trait's).
  - It is a marker on `ok`, like `vacuous`. A function outside the subset is never `unspecified`, so the rule never asks for a contract that would need `assumed()`.
- **An `ensures` that claims nothing is `trivial`.** One probe per clause (`ensures-trivial`): the function's `requires` and parameter refinements are assumed, the result and every `&mut` parameter are fresh, and the clause is the goal. Proved means the clause holds for any body.
  - If the premises themselves are unsatisfiable, the function is `contradictory` instead.
  - A `lemma` is exempt: an empty proof is a proof. `assumed()` functions are probed.
  - The probe's cache key holds no body, so only a contract edit re-solves it. It runs at the small budget (§3.2, S4-4) and changes no verdict.
- **Severity.** Both are counted in every run's summary and JSON. A trivial clause is also a warning in `check`, `compile` and `build`. `--strict` is `--deny assumed,outside-subset,unproven,infeasible,unspecified,trivial`. The strict pragma only counts: an error there would make `assumed()` the cheapest fix.
- **No opt-out syntax.** A function whose only spec is its effect is outside the subset or exempt by shape, and a gate that does not want the rule spells its own `--deny` list.
- **Not checked:** an always-true `requires` (by D6 it only makes the function stricter), and whether a non-trivial `ensures` says enough (a law's job).

```text
verify: 9 ok, … (1 of the ok vacuous; 3 of 12 exported unspecified; 1 trivial ensures) — …
```

Steps: the probe is **S2b** (v0.2.88; it is the body-dropped conclusion probe of [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)'s vacuity gate). The export plumbing, `unspecified`, the report wording and `yo init`'s template are part of **S6a**.

## 3. The steps

In order. S0, S2 and SD need nothing else and start at v0.2.80. S1 followed S0 (D8) and is dropped (below).

| Step | What | Size | Depends on |
| --- | --- | --- | --- |
| **S0** | **Done** (branch `wip/v0281-dov-s0`). `verify+` verifies what `verify` verifies: `issues/fixed/2026-11-15-under-verify-plus-a-function-with-a-requires-no-ensures-and-a-block-body-is-not-verified.md` (the requires-only splice flattened a block body, so the walked body node had no `ExprInfo`) and `issues/fixed/2026-11-22-a-quantified-contract-clause-compiles-only-under-pragma-verify.md` (no mode splices a clause that cannot run, and none splices into a `ghost_fn`) are fixed. The both-modes sweep is `scripts/verify-both-modes.py`, a step of the formal-verification job's harness leg run with stage 1: every fixture of `tests/spec/fixtures/valid/` runs under `Pragma.Verify` and under `Pragma.VerifyOrAssert` and must prove the same set of functions. All 77 fixtures do; the known-divergence list `tests/spec/verify-both-modes-known.tsv` is empty | S to M | nothing |
| **S1** | **Dropped 2026-12-01 (maintainer):** S6a is about seven releases away, and a pragma scaffolded now would be an unbound name once S6b deletes it, leaving every user project a line to remove. New projects get verification through S6a. *Evidence kept:* with the pragma hand-added to a scaffolded project and no Z3, `check`, `build`, `build run` and `build test` pass with the `no Z3 solver found` hint; the hint is printed once per verified module rather than once per build, which G6 (§4) words as "exactly one line", an SD item, fixed by SD (`issues/fixed/2026-12-01-a-build-without-a-solver-prints-the-no-z3-hint-once-per-module.md`). Original text: `yo init` scaffolds `pragma(Pragma.VerifyOrAssert);` in the source modules it generates, and the scaffolded `AGENTS.md` says so. `src/init.yo` already scaffolds a verified `spec/` | S: `src/init.yo` plus a cli-case golden | S0 |
| **SD** | Solver distribution (D9): a static build of the pinned Z3 for each release target, published with the release, and an install that keeps only that binary; the installer and `yo version install` fetch it with the compiler, and `yo build` fetches it on first need; a missing solver and one that cannot execute are probed once and reported in one line for the build; `--require-solver` / `YO_REQUIRE_SOLVER=1` for CI; solver presence in the artifact's input stamp (§5 items 8 and 9). **Built** (2026-11-26; on develop's tree and green in CI on all six targets 2026-12-01, `solver.yml` run 46578727733): `scripts/build-static-z3.sh`, `.github/workflows/solver.yml` (called by `release.yml`), `scripts/solver-smoke.sh`; what was decided is in §5 items 8 and 9 | M | nothing |
| **S2** | **Done.** A proved result is capped by what it rests on: the satisfiability probe per `assumed()` contract (`contradictory`, a failure in every mode), the feasibility probe after a call to an `assumed()` callee (`infeasible`: the proofs on that path are voided, a failure in `verify`, the assert kept in `verify+`), and `ok` naming the assumed contracts it used (`assumes`, transitively through the run's verified callees). Cost and design: §3.1. Not in it: the entry-premise and conclusion probes of [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)'s vacuity gate | about a week | nothing |
| **SF** | **Generation A built 2026-12-10** (branch `v0288/sf`, parked for v0.2.88). As built: a law's task and report carry `is_law`, and `verify_report_is_failure` has no deny set; `yo verify`'s "nothing was proved" floor (RV-6) applies to the run's strict-pragma functions, since no flag asks for it any more; the census of every strict-pragma file with the tree binary moved fourteen more files than the nine below to `Pragma.VerifyOrAssert` (nine `tests/spec/fixtures/elision/` fixtures and five `tests/cli-cases/` verify fixtures, each with an uncontracted `main` outside the subset; `verify-dangling-z3-path-is-an-error` keeps the strict pragma, since its compile must need proofs; `arraylist-index-kept.yo` keeps the strict pragma and its `main` moves inside the subset, because in `verify+` its callee has an open frame and the obligation refutes), and `ghost-name-collision.yo` (only vacuous functions) now fails a `yo verify` of that one file. **The strict flag goes** (D13; the lane's file list and the measurements are in [`VERDICTS-105`](../verdicts/VERDICTS-105.md)). *Generation A:* `yo verify --strict` and `--deny` are deleted with their JSON keys, and `build.verify` loses `strict`. In a module with the strict pragma every function is `ok`, or `check`, `compile`, `build` and `verify` fail. A `law` that is not `ok` fails in `verify+` too (`issues/fixed/2026-12-09-an-unproven-law-in-a-verify-plus-module-is-told-its-runtime-assert-stays.md`). `yo verify` runs a file with no pragma in `verify+`, and `build.verify`'s `mode` defaults to it. Nine files that hold `assumed` or unwalked functions move to `Pragma.VerifyOrAssert`: `std/collections/array-list.yo`, `hash-map.yo` and seven valid fixtures (measured: a program that imports `array-list.yo` compiles to the same run-time checks under either pragma). The laws gate of `test.yml` runs with stage 1 and no flag. `yo init`'s recipe, the docs in both languages and the instructions are rewritten in the same PR. *Generation B built 2026-12-13* (branch `v0289/sfb`, parked for v0.2.89; D14, stacked on SE Generation A). As built: `build.verify` takes `name` and `root` — `VerifyConfig.mode` and `build.VerifyMode` are deleted — and `std/build.yo`'s wrapper passes the literal `"verify+"` as a third argument while the v0.2.88 seed's builtin still requires three; the tree's builtin accepts two or three (a third argument that is not `"verify+"`, and any fourth, are errors naming the pragma rule), and SE Generation B (v0.2.90) makes it exactly two. `yo verify --verify-mode` is deleted with its parsing, its usage text in both languages, the `runtime` message and the report's run-level `mode` key; a file with no pragma verifies in `verify+`. `scripts/verify-both-modes.py` stays until S6a: it puts each copied fixture under a mode by the pragma line the copy carries (inserted at the top of a copy whose file has none) instead of by the flag | S to M | nothing; Generation A landed before S2b |
| **S2b** | **Built 2026-12-10** (branch `v0288/s2b`, stacked on SF, parked for v0.2.88). As built: `probe_ensures_trivial` (`src/verifier/vc.yo`) and `_scan_trivial_ensures` (`src/verifier/driver.yo`) read every clause of a function that runs (not a `logic` function, a `lemma`, a `law` or an impl's variance task) from its signature; the report carries `trivial` (`ensures#N (<why>)`), `unprobed` and `restated`, the summary line and the JSON count them, and the probes are `ensures-trivial` and `requires-sat` entries of `probes[]`; a contract on an `extern`/`c_include` member is E0947. Cold cost, measured on `tests/spec/fixtures/valid` (225 functions, `--no-cache`, x86_64 Linux): probe queries 49 → 198, solver time 151.8 s → 157.4 s (+3.7%), wall 170.9/168.9 s → 176.2/174.5 s (+3%); the run flags 13 trivial clauses and 11 restated, 0 unprobed. The `ensures-trivial` probe (§2.4): one body-dropped conclusion probe per `ensures` clause, the `trivial` marker and its warning; an unsatisfiable `requires` behind a trivial clause reads `contradictory`. It records its cold cost as S2 did. *Added by D11a:* the probe runs on a function outside the subset too (its key holds no body); a clause that names neither the result nor a `&mut` parameter is `trivial` with no solver; the counts `unprobed` and `restated`; and a contract on an `extern` or `c_include` declaration is a compile error. `trivial` stays a warning until S6c, except in a module with the strict pragma, where it is an error at once. *By D13:* this row's `--deny trivial` and "`--strict` denying it" are gone with the flags | S | S2, SF; no seed gate (no syntax, no builtin) |
| **SE** | **Generation A built 2026-12-12** (branch `v0289/se`, parked for v0.2.89; `--verify-mode` is left to SF Generation B, which deletes `VerifyConfig.mode`, the flag's only other user). **Erasure is the build's** (D14; the lanes' file lists are [`VERDICTS-110`](../verdicts/VERDICTS-110-verify-surface-before-0-3.md), "The lanes"). *Generation A (v0.2.89):* `yo compile --proved-checks keep\|erase`, default `keep`, replaces `--no-guard-elision`; `yo verify --verify-mode` stays for SF Generation B, which deletes it with `VerifyConfig.mode`. Every proving mode splices its `ensures` asserts (the strict-mode suppression goes), and the strip runs for both proving modes and only under `erase`. Both erasures follow one rule, SAFE_MODE_5B §5.1: a check is removed only when its proof has no unenforced assumption on its path (rule 3), computed for every obligation and not only for one with a guard site. No pragma name is added; `Pragma.NoContracts` is deleted with its `ignore` mode and `tests/spec/pragma-no-contracts.test.yo` (closing `issues/fixed/2026-12-11-pragma-no-contracts-removes-asserts-only-in-the-entry-file.md`). The three artifact builtins take the value, and it joins the stamp. Probe A of `issues/fixed/2026-12-11-under-verify-plus-an-ensures-proved-from-a-false-assumed-clause-is-stripped.md` becomes a fixture that still stops with `ensures failed` under `erase`; the elision fixtures and `scripts/check-guard-elision.py` compare `erase` with `keep`. G1a holds from here. The lane reports how many `ensures` asserts of `tests/spec/fixtures` `erase` removes before and after rule 3. *Generation B (v0.2.90), no rename and no sweep:* `std/build.yo` gains `ProvedChecks` and `proved_checks` on `Executable`, `StaticLibrary` and `SharedLibrary`; `__yo_build_verify` takes exactly two arguments. D14's "no fallback, no pass" lands here: an unproved `lemma`, `logic` termination or `ensures` clause that cannot run fails in `verify+` as an unproved `law` does since SF, and the false note "the runtime assert stays" goes for all of them. The fixture harness asserts each fixture's expected outcomes from `yo verify --format json`, so that from here the strict pragma gates nothing the harness does not. **Generation B built 2026-12-16** (branch `v0290/seb`, parked for v0.2.90). As built: `build.ProvedChecks` (`Keep`, `Erase`) and `proved_checks` (default `Keep`) on the three artifact configs, passed to the builtins' existing last argument; `yo build --dry-run` marks an artifact built with `Erase` (`(--proved-checks erase)`), since without a solver the two values build the same program (cli case `build-proved-checks-dry-run`). `__yo_build_verify` takes exactly `(name, root)`, any other count `__yo_build_verify expects 2 arguments (name, root), got N` (`build-verify-takes-two-arguments`; `build-verify-takes-no-mode` is deleted with the third argument). "No fallback, no pass": `VerifyFnReport.no_fallback` is `law`, `lemma`, `logic` or `ensures#N` (a clause the wrapper spliced no assert for, other than a per-step clause, not proved at every exit, its body walked or not), set after `_cap_on_unproven_lemmas`; `verify_report_is_failure` fails such a report in every mode unless it is `ok` or `assumed` (an axiom); the report prints `(no run-time fallback: …, so it fails unless proved)` and the JSON entry carries `no_fallback`; the lemma branch of the fallback note is deleted (`tests/internal/verifier-law.test.yo`, `verifier-ghost.test.yo` p24; `tests/spec/fixtures/negative/no-fallback-*.yo`). No E-code: no verifier outcome has one, D13's law rule included. Without a solver a `verify+` module's lemma still passes with the one line, as a law does (G6). The harness is `scripts/verify-both-modes.py`: every function of a valid fixture is `ok` in both modes unless its header says `// expect-outcome: <row> <outcome>`, and the `verify+` run exits 0. Found and filed, not fixed: a caller's unproven obligation for a callee's `requires` that cannot run is still told its runtime assert stays (`issues/fixed/2026-12-16-an-unproven-call-to-a-requires-that-cannot-run-is-told-its-runtime-assert-stays.md`, S2): D14 item 2a's list does not name it; fixed by D17 in v0.2.91 | S to M | SF; Generation B needs the seed that carries A |
| **S3** | std bodies the verifier walks instead of `assumed()` | weeks; it is the shared bottleneck of [`POST_VBD_PLAN.md`](../archive/POST_VBD_PLAN.md) phase 4, item 1 | the raw-buffer model ([`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) R1) |
| **S4** | Incremental verification: an edit re-proves only the functions it changed, and a default-on `yo check` does not hold every function's state at once. Its three parts by §2.2: a solver pool, a per-function cache key, and a small budget for automatic obligations (§5 items 5 to 7), on position-independent cache keys (item 12). **Ended in v0.2.88.** S4-1, the keys, S4-2, the pool, and S4-4, the budgets, are built; S4-3 is measured on the compiler's front end and not needed; G3's bounds are set and a CI step re-derives them (§3.2, the last part) | L (SELF_VERIFICATION lever L8) | nothing |
| **S5** | Subset growth until the coverage gate holds: strings (**landed in v0.2.88**: `str` and `String` are the list model's byte pair, [`SELF_VERIFICATION`](SELF_VERIFICATION.md) L1), early return as an exit path ([`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) E-1v, **landed in v0.2.83**; it replaces "exceptions as exit paths", lever L2, withdrawn), trees as datatypes, collections through contracts; every `for` source walks ([`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md), [`VERDICTS-120`](../verdicts/VERDICTS-120-keep-for.md): ranges VF-1 first) | L (SELF_VERIFICATION levers L1, L3, L4) | S3 for L4 |
| **S6a** | **Report by default** (D7). One PR, no seed gate (the seed reads a file with no pragma as `runtime`). *By D14:* it deletes `Pragma.Verify` and `Pragma.VerifyOrAssert` (D4): about 230 files lose the line (198 and 24 test files, the nine of SF, `src/init.yo`'s template), `scripts/verify-both-modes.py` is deleted (one mode is left), no opt-out pragma is added and none is renamed; test files are run, not proved; every module that `check ./src`, `check ./std` and `yo build` reach passes the lenient mode. It also carries D11a's plumbing, for every function with a body and not only for exports: each function's class (§2.4 items 2 and 3) under a position-independent name, the `unspecified` marker and count, the passing outcome `runtime-checked`, the run-time checked callees in `assumes`, the baseline file and `yo verify --write-baseline`, the D6 report naming the `requires` to write, and `yo init`'s templates specified. **This tree is gated in the same PR:** std's and `src/`'s baselines are generated, and CI fails on an `unspecified` or `trivial` function outside them. No flag does it: a package that has a baseline file is under D11a's rule from this step on (D13). **Built 2026-12-18** (branch `v0291/s6a`, three commits, for v0.2.91). As built: every verify target runs in `verify+` and every other module in `runtime`; `yo check` proves each file it checks, `yo compile` its entry, `yo build` every module of its package (`--verify-package <root>` on each root-package compile: under the root, not std, nearest manifest the root's), `yo verify` its target; under `check`, `compile` and `build` a `*.test.yo` registers only its `law`, `lemma` and `logic` functions (D14), and `yo verify` proves a test file whole. `pragma(Pragma.Verify);` and `pragma(Pragma.VerifyOrAssert);` are E0402 with a repair that deletes the line (`yo fix`); the strict pragma's machinery (NothingProved, the strict failure rules, the strict-only frame closure) is deleted, so a callee's frame is closed only for a `logic` function, a lemma or an `assumed()` one. `scripts/verify-both-modes.py` becomes `scripts/verify-fixtures.py` (one mode; it still asserts each fixture's `expect-outcome` headers). D11a's plumbing lands with piece 1 (`runtime-checked`, the spec classes, `spec-baseline.tsv`, `--write-baseline`, D6's kept guard and `requires` hint, WY3's `call-feasible` and `contract-sat` probes). Two additions: a baseline line whose name is `*` covers every function of its module, and one whose module ends in `/` every module under that directory (the compiler's baseline waives `tests/` that way); and `YO_OFFLINE=1` is `--offline` for `build`, `install`, `update` and `version`, which the cli-case harness sets unless a case is `network=1` (every build now has proofs, so a solver-less sandbox would otherwise fetch Z3 on first need). `scripts/check-spec-baseline.sh` (CI `tree-hygiene`) fails a baseline line that `origin/develop`'s file does not hold. Fable's rulings on the lane's open questions (`VERDICTS-S6A-Q11-14`): a written `decreases` is an obligation, not a contract, and fails unless proved (D17, amended); a body whose definition-time evaluation failed is the new outcome `load-error`, which always fails (nothing runs it); `spec-src` gates; the frame rule moves to D18 (`v0291/d18`), on which the flip lands. The baselines as generated on the final head (`58451f6d9a`'s `src/` and `std/`, regenerated by the m5 stage 1): `std/spec-baseline.tsv` 1886 data lines (all debt; the m5 census: 3033 functions, 1908 `unspecified`, 1926 reports named in the baseline), `spec-baseline.tsv` 6786 data lines (6783 `src/` debt + three waivers `issues/`, `scripts/`, `tests/`). The whole-tree condition holds: `yo verify ./std` and `yo verify ./src` with the tree's stage 1 report no failing function (`yo verify ./src`: 13 to 54 min by the box's load, 5.27 GB; `check ./src` 38 min, 4.15 GB; G3 is D16's to measure). `check ./std` runs in the FV harness leg and `check ./src` in a new `spec-src` job. **Not built in S6a:** the trait class is assigned to every trait `impl` member and trait default whatever the trait method carries, and a function the name index does not read is classed `nested` by absence instead of a class `unindexed` that owes (both follow-ups for S6c; §2.4 item 2 and item 3 name them) | M to L, plus the whole-tree condition below | S0, S2b, S4, SD, SE, D17's widening; gates G5, G6 (*by D16:* G3 is measured and reported, not a gate) |
| **S6c** | **The rule is enforced again, with no solver, in a package with a baseline** (v0.2.94, [`VERDICTS-129`](../verdicts/VERDICTS-129-written-specs-without-a-solver.md)). The 0.3 freeze is the release that carries it. Three PRs: E0928 lets a clause that is asserted at run time call a function that has a contract, and such a clause is never proved from the callee's contract until the call is shown to return; the checker in `check`, `compile` and `build` (E0953), with the form rule of §2.4 item 2, its two gaps (trait members, functions the name index did not read), the owner of a generic `impl` and the stale-line error, which gates std and `src/` again; the writer `yo fix <path> --spec-baseline`. No eval, and no sweep of the docs, the pack or the CLI cases | S | S6a, PROOF_KERNEL K0 |
| **S6d** | **Written specs are the default** (D11a), in every package that has a `yo.toml`. One flip, not one per package; `yo fix . --spec-baseline` makes a package with none pass, with its functions listed as debt. Planned for v0.3.5 ([`SERIES_0_3`](SERIES_0_3.md) §5), and not before it can hold: (T1) PROOF_KERNEL K6, so that a clause is judged by a proof and `trivial` is decided; (T2) `std/spec-baseline.tsv` holds only waivers, at most 15% of std's owing functions under the form rule; (T3) the eval of VERDICTS-104 is run and passes | S | T1, T2, T3 |
| **S6b** | **Erase by default** (D7, amended by D14): `proved_checks` defaults to `Erase`. It deletes nothing and is tied to no version. By D11a it erases a check only when every clause its proof used is proved or asserted at run time, and it never removes the assert of an unproved clause. *Amended 2026-12-24 (PROOF_KERNEL §11.2):* the setting itself returns earlier, at step KE, with `Keep` as its default; S6b is the change of that default, outside `yo test`, and is not before v0.3.2 | S | PROOF_KERNEL KE in two releases; gates G1a, G1b and G2 (it read "S6a; gates G1a, G1b, G2 and S6a's": S6a's must-prove rule waits for K6 and does not gate erasure) |

### 3.0 Order with SPEC_AND_PROOF (maintainer, 2026-11-27)

[`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) separates specification functions (`logic`) from proofs (`lemma`), and its PR 1a and 1b close seven false proofs found on v0.2.80. The two plans interleave in this order:

1. **Soundness first (v0.2.81).** SPEC_AND_PROOF PR 1a and 1b, and S2 here. A default that reports "proved" (S6a), or erases a check because it is proved (S6b), is only as trustworthy as the proofs, so neither flip may rest on a verifier with known false proofs. S1 (dropped 2026-12-01) is not part of it.
2. **Then two tracks in parallel (from v0.2.82, when VALUES_BY_DEFAULT closes):**
   - SPEC_AND_PROOF PR 2 to PR 4 finish the split (`logic` and `lemma` as builtins, then `std/spec` in the new forms one seed later; about v0.2.83).
   - SD and S4 start at once. They touch neither specifications nor proofs, and they are the long poles of S6a.
3. **S3 after SPEC_AND_PROOF PR 4.** Proving std bodies needs the std lemma library (T1), which is written as `lemma` and `logic` from its first line, so no std proof is written in `ghost_fn` and migrated afterwards. S4 continues meanwhile. S3 takes an `io`-path module after E-3 of [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) converts it (v0.2.84), so a std contract is written once, against a `Result` signature, and none on an `exn`-taking function.
4. **S6a** when S4, SD and D17's widening have landed and G5 and G6 hold. *Amended by D16 (2026-12-16):* it read "when S4 and SD have landed and G3, G5 and G6 hold".
5. **S6b** when G1a, G1b and G2 hold (G2 holds with S2), and after PROOF_KERNEL's KE has been in two releases (2026-12-24). *Amended by D14:* it read "when S3 has landed and G1 holds"; S3 no longer gates the flip, it decides how much the flip removes.

S3 and S5 no longer stand between the project and its first flip: S6a does not need
std to be proved or the subset to be wide. S3 decides how much S6b removes (D14: it no
longer gates S6b through G1), and S5 decides how much the default proves.

What S6a contains:

- the default mode becomes report mode, with D6's treatment of uncontracted functions.
  Report mode is the `verify+` walk with its two erasures off. Both are single switches
  today: the strip pass (`strip_proved_ensures_asserts`, one mode test in
  `verify_and_strip_tasks`, `src/verifier/driver.yo`) and guard elision
  (`record_elidable_guard_sites`, which `compile` calls). `requires` entry guards are
  kept in every mode already. *By D14:* SE makes both erasures the build's
  (`proved_checks`), so report mode is the one module mode under `Keep`, with no
  spelling of its own;
- `yo build` proves every module of the package it builds (D10). Today `yo compile
  <entry>` arms only the entry file, so without this the default would report on
  `main.yo` and stay silent on every other module. It rests on S4's per-function
  cache, which is why S4 is among this step's dependencies;
- `Pragma.Verify` and `Pragma.VerifyOrAssert` are deleted, with no alias and no
  deprecation window (D4, as amended by D14): about 230 files lose the line, and nothing
  replaces them (no opt-out pragma, no strict one). The deletion of `--verify-mode` and
  `build.verify`'s `mode` is SE's (D14);
- a `*.test.yo` file is run, not proved: its `test(...)` bodies and functions are not
  proved by `check`, `compile` or `build`; its `law`, `lemma` and `logic` definitions are
  (D14);
- with no pragma left, D17's per-step rule reaches every module the default proves: a
  coroutine's `yields` or `completes` clause that cannot run is accepted there and fails
  unless proved (D17 built it for both verify pragmas in v0.2.91), and an `accepts` that
  cannot run stays E0948;
- RV-1's ratchet also counts `unproven` and the functions that are not `ok`, which may
  not rise;
- the build's verify summary states the share of functions inside the subset, so the
  default never reads as "verified" while most code is outside it (§4, the note on G4);
- **the whole-tree condition** (D14 replaces the sweep that gave failing modules an
  opt-out pragma): every module that `check ./src`, `check ./std` and `yo build` reach
  passes the lenient mode; a module that does not is fixed, not marked. *Not measured:*
  how many do not today;
- the two standing texts are amended: [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md)
  §Non-goals ("No mandatory verification") and [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)
  §Non-goals ("`runtime` stays the default for everyone else").

What S6b contains:

- `proved_checks` defaults to `Erase` (D14): the build's two erasures, by SAFE_MODE_5B
  §5.1, are on unless an artifact says `Keep`. It deletes nothing. (*Amended by D14:* the
  second bullet, "`Pragma.VerifyOrAssert` is deleted", moved to S6a.)

### 3.1 S2 as built

- **The contract probe** (`probe_assumed_contract`, `src/verifier/vc.yo`): per
  `assumed()` function, one query with its `requires`, parameter refinements and
  `ensures` assumed and the goal `false`. A parameter the function may change (`&mut`,
  or named in `old(...)`) is a fresh post-call value in the `ensures`. `unsat` is the
  outcome `contradictory`, a failure in every mode (`--deny` can name it too). A
  contract the walk cannot express is reported as not probed, with the construct. std's
  nine `ArrayList` contracts are in that case today: their `Self` and `T` come from the
  `impl`'s type parameter, which the abstract walk does not model (`assumed … ; contract
  not probed (outside the subset: …)`); the call probe still checks each use.
- **The call probe** (`_record_callee_fact`, `vc.yo`; `_run_call_probes`,
  `src/verifier/driver.yo`): after each call to an `assumed()` callee, one query asks
  whether the path, with the callee's `ensures` added, is satisfiable. Only when it is
  not: one query for the path before the call (`unsat` again is `dead-path`: dead code,
  not a finding), then one per proved obligation whose path carries the call's facts,
  re-asked with the goal `false`; an `unsat` turns its verdict into `Infeasible`. The
  function's outcome is `infeasible`: a failure in `verify`, the runtime-assert fallback
  in `verify+` (the strip pass removes only `Proved` asserts), denied by `--strict`.
- **`assumes`**: per report, the sorted ids of the `assumed()` contracts on its proved
  obligations' paths (a fact keeps its callee through a branch's guard), closed over the
  callees the same run verified. Syntactic reachability, an over-approximation of what
  the proofs used, until unsat cores render (`LEAN_ADOPTION_CANDIDATES.md` LE2).
- **Output, for S6a to reuse:** text `rests on assumed: …` on the `ok` line,
  `; contract satisfiable` (or why not probed) on the `assumed` line, the failing probe
  under an `infeasible` report; JSON per function `assumes` and `probes[]` (`name`,
  `kind`, `callee`, `result` ∈ `sat`/`unsat`/`dead-path`/`unknown`/`solver-error`/
  `outside-subset`, `detail`, `queries`, `cached`), per obligation `verdict:
  "infeasible"` with `infeasible_by`, summary `probe_queries` and `probe_cached`. Probe
  queries are counted apart from `queries` (obligations). A probe runs at a twenty-fifth
  of the run's `rlimit` (200,000 by default) and is never escalated: finding a model for
  a quantified path can exhaust any budget (`dml-sorted-insert.yo`'s two calls cost
  1.8 s each at the full one), and a probe that gives up only leaves a contract
  unchecked.
- **Cost, measured 2026-11-26** (`yo verify`, the tree binary against the `wip/v0281-dov-s0`
  binary of the same develop, Z3 5.1.0, the 32-core box at load 17 to 38): every
  satisfiable probe is one query, so the added count is the number of calls to
  `assumed()` functions plus one per `assumed()` definition. `std/collections`: 0
  queries before and after (its nine `assumed()` contracts are not probed, see above,
  and none of its walked functions calls one). A generated module in the §2.2 shape
  plus a `push` pair in one function of eight (320 functions, 1,043 lines): 440 → 440
  obligation queries plus 80 probe queries (+18 %); cold solving, three interleaved
  runs, 15.1 / 15.7 / 18.0 s → 18.5 / 19.1 / 21.0 s (about 42 ms a probe, the cost of
  one cold obligation); warm, every probe answers from the cache (88 to 183 ms of
  solving for the whole module, as before). Over the 165 fixtures of `tests/spec/fixtures/`:
  542 obligation queries and 84 probe queries (+15.5 %) from 79 probes, of which 63 `sat`,
  3 `unsat` (the two new negative fixtures), 1 `dead-path` and 12 `unknown` (a quantified
  path: 7 at the probe budget, 5 "smt tactic failed"); every fixture's outcomes are the
  same as before S2 but those two.

### 3.2 S4: as built and as designed

S4 is four PRs: S4-1 position-independent cache keys (§5 item 12), S4-2 the solver
pool (item 5), S4-3 the per-function cache (item 6), S4-4 the two budgets (item 7).
Item 6 is measured and not needed yet; item 7 is built (v0.2.85).

**S4-1, as built (v0.2.83 lane `s4`).** The query the solver gets, and the text the
cache key hashes, no longer depend on where the function sits, on the path its
module was loaded by, or on what the run walked before it:

- **Renaming** (`canonicalize_smt_names`, `src/verifier/encode.yo`). Every name the
  walk generates (a `[A-Za-z0-9_]` run containing `__yo_`) is replaced by
  `__yo_c<k>`, `k` counting names in order of first occurrence. That covers the
  function id in variable names (`__yo_vfn_<path>_<row>_x`), enum datatypes named by
  their declaration's position (`__yo_d…_r12c0`), AST ids (`__yo_for_idx_<id>`),
  global counters (`__yo_T_<param>_<id>`) and ghost-function symbols, with no list
  of name shapes to keep current. The driver sends the renamed script to the solver
  whether or not the cache is on, so a verdict is a function of its key's text
  (G5): renaming the solver's input, not only the key's, means a hit never answers
  with a verdict another spelling of the query produced. `restore_smt_names` gives a
  counter-example, an unsat core or an error message its own names back; the
  report's `goal` and the obligation names keep `fn@<path>:<row>`.
- **Declarations pruned** (`encode_content`). A query declares only the sorts and
  datatypes it names, closed over the datatypes it keeps. The walk hands every query
  the run-wide generic sorts and list datatypes, so `yo verify <file>` and `yo verify
  <dir>` gave one function two keys
  (`issues/fixed/2026-12-01-a-verify-query-declares-every-generic-sort-and-list-datatype-the-run-walked-before-it.md`).
- **What still changes a key:** the query's own text (a changed body or callee
  contract), the solver's `--version`, the budget, seed and backstop, and
  `VERIFIER_CACHE_EPOCH` (not bumped: an old entry's key is the hash of the exact
  text that produced it, renamed or not). Two orders remain whose change is a miss,
  never a wrong answer: datatype entries and generic sorts are sorted by their
  original names before renaming, so two of them can swap places when a module
  path or a counter's digit count changes.
- **Measured 2026-12-01** (the stage-1 binary of `v0283/s4-1` against the v0.2.82
  tree binary it is based on, Z3 5.1.0, the §2.2 module of 70 contracted functions,
  a fresh `YO_CACHE_DIR` each, `yo verify --format json`, the 32-core box at load 20
  to 26; times are the summary's solver `elapsed_ms`):

  | Run | Before: queries, cached, solving | After: queries, cached, solving |
  | --- | --- | --- |
  | first (cold) | 140, 0, 8,968 ms | 140, 69, 7,303 ms |
  | second, unchanged | 140, 140, 26 ms | 140, 140, 21 ms |
  | third, one line inserted at line 2 | 140, 0, 9,458 ms | 140, 140, 20 ms |

  The cold run also shrinks: 69 of the 70 `divisor-nonzero` obligations are the
  same query once renamed (`b != 0` under the same `requires`), so the first answers
  the rest. A 280-function module of the same shape: 560 queries, 279 cached on the
  cold run; after a one-line insertion, 560 of 560 cached, 129 ms of solving.

**S4-3: the walk-skip, measured and not built.** Decided 2026-12-01 (coordinator,
after review of the design that stood here): this lane caches only the solver call,
keyed on the exact encoded query, the solver's `--version`, the options and the
`rlimit`, which is what S4-1 built. That is sound by construction: everything an
obligation depends on (callee contracts, types, std) is in the query text. A cache
hit that skips the walk is a follow-up, built only if the walk is a material share of
a warm run. Measured with the same binary (three interleaved runs each, `yo check`,
the solver answers all from the cache):

| Module | No pragma | `pragma(Pragma.VerifyOrAssert);`, warm | Solving |
| --- | --- | --- | --- |
| 70 functions, 140 obligations | 7.16 / 7.19 / 7.26 s | 7.40 / 7.49 / 7.61 s | 20 ms |
| 280 functions, 560 obligations | 7.78 / 8.54 / 9.16 s | 7.59 / 9.26 / 9.42 s | 129 ms |

The walk, the renaming, the hash and the cache reads together cost about 2 ms per
obligation at 70 functions and are within run-to-run noise at 280. They are not a
material share, so the walk-skip is not built. If a later measurement (the compiler's
own modules at S5's coverage) says otherwise, its key is a structural AST hash of the
function plus the hashes of the contracts it depends on, not the formatter's
rendering, which changes between releases and carries comments.

**S4-2, the solver pool (§5 item 5), as built (v0.2.83 lane `s4`).**

- *Spawning* (`run_z3_scripts`, `src/verifier/z3.yo`). One `system(3)` call runs
  `xargs -P <jobs> -n 1 sh -c '"$0" -smt2 "$1.smt2" > "$1.out" 2>&1; echo $? >
  "$1.rc"'` over a list of script stems: a process starts as soon as one ends, no
  thread is needed, and the harness stays synchronous (the header note of `z3.yo`).
  `-P` is in GNU, BSD and BusyBox `xargs`. Each run's own exit code decides its
  result, as `run_z3_script`'s does. Windows' `cmd.exe` has no such pool; there,
  and with one job or one script, the scripts run one after another.
- *Batching* (`_walk_window`, `_pool_queries`, `src/verifier/driver.yo`). With
  more than one job, `verify_and_strip_tasks` walks tasks ahead of their turn until
  their solver obligations fill the pool four times over, reads the cache for all
  of them, solves the misses together, retries the ones left `unknown` together at
  the escalated budget, stores the answers, and then builds each report in task
  order from them. A query whose key an earlier query of the window has is
  answered from that query's answer, as the cache would have. Probes (S2) still run
  one at a time on their function's turn: each depends on the answer before it.
- *Determinism.* Each query is still its own process under a deterministic budget,
  and a window's walks keep task order and read nothing the solving or the strip
  pass writes, so the verdicts are those of one job. Only the wall-clock backstop
  can fire more often on a busier machine, and its `unknown` is never cached.
- *Sizing.* `yo verify --jobs <n>` (default: one per hardware thread,
  `available_parallelism()`); `yo compile` passes its own `--jobs`; `yo check` uses
  one per hardware thread. `yo build` running several compiles at once multiplies
  the pools; a shared budget across a build's nodes is left for S6a's "`yo build`
  proves every module" work.
- *Memory.* A window holds the walks of the functions it spans, a few dozen at most
  (four obligations per job), not the run's.
- *Measured 2026-12-01* (the stage-1 binary of `v0283/s4-2`, Z3 5.1.0, the §2.2
  module shape, a fresh `YO_CACHE_DIR` per run, two interleaved runs each, the
  32-core box at load 15 to 20):

  | Module | `--jobs 1`: solving, wall | `--jobs 16`: solving, wall | Verdicts that differ |
  | --- | --- | --- | --- |
  | 70 functions, 140 queries (71 solved) | 10.4 / 9.9 s, 20.2 / 20.9 s | 2.0 / 1.9 s, 12.8 / 12.2 s | 0 of 140 |
  | 280 functions, 560 queries (281 solved) | 41.4 / 42.5 s, 56.3 / 57.0 s | 6.7 / 7.1 s, 20.2 / 20.7 s | 0 of 560 |

  Solving is 5 to 6 times faster at 16 jobs, not 16: each window waits for its
  slowest query before the next is walked, the escalation round is a second
  barrier, each `z3` start costs 12 to 14 ms, and the box was shared. Outcomes and
  `cached` counts are the same at both widths.

**S4-4, the two budgets (§5 item 7), as built (v0.2.85 lane `v85-s4`).** The design
decided 2026-12-01, as written:

- *Which obligations are automatic* (`VcObligation.automatic`, set by `_emit` in
  `src/verifier/vc.yo`). A guard-site obligation (`index-in-bounds`,
  `divisor-nonzero`, `shift-in-width`, and the elision-only `no-overflow`,
  `neg-no-overflow` and `div-no-overflow`) or a `refine#N` at a call, when the walked
  function has no contract: no `requires`, no `ensures` and no refined parameter
  (`VcCtx.has_contract`, D6's "has a contract"; a `decreases` alone is not one). Every
  other obligation is written: `ensures#N`, a callee's `requires#N`, `assert`, the
  loop invariant and variant obligations, `decreases` steps, and every obligation of
  a contracted function. Probes are neither: they keep their own rule.
- *Budgets* (`src/verifier/driver.yo`). `runs_small_budget` is true for an automatic
  obligation in `verify+`. Such an obligation runs under `small_budget_config`, at
  `rlimit / SMALL_BUDGET_DIVISOR` (25, so 200,000 at the default), with no 20× retry.
  The S2 probes run under the same function, so the divisor is one constant.
  The pool (`_pool_queries`) takes the class per query: a small query
  is keyed, run and read under its own budget and is never retried, and the one-job
  path (`_discharge`) does the same through `run_vc_query`. `verify` keeps the full
  budget and the retry for every obligation. S6a's report mode is meant to join
  `verify+` here when it exists.
- *Determinism (G5).* `rlimit=` is in `_cache_key_of`, so an automatic obligation's
  entry in `verify+` is not the entry the same query has in `verify`. A give-up at the
  small budget reads `unknown: rlimit exhausted (… of 200000)`; it is reproducible, so
  it is cached.
- *Flags.* None: `--rlimit` sets the full budget and the small one follows it.
- *Measured 2026-12-04/05.* The stage-1 binary of `v85/s4-4` against a stage-1 binary
  of the develop commit it is based on (`755cc0f26`). Z3 5.1.0, a fresh `YO_CACHE_DIR`
  per run, `yo verify --format json` at the default `--jobs` (32). Solver processes
  were counted through a wrapper named by `YO_Z3_PATH`; the counts include the
  `--version` probe and the two self-test queries. The 32-core box ran at load 10 to
  20. Two interleaved runs each; a second run is given after the slash.

  | Input | Before: wall, CPU, solving, solver processes, `ok` | After: wall, CPU, solving, solver processes, `ok` |
  | --- | --- | --- |
  | 8 uncontracted `verify+` functions, each dividing by `x * y - p` (`x`, `y` two masked 17-bit factors, `p` prime) | 20.0 / 19.7 s, 63.6 / 63.2 s, 10.7 / 10.8 s, 17, 8 | 9.1 / 9.2 s, 11.0 / 11.0 s, 0.4 / 0.4 s, 11, 0 (8 `unproven`, guards kept) |
  | the same 8 and 2 contracted twins (an `ensures`) | 23.1 / 22.8 s, 94.4 / 92.2 s, 13.8 / 13.4 s, 21, 10 | 24.7 / 20.6 s, 58.9 / 49.8 s, 13.9 / 11.8 s, 19, 2 |
  | 140 uncontracted `verify+` functions (a division, an array index) | 9.2 / 9.9 s, 1.5 / 1.8 s solving, 143, 140 | 9.8 / 9.0 s, 1.7 / 1.6 s solving, 143, 140 |
  | `tests/spec/fixtures/valid` | 169.9 s, 419 queries, 359, 203 | 169.5 s, 419 queries, 359, 202 (see below) |
  | `tests/spec/fixtures/elision` | 18.7 s, 17, 18 | 18.7 s, 17, 18 |
  | `std/collections` | 32.3 s, 0 queries, 3, 1 | 33.9 s, 0 queries, 3, 1 |

  For the prime-divisor shape the full budget gives up (2 s for one query alone), and
  the 20× retry proves it (5.2 s). The small budget gives up in about 0.2 s. With
  `p` near 4·10⁹ the query proves at about 0.9 M, so the small budget turns an
  ordinary proof into a kept guard: that is the cost the divisor of 25 accepts.
  With the contracted twins, the twins' written obligations keep the full budget and
  the retry. They set the wall time; the CPU time still falls by a third. The one
  `ok` fewer in `tests/spec/fixtures/valid` is `spec-insertion-sort.yo:22`. It is a
  `verify` function, so its budgets did not change. Its written
  `loop-invariant-iterate~2` hit the 120,000 ms wall-clock backstop at 79.7 M of the
  retry's 100 M budget on the loaded box, and a rerun gave the same `unknown`; it is
  not cached. `tests/spec/fixtures/negative` and `invalid` stop at their first
  rejected file in both binaries (30 s and 12 s, no solver query). No input of today's
  tree puts an automatic obligation of `tests/spec` or `std/collections` above the
  small budget, so their verdicts and process counts do not move.
- *The both-modes sweep (S0).* It still finds the same proved set (89 fixtures,
  203 = 203). Its rule "what `verify` proves, `verify+` proves" now holds for written
  obligations only: a fixture whose automatic obligation needs more than the small
  budget would diverge by design, as the prime-divisor module does. No fixture does
  today.

**S4 ends: G3's numbers (v0.2.88 lane `s4str`, 2026-12-12).** G3 asks for a factor and an
RSS "set from the first S4 measurement". With S4-1, S4-2 and S4-4 built, that is the
measurement S4-3's note above asked for, on the compiler's own modules.

- *How* (`scripts/verify-overhead-g3.sh`). Two copies of `src/` and `std/`; in the second,
  the five front-end modules carry `pragma(Pragma.VerifyOrAssert);` (`verify+`, the mode
  the default takes) and `lexer.yo` gains a probe function with one solver obligation.
  One `yo check` process over the five modules each time: the first copy (unverified),
  the second with an empty verify cache (cold), again (warm), and again after the
  probe's body changed (the one-function edit). The factor is in instructions:u where
  `perf` runs and in user+sys elsewhere (both count the solver processes); elapsed time
  moves with the machine's other load and is only printed.
- *Measured* (stage-1 binaries of develop `01c9756f9` and of `v0288/vstrings`, the string
  lever; Z3 5.1.0; the 32-core box at load 11 to 12; `perf stat -e instructions:u`):

  | Run | develop: instructions:u, peak RSS | with strings: instructions:u, peak RSS |
  | --- | --- | --- |
  | unverified | 193.7 G, 372 MB | 193.7 G, 370 MB |
  | cold | 204.7 G, 385 MB | 204.8 G, 390 MB |
  | warm | 204.7 G, 385 MB | 204.7 G, 390 MB |
  | one-function edit | 204.7 G, 387 MB (1.057×, 1.040×) | 204.8 G, 391 MB (1.057×, 1.055×) |

  Rebased onto develop `047cb10d1` (SF and S2b landed: the `ensures-trivial` probes run
  too), with strings: 195.8 G unverified, 207.9 G after the edit (1.062×), peak RSS
  367 → 384 MB (1.047×). As CI runs it (no `perf`, the gate on): 0.960× in user+sys, which
  is the noise of CPU time on a loaded box.

- *What it says.* The cost of the default on these modules is a constant 5.7 % of the
  check, the same cold, warm and after the edit: the walk of 304 functions, most of which
  stop at their parameters, and the `verify+` contract handling, not solving (the front
  end discharges one obligation, the probe's; `scripts/verify-src-sweep.sh` finds 13 `ok`
  functions with none of their own, SELF_VERIFICATION L1). So S4-3's walk-skip is still
  not needed, and the bounds are set with room for S5's coverage: 1.25 times the
  unverified work and 1.25 times its peak RSS (§4). They are re-derived on every full
  battery, so the coverage that S5 adds to these five modules is held to them as it
  lands; a lever that crosses them reopens S4-3.
- *After S6a* the pragma is gone and the two copies are the same: S6a's lane makes the
  script's unverified run that check with no solver (one line, nothing proved).

**G3 on `check ./src` in the default mode (v0.2.90 lane `seb`, 2026-12-16).** VERDICTS-110's v0.2.90 row
asks for G3's numbers on the whole compiler, not only the five front-end modules.

- *How.* `scripts/verify-overhead-g3.sh --scope src --keep-going`: the same two copies, every one of the
  268 modules of `src/` under `pragma(Pragma.VerifyOrAssert);`, and the four runs are `yo check <copy>/src`.
  Stage 1 of `v0290/seb` `a4b64c161` (develop `e30f2e4ba` plus SE Generation B and the check fix below; its
  `src/` and `std/` are this lane's final ones), Z3 5.1.0, `perf stat -e instructions:u`, the 32-core box at
  load 9 to 13 (other lanes' jobs; elapsed and user+sys moved with it, instructions did not).
- *A finding first.* The first run, on `1b72dcdc0`, verified nothing: `yo check` armed only the file it was
  checking, so a target that an earlier target imports was evaluated unarmed and never registered a task, and
  `build-runner.yo`, second in the walk, imports most of `src/` (7,140 G against 7,056 G, no verify line, no
  cache entry). Fixed in the lane: a check run arms every file before it loads anything
  (`issues/fixed/2026-12-16-check-does-not-prove-a-target-that-an-earlier-target-imports.md`). It also
  moves the front-end numbers, since `token.yo`, `expr.yo` and the modules `lexer.yo` imports were never
  verified there either.
- *Measured.*

  | Run | `check ./src`: instructions:u, peak RSS | front end (the gate's five modules) |
  | --- | --- | --- |
  | unverified | 7,058.2 G, 2,811 MB | 218.0 G, 384 MB |
  | cold | 13,316.9 G (1.887×), 4,132 MB (1.470×) | 246.1 G (1.129×), 445 MB |
  | warm | 13,316.8 G (1.887×), 4,128 MB | 246.1 G (1.129×), 443 MB |
  | one-function edit | 13,316.8 G (1.887×), 4,134 MB (1.471×) | 246.1 G (1.129×), 448 MB (1.164×) |

- *What it says.* On the front end G3 still holds after the fix (1.129× and 1.164× against 1.25), so the
  `verify-src` job's gate stays green, with less room than the 1.062× it was set from. On the whole
  compiler it does not hold: the default mode costs 1.89 times the check's work and 1.47 times its RSS,
  cold, warm and after the edit alike. It is not solving: the whole run reports five functions with
  obligations and writes four cache entries. *Judgment:* the cost is the verify-mode evaluation and walk
  of every function, as on the front end (§3.2, S4's paragraph above), at a size the front end does not
  show; no profile was taken. G3 therefore does not hold for
  S6a on `check ./src`, and S4-3's walk-skip (§5 item 6) or a cheaper walk is the lever it reopens. The
  checked run also fails: one refuted automatic obligation, `_fold_scmp` at width 0
  (`issues/fixed/2026-12-16-check-src-in-the-default-mode-refutes-fold-scmp-at-width-zero.md`, fixed in
  v0.2.91 by a `requires` on its width), which S6a's whole-tree condition must clear. `--keep-going` measures past it.
- *Decided (D16, maintainer, 2026-12-16).* The overhead on `check ./src` does not gate S6a; it is profiled
  and optimized after 0.3 (§4, G3, the paragraph below the gate table).

## 4. The gates for the flip

Each is a number or a verdict a CI job re-derives. None is asserted in prose.

| Gate | Holds when |
| --- | --- |
| **G1a** erasure rests on nothing unchecked | every check `erase` removes has a proof with no unenforced assumption on its path (SAFE_MODE_5B §5.1 rule 3), for guards and `ensures` asserts; the FV job runs a kept twin for each unenforced kind (an `assumed()` clause, a callee's clause, a refinement, a `requires` that cannot run, a generic body, a clause that calls a function with a contract) and `scripts/check-guard-elision.py` covers both kinds of check. **Holds from SE.** A step that lifts rule 3 (5B Phase 3; D11a's "proved or asserted at run time") adds its own twins. *Restated 2026-12-24 for the YIR generator (PROOF_KERNEL §11.5, §11.6):* every erased `check` has a kernel-accepted term whose premises are all enforced; the kept twins are net N8 and the oracle on the YIR dump is N7. It gates KE as well as S6b |
| **G1b** std's contracts and models are checked | *Struck 2026-12-29: "std's baseline holds only waivers; and".* For each std type the encoder models natively and each std clause a lifting admits, S3 proves the body against it or RV-2 runs it under `keep`, with no disagreement and the count of proved clauses exercised stated. It replaces "no `assumed` outcome", which nine functions satisfy on a std that states nine contracts. *Restated 2026-12-24:* "S3 proves" reads "the kernel path proves" and "RV-2 runs it under `keep`" reads net N4 of PROOF_KERNEL §11.6: every proved check is kept under `yo test`, and the generated inputs of `yo test --props` (v0.3.1) run through it with no proved check failing. *Why the first clause went (2026-12-29, issue #2910):* it was there because the encoder modelled std's types and believed their contracts. The generator over YIR believes neither: it reads a callee's body or a clause that a run checks, and a function with no contract gives a caller no fact. The sweep of std is S6d's condition T2. It gates S6b, not KE |
| **G2** assumptions are checked | the issue of S2 is in `issues/fixed/`, with its fixtures. **Holds** (S2) |
| **G3** the overhead is bounded | on the compiler's front-end modules, a warm default-on `yo check` after a one-function edit is within a stated factor of the unverified time and a stated RSS. **The bounds, set 2026-12-12 from the first measurement (§3.2, the last part):** at most 1.25 times the unverified run's work (instructions:u where `perf` runs, else user+sys with the solver processes) and at most 1.25 times its peak RSS, over `lexer.yo`, `token.yo`, `parser.yo`, `expr.yo` and `formatter.yo` checked in one process. **Holds:** 1.062 times and 1.047 times; 1.129 times and 1.164 times since every target of a check run is proved (2026-12-16, §3.2, the last part). `scripts/verify-overhead-g3.sh` re-derives it in the `verify-src` job of every full battery. **On `check ./src` it does not hold** (2026-12-16): 1.887 times the work and 1.47 times the RSS (`--scope src`); after EP14 (2026-12-18, D16's amendment), 1.105 times the work and 1.469 times the RSS. *By D16 (maintainer, 2026-12-16):* there it is measured and reported, not a gate on S6a, and 1.25× is the target of an optimization after 0.3 (below the next table) |
| **G4** the subset covers real code | a stated share of the functions in `tests/` and `std/` is inside the subset; the share is set from the first measurement after S5's first lever |
| **G5** no flaky builds | over the language suite, no obligation's verdict differs between two cold runs on two machines (the pinned Z3 and `rlimit` budgets make this checkable) |
| **G6** the solver runs wherever `yo` runs (D9) | on every release target, the release's smoke job proves one obligation with the solver the installer fetched; and a build with no solver, or with one that cannot execute, passes in the default mode with exactly one line. **Wired 2026-11-26** (`release.yml` `solver-smoke`, gating `publish-release`; `scripts/solver-smoke.sh`). It holds at the first release whose six `solver-smoke` legs are green; until then it is not met |

Which gate holds which step (D7):

| Step | Gates |
| --- | --- |
| S6a, report by default | G5, G6 (*by D16:* G3 is measured and reported, not a gate) |
| S6d, written specs by default (D11a) | T1, T2 and T3 of its row in §3; it erases nothing, so G1a, G1b and G2 do not gate it |
| S6b, erase by default (`proved_checks` defaults to `Erase`, D14) | G1a, G1b, G2, and those of S6a |

**G3 on `check ./src` after 0.3 (D16).** The optimization starts from a profile, `perf record` of the
verified and the unverified `check ./src`, before any fix. The 2026-12-16 run reported five functions with
obligations and wrote four cache entries, so the cost is not solving. Fable's suspects (ruling of
2026-12-16), each a cost paid per function or per node whether or not it proves anything:

- `_is_verify_target` (`src/evaluator/builtins/contracts.yo`, about line 229): a linear scan of
  `g_verify_target_paths` that clones each path, called per function, per subscript and per contract marker;
- the `IndexUnchecked` twin recorded per subscript (`_record_index_unchecked_twin`,
  `src/evaluator/calls/index-trait.yo`, about line 1961);
- `prepare_callsite_contracts`, run for every function body evaluated in a verify target
  (`src/evaluator/calls/function-type.yo`, about line 2137).

`scripts/verify-overhead-g3.sh --scope src` has no CI step; the item gives it one (dispatched or
scheduled) when it lands.

**G4's place is not ruled on.** *Judgment:* it is not a gate for S6a, because a default
that reports and erases nothing is safe at any coverage, provided S6a's summary line
states the coverage. *Amended by D14 (2026-12-11):* it is not a gate for S6b either,
because a narrow erasure is safe at any coverage. It gates the sentence "Yo code is
verified by default", in the docs or the roadmap.

## 5. Open questions

1. **The names** of the strict pragma and of the opt-out pragma. *Input from D13:* the
   strict pragma now means "every function here is proved", so its name should say
   proved. **Closed by D14 (2026-12-11):** no name is needed. 0.3 ships no verification
   pragma; the strict pragma's work goes to "no fallback, no pass", the fixture harness
   and RV-1's count ([`VERDICTS-110`](../verdicts/VERDICTS-110-verify-surface-before-0-3.md)).
2. **Do `*.test.yo` files default too?** *Judgment:* yes, with the same rule; a test
   body that indexes with a literal proves trivially. **Closed the other way by D14
   (2026-12-11):** a test file is run, not proved; only its `law`, `lemma` and `logic`
   definitions are.
3. **G3's and G4's numbers.** Set by measurement, as the table says. G3's are set (§4;
   2026-12-12) and measured on `check ./src` (2026-12-16: 1.887× and 1.47×, over the bounds); G4's wait
   for its first measurement after S5's first lever.
4. **Decided 2026-11-15: D8, step S0. Done.** `verify+` is tested as the default
   it is about to become. The sweep (`scripts/verify-both-modes.py`, in the
   formal-verification job) runs every fixture of `tests/spec/fixtures/valid/`
   under both pragmas and requires the same proved set. Two root causes are
   fixed: the requires-only splice flattened a block body (the issue above),
   and `verify+` and runtime mode spliced clauses that cannot run (a
   quantified or `ghost_fn` `requires`, an `ensures` over the std/spec ghost
   collections, any contract of a `ghost_fn`), which the sweep's first run
   found in 13 fixtures. S1 was unblocked, then dropped (D1).
5. **Solve in parallel.** Every obligation is already its own process and its
   own cache entry, and the verdicts do not depend on order. *Judgment:* a
   pool of solver processes sized by `--jobs`; the cold numbers of §2.2
   divide by the pool size. **Built (S4-2, §3.2).**
6. **Key the cache on the function, not only on the query.** A warm run
   re-walks every function to rebuild queries it then finds cached, which is
   the 4 ms per obligation of §2.2. *Judgment:* S4 stores, per function, a
   hash of its body and of the contracts of everything it calls, with its
   verdicts; an unchanged function is neither walked nor hashed per
   obligation. G3 should be stated against this. **Measured and not built
   (§3.2, S4-3): with position-independent keys the warm walk is noise. Measured
   again on the compiler's front end when S4 ended: the whole default-on cost is
   5.7 % of the check's instructions, warm or cold (§3.2, the last part).**
7. **Two budgets.** An automatic obligation that the solver gives up on costs
   nothing but a kept guard, so it does not deserve the budget of a written
   contract. *Judgment:* the default mode gives automatic obligations a small
   `rlimit` (the 200,000 of §2.2 is about one second) and keeps 5,000,000 for
   written `requires`, `ensures` and `invariant` clauses and for the strict
   pragma. Both are deterministic, so G5 holds. **Built (S4-4,
   §3.2).**
8. **Decided in principle 2026-11-15: D9, step SD; the details below are SD's to
   confirm.** What a missing solver means under the default. *Judgment:*
   - never an error in the default mode, and never silent: the build keeps
     every runtime check (today's `runtime` behaviour) and prints one line for
     the whole build, not one per file;
   - make it rare: the installer and `yo version install` fetch the pinned
     solver with the compiler, and `yo build`, the one command that already
     fetches, fetches it on first need; `check`, `compile` and the editor
     never touch the network;
   - a flag and an environment variable (`--require-solver`,
     `YO_REQUIRE_SOLVER=1`) turn the line into an error, for CI: what CI
     proves is then what ships;
   - the strict pragma keeps today's rule (`compile` fails);
   - a solver that cannot execute is the same case as a missing one: probe it
     once, print one line;
   - whether the solver ran is part of the artifact's input stamp, so a build
     cached without it is not served after it is installed *(grep:
     `src/build_runner.yo` does not mention the solver today; not run)*.

   **What SD built (2026-11-26).** Every bullet above, with these details:
   - *One probe, one line.* `probe_solver` (`src/verifier/z3.yo`) runs once per
     process: missing, a `YO_Z3_PATH` that names no file, and a binary whose
     `--version` fails are one case (`SolverProbe`), reported by one line per
     run. `yo check <dir>` prints it once for all its files; `yo build` gives
     each compile `--solver-notice <file>` and prints the first line it
     collects, once for the build. Before, a broken binary gave a
     `SOLVER-ERROR` block per function.
   - *First need.* A `yo build` compile has a need when its entry file is in a
     proving mode and the solver is missing. The fetch runs once, after the
     step's DAG: that build keeps its runtime checks (or, for a `verify` entry,
     fails as before) and the next one proves, because the solver is in every
     artifact's stamp. It is not a pre-scan of the sources and it does not
     re-run the compiles. A dangling `YO_Z3_PATH` or a solver that cannot run
     is the user's to fix and is not replaced; `--offline` fetches nothing.
   - *`--require-solver`* is on `check`, `compile` and `build` (forwarded to
     the build's compiles); `YO_REQUIRE_SOLVER=1` is read by every process.
     It fails every mode, `verify+` included, and only when there are proofs to
     run.
   - *The stamp line* is `solver <--version line>`, or `solver none`,
     `not-found <path>`, `unusable <path>`. Installing or replacing the solver
     therefore rebuilds every artifact once, verified or not; keying it per
     artifact would need the need to be known before the compile.
   - *Where it lives.* One place, the solver cache `<yo cache>/solvers/z3-<pin>-<triple>/`
     (`src/cache.yo`'s root, so `%LOCALAPPDATA%\yo\cache` on Windows, where it
     used to be `~/.cache/yo` on every OS). The installers write there too, so
     a `--prefix=/usr/local` install puts the solver in the installing user's
     cache, and another user's first `yo build` fetches it again.
9. **Decided 2026-11-15: D9, step SD, gate G6.** Solver coverage must equal compiler
   coverage. *Judgment:* Yo builds
   the pinned Z3 itself as a static binary for each release target and
   publishes it with the release, the way it publishes its own bundles, and
   the install keeps only that binary (36 MB, against 157 MB today). Until
   then gate G6 cannot be met on the systems §2.3 names.

   **What SD built (2026-11-26).** Yo builds it (no third-party static build):
   `scripts/build-static-z3.sh` compiles the pin's source release with CMake
   (`Z3_BUILD_LIBZ3_SHARED=OFF`, no bindings, no git hash, so `--version`
   prints `Z3 version 5.1.0 - 64 bit` exactly as the official build does).
   Linux builds inside Alpine with `-static`; macOS links libz3 statically
   and the system's libc++ dynamically (deployment target 13.3: Z3 5.1.0
   formats floating point with `std::format`, whose libc++ `to_chars` is
   unavailable before 13.3; the yo bundles themselves need macOS 26); Windows
   uses MSVC with the static CRT (`/MT`). `.github/workflows/solver.yml` runs it on
   the six bundle targets' runners, cached on the pin and the script's hash,
   and `release.yml` attaches each as `yo-v<version>-<triple>-z3.tar.gz`
   (named by the Yo version, so an installer needs no copy of the pin; the
   archive's one directory `z3-<pin>-<triple>/` carries it). Measured on
   x86_64 musl, built locally in `alpine:3.20` with 12 cores: 11.5 min, a
   32.5 MB stripped static binary, a 14.3 MB archive; it runs on Alpine 3.20,
   `busybox:musl` and Debian 11 (glibc 2.31), where the official asset does
   not. In CI (`solver.yml` run 46578727733, 2026-12-01, cold) every leg is
   green in 13 to 21 minutes, and each passed its own checks (no ELF
   interpreter and `--version` on `alpine:3.20` and `debian:11`; only system
   dylibs; the right PE machine and no C runtime DLL; proves `1+1==2`, refutes
   `1+1==3` with the model):

   | Target | `z3` | archive |
   | --- | --- | --- |
   | `x86_64-unknown-linux-musl` | 32.5 MB | 14.3 MB |
   | `aarch64-unknown-linux-musl` | 30.8 MB | 13.9 MB |
   | `aarch64-apple-darwin` | 21.8 MB | 9.4 MB |
   | `x86_64-apple-darwin` | 22.9 MB | 10.4 MB |
   | `x86_64-pc-windows-msvc` | 17.1 MB | 7.7 MB |
   | `aarch64-pc-windows-msvc` | 19.9 MB | 7.9 MB |

10. **The verify cache is never collected.** It holds one JSON file per
    obligation in one directory (22,206 files and 90 MB on the measuring
    box), and `yo cache gc` and `yo cache clean` do not know it *(grep:
    `verify-cache` appears only in `src/verifier/`)*. *Judgment:* an S-sized
    item for S4.
    Decided and filed 2026-12-08 (maintainer): the cache moves into the
    project's `yo-out/verify-cache/`, with a global fallback outside a project:
    `issues/fixed/2026-12-08-the-verify-cache-is-global-and-never-collected.md`.
    **Done (v0.2.87, VCACHE-1).**
11. **Decided 2026-11-15: D10.** Which command proves which module. `yo compile <entry>` arms only the
    entry file (`set_verify_target_paths` in `src/main.yo`); a module it
    imports is proved only when `yo check`, `yo verify` or a `build.verify`
    step is pointed at it. Under a default that would mean a counter-example
    for `main.yo` and silence for every other module of the project.
    *Judgment:* `yo build` proves every module of the package it builds, once
    each, through the per-function cache; `yo check <file>` keeps proving that
    file, which is the editing loop; a dependency, std included, is not proved
    by its consumer, and its contracts are the consumer's assumptions (that is
    what G1b is for). S6b's erasure inside an imported module needs that
    module's proofs in the same build, which is SAFE_MODE 5b Phase 3. What a
    bare `yo compile <entry>` proves beyond its entry file is left to S6a's PR.
12. **Cache keys must not carry a position.** §2.2: one inserted line re-solves
    every function below it, and an absolute entry path puts the machine's
    path in the key. *Judgment:* fix it in S4, before the per-function key of
    item 6 is built on the same text
    (`issues/fixed/2026-11-15-one-inserted-line-invalidates-the-verify-cache-for-every-function-below-it.md`). **Done (S4-1,
    §3.2).**
13. **Sharing verdicts.** A verdict is deterministic and its key is the query,
    the solver's version and the budget, so once item 12 holds a cache
    directory is valid on any machine. *Judgment:* CI persists
    `<cache>/verify-cache` between runs, which makes its cold run a warm one;
    no new mechanism is needed beyond `YO_CACHE_DIR`. Shipping std's verdicts
    in a release was considered and is not useful under item 11's judgment: a
    consumer never proves std's bodies. *Asked again 2026-12-29*, for proofs that the kernel checks
    again: [the question](../../issues/questions/2026-12-29-who-proves-the-checks-of-std-in-a-users-program.md).
    Wired in v0.2.87 (VCACHE-2):
    `issues/fixed/2026-12-08-ci-re-solves-every-verify-query-on-every-run.md`.
14. **A contract on a suspended result** (D11a, 2026-12-09). On a function that
    returns `Impl(Future(T))`, `ensures` names the future, and no clause speaks
    about the `T` it resolves to or about an item a generator yields. Such a
    function owes nothing until one does (§2.4 item 3): 249 functions in `std/`
    and 97 in `src/`. *Judgment:* a clause over the resolved value, asserted where
    the body completes; design it after async generators (v0.3.1 to v0.3.2).
15. **A `requires` on a declaration** (D11a, 2026-12-09). A precondition of an
    `extern` function could be proved or asserted at each call site. It is an
    error today (§2.4 item 7) because nothing checks it. *Judgment:* worth
    building once the spec language can state what C requires, which is the
    raw-buffer model of S3.
16. **The waiver's size** (D11a, 2026-12-09). If more than about 15% of std's
    owing functions end as baseline lines with a reason, the residue is a class
    and needs a shape rule or a spelling in the signature. *Answered 2026-12-22:*
    it is S6d's condition T2, measured on the whole of std.

## 6. What does not change

- A Yo author never needs anything but `yo`. (It read "and the solver it fetches"; there is none since K0.)
- A `spec/` directory keeps its gate. What changes is where the gate lives (D13, amended by D14): the rule that an unproved `law` fails in every proving mode (now every proof with no run-time fallback), not a `--strict` flag; a module's strict pragma is gone at S6a. What S6a adds is D11a's written-spec rule where a package has a baseline file.
- An `assumed()` contract that nothing checks never elides a guard. A clause of it that runs is a check like any other, and so a
  premise (PROOF_KERNEL §11.5).
- Partial correctness stays the default ([`FORMAL_VERIFICATION`](FORMAL_VERIFICATION.md) D12); termination is not made mandatory.
