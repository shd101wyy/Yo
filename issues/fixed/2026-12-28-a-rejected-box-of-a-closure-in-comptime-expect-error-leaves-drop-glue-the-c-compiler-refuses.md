# A rejected `Box` of a closure in `comptime_expect_error` leaves drop glue that the C compiler refuses

**Severity:** S2 (fixed 2026-12-28): a valid program does not build. v0.2.95 has it too. Only programs with a
`comptime_expect_error` are affected, so in practice tests.

Found by `yo test tests/generators.test.yo tests/closure-capture-list.test.yo --together`; each file builds alone.

## Reproducer

```yo
{ println } :: import("std/fmt");
evens :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    yield(n);
  })
);
box_dyn :: (fn(f : Impl(Fn() -> i32)) -> Box(Dyn(Fn() -> i32)))(dyn(Box.new(f)));
main :: (fn(io : Io) -> unit)({
  w := i32(1);
  comptime_expect_error(box_dyn({ &w }() => w.*), "so it is second-class");
  mut(s) := i32(0);
  for(Box.new(evens(i32(6))), v => {
    s = (s + v);
  });
  println(`s=${s}`);
});
export(main);
```

```
error: incompatible pointer types passing 'void **' to parameter of type '__yo_t_1475478673944348256 *'
```

## Root cause

The rejected call registers `Box(Impl(Fn() -> i32))` with the `Impl` still open. Codegen synthesizes drop glue for every
registered type that owns something and is concrete, and `type_contains_some_type` counts an `Impl(Fn(...))` as concrete
whether a closure fills it or not. The glue has no caller. Its calls into `Box(T)`'s generic members were bound to the
specializations of the other `Box` payload in the program, here the generator's frame, and the C types differ.

## Fix

`collect_dispose_methods` skips a type that holds an unfilled `Impl(Fn(...))` (`_holds_open_closure_type`,
`src/codegen/functions/collection.yo`): no value has such a type.

## Test

`tests/closure-capture-list.test.yo`: "a rejected box of a closure beside a box of an iterator".
