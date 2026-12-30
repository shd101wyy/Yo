# The proved-arm pilot: can a model write what the prover accepts?

> **Archived 2026-12-31 (a finished results record).** The plan is [`PROVED_BY_DEFAULT`](../backlog/PROVED_BY_DEFAULT.md), gate PD6. The question it answers is
> [`may a pilot measure …`](../../issues/fixed/2026-12-29-may-a-pilot-measure-whether-a-model-can-satisfy-the-prover.md).

**Status:** result, 2026-12-31, on the released v0.2.97. **Two cheap models wrote programs with every check proved in 180 of 180 samples, as often as programs that only have to
work.** At the first answer it was 170 against 176. For small code that the prover can reach, the model is not the limit. What the rule costs is thought (2.7 to 5.7 times as many
reasoning tokens) and, in 16 of 180 answers, worse code, most of it because of two sentences in the manual. Both are corrected with this record.

## Method

[`scripts/eval/proved/README.md`](../../scripts/eval/proved/README.md) has the tasks, the arms, the grader and the sandbox. In short: a model gets the language pack, the manual's
chapter on verification, and a function's signature with its clauses. It has no compiler and no tool, and answers with the file. An answer that does not pass goes back with what
the tools say, at most three times.

- *lenient*: the file compiles, and a hidden test prints what it should, with the smallest and largest arguments too.
- *proved*: the same, and `yo check --report` proves every check but the function's own `requires`.
- **Tasks:** the twelve that were planned, and a second set of six longer ones, written while the first ran because its answers passed. The writer proved each one first with a solution of
  their own, so *the prover reaches all of them*.
- **Models:** `deepseek-v4.1-flash` and `hy4-flash`, through `opencode` 2.5.1. Five samples for each task, arm and model: 360 samples. A third arm, *hinted* (60 samples), is below.
- **Cost:** 2.32 USD at list price for 441 turns. It was paid from a subscription's allowance, 3% of a month.
- **What was sent:** the text above and nothing else; both models are served without retention or training. The service documents its command line for scripts and CI jobs. Its
  terms also forbid to "programmatically extract" output, which we read as copying the service and not as using that command.

## Result

| Model | Tasks | Samples per arm | *lenient*: first answer, at the end | *proved*: first answer, at the end | *lenient*: all checks proved unasked | Reasoning tokens, *lenient* and *proved* |
| --- | --- | --- | --- | --- | --- | --- |
| deepseek-v4.1-flash | first set | 60 | 59, 60 | 56, 60 | 43 | 129k, 806k |
| deepseek-v4.1-flash | second set | 30 | 30, 30 | 29, 30 | 24 | 77k, 363k |
| hy4-flash | first set | 60 | 59, 60 | 59, 60 | 45 | 426k, 1,235k |
| hy4-flash | second set | 30 | 28, 30 | 26, 30 | 20 | 258k, 623k |
| **both** | **18** | **180** | **176 (98%), 180** | **170 (94%), 180** | **132 (73%)** | **890k, 3,028k** |

**How sure this is.** By Wilson's interval 170 of 180 is 90 to 97%, 176 of 180 is 94 to 99%, 180 of 180 is 98 to 100%, and 132 of 180 is 66 to 79%. The samples of one task are not
independent. With the 18 tasks drawn again, the difference at the first answer is 3.3 points, from -1 to 9. That all 18 tasks were solved allows, at 95%, that up to 15% of tasks like them
are not.

**Against PD6:** "within 15 points on the first attempt" and "within 5 points after three repairs" both hold here. PD6 itself stays open: it asks for every tier of tasks and
models, and for code that nobody chose for being provable.

### Why ten samples of the proved arm needed a repair

| Cause | Samples | What it was |
| --- | --- | --- |
| The prover was too weak | 5 | An element of a list read twice is two values to it (`fit-budget`, 3); nothing is known of a `Result(unit, E)` made on two paths (`parse-time`, 2 repairs); a pivot limit on nested divisions (`to-clock`) |
| The model's clause was missing or too weak | 5 | A loop's invariant multiplied without saying that the product fits (`to-clock`, 4); a long helper without an `ensures` (`parse-time`) |
| The model gave up | 0 | |

