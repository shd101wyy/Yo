# An operand evaluated before a `yield` in a later operand is read uninitialized after the resume

**Severity:** S1 — accepted programs compute with a value the step never stored (a wrong result; for a pointer-typed operand, a wild read).

Found on `v0289/coro` (2026-12-14, round 2 of the C-1 review) while testing that a projection call read as a value may be passed by value before a later `yield`. Measured with the round-2 stage 1 (`v89-coro-logs/r2-s1.yo`, built from `a26c96646`) and the round-1 stage 1 (`fx-s1.yo`, `53a7db573`): the same results.

## Symptom

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
World :: struct(tick : u64, load : i64);
impl(
  World,
  load_ref : (fn(self : &World) -> &i64)(&self.load),
  load_val : (fn(self : &World) -> i64)(self.load)
);
add_copy :: (fn(a : i64, b : i64) -> i64)(a + b);
field_op :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    w := World(tick : u64(0), load : first);
    add_copy(w.load, yield(i64(0)))
  })
);
call_op :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    w := World(tick : u64(0), load : first);
    add_copy(w.load_val(), yield(i64(0)))
  })
);
proj_op :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    w := World(tick : u64(0), load : first);
    add_copy(w.load_ref(), yield(i64(0)))
  })
);
main :: (fn() -> unit)({
  mut(a) := field_op();
  a.resume(i64(3));
  match(a.resume(i64(4)), .Yielded(_) => (), .Complete(r) => println(`field ${r}`));
  mut(b) := call_op();
  b.resume(i64(3));
  match(b.resume(i64(4)), .Yielded(_) => (), .Complete(r) => println(`call ${r}`));
  mut(c) := proj_op();
  c.resume(i64(3));
  match(c.resume(i64(4)), .Yielded(_) => (), .Complete(r) => println(`proj ${r}`));
});
export(main);
```

Each should print 7 (3 + 4); under `--sanitize address` (clang) each prints 4:

```text
field 4
call 4
proj 4
```

The emitted step stores the first operand in a C local before the `yield` returns and reads that C local after the resume jumps back in (`goto __yo_resume_1` past its initialization):

```c
  int64_t _file____home_temp_94658409694120212370 = __yo_v_w.__yo_v_load;
  *__yo_item = 0LL;
  sm->__yo_fs = 1;  // yield: the next step resumes in state 1
  return __YO_STEP_PENDING;
  __yo_resume_1: ;
  int64_t _file____home_temp_150597822826064851140 = yo_id_15747378120158756969000000((int64_t)(_file____home_temp_94658409694120212370), (int64_t)(__yo_arg));
```

The `io.async` twin (`add_copy(<operand>, io.await(seven(io)))`) prints 7 for the field and the call operand, and **4 for the projection call** (`w.load_ref()`): that half is not `coro`-specific.

## Root cause (read, not yet fixed)

Two gaps, both in the operand holds that keep a value evaluated before a later operand's suspension (`issues/fixed/2026-10-25-an-operand-before-an-await-in-a-later-operand-is-read-after-the-resume.md`, `issues/fixed/an-earlier-argument-read-after-an-await-in-a-later-argument-is-stale.md`):

1. `sequence_operand` (`src/codegen/exprs/other-fn-call.yo`) returns early for a code that is "settled", which includes a temp the operand's own generation declared, before it asks whether a later operand suspends. Inside a state machine such a temp is a C local, which does not survive the suspension. In an `io.async` body the suspension analysis captures the argument's temp (`_capture_argument_temp`, `src/evaluator/shared/suspension-analysis.yo`), the frame keeps it (`frame_variables`) and the temp's declaration stores it (`_store_temp_var_to_state_machine_if_needed`), so the field and call operands survive; a `gen`/`coro` frame keeps only `frame_cross_boundary`'s ids (`src/codegen/exprs/gen.yo`), which do not include the argument temp, so the temp stays a C local.
2. A projection call's temp (decision 24: a `-> &T` call read as its place's value) is declared without `_store_temp_var_to_state_machine_if_needed`, so where the frame does keep it (`proj_op` at a reference resume type, and the `io.async` twin) the read after the resume finds a slot nobody wrote.

## Fix

Open. The fix is in codegen: hold every non-constant operand a later operand's suspension separates from its call (the slot `collect_operand_holds` already lays out for it), including a temp the operand declared, and store a projection call's temp where the frame keeps it. A test in `tests/coroutines.test.yo` (the three operands above) and its `io.async` twin in `tests/async-await.test.yo` land with it.
