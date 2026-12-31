# A type parameter's constant or associated type is the one of another trait

**Severity:** S1 (a wrong value without a word)
**Found:** 2026-12-31, by a generator of traits. In v0.2.97 and before.
**Fixed:** 2026-12-31 (v0.2.99).

```yo ignore
{ println } :: import("std/fmt");
C :: struct(x : i32);
T :: trait((K : i32));
U :: trait((K : i32));
impl(C, T(K : i32(5)));
impl(C, U(K : i32(6)));
f :: (fn(generic(X : Type), x : &X, where(X <: T)) -> i32)(X.K);
g :: (fn(generic(X : Type), x : &X, where(X <: U)) -> i32)(X.K);
main :: (fn() -> unit)({
  c := C(x : i32(1));
  println(`${f(&c)} ${g(&c)}`);
});
export(main);
```

prints `5 5`; `5 6` is right. The order of the two `impl`s decides. The same
holds for:

| Read | Gave | Is |
| --- | --- | --- |
| `Self.K` in a default of `U`, or in a member of `impl(C, U(…))` | `T`'s | `U`'s |
| `size_of(X.I)` with an associated type `I` in both traits | `T`'s | the bound's |
| `X.K` when `impl(generic(A : Type), A, T(…))` exists | `T`'s | `U`'s |
| `X.Out` under `X <: Conv(bool)`, `C` with `Conv(i32)` too | `Conv(i32)`'s | `Conv(bool)`'s |
| `where(X <: U(I := i64))` | E0602, "its associated type I is i32" | met |
| `C.K` | `T`'s | ambiguous |
| the element of `mk : (fn() -> Impl(Iterator))`, with another trait's `Item` on the hidden type | the other trait's, invalid C or a wrong type | `Iterator`'s |
| `c.map(f)` of std, with another trait's `Item` on the type of `c` | the other trait's, E0610 | `Iterator`'s |

Methods and static functions were right (the bound is noted at the call), and
so was `(C <: U).K`.

## Cause

A generic body is evaluated again for each use, and there `X` is `C`. A member
of a type that is no function was then looked for by its name, and the first
registration of the name answered. The check of a bound's associated types
read the registrations by name too, and a generic impl's associated types were
registered once per name.

## Fix

- The evaluation over the type parameter notes the trait that has the member
  at the member's place in the source (`note_trait_member_site`,
  `src/evaluator/types/trait-in-env.yo`); a use takes that trait's member, with
  the trait's arguments as the use binds them (`_member_by_trait`,
  `src/evaluator/exprs/property-access.yo`).
- `Self.K` inside an `impl` of a trait that declares `K` is that trait's.
- `C.K` on a type is the type's own constant, else the only trait's; two
  traits with different values are E0616, as two methods are.
- The associated types of a bound are read from the bound's trait
  (`assoc_type_of_target`, `src/evaluator/trait-checking.yo`).

Test: `tests/member-of-the-named-trait.test.yo`.
