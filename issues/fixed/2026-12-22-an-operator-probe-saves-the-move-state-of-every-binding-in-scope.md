# An operator probe saves the move state of every binding in scope

**Severity:** S3 (compile time only; no program is accepted, rejected or compiled differently)

Fixed in v0.2.92.

## What happened

Dispatching an overloaded operator evaluates an operand once to learn its type, and the real call evaluates it
again. An overload trial does the same with a whole call. A move in the operand must not count twice, so the
evaluator saved the move state of every binding of every frame before each probe and wrote all of them back after it
(`save_move_states` / `restore_move_states`, `src/evaluator/utils.yo`).

The cost of a probe was therefore the number of bindings in scope: about 1,000 for a module that imports a little of
std, and one more for each local of a long body. A flat profile of `yo check` over markdown-yo spent 28.8% in the
save, 15.6% in the restore and most of 23.2% in the frame read the two loop on.

Nearly every probe moves nothing.

## Fix

`MoveLog` (`src/env.yo`). While a log is open, `Variable.set_consumed_at_token`, the one writer of a binding's move
state, records the state it overwrites. Undoing a log writes back what was recorded since it was opened, newest
first, so a probe costs the number of frames plus the number of moves it made.

A log covers only the bindings that were in scope when it was opened, as the saved list did: a binding made during a
trial (a specialization's, which outlives it) keeps its moves, and an enclosing log still answers for them.

`save_move_states` stays where an evaluator needs the states themselves and not an undo.

## Evidence that the two agree

An audit build kept the old walk beside the log and compared every binding after every undo.
It found no difference over `check ./src` (240,000 probes, 334 million bindings compared), `check ./std`, and 641 files
under `tests/`, 295 of the 385 language test files among them.
