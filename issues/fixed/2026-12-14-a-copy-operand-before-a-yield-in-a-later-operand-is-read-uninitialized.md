# An operand evaluated before a `yield` in a later operand is read uninitialized after the resume

**Severity:** S1 — accepted programs compute with a value the step never stored (a wrong result; for a pointer-typed operand, a wild read).

**Status: FIXED** on `v0289/coro` (the coordinator's decision of 2026-12-14: fix it in C-1), before C-1 merged.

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

The `io.async` twin (`add_copy(<operand>, io.await(seven(io)))`) prints 7 for the field and the call operand, and **4 for the projection call** (`w.load_ref()`): that half is not `coro`-specific, and it predates this lane: the released `yo 0.2.88` (the seed, whose `src/` and `std/` equal `origin/develop`'s) prints 4 too, with the lane's std and with its own bundled std.

## Root cause

Two gaps in the operand holds that keep a value evaluated before a later operand's suspension (`issues/fixed/2026-10-25-an-operand-before-an-await-in-a-later-operand-is-read-after-the-resume.md`, `issues/fixed/an-earlier-argument-read-after-an-await-in-a-later-argument-is-stale.md`), on one code path shared by `io.async` and `gen`/`coro` steps:

1. `sequence_operand` (`src/codegen/exprs/other-fn-call.yo`) returned early for a "settled" code, which includes a temp the operand's own generation declared, before it asked whether a later operand suspends. Inside a state machine that temp is a C local, which the suspension does not let survive (the step returns, and the resume jumps past its initialization). An `io.async` body got away with it where the suspension analysis captured the argument's temp (`_capture_argument_temp`) and the frame kept it; a `gen`/`coro` frame keeps only `frame_cross_boundary`'s ids, so the field and call operands stayed C locals.
2. A temp read through its state-machine slot (`_sm_arg_temp_read`, `src/codegen/exprs/generation.yo`) assumed the generation that declared it had stored it there (`_store_temp_var_to_state_machine_if_needed`). A projection call's temp (decision 24: a `-> &T` call read as its place's value) is declared without that store, so where the frame does keep it (`proj_op`, and the `io.async` twin) the read after the resume found a slot nobody wrote.

## Fix

1. `sequence_operand` holds a settled temp in the frame slot `collect_operand_holds` laid out for it (every operand before a suspending one has one) when a later operand holds an `await` or a `yield` (`_hold_across_later_suspension`), as it already did for an unsettled operand. A literal or a compile-time value is still re-emitted.
2. `_sm_arg_temp_read` stores the temp's C local into its slot where it reads the slot, when the C local is in an open C scope (`scope_stack_contains` over `declared_scopes`). A generation that writes the temp straight into its slot declares no C local; the monotonic `declared_c_var_names` set still names it, and gating on that set emitted a read of an undeclared identifier in `tests/async-await.test.yo`.

## Tests

`tests/coroutines.test.yo`: "a copy before a yield in a later operand is held across it" (the three operands, the body's value and a binding's) and "a projection call read as a value is a copy that may cross a yield" (restored to `add_copy(w.load_ref(), yield(n).load)`); `tests/async/sm-shapes-4.test.yo`: "a copy before an await in a later operand is held across it" (the `io.async` twin). On the binary before the fix (`r2-s1.yo` of `cc39cabc9`) the first two fail ("a field", "3 + 5 + 2") and the third fails ("a projection call"); they pass after.
