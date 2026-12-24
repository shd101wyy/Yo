# `ArrayList(&T).remove(i)` emits a pointer to its local, and the C does not compile

**Severity:** S2 — a program that `yo check` accepts fails in the C compiler. It compiled in v0.2.92.

**Found:** 2026-12-24, by lane `deref-store-root`.

## Reproducer

`issues/repros/2026-12-24-array-list-remove-at-a-reference-element-type-emits-a-pointer-to-its-local.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  n := i32(1);
  mut(xs) := ArrayList(&i32).new();
  xs.push(&n);
  a := Option(&i32).Some(xs.remove(usize(0)));
  match(a, .Some(r) => println(`${r.*}`), .None => ());
});
export(main);
```

```text
error: incompatible pointer types assigning to 'const int32_t *' (aka 'const int *') from 'const int32_t **' (aka 'const int **'); dereference with *
      _temp = (&__yo_v_elem);
```

## Where

`remove` (`std/collections/array-list.yo`) reads the element with `elem := __yo_ptr_read(hole)` and gives `elem` out of a `match` arm. At `T := &i32` the local already is the reference, and the arm's value takes its address.

| Compiler | Result |
| --- | --- |
| v0.2.92 | compiles and runs |
| `4e598b7d03` (lane `v93-instance-field-origins`) | compiles and runs |
| develop `1bd49c6c1b` with one origins commit of another lane on top | this error |

Not bisected between the last two.

## Fix

Open. A call of `remove` on an `ArrayList(&i32)`, compiled and run, belongs in `tests/collections/array-list.test.yo`: the suite has none.
