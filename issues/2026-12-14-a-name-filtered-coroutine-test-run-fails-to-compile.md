# A name-filtered `yo test` of the coroutine tests fails to compile its C

**Severity:** S3 — `yo test tests/coroutines.test.yo --test-name-pattern …` cannot run a subset of the file; the whole file runs and passes, and no program is miscompiled.

Found on `v0289/coro` (2026-12-14, round 2 of the C-1 review). Reproduced with the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, `53a7db573`) on the round-1 test file, and with the round-2 stage 1 (`r2-s1.yo`, `cc39cabc9`).

## Symptom

```text
yo test tests/coroutines.test.yo --std-path ./std --parallel 1 --test-name-pattern 'moves between'
```

```text
tests/.yo_selftest_batch_2097046_1_0.bin.c:240:3: error: unknown type name '__yo_t_9445628078491159855'
tests/.yo_selftest_batch_2097046_1_0.bin.c:241:3: error: unknown type name '__yo_t_6410451933491310744'
tests/.yo_selftest_batch_2097046_1_0.bin.c:246:3: error: unknown type name '__yo_t_4388927132521634368'
```

The unknown types are the ones the frames of coroutines outside the selected tests name in their fields (`&World`'s pointee, `Feed`'s `ArrayList(u8)` and `Sink`).

## Root cause (read, not yet traced)

The frame struct of each `coro` the module defines is emitted ahead of the type declarations; round 1 made the frame layout collect every type a frame names for the coroutines codegen reaches. With a name filter the unselected tests are not generated, so the types their coroutines' frames name are never declared, while the frames still are.

## Fix

Open: emit a frame only for a coroutine the generated code reaches, or declare every type an emitted frame names.
