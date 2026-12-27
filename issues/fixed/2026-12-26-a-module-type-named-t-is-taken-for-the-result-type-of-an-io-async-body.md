# In a module that declares a type named `T`, `return(io.await(f) + 1)` in an `io.async` body is E0601

**Severity:** S2

**Status:** fixed (v0.2.96).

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

## Fix

Not about `io.async`: a local `R :: struct(...)` beside a method with a `generic(R : Type)` failed the same way. The expected type of the
`return` is the callee's type variable, not solved yet. Its value was looked up in the caller's environment by its name and the index of
the frame that declares it (`_def_frame_confirms_binding`, `src/types/env-lookup.yo`), and an index means nothing in another function's
environment: there it was the module's frame, or the body's block, with the program's own `T`.

A name that the program defines (`T :: ...`, or taken from an import) is now marked as a definition (`is_definition` in `src/env.yo`), and
no type variable resolves to one or overwrites one. Tests: `tests/type-variable-named-like-a-definition.test.yo`.
