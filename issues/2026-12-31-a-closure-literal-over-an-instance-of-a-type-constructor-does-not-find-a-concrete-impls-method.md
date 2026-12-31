# A function literal at a generic slot does not find the method of an impl for one instance

**Severity:** S3 (E0610 on a valid program; an impl for every instance is found)

```yo
{ println } :: import("std/fmt");
Tag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : i32, t : Option(T)));
Nm :: trait(nm : (fn(self : &Self) -> i32));
impl(Tag(i32), Nm(nm : ((self) -> i32(32))));
ap :: (fn(generic(A : Type), s : A, f : Impl(Fn(v : &Tag(A)) -> i32)) -> i32)({
  t := Tag(A)(n : i32(2), t : .Some(s));
  f(&t)
});
main :: (fn() -> unit)({
  println(ap(i32(1), v => v.nm()));
});
export(main);
```

```
error[E0610]: No method "nm" on Tag(A): the type has no field or method with that name.
Receiver slot types probed: &Tag(A), &&Tag(A), &mut &Tag(A), Tag(A), &mut Tag(A).
```

`(v : &Tag(i32)) => v.nm()` gives the same error. With `impl(generic(T : Type), Tag(T), Nm(...))` in the place of
the concrete impl the program is right, and so are the fields of `v` (their types are the instance's).

## Cause

`_fv_refine_closure_expected` (`src/evaluator/calls/function.yo`) gives the literal its expected type by substitution:
`Tag(A)` with `A := i32` has the fields of `Tag(i32)` but keeps the id and the name of the struct that
`Tag(A)` made, and a concrete impl is found by the struct's id. A call's result has the same need and is evaluated
again from its type expression in the call's environment (`_rre_reevaluate_signature_type`).

## Direction

Evaluate the parameter's type expression again under the binders that the other arguments fix, as for the result.
Found while the neighbours of `fixed/2026-12-25-a-closure-parameter-over-a-phantom-type-variable-emits-c-that-does-not-compile.md` were tried; it is older than that repair.
