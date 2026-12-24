# A discarded owned value in a task that suspends is never dropped

**Severity:** S2 — a leak in a valid program, one per turn when the discard is in a loop. No diagnostic.

**Status:** open. **Found:** 2026-12-24 by the `ir-records` lane: `YO_CHECK_RECORDS` lists the drop the emitter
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

The compiler's own tasks have the shape: `src/fetch.yo` :934, `src/install-command.yo` :471, :532 and :700,
`src/build-runner.yo` :410.

## Cause

`_` in `_ := v` is renamed to a minted temporary name (`generate_new_temp_variable_name`,
`src/evaluator/exprs/initialization-assignment.yo` :3662) and its drop is scheduled as for any local. In a state
machine the binding is a frame slot, so the C has `sm->var_<name> = …` and no declaration of `<name>`. The drop
emitters leave out the drop of every minted name that the C does not declare (`_emit_one_deferred_drop`,
`src/codegen/exprs/begin.yo`; `generate_deferred_drop_expressions`, `src/codegen/exprs/drop-dup.yo`;
`_keep_pending_drop`, `src/codegen/exprs/return.yo`; the loop's flush, `src/codegen/exprs/while-loop.yo`). The gate
is right for a temporary that never got a value, and wrong for this one, which is in the frame. A state-machine
variable has to count as declared there.
