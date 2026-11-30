# A nested function that returns from inside a `for` over its owned parameter double-frees it

**Severity:** S1 — memory corruption in safe code: a function defined inside another function's body, which iterates its owned `ArrayList` parameter with `for` and returns from inside the loop, frees the list twice.

- Filed: 2026-11-30, found by lane e0b (ERRORS_AS_VALUES E-0b) while writing `tests/contracts-every-return.test.yo` (a test body is such an enclosing function). Independent of contracts: no `ensures` is involved.
- Status: open.

## Reproducer

`issues/repros/2026-11-30-a-nested-function-that-returns-from-inside-a-for-over-its-owned-parameter-double-frees-it.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections");
main :: (fn() -> unit)({
  first_small :: (fn(xs : ArrayList(i32)) -> (r : i32))({
    for(xs, x => {
      if(x <= i32(10), {
        return(x);
      });
    });
    i32(0)
  });
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(50));
  xs.push(i32(7));
  println(`first_small = ${first_small(xs)}`);
});
export(main);
```

`yo compile … --sanitize address --allocator system` (v0.2.81, its bundled std, 2026-11-30), run:

```text
SUMMARY: AddressSanitizer: double-free
```

The same `first_small` at module level prints `first_small = 7` with no ASan report, and so does the nested one without the `return(x)` inside the loop.

## Root cause

Not traced. The difference between the passing and the failing program is only where `first_small` is defined, so the suspect is the drop plan of a nested function body's early exit: the loop's `into_iter()` took `xs` by value, and a `return` from inside the loop drops the iterator and, it seems, the parameter `xs` the iterator consumed. A test that lands with the fix: the reproducer as a run under ASan, and the `for` case of `tests/contracts-every-return.test.yo` moved back from module level into its test body.

## Fix

None yet.

## Test

None yet.
