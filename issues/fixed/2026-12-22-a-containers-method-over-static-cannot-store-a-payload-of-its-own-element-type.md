# A container's method over `static` cannot store a payload of its own element type

**Severity:** S2 — a valid call is refused: a method that takes `Option(E)` and stores the `E` it finds does not check at `E := &(T, static)`.

**Status:** fixed in v0.2.100.

**Found:** 2026-12-22, by lane `array-origins`.

## Reproducer

```yo
T :: struct(n : i32);
(g : T) = T(n : i32(3));
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
impl(
  generic(E : Type),
  where(E <: Copy),
  Bx(E),
  put : (fn(self : &mut Self, o : Option(E)) -> unit)({
    match(
      o,
      .Some(v) => {
        self.v = v;
      },
      .None => ()
    );
  })
);
main :: (fn() -> unit)({
  (mut(h) : Bx(&(T, static))) = Bx(&(T, static))(v : &g);
  h.put(.Some(&g));
});
export(main);
```

`yo check`:

```text
error[E0923]: Cannot keep this value in `self.v`: its type is declared over the empty origin `static` (`&(T, static)`), which holds only values that borrow no place, and the value holds `v`.
  --> fixme.yo:12:18
```

A method that takes `o : E` and stores it is accepted.

## Root cause

Observed only. The specialized body is judged with `Self` over `static`. The payload binding `v` is typed `&(T, static)`, and the store's check reads the binding's own place, `v`, as what it holds instead of the origin of its type.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-containers-method-over-static-cannot-store-a-payload-of-its-own-element-type.yo` (`scripts/origins-unsound.sh`).