Nine passed after one repair and one after two. The three gaps are filed:
[list elements](../../issues/2026-12-30-two-readings-of-one-list-element-are-two-values-to-the-prover.md),
[`Result(unit, E)`](../../issues/2026-12-30-an-ensures-on-a-result-of-unit-made-on-two-paths-is-not-proved.md),
[nested divisions](../../issues/2026-12-30-the-linear-pass-stops-at-its-pivot-limit-on-two-nested-divisions.md). Writing the tasks showed two more:
[a string's bytes](../../issues/2026-12-30-no-index-into-a-byte-slice-of-a-string-is-proved.md) and
[an arm that no return takes](../../issues/2026-12-30-a-check-that-no-return-reaches-is-reported-as-not-proved.md).

### What a proof comes for free with

In 13 of the 18 tasks nearly every *lenient* answer was proved unasked (123 of 130). The other five need a clause that only a proof needs: an `invariant` for `longest-run`, `window-sum`, `max-gain` and
`search`, and in `fit-budget` an element bound to a name. There 9 of 50 were proved.

### The code got worse in 16 of 180 proved answers

No answer has a `panic`; three have `assert`s, all proved. The explicit check took a quieter form. All final answers of the proved arm were read:

| What | Answers | Example |
| --- | --- | --- |
| A loop where `/` or an index would do | 5 | `to-clock` subtracts 3600 up to 1.2 million times; `at-or` counts up to its index one by one |
| A product with a constant as a chain of additions | 5 | `n10 := (n9 + acc)` for `acc * u32(10)` |
| A branch that cannot be taken and would give a wrong answer | 7 | `true => day_letter(i32(0))` after a test that `offset % 7` is between -6 and 6 |

(One has two of these, so they are 16 answers.) No *lenient* answer that was read for the same tasks has one. The third kind is the one to worry about: it satisfies the rule, and it
turns a mistake that a check would have stopped into a wrong result without a word. Neither the prover nor the hidden test sees it.

### The third arm: told what the prover knows

The sessions of the proved arm spent most of their thought on guessing what the prover understands. So one model got the first set again with half a page more, `arm-hinted.md`: products
with a constant, `/`, `%` and branch conditions need no help; what a loop builds up needs an `invariant`.

| `deepseek-v4.1-flash`, first set | *proved* | *hinted* |
| --- | --- | --- |
| Passed at the first answer, at the end | 56, 60 of 60 | 56, 60 of 60 |
| Reasoning tokens | 806k | 503k |
| Loops for a division, additions for a product | 5 answers | 0 |
| Branches that cannot be taken and would be wrong | 4 answers | 4 answers |

Three of its four repairs were the pivot limit and one was E0003. **The text is now in the manual, in both languages.** It cures the first two kinds and not the third, so the manual also says
to write a clause or a `panic` there.

## What the models misunderstood, and the text behind it

They had four compile errors in 360 samples (E0003; E0601 for a value without its `.Ok`; E0610 for `x.into(i32)` of an `i64`; `.Err(…)` whose enum was not inferred), so this list is
from their reasoning. The first three changed the answers; the others only cost thought. The numbers are the sessions, of the 180 of the proved arm, that come back to the subject; they are found by patterns, so they say how
common a doubt is and not more.

| # | What they believed or did not know | Sessions | The text |
| --- | --- | --- | --- |
| 1 | Whether a product with a constant is proved | 141 | The manual listed "a product of two values" as not followed. **Corrected:** "of two variables" |
| 2 | Whether `/` and `%` are understood | 91 | The manual said nothing. **Corrected** |
| 3 | A conversion such as `u16(n)` is checked, so it needs a guard | about 160 | The manual named "a narrowing cast in range" among the guards. It is none: the conversion keeps the low bits, and `--report` has no line for it. **Corrected**; whether it should trap is [an open question](../../issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md). The page of the eval repeated the mistake |
| 4 | Whether a caller sees into a helper, or needs its `ensures` | 143 | "A caller never opens the callee's body", and further down "a recursive or a long callee" is not followed. Both hold: a short function without clauses is read. No page says so in one place |
| 5 | Whether a call of std (`xs.len()`, `xs.get(i)`) can stand in a proof | 153 | No page says which contracts std has |
| 6 | Whether a loop needs a `decreases`, and whether an `unchecked` one fails | 113 | The clause is explained at length, and that nothing asks for it is said elsewhere |
| 7 | How `MIN` and `MAX` are written | 169 | The pack never shows `i32.MIN`; it is in FUNCTIONS, under traits. In `divide` 17 of 20 answers wrote the number out and none `i32.MIN` |
| 8 | When the right side of `:=` needs parentheses | 180 | The pack says it, and its first example has `t * i32(2)` as a block's tail without them. Every session thinks about this rule |
| 9 | How `/` rounds and which sign `%` has | 53 | Neither the pack nor the manual says it (toward zero; the sign of the left operand) |
| 10 | How to convert between integers: `i64(x)` or `x.into(i64)` | 58 | The pack's table has `x.into(i64)` beside Rust's `into()`, and the narrowing `into` does not exist (E0610) |

Numbers 1 to 3 are corrected with this record. Numbers 4 to 10 are proposals for the pack and the manual; the pack has a size limit, so 7, 9 and 10 want one line together.

## What follows

- **The order of the passes** (PROOF_KERNEL §11.8) stays with the ceiling measurement. Of the gaps above, list elements read twice comes first: it stopped the most samples, and it is in
  ordinary code.
- **`assert_by` and `calc`:** no session needed one. Nothing here asks for them before v0.3.3.
- **A lint or a line of the report for a branch that the prover shows cannot be taken** would make the third kind of worse code visible. The prover knows it already. This is a
  proposal, not a decision.

## What it does not show

- **Code beyond the prover's reach.** Each task was chosen because its proof exists. The rate for ordinary code is that of the prover's reach, which is 2,614 of 4,591 checks of std by the last count
  in the plans, and not 100%.
- **Writing the contract.** The `requires` and `ensures` of the target were given. The models wrote only `invariant`s and the contracts of their own helpers.
- **Large programs, `src/`, or changes to code that exists.** The longest answer has about a hundred lines.
- **A weaker model.** Both were at the ceiling, so the eval cannot rank them, and says nothing of smaller ones.
- **An agent with the compiler at hand.** These sessions had no tools. One with `yo check --report` would need fewer guesses; it was not measured.
- **The first failing line of a hidden test was shown in a repair round,** so an answer after a test failure is not blind. It never mattered: no answer failed a test.
