# A round of the watch warns twice of the same gcc, and a gcc made the compiler refuse the image of std

**Severity:** S3 — a warning is printed twice, and a compile with gcc took as long as before the image. No wrong output. No release had either fault.

**Found:** 2026-12-30, by reading the code after the warning of a faulty gcc (`src/gcc-fault.yo`) and the copies of `yo build --watch` (`src/build-copies.yo`) had met in one batch. **Status:** fixed (v0.2.98).

## Reproducer

`tests/cli-cases/build-watch-warns-of-gcc-once-a-round`: `yo build --watch --cc gcc` with a `gcc` that says it is 14.3.0, and one edit. The second round printed

```
warning: gcc 14.3.0 has a known fault that can make wrong code of a correct program (https://github.com/shd101wyy/Yo/issues/2977)
```

twice.

## Root cause

`warn_of_gcc_fault` says once per command which gcc it looked at: it sets `YO_CC_CHECKED` in the environment, and the compiles that a build starts inherit it. A round of the watch makes the copies that run its compiles before its first step starts, so a copy has the environment from before. Now a copy sets the variable itself (`leave_gcc_fault_to_parent`), as it forgets the warnings that the round prints.

An image's key held every `YO_*` variable of the environment but those on a list, so this one belonged to it: `yo compile --cc gcc` sets it before it takes the image, and with gcc no compile used the image. The same refused the image to `yo test` after its first part (`YO_TEST_PART`), to every CLI case (`scripts/cli-diff-test.sh` exports `YO_SELF_BIN`), to a user with `YO_LANG`, and to anybody with a `YO_*` variable of his own. Now the key holds the variables that evaluation reads (`_READ_BY_EVALUATION`, `src/std-image.yo`), and no other.

## Test

The CLI case above; `scripts/check-std-image.sh`, `harness` and `own-variables`; and `scripts/check-module-variables.py`, which fails when src/ names a `YO_*` variable that is neither on that list nor on the one of those outside evaluation.
