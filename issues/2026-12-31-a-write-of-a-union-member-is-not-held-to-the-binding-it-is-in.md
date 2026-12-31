# A write of a union member is not held to the binding it is in

**Severity:** S2 — a program that writes through a binding without `mut` compiles, and one that writes through a `&T` parameter passes `yo check` and then fails in the C compiler.

**Found**: 2026-12-31, reading `docs/en-US/DATA_TYPES.md`: its union example writes `my_number.j` on a binding declared without `mut`, and nothing rejects it.

## Reproducer

```yo ignore
MyUnion :: union(i : i32, j : i32);
Pair :: struct(i : i32, j : i32);

through_a_borrow :: (fn(u : &MyUnion) -> unit)({
  u.j = i32(3); // accepted; the same write on a `&Pair` is E0908
});

main :: (fn() -> unit)({
  u := MyUnion(i : i32(1));
  u.j = i32(2); // accepted; the same write on a `Pair` is E0917
  through_a_borrow(&u);
});
export(main);
```

`yo check` reports nothing. `yo compile` fails:

```text
error: read-only variable is not assignable
 2532 |  (*__yo_l1).__yo_v_j = ((int32_t)3ULL);
      |  ~~~~~~~~~~~~~~~~~~~ ^
yo: error: compile: C compiler failed (exit 1) on u3.c
```

With a `struct` in place of the `union`, the first write is E0908 and the second is
E0917 (`Cannot write a field of `p`: it is a binding declared without `mut`, so it is immutable.`).
Through an `Rc` the write is rejected as it should be (E0919).

## Root cause

Two walks decide which binding a written place is in, and both step through a value
struct or a tuple only, so a step into a union ends the walk with no binding:

- `_place_root_variable` (`src/evaluator/exprs/assignment.yo`): `in_copy` asks `is_struct_type` or
  `is_tuple_type` of the object of a `.` step. `shared_borrow_param_root_of_place` (E0908) and the
  E0918 check are built on it.
- `_lb_is_value_field_step` (`src/evaluator/utils.yo`): its `match` has the arms `.Struct` and
  `.Tuple`. `place_require_mut` (E0917) and the loan checks of a write (E0911) walk with it.

A union's member lies in the union's own storage, as a struct's field does, so both take a `.Union`
arm. Two members of one union overlap, so for E0911 the step into a union has to stand for the
whole union and not for the one member.

## Fix

Not written. A regression test belongs in `tests/` with the two rejected writes above, a write
through a `mut(...)` binding and a `&mut` parameter that stay legal, and a write of one member
while another member is lent (E0911).
