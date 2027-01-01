# An array type whose length is known only at run time has the length zero

**Severity:** S1: `size_of` gives 0 and a struct has no room for the elements, without a word.

- Filed: 2026-12-31. Status: fixed. In v0.2.97 too.

## Reproducer

```yo
{ println } :: import("std/fmt");
twice :: (fn(n : usize) -> usize)(n * usize(2));
S :: struct(w : Array(u8, twice(usize(3))));
bytes :: (fn(n : usize) -> usize)(size_of(Array(u8, n)));
main :: (fn() -> unit)({
  println(size_of(S));
  println(bytes(usize(3)));
});
export(main);
```

It prints 0 and 0. `twice` is no compile-time function and `n` is a parameter, so neither length is known while the type is made. The same with `usize(7).min(usize(3))` and `N.unwrap()`. A method on such an array was an error with a name that nobody wrote: `No method "fill" on Array(u8, __yo_len_expr:twice(usize(3)))`.

## Root cause

`evaluate_array_type` had its check of the length switched off, since it had refused the length of a generic parameter too. A length without a value became a variable's, with the number 0 beside it.

## Repair

A length that has no compile-time value, known or not, is E1101. The variable of a generic function, of an impl or of a type constructor stands for a compile-time value.

Test: `tests/array-length-at-run-time.test.yo`.
