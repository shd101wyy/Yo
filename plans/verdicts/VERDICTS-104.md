# VERDICTS-104 — written specs are mandatory, for every function with a body (D11a) (Fable 5.2, 2026-12-09)

Status: the verdict as delivered. The maintainer decided two things on 2026-12-09: written specs are mandatory, and the rule covers every function with a body, not only exported ones. The maintainer left the mechanics, the exemptions and the `extern` question to this verdict. It supersedes D11 of `plans/backlog/DEFAULT_ON_VERIFICATION.md` (2026-12-08) and Q2 of `plans/backlog/AGENT_ONLY_POSITION.md`, where I kept D11 at 80% that morning. The plan edits are applied in those two files, `plans/backlog/SELF_VERIFICATION.md` and `plans/ROADMAP.md`. One finding is filed under `issues/`. The probes and census scripts are in `v104-probes/` beside this file's source.

Fact base: `origin/develop` `246dee3ee`. **measured** = run or counted today with the develop-built binary `yo 0.2.85` (`c0f1d5d87`) and Z3 5.1.0; **read** = from source; **cited** = another plan's number; *Judgment* = an assessment. The counts are a lexical census (`v104-probes/count_exports.py`): module-level functions and `impl` methods with a body in non-test files. Closures are not counted.

## Verdict

| Part | Ruling | Confidence |
| --- | --- | --- |
| Mandatory | **Yes.** `unspecified` and `trivial` are errors by default. Two findings reverse my 80% for "graded": a written `ensures` on code the solver cannot walk is an assert at every return, not a trusted claim (probe B), and a count that nobody is obliged to lower does not fall when no person reads it | 75% |
| Scope: every function with a body | **Yes, with one class the maintainer's text did not name.** A function is specified by a contract, by its definition (it is spec-transparent), by its trait, or by being specification. The second class is forced by E0928: a contracted function cannot be called from a specification | 70% |
| Outside the subset | **It owes a contract too**, checked at run time. A clause that nothing checks (not proved and not runnable) does not count, with or without `assumed()`. That closes the cheap exit D11 feared, without making `assumed` an error | 80% |
| `extern`, `c_include` | **A declaration owes nothing and may not carry a contract.** The function that holds the `unsafe(...)` call owes one, like any function with a body. A contract on a declaration is inert today (probes D, E), so it becomes a compile error | 80% |
| Exemptions | By shape only, each counted as a class: no value to state, a suspended result, compile-time functions, test files, `main`, closures, derived impls. No opt-out syntax. A function with nothing to state is a line with a reason in the package's baseline | 70% |
| Migration | **One flip for every package, in v0.3.1, and no per-package flips.** A baseline file of function names is how develop stays green while 8,541 functions are swept. It is debt, not compatibility. This tree is gated from v0.2.90. std is swept by v0.3.2, `src/` by v0.4.0 | the mechanism 80%; the dates 60% |
| Independence | **No language rule that the spec is written first.** `yo diff` classes a change that edits a function's contract and body together. The sweeps write each contract without the body in context. RV-2 becomes the first A3 build item | 70% |

**For the maintainer.** Three consequences that the two decisions carry and that were not in the question:

1. **D6's lenient row nearly empties.** D6 keeps the guard of a refuted index, division or shift only when the function has no contract. Under D11a almost every function has one, so inside the subset a partial operation is proved or declared by a `requires`, in the default as in the strict pragma. This is AGENT_ONLY's "a panic is declared by a `requires`". 5 of std's 2,135 walked functions refute an automatic obligation today (**measured**; all five are rotate helpers with an unconstrained shift).
2. **A function used in specifications stays uncontracted.** `ensures(r == sq(x))` needs `sq` transparent, and E0928 rejects a contract on it. So "every function has a contract" is not the rule. "Every function is specified" is.
3. **The rule's quality check exists for under 5% of functions today.** The solver, the `trivial` probe and RV-3a reach code inside the subset. Outside it, only tests run the asserts until RV-2 exists. The rule is still right, and RV-2 is now the most valuable unbuilt item.

