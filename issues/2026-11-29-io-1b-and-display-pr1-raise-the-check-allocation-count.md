# IO-1b and Display/Debug PR 1 raise the allocation count of `check src/main.yo` by about 9%

**Severity:** S3. This is a performance regression, with no wrong output. Develop's evaluator work ratchet failed at 7995dd202.

## What was measured

The ratchet counts the allocation calls of `check src/main.yo` (`scripts/bootstrap/eval_work_ratchet.sh`). The table gives develop's battery counts:

| Head | Run | Count | Note |
| --- | --- | ---: | --- |
| caa0b26b8 + #2148 | (lane, CI's method) | 5,065,049,005 | the baseline #2148 set |
| f6d5f1b12 | 46142653267 | 7,409,349,091 | without #2148 |
| 76eca01b7 | 46159889164 | 7,945,507,779 | + IO-1b (#2143), without #2148: +7.2% |
| 7995dd202 | 46167688047 | 5,537,718,364 | with #2148, IO-1b, Display/Debug PR 1 (#2147): +9.3% over the baseline |

The only evaluator-visible change between f6d5f1b12 and 76eca01b7 is IO-1b (#2143): `Io` became a `{ ctx, vtable }` value, and every std/sys operation now takes `io` and dispatches through `IoVTable`. The remainder of the step, about 2 points, lands between 76eca01b7 and 7995dd202, which adds #2147's `Display`/`Debug`/`Formatter` prelude.

## Root cause

The root cause is not yet pinned. The likely sources are:
- IO-1b: the std/sys signatures that now carry an `Io` argument, and the vtable record the evaluator checks at every dispatch site;
- #2147: the larger formatting prelude.

No per-function profile has been taken yet. The sampling profiler from #2148 (`alloc_sample.c`, `prof_analyze.py`) is the tool to use.

## Where to look first (IO-1b lane's analysis, 2026-11-29; reasoned, not measured)

- The vtable dispatch costs `check` nothing: codegen emits the table and its wrappers, and `check` never runs codegen.
- IO-1b's evaluator-side source changes are small: the D6 check on a type receiver's static extern members, and `is_prelude_io_struct`.
- The plausible cost is type-level work on a bigger `Io`:
  - `Io` now points at a 50-field struct of function types (`IoVTable`), where before it had four builtin fields, and `Io` appears in every async signature in src and std.
  - Any per-mention structural walk pays for those fields: type keys, compatibility, the copy/drop predicates, and the `Send`/`Sync` structure checks.
  - Every std/sys body evaluates `io.vtable.*.<op>(io.ctx, …)`, and every std function above sys threads an extra `io` parameter.
- First profile to take: with #2148's sampler, how often `type_key`, compatibility, and the copy/drop/`Send` predicates run on `Io`/`IoVTable`.

## Resolution

Under the VBD rule, the baseline was raised to 5,537,718,364, the count CI measured at 7995dd202. Reclaiming the cost is post-VBD work, alongside the three follow-up sites #2148 found (`find_methods_from_generic_impls`, the `invariant_origin_names` walk, and `_collect_some_types_into`).
