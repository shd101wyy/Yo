# A generic member that measures its type does not compile, or gives the size of an unknown type

**Severity:** S1 (one of the two forms prints a wrong number without a message; the other is refused by the C compiler, S2)

**Fixed:** v0.2.99.

## The C does not compile

**Since:** v0.2.98. v0.2.97 compiles it. The change is "the C printer prints from the
lowered bodies by default" (#3070): v0.2.98 under `YO_EMIT_VIA=tree` prints 24 too.

```yo
{ println } :: import("std/fmt");
Point :: struct(x : i64, y : i64);
Held :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(generic(T : Type), Held(T), paired : (fn() -> usize)(size_of(Tuple(T, u8))));
main :: (fn() -> unit)({
  println(`${Held(Point).paired()}`);
});
export(main);
```

`Held(Point).paired()` is 24. The definition of `paired`, whose `T` is unknown, was printed
beside its instance, and it names a C type that nothing declares:

```
error: use of undeclared identifier '__yo_t_17910885976347003098'
```

A definition that has a local of an unknown type was not printed before either. This one has
no such local: the type is in the constant alone.

## The size is 0

**Since:** v0.2.97 at the latest; older releases were not tried. Both printers give it.

```yo
{ println } :: import("std/fmt");
Sized_as :: (fn(comptime(I) : Type) -> comptime(Trait))(trait((size : (fn(self : &Self) -> usize)) ?= (self -> size_of(I))));
Tail :: (fn(comptime(N) : usize) -> comptime(Type))(struct(items : Array(u8, N)));
impl(generic(N : usize), Tail(N), Sized_as(Tail(N))());
main :: (fn() -> unit)({
  println(`${Tail(usize(3))(items : [u8(1), u8(2), u8(3)]).size()}`);
});
export(main);
```

This prints `0`. Another fault leaves the trait's argument as `Tail(N)` for an `N` that
nothing knows; that fault is filed on its own
(`a-member-of-the-impls-number-type-as-a-trait-argument-is-e1301`) and is open. `size_of`
took an array whose length is a name for an array of length 0 and gave the known number 0.
An unknown `T` in a lowered body was printed as 8.

## Repair

- `get_size_of_type` (`src/types/utils.yo`) knows no size for an array of unknown length.
- A lowered body that measures a type that is not known counts as open (`body_is_closed`,
  `src/yir/body.yo`), as one with a local of such a type does. It is not printed, and a
  program that calls it ends with E1301.

So the first program prints 24, and the second is refused instead of printing 0.

Test: `tests/size-of-a-generic-member.test.yo`.
