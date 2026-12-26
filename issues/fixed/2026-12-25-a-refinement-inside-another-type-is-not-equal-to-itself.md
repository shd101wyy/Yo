# A refinement inside another type is not equal to itself, so `ArrayList(Positive(i32))` cannot be a parameter

**Severity:** S2 — a correct program is rejected, and the message shows two identical types.

**Status:** FIXED (v0.2.95). Test: `tests/refined-types.test.yo`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ Positive } :: import("std/spec/numeric");
count :: (fn(xs : ArrayList(Positive(i32))) -> usize)(xs.len());
main :: (fn() -> unit)({
  consume(count(ArrayList(Positive(i32)).new()));
});
export(main);
```

`yo check`, v0.2.93 (the predicate's number differs from run to run):

```
error[E0605]: Type mismatch for parameter "self":
- Expected: ArrayList(refine(i32, @65000000))
- Got     : ArrayList(refine(i32, @65000000))
These are two different declarations with the same name.
```

A raw pointer has it too: `id :: (fn(p : *R) -> *R)(p)` is E0604, "Function body has type `*(refine(i32, @70000000))`, but the declared result type is `*(refine(i32, @70000000))`", and `p.add(n)` on a `*R` is E0605.

With that alone repaired, `xs.push(i32(3))` on an `ArrayList(R)` was still E0601: "Incompatible types for field "value": Expected: *(refine(i32, @53000000)), Given: *(i32)".

## Cause

`_compat_impl` (`src/types/compatibility.yo`) compares two types by their node. The functions that call it take the outermost refinement off both sides first, so a refined parameter or result is judged as its plain type. A refinement under another type constructor reached `_compat_impl` itself, which had no arm for `RefineT`: the last arm said the two types differ.

The second error has another source. A binding erases the refinement of its type (`src/env.yo`), so in a generic body the address of a `value : T` is a `*(i32)` where the declared type says `*(R)`.

## Fix

A refinement rides a function's signature and is no part of any other type (`docs/en-US/FORMAL_VERIFICATION.md`, "Refinement types").

- `_compat_impl` takes the refinements off both sides at every level, not only at the outermost, and `type_key` spells a refinement as the type it refines. So `*(R)` is `*(i32)`, and `(a, b)` is a `Tuple(i32, R)`.
- The struct, enum or trait that a type constructor declares over `R` is the one over the plain type: `ArrayList(Positive(i32))` is `ArrayList(i32)`, `Eq(R)` is `Eq(i32)` (`evaluate_comptime_fn_call`, `src/evaluator/calls/comptime-fn.yo`). A first version kept the two apart. Every binding in a generic body has the plain type, so `HashMap(i32, R).insert`, `Box(R).new` and `HashSet(R).insert` were rejected inside std, one after the other.
- A function type is the exception, and is compared as before: a function over `R` does not take what a slot over `i32` passes (`_refinement_flows`).
- `t_refine_inner` takes every refinement off, not only the outermost of `refine(refine(T, p), q)`.

What an `ArrayList(R)` holds is judged nowhere: no command reads the refinement of an element, and none did before.
