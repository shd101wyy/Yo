# Two closures behind one `Impl(...)` result reach the C compiler when one of them is the body's last value

**Severity:** S3

**Status:** fixed in v0.2.98.

A function with an `Impl(...)` result has one hidden type, and two `return`s of two types are refused. The value at the end of the
body was not compared with them, so the program got as far as the C compiler:

```yo
w :: (fn(s : &i32, n : i32) -> Impl(Fn() -> i32))({
  if(n > i32(0), {
    return({ s }() => (s.* + i32(1)));
  });
  { s }() => s.*
});
main :: (fn() -> unit)({
  k := i32(4);
  f := w(&k, i32(1));
  _n := f();
});
export(main);
```

```
error: returning '__yo_t_13225644017996079166' from a function with incompatible result type '__yo_t_13021235967186245486'
```

The loan pass has no verdict on such a body, because its result has no one type to lower the first literal to.

The value at the end is now compared as a returned one is (`_end_has_the_returned_type`, `src/evaluator/exprs/begin.yo`).

Test: `tests/impl-inside-a-type.test.yo`, which also returns one closure from both places.
