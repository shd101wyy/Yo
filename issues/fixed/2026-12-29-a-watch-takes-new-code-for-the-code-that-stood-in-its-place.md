# A watch takes new code for the code that stood in its place

**Severity:** S2

**Fixed** in v0.2.97 (`rows_of_next_parse`, `src/utils.yo`).

`yo check --watch` could accept an edited program that `yo check` refuses. The error appeared when the watch was started again.

## Reproducer

Under `yo check use.yo --watch`, replace the first text by the second:

```yo
use :: (fn(n : i32) -> i32)({
  a := n;
  b := n;
  mut(x) := a;
  x = (x + b);
  x
});
export(use);
```

```yo
use :: (fn(n : i32) -> i32)({
  if(n > i32(0), {
    if(n > i32(1), {
      x := n;
      x = (x + i32(1));
      return(x);
    });
  });
  n
});
export(use);
```

The round reports no error. `yo check` gives E0917: `x` is declared without `mut`. The `x` of both texts is at line 4, column 7.

## Root cause

`g_mut_binder_sites` (`src/expr.yo`) says by source position and name which bindings are `mut`. Nothing removes an entry when the module is evaluated again, so it answers for whatever stands at that position now.

This is a kind, not one table: of the 209 variables of class `state` with a text key, a scan of the source found 158 that no purge, reset or drop function writes, and many of the keys are positions or type ids made from one. How many can give a wrong answer is not known. Such a table can hold as many entries as before and the wrong ones, so counting them shows nothing.

## Fix

In a watch every parse of a file has rows of its own: the row in the text plus 262144 times the number of parses of that file before. So a fact of an old text is never at a position of the new one, in any table, those added later included. Ids are made from positions too, and get the number of the parse.

- A row is shown through `row_in_text` or `line_of_row`; `scripts/check-shown-rows.py` finds one that is not. `YO_DEBUG_PARSES_BEFORE=<n>` makes `yo check` start at parse `n`, and what it prints has to stay the same.
- Rows are `u32`, so a file has 16384 parses, about 5000 edits. Before that the watch starts anew. It refuses a file of 262144 lines.
- What was known of the old texts stays in memory, as before: about 0.8 MB for an edit of a body in a program of 59 files. A watch starts anew when its memory has more than doubled.
- Only `yo check --watch` asks for it. Names in the C are made from positions, so a compile asserts that no row is moved.

Two other ways were built and dropped. An owner for every entry, so that a dropped module takes its entries with it (branch `v0297/rebuild-gate`), has to be right for every table. A process of its own for each round (branch `v0297/watch-forks`) is right for all of them, but evaluates every importer of the edited file: 8 s where a round of this watch takes 0.2 s.

Test: `tests/cli-cases/check-watch-says-what-check-says`, where every round is compared with a new `yo check`; and `scripts/check-watch-rounds.py`, random edits against whole checks.

The language server has the same fault: [its issue](../2026-12-29-the-language-server-takes-new-code-for-the-code-that-stood-in-its-place.md).
