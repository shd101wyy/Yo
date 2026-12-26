# A `&(T, static)` parameter returned by its name is emitted as its referent, and the C does not compile

**Severity:** S2 — a correct program passes `yo check` and the C compiler refuses its C, on the default backend and in the released v0.2.94.

**Status:** fixed (v0.2.95). Found by `tests/ref-of-ref.test.yo` when the test of `2026-12-26-a-returned-reference-parameter-reads-as-a-reference-to-a-reference-after-it.md` first ran: that fix lets the early `return` pass `check`, and the plain form below never had a test.

## Reproducer

```yo
Foo :: struct(n : i32);
FOO :: Foo(n : i32(7));
tail :: (fn(x : &(Foo, static)) -> &(Foo, static))({
  x
});
main :: (fn() -> unit)({
  _b := tail(&FOO).n;
});
export(main);
```

```
error: returning '__yo_t_10615653989791634817' (aka 'struct __yo_t_10615653989791634817_struct') from a function with incompatible result type
```

The C is `return (*__yo_v_x);`. With `&Foo` for both types it is `return (&(*__yo_v_x));`.

## Root cause

A `-> &(T, static)` borrows no parameter, so its result slot holds the reference by value (`ValueSlot`, `src/evaluator/types/function.yo`) and the function is no projection. `rewrite_projection_tails`, which turns a bare name in a result position into the reference it holds, runs for projections. The rewrite for reference VALUES, `rewrite_value_reference_tails`, ran only for a generic `-> T` specialized at a reference. A declared static result over a sized type had neither.

## Fix

`is_static_reference_result` (`src/types/utils.yo`): such a result takes `rewrite_value_reference_tails`, in a `fn(...)` body (`src/evaluator/calls/function-type.yo`) and in an arrow's that stands for a function (`src/evaluator/values/anonymous-function.yo`). Test: "a static reference parameter named in a result position is the reference it holds".
