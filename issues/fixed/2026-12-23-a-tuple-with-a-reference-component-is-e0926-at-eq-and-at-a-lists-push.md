# A tuple with a reference component is E0926 at `==` and at a list's `push`

**Severity:** S2 — valid programs are refused, and the error is in the prelude's code.

**Status:** fixed; seen on develop 7c281c71f9.

**Found:** 2026-12-23, by lane `array-origins`, in a probe of stores into list elements.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
T :: struct(n : i32);
main :: (fn() -> unit)({
  base := T(n : i32(1));
  mut(h) := ArrayList(Tuple(&T, i32)).new();
  h.push((&base, i32(1)));
});
export(main);
```

`yo check`:

```text
error[E0926]: `lhs.0` is a reference (`&T`): reading the value it refers to is spelled `lhs.0.*`

note: raised here, inside the standard library
     --> std/prelude.yo:9846:56
     |
9846 |     (==) : (fn(lhs : &Self, rhs : &Self) -> bool)((lhs.0 == rhs.0) && (lhs.1 == rhs.1))
     |                                                        ^
```

`t == u` over two locals of type `(&i32, i32)` gave the same error when the report was filed (not re-run).

## Root cause

Read, not traced. The prelude's `impl(…, Tuple(A, B), Eq(Self)(…))` compares `lhs.0 == rhs.0`. At `A := &T` the field is a reference, and a read of a reference field as a value is spelled `.*` (E0926), so the body does not check at that instance. The impls for the other arities, and `Ord`'s, read their elements the same way. Why `push` evaluates the comparison was not looked at.

## Workaround

Put the tuple in a struct: `ArrayList(G(Tuple(&T, i32)))` checks.

## Fixed, 2026-12-28

The prelude's `Eq` for tuples of arity 2 to 4 calls the element type's `==` with the two
fields lent (`A.(==)(&lhs.0, &rhs.0)`), as `Ord`'s `cmp` does, so a `&T` component compares
the values it refers to, as Rust's `&T: PartialEq` does. Test:
`tests/tuple-trait-impls.test.yo`, "a tuple with a reference component compares the values
it refers to".
