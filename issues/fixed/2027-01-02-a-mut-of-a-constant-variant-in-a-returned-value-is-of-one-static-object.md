# `&mut` of a constant variant, in a value that a function returns, is a reference to one static object

**Severity:** S1 (a program the compiler accepts frees memory and reads it; two `&mut` of one object)
**Status:** fixed (v0.2.100)

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Ty :: enum(N(x : usize, y : usize, z : usize), P(s : String), Z);
f :: (fn() -> Option(&mut(Ty, static)))(.Some(&mut Ty.Z));
main :: (fn(io : Io) -> unit)({
  match(
    f(),
    .Some(w) => match(
      f(),
      .Some(v) => {
        w.* = .P(s : String.from("a long heap string for the shared constant"));
        match(
          w,
          .P(s) => {
            r := s.as_str();
            v.* = .Z;
            println(r);
          },
          _ => ()
        );
      },
      .None => ()
    ),
    .None => ()
  );
});
export(main);
```

It compiled. AddressSanitizer: `heap-use-after-free`, a read of 42 bytes in `println`. `w` and `v` are two live
`&mut` of one object, and a third call of `f` finds what the first one wrote.

In a body, the same lend was a fault of the compiler and no answer about the program:

```
error[E1301]: internal compiler error: the borrow checker has no verdict on `main` (refused: static, the address of a static object is a `&T`)
```

for `o := Option(&mut Light).Some(&mut Light.Off)`, for a field of a struct, a component of a tuple, `l.push(&mut Light.Off)` and
`&mut i32.MAX`.

## Cause

`lend_place_reference_type` (`src/evaluator/utils.yo`) says of `&place`, written where a value holds a reference, whether it is
a lend of a place. `E.V` is written like one, a base and a member, so it was a place, and the evaluator gave the constant a value
with the address of the constant. `&mut Option(T).None` was refused (E0914, "lends a temporary"), because its base is a call.

The value of `f()` is then a constant with an address in it, and a constant's address is that of the one static object of its
data. The rule that the address of a static object is a `&T` was asked only where a body lends one, and not of the data of a
constant.

## Fix

- A member of a type, or a field of one, is no place for a `&mut`: E0914, as for `&mut Option(T).None`. A `&` of one is as
  before.
- The data of a constant has no `&mut` to an object (`_datum`, `src/evaluator/yir-build/static-data.yo`): a body that would need
  one is refused.

`&mut E.V` given to a call is a fresh temporary each time, as before.

Tests: `tests/mut-of-a-constant.test.yo`.
