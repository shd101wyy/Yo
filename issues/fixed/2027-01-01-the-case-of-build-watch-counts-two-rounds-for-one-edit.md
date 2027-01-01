# The CLI case of `yo build --watch` counts two rounds for one edit

**Severity:** S3

`tests/cli-cases/build-watch-rebuilds-after-an-edit` fails in some runs on a busy machine: "rounds.sh: line 18: yo-out/*/bin/three: No such file or directory". The log shows the second round twice and the third one still at work.

## Root cause

`rounds.sh` counted rounds. It touched the edited file again after ten seconds without a round, and it wrote the file with `>`, which empties it first. Both give the watch a second change, so a round of the second edit was taken for the third one.

## Fix

`rounds.sh` waits for the program of a round by its name, and an edit replaces the file in one step.
