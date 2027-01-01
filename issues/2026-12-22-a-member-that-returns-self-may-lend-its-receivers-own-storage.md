# A member that returns `Self` may lend a parameter's storage when a definition, or the impl header, elides a `&` of `Self` (use after free in safe code)

**Severity:** S2 — a valid program is refused: an impl member typed `-> Self` that hands on a reference its receiver holds (`r : self.r`) is E0923 when the header does not name the origin. The unsound program this issue was filed for (S1) is refused since v0.2.93.

- Filed: 2026-12-22, found while building O7-c (`plans/verdicts/VERDICTS-131-what-an-impl-member-may-return.md`).
- Status: open for the honest member only. The member that lends its receiver's storage is refused since v0.2.93 (O7-d, `plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md` §4), and the reproducer and the form through a header were refused again on 2027-01-01 (v0.2.100). The root, a definition that hides an origin, goes with O2-d.

## Reproducer

`issues/repros/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.yo`. The part that matters:

```yo
H :: struct(own : Box(i32), r : &i32);
Dupl :: trait(dupl : (fn(self : &Self) -> Self));
impl(H, Dupl(dupl : (fn(self : &Self) -> Self)(H(own : Box.new(i32(1)), r : &self.own.*))));
```

Before v0.2.93 `yo check` exited 0. Compiled with `--sanitize address` (seed v0.2.91), the read of `keep.r.*` after `h` is dropped reports `heap-use-after-free`.

## Root cause

`H`'s definition leaves the origin of `r` to elision, so `Self` has one origin that no signature can name. The member's `-> Self` is the trait's result, and O7-c compares two equal types. What is wrong is the body: its result check reads the elided origin inside `Self` as O2's union of the reference parameters, which contains `self`'s own place. A generic caller's result is a plain `T`, which holds what `T` holds and nothing of the call.

The body check cannot tell the two cases apart today: a value read out of `self` (`H(own : …, r : self.r)`, every `derive(Clone)`) and one that lends `self`'s storage are both rooted at `self`.

`_origin_position_excess` (`src/evaluator/values/impl.yo`) therefore accepts two elided origins inside `Self` (`_OriginAt.wanted_self`).

## The same through a header

No definition has to hide an origin. `impl(Pair(Box(i32), &i32), Dupl(…))` over `Pair(A, B) :: struct(a : A, b : B)` leaves the `&` of `Self` elided in the header, and a `dupl` that returns `Pair(…)(a : …, b : &self.a.*)` was accepted too. So was a member that builds `Self` from another parameter (`impl(H, From(&i32)(from : (fn(x : &i32) -> Self)(H(r : x))))`) and one that returns what a closure parameter lends.

## Fix

**Wall, v0.2.93 (O7-d).** `_impl_self_result_origin_wall` (`src/evaluator/values/impl.yo`) refuses the member (E0923) when `Self` holds an origin the header does not name, the trait's result mentions `Self`, and a parameter can lend. It refuses honest members as well: the repair is to declare the origin (`H(p)`), or `derive`. A `derive`, an inherent member and an origin inside a type parameter are untouched.

**Root, v0.2.94 (O2-d).** A type definition names every origin it holds, so `Self` has none a signature cannot name. A header that elides stays walled until the body check reads a type variable's part of the result exactly: `issues/fixed/2026-12-23-a-generic-body-may-return-its-parameters-place-as-a-type-variable-whose-argument-elides-its-origin.md`.

## Test

`tests/origins/unsound/o7d-*.yo`.
