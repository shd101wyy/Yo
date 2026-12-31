# Two instances of a type constructor over different compile-time structs are one type

**Severity:** S1: the impl of one instance runs for the other, without a word.

- Filed: 2026-12-31. Status: fixed. In v0.2.97 too.

## Reproducer

```yo
{ println } :: import("std/fmt");
Tag :: trait(N : usize);
Sized :: (fn(comptime(S) : Option(usize)) -> comptime(Type))(struct(v : i32));
impl(Sized(.Some(usize(3))), Tag(N : usize(3)));
impl(Sized(.Some(usize(4))), Tag(N : usize(4)));
main :: (fn() -> unit)({
  println(Sized(.Some(usize(3))).N);
  println(Sized(.Some(usize(4))).N);
});
export(main);
```

It prints 3 and 3. A `Sized(.Some(usize(4)))` is accepted for a parameter of type `Sized(.Some(usize(3)))` too. The same for an argument that is a struct, a tuple or an array.

## Root cause

An instance records the text of each value argument (`_trait_value_argument`), and two instances with a different text are two types. An argument with parts had the text of a value that is not known, which tells nothing apart.

## Repair

A value has the text of its parts when each of them is known. A reference in it leaves it open, as before.

Test: `tests/value-argument-position.test.yo`.
