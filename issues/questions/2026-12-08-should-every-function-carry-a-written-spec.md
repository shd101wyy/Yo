# Should every function carry a written spec?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-08 at the maintainer's request, to be settled before DEFAULT_ON_VERIFICATION S6a (report by default, v0.2.90 on `plans/ROADMAP.md`).

## The question

Yo is written mostly by language models, and the case for verification on by default (`plans/backlog/DEFAULT_ON_VERIFICATION.md` §1) is that a model gains more from a compile-time counter-example than a human does. Should Yo go one step further and require every function to carry a written spec (`requires`/`ensures`)?

## What the tree does today

- **Automatic obligations need no spec.** An index, a division or a shift is a proof goal with no annotation. D6 settles what an uncontracted function gets when the goal is refuted:
  - under the default (`verify+`): the guard stays and the site is reported;
  - under the strict pragma (`verify`): the build fails.

  "Has a contract" means at least one `requires`, `ensures` or refinement.
- **A spec is the consumer's assumption.** By D10 a dependency is not proved by its consumer. Its contracts are what the consumer assumes.
- **Outcomes that pass without proving anything are already visible.**
  - `assumed()` and `outside-subset` pass `yo verify`, and `--strict` denies them.
  - `vacuous` marks an `ok` function that generated no obligation at all. It is counted in the summary and denied by nothing (`docs/en-US/FORMAL_VERIFICATION.md`, "vacuous is not an outcome").
- **Nothing detects an `ensures` that holds whatever the body does,** such as `ensures(true)` or `ensures(result >= 0)` on a `usize`. That function is `ok`, has an obligation, and is not `vacuous`.
- §2.2 measured on 2026-11-15: of the targets, 57 were `ok` and 50 of those were vacuous.

## Options

- **(A) Every function must carry a written spec.** This is a compile error under the default.
- **(B) None required.** Today's state: specs are where the author chose to write them.
- **(C) Graded: require a spec where it carries weight, and make the cheap ways around the rule visible.**
  1. *"No runtime error" is every function's implicit spec.* The automatic obligations already deliver it, with no written spec.
  2. *A refuted automatic obligation asks for a precondition.* D6's report for an uncontracted function carries the counter-example and the fix: write a `requires`. This wording is all that changes from D6.
  3. *Exported functions:* `yo verify` reports how many `pub` functions of the verified package carry no `ensures`. The strict pragma, or `--strict`, makes that an error in modules that claim to be fully proved (D3).
  4. *A trivially true spec gets a warning.* An `ensures` the solver proves from `requires` and the return type alone, with the body's result left unconstrained, claims nothing about the body. It costs one extra query per `ensures`, which the verify cache absorbs. `assumed()` stays reported apart from proved.

## Trade-offs

- **(A) will be met cheaply.** A model told to spec everything writes `ensures(true)` or restates the body. The rule is met while nothing is claimed, and every refactor edits twice the text.
  - Where the subset cannot express the property (I/O, async, text, heap shapes), (A) pushes `assumed()`. That is a trusted, unproved claim every caller then builds on, so it is worse than no spec.
  - (A) also multiplies obligations, and so build time, on small private helpers that the automatic obligations already cover.
- **(B) leaves exported APIs unspecified.** By D10 those contracts are exactly what consumers assume, so an exported function with no `ensures` gives its consumer nothing to prove against.
- **(C)** asks for specs at the two places where one changes an outcome: a partial operation that needs a precondition, and an API boundary. It makes the two cheap ways out visible: a trivially true spec (C.4) and `assumed()`. Its costs:
  - one extra query per `ensures`;
  - a coverage count that `--strict` can turn into an error;
  - a decision on how an exported function with no meaningful postcondition (`print`) opts out under strict.

## Recommendation

**(C).** Not (A), because a rule a model can meet with `ensures(true)` measures compliance, not correctness. Three points to settle:

1. **Under strict, does an exported function with no `ensures` fail?** Or is it only counted, with a written opt-out for functions whose only spec is their effect? If an opt-out, in which spelling?
2. **Is C.4 a warning in the default and an error under strict?** And does it also flag a `requires` that is always true?
3. **Where does C.3's count appear?**
   - the `yo verify` summary line beside `vacuous`;
   - the JSON report;
   - the pack (`pack/context.md`), so a model writing Yo learns the rule from the first file it reads.
