# The CLI harness reads a split `#line` directive as a module's internal name

**Severity:** S3

`scripts/cli-diff-test.sh` fails a case whose output holds a module's internal name (`std:/…`), and leaves out the lines that
start with `#line `. A case writes stdout and stderr into one stream. When the C goes to stdout and stderr lines are written
while a `#line` directive is half flushed, the directive is split, and its tail no longer starts with `#line `.

## Reproducer

The case `compile-lowers-a-program-that-drops-a-counted-cell` (`compile main.yo --emit-c --skip-c-compiler`, with `YO_YIR=all`,
whose counts go to stderr) on macOS arm64. Its `stdout=ignore` does not apply to the check, which reads the raw stream:

```
── GOLDEN-DIFF  compile-lowers-a-program-that-drops-a-counted-cell  (a module's internal name in the output)
      e 42 "std:/libc/stdlib.yo"
```

In the raw stream the line stands between the `[yir]` lines and the rest of the C:

```
[yir] skipped: literal: 8
e 42 "std:/libc/stdlib.yo"
static inline void __yo_ffi_chk_4_free(void* a0) { (free)(a0); }
```

The case passes on Linux with the same compiler, and `yo compile` with stdout and stderr in two files writes no such line.

## Root cause

Where the split falls depends on the size of the C and on the output buffer, so any change of the emitted C can make the case
red or green. The harness looks for the name in the merged stream.
