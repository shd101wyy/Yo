# `depend_on` of a run step or an artifact is ignored

**Severity:** S1 — `yo build` leaves out a step that the build file asks for, says nothing and exits 0.

**Status:** fixed (v0.2.99). Found while the case of
[`mod.link`](2026-12-02-build-module-link-and-dep-module-propagate-nothing.md) was written.

## Reproducer

```yo
build :: import("std/build");

one :: build.executable(.{ name : "one", root : "./src/one.yo" });
two :: build.executable(.{ name : "two", root : "./src/two.yo" });
run_one :: build.run(one);
run_two :: build.run(two);
run_two.depend_on(run_one);
all :: build.step("all", "Run both");
all.depend_on(run_two);
```

`yo build all` built and ran `two` only. The same held for an artifact, a test suite and a
documentation step on the left of `.depend_on(...)`. The manual says "`other` is built
before `step`" of every step.

## Root cause

`BuildRegistry.add_step_dependency` looked for the name in `steps`, which holds what
`build.step(...)` registered and nothing else. A name it did not find was dropped. The name of a
run step could not be found at all: `build.run(exe)` returns a handle with the name of the
artifact, the registry holds it as `run:<artifact>`, and the builtin was not told the kind of
the step that waits.

## Fix

- `std/build.yo` passes the kind of the waiting step too, and `_step_registry_name` gives both
  names the form that the registry uses.
- The registry has `orders`: what `depend_on` said of a node that is no `build.step`. `_walk_dag`
  adds them to the edges of every kind of node, so the order, the cycle check, the check for a
  missing name, `--dry-run` and the summary see them.
- A library of a dependency (`dep.artifact("x")`) that waits for a step of that dependency is an
  error: a project takes the artifact over and runs none of the steps.
- The neighbours that did nothing in the same way, `link` and `add_c_flags` on a step that is no
  artifact, are errors that say where the call belongs.

Tests: `tests/cli-cases/build-depend-on-any-step`, `build-link-on-a-step-is-an-error`,
`build-dep-artifact-that-waits-for-a-step-is-an-error`.
