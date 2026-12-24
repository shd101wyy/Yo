# An `ensures` at a `return` is checked before the drops of the body's locals run

**Severity:** S2 (a broken contract passes its check)
**Found:** 2026-12-24, fixing the double free under a run-time `ensures`

## Reproducer

```yo
{ println } :: import("std/fmt");
Reset :: struct(r : &mut i32);
impl(
  Reset,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.r.* = i32(0);
    })
  )
);
early :: (fn(a : &mut i32, k : i32, ensures(a.* > i32(0))) -> (r : i32))({
  _g := Reset(r : &mut a.*);
  if(k > i32(0), return(i32(1)));
  i32(2)
});
main :: (fn() -> unit)({
  mut(x) := i32(5);
  _ := early(&mut x, runtime(i32(1)));
  println(&x);
  y := early(&mut x, runtime(i32(0)));
  println(&y);
});
export(main);
```

```
0
ensures failed: (a.(*)) > i32(0)
```

The first call returns through `return` with `x == 0`: its contract is broken and the check passed. The second call takes the
plain tail and stops, as it should.

## Cause

`_checked_exit` (`src/evaluator/builtins/contracts.yo`) splices the check into the operand of the `return`:
`return({ (__yo_contract_ret_K : T) = v; <check>; __yo_contract_ret_K })`. The locals of the body are dropped after the
operand, so the check runs before their `Drop`s. At the tail the check stands after the body's block, whose locals are
dropped by then. `_g` also holds the exclusive borrow of what the clause reads.
