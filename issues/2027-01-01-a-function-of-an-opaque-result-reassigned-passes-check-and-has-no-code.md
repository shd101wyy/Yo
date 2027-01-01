# Another function is assigned to a variable whose type has an `Impl(...)` result: `check` accepts it, and no code is made

**Severity:** S2: an invalid program passes `yo check`. Every build of it stops with a message that blames the compiler.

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

Not traced to a line. The slot takes the hidden type of `mk`, and the assignment compares two closure types that are not resolved to their bodies at that
point, so they count as equal. [A value of one function's opaque type accepted where another's is written](2026-12-25-a-value-of-one-functions-opaque-type-is-accepted-where-anothers-is-written.md)
is the same comparison for a value.

## Direction

Compare two hidden closure types by the function that declares them, and refuse the assignment.
