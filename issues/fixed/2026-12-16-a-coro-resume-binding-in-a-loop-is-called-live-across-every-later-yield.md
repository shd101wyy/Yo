# A `coro` resume binding in a loop is called live across every later `yield`

**Severity:** S2 — a valid program is rejected: a binding of a borrowed resume argument whose referent is move-only (`a := yield(())` at `Coroutine(&ArrayList(u8))`), made inside a loop, is E0942 at any later `yield` that a `return` follows, though the binding's scope ended with its loop body.

Found 2026-12-16 by the v0.2.90 `wire` lane (COROUTINES C-4) in `std/http/wire.yo`'s framer, which reads the header section in one loop and the body in another. The released `yo 0.2.89` and develop `828cc2c7d` behave the same. The framer passes each `yield` straight to the call that consumes it (`data = _appended(data, yield(()))`) and binds no received argument.

## Reproducer

[`repros/2026-12-16-coro-resume-binding-scope-reaches-later-yields.yo`](../repros/2026-12-16-coro-resume-binding-scope-reaches-later-yields.yo):

```yo
{ ArrayList } :: import("std/collections/array-list");

// Sums the lengths of the lists it is lent until it has four bytes.
count :: (fn() -> Impl(Coroutine(&ArrayList(u8))(Yield := unit, Return := usize)))(
  coro((first : &ArrayList(u8)) => {
    mut(n) := first.len();
    while(n < usize(2), {
      a := yield(());
      n = (n + a.len());
    });
    while(true, {
      cond(
        (n >= usize(4)) => {
          return(n);
        },
        true => ()
      );
      b := yield(());
      n = (n + b.len());
    });
    n
  })
);
```

```text
error[E0942]: `a` is live across this `yield`: it carries the resume argument's origin, which is lent for one resume, and it is used after the `yield` (its drop reads it: a value with drop glue is live until it is dropped or moved).
   --> tmp/e942h.yo:18:12
   |
18 |       b := yield(());
   |            ^^^^^
help: move it into the operand, or `drop(a)` before the `yield`
```

The same program at `Coroutine(&i64)` is accepted, and so is one with no `return` after the second `yield`.

## Root cause

Two judgments in `src/evaluator/builtins/gen.yo` combine:

- **A reference binding is given drop glue.** `a` is noted in `rho_drops` because `_drop_reads(&variable_slot_type(v))` is true for it: `type_contains_rc_cell_or_move_only` answers for the referent `ArrayList(u8)`, but `a` is a `&ArrayList(u8)`, which is `Copy` and has no drop. At `&i64` the referent is not move-only, so the binding is not in `rho_drops` and the program passes.
- **A nested block's end is the outermost one.** `_collect_drop_scopes` gives a binding the scope `[declaration, block_end]`, and for a nested `begin` it computes `inner_end := _max_char_in(&x, module_path, block_end)`. `_max_char_in` starts from its third argument (`best`), so the inner end is never before the enclosing block's end: `a`'s scope runs to the end of the coroutine body. `_drops_at_exit` then counts `a` as dropped at the `return` in the second loop, the liveness walk carries it round that loop, and the second `yield` finds it live after itself.

## Recommendation

Judge a reference binding by its own slot type (a `&T` has no drop; `t_slot_is_borrow` tells it apart), and seed the nested block's end from the block itself (`_max_char_in(&x, module_path, u32(0))`, or the block's last token). Either alone repairs the reproducer; both are wrong. The test is the reproducer as an accepted `tests/coroutines.test.yo` case, plus a negative twin in which a value with drop glue that carries ρ (C16's `coro-arg-holder-dropped-after-yield`) is still E0942, with the corpus re-run in `target` mode.

## Fix

Both judgments, in `src/evaluator/builtins/gen.yo`:

- **A reference has no drop.** The declaration arm of `_taint_walk` judged the binding's drop by the type of its right side, and a projection call (a `yield` at a reference resume type, a call of a `-> &T` function) is typed as its pointee. `_value_drop_reads(e, t)` answers no for a projection call, whose value is a reference whatever its pointee; the declaration arm and a ρ-temporary (`_note_rho_temp`) ask it. A binding's own slot type (`_drop_reads(&variable_slot_type(v))`, the assignment and `match`-arm arms) was already a reference's.
- **A nested block ends at its own end.** `_collect_drop_scopes` seeds the nested block's end from the block itself, `_max_char_in(&x, module_path, u32(0))`, so a binding of a loop body is in scope to that body's last token. An exit after the block no longer counts it as dropped.

Tests: `tests/coroutines.test.yo` ("a resume binding in a loop is in scope to its loop body's end"): the reproducer; `_coro_count_in_one_loop`, a reference binding whose own loop body holds a `yield` and then a `return` (the first judgment alone); `_coro_watch_then_count`, a `Watcher` that carries the origin and has a `Drop`, dropped at the end of the first loop's body before the second loop's `return` (the second judgment alone; it runs, and the watcher is read once); and the negative twin, the same `Watcher` with a `yield` after it in its own block, still E0942. Each of the three programs was E0942 with the v0.2.89 seed and with the v0.2.90 union binary (`a52659cc0`).
