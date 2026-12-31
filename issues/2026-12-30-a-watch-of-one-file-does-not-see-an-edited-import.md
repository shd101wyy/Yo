# A watch of one file does not see an edit of a file that it imports

**Severity:** S3

`yo check app.yo --watch`, where `app.yo` imports `./lib.yo`, says `watch: watching 1 file(s)`.
An edit of `lib.yo` starts no round, so an error that the edit makes in `lib.yo` or in `app.yo`
is not reported. `yo check . --watch` in the same directory watches both files and reports it.

## Cause

`run_check_watch` (`src/check-watch.yo`) looks for changes in the files that were named or found
below a named directory. What those files import is not in the list.

## Fix

After the first pass and after each round, add the files of the module cache that are neither
of std nor in the list. A data file that a compile-time call reads is missing from the list in
the same way (`issues/2026-12-29-a-watch-does-not-see-a-changed-data-file.md`); one list of
what a round read serves both.
