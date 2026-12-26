# Should a refined type be accepted as a type argument?

A refinement written inside another type is a promise that nothing checks or counts.

A refinement `refine(T, p)` rides a function's signature: each refined parameter is a clause, which `yo check` counts as unchecked and a call site will owe to the prover. Inside another type it says nothing. `ArrayList(Positive(i32))` is `ArrayList(i32)`, a value that comes out of one is a plain `i32` (`tests/refined-types.test.yo`, `tests/spec/fixtures/negative/refine-container-values-are-plain.yo`), and `xs.push(i32(-1))` is accepted without a word:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ Positive } :: import("std/spec/numeric");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(Positive(i32)).new();
  xs.push(i32(-1));
});
export(main);
```

The same holds for a part of a tuple, an element of an array, a pointee, and the `at : R` of a struct, which is written and read nowhere.

## Who writes such types today

Counted on develop df41513d36, without the tests of refined types themselves:

| Where | Uses |
| --- | --- |
| `std` | 8 functions: the gates of `std/spec` return `Option(R)` (`check_non_zero`, `check_bounded`, `check_positive`, `check_negative`, `check_non_negative`, `check_non_positive`, `check_even`, `check_odd`) |
| `src` | none |
| `tests` | 2 fixtures with a gate of their own (`nz_check` in `valid/spec-alias-generic.yo` and `valid/spec-alias-runtime.yo`) |
| `docs` | the manual names the gates' `Option(Refined)`, in both languages |

No list, map, set, tuple or array of a refined type is written anywhere.

## The two answers

**(a) Refuse it.** A refined type as a type argument, a tuple's part, an array's element or a pointee is a coded error: write the plain type, and state the property where the value crosses a function's boundary, with a refined parameter, a `requires` or an `ensures`. The 8 gates change with it, to a result that is checked when it runs:

```yo ignore
check_positive :: (fn(x : &i32) -> (r : Option(i32), ensures(match(&r, .Some(v) => (v.* > i32(0)), .None => true))));
```

**(b) Check it where a value enters.** `xs.push(v)` on an `ArrayList(R)` would owe `p(v)`. The container's type then has to carry `p`, so `ArrayList(R)` and `ArrayList(i32)` are two types again. In a generic body `value : T` has the plain type at `T = R`, so every write in std would need a rule of its own: this was tried and dropped in v0.2.95 (`issues/fixed/2026-12-25-a-refinement-inside-another-type-is-not-equal-to-itself.md`). A write through a `&mut T` or a `*T` would owe it too. And `p` is a `logic` function, which never runs, so before the prover the only effect is one more line in the count.

## Recommendation

(a). Nothing in the tree uses such a type for a container, the error says what to write instead, and the gates' `ensures` tells a caller more than `Option(R)` does: it is checked at run time today and the prover can use it later. (b) can still come with refinements on fields (`plans/backlog/FSTAR_ADOPTION_CANDIDATES.md`, F1): what (a) refuses, a later release can give a meaning.

A field `at : R` of a struct is the same promise. It should be refused with the rest unless F1 lands first.
