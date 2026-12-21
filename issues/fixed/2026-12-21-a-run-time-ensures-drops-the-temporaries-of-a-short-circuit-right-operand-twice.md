# A run-time `ensures` drops the temporaries of a short-circuit right operand twice

**Severity:** S1 — a valid program with a run-time `ensures` of the form `ensures(r == (a && f(&g(&h(k)))))` frees memory twice. The owning temporaries that the `&&`'s right operand makes are each dropped twice in the emitted check. With an `Rc` temporary, the double decrement frees the payload while it is still reachable, and the program reads freed memory. Under mimalloc this shows as a corrupt page queue: a hang or SIGSEGV in `_mi_thread_done` at thread exit.

**Found:** 2026-12-21, by lane `v91-k1`. K1's `local_shared_borrow_of_holder` (`src/evaluator/utils.yo`) stated its `ensures` in this shape. The compiler's own double drop corrupted its heap on every `check` that stored into a cell through a local `&` borrow (`issues/fixed/2026-12-20-yo-check-hangs-in-mimalloc-thread-teardown-on-a-layout-dependent-input.md`). Reproduces with the v0.2.90 seed, so it is on develop.

## Reproducer

`issues/repros/2026-12-21-ensures-short-circuit-double-drop.yo`:

```yo
{ println } :: import("std/fmt");
_Box :: struct(n : i32);
_mk :: (fn(k : &i32) -> Rc(_Box))(Rc.new(_Box(n : k.*)));
_wrap :: (fn(b : &Rc(_Box)) -> Rc(_Box))(Rc.clone(b));
_small :: (fn(b : &Rc(_Box)) -> bool)(b.*.*.n < i32(5));
_pred :: (
  fn(
    k : &i32,
    ensures(r == ((k.* > i32(0)) && !_small(&_wrap(&_mk(k)))))
  ) -> (r : bool)
)(
  (k.* > i32(0)) && !_small(&_wrap(&_mk(k)))
);
main :: (fn() -> unit)({
  mut(n) := usize(0);
  mut(i) := i32(0);
  while(i < i32(20), {
    if(_pred(&i), {
      n = (n + usize(1));
    });
    i = (i + i32(1));
  });
  println(`${n}`);
});
export(main);
```

```text
$ yo compile issues/repros/2026-12-21-ensures-short-circuit-double-drop.yo --sanitize address --optimize 1 --cc clang -o r && ./r
==841909==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff65e0030 at pc 0x5555556cff17 bp 0x7bfff3ffebf0 sp 0x7bfff3ffebe8
```

The same run with v0.2.90 (the seed) and with K1's stage 1 gives the same error. Variants that run clean:
- The same `ensures` without the `&&`: `ensures(r == !_small(&_wrap(&_mk(k))))`.
- The same test written as a `cond`: `ensures(r == cond((k.* > i32(0)) => !_small(&_wrap(&_mk(k))), true => false))`.
- The function body: its own `&&` drops each temporary once.

## Where

The emitted C of `local_shared_borrow_of_holder` (ASan stage 1, `src/main-system.yo`) shows the run-time check block. Inside the `if` that guards the `&&`'s right operand, the two `TypeValue` temporaries (`variable_slot_type(v)`, `t_slot_pointee(...)`) are each dropped twice:

```c
__yo_sc_local_shared_borrow_of_holder_r3c97_n0 = (!(_file____home_temp_80831375207576897295));
yo_id_4683339436075136311000970(&(_file____home_temp_86058882296181314585));
yo_id_4683339436075136311000970(&(_file____home_temp_74226180049096581005));
yo_id_4683339436075136311000970(&(_file____home_temp_86058882296181314585));
yo_id_4683339436075136311000970(&(_file____home_temp_74226...
```

The body's emission of the same `&&`, just above in the same function, drops each temporary once.

## Root cause

Traced on the reproducer's emitted C (v0.2.90 seed, `--emit-c --skip-c-compiler`). The bug is not specific to
contracts. A contract clause is spliced as `cond({ runtime(P) } => (), true => __yo_panic(msg))`
(`_build_assert_call`, `src/evaluator/builtins/contracts.yo`), so its condition is a block. A block condition
reaches the pending deferred-drop list twice:

1. `_emit_cond_if_head` (`src/codegen/exprs/cond.yo`) pushes the condition node's deferred drops onto
   `pending_deferred_drops`, so that a short circuit in a bare condition drops its operand temporaries in its
   branch.
2. The condition is a block, so `generate_begin` (`src/codegen/exprs/begin.yo`) pushes its own list, which is
   the same node's list, again.

Each drop is then on the pending list twice, with the same expression id. Two consumers emit every matching
pending entry in one pass, and neither checked the emitted-once guard (`emitted_deferred_drop_ids`) between
the two copies:

- `_emit_drops_for_conditional_branch` (`src/codegen/exprs/and-or.yo`), the `&&`/`||` in-branch flush. Its
  pending source never checked the guard. That gives the reproducer's four lines.
- `generate_pending_deferred_drops` (`src/codegen/exprs/return.yo`), an early exit. It checks the guard, but
  only against drops emitted before the exit, not against the other copy in the same selection.

