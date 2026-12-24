# An array of a type parameter gives its caller nothing

**Severity:** S1

**Status:** FIXED

`yo check` accepted a caller that keeps an element after what it points at has ended:

```yo ignore
f :: (fn(generic(T : Type), d : &Array(S(T), usize(2)), x : T, where(T <: Copy)) -> Option(T))(.Some(d(usize(0)).v));
// { b := Box.new(i32(2)); l := [S(&i32)(v : &b.*), …]; o = f(&l, &a.*); }; then `o` is read
```

AddressSanitizer: `heap-use-after-free`. The store (`d : &mut Array(Option(T), n)`, `x : &S(T)`) and the array taken by value are the same.

## Root cause

`type_var_ids_of` (`src/evaluator/utils.yo`) lists the type variables that a slot mentions, and a call relates two slots that share one. It had no arm for an array or a slice, so `&Array(S(T), n)` shared nothing with `Option(T)`.

## Fix

The two arms.

Tests: `tests/origins/unsound/array-of-a-type-variable-*.yo`.
