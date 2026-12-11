# The hollow-batch detectors in the gate scripts never match the batch's `main`

**Severity:** S3. The script-side hollow check reported `hollow=0` for every batch whatever its C held. The
codegen-side gate (`codegen_fatal` on a `// Failed to transpile` marker in `__yo_user_main`,
`src/codegen/functions/generation.yo`) still fails such a compile, so no hollow batch passed; the scripts' own check
was a second line that checked nothing.

**Status:** fixed 2026-12-11 on `v0288/batchloc`, found while checking that branch's batches for markers.

## Repro

```sh
yo compile where.test.yo --test-harness 0,1 -o where     # any batch; or YO_KEEP_BATCH=1 yo test <file>
sed -n '/^void __yo_user_main() {/,/^}/p' where.c | wc -l
```

```text
0
```

With a `// Failed to transpile x;` line planted in the body of `__yo_user_main`, the same `sed | grep -c` prints `0`.

## Root cause

`scripts/bootstrap/gates_fast.sh`, `hollow_sweep69.sh` and `measure_one.sh` cut the batch's `main` out of the C with
the range `/^void __yo_user_main() {/,/^}/`. A batch's `main` takes the thread's `Io`, so its C definition is
`void __yo_user_main(__yo_t_<hash> __yo_v_io) {`: the start pattern never matches, the range is empty, and the
`grep` for a marker always fails.

## Fix

The range starts at `/^void __yo_user_main(.*) {$/`, any parameter list, anchored on the definition's `{` so the
prototype (`…);`) does not open it. On the same batch C the range is 40 lines, and the planted marker is found
(`1`).

## Test

None in `tests/`: the detectors are shell gates over emitted C. The measurement above is the check, and the
codegen gate stays the enforcing one.
