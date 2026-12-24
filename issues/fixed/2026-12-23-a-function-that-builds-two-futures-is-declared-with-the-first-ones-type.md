# A function that builds two futures is declared with the first one's type, and its C does not compile

**Severity:** S2 — a valid program is emitted as C that does not compile. No diagnostic of ours.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `ir-decisions` lane, reading `find_returned_async_block`
(`src/codegen/utils/index.yo` :2603) at `177afb9393`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
one :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => {
    e.await(yield_now(e));
    n
  })
);
via :: (fn(io : Io) -> Impl(Future(i32)))({
  helper := io.async((e : Io) => {
    e.await(yield_now(e));
    i32(7)
  });
  _h := helper;
  one(i32(5), io)
});
main :: (fn(io : Io) -> unit)({
  println(`via ${io.await(via(io))}`);
});
export(main);
```

Expected `via 5`. The C compiler rejects the C (names shortened):

```
error: initializing 'A_fut_t' with an expression of incompatible type 'B_fut_t'
  A_fut_t __yo_scope_ret = _temp;
```

The same happens when the function builds two blocks of its own and returns the second, which captured the first
(`later_block` in `tests/cli-cases/the-evaluator-records-agree-with-the-emitter`).

## Cause

`_async_override_return_type` (`src/codegen/functions/declarations.yo` :479) takes a function's C return type from
`find_returned_async_block`: "any async block in the body could be the return value, so the first one found is
returned". It walks the body's arguments in order and never asks which value is returned. Here that is `helper`'s
block. The prototype, the caller's temporary and the await's frame slot all take that type.

The body's own type names the right future: its `ExprInfo.ty` is the hidden type of the returned value.

## Fix

`_async_override_return_type` takes the type that the evaluator recorded for the function's opaque result
(`opaque_result_of`, `src/lowering-records.yo`), or the body's own type where none is recorded. `find_returned_async_block`
is deleted, and with it the exemption in `YO_CHECK_RECORDS`. Test: `tests/async/returned-future-type.test.yo`.
