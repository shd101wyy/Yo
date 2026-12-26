# In a module that declares a type named `T`, `return(io.await(f) + 1)` in an `io.async` body is E0601

**Severity:** S2

A right program is refused. On v0.2.94 and on the branch that joins v0.2.95.

```yo
{ println } :: import("std/fmt");
T :: struct(n : i32);
three :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(3)));
main :: (fn(io : Io) -> unit)({
  t := io.async((io : Io) => {
    if(true, return(io.await(three(io)) + i32(1)));
    i32(2)
  });
  r := io.await(t);
  println(`r${r}`);
});
export(main);
```

`error[E0601]: Cannot unify incompatible types: "i32" and "T"`, at the `+`. With the struct named anything else the program runs. So it does
with `return(i32(1))`, and with the sum as the body's tail.

## Cause

Not traced. The result type of the body is not known yet at the `return`, so its expected type is still a type variable named `T`, probably a
binder of the prelude's, and it is looked up by name in the caller's module. The same family as #2773.
