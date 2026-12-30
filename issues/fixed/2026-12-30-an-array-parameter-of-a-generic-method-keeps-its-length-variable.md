# An array parameter of a generic method keeps its length variable

**Severity:** S2. With a local that holds the parameter (`b := a`), or with the
array inside an `Option`, v0.2.96 emits C that does not compile. A body that only
names the parameter compiles through the tree emitter; under `YO_EMIT_VIA=yir` it
is an error.

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  W(T),
  length_of : (fn(generic(N : usize), self : &Self, a : &[i32 ; N]) -> usize)({
    self;
    a;
    N
  })
);
main :: (fn(io : Io) -> unit)({
  w := W(i64)(v : i64(1));
  xs := [i32(1), i32(2), i32(3)];
  println(&w.length_of(&xs));
});
export(main);
```

`YO_EMIT_VIA=yir yo compile` on it (v0.2.98, before the switch):

```
[emit] yir: left n.yo:6:79: yo_id_…_3_rtparam0_…_i64_rtparam1_Array_i32__3__ret_usize: layout: no C type for &Array(i32, N)
```

The id of the instance names the array `Array(i32, 3)`. In the body's scope the variable `a` has the type `&Array(i32, N)`, so its local in the lowered body has no C type. A function outside an impl, `plain :: (fn(generic(N : usize), a : &[i32 ; N]) -> usize)`, has the bound length there.

An array's length is a value and no type variable: `Substitution` has a list of its own for it (`subst_add_len_var`, `src/types/substitution.yo`).

The CLI case `a-written-type-argument-is-never-dropped` has such a method (`accepted.yo`).

With `b := a; self.v + usize(b(usize(0)))` as the body, v0.2.96 says:

```
h.c:10147:55: error: use of undeclared identifier '__yo_v_b'; did you mean '__yo_v_a'?
```

An `a : Option([i32 ; N])` parameter gives `field designator '__yo_v_value' does not
refer to any field in type 'struct (unnamed struct …)'` at the call.

## Root cause

A call checks an argument against the parameter's type as `_resolve_some_types_deep`
(`src/evaluator/types/function.yo`) leaves it: every type variable is replaced with
what the call's environment binds it to. The walk asked for type variables only. `N`
is a value binder, so `Array(i32, N)` stayed as declared although the environment
held `N = 3`, and the instance's body was evaluated with it.

## Fixed

The walk collects the array lengths a type leaves open as well (in the pointee, the
element, the fields of a tuple, the arguments of a struct or an enum) and replaces
those the environment binds to a number. `tests/array.test.yo`, "an array parameter
of a generic method has its bound length".
