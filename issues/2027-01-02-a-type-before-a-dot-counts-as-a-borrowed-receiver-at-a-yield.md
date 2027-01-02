# A type before a dot counts as a borrowed receiver at a `yield`

**Severity:** S3 (a right program is refused, and the message names the way round it)

`Cell(&String).new(yield(i32(1)))` in a coroutine is E0942, though `Cell(&String)` is a type and lends nothing.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
mk :: (fn() -> Impl(Coroutine(&String)(Yield :: i32, Return :: unit)))(
  coro((first : &String) => {
    c := Cell(&String).new(yield(i32(1)));
    println(c.get());
  })
);
main :: (fn() -> unit)({
  mut(c) := mk();
  s := `text`;
  match(c.resume(&s), .Yielded(_) => (), .Complete(_) => ());
});
export(main);
```

```
error[E0942]: `Cell` is borrowed across this `yield` as the receiver of `new`: a method's receiver is borrowed before its arguments are evaluated, and a suspended coroutine cannot hold a borrow of its own frame.
```

**Cause:** the check of a method call's arguments asks whether the call has the form `x.m(…)` and not whether `x` is a value. A call through a type has no receiver.

**Way round it:** bind the value first, `v := yield(i32(1)); c := Cell(&String).new(v);`.
