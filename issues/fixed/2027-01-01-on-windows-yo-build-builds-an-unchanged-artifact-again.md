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

## Root cause

After a compile the C headers it read are added to the list of its inputs (`.deps`), each with its hash, from the rule that `cc -M`
writes (`rule_files` in `src/shared-cache.yo`). On Windows a continued line of that rule ends with `\`, CR and LF. The reader knew `\`
and LF, so each such line gave a file named `\`. It has no hash, and an input without a hash means "not known, compile again": no
stamp was ever written (run 53089953106 shows 282 such lines for one program). A build that is shared between checkouts was never
kept, for the same reason.

## Fix

The rule's CR LF is read as LF. Test: `tests/internal/shared-cache.test.yo`.
