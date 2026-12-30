# A watch does not see a changed data file

**Severity:** S3

`yo check --watch` starts no round when a file changes that the program reads with `comptime_read_file`. It watches the `.yo` files it checks and nothing else, so an edit of an imported file outside the checked paths starts no round either.

## Reproducer

`yo check data.yo --watch` with this `data.yo`, and `hello` in `words.txt`; then write `other` into `words.txt`:

```yo
TEXT :: comptime_read_file("./words.txt");
comptime_assert(TEXT == "hello");
```

Nothing is printed. `yo check data.yo` gives E1101.

## Root cause

`run_check_watch` (`src/check-watch.yo`) polls the list of files that `collect_check_files` made at the start.

## Fix

Watch what the first pass and each round have read. Branch `v0297/watch-forks` has the pieces: `note_data_file` (`src/input-record.yo`) and `RoundNotes.files_beside` (`src/check-watch.yo`).
