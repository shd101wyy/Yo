# A `Dyn` over a generic impl dereferences a reference that came through the type variable

**Severity:** S2 (a program v0.2.96 runs does not build, or passes a wild pointer)

Found on 2026-12-30 on `try/v97-b4`, before v0.2.97 was cut: #2926 introduced it.

## Reproducer

```yo
{ println } :: import("std/fmt");
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, v : T) -> usize)));
G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : usize));
impl(generic(T : Type), G(T), Sink(T)(put : (fn(self : &Self, v : T) -> usize)(self.n)));
main :: (fn() -> unit)({
  g := G(&(str, static))(n : usize(1));
  (d : &Dyn(Sink(&(str, static)))) = dyn(&g);
  println(`${d.put("abc")}`);
});
export(main);
```

```
error: indirection requires pointer operand ('__yo_str' invalid)
```

The same at `T = &[i32]` and `T = &mut [i32]` (`operand of type '__yo_slice_t'
where arithmetic or pointer type is required`). At `T = &i32`, `&String` and a
reference to a struct the C compiled: the wrapper passed
`*(int32_t const **)arg1`, the referent's bytes read as a pointer, so a method
that read the value read a wild pointer.

## Root cause

A `Dyn` method slot takes each `&T` by pointer, and the wrapper passes `*argN`
to a method that takes the value (`_wrapper_arg_prefixes`,
`src/codegen/functions/dyn.yo`). It took "the slot is a pointer and the method
is not" for "the method takes the value". A method parameter `v : T` with
`T := &U` is neither: it is no borrow slot, and its value is the reference
itself.

## Fix

The wrapper dereferences only for a method parameter that is declared a borrow
and passed by copy. A parameter that is no borrow takes the slot's value as it
is, and equal C types (the fat pair of `&str` and `&[E]`) need nothing.

Test: `tests/dyn-reference-type-arguments.test.yo`.
