# A coroutine with a `completes` clause never drops a temporary of a returned value

**Severity:** S2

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
