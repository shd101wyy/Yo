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

The memo of type constructors compares arguments with origins erased, so `Box(…)` over the second closure type is a hit. `_restamp_instance_origins` (`src/evaluator/calls/comptime-fn.yo`) then writes the call's own type arguments into the memo's instance, but only when an argument carries an origin, and `type_carries_origin` says that a function type carries none (its origins are bound per call). `static` is not bound per call. The second type is therefore returned as the first one, and the closure is checked against `Fn(x : &str)`.

Every type of that shape is read as the first, so the closures and their callers agree; no unsound program was found.

## Fix

Restamp when the arguments spell `static` at other positions than the memo's call does. The fields of the instance keep the first call's types as well; `v0293/instance-field-origins` changes how they are read.
