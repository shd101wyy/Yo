# An array literal with one array element is read as a slice type

**Severity:** S3 (a right program is rejected; bind the array with two steps instead). v0.2.94 has it.

```yo ignore
(a : Array(Array(i32, usize(3)), usize(1))) = [[i32(1), i32(2), i32(3)]];
// error[E0605]: Array element type mismatch: Expected type: Array(i32, 3), Given type: i32
b := [[i32(1), i32(2), i32(3)]];
// error: Expected a type for the slice's element
r := [i32(1), i32(2), i32(3)];
(c : Array(Array(i32, usize(3)), usize(1))) = [r];
// error: Expected a type for the slice's element
```

Two elements work (`[[i32(1), i32(2)], [i32(3), i32(4)]]`).

## Cause (read from the messages, not traced)

`[x]` is also the spelling of the slice type `[T]`. With one element the bracket
is taken for the type before the expected type is asked.

Found while writing `tests/task-array-places.test.yo`.
