# VERDICTS-129 — the written-spec rule is a package's rule in 0.3; the default waits for the builds to prove (Fable 5.2, 2026-12-22)

Status: **Adopted 2026-12-22 by the coordinator, under the maintainer's standing delegation to Fable (lane name `VERDICTS-S6C`); built in v0.2.94 as DEFAULT_ON_VERIFICATION S6c.** The verdict follows as delivered. The maintainer delegated the decision. It amends D11a and the S6c row of `plans/backlog/DEFAULT_ON_VERIFICATION.md`, §4.2 of `plans/reference/SPEC_AND_PROOF.md`, and "What would change my mind" of `plans/verdicts/VERDICTS-104.md`. No plan file is edited here: the lane applies the edits listed under "Consequences for the plan".

Fact base: the lane's worktree `~/Workspace/Yo-wt/v94-s6c` at `0bdea77a56` (`origin/v0292/k0`), read. **read** = from source, by me; **counted** = counted by me today, read-only, on that tree; **lane** = the lane's number, not reproduced; *Judgment* = an assessment. Nothing was built or run for this verdict.

## The question

S6c (v0.2.94, the last item before the 0.3 freeze) makes D11a the default: a function with no written spec is a compile error in every package. The lane's phase 1 study (`~/Workspace/Yo-wt/v0273/lanes/v94-s6c.md`) asks to reconsider, because PROOF_KERNEL K0 removed the solver from the product. Its options: A, the rule applies only to a package with a `spec-baseline.tsv` and becomes the default at K6; B, on by default for a narrowed set of functions; C, as decided. It recommends A. Five items need a ruling: the shape and its trigger; a file in no package; the home of the baseline writer; what the shape rule requires; E0928.

## Verdict

| Item | Ruling | Confidence |
| --- | --- | --- |
| 1. The shape | **A, with two changes to the rule itself and a stated trigger.** In 0.3 the rule is a package's: it applies where the package has a `spec-baseline.tsv`, checked with no solver by `check`, `compile` and `build`. "Specified by its definition" is decided by the body's form, not by what a prover can encode. The default (a new step, **S6d**) is one flip for every package after K6, when three conditions hold (below). B and C are rejected | the opt-in 80%; the form rule 70%; the trigger 70% |
| 2. A file in no package | **Owes nothing, before and after S6d.** The rule and its one exception list belong to a package | 80% |
| 3. The writer | **Yes: `yo fix <path> --spec-baseline`.** It creates the file when the package has none and removes stale lines when it has one. It never adds a line to an existing file. A stale line is an error in the checker | 75% |
| 4. The shape rule | **It is a condition for counting, not a test for `trivial`, and it gains no list of tautologies.** A clause counts only if it names the result or the post-state of a `&mut` parameter; an occurrence under `old(...)` is an input. `ensures(r == r)` passes it. `trivial` stays what it was, a clause that holds for any body, and only a proof decides it: it returns at K6 | 75% |
| 5. E0928 | **Changed, in v0.2.94, as S6c's first PR.** A clause that is asserted at run time may call a contracted function. Code that never runs may not, as today | 75% |

**For the maintainer.** One change goes beyond the lane's three options: about half of what D11a bills in `std/` and `src/` stops owing, because the function's body is one expression. This does not reverse "every function is specified". It moves the boundary of a class D11a already has, from "the encoder knows its types" to the definition `SPEC_AND_PROOF.md` §4.3 already gives.

## Evidence I checked myself

