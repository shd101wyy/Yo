# A watch takes new code for the code that stood in its place

**Severity:** S2

**Fixed** in v0.2.97: every round of `yo check --watch` is a process of its own (`_run_check_watch`, `src/cli.yo`).

`yo check --watch` accepted an edited program that `yo check` refuses, in two ways.

## Reproducer

`tests/cli-cases/check-watch-says-what-check-says`.

1. `mut(x) := n;` changed in place to `x := n;`, with `x = i32(2);` below. New in v0.2.96; v0.2.95 checked the file again and gave E0917.

   ```
   watch: revalidated 0 definition(s), rechecked 0 file(s), 0 failed (0ms)
   ```

2. `x := n;` written two blocks deeper, at the position where `mut(x) := a;` had put its `x`:

   ```
   watch: revalidated 2 definition(s), rechecked 0 file(s), 0 failed (122ms)
   ```

`yo check` gives E0917 for both.

## Root cause

`mut` is not in the tree: `desugar_if_calls` takes it off and notes the binding's position in `g_mut_binder_sites` (`src/expr.yo`).

1. A round compared the definitions of the old and the new text and found no difference, so it evaluated nothing.
2. Nothing removes an entry of that set when the module is evaluated again, so it answered for whatever stood at that position now.

This is a kind, not one table: of the 209 variables of class `state` with a text key, a scan of the source found 158 that no purge, reset or drop function writes, and many of the keys are positions or type ids made from one. How many can give a wrong answer is not known. Such a table can hold as many entries as before and the wrong ones, so counting them shows nothing.

## Fix

The process of the watch evaluates std and never the project. It makes a copy of itself with fork(2) for each round (`src/fork.yo`); the copy checks what the change can reach, and ends. On Windows a round is a new `yo check`. A round is started by a change of a file's time or size, not by a comparison of what it means.

The other way, an owner for every entry, so that a dropped module takes its entries with it, was tried for rounds of `yo build --watch` in one process (branch `v0297/rebuild-gate`, not merged). It made the C of 43 compared steps equal to clean builds, and then failed on a closure whose captures were edited and on the second program above. It has to be right for every table, and for every one added later; a process that has never seen the old text has nothing to forget.

The language server has the second fault: [its issue](../2026-12-29-the-language-server-takes-new-code-for-the-code-that-stood-in-its-place.md).
