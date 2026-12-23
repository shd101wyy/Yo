# An element of a list or array of non-static `&str` passed bare to a generic `&T` slot emits invalid C

**Fixed** 2026-12-23 (v0.2.93).

**Severity:** S2 — `println(parts(usize(0)))` on an `ArrayList(&str)` (the list `s.split(",").collect(ArrayList(&str))` builds), or `show(arr(usize(0)))` on an `Array(&str, N)`, passes the type check and fails in the C compiler.

- Found 2026-12-21 by lane `v91-strings-collect`. The `Array` form fails on develop `d24d007546` (`coord-logs/v91/is2land/stage1-24609835f6`). The `ArrayList` form needs C1's allow-list (the lane's `stage1-b2`). The same element type spelled `&(str, static)` compiles and runs.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  s := String.from("ab,c");
  mut(parts) := ArrayList(&str).new();
  parts.push(s.as_str());
  println(parts(usize(0)));
});
export(main);
```

```
d3.c:3003:106: error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
```

With `arr := Array(&str, 1)(s.as_str()); show(arr(usize(0)))` (`show :: (fn(generic(T : ?Sized), v : &T, where(T <: Display)) -> usize)(v.to_string().len())`):

```
h3.c:2452:129: error: operand of type '__yo_str' where arithmetic or pointer type is required
```

A `&str` field of a generic holder fails the same way, 2026-12-23, on a stage 1 of `5610f18a58`. It needs no list, and a local bound from the field fails like the field itself:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
main :: (fn() -> unit)({
  h := H(&str)(v : "abc");
  r := h.v;
  println(r);
});
export(main);
```

A holder over an origin (`H(static)` with `v : &(str, p)`) fails too. A plain `struct(v : &(str, static))` compiles.

Workarounds that compile and run under ASan: `println(&parts(usize(0)))` (T := `&str`), `v := parts(usize(0)); println(v)`, and the read walk `for(&parts, p => println(p.*))`.

## What the C shows

The specialization is named for `T := str` (`…_str_id_str_rtparam0__str_ret_unit`, the parameter `&str`). Its C parameter, however, is `__yo_str*` (`&&str`). The call site passes the element's address, the place the argument lends, and the body calls `str`'s `to_string` with that pointer. With a `&(str, static)` element the same call binds `T := str`, passes the loaded `__yo_str` and declares a `__yo_str` parameter. So the parameter's C type is taken from a lend of the place (`&&str`), while the binder is solved by `str_place_at_binder` (`src/evaluator/calls/helper.yo`: "a `&str` value lent to a `&P` slot whose `P` is a type binder is the `str` it refers to"). The two disagree only when the element's origin is not `static`.

## Root cause

Not yet isolated. The next step is to find where the specialized parameter's C type is read (the parameter binding of the specialized body, or the argument's converted runtime type) and make it follow `str_place_at_binder`'s `T := str`, as the static element does.

## A second shape: a `&str` parameter passed by value to a generic function that lends it

Found 2026-12-22 by lane `v93-k2` (v0.2.91), in `tests/internal/kernel-inductive.test.yo`. No list is involved:

```yo
{ assert } :: import("std/assert");
{ Display } :: import("std/fmt");
ck :: (fn(generic(M : Type), ok : bool, what : M, where(M <: Display)) -> unit)(assert(ok, &what));
f :: (fn(name : &str) -> unit)(ck(true, name));
main :: (fn() -> unit)({
  f("a");
});
export(main);
```

```text
error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
```

`ck(true, "a")`, with the literal at the call, compiles. Workaround: pass `String.from(name)`.

## Fix

A parameter over a reference is always passed as a pointer now (`slot_is_over_a_reference`, `src/types/utils.yo`; `issues/fixed/2026-12-23-a-parameter-over-a-reference-to-a-static-reference-loses-a-pointer-level-in-c.md`), and a string literal at a type parameter mints the slot `&str` (`_ref_value_arg_pointee`, `src/evaluator/calls/helper.yo`). Every shape above compiles and runs on the build with both. Which of the two closes which shape was not measured.

Test: `tests/generic-ref-instance-param.test.yo`, "a &str that is not static, at a parameter over a type parameter" and "a string literal at a parameter over a type parameter".
