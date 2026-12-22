# The origin walks stop at a fixed depth and drop the loans below it

**Severity:** S1 — an expression nested more than 8 to 16 levels deep loses the loans at its bottom, and a write to the borrowed place is accepted: a use-after-free in safe code.

**Found:** 2026-12-22, by lane `v92-lookahead`, sweeping the checker for the shape of `issues/fixed/2026-12-21-a-binding-more-than-64-armed-statements-back-loses-its-look-ahead.md`: a fixed bound whose overflow silently weakens a check.

## Reproducer

`issues/repros/2026-12-22-the-origin-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.yo` holds six functions. Each is accepted, and each, run alone under `--sanitize address`, is a use-after-free:

| function | shape | bound that drops the loan | rejected at |
| --- | --- | --- | --- |
| `nested_calls` | `h := idh(idh(… .Some(ys.index(0))))`, 20 calls | `_origin_of_into`, `depth > 16` returns no root | 3 levels, E0911 |
| `nested_tuples` | `h := ((… (.Some(ys.index(0)), 0) …), 19)` | `_origin_of_into` | 3 levels, E0911 |
| `nested_arms` | `h := if(…, if(…, … .Some(ys.index(0)) …))` | `_origin_of_into` | 3 levels, E0911 |
| `call_arguments` | `two(idm(idm(… &mut ys)), &mut ys)`, 10 calls | `_value_loan_entries_into`, `depth > 8` | 3, 8 and 9 levels, E0910 |
| `reborrow_chain` | `a1 := &mut a0.*; … a10 := &mut a9.*;`, then a stored `a10.index(0)` | `_origin_ground_root`, `depth > 8` keeps the intermediate binding as the ground place | 3, 7, 8 and 9 levels, E0911 |
| `resume_argument` | a `coro` body's loop that moves the resume argument through 17 locals | `_check_coro_body`'s fixpoint, `rounds < 16` (`src/evaluator/builtins/gen.yo`) | 3, 14 and 15 locals, E0942 |

```yo ignore
two(idm(idm(idm(idm(idm(idm(idm(idm(idm(idm(&mut ys)))))))))), &mut ys);
```

## Root cause

Each bound is there to stop a walk that could cycle (a lowering that names its own node, a self-borrowing holder), and on overflow the walk returns what it has, which here means "no loan". `_origin_of_into` only reports the overflow to the totality audit (`_audit_origin_totality_report("depth", …)`), which `yo check` does not run.

## Swept without a hole

The first two were probed, the others read only.

- The type walks (`type_carries_origin`, `type_reaches_user_drop`, `_spelled_origins_into` and their kin in `src/types/utils.yo`, `src/types/definitions.yo` and `src/evaluator/utils.yo`, bounds 12 to 32): a chain of plain structs holding a `&` is judged right at 10 levels, and from 12 on the check takes minutes (`issues/2026-12-22-a-struct-chain-holding-a-borrow-checks-in-time-exponential-in-its-depth.md`), so the bounds were not reached. They return `false` or nothing there, so they are to be read as holes once that is fixed.
- `_static_value_roots` (12): a local's borrow returned as `&(i32, static)` inside 3 to 16 nested tuples is E0912.
- `gen`/`coro` liveness (`rounds < 64`): it has the same shape as the 16-round bound above and should lose its bound with it.
- `_msp` mask fixpoint (64 rounds): sets `mask.all` on overflow, the conservative side. `_may_reach_mut_reference`'s node budget answers `true`, also conservative.
- `_is_dispose_receiver`'s 400 lines, `_flowable_binding`'s 8 and `_raw_store_*`'s 8: at the bound they answer with the stricter rule.

## Fix

No walk of this family gives up and answers "no loan" any more.

- **The expression walks** (`origin_of` and the walks beside it in `src/evaluator/utils.yo`, `src/evaluator/calls/function.yo` and `src/evaluator/exprs/`) have no bound. A step of such a walk goes to a part of its node, so it ends. The one step that could cycle goes to a recorded lowering (`lookup_lowering`); the lowerings the walk is inside of are on a stack (`g_origin_lowerings`), and meeting one again pushes `_origin_lost_entry`, which rejects.
- **The binding walk** (`_origin_ground_root`) keeps the list of the bindings it has visited, so each is walked once.
- **The coroutine loops** (the resume taint and the liveness of `src/evaluator/builtins/gen.yo`) run to their fixpoint: the sets only grow and are finite.
- **A record's `parents`** are one flat list. Each level used to copy the records of the level below it, which doubled them per level and made a chain of 20 reborrows time out.

The **type walks** listed above keep their bounds, and past them the loan is still lost: `issues/2026-12-22-the-type-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.md`.

## Tests

`tests/origins/unsound/origin-depth-*.yo`: 9 shapes, each with a `-pos` twin of the same depth.
