# A loop over a literal list of literals is refused, with an error about `::`

**Severity:** S3 (a correct program is refused; a typed list is accepted)

## Reproducer

```yo ignore
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  for([1, 2], n => println(n));
});
export(main);
```

`yo check`, v0.2.96 and `try/v99-b2` (3011dd4b12); the same with `for(["ab", "cde"], s => …)`:

```text
error: Expected "::" instead of ":=" for compile-time known value assignment:
for_iter_var0 := array(1, 2).into_iter()

Type:
_ArrayIter(comptime_int, 2)
```

`for([i32(1), i32(2)], …)` is accepted.

## Root cause

The elements have no type of their own, so the list is an array of `comptime_int` (or `comptime_str`) and its iterator is a value of
compile time alone. `for` binds the iterator with `:=`, a name the program never wrote, and that is what the message is about.
Nothing gives the literals the type they have elsewhere when run-time code takes them (`x := 1` is an `i32`).

## To do

Give the elements their run-time type before the loop takes the list, or say in the message that the elements need a type and how to
write one. Found in `tests/internal/backend.test.yo` of a branch, whose tests had never run because of it.
