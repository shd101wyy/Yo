# An executable is not relinked when a static library it links changes

**Severity:** S1 — `yo build` silently produces and runs a stale binary: after the library's source changed, the library is rebuilt but the executable that links it is skipped as "cached", so the program keeps the old behavior with no diagnostic (found by the 2026-12-02 build-system audit; `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 0, item 1).

## Reproducer

The `tests/cli-cases/build-link-static/fixture` project (a static library `add` and an executable `demo` that links it through `extern("Yo", …)`):

```yo
build :: import("std/build");
lib :: build.static_library(.{ name : "add", root : "./add.yo" });
exe :: build.executable(.{ name : "demo", root : "./demo.yo" });
exe.link(lib);
run_step :: build.step("run", "Build and run demo");
run_step.depend_on(build.run(exe));
```

```sh
cp -r tests/cli-cases/build-link-static/fixture proj && cd proj
yo build run                                          # prints 7
sed -i 's/a + b/(a + b) + i32(100)/' add.yo           # change the LIBRARY's source only
yo build run                                          # prints 7 again: stale
YO_BUILD_NO_CACHE=1 yo build run                      # prints 107: the right answer
```

## Output (yo 0.2.82, 2026-12-02; clang `_FORTIFY_SOURCE` warnings elided)

```text
$ yo build run
Building add → yo-out/x86_64-unknown-linux-gnu/lib/libadd.a
Using system allocator
Building demo → yo-out/x86_64-unknown-linux-gnu/bin/demo
Using system allocator
chunks: 1 unit(s), 0 cached, 1 to compile (jobs=32)
7
$ sed ... add.yo; yo build run
Building add → yo-out/x86_64-unknown-linux-gnu/lib/libadd.a
Using system allocator
Building demo → yo-out/x86_64-unknown-linux-gnu/bin/demo
  (cached: inputs unchanged, skipping compile)
7
$ YO_BUILD_NO_CACHE=1 yo build run
107
```

The library IS rebuilt (`Building add` compiles again), the executable is not.

The same hole was seen a second time while verifying
`issues/fixed/build-option-value-cannot-feed-an-artifact-field.md`: a dependency's library whose `root` came from `-Ddep.op=…` changed between two `yo build run` invocations and the consumer printed the old answer (`9`) until `YO_BUILD_NO_CACHE=1` (`27`).

## Expected

The executable is relinked (recompiled) whenever a library it links changed, and prints `107`.

## Root cause

The consumer's stamp (`stamp_inputs`, `src/build-runner.yo:2228-2239`, folded by `artifact_input_stamp`, `:1635-1770`) is its argv, its import lines and the `.yo` files its own depfile names. A linked static library enters the child's command line only as the path after `--extern` (`_collect_linked_static_libs`, `:823`; added at `:2040-2053`), so the library's contents are never hashed. A consumer that reaches the library through `extern("Yo", …)` imports none of its sources, so the depfile cannot see them either. Shared libraries and `dep.artifact(…)` go through the same lines and should be assumed affected (read, not separately run; the dependency form is the second observation above).

## Fix direction

Add each linked library's recorded stamp (`<lib>.inputs-sha256`, written at `:2271`) to the consumer's `stamp_inputs`: the library is always built first in the DAG, so the value exists when the consumer's stamp is computed. Each future input source (C sources, include paths) must enter the stamp the same way.

## Test (to land with the fix)

Extend the `build-link-static` cli-case with a second command that edits the library's source and builds again; it must print `107`. It fails today (prints `7`).

## Fix (v0.2.84, branch `v0284/buildfix`)

The artifact stamp now hashes the BYTES of everything the artifact links, not
only their paths: every file after `--extern` on the child's command line (a
C source, the archive of each transitively linked static library) and every
linked shared library (`_collect_linked_shared_libs` now also returns the
library file). They are hashed once before the child compile, beside
`yo.toml` / `yo.lock`, and the same entries feed both stamp passes
(`_file_stamp_entries`, `src/build-runner.yo`). Hashing the linked output
rather than the library's recorded stamp also covers an `--extern` C source,
which no depfile names either, and a library whose stamp was never written.
The `dep.artifact(…)` form goes through the same lines.

Regression gate: `tests/cli-cases/build-link-static` builds, edits `add.yo`,
and builds again; the second run must print `107` (it printed `7` and
"cached: inputs unchanged").
