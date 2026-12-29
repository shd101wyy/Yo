# A watch checks the readers of an edited body again

**Severity:** S3

**Status:** open. Nothing is checked wrongly; the round does too much.

## What happens

`yo check --watch` plans the edit of a function's body like the edit of its signature: every
definition that names the function is evaluated again, and so are the definitions that name
those. A file that imports one of the first by a destructuring import has its names bound
again; a file that imports one of the later names is checked as a whole, with every file that
imports it.

Edits of a body that move no row, with the repair of
`issues/fixed/2026-12-30-a-watch-takes-every-template-string-for-an-edit.md`, on a loaded
machine:

| Edited function | Evaluated again | Checked again | Time |
| --- | --- | --- | --- |
| `hex_digit_value` (`src/utils.yo`), `check src --watch` | 7 definitions | 189 files | 803 s |
| `emission_occurrence_reset` (`src/utils.yo`), `check src --watch` | 6 definitions | 2 files | 9 s |
| `hex_digit_value`, nine files of the compiler alone | 5 definitions | 3 files | 6.9 s |
| four functions of markdown-yo, each | not recorded | 53 files | 15 to 21 s |

The first pass over `src` took 1147 s on the same machine. No reader needed a new answer in
any of these rounds.

## Cause

`mm_revalidate_plan` (`src/module-manager.yo`) knows one kind of edge between definitions.
Most readers need the signature alone. A reader needs the body when the check looked into
it: a call at compile time, an instance of a generic function, an `Impl(...)` result, and what
the borrow checker concludes from the body (`src/evaluator/effects/mutation-summary.yo`).
`plans/reference/INCREMENTAL_COMPILATION_ZIG_LESSONS.md` section 6, step 3, has the split of
the two kinds as open.

## Proposal

Do not record which reader looked into a body. Keep one bit for each definition: some
evaluation outside the definition has entered its body. The bit is set where a body is entered
at compile time (`evaluate_comptime_fn_call`) and stays set.

After an edit, evaluate the edited definition as today. Its readers get the new value and are
not evaluated again when all of these hold:

1. the printed signature is the same (its hash beside `src_hash`);
2. the function has no generic or compile-time parameter and no `Impl` in its result;
3. the bit is not set, before and after the evaluation of the edited definition;
4. what `mutation-summary.yo` says of the body is the same before and after;
5. the edited definition has no error.

In every other case the plan stays as it is. That a missing place that sets the bit would leave
an old answer standing is the risk: `scripts/check-watch-rounds.py` compares rounds after
random edits with whole checks, and needs programs with calls at compile time for this.

Before the work: count the definitions of `src` whose bit would be set. If a call at compile
time marks most of the small functions in the hub files, the proposal gains little.

The size, estimated from the code and not tried: the bit, the hash and the comparison are
about 150 to 250 lines in `src/evaluator/context.yo`, `src/evaluator/calls/comptime-fn.yo`,
`src/evaluator/effects/mutation-summary.yo` and `src/module-manager.yo`, with tests in
`tests/internal/check-watch.test.yo`.
