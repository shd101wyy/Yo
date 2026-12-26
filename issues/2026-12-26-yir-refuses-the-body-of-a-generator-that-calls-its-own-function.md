# YIR refuses the body of a generator that calls its own function

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` a compile of a program with a recursive generator or coroutine ends with a fault. Without the knob nothing changes, the C is right.

**Status:** open. Found by the survey of YIR families-20 over the language tests: eight faults, all in `tests/generic-recursive-suspendables.test.yo`, whose programs compile since 80a02a4442.

## Reproducer

```yo
_by_type :: (fn(comptime(U) : Type, n : i32) -> Impl(Iterator(Item := usize)))(
  gen({ n }() => {
    yield(size_of(U));
    if(n > i32(0), {
      for(Box.new(_by_type(U, n - i32(1))), v => {
        yield(v);
      });
    });
  })
);
main :: (fn() -> unit)({
  for(_by_type(i32, i32(2)), v => {
    _w := v;
  });
});
export(main);
```

`YO_YIR=dump yo check main.yo`:

```
[yir] fault V4: body main.yo:2:18#183775: s8: the value has type Impl(Iterator) and its destination _8 has type Impl(Iterator) at s8
```

## What is known

The refused body is the generator's, and the statement is the call of `_by_type` inside it. The two types print the same and are not the same type (`are_types_compatible_exact`, rule V4 in `src/yir/validate.yo`). The call is evaluated while the function's own hidden result is still being made, so one side is likely the bound `Impl(Iterator)` and the other the generator's type. That was not checked: neither type has been printed by its key.

## Next step

Print `type_key` of both sides at `s8`, then give the call the result of the instance, as the calls family does for a call of a function that hides a closure (`tests/yir/dump/calls/hidden.yir`).
