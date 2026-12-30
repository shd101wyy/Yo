# The proved-arm eval (PROVED_BY_DEFAULT PD6, the pilot)

Can a model that has the language pack and the manual write code whose every check the prover of `yo check --report` proves, and what does it cost against code that only
has to work? The question is [`the pilot`](../../../issues/fixed/2026-12-29-may-a-pilot-measure-whether-a-model-can-satisfy-the-prover.md), and the results are [`PROVED_ARM_PILOT`](../../../plans/archive/PROVED_ARM_PILOT.md).
This file, the first twelve tasks and the grader were fixed before the first measured sample.

**Tasks.** Twelve, one function each; `tasks/<task>/` has the text, the given signature with its clauses (`start.txt`), the hidden test with its output, and a
reference that passes both arms. `run.py selftest` checks that, and that some changed references fail as they must.

| Kind | Tasks |
| --- | --- |
| arithmetic | `midpoint`, `to-clock`, `weekday` (the `requires` of a given function) |
| index | `at-or`, `rotated` |
| option | `days-in-month`, `divide`, `withdraw` (`Option`, `Result`, a field written through `&mut`) |
| loop | `longest-run`, `window-sum`, `parse-port`, `search` (three of the four references need an `invariant`) |

**The second set** was added while the first ran, because its first answers all passed: `common`, `count-words`, `fit-budget`, `max-gain`, `parse-time`, `ring-pop`. They are
longer (two lists walked together, a queue in a list, a text with a fixed form). They were fixed before their own first sample, and are run with
`TASKS="common count-words fit-budget max-gain parse-time ring-pop"` and counted apart.

**Arms.** Both get the same text up to the last page: `intro.md`, the pack and `FORMAL_VERIFICATION.md` of the release, the task. The last page is `arm-<arm>.md`.

- *lenient*: the file compiles, and the hidden test prints what it should.
- *proved*: the same, and `yo check --report` says `proved` or `nothing to prove` for every check, but for the function's own `requires`, which always runs.

- *hinted*: judged as *proved*; its last page also says what the prover knows. It was added after the first run, whose sessions spent most of their thought on that.

In all the given signature must stay as it is, and `unsafe`, `assumed()`, `extern`, `c_include` and `asm` are not allowed.

**A sample** is one `opencode` session without tools. It answers with the file. When that does not pass its arm, the same session gets what the tools say (the
compiler's errors, or the test that failed with the first wrong line; in *proved* also each line that is not proved, with its source line) and answers again, at most three times.
Every answer of both arms is graded for both, so the lenient arm also says how often a proof comes without being asked for.

**The sandbox** (`sandbox.py`). A session sees its own empty directory, the program and the API key, and reaches only the service's host. What a model wrote is compiled and
run without a network, with limits on time and memory.

```bash
export TOOLCHAIN=<directory of a release> OUT=<directory outside the repository> KEY=<file with the API key>
python3 -I scripts/eval/proved/run.py selftest
MODEL=deepseek-v4.1-flash SAMPLES=5 PARALLEL=4 BUDGET=40 python3 -I scripts/eval/proved/run.py run      # goes on where it stopped
python3 -I scripts/eval/proved/run.py summary
```

`costs.tsv` in `OUT` has the tokens and the price of each turn, from the program's own numbers and the service's price list; a run stops at `BUDGET` US dollars.

**Two faults of the harness, left as they were measured.** The pages of both judged arms name a narrowing cast among the checks that are proved; there is no such check. And a compile error goes back to
the model with the report's empty JSON line before it.
