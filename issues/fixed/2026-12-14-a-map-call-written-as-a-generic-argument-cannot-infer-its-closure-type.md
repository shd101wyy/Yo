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

## Fix

Fixed 2026-12-16 on `v0291/s2-gen` (lane v91-s2-gen, Claude Opus 5.5). The shape is wider than `zip`. Any closure
adapter whose call has an expected type that is a type variable nothing has bound yet was E0613. For example, a
`-> Impl(Iterator)` or `-> Impl(Iterator(Item := i32))` body ending in `.map(x => …)` or `.filter(x => …)` failed
the same way. A named function passed instead of the closure did not.

The root cause, found with probes at Steps 7, 10 and 12 of `try_to_call_function_with_arguments`
(`src/evaluator/calls/helper.yo`):

- A closure argument resolves the adapter's `F` through a resolution chain only: `F`'s env slot keeps its self-marker
  after Step 7, with or without an expected type. The result Step 9 builds carries the resolution.
- With an expected type, Step 10 synthesizes the result against it and then re-reads the result from the env
  (`evaluate_function_return_type_again`). That re-read lost the chain, so `F` was unresolved in the result again, and
  Step 12 reported E0613.
- The doc's guess was close but named the wrong site. The expected type does not stop the closure from fixing `F`. It
  is the re-read after the synthesis that un-fixes it.

Step 10 now keeps the result it had before the synthesis when the re-read result names more unresolved type variables
(`_unresolved_some_count`). The expected type can add to what the arguments fixed, but it never takes anything back.

## Test

`tests/iterator-combinators.test.yo`, "a closure adapter at an unbound type variable infers its closure type". It
covers `zip` of a `map` written in place, an `Impl(Iterator(Item := i32))` body ending in a `map`, and an
`Impl(Iterator)` body ending in a `filter`. The unzip test's workaround binding is now inlined. Before the fix (a stage
1 of `06323fc7f` + this lane's other fixes) the file is E0613, with 81 of 81 failed. After it, 81 of 81 pass.
