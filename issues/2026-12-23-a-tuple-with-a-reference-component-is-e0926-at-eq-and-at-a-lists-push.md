# A tuple with a reference component is E0926 at `==` and at a list's `push`

**Severity:** S2: valid programs are refused, and the error is in the prelude's code. Two tuples such as `(&T, i32)` cannot be compared, and an `ArrayList(Tuple(&T, i32))` cannot take an element.

**Found:** 2026-12-23, by lane `array-origins`, in a probe of stores into list elements. v0.2.91 has it.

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

```text
error[E0926]: `lhs.0` is a reference (`&T`): reading the value it refers to is spelled `lhs.0.*`
note: raised here, inside the standard library
     --> std/prelude.yo:9703:56
     |
9703 |     (==) : (fn(lhs : &Self, rhs : &Self) -> bool)((lhs.0 == rhs.0) && (lhs.1 == rhs.1))
```

The same error comes from `t == u` over two locals of type `(&i32, i32)`. The list's constructor alone, reading `t.1` of a local tuple, and a list of structs that hold such a tuple all check.

## Cause (read, not traced)

`impl(…, Tuple(A, B), Eq(Self)(…))` compares `lhs.0 == rhs.0`. At `A := &T` the field is a reference, and a read of a reference field as a value is spelled `.*` (E0926), so the body does not check at that instance. The impls for arity 3 and 4, and `Ord`'s, read their elements the same way. Why `push` evaluates the comparison was not looked at.

## Workaround

Put the tuple in a struct: `ArrayList(G(Tuple(&T, i32)))` checks.
