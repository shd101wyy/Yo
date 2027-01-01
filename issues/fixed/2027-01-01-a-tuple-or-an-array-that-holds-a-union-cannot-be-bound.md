# A tuple or an array that holds a union cannot be bound

**Severity:** S2: a valid program is refused.

**Since:** v0.2.98 at the latest. **Fixed:** v0.2.100. Test: `tests/union-fields.test.yo`.

```yo
W :: union(a : i32, b : u32);
main :: (fn() -> unit)({
  s := (W(a : i32(1)), i32(2));
  _ := s;
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `W(a : i32(1)), i32(2)`, whose type `Tuple(0 : W, 1 : i32)` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
```

The tuple is made there, so it is moved into `s`. `a := [W(a : i32(1)),]` is refused in the same way. With a struct that is neither `Copy` nor `Clone` in place of the union both are accepted, and `w := W(a : i32(1))` is accepted too. The help asks for `derive(Tuple, Copy, Clone)`, which is no fix: `derive` takes structs and enums.

## Cause and fix

A union copies its raw bits without a `Copy` impl, as in C. A tuple and an array asked for the `Copy` impl of each part, so one that holds a union was no `Copy` type, and nothing tracked its owner either, since no part needs a drop. It copies now when each part does (`_a_part_lacks_copy`, `src/evaluator/trait-checking.yo`).
