# On Windows, `comptime_read_file`, a read of a piped stdin and a libc write to an `open_sync` descriptor alter the bytes: they go through the CRT's text mode

**Severity:** S1 — silently wrong data on Windows: `comptime_read_file` embeds a file without the CR of its CR LFs and stops at the first 0x1A byte, and `stdin().read` does the same to piped input.

## Root cause

The Windows C runtime opens a descriptor in text mode unless told otherwise, and descriptors 0, 1 and 2 start in
it. In text mode `_read` drops the CR of each CR LF and takes 0x1A (Ctrl-Z) for the end of the file, and
`_write` turns each LF into CR LF. Four places used such a descriptor for bytes (found by
reading the code):

| Place | What it altered |
| --- | --- |
| `read_file_sync` (`src/manifest.yo`), `open(path, O_RDONLY)` | `comptime_read_file`, `yo.toml`, `yo.lock` and each imported module |
| `__yo_win_try_pipe_read` (`src/codegen/async/runtime-io-windows.yo`), `_read` | reads of a pipe through descriptor 0: `stdin()` with piped input |
| `__yo_sync_write` and `__yo_async_write_op`, `_write` on a pipe | `write_sync` to a piped descriptor 1 or 2, and `write` on a loop without a completion port |
| `__yo_file_open`, `_wopen` | a libc `read` or `write` on a descriptor from `open_sync` (the runtime's own transfers call `ReadFile` and `WriteFile`) |

Found while looking for the same mistake as in
`issues/retired/2026-12-23-a-pinned-yo-on-windows-hangs-on-a-z3-it-broke-itself.md`.

## Reproducer

`tests/fixtures/comptime_bytes.bin` holds `a CR LF b 0x1A c LF`, 7 bytes. On Windows
`comptime_read_file("./fixtures/comptime_bytes.bin")` yielded 3 (`a LF b`) with v0.2.91, and so did a program
that read the same 7 bytes from a piped stdin, on `windows-11-arm` and on `windows-latest`.

## Fix

`read_file_sync` opens with `_O_BINARY` on Windows, `__yo_file_open` adds it, and the pipe transfers call
`ReadFile` and `WriteFile`.

The text mode had hidden two things, fixed with it: a comment in a CR LF `yo.toml`
(`issues/fixed/2026-11-17-a-crlf-yo-lock-breaks-yo-install-on-windows-and-retries-self-poison.md`) and the CRs of an
imported module (`issues/fixed/2026-12-23-a-crlf-source-file-means-two-things-in-one-windows-release.md`).

Tests: "comptime_read_file keeps CR LF and 0x1A" (`tests/comptime.test.yo`), "a pipe carries bytes, whatever the
mode of its descriptors" (`tests/sys/pipe.test.yo`), "a descriptor of open_sync writes bytes through libc too"
(`tests/sys/file.test.yo`). They can fail only on Windows, whose legs run all three files.

## Left as it is

- `print`, `println` and `std/log` write through libc's `stdout` and `stderr`, which are text streams: a line
  ends in CR LF on Windows when it goes to a file or a pipe. `stdout().write_all` writes the bytes as given.
- `_z3_write_file_sync` and `_z3_read_file_sync` (`src/verifier/z3.yo`) use text mode for text only since K0: SMT
  scripts, solver output and JSON.
