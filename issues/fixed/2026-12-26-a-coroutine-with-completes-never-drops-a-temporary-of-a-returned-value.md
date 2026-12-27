# A coroutine with a `completes` clause never drops a temporary of a returned value

**Severity:** S1: a use after free in safe code when the coroutine returns an owned local (found while fixing); a leak in the reported form.

**Status:** fixed (v0.2.96).

On v0.2.94 and on the branch that joins v0.2.95.

```yo
{ println } :: import("std/fmt");
Tm :: struct(n : i32, s : Rc(i32));
impl(
  Tm,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      v := self.s.*;
      println(`-${v}`);
    })
  )
);
mk :: (fn(n : i32) -> Tm)(Tm(n : n, s : Rc(i32).new(n)));
val :: (fn(t : &Tm) -> i32)(t.n);
st :: (fn(ensures(completes(g, (a, r) => (r > i32(0))))) -> (g : Impl(Coroutine(i32)(Yield := i32, Return := i32))))(
  coro({}(first : i32) => {
    next := yield(i32(5));
    if(next == i32(1), return(val(&mk(i32(2)))));
    first
  })
);
main :: (fn() -> unit)({
  mut(c) := st();
  _a := c.resume(i32(10));
  match(c.resume(i32(1)), .Yielded(n) => println(`y${n}`), .Complete(v) => println(`c${v}`));
});
export(main);
```

It prints `c2` and no `-2`: the drop does not run, and the leak checker reports the `Rc`. Without the `completes` clause it prints `-2` first.

## Cause

The check rewrites `return(x)` to `ret := x; return({ <checks>; ret })`. The drop of `x`'s temporary is emitted at the end of the block
that holds the `return`, after the C `return`, where it never runs, and the exit's own drops leave it out. The clause is also checked
while the temporary is alive.

## Fix

The synthesized `return` stood at the source `return`'s own token, before every token of `x`. An exit decides by position what it drops
(`_keep_pending_drop`): a temporary initialized after the exit is not there yet, and a move after it has not happened. So the
temporary was left out. The other half was worse and not in the report: with `return(t)` for an owned local `t`, the move of `t` into
`ret` also stood after the exit, and `t` was dropped with the frame while the caller held it: a use after free, seen with AddressSanitizer
(`tests/contracts-exit-after-drops.test.yo`, "a local a coroutine returns").

The `return` now stands just past `x` (`_completion_stmts` in `src/evaluator/builtins/gen.yo`, `token_after`), where `try` puts its own.
The drops run there, before the checks.

The use after free needs no written `return`: a body that ends in `cond((next == i32(1)) => s, true => other)` gives the
local `s` away through the same synthesized one. The test has that shape too.
