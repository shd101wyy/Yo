# A `coro` local lent `&mut` beside a borrowed resume argument is E0942

**Severity:** S2 — a valid program is rejected: a call `f(&mut data, bytes)` with `bytes` a borrowed resume argument makes the body local `data` a carrier of the per-resume origin whatever `data`'s type, so a `data : ArrayList(u8)` (which can hold no reference) is E0942 at the next `yield`.

Found 2026-12-16 by the v0.2.90 `wire` lane (COROUTINES C-4) in `std/http/wire.yo`'s framer, whose natural refill is `n = take(&mut data, bytes)`. The released `yo 0.2.89` and develop `828cc2c7d` behave the same. The framer moves the list through the call instead (`data = _appended(data, yield(()))`), which the C6 rule needs there anyway.

## Reproducer

[`repros/2026-12-16-coro-local-lent-mut-beside-resume-argument.yo`](../repros/2026-12-16-coro-local-lent-mut-beside-resume-argument.yo):

```yo
{ ArrayList } :: import("std/collections/array-list");

// Appends `bytes` to `data`. `ArrayList(u8)` has no origin, so nothing of `bytes` can be kept.
take :: (fn(data : &mut ArrayList(u8), bytes : &ArrayList(u8)) -> usize)({
  mut(i) := usize(0);
  while(i < bytes.len(), {
    data.push(bytes(i));
    i = (i + usize(1));
  });
  bytes.len()
});

collect :: (fn() -> Impl(Coroutine(&ArrayList(u8))(Yield := usize, Return := usize)))(
  coro((first : &ArrayList(u8)) => {
    mut(data) := ArrayList(u8).new();
    mut(n) := take(&mut data, first);
    while(n > usize(0), {
      bytes := yield(data.len());
      n = take(&mut data, bytes);
    });
    data.len()
  })
);
```

```text
error[E0942]: `data` is live across this `yield`: it carries the resume argument's origin, which is lent for one resume, and it is used after the `yield` (its drop reads it: a value with drop glue is live until it is dropped or moved).
   --> tmp/e942.yo:19:16
   |
19 |       bytes := yield(data.len());
   |                ^^^^^
help: move it into the operand, or `drop(data)` before the `yield`
```

## Root cause

`_stores_of` (`src/evaluator/builtins/gen.yo`) is syntactic: in `f(&mut p, v)` the lent place `p` receives every other argument, and in `recv.m(args)` a `&mut` receiver receives each argument. The ρ-propagation in `_taint_walk` then notes the store's root as a ρ-binding when the stored value carries ρ (`_carries_rho`), without asking whether the target's type can hold a borrow at all. `ArrayList(u8)` cannot: `_holds_borrow` is false for it, so no reference of `bytes` can reach `data` through any call.

## Recommendation

Note the store's root as a ρ-binding only when its slot type holds a borrow (`_var_holds_borrow(&r.var)`), as the assignment arm already asks of the value (`_carries_rho` checks `_expr_holds_borrow`). The C16 rows that store a borrow (`coro-arg-in-crossing-collection`, `seen : ArrayList(&World)`; `coro-arg-holder-dropped-after-yield`) keep their verdicts, since their targets' types hold a borrow. The test is the reproducer as an accepted `tests/coroutines.test.yo` case, with the corpus re-run in `target` mode.

## Fix

`_taint_walk` (`src/evaluator/builtins/gen.yo`) notes a store's root as a ρ-binding only when the root's own type holds a borrow (`_var_holds_borrow`), for each store `_stores_of` reports: the `f(&mut p, v)` lend, a `&mut` receiver's method call and an assignment through a place. `_stores_of` stays syntactic: it says where a value may go, and the target's type says whether a borrow can be kept there. `ArrayList(u8)` cannot keep one, so `data` is no carrier. A local whose type can hold one (`slot : Option(&World)` lent to a call beside the argument, the `Seen` holder of C16's `coro-arg-in-crossing-collection`) is still a carrier, and E0942 when it is used after a `yield`. The E0923 checks of a store (`_check_rho_exits`) are unchanged.

Test: `tests/coroutines.test.yo` ("a local lent `&mut` beside a borrowed resume argument": the reproducer, run, and the `Option(&World)` twin, still E0942). The reproducer was E0942 with the v0.2.89 seed and with the v0.2.90 union binary (`a52659cc0`).
