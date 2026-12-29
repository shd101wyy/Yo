# The error-enum eval (COMPOSABLE_EFFECTS CE-E, the declared-enum arm)

How often does a model that has only the language pack write a function that combines failures correctly with today's declared
error enums? The ruling behind it: [`COMPOSABLE_EFFECTS.md`](../../../plans/backlog/COMPOSABLE_EFFECTS.md) §3.2. This file is
fixed before the first sample.

**Tasks** (`tasks/<task>/`: the task, the module it imports, the hidden test and its output). No task names an error type or says
"enum"; the type is the author's decision, and callers want to tell the failures apart.

| Task | The function | Failures | Combining |
| --- | --- | --- | --- |
| `extend` | `open_service`, which exists with one failure and gains two | 3 types, 5 cases | yes |
| `order` | `place_order`, from nothing | 4 types, one of them std's and not named in the task, and one failure of its own; 7 cases | yes |
| `widen` | `show_profile`, over a function whose error already combines two | 3 types, one of them a composite; 8 cases | yes |
| `narrow` | `page_or_default`, which handles one failure; its type must say so | 1 composite, 3 cases left | no |

**Subjects.** The models `opus` (`claude-opus-5-6`) and `sonnet` (`claude-sonnet-5-6`), ten samples of each task: 80 samples, 60 of them combining. A
sample is a fresh `claude -p` session (Claude Code 2.1.354, effort `high`) in an empty directory outside the repository, with no settings, no project instructions, no
memory, no earlier message and no tool. Its prompt is `intro.md`, the whole pack, `sources.yo` and the task; it answers with the text of its file. It has no
compiler. When the answer does not pass, one more fresh session gets the same prompt, the answer, and the output of the step that failed: one repair
round. `session.py` starts the sessions, at most three at a time, and `session.py smoke` asks a session of each model what it was given.
A session has the environment of the process that starts it, without every `ANTHROPIC_*` and `*_BASE_URL` variable and without `CLAUDECODE` and every
`CLAUDE_*` variable but `CLAUDE_CONFIG_DIR`: so no key and no other service, but the machine's own login and network settings.
(Subagents of a working session were the first plan. Each is given a copy of what the user said to that session, and here that named the question.)

**Passing.** `yo check` accepts the answer, the hidden test compiles with it, and the test prints the expected lines. For `narrow` the type has
to be narrowed too: a `match` on `.Err(.NotFound(_))` of the result is refused, and the error type is not made of a `PageError`.

**The error type** is `AnyError` when `yo check` accepts the result as a `Result(_, AnyError)`.

**The threshold** (fixed by the ruling). A combining function is *bad* when, after at most one repair round, it does not pass, or its error type is
`AnyError`, or its error type is no enum or struct at all (`String`, a number). **More than 15% bad among the 60, so 10 or more, reopens the question of
GitHub issue #2861.** The two models count together. `narrow` and the numbers of each model are reported beside it and do not decide.

**A limit of the method.** Callers have to tell the failures apart, so `AnyError` is the harder way in these tasks. The result says little about functions whose
callers only report a failure.

**Also reported:** the pass rate of the first attempt, repair rounds, lines of the answer (not blank, not only a comment), `map_err` calls, and the class of
each failure: the code of the first error, or `output`, or `not narrowed`.

**What is not a sample.** An agent that ends without an answer is started again once; the second time counts as not passed. An agent that used
another tool or read another file is discarded and started again, and the number of those is reported.

```bash
export YO=<compiler> YO_STD=<its std> OUT=<directory outside the repository>
python3 -I scripts/eval/error-enums/run.py selftest            # the references are graded as they must be
python3 -I scripts/eval/error-enums/run.py prompts             # writes OUT/<model>-<task>-<n>/prompt-0.md
python3 -I scripts/eval/error-enums/run.py collect <sample> <transcript>   # takes the answer from the agent's transcript and grades it; after a failure prompt-1.md is there
python3 -I scripts/eval/error-enums/run.py summary
```
