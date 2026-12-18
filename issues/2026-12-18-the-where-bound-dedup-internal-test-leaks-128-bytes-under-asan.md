# The where-bound dedup test in `tests/internal/type-trait-methods.test.yo` leaks 128 bytes under ASan

**Severity:** S3: one internal test ("a where-bound restated on each method of a generic impl is recorded once") fails its leak verdict locally, with LeakSanitizer reporting `128 byte(s) leaked in 4 allocation(s)`. The other 18 tests in the file pass.

- Filed: 2026-12-18, by the `v0292/v122q2` lane. It was measured on the unmodified tree `origin/integ/v0291` at `4674428bd1`, with that tree's own stage 1 (`yo build --std-path ./std --cc clang`, inside nix) and that tree's sources. The lane's change does not cause it: the patched stage 1 and sources report the same 4 allocations.
- Not yet checked: whether develop's CI runs this file with the leak verdict on, and whether the leak depends on the box.

## Reproducer

```bash
YO_MAIN_STACK_MB=4096 yo test tests/internal/type-trait-methods.test.yo --std-path ./std --parallel 1 -v \
  --test-name-pattern 'restated on each method' --compile-timeout-ms 3000000
```

(`--compile-timeout-ms` only because the box was loaded: the default 600 s deadline tripped once.)

```text
  ✗ a where-bound restated on each method of a generic impl is recorded once
    Memory leak detected:
    ...
    Direct leak of 64 byte(s) in 2 object(s) allocated from:
        #0 ... in malloc
        #1 ... in __yo_fs_1455388579056167499
        #2 ... in __yo_fs_14599567250676758341
        #3 ... in __yo_fs_12531262027745821973
        #4 ... in yo_id_14682997111331130602000000
        ...
    SUMMARY: AddressSanitizer: 128 byte(s) leaked in 4 allocation(s).
```

There are two stacks of 2 objects each, 32 bytes per object. The two stacks differ only in their outer frames (#18 to #20).

## What is known

- The test runs `analyze_document` (the LSP analysis path) over a fixture with a generic impl whose three methods each restate `where(Kw <: Ord(Kw))`, then reads `generic_impl_binder_bound_counts`.
- Each leaked allocation is made directly by an evaluator function that recurses through the expression dispatcher (frame #4 recurs at #13), through two std helpers. That pattern fits a `String` or `ArrayList` clone that is never dropped.
- Not symbolized further: the batch's `.c` file is deleted after the run, and the symbol names are hashed (`yo_id_…`). The next step is to keep the batch artifact and map `yo_id_14682997111331130602000000` back to its Yo function.

## Test

The test exists already, and it is the one that fails. The fix makes it pass under the leak verdict.