| Fact | Result | Label |
| --- | --- | --- |
| The shape rule | `ensures_clause_names_an_output` is `_names_any_atom(clause, _output_names(input))` (`src/verifier/vc.yo:11887–11936`): true when any atom of the clause is the result's label or a `&mut` parameter's name. `r == r` passes. An occurrence under `old(...)` passes too, so `ensures(old(x.*) > i32(0))` counts as stating what the function does to `x` | read |
| What caught `r == r` before K0 | The `ensures-trivial` probe, a solver query (`_trivial_scan_one`, `src/verifier/driver.yo:2357`). It is reachable from the Z3 tests only | read |
| E0928 on a clause that runs | `check_spec_context_call` (`src/evaluator/builtins/contracts.yo:1050`) puts a call inside a spliced clause in `SpecContext.Spec` on purpose (`in_spliced_clause => SpecContext.Spec`), and rejects a callee for which `_has_contract` holds: a `requires` alone is enough. The message says "nothing runs a specification" | read |
| Why E0928 exists | `issues/fixed/2026-11-27-an-ensures-clause-calls-a-diverging-function.md`: the clause was proved from the callee's false `ensures`, **its assert was erased**, and a caller assumed it. Both steps are gone: no build proves (K-D2) and nothing erases (`--proved-checks` is deleted, K-D7) | read |
| The lane's probes | `p1` (`next_prime` calls a contracted `is_prime` in its `ensures`) and `p2` (a clause restating a recursion) are E0928; `p3` is E0901 (the clause reads a moved `String`); `p4` is E0634 (`r == arg` on an unbounded `T`); `p6` (`ensures(a == a)`) passes `check` | read (the lane's outputs) |
| The baseline after K0 | No `write-baseline` in `src/`. `read_spec_baseline` has one caller, `_place_report`, in the verifier driver. `_spec_package_root` is `.None` with no `yo.toml` above the module, so a loose file has no baseline state today | read |
| The name bug | 368 of the 1,886 data lines of `std/spec-baseline.tsv` begin `generic.` | counted |
| `yo fix` | Plain `yo fix` applies a repair only when one edit fixes the diagnostic. A repair that is one of several is selected by a flag: `--generic-bounds` "writes the bounds the error E0634 asks for" | read (`yo fix --help`) |
| **Owing functions whose body is a term** | Over the lane's own lists of owing functions: `std/` 1,037 of 2,178 (**48%**), `src/` 2,986 of 6,922 (**43%**), the five example projects 175 of 651 (**27%**). A lexical test: no loop, assignment, `mut`, `return`, `panic`, `assert`, `unsafe(...)` or statement other than a `:=` binding in the body, and no `&mut` parameter. 111 `src/` functions were not parsed. A sample of 24 of them: getters, constructors, range predicates, casts, one-call delegations | counted |
| The lane's std sample | I read its 45 rows. The 12 "restates" are all getters, casts, constructors or predicates. I would move two or three "unstatable" to "meaningful" (`Deque.contains` can state `!r \|\| (self.len() > usize(0))`), and three "meaningful" are generous (`f64.exp`, `f64.asin`, `AtomicU32.new`). The shares move by under ten points | read |
| The unstatable share, pooled | The lane's three random samples: 38 of 120, **32%**, a 95% interval of 23% to 40% for one judge. Moving a third of them to "statable" gives 21%. VERDICTS-104's limit for a waiver class is about 15% | counted from the lane's rows |
| The lane's run times | Two runs on a busy box. Indicative only; PROOF_KERNEL §8 question 7 owes the real measurement | lane |

One weakness in the lane's case, which changes the ruling's shape and not its direction. Its `docs/en-US` figure (19% of 187 meaningful) does not subtract transparent functions, and "restates the body" is nearly the definition of "the body is its meaning". So "most of what the rule asks for is noise" overstates what D11a asks of `i32` examples. What the figure does show is that the class "specified by its definition" is drawn in the wrong place: `Path.is_absolute` (`self._is_absolute`) owes a contract because the encoder does not know `Path`.

## Item 1: the shape, and why

**What K0 removed.** D11a answered D11's objections with three things. Each one waits for K6:

1. *"A model meets a mandatory rule with `ensures(true)`"* was answered by the `trivial` probe. With no prover, what is left accepts `ensures(r == r)` and `ensures(r >= usize(0))`.
2. *A helper owes because its caller's proof needs its contract.* Nothing proves.
3. *A clause's cost ends when it is proved.* Every assert stays in every build until S6b, which is after K6.

A rule that is mandatory for every program, that noise satisfies, and whose every clause costs run time, is the rule D11 argued against. The maintainer's decision was for D11a with its answers in place.

**VERDICTS-104's own limits.** It named what would move the default: its eval, and a waiver share above about 15% ("the residue is a class"). The eval has not run. The waiver share is 32% on the lane's samples, and above 20% under a correction a third in size. Two of the three causes are the K0 regime and not the programs: `identity`'s `r == arg` needs an equality that does not run, and `create_user`'s `r.name == old(name)` copies a string on every call. A clause that cannot run counts again when it is proved. That is K6.

**Why not C.** Every reason above. Also the freeze argument of VERDICTS-110 (S6c is the one step that fails programs 0.3.0 accepts) is real but small: S6d will fail a 0.3 package that has no baseline, and one command, `yo fix . --spec-baseline`, makes it pass with every function listed as debt. 0.3 already says that proofs arrive with K6 in `yo check` and `yo build`; the default arrives with them, as one announced change.

**Why not B.** Its first half is right and is adopted as a definition (below). Its second half, "returns a number or a length", is a filter fitted to a sample: a function that returns a `String` from a loop has as much to state. A rule about result types is a patch.

