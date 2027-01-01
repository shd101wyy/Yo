# The unused-import warning names std files in a user's compile

**Severity:** S2

`yo compile` of a program in a directory that holds the std it uses (a checkout
of Yo) printed `unused import` for files of std, such as
`std/sys/timer.yo`, and printed nothing when std came from its image.
`scripts/check-std-image.sh` compares the two and failed three cases. A path
dependency inside the package was told the same way.

## Cause

`warn_unused_imports` (`src/cli.yo`) covered every reached module under the
directory of the target's manifest, and `emit_scoped_warning` passes the
std filter that other warnings go through.

## Repair

A reached module is covered when it is not of std and its nearest manifest is
the target's. The targets are always covered, so `yo check ./std` still reports
std's. Test: `tests/cli-cases/check-unused-import-only-the-packages-own`.
