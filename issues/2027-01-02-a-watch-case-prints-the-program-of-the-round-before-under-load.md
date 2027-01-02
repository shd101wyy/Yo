# `build-watch-recovers-from-a-body-error` prints the program of the round before, under load

**Severity:** S3: a CLI case that is red once in a while; no fault of the watch is shown.

- Filed: 2027-01-02. Seen once on Linux, at a load of about 30, with LLVM as the default backend; six runs after it passed, three through each backend.
- Status: open. The cause is read from the script and was not reproduced.

## What was seen

```
-through a bound: twice 6
+through a bound: end 4
```

`end 4` is the program of the step `repaired` before it.

## Likely cause

`round` in the case's `rounds.sh` touches the edited file again when its round has not ended after 10 seconds, for an edit that came before the watch looked at the files. When the edit was seen and the round is only slow, that touch starts one more round. The next step then counts this extra round as its own and runs the program before its own round has ended.

## What would settle it

Touch again only in the step after the first build, where an edit can come too early, or let a step that has touched wait for the extra round.
