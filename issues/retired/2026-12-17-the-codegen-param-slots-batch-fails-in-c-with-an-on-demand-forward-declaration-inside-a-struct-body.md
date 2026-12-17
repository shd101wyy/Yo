# The `codegen-param-slots` test batch fails in C: an on-demand forward declaration lands inside a struct body

**Status: RETIRED (2026-12-17, v0.2.91 integration chain).** This is the type-declaration-order bug that v0.2.90's chain row 28 fixed (#2519): `HashMap.keys()`/`values()` became generators in row 25, and the uncalled `flush_future_value_structs` walk over `HashMap(String, FutureValueInfo)` declared the map's entry tuple ahead of `FutureValueInfo`'s fields. The root cause, the fix and the regression tests are in `issues/fixed/2026-12-17-an-uncalled-generators-frame-declares-a-map-entry-tuple-ahead-of-its-fields.md`; `tests/internal/codegen-param-slots.test.yo` is one of the nine internal files that fix made pass again.

**Severity:** S2 — `tests/internal/codegen-param-slots.test.yo` does not compile on the v0.2.90 integration chain
(`92858b5c8`): the emitted C declares a struct whose field types are not yet declared, so all four tests fail to
compile. The input is valid: it is the compiler's own source.

- Filed: 2026-12-17 (v0.2.91 lane `remove-sink`, which found it in its Tier 1 run; the lane's change does not cause
  it). Not fixed.
- The same test passed on 2026-12-16 in lane `v90-scope-run` (`~/Workspace/Yo-wt/v0273/lanes/v90-scope-run.md`, with
  `--compile-timeout-ms 2400000`), so a change on the integration chain after that run introduced it.

## Reproducer

The test file itself. From a checkout of `92858b5c8`, with a stage 1 of that commit (the coordinator's
`~/Workspace/Yo-wt/coord-logs/v90/bin/yo-final`, `yo 0.2.89`):

```sh
nix develop . --command yo-final test tests/internal/codegen-param-slots.test.yo --parallel 1 \
  --std-path ./std --compile-timeout-ms 2400000
```

```text
tests/internal/.yo_selftest_batch_622669_1_0.bin.c:5584:3: error: unknown type name '__yo_t_12298967692051982376'
tests/internal/.yo_selftest_batch_622669_1_0.bin.c:5585:1: error: type name does not allow storage class to be specified
tests/internal/.yo_selftest_batch_622669_1_0.bin.c:5585:51: error: field has incomplete type 'struct __yo_t_17654368507790176684_struct'
...
yo: error: test: tests/internal/codegen-param-slots.test.yo — 0 of 4 tests in this batch ran: the batch failed to compile (exit != 0).
```

The same failure happens with the stage 1 of the `remove-sink` lane on its own tree, and with the base binary on that
tree. In that run the failing C was:

```text
 6350 |   __yo_t_5439628222326180047 _0;
 6351 | typedef struct __yo_t_10204957615342149832_struct __yo_t_10204957615342149832; // Forward declaration (on-demand)
 6353 |   __yo_t_5439628222326180047 __yo_v_c_name;
 6354 |   __yo_t_5439628222326180047 __yo_v_cell_struct;
 6355 |   __yo_t_5439628222326180047 __yo_v_constructor;
 6356 |   __yo_t_3533325053020293116 __yo_v_capture_type;
 6357 |   __yo_t_1209499566645942793 __yo_v_lent_labels;
 6358 |   __yo_t_15937107633098336043 __yo_v_lent_types;
```

The fields are `FutureValueInfo`'s (`src/codegen/utils/index.yo`). The struct body is emitted before the `String`
typedef it names, and an on-demand forward declaration (`typedef …; // Forward declaration (on-demand)`) is written
into the middle of it.

## Root cause

Not isolated. The signature matches
`issues/fixed/2026-12-15-an-uncalled-coroutines-resume-type-is-declared-on-demand-ahead-of-the-types-its-fields-name.md`:
a struct emitted on demand, ahead of the declarations its fields need. Here a second on-demand declaration also
interleaves with the first struct's body. The first step: bisect the integration chain between `v90-scope-run`'s base
and `92858b5c8` with this test.

## Test

`tests/internal/codegen-param-slots.test.yo` fails now and must pass after the fix.
