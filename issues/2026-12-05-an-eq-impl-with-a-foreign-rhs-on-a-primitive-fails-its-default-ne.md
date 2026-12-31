# An `Eq(Rhs)` impl with a foreign `Rhs` on a primitive receiver fails its default `!=` with E0610

**Severity:** S2: a valid impl is rejected. `impl(i32, Eq(bool)((==) : …))`
without its own `!=` is E0610 at the impl, whether or not the program uses
`!=`. The same impl on a struct receiver compiles and runs. Writing the `!=`
member out is the workaround.

**2026-12-31:** with yo-b1b (e298e7ce56) the `Eq(bool)` form below is now refused by the orphan rule (E0643), so it no longer shows the fault. With a right-hand type of the program's own the default `!=` still fails with E0610:

```yo ignore
B :: struct(v : bool);
impl(i32, Eq(B)((==) : ((lhs, rhs) -> ((lhs.* > i32(0)) == rhs.v))));
```

**Found:** 2026-12-05, writing `tests/primitive-operator-impl-body.test.yo`
for
`issues/fixed/2026-12-05-an-operator-impl-on-a-primitive-receiver-is-lowered-as-the-c-operator-not-its-body.md`,
with the v0.2.83 seed on develop `aac437f56`.

## Reproducer

```yo
{ println } :: import("std/fmt");
impl(i32, Eq(bool)((==) : ((lhs, rhs) -> ((lhs.* > i32(0)) == rhs.*))));
main :: (fn() -> unit)({
  (n : i32) = i32(5);
  (b : bool) = true;
  r := i32.(==)(&n, &b);
  println(`${r}`);
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o t
error[E0610]: No matching call found with arguments:
not((Self.(==))(lhs, rhs))
    --> tmp/fixme.yo:2:11
  2 | impl(i32, Eq(bool)((==) : ((lhs, rhs) -> (((lhs.(*)) > i32(0)) == (rhs.(*))))));
help: run `yo explain E0610` for more information

note: raised in the default body of "!=", which trait (== : fn(lhs : &Self, rhs : &bool) -> bool, != : fn(lhs : &Self, rhs : &bool) -> bool) gives i32 because this impl does not provide it
    --> std/prelude.yo:760:13
760 |             not(Self.(==)(lhs, rhs))
```

The receiver `char` (which has no `ComptimeEq`) fails the same way. The struct
version passes and prints `true`:

```yo
{ println } :: import("std/fmt");
S :: struct(v : i32);
impl(S, Eq(S)((==) : ((lhs, rhs) -> (lhs.v == rhs.v))));
impl(S, Eq(bool)((==) : ((lhs, rhs) -> ((lhs.v > i32(0)) == rhs.*))));
main :: (fn() -> unit)({
  s := S(v : i32(5));
  (b : bool) = true;
  println(`${s != b}`);
});
export(main);
```

## Cause (located, not yet confirmed)

The default `!=` body calls `Self.(==)(lhs, rhs)` with `Self = i32` and
`rhs : &bool`. A static member access resolves `Type.member` to one FuncVal
in `_try_resolve_associated_type` (`src/evaluator/exprs/property-access.yo`),
unless the type has more than one registered entry of that name. In that case
it defers to the call, which picks the overload by argument types
(`_select_matching_overload`). The struct receiver takes the deferral, so
`Eq(bool)`'s `==` is chosen. The primitive receiver does not: `Self.(==)`
commits to the prelude's `Eq(i32)` member (`rhs : &i32`), and the `&bool`
argument fails, so `not(…)` has no matching candidate. Why the deferral misses
the primitive still has to be confirmed. The likely reason is that the
primitive's `==` entries are counted under a different key
(`get_assoc_type_entries` over the exact instantiation).

## Fix direction

Make `Type.(op)` on a primitive receiver defer to argument-based selection
whenever the receiver has more than one member of that name, as it does for
a struct. Test: the reproducer above, with no `!=` member, prints `true`.
