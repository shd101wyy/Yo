# A store through a lent element does not join its collection

**Severity:** S1: `yo check` accepts a call that stores a reference in an element of a collection which outlives what the reference points into. The collection's next read is a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. The v0.2.92 candidates accept it for `Array` and for `ArrayList`.

## Reproducer

`tests/origins/unsound/list-element-lent-to-a-store.yo` and `array-element-lent-to-a-store.yo`, in short:

```yo ignore
_set :: (fn(generic(x : Origin), d : &mut&(T, x), v : &(T, x)) -> unit)({ d.* = v; });
{
  xs := T(n : i32(7), m : i32(0));
  _set(&mut h(usize(0)), &xs);
};
v := h(usize(0));
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. The same call over a field, `_set(&mut h.r, &xs)`, is E0911.

## Root cause

`lend_through` (`src/evaluator/calls/function.yo`) joins what a callee may store into the holder that a `&mut` argument belongs to. It found the holder with `_field_path_root`, which walked field steps only, so `h(i)` had no holder and nothing was joined.

## Fix

`_field_path_root` walks an element step too: a read of an array's element or of an `Index` impl's. The join never replaces what the holder held.
