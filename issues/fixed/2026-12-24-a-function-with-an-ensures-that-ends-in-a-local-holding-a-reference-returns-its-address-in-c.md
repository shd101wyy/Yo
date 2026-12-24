# A function with an `ensures` that ends in a local holding a reference returns the local's address in C

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler: `ArrayList(&i32).remove`, and every
generic function with a run-time `ensures` whose body ends in a local, at `T := &U`. v0.2.92 compiles it; develop did
not from #2666 (`77d92f9f73`) on.

**Found by:** the deref-store-root lane, 2026-12-24, on the commit chosen for v0.2.93.

## Reproducer

```yo
{ println } :: import("std/fmt");
same :: (fn(generic(T : Type), x : T, k : usize, ensures(k > usize(0))) -> (r : T))({
  y := x;
  y
});
main :: (fn() -> unit)({
  n := i32(7);
  println(`${same(&n, usize(1)).*}`);
});
export(main);
```

## Observed

```text
error: incompatible pointer types assigning to 'const int32_t *' from 'const int32_t **'; dereference with *
```

The emitted line is `result = (&y);`, where `y` is a `const int32_t *` already.

## Cause

Where an `ensures` is checked at run time, the function's result is bound with its type. Since #2666 such a binding
notes the names its result chain ends in (`result_chain_names`), so that a `match` payload's name is emitted as the
pointer it holds. `chain_leaf_pointer_code` (`src/codegen/exprs/dispatch.yo`) took the address of the C of every noted
name. That is right for a reference binding, whose C is the place it refers to, and wrong for a local whose own value is
the reference: its C is the pointer.

## Fix

`chain_leaf_pointer_code` asks what the name reads (`_reads_a_held_reference`): a binding whose value type is the type
the leaf yields is emitted as it is.

Test: `tests/exit-reference-value.test.yo`.
