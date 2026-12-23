# A `try` inside the item of a checked `yield` is a shadowing error

**Severity:** S2: a valid program is refused, with a message about a name the program does not contain. Binding the `try` first, `x := try(…); yield(.Ok(x));`, compiles.

Found 2026-12-23 by lane v93-inherited-yields; the same with a tree compiler at `2b66e1e3ec`, before that lane's changes.

## Reproducer

```yo
{ println } :: import("std/fmt");
ReadError :: enum(Bad);
read :: (fn(n : i32) -> Result(i32, ReadError))(if(n > i32(2), .Err(.Bad), .Ok(n)));
f :: (fn(ensures(yields(g, v => match(&v, .Ok(x) => (x.* >= i32(0)), .Err(_) => true)))) -> (g : Impl(Iterator(Item := Result(i32, ReadError)))))(
  gen(() => {
    yield(.Ok(try(read(i32(2)))));
  })
);
main :: (fn() -> unit)({
  mut(it) := f();
  println(`${it.next().is_some()}`);
});
export(main);
```

```text
error: Failed to define variable "__yo_yields_item":
note: Variable "__yo_yields_item" is already defined here (variable shadowing is not allowed):
```

A `coro` body whose function states a `completes` clause did the same for `return(.Ok(try(…)))`, with `__yo_cv_ret`.
A plain function with an `ensures` did not.

## Root cause

A checked `yield(x)` is spliced as `{ __yo_yields_item := x; <checks>; yield(__yo_yields_item) }`, and the failure arm
of a `try` binds the item it yields under the same name (`src/evaluator/builtins/try.yo`). Inside `x` the outer binding
is in scope already.

## Fix

The expansion of each `try` binds its value under a name of its own, `__yo_yields_item_<n>` or `__yo_cv_ret_<n>`, and
`fill_yields_checks` (`src/evaluator/builtins/gen.yo`) renames the checks it copies there.

Test: `tests/contracts-inherited-steps.test.yo`, "a try inside a checked item and a checked result".