**Why the file stays the switch.** It is S6a's design (D13: no flag and no pragma states a requirement). A `yo.toml` key would be a second home for one fact, and it would be deleted at S6d. With the file, S6d deletes nothing: a package with no file is read as a package with an empty one. `yo init` does not write the file: that would be the default for every new project without the eval.

**Change 1: "specified by its definition" is decided by form.** A function with a body is specified by its definition when:

- its body would be a legal `logic` body, calls aside: one expression, with `:=` bindings in a block, and no loop, assignment, `panic`, `assert`, early `return` or other statement;
- it takes no `&mut` parameter and holds no `unsafe(...)` (D11a item 7 stands: the function that holds the `unsafe(...)` call owes);
- a self call needs a written `decreases`, as for a `logic` function.

Reasons:

- It is the reference definition. `SPEC_AND_PROOF.md` §4.3 gives an executable function's meaning at a use as "its contract; or its body, when it has no contract and the body would be a legal `logic` body". The encoder's reach was an implementation limit laid over it.
- An error must be defined by the language. Under the walk, which functions owe changes when K4 replaces `encode.yo`.
- K0 left `vc.yo` reachable from tests only. A checker that calls `probe_spec_transparent` puts the VC walk back in every `yo check`.
- The sweep. Without it std's sweep writes about a thousand clauses of the shape `ensures(r == self._len)`, each asserted on every call in every user's build until S6b.

What a prover can read is a separate matter, reported by the prover. At K6 a caller's proof that cannot read such a body is `runtime-checked` and names the callee; the author adds a contract where a proof needs one. After item 5 that contract no longer breaks the clauses that call the function.

**The trigger: S6d, written specs by default.** One PR, after K6, for every package at once. All three must hold:

