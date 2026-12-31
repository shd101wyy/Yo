# A discarded owned value, or the cell behind a borrow, in a task that suspends is never dropped

**Severity:** S2 — a leak in a valid program, one per turn when the discard is in a loop. No diagnostic.

**Fixed:** v0.2.94. **Found:** 2026-12-24 by the `ir-records` lane: `YO_CHECK_RECORDS` lists the drop the emitter
leaves out. Reproduced at `54e6b7555f` under ASan with leak detection.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ yield_now } :: import("std/async/waker");
D :: struct(s : String);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println(`drop ${self.s}`))));
make :: (fn(n : i32, io : Io) -> Impl(Future(D)))(
  io.async({ n }(e : Io) => {
    e.await(yield_now(e));
    D(s : `s${n}`)
  })
);
f :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((e : Io) => {
    mut(i) := i32(0);
    while(i < i32(2), i = (i + i32(1)), {
      _ := e.await(make(i, e));
    });
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(f(io));
  println("end");
});
export(main);
```

Expected `drop s0`, `drop s1`, `end`. Neither is printed and both strings leak.

| Where `_ := <owned value>` stands, in a task with an await | Result |
| --- | --- |
| in a nested block, an `if` arm or a loop body | leaks |
| at the body's top level, and a later `return` or a failing `try` leaves the body | leaks |
| at the body's top level, and the body runs to its end | dropped, at the end |
| the same with a name (`_a := …`) | dropped |
| in a task with no await, or in a plain function | dropped |
| anywhere, and the task is aborted before the binding runs | `Drop` runs on an empty value (`drop ` is printed) |

A borrow that goes through an `Rc` leaks too, and discards nothing: `r := &h.*.s` with `h : Rc(D)` keeps the cell alive with a
hidden second handle (the pin), which is not released in a loop body, nor when a later `return` leaves the task. The cell and
its value leak.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ yield_now } :: import("std/async/waker");
D :: struct(s : String);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println(`drop ${self.s}`))));
f :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((e : Io) => {
    mut(i) := i32(0);
    while(i < i32(2), i = (i + i32(1)), {
      h := Rc.new(D(s : `p${i}`));
      r := &h.*.s;
      println(r);
      e.await(yield_now(e));
    });
  })
);
main :: (fn(io : Io) -> unit)(io.await(f(io)));
export(main);
```

The compiler's own tasks have the shape: `src/fetch.yo` :934, `src/install-command.yo` :471, :532 and :700,
`src/build-runner.yo` :410.

## Cause

The evaluator bound both hidden locals under a minted temporary's name (`generate_new_temp_variable_name`,
`src/evaluator/exprs/initialization-assignment.yo`), and the emitter tells a temporary from a local by its name:

- the drop emitters leave out the drop of a temporary that the C does not declare (`_emit_one_deferred_drop`,
  `src/codegen/exprs/begin.yo`; `generate_deferred_drop_expressions`, `src/codegen/exprs/drop-dup.yo`; `_keep_pending_drop`,
  `src/codegen/exprs/return.yo`; the loop's flush, `src/codegen/exprs/while-loop.yo`). In a state machine these locals are
  frame slots, so the C has `sm->var_<name> = …` and no declaration;
- only a named local's slot has the flag that says it is empty (`sm_move_flag_of`), so an abort dropped an empty slot.

## Fix

The two are locals that the program does not name, and have a name of their own shape (`hidden_local_name`, `src/utils.yo`):
`__yo_discard_<digits>` and `__yo_pin_<digits>`. Every rule for named locals then holds for them. The stores into a pin's
slot clear its flag, as the other stores into a slot do (`_generate_inout_local_binding`,
`src/codegen/exprs/init-assignment.yo`).

A discard can hold a borrow or a scoped task's handle, and the messages of E0911 and E0938 printed the temporary's name. They
write `_` now (`binding_name_text`, `src/evaluator/utils.yo`), and their help asks for no method call on a value without a name.

Tests: `tests/async/hidden-local-drops.test.yo`; the CLI cases `check-a-message-writes-a-discard-as-an-underscore` and
`lsp-completion-hides-the-hidden-locals`.
