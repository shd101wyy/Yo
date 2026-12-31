# A closure parameter over an array of a generic length emits C that does not compile

**Severity:** S2: a legal generic call passes `yo check` and its C does not compile. A named function in the closure's place
compiles.

- Filed: 2026-12-26, found while testing function literals with a written parameter type at slots that are not known yet.
  The released v0.2.94 does the same.

## Reproducer

```yo
ap :: (fn(generic(N : usize), v : Array(u8, N), f : Impl(Fn(x : Array(u8, N)) -> usize)) -> usize)(f(v));
main :: (fn() -> unit)({
  n := ap(Array(u8, usize(3)).fill(u8(1)), x => usize(x(usize(0))));
  n;
});
export(main);
```

```text
fixme.c:1034:1: error: invalid storage class specifier in function declarator
```

The error is three lines below its cause, a `//` comment that swallows the end of the closure's prototype:

```text
static inline size_t closure_yo_id_…(void* closure_context, // Unknown type: Array(u8, N) __yo_v_x);
```

It is the same with the type written, `(x : Array(u8, usize(3))) => …`, and when `ap` never calls `f`. With
`first :: (fn(x : Array(u8, usize(3))) -> usize)(…)` passed for the closure, the program compiles and runs.

## Root cause

A length is a name in the array type and no type variable. The walks that collect the open names of a slot did not see it, so `N` stayed in the
closure's parameter type.

## Fix

`_open_lengths_into` (`src/evaluator/types/function.yo`) also reads the signature of a function bound. An argument at such a slot is matched after
the others, and the length that they gave is written into its slot (`_fv_refine_closure_expected`, `src/evaluator/calls/function.yo`).

## Test

`tests/closure-parameter-binders.test.yo`: one length, two lengths, a length with a type variable, lent.
