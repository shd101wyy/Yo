# A generic closure literal lent to an `Impl(Fn(generic(T : Type), …))` parameter is invalid C

**Severity:** S2. `yo check` accepts the program and the C compiler refuses it.

- Filed: 2026-12-28 (v0.2.96, lane future-param). Not a regression: the v0.2.95 candidate and a build of `17a646fd6c` do the same.
- Component: `src/codegen/exprs/closures.yo` (the call of a closure value).

## Reproducer

`issues/repros/2026-12-28-a-generic-closure-literal-lent-to-an-impl-fn-parameter-is-invalid-c.yo`:

```yo
{ println } :: import("std/fmt");
_call :: (fn(f : &Impl(Fn(generic(T : Type), x : T) -> T)) -> i32)(f.*(i32(3)));
main :: (fn(io : Io) -> unit)({
  println(`${_call(&((generic(T : Type), x : T) => x))}`);
});
export(main);
```

```text
error: incompatible integer to pointer conversion passing 'int' to parameter of type 'void *' [-Wint-conversion]
```

## Root cause

Not traced. The call `f.*(i32(3))` passes an `int` where the emitted closure function takes `void *`: the closure is emitted once,
at its unresolved `T`, instead of at the `T` of the call.

## Fix

Emit the closure at the types of each call, as a generic function is, or refuse the literal in such a parameter.
