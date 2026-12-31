# A second `Box(Dyn(Fn(…)))` type that differs from the first only in `static` is read as the first

**Severity:** S2: a valid program is rejected, depending on which type is written first. v0.2.92 rejects it too.

**Found:** 2026-12-23, by lane `array-origins`, while probing generic instances at `Dyn` types.

## Reproducer

```yo
_u :: (fn(d : &Box(Dyn(Fn(x : &str) -> Option(&(str, static))))) -> unit)({
  _ := d;
});
main :: (fn() -> unit)({
  (d1 : Box(Dyn(Fn(x : &(str, static)) -> Option(&(str, static))))) = dyn(Box.new((x : &(str, static)) => Option(&(str, static)).Some(x)));
  if(d1("q").is_none(), {
    __yo_panic("n");
  });
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `x`: the result is declared over the empty origin `static`, which holds only …
```

Without `_u`, whose parameter only names the other type, the program is accepted.

## Root cause

The memo of type constructors erases origins, except `static`, which `static_origin_marks_text` (`src/types/utils.yo`) says. That walk did not read
the signature of a function type or of a `Dyn(Fn(...))`.

## Fix

It reads both.

## Test

`tests/dyn-generic-slots.test.yo`.
