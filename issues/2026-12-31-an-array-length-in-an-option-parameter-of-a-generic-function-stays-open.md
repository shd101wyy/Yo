# An array length in an `Option` parameter of a generic function stays open

**Severity:** S2: right programs do not compile, in C or with a false error. No wrong code runs.

**Status:** OPEN (found 2026-12-31 with v0.2.98's tree, both printers). A reference to
the array, the array by value and an array in a tuple work:
`issues/fixed/2026-12-30-an-array-parameter-of-a-generic-method-keeps-its-length-variable.md`.

## Reproduction

```yo
{ println } :: import("std/fmt");
W :: struct(base : usize);
impl(
  W,
  of_option : (fn(generic(N : usize), self : &Self, a : Option([i32 ; N])) -> usize)(
    match(a, .Some(xs) => (self.base + usize(xs(usize(0))) + N), .None => N)
  )
);
main :: (fn(io : Io) -> unit)({
  w := W(base : usize(10));
  three := [i32(1), i32(2), i32(3)];
  println(&w.of_option(.Some(three)));
});
export(main);
```

```text
error: field designator '__yo_v_value' does not refer to any field in type 'struct (unnamed struct at g2.bin.c:1108:3)'
```

Under `YO_EMIT_VIA=yir`: `the function __yo_user_main is not printed from its lowered body: unlowered: refused`.

Two more forms:

- With `o := Option([i32 ; usize(3)]).Some(three);` and `w.of_option(o)`, the C of the method fails: `use of undeclared identifier '__yo_v_xs'`.
- A function outside an impl, `free :: (fn(generic(N : usize), a : Option([i32 ; N])) -> usize)(…)` with the same body, called as `free(.Some(three))`, is E0601: `Cannot unify incompatible types: "usize" and "Type"`. With the local `o` it prints 4.

## Cause

`substitute` (`src/types/substitution.yo`) drops the lengths at a struct, an enum and a
trait on purpose (`_without_len_vars`): the spelling of a field's type is part of the
type's identity, and a rewritten `Array(T, N)` in a field is a key that no instance has.
So `Option([i32 ; N])` with `N = 3` has to become the instance that the constructor makes
for `[i32 ; 3]`, not the open one with its fields rewritten.

The E0601 of the third form was not looked into.
