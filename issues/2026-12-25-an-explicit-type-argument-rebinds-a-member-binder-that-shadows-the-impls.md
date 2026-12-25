# An explicit type argument rebinds a member's binder that has the name of the impl's: `A` is `bool` in the body while `self` is `&W(i64)`

**Severity:** S1 — a program that type-checks computes a wrong value (`size_of(A)`), with no Yo diagnostic.

- Filed: 2026-12-25, found by rule V4 of the lowered bodies' validator (`src/yir/validate.yo`) over `tests/higher-kinded-types.test.yo`.
- Affects: develop `ca5ff5db39` (run). Status: open.

## Reproducer

[`issues/repros/2026-12-25-an-explicit-type-argument-rebinds-a-member-binder-that-shadows-the-impls.yo`](repros/2026-12-25-an-explicit-type-argument-rebinds-a-member-binder-that-shadows-the-impls.yo):

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(A : Type),
  W(A),
  sizes : (fn(generic(A : Type, B : Type), self : &W(A), f : (fn(a : &A) -> B)) -> (r : usize))({
    self;
    f;
    (size_of(A) * usize(100)) + size_of(B)
  })
);
main :: (fn() -> unit)({
  w := W(i64)(v : i64(1));
  println(`${w.sizes((fn(a : &i64) -> bool)(a.* > i64(0)))}`);
  println(`${w.sizes(generic(bool), (fn(a : &i64) -> bool)(a.* > i64(0)))}`);
});
export(main);
```

It prints `801` and then `101`. Both calls have `self : &W(i64)`, so `size_of(A)` is 8 in both.

| Binder that the receiver fixes | Call | Result |
| --- | --- | --- |
| `A`, the impl's name too (above) | `w.sizes(generic(bool), f)` | `A := bool`, no diagnostic |
| `C`, a name of its own | `w.other(generic(bool), true)` | `C := i64`, `B := bool` |
| `C` of a free function | `free(generic(bool), &w, true)` | E0601: `it is bool from the other arguments but i64 from argument 1` |

## Root cause

Not traced to a line. With a name of its own, the member's binder is taken as bound by the receiver and the explicit argument goes to the next one; with the impl's name it is not, and the explicit argument is written over it. The conflict check that gives E0601 for a free function does not run for it. The parameter types of the instance are right (`&W(i64)`), so the instance disagrees with its own binder.

`tests/higher-kinded-types.test.yo` relies on the second row's rule with the first row's names (`x.fmap(generic(bool), …)` over `impl(generic(A : Type), Option(A), Functor(Option)(fmap : (fn(generic(A : Type, B : Type), …))))`): its bodies never read `A`, so it passes.

## Fix shape

Treat a member's binder that the receiver fixes alike whatever its name is, and run the conflict check on it.

## Test

The reproducer prints `801` twice; `YO_YIR=all yo check tests/higher-kinded-types.test.yo` refuses no body (five today).
