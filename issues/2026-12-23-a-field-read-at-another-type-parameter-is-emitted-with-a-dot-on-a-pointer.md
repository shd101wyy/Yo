# A field read stored at another type parameter is emitted with `.` on a pointer

**Severity:** S2 — a program that `yo check` accepts fails in the C compiler.

**Found:** 2026-12-23, by lane `deref-store-root`, with the v0.2.91 seed. At `E := F := i32` the same body compiles and prints the right value.

## Reproducer

`issues/repros/2026-12-23-a-field-read-at-another-type-parameter-is-emitted-with-a-dot-on-a-pointer.yo`:

```yo
{ println } :: import("std/fmt");
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
_put :: (fn(generic(E : Type, F : Type), a : &mut Bx(E), s : &Bx(F), where(E <: Copy, F <: Copy)) -> unit)({
  a.v = s.v;
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(out) := Bx(Option(&i32))(v : .Some(&x));
  {
    y := i32(8);
    b := Bx(Option(&i32))(v : .Some(&y));
    _put(&mut out, &b);
  };
  match(out.v, .Some(r) => println(`${r.*}`), .None => ());
});
export(main);
```

## Cause

```text
error: member reference type '... *' is a pointer; did you mean to use '->'?
  (*__yo_v_a).__yo_v_v = __yo_v_s.__yo_v_v;
```

`s : &Bx(F)` is lowered to a pointer, and the read of `s.v` in the store misses the dereference that the target `(*a).v` has. Not analysed further. The program is itself wrong (`issues/2026-12-23-a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call.md`); a right one with `out` and `b` in one scope has the same C.
