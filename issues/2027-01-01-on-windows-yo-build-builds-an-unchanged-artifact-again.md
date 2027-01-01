# On Windows `yo build` builds an unchanged artifact again

**Severity:** S3 (time only: the result is right, and the C compiler's units come from the cache)

## Reproducer

The CLI case `build-cache` on Windows x64 (run 53055774117, d2a2bdcc79, through C and through LLVM): two `yo build` after each other in
a fresh directory. On Linux and macOS the second one prints `(cached: inputs unchanged, skipping compile)` for each artifact. On
Windows:

```text
$ yo build
Building cachedemo → yo-out/x86_64-pc-windows-gnullvm/bin/cachedemo.exe
chunks: 1 unit(s), 0 cached, 1 to compile (jobs=4)
Building cachedemo → yo-out/x86_64-pc-windows-gnullvm/lib/libcachedemo-lib.a
rc=0
$ yo build
Building cachedemo → yo-out/x86_64-pc-windows-gnullvm/bin/cachedemo.exe
chunks: 1 unit(s), 1 cached, 0 to compile (jobs=4)
Building cachedemo → yo-out/x86_64-pc-windows-gnullvm/lib/libcachedemo-lib.a
rc=0
```

`build-cache-invalidates-on-manifest-edit` keeps nothing there either.

## What is known

`compile_artifact` (`src/build-runner.yo`) skips a compile when the cache is on, the input stamp is not empty, the output is there
and the stamp equals the recorded one. Which of these fails on Windows is not known. An executable and a static library are both
built again, so it is no matter of one kind of output.

## To do

Print the stamp and its parts of both builds on a Windows runner.
