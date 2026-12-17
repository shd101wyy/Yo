# A generator's compiler `Drop` turns on rule D1's drop accounting for every program that makes one

**Severity:** S2: the evaluator does about 28% more work for every program that makes a std generator. The compiler is one of them. On the v0.2.90 integration head `92858b5c8`, `check src/main.yo` makes 8,471,991,049 allocation calls; the baseline is 6,607,299,767 (±5%). `tests/internal/compile.test.yo`, which compiles the whole compiler, overran its 40-minute `--compile-timeout-ms` twice (CI allows 20). Nothing is miscompiled and no diagnostic changes. **This blocked the v0.2.90 cut.**

## Root cause

Rule D1's walk (`src/evaluator/effects/mutation-summary.yo`, "Drop accounting") counts destructors by type. For every value type a walked body mentions, it finds the `drop` of each `Drop` nominal that the type owns (`nominal_drop_function`) and walks it like a callee. That costs a lot per type. `nominal_drop_function` reads the receiver's whole method list and scans the generic impls for `drop`. So the accounting is gated: `d1_drop_accounting_needed()` reads `g_unaudited_drop_impl_exists` (`src/evaluator/values/impl.yo`). `_add_move_only_decl` sets that flag once a `Drop` impl is registered outside a pragma'd file. Until then, std's audited impls are the only destructors, and a program "pays one flag test per node".

Each generator or coroutine type registers a `Drop` impl: gen.yo's `_new_gen_type` evaluates `impl(__yo_gen_self, Drop(drop : … __yo_gen_drop(self)))`. The registration owner is the module that is loading when the instance is first made, not the file that writes the `gen`. That module is usually not pragma'd. So the first generator a program makes sets the flag, and from then on the whole program pays for drop accounting.

Before v0.2.90, std made no generator on the compiler's path. G-4 (chain row 25, `v0290/g4`) turned `HashMap.keys()`/`values()` (`std/collections/hash-map.yo`), `error_chain` (`std/error.yo`) and `Regex.find_iter` (`std/regex/index.yo`) into generators, and the compiler calls them. Rows 1–27 changed no line of the D1 walk or of the gate.

The compiler's `__yo_gen_drop` drops the values the frame owns, and each of their types registers its own `Drop` impl. So a generator's `Drop` adds no destructor code that rule D1 must see. A captured user value whose `Drop` is written outside a pragma'd file still sets the flag through its own impl. A closure's environment works the same way: its drop glue is the compiler's too, and it has never set the flag.

## Attribution

All numbers are local, by the ratchet job's method: the stage-2 C rebuilt on glibc malloc (`-I scripts/bootstrap/libc_mimalloc`), `alloc_count.so`, `setarch -R`, `check src/main.yo`.

- **Stage 1 ruled out.** `yo-final`, the integration head's stage 1, emitting the baseline tree `fde73258b` counts 6,612,762,207. The baseline was recorded at 6,607,299,767 (+0.08%), so the tree carries the step.
- **Verification ruled out.** `src/main.yo` has no verify pragma, so `check src/main.yo` registers no verification task and prints no verify line. Verification overhead (DEFAULT_ON_VERIFICATION D16) is not part of this number.
- **Function entry counts.** Every emitted C function got an entry counter, named through `YO_DEBUG_FN_ORIGIN=1` and `fid_name_map.py`. Comparing the baseline tree with the head:
  - The D1 walk's drop accounting went from 0 calls to millions: `_gr_collect_owned_drops` 0 → 6.68M, `_gr_owned_drops` 0 → 6.36M, `_gr_drop_target_reach` 0 → 6.06M, `_gr_type_drops` 0 → 1.52M, `_gr_node_drops` 0 → 1.77M.
  - The work under it grew with it: `nominal_drop_function` 0 → 8.12M; `find_methods_from_generic_impls` 0.32M → 7.42M; `get_type_trait_methods_by_name` 0.67M → 7.78M, each copying the type's whole method list; `MethodEntry` clones 62.6M → 130.3M; `_stable_sort_by` +44%.
  - Most other evaluator functions moved by 1–5%.
- **The fix alone.** The gate fix on the head `92858b5c8` counts 6,767,549,690: −1.704e9 (−20.1%) against the head's 8,471,991,049, and +2.4% over the baseline. That +2.4% is the new source in rows 1–27.

## Fix

- **The gate counts written `Drop` impls only.**
  - gen.yo records each generator or coroutine struct before it registers the struct's impls (`note_gen_struct`, `src/types/utils.yo`).
  - `note_concrete_move_only_impl` passes `written = !is_gen_struct_type(receiver)` to `_add_move_only_decl`.
  - `_add_move_only_decl` sets `g_unaudited_drop_impl_exists` only for a written impl outside a pragma'd file.
  - The move-only declaration itself is still recorded, because a generator is still a `Drop` type.
- **`get_type_trait_methods_by_name` copies only the entries it returns.** It used to copy the type's whole method list (each entry's label, trait id and owner strings) to filter it by label, once per method lookup. It now reads the list in place.

Measured on `v0290/perf-fix` `7c19819bc`, where the tree's stage 1 emits its own stage 2: **6,623,492,153** allocation calls (malloc 5,773,061,054, realloc 850,350,466). That is −21.8% against the head's 8,471,991,049 and +0.25% over the 2026-12-16 baseline; the +0.25% is the source of rows 1–28. `check_src_main_alloc_calls` is re-recorded at 6,623,492,153.

## Test

The enforcer is the evaluator work ratchet: `scripts/bootstrap/eval_work_ratchet.sh`, CI's memory-ratchet `work` leg, ±5% of `check_src_main_alloc_calls`. No unit test can see an allocation count, and the gate has no other observable effect. With or without it, a program that only makes std generators gets the same diagnostics. The soundness side, a written `Drop` captured by a value that dies on another thread, stays covered by `tests/parallelism-soundness.test.yo` (the `_D1Dropper` rows). `tests/internal/compile.test.yo` doubles as a wall-time check. With the fixed stage 1 it passes 6/6 under the 40-minute evaluator deadline on a loaded box: the batch's C was emitted 47.6 minutes after the start (evaluation plus codegen), and the whole run took 69 minutes including the test binary.
