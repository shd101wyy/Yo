# Twenty-two CLI cases end with another exit code on Windows

**Severity:** S3 (no battery compares the CLI cases with their goldens on Windows; the faults found by it have their own issues)

Found by reading what `scripts/cli-diff-test.sh --record` recorded on Windows against Linux' goldens (run 53055774117, d2a2bdcc79). Both chips
and both backends give the same. Nothing compared these before: `backend-llvm.yml` holds LLVM to what C says on the same system.

| Case | On Windows | Cause |
| --- | --- | --- |
| `fix-module-names`, `fix-spec-baseline` | `yo fix` finds no path | repaired: `issues/fixed/2027-01-01-on-windows-two-modes-of-yo-fix-find-no-path.md` |
| `build-links-the-libraries-of-an-imported-module` | `yo: error: file or directory not found` | repaired: `issues/fixed/2027-01-01-a-system-library-needs-pkg-config-in-spite-of-its-fallback.md` |
| `build-shared-library` | `Error: Executable exited with code -1` | repaired: `issues/fixed/2027-01-01-on-windows-a-program-does-not-find-its-shared-library.md` |
| `async-dns-lookup-off-the-loop` | rc 1, nothing printed | the case: its slow resolver includes `<netdb.h>` |
| `a-static-library-for-windows-is-named-a` | rc 1, nothing printed | the case: `--cc zig`, and the runner has no zig |
| `a-static-library-takes-the-archiver-of-its-target` | `file or directory not found` | the case: its `ar` and `clang` are shell scripts |
| `version-dispatch-exit-code` | the message that the version is no longer distributed, rc 1 in place of 3 | the case's stand-in for the other version is a script |
| `a-file-of-std-has-one-name-by-every-path` | E0407 | the case: `ln -s` makes a copy in Git Bash |
| `the-named-c-compiler-is-the-one-that-runs`, `cc-zig-is-given-its-own-triple`, `cc-bundled-runs-the-toolchain`, `shared-build-names-the-c-compiler`, `shared-build-in-another-checkout`, `mimalloc-object-cache`, `build-watch-warns-of-gcc-once-a-round`, `units-fall-back-to-one-c-file`, `chunk-cache-after-a-failed-build`, `the-c-refuses-an-address-for-a-number` | the stand-in for a compiler is a shell script, which Windows does not start; a few are not read closely | the case |
| `sanitize-address-bare-output-name`, `sanitize-address-keeps-the-heap-calls` | the bundled toolchain has no sanitizer on Windows | as documented |
| `a-failed-write-keeps-the-old-file` | `ulimit -f` is not there | the case |

`build-cache` has a report of its own (`issues/fixed/2027-01-01-on-windows-yo-build-builds-an-unchanged-artifact-again.md`).

## To do

Goldens for Windows, or a mark on the cases that cannot run there, and a job that compares them.
