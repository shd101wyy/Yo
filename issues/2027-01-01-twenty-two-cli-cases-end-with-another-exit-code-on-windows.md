# Twenty-two CLI cases end with another exit code on Windows

**Severity:** S2 (`yo fix <relative path>` does not work on Windows, and a program with a shared library of Yo does not start; the other rows are less or are not looked at)

Found by reading what `scripts/cli-diff-test.sh --record` recorded on Windows against Linux' goldens (run 53055774117, d2a2bdcc79). Both chips
and both backends give the same. Nothing compared these before: `backend-llvm.yml` holds LLVM to what C says on the same system.

| Case | On Windows | Looks like |
| --- | --- | --- |
| `fix-spec-baseline` | `yo fix ./new --spec-baseline`: `./new is in no package: a spec-baseline.tsv stands beside a yo.toml, and there is none above it`; the file is there | a fault of `yo` |
| `fix-module-names` | `yo fix . --module-names`: `yo: error: file or directory not found`; and `yo check src/main_app.yo` prints none of its four warnings about names that are not kebab-case | a fault of `yo`, perhaps the same one: the package of a relative path |
| `build-shared-library` | `yo build run`: `Error: Executable exited with code -1` | a fault of `yo`: the program does not find the DLL, or the DLL is wrong |
| `build-links-the-libraries-of-an-imported-module` | `yo build run` ends with 1 and the harness' filter keeps no message | not known |
| `async-dns-lookup-off-the-loop` | rc 1, nothing printed | not known |
| `a-static-library-for-windows-is-named-a`, `a-static-library-takes-the-archiver-of-its-target` | rc 1 | not known; the second has scripts in place of tools |
| `version-dispatch-exit-code` | the message that the version is no longer distributed, rc 1 in place of 3 | the case's stand-in for the other version is a script |
| `a-file-of-std-has-one-name-by-every-path` | E0407 | the case: `ln -s` makes a copy in Git Bash |
| `the-named-c-compiler-is-the-one-that-runs`, `cc-zig-is-given-its-own-triple`, `cc-bundled-runs-the-toolchain`, `shared-build-names-the-c-compiler`, `shared-build-in-another-checkout`, `mimalloc-object-cache`, `build-watch-warns-of-gcc-once-a-round`, `units-fall-back-to-one-c-file`, `chunk-cache-after-a-failed-build`, `the-c-refuses-an-address-for-a-number` | the stand-in for a compiler is a shell script, which Windows does not start; a few are not read closely | the case |
| `sanitize-address-bare-output-name`, `sanitize-address-keeps-the-heap-calls` | the bundled toolchain has no sanitizer on Windows | as documented |
| `a-failed-write-keeps-the-old-file` | `ulimit -f` is not there | the case |

`build-cache` has a report of its own (`issues/2027-01-01-on-windows-yo-build-builds-an-unchanged-artifact-again.md`).

## To do

A reproducer and an issue for each of the first five rows, then goldens for Windows or a mark on the cases that cannot run there.
