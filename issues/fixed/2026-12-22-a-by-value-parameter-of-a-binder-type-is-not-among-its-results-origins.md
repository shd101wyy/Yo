# A by-value parameter of a binder type is not among its result's origins

**Severity:** S2 — a valid function is refused (E0923) at a reference type argument.

**Status:** fixed in v0.2.100.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

```yo
G :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
_mk :: (fn(generic(E : Type), e : E) -> G(E))(G(E)(v : e));
main :: (fn() -> unit)({
  x := i32(1);
  g := _mk(&x);
  _ := g;
});
export(main);
```

`yo check`:

```text
error[E0923]: Cannot return a value holding `e`: the result is declared `G(&i32)`, whose origin does not name `e`, and a result points only into the places its origin lists.
  --> fixme.yo:2:47
  |
2 | _mk :: (fn(generic(E : Type), e : E) -> G(E))(G(E)(v : e));
  |                                               ^
```

## Root cause

`return_check` (`src/evaluator/utils.yo`) judges a specialized body by the definition's result type, `G(E)`. It asks whether the origins that type spells list the root `e`. A definition typed over a binder spells none, although `G(E)` holds an `E` and `e` is one. An array hides the refusal for another reason: its element's origins are named nowhere (`issues/fixed/2026-12-22-the-origins-of-an-arrays-element-type-are-named-nowhere.md`).

## Fix

A by-value parameter is in the result when a binder of its type is one the result's type holds by value. A binder under a reference of the result (`&(E, p)`) does not count. The origins a call solved for the callee's own binders are then not a declaration on the value: `mut(h) := _mk(&x); h = _mk(&y);` must not be "fixed to `x`". A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Test: the reproducer as an accepted row of `tests/origins/unsound/`, with rejected twins for another parameter.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-by-value-parameter-of-a-binder-type-is-not-among-its-results-origins.yo` (`scripts/origins-unsound.sh`).
