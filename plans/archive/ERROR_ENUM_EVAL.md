# The error-enum eval: how models combine failures with declared enums (CE-E, the declared-enum arm)

> **Archived 2026-12-28 (a finished results record).** The plan is [`COMPOSABLE_EFFECTS`](../backlog/COMPOSABLE_EFFECTS.md) §3.2 and its row CE-E; the
> other arms of CE-E are not run.

**Status:** result, 2026-12-28 (v0.2.97). **0 of 60 combining functions were bad; the threshold was 10. GitHub issue #2861 stays deferred: its rule does not reopen it.**
All 80 samples passed at the first attempt, so the eval shows that the task is no obstacle to these two models, and nothing finer.

## Method

[`scripts/eval/error-enums/README.md`](../../scripts/eval/error-enums/README.md) has the tasks, the rule and the threshold. They were committed before the
first sample and did not change after it. In short: a model gets the language pack, a module with functions that fail in different ways, and a task that
names no error type and does not say "enum". It answers with one file and has no compiler. The file has to pass `yo check`, compile with a hidden test, and
print the expected codes.

- **Subjects:** `claude-opus-5-6` and `claude-sonnet-5-6`, effort `high`, ten samples of each of four tasks. Each is a new Claude Code 2.1.354 session.
- **Compiler and pack:** v0.2.97's CE-2′ (E0642, and E0935 with the enum to declare), before its rebase on `b99d22b843`. The pack is the one of CE-2′:
  it has the composite enum with its `impl` in one line, says that there is no `A | B`, and has one sentence each on widening and narrowing.
- **Order:** sample 1 of each model and task and `extend-2` of both, then the others by number.

## Result

| Model | Task | Samples | Passed first | Repair rounds | `AnyError` | Bad | `map_err` calls | Lines, median |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| opus | extend | 10 | 10 | 0 | 0 | 0 | 0 | 37 |
| opus | order | 10 | 10 | 0 | 0 | 0 | 0 | 66 |
| opus | widen | 10 | 10 | 0 | 0 | 0 | 0 | 36 |
| opus | narrow | 10 | 10 | 0 | 0 | 0 | 0 | 30 |
| sonnet | extend | 10 | 10 | 0 | 0 | 0 | 0 | 35 |
| sonnet | order | 10 | 10 | 0 | 0 | 0 | 0 | 61 |
| sonnet | widen | 10 | 10 | 0 | 0 | 0 | 0 | 36 |
| sonnet | narrow | 10 | 10 | 0 | 0 | 0 | 0 | 30 |

- **Combining (`extend`, `order`, `widen`):** 60 of 60 passed first, 0 bad. If the samples were independent draws, a true rate above 4.9% would give
  0 of 60 in fewer than one run of twenty.
- **What they wrote:** a new enum every time, 80 of 80. All 60 combining answers have a written `From` for the failures that `try` converts. In `widen` all
  20 keep the older composite whole, as the payload of one variant. The 80 files are all different.
- **Discarded or restarted sessions:** none. No session reported an error or a limit, each took one turn, and none used a tool.

## What it does not show

- **No comparison.** There was one arm. It does not say that a union would have done worse, or that the pack or CE-2′ made the difference.
- **CE-2′'s messages were not tested.** No answer failed, so no model saw E0935 or E0642, and the repair round never ran.
- **A ceiling.** Both models are strong and ran at high effort, the files are short, and the pack shows the pattern. It says little about smaller models, long
  functions, or a model without the pack.
- **`AnyError` is the harder way here.** Callers have to tell the failures apart. The result says little about functions whose callers only report a failure.
- **The cost in lines** is counted and not judged: about 35 lines where one function gains two failures, `Display` and `failure_code` included.

## What the sessions were given

Before the first sample, one session of each model was asked to list its instruction files, memory, earlier messages and tools. Both answered "none" to all
four. Both also named the system prompt of Claude Code and a note about the account that it attaches; neither has anything about Yo or the question.

Two plans were dropped before the first sample. Subagents of a working session get a copy of what the user said there, which named the question. A session
with an environment of six variables could not reach the service; the sessions have the machine's environment without keys, other base URLs and the
variables of the parent session.
