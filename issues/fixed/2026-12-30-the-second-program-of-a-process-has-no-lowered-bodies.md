# The second program of a process has no lowered bodies

**Severity:** S2 (with `YO_EMIT_VIA=yir`, and with any compiler that has no tree
emitter, a correct program does not compile; the default printer falls back)

**Found:** 2026-12-30, counting what still needs the tree emitter before it is
deleted.

## Reproducer

A process that evaluates a module once and emits several programs that use it:

```bash
YO_EMIT_VIA=yir YO_TEST_IN_PROCESS=1 yo test tests/term.test.yo tests/trivial-drop.test.yo tests/try.test.yo --parallel 1
YO_EMIT_VIA=yir YO_TEST_FORK=2 yo test tests/term.test.yo tests/trivial-drop.test.yo tests/try.test.yo
```

The first file passes. Each later one ends with

```
error: YO_EMIT_VIA=yir: the function … is not printed from its lowered body: unlowered: not judged
```

Under `auto` the second program printed 34 of its 89 functions from their
lowered bodies, where a process of its own prints 95 of 95.

## Root cause

`_body_of` (`src/codegen/yir/switch.yo`) moves a body out of the table when it
prints the function: a compile of `src/main.yo` holds 47,000 bodies, and each is
needed once. A resident process does not evaluate the module again for the next
program, so no body is made again, and the tree emitter wrote what was missing.

## Fixed

`run_compile` says whether another program of the process may follow
(`compiles_again`): under `--compile-watch-mode`, which `YO_TEST_IN_PROCESS`
and `YO_TEST_FORK` pass, and in the two passes of `--warm-selfcheck`. Then the
printer puts a copy back into the table. Every other compile lets a body go with
its function, as before.

`tests/cli-cases/test-in-process-warm-type-ids`, `test-fork-workers-bail` and
`test-fork-workers` run with `YO_EMIT_VIA=yir`.
