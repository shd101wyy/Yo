# A `Dyn` refuses a `&T` parameter at `T = &mut U`

**Severity:** S3

Found on 2026-12-30. v0.2.96 refuses it too: not a regression of v0.2.97.

## Reproducer

```yo
{ println } :: import("std/fmt");
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(peek : (fn(self : &Self, v : &T) -> usize)));
G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : usize));
impl(generic(T : Type), G(T), Sink(T)(peek : (fn(self : &Self, v : &T) -> usize)(self.n)));
main :: (fn() -> unit)({
  g := G(&mut i32)(n : usize(7));
  (d : &Dyn(Sink(&mut i32))) = dyn(&g);
  println(`${g.n}`);
});
export(main);
```

```
error[E0914]: Parameter "v" takes `&mut i32` by value: lend the place with `&mut __yo_dyn_arg_peek_1`.
```

The position is line 1, column 1, and the name is one the compiler made.

## Root cause

Not traced. The error names an argument of the call the compiler synthesizes
for the `Dyn`'s method: a `v : &T` parameter at `T = &mut U` is `&&mut U`, and
the synthesized call reads its argument as a `&mut U` passed by value.
