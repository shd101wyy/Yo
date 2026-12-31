# `yo build` does not see an edited C header

**Severity:** S1 — after an edit to a C header that a `c_include` names, `yo build` says `cached: inputs unchanged` and
leaves the old program. An edit to any Yo file of the program, or `YO_BUILD_NO_CACHE=1`, builds it again.

Found 2026-12-27 on Linux x86_64 with the compiler of develop cb9e4146fb.

## Reproducer

`src/main.yo` has `c_include("\"my.h\"", answer : (fn() -> int))` and prints `answer()`; `src/my.h` returns 1;
`build.yo` adds `-I./src`.

```text
$ yo build && yo-out/*/bin/hdr
1
$ sed -i 's/return 1/return 2/' src/my.h && yo build && yo-out/*/bin/hdr
  (cached: inputs unchanged, skipping compile)
1
```

## Root cause

The artifact's stamp (`artifact_input_stamp`, `src/build-runner.yo`) covers the files that the child's `--emit-deps` list
names, and that list holds what the evaluator read. The headers are read by the C compiler, after the list is written.
The objects of a chunked build had the same hole, fixed in
`issues/fixed/2026-12-27-a-chunked-rebuild-links-objects-with-an-old-layout.md`.

## Fix

After the C compiler ran, `_record_c_inputs` (`src/cli.yo`) asks it for the headers (`cc -M`) and adds each one that is
not the system's or the toolchain's to the list, with the hash of its content. So the stamp covers them. A build that
checkouts share (`plans/backlog/COMPILE_TIME.md` §5.5) names every header, the system's too.

Test: `tests/cli-cases/build-sees-an-edited-c-header`.
