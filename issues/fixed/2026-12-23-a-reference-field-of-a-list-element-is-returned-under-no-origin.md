# What a reference field of a list's element refers to cannot be returned under its own origin

**Status:** fixed (v0.2.94). Tests: `tests/origins/unsound/field-origin-at-instance-list-pos.yo` and its refused twin.

**Severity:** S2: a valid function is refused, and no origin can be written for its result but the list's.

- Filed: 2026-12-23, with the fix of `issues/fixed/2026-12-23-a-reference-field-returned-by-a-function-is-judged-by-the-constructors-parameter-name.md`. v0.2.92 refuses it as well.

## Reproducer

`issues/repros/2026-12-23-a-reference-field-of-a-list-element-is-returned-under-no-origin.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
V2 :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(String, p), b : &(String, q)));
f :: (fn(generic(p : Origin, q : Origin), xs : &ArrayList(V2(q, p))) -> &(String, q))(&xs(usize(0)).a.*);
main :: (fn() -> unit)({
  println("ok");
});
export(main);
```

```text
error[E0923]: This projection's result is declared `&(T, q)`, and this place is reached from `xs`, which that origin does not name: a result points only into the places its origin lists.
```

The element is a `V2(q, p)`, so `xs(usize(0)).a.*` points into `q`. The same program over an `Array(V2(q, p), 2)` is accepted.

## Root cause

An element of an `ArrayList` is the result of a call of its `index`, and the type recorded for that result has its origins elided (origins never specialize a method). The field's origin is then unknown, and the check falls back to the place that the call lends, `xs`. An array's element has its type from the array's own.

## Test

`tests/origins/unsound/field-origin-at-instance-list.yo` holds the wrong declaration, `p`, to E0923. The program above is the row to add with the fix.
