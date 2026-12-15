# A `map` call written as a generic argument cannot infer its closure type

**Severity:** S2 — `a.zip(b.map(f))` is rejected with E0613 although the same `b.map(f)` bound to a local first compiles; the workaround is the extra binding.

Found 2026-12-14 writing the `unzip` test (`v0290/std-filler`), develop `8f192757d`, v0.2.88 seed.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  n := (i32(0) .. i32(3)).zip((i32(0) .. i32(3)).map(x => (x * i32(2)))).count();
  assert(n == usize(3), "three pairs");
});
export(main);
```

```
$ yo check tmp/fixme.yo
error[E0613]: Cannot infer the type parameter "F" of this call: it appears in the result type IterMap(I : (Iterator), B, F : (FnMut(A) -> B)), and neither an argument nor the expected type determines it. Annotate the binding the result lands in, or pass the type with generic(...).
  --> tmp/fixme.yo:3:49
```

The same program with the inner call bound first passes `yo check`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  doubled := (i32(0) .. i32(3)).map(x => (x * i32(2)));
  n := (i32(0) .. i32(3)).zip(doubled).count();
  assert(n == usize(3), "three pairs");
});
export(main);
```

## Root cause (not confirmed)

`zip` takes `sink(other) : J` with `J` a method-level `generic` bounded by
`Iterator(Item := B)`. Evaluated as that argument, the inner `map(...)` call
has an expected type (the still-open `J`), and its `F` is the closure
argument's type. The E0613 text says neither the argument nor the expected
type determines `F`, so the inner call's inference appears to consult the
open expected type and stop before it reads `F` off the closure literal; as a
statement's right-hand side (no expected type) the closure fixes `F` as
usual. The site to read first is where E0613 is raised for a result-type
parameter and how it treats an expected type that is itself an unbound
generic.

## Fix (not done here)

Infer the inner call's parameters from its arguments when the expected type
is an unbound generic, and add both programs above to a test in `tests/`
(before: the first is E0613; after: both pass).
