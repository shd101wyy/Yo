# Another function is assigned to a variable whose type has an `Impl(...)` result: `check` accepts it, and no code is made

**Severity:** S2: an invalid program passes `yo check`. Every build of it stops with a message that blames the compiler.

**Fixed:** v0.2.100. Test: `tests/functions-of-a-hidden-result.test.yo`.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with a compiler of that base.

```yo ignore
mk :: (fn(x : i32) -> Impl(Fn() -> i32))(() => x);
mk2 :: (fn(x : i32) -> Impl(Fn() -> i64))(() => (i64(x) * i64(3)));
main :: (fn() -> unit)({
  (mut(h) : (fn(x : i32) -> Impl(Fn() -> i32))) = mk;
  h = mk2;
  g := h(i32(5));
  g();
});
export(main);
```

`yo check` exits 0, although `mk2` returns a closure of `i64`. After the assignment the checker even takes `g()` for an `i64`. A build with LLVM:

```text
error[E1510]: the LLVM backend cannot compile this function yet: unlowered: refused
```

and with `--backend c`:

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: refused
```

The same happens with a `mk2` of the same signature as `mk`. Expected: E0601 at `h = mk2`, because each of the two functions hides a type of its own. That
error is given when the body of either function is a block and not one closure expression.

## Cause

Two `Impl(...)` types were compared by their bounds and by what they hide, never by the function that declares them. A `cond` and a `match` with a function of each kind in two arms had the same fault.

## Fix

A variable that holds a function with an `Impl(...)` result takes no function with another one (`second_hidden_result`, `src/types/utils.yo`): E0601 at the assignment, and at the second arm of a `cond` or a `match`. The same function may be assigned again. A future is exempt, since every future is one pointer in C. [A value of one function's opaque type accepted where another's is written](../2026-12-25-a-value-of-one-functions-opaque-type-is-accepted-where-anothers-is-written.md) stays open: it is the same comparison for a value.
