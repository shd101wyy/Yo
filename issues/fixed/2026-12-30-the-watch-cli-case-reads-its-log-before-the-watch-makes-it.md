# The watch CLI case reads its log before the watch has made it

**Severity:** S3 (a test that fails now and then; no fault of the compiler)

`tests/cli-cases/check-watch-says-what-check-says` failed once on a machine with a load of 60:

```
8a9
> grep: log.txt: No such file or directory
```

## Cause

`start` in `fixture/rounds.sh` runs `yo check . --watch > log.txt 2>&1 &` and greps `log.txt` at once. The redirection
is done by the background process, so on a busy machine the first `grep` comes before the file is there, and its message
is part of the recorded output.

## Fix

`start` makes the empty `log.txt` itself before it starts the watch.
