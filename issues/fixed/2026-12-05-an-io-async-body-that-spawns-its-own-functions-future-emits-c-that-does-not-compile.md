# An `io.async` body that spawns its own function's future emits C that does not compile

**Severity:** S2

**Found by:** ALLOCATION_FREE_ASYNC AFA-6. A recursive scoped child in `tests/async/scoped-child.test.yo` hit it.

## Reproducer

```yo
{ println } :: import("std/fmt");
_spawn_countdown :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async({ n }(e : Io) => cond(
    (n <= i32(0)) => i32(0),
    true => {
      h := e.spawn(_spawn_countdown(n - i32(1), e));
      match(h.await(e), .Some(v) => (v + i32(1)), .None => i32(-1000))
    }
  ))
);
main :: (fn(io : Io) -> unit)({
  println(io.await(_spawn_countdown(i32(5), io)));
});
export(main);
```

`io.spawn_scoped` in place of `io.spawn` fails the same way.

## Error

```
tmp/rec4.c:10327:33: error: initializing '__yo_t_8381625107937523703 *' (aka 'struct __yo_t_8381625107937523703_struct *') with an expression of incompatible type '_file____home_temp_63265058127583719180_fut_t' (aka 'struct _file____home_temp_63265058127583719180_fut_t_struct')
yo: error: compile: C compiler failed (exit 1) on tmp/rec4.c
```

## Root cause

- Since AFA-2, an `io.async` future is a value (`<block>_fut_t`). `_generate_io_spawn` starts it with the constructor that `future_values` registers under the future's C type.
- The spawn took that C type from the argument's stamped type. For a call to the function being emitted, that type is still the signature's erased `Impl(Future(i32, Io))`, which lowers to a `__yo_t_…*` that `future_values` does not hold. So the value was assigned to a pointer without being started.
- The await paths don't have this problem. They take a direct call's future type from the callee's emitted return (`awaited_future_c_type_override`), which is the `_fut_t` value.

## Fix

`_generate_io_spawn` now takes the future's C type through `awaited_future_c_type_override` first, as the awaits do (`src/codegen/exprs/generation.yo`).

Tests:

- `tests/async/join-handle.test.yo`: "an io.async body that spawns its own function's future starts it".
- `tests/async/scoped-child.test.yo`: "a recursive scoped child starts as its own block".
