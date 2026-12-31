# A function cannot return what the call of its own `FnMut` gives

**Severity:** S2: a right program is refused.

## Reproducer

```yo
{ println } :: import("std/fmt");
call :: (fn(f : Impl(FnMut(k : i32) -> Impl(Future(i32)))) -> Impl(Future(i32)))({
  mut(g) := f;
  g(i32(3))
});
main :: (fn(io : Io) -> unit)({
  n := io.await(call((k : i32) => io.async({ k }(_e : Io) => (k + i32(1)))));
  println(`${n}`);
});
export(main);
```

`yo check` refused it with E0912, "the origin names a local of this function".

## Cause

A call of an `FnMut` lent the closure to its result (`_closure_receiver`, `src/evaluator/loans/derive.yo`), so the result
pointed at the local `g`. The loan guarded two results made from one `&mut` capture; the closure literal is refused for
that itself (E0912, E0923).

## Fix

A call lends neither an `Fn` nor an `FnMut` to its result. The result still holds what the closure holds. Programs:
`tests/origins/facts/review/closure-call-*.yo`.
