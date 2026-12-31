# Another name of `Box` gives a type whose `.*` calls itself without end

**Severity:** S1: a program without `unsafe` that `yo check` accepts dies with a stack overflow.
**Status:** fixed in v0.2.99. The released v0.2.97 has it (checked: `yo check` passes, the program ends with rc=139).

```yo
{ println } :: import("std/fmt");
B :: Box;
main :: (fn() -> unit)({
  b := B(i32).new(i32(5));
  println(&b.*);
});
export(main);
```

```text
AddressSanitizer: stack-overflow
```

The same with `Hold :: (fn(comptime(F) : (fn(comptime(T) : ?Sized) -> comptime(Type))) -> comptime(Type))(struct(v : F(i32)))`
and `Hold(Box)`. Another name of `UnsafeCell` is refused where the type is right: `get()` on it is E0921 ("a `&T` parameter has no
stable address"). With another name of `Rc` or `Arc` the programs tried were right.

## Root cause

The compiler tells the instances of eight prelude types by the name they are stamped with (`Box(i32)`: `is_boxed_type`,
`unique_box_payload_type`, `unsafe_cell_payload_type`, …, `src/types/guards.yo`). `evaluate_comptime_fn_call`
(`src/evaluator/calls/comptime-fn.yo`) took that name from the callee's text. Under another name the type was a plain struct,
`b.*` was no dereference of a box, and the method `deref` of `Box`, whose body is `self.*.*`, was called for its own body.

## Fix

The name is that of the prelude's function with the same id (`_marked_constructor_name`), whatever the callee is called.

## Test

`tests/constructor-other-names.test.yo`.
