# A scoped handle bound in a nested block is an internal compiler error

**Severity:** S2. A valid program does not compile. A `ScopedJoinHandle` bound inside a nested block of an `io.async` body (a `{ … }` block, a `while` body, a `cond` or `match` arm) and joined there is rejected with an internal compiler error (E1301). The same code at the top level of the body compiles. No safe workaround exists short of moving every `io.spawn_scoped` to the body's top level, so a scoped child cannot be started in a loop.

Found by the v0.2.85 AFA-6 lane (plans/backlog/ALLOCATION_FREE_ASYNC.md) while writing a loop test for scoped children. Fixed in the same PR.

## Reproducer

```yo
import("std/async");
_one :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(io.async({ n }(e : Io) => n));
_v :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((e : Io) => {
    (mut(acc) : i32) = i32(0);
    {
      h := e.spawn_scoped(_one(i32(1), e));
      _r := e.await(h.join(e));
    };
    acc
  })
);
main :: (fn(io : Io) -> unit)({
  _a := io.await(_v(io));
});
export(main);
```

`yo compile tmp/fixme.yo --skip-c-compiler` on develop `d4141d336`:

```text
error[E1301]: internal compiler error: a drop of a value that holds a scoped task's handle reached codegen outside the abort walk (the evaluator requires it to be joined)
help: run `yo explain E1301` for more information
```

`yo check` passes, so the failure only shows up in codegen. A `while` body or a `cond` arm in place of the bare block fails the same way.

## Root cause

The M3 driver in `src/evaluator/exprs/begin.yo` synthesizes a `__yo_drop` for every owning local a block consumes. It attaches the drop to the returns and loop exits that come before the move, which is where D3 reports an unjoined handle. It also adds the drop to the block's effect-escape list (`consumed_variable_drop_expressions`). Codegen emits that list at each effect-escape check inside the block (`generate_consumed_var_drops_for_escape`). For `h`, which the join consumes, it therefore emitted `__yo_drop(h)`. `generate_drop` rejects a drop of a value that holds a scoped handle, because only the abort walk may drop one (the AFA-4c ruling, rule 4). The body's own top-level block did not hit this in any case tried, and every nested block did. The lane did not trace why.

The escape drop is never needed. `io.spawn_scoped` is written only in a body whose row is `Io` and that catches no unwind (D5), so no effect escape leaves a frame that holds a handle. The fix is `_push_escape_drop`: the three places that record a consumed capture, local or parameter for the escape path skip a variable whose type holds a scoped handle. The returns and loop exits still get the drop, so D3 still reports a handle that is not joined there.

## Test

`tests/async/scoped-child.test.yo`: "a scoped child bound in a nested block, a loop body or a cond arm is joined there". Before the fix the batch hits the internal error above; after it the test passes.
