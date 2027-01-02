# On Windows arm64 a `yo check --watch` that starts anew ends with an access violation

**Severity:** S3 (after 16,384 parses of one file in one watch, on Windows arm64 alone; the user starts the watch again)

## Reproducer

The CLI case `check-watch-says-what-check-says` on Windows arm64 (run 53016292665, compilers built through C and through LLVM,
three runs of three):

```text
rounds.sh: line 107: 10120 Segmentation fault         "$YO_SELF_BIN" check . --watch --poll-ms 50 > log.txt 2>&1
```

Windows x64 does not say it in the same run.

## What is known

Line 107 waits for the watch that `YO_DEBUG_PARSES_BEFORE=16378` brings to its last parse. The watch then replaces itself with a
new one (`_restart` in `src/cli.yo`, `execve` of the C library). On Windows that starts a second process and ends the first, and
the first is the one that ended with the violation. Whether the second one watches on is not known: the case prints no line that
tells. Not a fault of a backend: both compilers do it.

The crash does not come every time. In run 53237296198 it came with `YO_BACKEND=c`, and in run 53260687607 (both 2027-01-02) with
LLVM and not with C, on one commit each. `scripts/cli-backends-agree.sh` therefore names this one case on Windows arm64 and goes
on, when the crash is all that differs. Take that out with the repair.

The test runner restarts itself in the same way (`YO_TEST_MAX_RSS_MB`). `test-in-process-rss-valve` ended with 139 on Windows arm64
after "exec-restarting the runner at file 1 of 2", once, and with 0 the next time in the same job (run 53223112099, 2027-01-02, with
`YO_BACKEND=c`). Whether it is the same fault is not shown.

## To do

Run the case on an arm64 runner with the watch's log printed and a dump of the fault. A process that waits for its child would also
repair what x64 has: the shell sees the watch end while the new one goes on.