| | Condition | Why |
| --- | --- | --- |
| T1 | PROOF_KERNEL K6 has landed: `check`, `compile` and `build` prove | `trivial` is decided by a proof again, and a clause that cannot run (a quantifier, a `logic` call, an equality on an unbounded `T`) counts when proved |
| T2 | `std/spec-baseline.tsv` holds only waivers, and they are at most 15% of std's owing functions under the form rule | VERDICTS-104's limit, measured on the whole sweep and not on 45 rows. Above it, the residue is named as a class first |
| T3 | The eval of VERDICTS-104 on the K6 binary (TD-1's harness, a `spec` arm against the `pack` arm): first-attempt pass on the middle tier falls by at most ten points; at most half the clauses are restated or trivial; a clause stops at least 3 of 12 seeded wrong bodies | The first two are VERDICTS-104's. The third is the lane's and is adopted |

If T2 or T3 fails, the default stays off and the question goes to `issues/questions/`. The eval is not run in v0.2.94: no default depends on it.

## Item 2: a file in no package

It owes nothing, and S6d does not change that. The rule has one exception, a line in the package's baseline; a file with no `yo.toml` above it has nowhere to write one, so a function with nothing checkable to state would have no way to compile. `yo check loose.yo` and `yo compile loose.yo` report nothing about written specs.

Consequences: a code block of the manual or the pack is such a file, so the sweep of `docs/` (about 150 clauses in each language) is not done now and is not needed at S6d; of the 431 owing CLI-case functions only the 27 inside a package are ever reached. The manual shows contracts where it teaches them.

## Item 3: the writer

`yo fix <path> --spec-baseline`, for the package whose `yo.toml` is nearest above `<path>` (none: an error that says a baseline belongs to a package).

- **No file:** it writes one, every unspecified function as a line with no reason, sorted. This is the act that puts a package under the rule.
- **A file:** it removes each line that names no unspecified function. It adds nothing and keeps every reason and every wildcard line. A new line is a hand edit: a waiver is a statement with a reason, and debt may not grow.
- `--dry-run` prints the result.

Why `yo fix`: the baseline line is one of the two repairs the error offers, and `yo fix` already selects a non-unique repair by flag (`--generic-bounds` for E0634). `yo check` stays a command that writes nothing.

**A stale line is an error** in the checker, for each module the command read: a line that names a function which is specified, or which the module does not hold. A wildcard line is not judged. This is "the file may only shrink" enforced for every package and not only by this repo's `scripts/check-spec-baseline.sh`, and it closes in general the hole the lane found by accident: a line left behind waives the next function of that name.

## Item 4: the shape rule

- **What it requires:** the clause names the result, or a `&mut` parameter outside `old(...)`. This is the one change: today `ensures(old(x.*) > i32(0))` counts, and it states a fact about the input.
- **What it is called:** a clause that fails it "names no output" and does not count. It is not `trivial`.
- **`ensures(r == r)` passes, and no pattern is added to stop it.** "Holds for any body" is a semantic property. A list of spellings (`e == e`, `r >= usize(0)`, `(r + i32(0)) == r`) is a patch that the next spelling walks around, and it would make a second, weaker meaning of `trivial`. The property is decided by a proof (K6) and measured by generated inputs (AGENT_ONLY RV-2).
- This is the first reason for item 1: until K6 nothing mechanical separates a clause that states something from one that does not, so the rule cannot be what every program must meet. In a package that chose the rule the incentive to game it is small, and this tree's sweep writes each contract without the body in context.

## Item 5: E0928

The rule's reason was "nothing runs a specification". Since K0 that is false of a clause that is asserted, and K-D6 says what such a clause means: what it does when it runs. The new rule:

| A call to a contracted function, from | Ruling |
| --- | --- |
| A `requires`, `ensures` or `invariant` that is asserted at run time | **Allowed.** The call runs; the callee's own asserts run inside it; if it does not return, the caller does not get past the clause |
| A clause that cannot run (it quantifies, calls a `logic` function, is a `decreases`), a `logic` body, a lemma, a `ghost(...)` binding, a proof block | E0928, as today. A law's clauses keep their exception |
| A clause of the function it calls (`fact`'s `ensures` calling `fact`) | E0928 stays. The function would be stated by itself; with the same arguments the assert never ends. Its meaning is a `logic` function, which counts at K6, or a written `decreases` on a term body |

Soundness, for K4 to S6b: **a clause that calls a contracted function is never proved from that callee's contract until the kernel path shows the call returns** (K5 decides the form). Until then such a clause is an assert in every build, is never erased, and a proof that uses it is `runtime-checked`. The 2026-11-27 false proof needed the clause proved and its assert erased; the rule forbids both for this clause. G1a gains this kind and its kept twin.

Why v0.2.94 and not later:

- S6c gates std again under a rule that says "write a contract". Today, obeying it for `is_prime`, `String.len` or `ArrayList.contains` breaks every clause that calls them.
- `yo explain E0928` and the manual say a specification never runs. 0.3 says a contract is a check at run time. Both cannot ship.
- The std sweep starts in v0.3.1 and std is checked by the seed: the seed must carry the relaxation before the first reader gets a contract.

## Consequences for the plan

**`DEFAULT_ON_VERIFICATION.md`**

- Header: an amendment line dated 2026-12-22 naming this verdict.
- D11a's row and §2.4: "`unspecified` and `trivial` are errors by default, in every package" becomes "in a package that has a baseline file; in every package from S6d".
  - Item 2, *its definition*: the form rule above, citing SPEC_AND_PROOF §4.3. The sentence "E0928 already forbids a contract on a function that a specification calls" goes.
  - Item 4: the shape rule as in item 4 here; `trivial` is decided by a proof and is dormant until K6.
  - Item 9: the file is the switch until S6d; the writer is `yo fix <path> --spec-baseline`; a stale line is an error.
  - New item: a file in no package owes nothing.
  - The counts (2,090 and 6,451 owing) are re-measured by the checker under the form rule.
- §3: the S6c row becomes "**the rule is enforced again, with no solver, in a package with a baseline** (v0.2.94)": the checker in `check`, `compile` and `build`, the two gaps of §2.4, the name index fix, the writer, E0928's change, std and `src/` gated. No eval, and no sweep of the docs, the pack or the CLI cases. A new row **S6d** carries the old title and T1 to T3.
- §4: the gate row "S6c, written specs by default" becomes S6d's, with T1 to T3. G1a gains the clause that calls a contracted function.
- §5 item 16 (the waiver's size): answered by T2.

**`SPEC_AND_PROOF.md` §4.2.** The row "executable, with a contract" reads, from spec: "in a clause asserted at run time: yes; elsewhere no, except in a law's clauses". The first bullet under the table is rewritten with the soundness sentence above.

**`PROOF_KERNEL.md`.** K4 and K5: the sentence on a clause that calls a contracted function. K6's row: S6d follows it, on T1 to T3. §8 question 7 keeps its own words: the run-time cost is measured during std's sweep, on the first hot module at full density.

**`ROADMAP.md`.** The v0.2.94 row: S6c as rewritten; the eval, the sweep of docs, pack and cases and the cost measurement leave the row (the measurement goes to the std sweep, v0.3.1 to v0.3.2). The freeze and "v0.3.0 is cut right after S6c" stand. The line on what waits for K6 gains S6d.

**`VERDICTS-104`.** Not rewritten (a record). Its trip-wire on waivers is taken as reached on the evidence above, and its eval moves to S6d.

**Docs, both languages.** The contracts page states the rule, that a package turns it on with `yo fix . --spec-baseline`, what counts, and that no command proves in this release. `FORMAL_VERIFICATION.md`'s E0928 paragraph and `yo explain E0928` are rewritten. The pack replaces one sentence.

## The DECISIONS rows

| Row | Change |
| --- | --- |
| `DEFAULT_ON_VERIFICATION.D11a` | Stays `decided`. Rule text: "Every function with a body is specified: by a contract (an `ensures` that names an output and is asserted or proved), by its definition (a body that would be a legal `logic` body, no `&mut` parameter, no `unsafe(...)`), by its trait, or as specification; owes nothing by shape; else `unspecified`, an error in a package with a `spec-baseline.tsv` unless a line names it, and in every package from S6d; a stale line is an error". Check: the new E-code and its tests, `scripts/check-spec-baseline.sh` |
| `DEFAULT_ON_VERIFICATION.D11a-wildcard` | The clause on `--write-baseline` becomes "`yo fix --spec-baseline` keeps them". Check: the writer's cli-case, in place of `none:` (the none-baseline falls by one) |
| new `DEFAULT_ON_VERIFICATION.D11a-package-rule` | "The written-spec rule is a package's: a file with no `yo.toml` above it owes nothing, before and after S6d; until S6d the baseline file is the switch". Check: a cli-case |
| new `DEFAULT_ON_VERIFICATION.D11a-names-an-output` | "A clause counts only if it names the result or a `&mut` parameter outside `old(...)`; this is not `trivial`, which is decided by a proof and returns at K6; no list of tautologies". Check: the checker's test |
| new `DEFAULT_ON_VERIFICATION.spec-baseline-writer` | "`yo fix <path> --spec-baseline` creates a package's baseline and removes stale lines; it never adds a line to an existing file". Check: the cli-case |
| new `DEFAULT_ON_VERIFICATION.S6d-default` | "Written specs become the default in one flip after K6, when std's baseline holds only waivers at 15% or under and the eval passes". Check: `none: not built` (the none-baseline rises by one) |
| new `SPEC_AND_PROOF.run-clause-calls-contracted` | "A clause asserted at run time may call a contracted function; code that never runs and a function's own clause may not (E0928); such a clause is never proved from the callee's contract until the call is shown to return". Check: E0928 and the new test |

## What the lane must do (v0.2.94)

1. **PR 1, E0928.** The evaluator change; in `vc.yo`, a contracted call inside a clause puts the clause outside what is proved (the 2026-11-27 reproducer as a fixture of the Z3 tests: never `ok`). A test that fails before: `p1` compiles, and a wrong `next_prime` stops at its assert. `yo explain`, the manual in both languages, SPEC_AND_PROOF §4.2.
2. **PR 2, the checker.** Solver-free, in `check`, `compile` and `build`, on for a package with a baseline and with no other switch. The form rule with no call into `vc.yo`'s walk; both gaps of §2.4; the name index fix; the `old(...)` change; the stale-line error; the new E-code. Both baselines regenerated in this PR (the renamed keys will show as new lines to `check-spec-baseline.sh` on the PR's run: say so in the PR body).
3. **PR 3, the writer** and its cli-cases, then the docs and the pack sentence.
4. **The plan edits and the rows above**, with this verdict checked in under `plans/verdicts/`.
5. **File what was found** (AGENTS.md): the `generic` owner in the name index, a `never` result that owes, and two functions on one source line sharing a row key, each as an `issues/` doc with a test.
6. **Report in the PR body** the owing counts of `std/` and `src/` under the form rule, against my lexical 52% and 57%.
7. **Dropped from phase 2:** the sweep tool and the eval. No model spend.

## What would change my mind

- **The form rule.** The checker's count differs from mine by more than fifteen points, or a read of 50 term-bodied functions finds more than a fifth with something a contract would add. The class would then need a narrower form.
- **The trigger.** K6 slips past the end of 2027 while RV-2 is built: generated inputs against the asserts would then be the check on a clause's worth, and T1 could be met by RV-2 in K6's place.
- **E0928.** A program in which an asserted clause's call to a contracted function lets a caller act on a fact no run established. I found none: every path to the fact runs the call.
