# A reference a `-> &T` call returns from a coroutine's resume argument crosses a `yield` unchecked

**Severity:** S1 — accepted programs read a world the consumer lent for an earlier resume (ASan: SEGV; without ASan, garbage).

**Status: FIXED** on `v0289/coro` (round 2 of the C-1 review fixes, 2026-12-14), before C-1 merged; verified on the round-2 stage 1 (`v89-coro-logs/r2-s1.yo`, built from `cc39cabc9`).

Found by the second reader of `v0289/coro` (`824cfc4e3..48d51b027`, finding F-B); confirmed on the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, built from `53a7db573`). The `yield` form is a regression of round 1's `_is_frame_place` change (a `yield#` root is no frame place); the parameter form was open before it.

## Symptom

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
World :: struct(load : i64);
impl(World, get_load : (fn(self : &World) -> &i64)(&self.load));
reader :: (fn() -> Impl(Coroutine(&World)(Yield := i64, Return := unit)))(
  coro((first : &World) => {
    w := yield(i64(0));
    r := w.get_load();
    yield(i64(1));
    yield(r.*);
  })
);
main :: (fn() -> unit)({
  mut(c) := reader();
  a := World(load : i64(1));
  c.resume(&a);
  {
    b := World(load : i64(2));
    c.resume(&b);
  };
  d := World(load : i64(3));
  match(c.resume(&d), .Yielded(n) => println(&n), .Complete(_) => ());
});
export(main);
```

`yo check` accepts it, and the run prints a stale stack word:

```text
1480356136686488392
```

The parameter form, `r := first.get_load(); yield(i64(0)); yield(r.*);`, is accepted too, and under ASan:

```text
==1000796==ERROR: AddressSanitizer: SEGV on unknown address 0x01f08ecf7000 (pc 0x5555556cd1bc bp 0x7bfff3ffeda0 sp 0x7bfff3ffeaa0 T1)
==1000796==The signal is caused by a READ memory access.
```

`yield(first.get_load())` behind `Yield := &i64`, also named by the reader, is already E0923 (the yield's item-origin check), before and after this fix.

## Root cause

A call of a `-> &T` function is typed as its pointee, with its mode in a side table (decision 24; `projection_call_mode_of`, `src/evaluator/utils.yo`). The coroutine body check asked a value's ExprInfo type whether it holds a borrow (`_expr_holds_borrow`, `src/evaluator/builtins/gen.yo`), so `w.get_load()` read as an `i64`: `_carries_rho` and the binding's taint were false, and `r` was no ρ-binding. Before round 1, G6 caught the `yield` form by calling the `yield#` root a frame place (the wrong reason, `issues/fixed/2026-12-14-a-borrow-a-coroutine-yield-returns-is-called-a-borrow-of-the-frame.md`); once that was corrected nothing caught it.

## Fix

`_expr_holds_borrow` answers yes for a projection call (`projection_call_mode_of`, which also covers a `yield` at a reference resume type), so the result carries ρ when the call reads a ρ-value, as any other borrow-holding call result does. This also closes the crossing-operand form `combine(first.get_load(), yield(i64(0)))`.

## Tests

`tests/coroutines.test.yo`, "a reference a projection call returns from the argument lives for one resume (C16, E0942)" (the `&` parameter form, the `yield` form and the crossing operand, all accepted before the fix; the `&mut` form, which C6 already rejected as a reborrow through a `&mut` binding of the frame), and the positive "a projection call's result read before the next yield". Corpus rows `coro-arg-projection-across-yield`, `coro-arg-mut-projection-across-yield`, `coro-yield-arg-projection-across-yield`, `coro-yield-arg-mut-projection-across-yield`, with their model rows and C16 ablations (each reads a dangling reference with C16 off). A projection call read as its place's value is a copy (decision 24) and carries nothing: `(n : i64) = first.load_ref()`, an `i64` parameter, an `i64` item (`_projection_copied`; the test "a projection call read as a value is a copy that may cross a yield").
