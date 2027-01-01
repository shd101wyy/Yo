# An `impl` for a function type is not found

**Severity:** S2: a valid program is refused.

**Since:** v0.2.98 at the latest.

```yo
Call :: trait(go : (fn(self : &Self) -> i32));
Cb :: (fn(q : i32) -> i32);
cb :: (fn(q : i32) -> i32)(q);
impl(Cb, Call(go : (fn(self : &Self) -> i32)(i32(1))));
main :: (fn() -> unit)({
  (x : Cb) = cb;
  _ := x.go();
});
export(main);
```

```text
error[E0610]: No method "go" on fn(q : i32) -> i32: the type has no field or method with that name.
```

Under a bound (`go :: (fn(generic(T : Type), t : &T, where(T <: Call)) -> i32)(t.go())` with `go(&x)`) the error is E0602, "Type fn(q : i32) -> i32 does not implement required trait Call". The `impl` itself is accepted without a word. One for a generic type over the function type (`Held(Cb)`) is found.
