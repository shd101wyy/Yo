# yo-self async completion drops diverge from TS: leaked String temp + phantom never-written Option fields

**Severity:** S1 — the completion drop set omits the `path.to_string()` temp's drop (one leaked String per exists/is_file/is_dir call) and emits phantom never-written Option state fields

**Status: RETIRED (2026-09-29).** See the section at the end.
issues/fixed/seed-built-stage1-array-fill-method-miss.md).

Comparing the emitted `exists` (std/fs/file.yo:324) resume functions,
"Drop local variables before completion":

|                                         | TS                 | self                                                                                                                                                  |
| --------------------------------------- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `cstr_bytes` (ArrayList)                | typed `___drop` fn | raw `__yo_decr_rc` (equivalent)                                                                                                                       |
| String temp (`path.to_string()` result) | **dropped**        | **NOT dropped — leaked**                                                                                                                              |
| two `Option(ArrayList(u8))` temps       | not tracked at all | state fields emitted + payload-drops emitted, but the fields are **never written** anywhere — the drops are dead code (SM is memset-zeroed, tag=None) |

Two defects on the self side:

1. **Leak**: the `path.to_string()` String temp's deferred drop is missing
   from the completion drop set (TS emits it). One leaked String per
   `exists`/`is_file`/`is_dir` call. Likely a member of the 50-file
   leak-debt campaign (issues/fixed/self-hosted-emit-leaks-remaining-classes.md)
   — cross-reference when that campaign runs.
2. **Phantom state fields**: the self evaluator's deferred-drop set tracks
   two Option temps that have no assignment in the emitted machine — the
   struct fields and drop switches are emitted from drop expressions whose
   defining stores were elided (consumed/moved through `.unwrap()`?). Dead
   code today (zeroed SM ⇒ tag=None ⇒ no decr), but it means the drop
   scheduler and the store elider disagree about which temps exist — the
   same disagreement in a machine whose fields are ever REUSED (slot
   aliasing) would decrement garbage.

Repro: scratchpad fsprobe emit-diff (see the GATE 3 issue's method
section).

## Re-verified 2026-09-28 (async state-machine audit)

Tree build of develop `af62bdb28`, and the v0.2.45 seed unless noted. See `plans/archive/ASYNC_STATE_MACHINE_GENERATION.md` §3.3.

**FIXED.** `exists`' SM completion now drops the `path.to_string()` temp (an SM field), with no phantom Option fields. 10 calls under LSan: the seed shows only the 24 B continuation-pool leak, and the tree build is clean.

## Retired (2026-09-29, async state-machine plan)

Re-verified fixed on 2026-09-28 under LSan, and the completion emitter it describes was deleted with the segment lowering (`plans/archive/ASYNC_STATE_MACHINE_GENERATION.md` phase 5).
