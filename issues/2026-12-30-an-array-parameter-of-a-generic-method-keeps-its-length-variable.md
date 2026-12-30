# An array parameter of a generic method keeps its length variable

**Severity:** S3. The function is left to the tree emitter, whose C is right; under `YO_EMIT_VIA=yir` it is an error.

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

An array's length is a value and no type variable: `Substitution` has a list of its own for it (`subst_add_len_var`, `src/types/substitution.yo`). The binding of the parameters of an instance of a method (`src/evaluator/calls/helper.yo`, from the comment "Re-bind a regular parameter to a RUNTIME placeholder" on) replaces `T` and not `N`.

The CLI case `a-written-type-argument-is-never-dropped` has such a method (`accepted.yo`). The repair is due before the tree emitter is deleted.
