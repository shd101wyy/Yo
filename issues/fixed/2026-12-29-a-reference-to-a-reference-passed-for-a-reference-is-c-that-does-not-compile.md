# A reference to a reference passed for a reference is C that does not compile

**Severity:** S1 — for a number the C compiles, and the program reads the bits of a pointer.

`yo check` accepts the program, and the C compiler refuses its C. Seen with v0.2.93 and with develop at v0.2.96.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
is_long :: (fn(p : &String) -> bool)(p.len() > usize(2));
main :: (fn() -> unit)({
  s := String.from("abc");
  a := &s;
  b := &a;
  println(is_long(b).to_string());
});
export(main);
```

```
error: passing 'const __yo_t_4885499487830624282 *' to parameter of incompatible type '__yo_t_4885499487830624282'
```

It is met in practice through `filter` over borrowed items, whose closure gets a `&&String`: `xs.iter().filter(k => is_long(k)).count()`. With `is_long(k.*)` the C compiles.

With a number the C compiler has nothing to refuse (v0.2.95 and develop):

```yo
{ println } :: import("std/fmt");
g :: (fn(p : &i32) -> i32)(p.* + i32(1));
main :: (fn() -> unit)({
  x := i32(1);
  a := &x;
  b := &a;
  println(g(b)); // prints a number that changes from run to run
});
export(main);
```

A `&mut` parameter took one the same way, and wrote through the pointer to the
pointer: after this program `y` was still 1.

```yo
{ println } :: import("std/fmt");
add_one :: (fn(p : &mut i32) -> unit)({
  p.* = (p.* + i32(1));
});
main :: (fn() -> unit)({
  mut(y) := i32(1);
  m := &mut y;
  mm := &mut m;
  add_one(mm); // also `add_one(&mut mm.*)`
  println(&y);
});
export(main);
```

So did `g(&b.*)` with `b : &&i32`, which lends the inner reference.

## Root cause

A bare reference binding reads as what it refers to, so `b : &&i32` reads as a
`&i32`. `reference_argument_as_referent` (`src/evaluator/calls/helper.yo`, the
rule that passes a `&U` reference on to a `&U` parameter) then read through it a
second time, and codegen emitted one read. A `&mut` parameter skips that rule
and passed the pointer to the pointer as a pointer to the value.

## Fix

Refused (E0601, `reject_reference_to_a_reference`): nothing coerces a reference
to a reference into a reference to its referent, as for `g(&h.0)`. The message
says to pass `b.*`, or to lend `&mut mm.*.*`. `&&str` to `&str`, whose C
happened to be right, is refused too.

| where a `&&T` meets a `&T` | before | now |
| --- | --- | --- |
| a call's argument, named or not | the bits of a pointer, or C that does not compile | E0601, `pass b.*` |
| a `&&str` argument | right | E0601 |
| `&b.*`, `&mut mm.*`: a lend of the inner reference | the bits of a pointer, or a write that missed | E0601 |
| a `&mut &mut T` at a `&mut T` parameter | a write that missed | E0601 |
| a method argument, a function value's argument, a closure's parameter | refused | refused |
| a binding with a written type, a struct field, a record, an enum payload, a list element, a tuple, a `return` | refused | refused |
| a `match` arm | refused | refused |
| a `cond` arm under a written type | right | right |
| a method receiver | right (`.` reads through) | right |

## Test

`tests/reference-to-a-reference.test.yo`.
