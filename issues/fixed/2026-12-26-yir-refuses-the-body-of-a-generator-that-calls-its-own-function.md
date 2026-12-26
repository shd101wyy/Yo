# YIR refuses the body of a generator that calls its own function

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` a compile of a program with a recursive generator or coroutine ends with a fault. Without the knob nothing changes, the C is right.

**Status:** fixed (d8a8dab1fd). Found by the survey of YIR families-20 over the language tests: eight faults, all in `tests/generic-recursive-suspendables.test.yo`, whose programs compile since 80a02a4442.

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

## Root cause

The refused body is the one of the instance (`_by_type` at `U := i32`), and the statement is the call of that same instance. The evaluator types the call by the generator being built (`recursive_instance_result`, `src/evaluator/builtins/gen.yo`), while the type registered for the instance names what the DEFINITION's body gave. `_with_body_result` (`src/evaluator/yir-build/calls.yo`) corrects that for an instance, which it knew by `specialized_base_of`. That table has the instance only after its body was evaluated, and this body is lowered before then.

## Fix

`_with_body_result` asks `open_instance_base_of` too, the table of the instances whose body is being evaluated.

## Tests

- `down` in `tests/yir/dump/suspend/gens.yo` and `nested` in `coros.yo` (`tests/internal/yir-build-suspend.test.yo`): a fault of the validator fails them.
- The survey of `tests/generic-recursive-suspendables.test.yo` has 0 faults, from 8.
