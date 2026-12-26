# The language server judges an edited document by its old `unsafe(...)` regions

**Severity:** S3 — a missing or an extra diagnostic in the editor and in a `--watch` run; a fresh command judges the file rightly.

- Filed: 2026-12-24 by UA-B (VERDICTS-112), while deleting the pragma registry beside the regions cache. In v0.2.93 (UA-A, which introduced the regions).
- Status: fixed in v0.2.95 (UA-B part 2). Test: `tests/internal/module-invalidation.test.yo` ("unsafe regions: an edited document is judged by its own text").

## Reproducer

Open a file in the editor, then edit it. Both edits keep the file's length:

```yo ignore
// Version 1, accepted.
read_one :: (fn(p : *i32) -> i32)(
  unsafe(p.*)
);
// Version 2: the wrap is blanked out. E1001 is due, and nothing is reported.
read_one :: (fn(p : *i32) -> i32)(
         p.* 
);
// Version 3, in place of version 1: a wrap at the same offset around nothing raw. E1002 is due, and nothing is reported.
read_one :: (fn(p : *i32) -> i32)(
  unsafe(i32(0))
);
```

## Root cause

`src/evaluator/memory-safety.yo` keeps three tables across evaluations, all known by byte offset: a module's regions (`g_unsafe_regions`), the regions that admitted a raw operation (`g_unsafe_regions_used`), and the bodies of trait `impl` members (`g_trait_member_bodies`). The first was read again only when the text's length changed. The other two were never cleared, so a mark left by an earlier version answered for whatever stands at that offset now. `_clear_unsafe_regions_for`, written to forget an edited document, had no caller.

## Fix

The regions are read again when the text they were read from differs. `mm_invalidate_document` and `mm_revalidate_apply` forget the marks of the module they evaluate again, and the first forgets its `impl` member bodies too (the second evaluates no `impl`).
