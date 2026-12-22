# A constructor over `Origin` that returns no type of its own keeps its parameter's name

**Severity:** S2 — a valid signature is refused, and the diagnostic names an origin the signature does not spell. A type that names the wrong parameter is accepted when the names happen to collide.

- Filed: 2026-12-22, found while fixing GitHub #2404. Fixed on the same branch.

## Reproducer

```yo
RefOf :: (fn(comptime(p) : Origin) -> comptime(Type))(&mut(i32, p));
snd :: (fn(a : &mut i32, b : &mut i32) -> RefOf(b))(&mut b.*);
```

```text
error[E0923]: This projection's result is declared `&(T, p)`, and this place is reached from `b`, which that origin does not name: a result points only into the places its origin lists.
```

`RefOf(b)` read as `&mut(i32, p)`. With the parameter named `a`, `RefOf(b)` read as `&mut(i32, a)`, so a body that returned `a` was accepted. The caller froze `a` as well, so no use after free followed.

## Root cause

`_type_origin_names_into` (`src/evaluator/types/function.yo`) reads an origin parameter by its name. A type the constructor declares needs that: a `struct(r : &(T, p))` field keeps the name `p`, and each instance maps it to its type argument. A reference, a tuple or an instantiation of another constructor (`Option(&(T, p))`) has no type arguments of this constructor, so nothing maps the name back. The constructor memo, which compares types with origins erased, then served the first call's result to every later one, and `_restamp_instance_origins` overwrote the type arguments of an `Option(...)` result with the origin itself.

## Fix

`evaluate_comptime_fn_call` (`src/evaluator/calls/comptime-fn.yo`):

- A result that is no type of the constructor's own (`_ctor_result_is_own`) is evaluated again with the origin parameters bound to the call's arguments (`EvalContext.origin_arguments_bound`).
- A memo hit on such a result is served only when both calls spell the same origins, and is never restamped.

## Test

`tests/origins/unsound/origin-constructor-result-*.yo`.
