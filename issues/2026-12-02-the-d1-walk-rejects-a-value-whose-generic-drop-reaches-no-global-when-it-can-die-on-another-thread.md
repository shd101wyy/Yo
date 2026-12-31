# Rule D1 rejects a value whose generic `Drop` impl reaches no global when the value can die on another thread

**Severity:** S3: over-rejection, not unsound. A thread closure that can drop a value whose `Drop` impl is generic and defined outside std is rejected with E0602, even when that `drop` reaches no module-level global. The rejection is conservative and sound. `tests/parallelism-soundness.test.yo` pins the rejection. To work around it, claim `Send` for the type, make the `Drop` impl concrete for the instantiation, or keep the value on the spawning thread.

**Status:** OPEN. The conservative rejection was chosen when A41 was fixed (`issues/fixed/2026-11-11-the-d1-thread-reach-walk-does-not-see-drop-so-a-value-dropped-on-another-thread-races-on-a-global.md`, branch `v0283/d1-thread-reach`). Making the walk precise here is follow-up work. Since v0.2.93 (VERDICTS-112 Generation A) the type's author can vouch for its `drop` with a written claim, `unsafe(impl(generic(T : Type), where(T <: Send), W(T), Send()))`, and the diagnostic names it; the reproducer, which writes none, is still rejected, so this stays open.

**Found:** 2026-12-02, while closing A41.

## Reproducer

`issues/repros/2026-12-02-the-d1-walk-rejects-a-value-whose-generic-drop-reaches-no-global-when-it-can-die-on-another-thread.yo`:

```yo
{ Thread } :: import("std/thread");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  W(T),
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      _ := self.v;
    })
  )
);
main :: (fn() -> unit)({
  w := W(i64)(v : i64(1));
  t := Thread(unit).spawn({ w }(io : Io) => {
    _ := w.v;
    ()
  });
  t.join();
});
export(main);
```

`yo check <repro> --std-path ./std` with the stage-1 binary of `v0283/d1-thread-reach` prints:

```text
error[E0602]: This closure runs on another thread (it is bound to a Send closure type) but drops a value of type W(i64), and the `drop` of its `Drop` impl (which runs wherever such a value dies) is generic and has not been evaluated for this type, so rule D1 cannot see what it reaches — a value whose generic `Drop` impl is defined outside std may not die on another thread.
   --> issues/repros/2026-12-02-the-d1-walk-rejects-a-value-whose-generic-drop-reaches-no-global-when-it-can-die-on-another-thread.yo:16:42
   |
16 |   t := Thread(unit).spawn({ w }(io : Io) => {
   |                                          ^^
```

The `drop` touches only its own field, so the program should be accepted.

## Cause

The D1 walk (`function_reaches_non_send_global` in `src/evaluator/effects/mutation-summary.yo`) runs during evaluation. It counts a destructor by finding the `drop` of each `Drop` type a walked body owns (`nominal_drop_function` in `src/evaluator/values/impl.yo`) and walking it as a callee. Codegen's drop glue (`__yo_drop_glue`, `(Self <: Drop).drop(self)`) is the only place that specializes a generic impl's `drop` for a concrete type, and that happens after evaluation. When the walk reaches a generic `drop`, its body has no `ExprInfo` and no reach memo, so its reach cannot be judged. `_gr_drop_target_reach` returns the conservative hit quoted above. The walk cannot specialize the body itself, because it has an `Environment` and an `ExprInfoTable` but no `EvalContext`.

## Fix direction

Specialize the generic `drop` for the instantiation when the walk needs it, then walk the specialized body like any other callee. There are two ways to do that:

1. Pass an `EvalContext` into the walk. Its entry point `validate_send_closure_global_reach` (`src/evaluator/utils/closure.yo`) already takes `ctx : &EvalContext`, and so does the Send-`Dyn` check. Have `_gr_drop_target_reach` request the specialization the same way a call `(Self <: Drop).drop(x)` would. The specialization must not be memoized with a verdict taken before it existed (compare the `drops` flag on `_GrMemo`).
2. Specialize eagerly: when a type with a generic `Drop` impl is instantiated in a module that is evaluated anyway, evaluate its `drop` for that instantiation, so that the walk finds an `ExprInfo`. This costs evaluation for every such type, not only the ones that cross threads.

The fix's test turns the reproducer into a positive case in `tests/parallelism-soundness.test.yo`, next to a negative case whose generic `drop` writes a global and is still rejected.
