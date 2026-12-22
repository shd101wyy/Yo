# A by-value parameter of a binder type is not among its result's origins

**Severity:** S2: a valid function is refused (E0923) at a reference type argument. `Cell(&i32).new(&x)` does not check, and neither does a user's `mk : fn(generic(E : Type), e : E) -> G(E)` at `E := &T`.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

```yo ignore
G :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
_mk :: (fn(generic(E : Type), e : E) -> G(E))(G(E)(v : e));
main :: (fn() -> unit)({
  x := i32(1);
  g := _mk(&x);
  _ := g;
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `e`: the result is declared `G(&i32)`, whose origin does not name `e`, and a result points only into the places its origin lists.
```

## Root cause

`return_check` (`src/evaluator/utils.yo`) judges a specialized body by the definition's result type, `G(E)`. It asked whether the origins that type spells list the root `e`. A definition typed over a binder spells none, although `G(E)` holds an `E` and `e` is one.

An array hid the refusal: its element's origins were named nowhere, so `Array(E, n)` passed for the wrong reason.

## Fix

`_binder_value_in_result`: a by-value parameter is in the result when a binder of its type is one the result's type holds by value. A binder under a reference of the result (`&(E, p)`) does not count.

A value from such a call then took the solved origin as a declaration, so `mut(h) := _mk(&x); h = _mk(&y);` was E0923 "fixed to `x`". `_elide_inferred_origins` removes the origins a call solved for the callee's own binders from the result's type. The value's origins are what its arguments hold, as for any call. The solved origins are kept beside the call (`_note_call_solved_origins`), because they also say which arguments the result may point into. Type arguments the program writes keep theirs, and so do origins behind a reference or in a type that holds a cell.

## Tests

`tests/origins/unsound/binder-result-by-value-pos.yo`, `binder-result-other-parameter.yo`, `array-holder-flow-pos.yo`, `array-element-assigned-pos.yo`.
