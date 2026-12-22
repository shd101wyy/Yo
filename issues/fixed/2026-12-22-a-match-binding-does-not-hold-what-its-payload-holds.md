# A match binding does not hold what its payload holds

**Severity:** S1: `yo check` accepts a store of a reference read out of a by-value `match` binding, or out of a value captured by an `io.async` body, under an origin it does not have. The reader's next use is a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

`tests/origins/unsound/array-iterator-item-stored.yo`, in short:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin, I : Type), a : &mut &(T, p), it : &mut I, where(I <: Iterator(Item := Array(&(T, q), usize(1))))) -> unit)({
  match(it.next(), .Some(w) => { a.* = w(usize(0)); }, .None => ());
});
```

`yo check` exits 0. Compiled with `--sanitize address` and run with a `q` that ends first: `AddressSanitizer: stack-use-after-scope`. `array-element-stored-in-async.yo` is the captured form.

## Root cause

A by-value `match` binding and a by-value capture record the origins of what they took (`note_ref_payload_held`). Only a read of the binding as a reference asked for them (`_ref_payload_held_of`). A read of a part of it, `w(i)` or `w.r`, went through `origin_held_by` and `_origin_held_into`, which looked at the binding's holder roots alone. A binding that is no reference has none, so the element held nothing and the store was not judged.

## Fix

Both add the recorded payload origins (`_payload_held_into`).

## Tests

`tests/origins/unsound/array-element-stored-in-async.yo`, `array-iterator-item-stored.yo`.
