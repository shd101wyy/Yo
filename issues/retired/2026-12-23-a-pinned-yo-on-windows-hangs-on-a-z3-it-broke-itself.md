# On Windows, `yo` hangs in a project that pins v0.2.83 to v0.2.91: the pinned compiler runs a `z3.exe` that Yo broke when it downloaded it

**Severity:** S2 — on Windows 11, `yo build` never returns (65 min in markdown-yo's CI, until the job was cancelled) once the solver cache holds the broken file, and it prints nothing about it.

**Affected:** v0.2.83 to v0.2.91, as the installed version or as a `.yo-version` pin. Windows only. Measured with
v0.2.90 and v0.2.91; the older ones have the same code.

**Status:** retired 2026-12-23. K0 (#2636, v0.2.92) deletes the download and the solver call, so no later version
has the bug. A pin to an affected version still has it, by decision (last section).

## Symptom

`yo build` with v0.2.91 installed and `.yo-version` = `0.2.90`, on `windows-11-arm`
(markdown-yo run 51097996822). The step printed nothing and ran until it was cancelled. Its output was
buffered; a run that was ended by hand shows it:

```
Downloading Yo v0.2.90 (yo-v0.2.90-aarch64-pc-windows-msvc) from GitHub Releases...
Installed Yo v0.2.90 to C:\y\cE/versions/0.2.90
No Z3 solver installed for Yo v0.2.90: 'tar' could not unpack https://github.com/shd101wyy/Yo/releases/download/v0.2.90/yo-v0.2.90-aarch64-pc-windows-msvc-z3.tar.gz
```

The processes that were left:

```
yo.exe build                                    (v0.2.91, the dispatcher)
└ <cache>/versions/0.2.90/bin/yo.exe build
  └ cmd.exe /c <cache>/solvers/z3-5.1.0-aarch64-pc-windows-msvc/bin/z3.exe --version > ….version 2>&1
```

## Root cause

1. `fetch_z3_release` (`src/verifier/z3.yo`, v0.2.83 to v0.2.91) saved the downloaded archive through
   `_z3_write_file_sync`, which opened the file with `fopen(path, "w")`. That is text mode on Windows: each
   byte 0x0A of the archive was written as 0x0D 0x0A. (Read from the code. The same change made to the real
   archive on Linux breaks `tar` in the same way.)
2. `tar` unpacked the altered archive as far as it could and failed. It left a `z3.exe` of the right size
   (19872256 bytes) and the wrong contents in `<cache>/solvers`, over a good one if `install.ps1` had put one
   there. Yo reported the failure as a note and went on.
3. The next compiler that looked for a solver found the file and ran `cmd /c z3.exe --version` (`system`).
   `CreateProcess` refuses the file with error 193. `cmd` then falls back to `ShellExecuteEx`, which on
   Windows 11 opens a modal error dialog and waits for somebody to close it. The stack of the waiting `cmd`:

   ```
   SHELL32!_ExecuteModernErrorDialog
   SHELL32!SHExecuteErrorMessageBox
   Windows_Storage!CShellExecute::_TryErrorMsgBox
   Windows_Storage!ShellExecuteExW
   cmdext!ShellExecuteWorker
   cmd!ExecPgm
   ```

   `SetErrorMode` in the parent does not suppress the dialog. On `windows-latest` (Windows Server) the unpack
   failed in the same way, and the build went on.

`yo build` asks for the solver's version for each artifact's stamp, so a project without contracts hangs too.

## Who meets it

Measured on `windows-11-arm`, markdown-yo run 51136730052:

| Case | Result |
| --- | --- |
| v0.2.91 dispatches to a v0.2.90 that is not cached, good solver in the cache | the download replaces the good solver; hangs |
| a pinned v0.2.90, broken solver in the cache, project without contracts | hangs |
| v0.2.90 alone, no solver, `pragma(Pragma.VerifyOrAssert)`: build 1, build 2 | build 1 downloads and breaks its solver; build 2 hangs |
| v0.2.91 with pin == installed, no solver, a project with a contract: build 1, build 2 | the same |
| v0.2.91 dispatches to a cached v0.2.90, good solver in the cache | passes |

## Workaround

In PowerShell, before `yo`:

```powershell
$env:YO_Z3_PATH = 'none'
```

In a GitHub workflow, `env: YO_Z3_PATH: none`. The variable passed with a broken solver in the cache and with
nothing cached. The compiler then uses no solver and downloads none for a build: contracts keep their run-time
checks and nothing is proved. A file with `pragma(Pragma.Verify)` does not compile without a solver (seen with
v0.2.90 on Linux). `YO_Z3_PATH` set to the path of a working `z3.exe` passed too, and keeps the proofs.

Deleting `<cache>/solvers` is not enough: in a project with something to prove, the next build downloads and
breaks the solver again, and the build after that hangs (measured).

## Decision: the dispatcher does not work around it

A v0.2.92 `yo` that dispatches to a pinned v0.2.83 to v0.2.91 on Windows starts a released binary that still has
both the download and the solver call. The dispatcher could test the cached solver and set `YO_Z3_PATH=none` for
the child, or always set it. It does neither (decided 2026-12-23): the project carries no scaffolding for old
versions, because it has no external users (`AGENTS.md`, "No backward-compatibility scaffolding"); the bug is in
the old binary itself; and the workaround is one line, which the release notes of v0.2.91 and v0.2.92 give,
with the warning not to delete the solvers directory.

The other places where Windows' text mode altered bytes are
`issues/fixed/2026-12-23-windows-text-mode-alters-the-bytes-of-a-file-and-of-a-pipe.md`.
