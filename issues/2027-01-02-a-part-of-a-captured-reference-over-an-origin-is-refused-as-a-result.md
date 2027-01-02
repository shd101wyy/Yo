# A part of a captured `&(T, q)` is refused as the result of a closure or an `io.async` body

**Severity:** S3 (a right program is refused)

**Found:** 2027-01-02 by the second reader of the borrow checker, on af7f3143c6 (the sum of v0.2.100). With `YO_BORROW_FACTS=pass` it is accepted; by
default both checkers decide, and the tree checker refuses it. v0.2.99 refuses it with the same message.

## Reproducer

```yo
{ println } :: import("std/fmt");
OI :: Option(&i32);
rr :: (fn(generic(q : Origin), b : &(Box(i32), q)) -> Impl(Fn() -> Option(&(i32, q))))({ b }() => Option(&i32).Some(&b.*.*));
main :: (fn() -> unit)({
  x := Box.new(i32(0));
  f := rr(&x);
  match(f(), .Some(p) => println(p), .None => ());
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `b.*`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
 --> or_closure.yo:3:111
  |
3 | rr :: (fn(generic(q : Origin), b : &(Box(i32), q)) -> Impl(Fn() -> Option(&(i32, q))))({ b }() => Option(&i32).Some(&b.*.*));
  |                                                                                                               ^
help: build the result over a parameter's place, or return an owned value
```

Expected: `0`. The capture `b` is a reference of the origin `q`, so the place `b.*.*` is in `q` and not in the closure.

The same with an `io.async` body, and with a field in place of the box:

```yo ignore
rr :: (fn(generic(q : Origin), b : &(Box(i32), q), io : Io) -> Impl(Future(Option(&(i32, q)))))(io.async({ b }(io : Io) => Option(&i32).Some(&b.*.*)));
rr :: (fn(generic(q : Origin), b : &(S, q), io : Io) -> Impl(Future(Option(&(i32, q)))))(io.async({ b }(io : Io) => Option(&i32).Some(&b.n)));
```

Accepted by both: a plain function with the body `Option(&i32).Some(&b.*.*)`, where `b` is a parameter.

With `.Some(…)` in place of `Option(&i32).Some(…)` in the closure, both modes refuse it, with E0923: "Cannot return `b.*` from this closure: it is reached
through a capture, and the result of a closure with a reference parameter points into what its parameters refer to". This closure has no
reference parameter, so the reason does not fit it. That refusal is not the tree checker's alone, and stays when it is removed.

## What to write instead

Return a copy or a clone of the part, or compute the reference outside and capture it: not tried.