The body's `&&` and a plain `assert(a && f(...))` take neither path, so they drop each temporary once. The
`cond` workaround puts the call in a `cond` arm, which is not a block condition.

The same seed reproduces the bug without a contract:

- `cond({ r == (a && !_small(&_wrap(&_mk(k)))) } => (), true => panic("x"))` drops both temporaries twice.
- `while({ (n < 1) && a && f(&g(&h(k))) }, …)` does the same.
- `cond({ s := String.from("abc"); if(c, { return(false); }); s.len() > 1 } => …, …)` drops `s` twice
  before the early `return`.

`requires` has the same shape as `ensures`, and so does the `||` form. A loop `invariant(...)` is not checked
at run time (the emitted C has no code for it), so it is not affected.

## Fix

- One shared `concat_pending_drops` (`src/codegen/utils/index.yo`) replaces the four identical private
  `_concat_drops` copies in `begin.yo`, `cond.yo`, `match.yo` and `while-loop.yo`. It does not add a drop
  that the enclosing list (`prev`) already holds, so the pending list holds each drop expression once. `prev`
  stays the list's suffix, so `loop_body_drops_baseline_count` (the `break`/`continue` drop window) still
  splits the list at the same place.
- `_emit_drops_for_conditional_branch`'s pending source checks the emitted-once guard, as every other flush
  does. A drop skipped by the guard is still noted as handled and removed from the pending list.

There is no special case for contracts. The fix covers every emitter that opens a node's list on top of a list
that already holds it.

K1's `cond` in `local_shared_borrow_of_holder` stays. That `ensures` runs in the stage 1, and the stage 1 is
emitted by the seed, whose code generator still drops twice. The `&&` form can come back once `SEED_VERSION`
carries this fix.

## Verification

- Test: six rows in `tests/short-circuit-drops.test.yo`, each counting `Drop`s:
  - an `ensures` with `&&`, and one with `||`;
  - a `requires` with `&&`;
  - a `cond` block condition, and a `while` block condition, each with `&&`;
  - an early `return` inside a `cond` block condition.

  Under the v0.2.90 seed all six fail: `yo test` reports a heap-use-after-free under ASan. With the stage 1
  of this fix the file passes 27/27.
- The reproducer under `--sanitize address --optimize 1 --cc clang` (stage 1): prints `15`, rc 0, no ASan
  report.
- The census detector over the stage 1's C of `src/main.yo` (`compile --emit-c --skip-c-compiler`, after
  #2590's rewrites): 0 hits.
- The three census clause shapes, written with `&&`/`||` in a probe file outside the repository:
  - `_chunk_lto_arg`'s `String.from` comparisons under `||`;
  - `while_code_args`'s owning temporary in the left operand;
  - `type_has_unresolved_impl`'s `!r || (owning().len() > 0)`.

  The detector finds 5 duplicate drops in the seed's C and 0 in the stage 1's. The stage-1 binary runs clean
  under ASan.
- A loop `invariant(...)` emits no run-time check, so it has nothing to drop.

## Census of `src/` and `std/` (the cut ruling's H3 census)

Grep misses multi-line clauses and the left-operand case, so the census uses the emitted C. The v0.2.90 seed
emits the C of `src/main.yo` and of the 18 `yo test ./std -k` batches at `d24d007546`. A detector,
`dupdrop.py` (kept in the lane's logs, `~/Workspace/Yo-wt/v91-fix-sc-drop-logs/census/`), flags a variable
that is passed to a drop twice on one straight-line path, with no write to it in between. A sibling branch,
code after an exit, and a label or `case` all reset the path. The detector's controls: it flags this issue's
reproducer, the `cond`-block twin and the early-return twin, and it passes the no-`&&` variant and a loop
`invariant`.

- `std/`: no hit.
- `src/`: 22 hits in five contract clauses. They are `type_has_unresolved_impl` (`src/types/utils.yo`),
  `_wall_reference_arg_roots` (`src/evaluator/calls/function.yo`), `while_code_args` (`src/expr.yo`),
  `_chunk_lto_arg` and `_lc_clause_open` (`src/cli.yo`). In `while_code_args` the doubled temporary is the
  LEFT operand's (`_bs_args(e)`): the first operand's fall-through flush reads the pending list too. So every
  owning temporary of a short circuit inside the check is exposed, not only the right operand's. Branch
  `v0291/sc-drop-census-sites` states each clause as a `cond`, as K1 did.
- One hit that is not a contract: `try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`).
  It is a different bug, filed as
  issues/fixed/2026-12-21-an-early-return-in-a-match-arm-that-keeps-a-value-a-sibling-arm-moves-drops-it-twice.md.
  Fixed by `v0291/fix-arm-early-return-drop`.

## Workaround in K1

`local_shared_borrow_of_holder` states its `ensures` as a `cond`, and a comment cites this issue. The K1 rows `k1-cycle-pos`, `k1-cycle-reset-pos` and `k1-cycle-reset-live` were crashing or hanging in `check`; they are the regression check for the workaround. A test for this issue (the reproducer under ASan) lands with the codegen fix.
