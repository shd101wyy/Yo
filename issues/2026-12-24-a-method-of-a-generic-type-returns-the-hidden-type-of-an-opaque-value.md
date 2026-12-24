# A method of a generic type returns the hidden type of an `Impl(Trait)` value it holds

**Severity:** S1: wrong code. `xs(usize(0)).get()` on an `ArrayList` of `Impl(Num)` values runs the hidden type's own `get`, not `Num`'s. v0.2.92 is affected.

Found 2026-12-24 by lane call-ref-reads, testing [the generic struct over an opaque value](fixed/2026-12-23-a-generic-struct-made-by-a-generic-function-shows-the-hidden-type-of-an-opaque-value.md). That fix covers a field read directly, `h.v`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)));
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn(n : i32) -> Impl(Num))(C(n : n));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), H(T), peek : (fn(self : &Self) -> &T)(&self.v));
hold :: (fn(generic(T : Type), v : T) -> H(T))(H(T)(v : v));
list :: (fn(generic(T : Type), v : T) -> ArrayList(T))({
  mut(xs) := ArrayList(T).new();
  xs.push(v);
  xs
});
main :: (fn() -> unit)({
  h := hold(mk(i32(1)));
  println(h.v.get());
  println(h.peek().get());
  xs := list(mk(i32(5)));
  println(xs(usize(0)).get());
  for(&xs, x => {
    println(x.get());
  });
});
export(main);
```

It prints `1`, `1001`, `1005`, `1005`. Expected: `1`, `1`, `5`, `5`. On v0.2.92 the first line is `1001` too. An `Index` impl of one's own and `pop()` behave as `peek`.

## Cause

Not traced to the line. A call binds the type variable `T` of the method's `impl` to the hidden type `C`, so the declared result `&T` becomes `&C`. The specialization needs `C`; the type of the call's result does not. A fix would type the result with `T` bound to the type the receiver names, `Impl(Num)`, and keep `C` for the function that is made.

Workaround: give the type's own member another name.
