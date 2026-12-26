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

## Root cause (not traced to the end)

The closure takes its parameter type from the slot, `Array(u8, N)`, and keeps it: `N := 3` is known only from the other argument,
and nothing writes it into the closure's own parameter. A length is a name in the array type and no type variable, so the walks
that collect a slot's variables do not see it either. `2026-12-25-a-closure-parameter-over-a-phantom-type-variable-emits-c-that-does-not-compile`
is the same shape with a type variable that no field mentions.

Beside it, codegen prints `// Unknown type: …` for a type that it cannot name, where it should report an internal compiler
error with the closure's position.

## Test

The reproducer, compiled and run. `tests/opaque-hidden-type-slot.test.yo` ("a function literal's parameter type at a slot that is
not known yet") asks only for the type of such a call; it can call it once this is fixed.
