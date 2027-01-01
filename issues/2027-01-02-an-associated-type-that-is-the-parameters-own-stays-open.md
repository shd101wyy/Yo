# An associated type `T.Out` of a generic impl stays open when it is read from an instance

**Severity:** S2: a valid program is refused, one form of it with an internal compiler error.

**Status:** OPEN. Found 2027-01-02 beside the members of a bound. v0.2.98 prints 8 for the program below, which is wrong; v0.2.100 refuses it.

```yo
{ println } :: import("std/fmt");
Shape :: trait(Out : Type);
Dog :: struct(a : i32);
impl(Dog, Shape(Out : u8));
Pen :: (fn(comptime(T) : Type) -> comptime(Type))(struct(held : T));
impl(generic(T : Type), where(T <: Shape), Pen(T), Shape(Out : T.Out));
main :: (fn() -> unit)(println(`${size_of(Pen(Dog).Out)}`));
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: form: the body is open
```

It should print 1. `Pen(Dog).Out(1)` is `evaluate_function_call: TypeVal SomeT callee without FnTrait (Phase 4)`.

**Workaround:** name `Dog.Out`.

## Cause

Not examined. The impl keeps `T.Out` as a type variable of its own, which the instance's `T` does not solve.
