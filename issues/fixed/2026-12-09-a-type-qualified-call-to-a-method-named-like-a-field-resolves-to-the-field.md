# A type-qualified call to a method that shares its name with a field resolves to the field

**Severity:** S2: a valid program that calls `Type.method(&value)` fails to compile with a C error when the struct also has a field named `method`. The receiver form `value.method()` works.

**Status: FIXED** in v0.2.99 (2026-12-31). **Found**: 2026-12-09 by ZIG_STYLE_ALLOCATORS C0 (lane v87-c0). A `GlobalAlloc` example had a counter field `live` and a method `live`, and called it as `LiveCount.live(addr_of(global_allocator))`. The v0.2.85 seed shows the same failure, so this was not introduced by that lane.

## Symptom

```yo
{ println } :: import("std/fmt");
Counter :: struct(count : usize);
impl(Counter, count : (fn(self : &Self) -> usize)(self.count));
show :: (fn(c : Counter) -> unit)({
  n := Counter.count(&c);
  println(`count ${n}`);
});
main :: (fn() -> unit)(show(Counter(count : usize(3))));
export(main);
```

`yo compile main.yo` passes type checking, but the generated C calls the method with no arguments:

```text
main.c:2336:36: error: too few arguments to function call, single argument '__yo_v_self' was not specified
yo: error: compile: C compiler failed (exit 1) on main.c
```

When the receiver is a compile-time constant, the interpolation also prints `0` instead of `3`, which means the value was folded at compile time. `f := Counter.count; f(&c)` is rejected with E0606 "f is not callable: it has type usize". Renaming the method fixes the program, and so does calling it as `c.count()`.

## Reproducer

Save the program above as `tmp/fixme.yo` and run `yo compile tmp/fixme.yo`.

## Root cause

`src/evaluator/exprs/property-access.yo` handles `StructType.name` in its "TypeVal + Struct or Union" branch. That branch searches the struct's `field_labels` first. On a hit, it returns an `ExprInfo` whose type is the field's type and whose value is an `UnknownVal` of that type. Impl members are looked up only after that. The fallthrough order is the generic-impl registry, then the call-time method dispatch.

So `Counter.count` evaluates to "an unknown `usize`", and the call built on it loses its arguments. Codegen then finds the method by name and emits it with an empty argument list.

A type-level field projection has no meaning here: no expression reads a field from a type. When both a field and an impl member have the name, the impl member should win, as it already does for `value.name(...)`.

## Fix (v0.2.99)

The branch asks the impls first, the generic registry and the concrete one, and a field answers only when it has a value of its own (`tag :: "counter"`, a constant of the type). A name that is a field and nothing else is E0406: a type has no such member, and `f := Counter.count` was an unknown `usize` before. The same holds for a generic type, a trait's method, a constant named like a field and a union.

**Test.** `tests/member-named-like-a-field.test.yo`.
