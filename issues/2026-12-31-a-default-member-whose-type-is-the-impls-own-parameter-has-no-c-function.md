# A default member whose type is the parameter of an impl for every argument is a call of an undeclared C function

**Severity:** S2 (a valid program type-checks, and its C does not compile)

**Found:** 2026-12-31. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
St :: (fn(comptime(I) : Type) -> comptime(Trait))(
  trait(first : (fn(self : &Self) -> I), (again : (fn(self : &Self) -> I)) ?= (self -> self.first()))
);
Pk :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(generic(T : Type), where(T <: Copy), Pk(T), St(T)(first : (self -> self.value)));
main :: (fn() -> unit)({
  p := Pk(i32)(value : i32(9));
  println(`${p.again()}`);
});
export(main);
```

```text
error: call to undeclared function 'fn_yo_id_9937…_rtparam0_gs_yo_id_1326…_i32_ret_0tv0'; ISO C99 and later do not support implicit function declarations
```

With `YO_EMIT_VIA=yir`: `__yo_user_main is not printed from its lowered body:
reach: again has no C definition`.

It compiles when the impl gives `St(i32)`, when `again` returns an `i32`
whatever `I` is, when the trait has no parameter, and when the impl writes
`again` itself. The cause is not traced: the default is a function over the
trait's `I`, which is the impl's own `T` here, and no call makes it for the
`i32` that `T` is.
