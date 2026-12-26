# An array of arrays drops only its diagonal

**Severity:** S1 (leak; a drop past the end when the inner array is the longer one). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
pair :: (fn() -> Array(String, usize(2)))([String.from("abc"), String.from("abcd")]);
(x : Array(Array(String, usize(2)), usize(2))) = [pair(), pair()];
```

LeakSanitizer reported the elements off the diagonal.

## Cause

The drop of an array is a C loop over `i`, and an element that is an array drops
in a loop inside it, also over `i`: the place was `((x).data[i]).data[i]` with
both subscripts the inner variable. With an inner length above the outer one the
first subscript leaves the array.

## Fix

Each loop counts with a fresh name (`src/codegen/exprs/drop-dup.yo`).

Test: `tests/task-array-places.test.yo`.
