# The address of a compile-time array variable reads and writes its first element

**Severity:** S3: a right program is refused, with a text that does not name the reason.
**Status:** fixed in v0.2.98.

```yo
{ println } :: import("std/fmt");
g :: (fn(comptime(n) : i32) -> comptime(i32))({
  (comptime(mut(xs)) : Array(i32, usize(2))) = [i32(1), n];
  ys :: unsafe(addr_of(xs).*);
  (ys(usize(0)) * i32(10)) + ys(usize(1))
});
main :: (fn() -> unit)({
  b :: g(i32(2));
  println(`${b}`);
});
export(main);
```

`error: Function body is not evaluated correctly. Expected to return(a compile-time known value.)`, and the same for
`addr_of(xs).* = [i32(7), i32(8)];`.

## Root cause

A compile-time pointer holds the cell of its pointee, or the elements around it and an index. A dereference
(`src/evaluator/exprs/property-access.yo`) took every array it found in the cell for the second kind, so `addr_of(xs).*`
was `xs(0)`. The address of a variable names no aggregate type; with that and a pointee that is an array, the cell is it.

## Test

`tests/comptime-writes.test.yo`, "a write through a raw pointer reaches what it points at".
