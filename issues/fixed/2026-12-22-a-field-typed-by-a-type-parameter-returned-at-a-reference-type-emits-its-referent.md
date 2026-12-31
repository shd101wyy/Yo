# A field typed by a type parameter, returned by value at a reference type, emits its referent

**Severity:** S2 — a valid program passes `yo check` and its C does not compile.

**Status:** FIXED in v0.2.99.

**Found:** 2026-12-22, by lane `v0292/deref-store-root`, with the v0.2.91 seed.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
T :: ArrayList(i32);
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
impl(generic(E : Type), where(E <: Copy), Bx(E), get : (fn(self : &Self) -> E)(self.v));
main :: (fn() -> unit)({
  mut(x) := T.new();
  x.push(i32(1));
  b := Bx(&T)(v : &x);
  if(b.get()(usize(0)) != i32(1), {
    __yo_panic("get");
  });
});
export(main);
```

`yo compile --cc clang` (the C type's name is shortened to `L`):

```text
error: returning 'L' (aka 'struct L_struct') from a function with incompatible result type 'const L *' (aka 'const struct L_struct *'); take the address with &
```

Two more positions read the referent the same way in a body at `E := &T`, seen on the lane's compiler: a `cond` arm (`self.v = cond(c => o.v, true => self.v)`) and a tuple component (`self.t = (o.v, i32(1))`). `self.v = o.v` alone, `.Some(o.v)`, a struct literal and a `push(o.v)` compile.

## Root cause

Not traced. The field's C type is a pointer, and the read `self.v` is emitted dereferenced, as a reference field's place read is, where the value is wanted. `issues/fixed/2026-12-22-a-generic-reference-parameter-over-a-reference-instance-is-lent-one-pointer-too-many.md` is near it: there the parameter is a pointer too many.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a result that is a field typed by the type parameter".
