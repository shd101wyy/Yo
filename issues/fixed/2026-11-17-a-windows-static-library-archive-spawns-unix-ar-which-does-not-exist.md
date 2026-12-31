# A Windows static-library archive spawns Unix `ar`, which does not exist there

**Severity:** S3 (Windows-only toolchain: every `build.static_library` artifact and
`yo compile --static-library` fails with a bare "file or directory not found"; the exes and DLLs are
unaffected)

Filed from the v0.2.79 README-projects sweep (markdown_yo's and markdown_it_yo's `install` steps),
2026-11-17. Present on the v0.2.78 seed and on develop `c1363dc91` alike.

## Repro

Any Windows box without a Unix `ar` on PATH (stock Windows, or scoop LLVM, which ships `llvm-ar.exe`):

```text
$ yo compile lib.yo --static-library
...
yo: error: file or directory not found
```

`_run_cc_plan`'s static-lib branch (`src/main.yo`) ends with `Command.new("ar").arg("rcs")…`. Confirmed
causally: with an `ar.exe` (a copy of `llvm-ar.exe`) first on PATH, the same command succeeds.

## Fix shape

Probe `ar`, then `llvm-ar`, then `llvm-lib` (the MSVC librarian), like the C-compiler probe
(`--cc` accepts only cc|gcc|clang|zig|emcc, but the archiver was never given a Windows story). A
cli-cases golden for the probe order rides the fix.

## A second face, and the repair (2026-12-31)

A Windows arm64 machine of GitHub has an `ar`, of GNU binutils for x64, and there the archive was made and could not be
linked (run 52984688395, `scripts/check-yo-libraries.sh`):

```text
lld-link: error: undefined symbol: first_sum
```

That `ar` does not know an arm64 object, so it writes the archive without an index, and it exits with 0. The same on
Linux: `ar rcs` of an arm64 COFF object, and `nm -s` lists no index; of an x64 object it lists one. A linker reads no
member of an archive without an index.

Repaired in `src/cli.yo` (`_archiver`): `zig ar` with `--cc zig`, on every target; for a Windows target the `llvm-ar` that
clang names (`-print-prog-name`), and `ar` when there is none. The CLI case
`a-static-library-takes-the-archiver-of-its-target` has the order. `llvm-lib` is not needed: LLVM's `ar` writes the index
that `lld-link` and `link.exe` read.