## What was measured

| Fact | Number | Label |
| --- | --- | --- |
| Functions with a body, `std/` (182 non-test files) | 3,382: 2,791 module-level functions and inherent methods, 591 trait impl methods | measured |
| Functions with a body, `src/` (270 files) | 7,702 | measured |
| **Owe a spec under D11a** | **std 2,090** (1,372 exported, 718 private), **src 6,451** (2,628 exported, 3,823 private): **8,541** | measured |
| Owe nothing by shape, std | 591 trait impl methods (the debt is about 60 trait methods), 272 compile-time functions, 249 with a suspended result, 171 with no value to state | measured |
| Owe nothing by shape, src | 1,123 with no value to state, 97 with a suspended result, 23 trait impl methods, 7 compile-time, `main` | measured |
| Already carry an `ensures` | std 9 (all `assumed()`), src 0 | measured |
| The superseded scope (exported, D11's exemptions, no `ensures`) | std 1,601, src 2,809 | measured |
| Outside the subset, std | 2,035 of the 2,135 functions `yo verify` walks in 35 targets (all of std but the prelude): **95.3%**. 86 `ok` (81 of them vacuous), 9 `assumed`, 5 `refuted`. Of 1,089 exported owing functions matched by line, 1,059 are outside (97.2%) | measured |
| Outside the subset, `src/` sample | 912 of 939 (97.1%) in `src/types`, `formatter.yo`, `utils.yo`, `target.yo`, `toml-edit.yo`, `lock-file.yo`; SELF_VERIFICATION's baseline was 3,992 of 4,049 | measured; cited |
| Why a function is outside (the first obstacle), std | a parameter type the encoder does not know: 1,578. A callee with no contract: 375 (163 + 212 untyped). Everything else: 82 | measured |
| `yo verify` over those 41 targets | 651 s in sequence, 2 to 27 s per std directory, 156 s for `src/types` | measured |
| Doc, pack and CLI-case functions the default reaches | `docs/en-US` 184 in 506 blocks, `pack/` 11, `tests/cli-cases` 296 in 698 files | measured |
| A clause's size | 32 characters mean (`tests/spec`, 340 clauses) to 59 (std, 9), against a mean signature of 47 (std) and 65 (`src/`) | measured |

## How the verifier uses a callee

The coordinator asked whether a non-exported callee is inlined or used through its contract. Export status plays no part. The contract does (**read**: `_callee_call_term`, `_transparent_call_term` in `src/verifier/vc.yo`):

1. **A contracted callee is used through its contract only.** The caller proves the `requires` and assumes the `ensures` over a fresh result. The body is never read, whatever the callee's own outcome.
2. **An uncontracted callee is inlined when it is transparent:** its body is in the subset, has no loop, cannot panic, changes no argument, and does not recurse without `decreases`.
3. **Any other uncontracted callee puts the caller outside the subset** ("call to a callee without contracts"). That is the first obstacle for 375 of std's 2,035 outside functions.

So the maintainer's reason holds in the checker's own terms: where a helper is not transparent, its caller's proof needs the helper's contract. Case 2 is the limit. Probe C (**measured**): giving `sq` a contract turns a proved `ensures(r == sq(x))` elsewhere into E0928.

**Is an unproved `ensures` an assumption at the call site? Yes.** Probe B (**measured**): `digits` has a String body and a false `ensures(r == u32(7))`. Its caller `pick` proves `ensures(r == u32(8))` from that clause alone and reports `ok` with an empty `assumes`. In `runtime` mode and in `verify+` the program stops inside `digits` with `ensures failed: r == u32(7)`, before `pick` can use the false fact. The claim is checked on every run that reaches it. Two things follow for D11a: the caller's `ok` must name what it rests on, and a clause that cannot run (it quantifies, uses `==>` or a ghost collection, or calls a `logic` function) is trusted outright when it is not proved.

## D11a, the text

It replaces §2.4 of DEFAULT_ON_VERIFICATION. D11's text stays below it as superseded.

1. **Who owes.** Every module-level function and inherent method with a body, exported or not, that returns a value or takes a `&mut` parameter.
2. **What counts as a spec.** One of four; anything else is `unspecified`.
   - *A contract:* at least one `ensures` clause that is not `trivial` and that something checks. Either the solver proves it, or it is an assert at every return.
   - *Its definition:* the function is spec-transparent, so every caller's proof reads its body. E0928 already forbids a contract on a function that a specification calls.
   - *Its trait:* an `impl` method or a trait default inherits the trait method's contract. The debt is the trait's: a trait method owes a contract, or a law of its trait that names it, once.
   - *It is specification:* `logic`, `lemma`, `law`.
3. **Owes nothing, by shape, and is counted by class** (the table below).
4. **A clause that does not count.**
   - `trivial`, found three ways: S2b's probe; by shape with no solver (the clause names neither the result nor a `&mut` parameter); and D11's `contradictory` reading.
   - A clause nothing checks: not proved and not runnable.
5. **Severity.** `unspecified` and `trivial` are errors in `check`, `compile`, `build` and `verify`. No flag turns them off. The one exception is a function named in the package's baseline (9). `assumed`, `runtime-checked`, `unprobed` and `restated` are counts in every summary and in the JSON.
6. **Outside the subset.**
   - A contracted function whose body the walk cannot enter is `runtime-checked` and passes. `--strict` and the strict pragma keep today's failing `subset-error`.
   - An `ok` names the run-time checked contracts its proofs used, beside the `assumed()` ones.
   - No optimization level removes the assert of an unproved clause. S6b erases a check only when every clause its proof used is proved or asserted.
   - `pragma(Pragma.NoContracts);` leaves its module's functions `unspecified`.
7. **Declarations.** An `extern(...)` or `c_include(...)` declaration owes nothing and may not carry a contract. The function that holds the `unsafe(...)` call owes one.
8. **D6 stands.** Its row for a function with no contract now applies only to functions that owe nothing and to baseline entries.
9. **The baseline.** One file beside `yo.toml`, one line per function: module path, qualified name, and an optional reason. A line with a reason is a waiver for a function that has nothing checkable to state. A line without one is debt. The build fails when an `unspecified` function is not in the file. The file may only shrink: a new line shows in `yo diff`'s checks layer (FL-3), and until then `tree-hygiene` compares the file with `origin/develop`. `yo verify --write-baseline` writes it. `--strict` ignores it.
10. **Not checked by this rule:** whether a non-trivial `ensures` says enough. That is RV-2's and RV-3's work.

The three ways a function with a body is specified (checked 2026-12-09: `sq` and `area` are `ok`, and `words` is today's `subset-error`, which D11a reports as `runtime-checked`):

```yo
{ String } :: import("std/string");

// Specified by its definition: transparent, so a caller's proof reads the body.
sq :: (fn(x : i32) -> i32)(x * x);

// Specified by a contract the solver proves. The clause may call `sq` because
// `sq` has no contract (E0928 otherwise).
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
verify: 9 ok, 31 runtime-checked, 2 assumed, … (1 of the ok vacuous; 0 unspecified, 4 in the baseline; 0 trivial, 3 unprobed, 2 restated; 12 transparent, 7 by trait) — …
```

## Who owes what

| Function | Ruling | Why |
| --- | --- | --- |
| Private helper | Owes | Cases 1 to 3 above. The maintainer's point: a helper a model got wrong otherwise has no statement to be wrong against |
| Spec-transparent function | Specified by its definition | Its body is what callers prove against. E0928. RV-3a reports one whose mutants no caller's contract kills as `unobserved` |
| Generic function | Owes one contract on the definition, stated over its bounds | Counted once, verified per instance the run walks. The probe cannot encode a type parameter, so its clauses are `unprobed` |
| Trait impl method, trait default | Specified by its trait | The verifier already inherits the trait method's clauses and checks variance. About 60 std trait methods owe. `Iterator.next` is one waiver line, not one per impl |
| Derived impl | Owes nothing | No written body. Its meaning is the derive's definition, a closed list of seven |
| `logic`, `lemma`, `law` | Owe nothing | They are specification |
| Every function in a `*.test.yo` file, a `test(...)` body, `main` | Owe nothing | A test's assertions are its check. `main` is effect only |
| Closure, `io.async`, `gen` or `coro` body, a function bound inside a body | Owes nothing | It is an expression of the enclosing function, whose contract covers it |
| No value to state: a `unit`, `Result(unit, E)` or `Option(unit)` result and no `&mut` parameter | Owes nothing | A clause has no result to name. D6 still asks it for a `requires` |
| A suspended result: `Impl(Future(…))`, a generator, a coroutine | Owes nothing yet | `ensures` names the future, not the value it resolves to, and no clause speaks about a yielded item. Open question below. `yo effects` and SG-1 report what it does |
| Compile-time function (a `comptime(…)` result) | Owes nothing | It runs in the evaluator and its result is checked where it is used |
| `extern`, `c_include` declaration | Owes nothing; a contract on it is an error | Next section |

**Not exempt: a function that takes `io : Io` and returns a value.** It owes. If its result depends only on the world, that is a waiver with a reason.

## `extern` and `c_include`

A contract is worth what checks it. On a declaration with no body:

- **An `ensures` can be checked by nothing.** No body means no proof and no return to assert at. It would be `assumed()` with no hope of discharge, written at the exact place where an unchecked C contract enters Yo. Mandating it would mandate trusted claims.
- **A `requires` could be checked at each call site**, proved or asserted before the call. That is worth building later. What C mostly requires (valid pointers, buffer extents, NUL termination) needs the raw-buffer model, which the spec language does not have (THEOREM_PROVING_DIRECTION R1).
- **Today a contract on a declaration is inert** (**measured**, probes D and E). `abs` declared with `requires(x > int(-100))` runs on -200 and prints 201. A false `ensures` on it never fires. The verifier ignores both: the call is "an uncontracted, untyped callee". A clause that parses and checks nothing is the "green that covers nothing" the position forbids. Filed, S3.
- **The wrapper is where C's contract becomes a Yo contract.** Every call to a declaration is already inside `unsafe(...)` in a file with `Pragma.AllowUnsafe` (MEMORY_SAFETY). The function holding that call has a body, so D11a asks it for an `ensures`, and that clause is asserted on every return. std declares 771 functions in 61 `extern` and `c_include` blocks and calls them from 671 `unsafe(...)` sites, in about 380 functions (**measured**).

## What a mandatory spec is worth

**Why "graded" fails with no person present.** D11 asked for a spec "where it changes an outcome". That is a judgment, case by case, and the position removes the person who made it. A count has no owner, and RV-1's ratchet only stops it growing. The coordinator's point 4 is confirmed, with one correction: the `trivial` probe and RV-3a answer the gaming argument only inside the subset.

**The cheap exits under a mandatory rule, and what closes each.**

| Exit | Closed by |
| --- | --- |
| `ensures(true)`, a clause about a parameter only | `trivial`: the probe, and the shape rule where the probe cannot encode |
| `ensures(P), assumed()` with `P` not runnable | Item 4: a clause nothing checks does not count. A runnable `assumed()` clause is an assert and counts |
| Push the body out of the subset | Nothing to gain: the function still owes, and the clause is asserted |
| `ensures(r == <the body again>)` | Not closed, counted: `restated`. RV-3a must skip such a clause, because it kills every mutant by construction |
| A weak clause over a type the encoder does not know | Not closed until RV-2 and RV-3b: `unprobed` |
| `pragma(Pragma.NoContracts);` | Item 6 |
| A waiver | A line with a reason in a file that only shrinks |

**The restatement risk** (the coordinator's (c)). A contract written from the body by the model that wrote the body agrees with the body. What it is still worth:

- **It is the callee's whole meaning to a caller** (case 1). For a helper that cannot be transparent, a restated `ensures` is the only way a caller's proof learns the value.
- **It checks the next change.** Today's contract is an independent oracle for tomorrow's edit, made by another session or another model.
- **It is RV-2's oracle** and the assert a test run trips.

What it is not: evidence of intent, or a check on the change that introduced it. A mutant score will not show this either, since a restated clause kills every mutant.

**Independence** (point 6).

- **More mechanical, or only more voluminous?** As mechanical as the checks behind the contract. Inside the subset that is the solver. Outside it (95% of std) it is voluminous until generated inputs run the asserts (RV-2) and mutants measure the tests (RV-3b). D11a gives both their oracle on 8,541 functions instead of 9.
- **Spec first?** Not as a compiler rule. A new function's contract and body arrive in one diff, and the order of writing cannot be read from it. Two things can be checked:
  - **`yo diff` gains a class, `contract+body`:** a change that edits both the contract and the body of an existing function. Its body was not checked against a standing statement, so it is routed as an intent change (Q6). A body-only change under an unchanged contract is the checked case, and `yo diff` says so.
  - **The sweeps write blind.** The contract is written from the signature, the doc comment and the tests, by a call that has not been shown the body. The body must then meet it. Each disagreement is a wrong contract or a bug, and that rate is the sweep's yield. A sweep that reads the body produces 8,541 restatements.

## Costs

| Cost | Number | Label |
| --- | --- | --- |
| Contracts to write | About 8,200: 8,541 owing, less the transparent ones (at most the `ok` share, 4%), less waivers | measured; *Judgment* |
| std sweep | 2 to 3 lane-weeks: about 2,000 contracts, files of about 20 functions, a 7 to 27 s verify per directory, then that file's tests | *Judgment* |
| `src/` sweep | 8 to 12 lane-weeks. 97% is outside the subset, so a contract is exercised only by a stage-1 build (about 1 h) and the batteries. One `check ./src` is 261 to 284 s | *Judgment*; cited |
| Verify time | One body-independent probe per clause: about 11,000 queries, 5 to 6 CPU-minutes cold for the whole tree at the 30 ms per query of §2.2, divided by `--jobs`, then cached until the contract changes | *Judgment* from cited numbers |
| Run time | One assert per return of each unproved clause, in every build. Not measured. The `src/` sweep carries a gate: `check ./src` by a stage-1 built with the contracts stays within 5% in `instructions:u`, and a clause that breaks it is rewritten cheaper | *Judgment* |
| Tokens | A signature grows by a half to double. The tree grows by 0.27 to 0.50 MB on 18.0 MB (1.5% to 2.8%). In the API index the added text is the contract, which is what a caller reads the index for | measured |
| Code outside std and `src/` | 491 functions in the docs, the pack and the CLI cases owe or must be transparent; the goldens of the cases that change are re-recorded | measured |

## What changes in the plans

**DEFAULT_ON_VERIFICATION.**

- **D11** is marked superseded. **D11a** is added to §1's table and is §2.4.
- **S2b (v0.2.88)** gains: the shape rule; the `restated` and `unprobed` counts; the probe runs on functions outside the subset (its key holds no body); a contract on a bodyless declaration is an error. `trivial` is still a warning in this release.
- **S6a (v0.2.90)** carries the plumbing for every function with a body, not for exports: each function's class, `unspecified`, the outcome `runtime-checked`, run-time checked callees in `assumes`, the baseline file and `--write-baseline`. This tree is gated in the same PR: std's and `src/`'s baselines are generated, and CI fails on an `unspecified` or `trivial` function outside them. `yo init`'s templates are specified.
- **S6c (new, v0.3.1): the default.** `unspecified` and `trivial` are errors in every build of every package. It needs S6a, the docs, pack and CLI cases specified (v0.3.0's docs pass), and the eval of "What would change my mind" reported.
- **S6b** gains one sentence: it erases a check only when every clause its proof used is proved or asserted.
- **§5** gains two open questions: a clause about a future's resolved value and a generator's items; a `requires` on a declaration, checked at the call site.

**AGENT_ONLY_POSITION.**

- **§3.1's ruling and Q2** are reversed: contracts are required, by D11a. Recommendation 2 and §9's first bullet follow.
- **RV-1** lands with S6a, not in A2. For `unspecified` and `trivial` it is D11a's baseline of names. It keeps counts for `assumed`, `runtime-checked`, `unprobed`, `restated`, vacuous and waivers.
- **RV-2** is the first A3 item. **RV-3a** skips `restated` clauses and reports `unobserved` transparent functions. **FL-3** gains the `contract+body` class.

**ROADMAP.** The v0.2.88 and v0.2.90 rows name D11a's content, and v0.3.1 gains S6c.

## Staged plan

| Release | What |
| --- | --- |
| v0.2.87 | This verdict and the plan edits. No code |
| v0.2.88 | S2b as amended. The error for a contract on a declaration |
| v0.2.90 | S6a as amended. From here this tree adds no unspecified function |
| v0.3.0 | The docs pass specifies the docs' and the pack's examples and states the rule in the pack (it is within 100 bytes of its cap, so the sentence replaces one) |
| v0.3.1 | S6c, the default, for every package at once. std's sweep starts, blind, by directory |
| v0.3.2 | std's baseline holds only waivers. RV-2's first version |
| v0.3.x | The `src/` sweep, after FL-1 makes its loop cheap, behind the run-time gate |
| v0.4.0 | `src/`'s baseline holds only waivers. S6b as planned |

**Is one flip with a finished sweep better?** No. One flip, yes: there is no per-package switch and no "flips at zero" event, and a new project has no baseline, so it is under the rule from its first function. A finished sweep first, no: 8,541 contracts are ten or more lane-weeks, and develop cannot be red or frozen that long. The baseline is the same device as `known-failing.tsv`. It ends when the files hold only waivers.

**`src/` gets the later deadline** for four reasons: it is three times std's size; 97% of it is outside the subset; its loop is ten times slower per function; and its asserts run inside the compiler, so they need the run-time gate. std goes first because its contracts are what every consumer assumes (D10) and what G1 and G4 measure.

## What would change my mind

- **The default (S6c).** The eval: on TD-1's harness, with the rule in the pack, first-attempt pass falls by more than ten points on the middle tier, or more than half the clauses written are `restated` or `trivial` by shape. The default would then wait for a repair loop. The tree's gate would stay.
- **The scope.** std's first 300 blind contracts: if fewer than five disagreements are real and more than half of the private helpers' clauses come out `restated`, private helpers gain little, and I would bring the scope back to exported functions plus non-transparent helpers that a contracted function calls.
- **The waiver.** If more than about 15% of std's owing functions end as waivers, the residue is a class. It then needs a shape rule or a spelling in the signature, and "no opt-out syntax" falls.
- **The run-time gate.** If `src/` cannot hold 5% with cheap clauses, unproved asserts need a build mode, and "no optimization level removes one" falls.
- **Outside the subset.** RV-2 finding almost none of a set of seeded violations in run-time checked contracts. A clause there would then be worth little more than text.
- **`extern`.** A std bug traced to a C precondition that a call-site `requires` could have stated in today's spec language.

## Findings

- **Filed:** `issues/fixed/2026-12-09-a-contract-on-a-c-include-declaration-is-accepted-and-enforced-nowhere.md` (S3).
- **Not a bug, a requirement of D11a:** an `ok` whose proof used the contract of a function the verifier could not walk lists nothing in `assumes` (probe B). The run-time assert keeps it sound, and guard elision already refuses such a path (`VcCtx.unenforced`).
- **Data:** 5 std functions report `refuted` under `yo verify`: the rotate helpers of `std/hash.yo` and `std/crypto/{sha1,sha256,sha512,md5}.yo`, each a shift by an unconstrained amount. D6 covers them today, and D11a makes each owe a `requires`.
