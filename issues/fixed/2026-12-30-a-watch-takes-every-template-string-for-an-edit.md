# A watch takes every template string of an edited file for an edit

**Severity:** S3

**Status:** FIXED (v0.2.97). Nothing was checked wrongly; the round did too much.

## Reproducer

```yo
{ String } :: import("std/string");
text :: (fn(n : i32) -> String)(`<${n:>4}>`);
answer :: (fn() -> i32)(i32(41));
export(text, answer);
```

A second file imports `text` and `answer`. After `check . --watch` is up, save `lib.yo`
without an edit, with `YO_DEBUG_P3DIFF=1`:

```
[p3diff] lib.yo: fallback=true changed=1
watch: revalidated 0 definition(s), rechecked 2 file(s), 0 failed (23ms)
```

No definition changed, so the round has nothing to do. In `src/utils.yo` 25 definitions
counted as edited, and a round after an edit of one function there checked all 336 files
that import it.

## Cause

The parser makes a block of a template string: `__yo_tpl_<n> := "".formatter(); …`, where
`<n>` counts every expression that the process has parsed. A watch finds the edited
definitions by the hash of each one's printed tree, and `<n>` is in that text, so every
definition with a template string differed after each parse. Before v0.2.97 these
definitions were evaluated again with their readers. Since the check that a printed tree
shows every edit (`_tree_shows_every_edit`, #2942), which compares the number of edited
definitions in the text with the number in the trees, the two numbers differed and the
whole file was dropped with its importers.

## Fix

`printed_code_hash` (`src/utils.yo`) hashes the text without the numbers in minted names
(`without_minted_digits`). A name of that form that the program wrote itself, edited in its
digits alone, still counts: `_tree_shows_every_edit` sees it in the text.

Tests: `tests/internal/check-watch.test.yo`, "a template string that nobody edited is not an
edit"; `tests/cli-cases/check-watch-says-what-check-says` saves such a file unchanged and
wants 0 definitions and 0 files.
