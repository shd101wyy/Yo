# A `dyn(...)` of a type whose impl stands below is refused

**Severity:** S2: a valid program is refused; swapping two definitions accepts it.

**Status:** FIXED 2027-01-01 (v0.2.100). Found while `impl` statements with several parts were made an impl for each part.

## Reproducer

```yo
{ Display } :: import("std/fmt");
{ Error, AnyError } :: import("std/error");
Refusal :: struct();
refuse :: (fn() -> AnyError)(dyn(Box.new(Refusal())));
impl(Refusal, Display(fmt : ((self, f) -> f.write(&`no`))));
impl(Refusal, Error());
main :: (fn() -> unit)(());
export(main);
```

```
error: Type Refusal does not implement the trait Error required by Dyn(Display, Error).
```

With the two impls above `refuse`, or with one statement `impl(Refusal, Display(...), Error())` in either place, it is accepted.

## Root cause

`_require_dyn_traits_implemented` (`src/evaluator/values/dyn.yo`) asked the registry alone. The impl of `Display` happened to be there, because another check of the same expression forces it.

## Fix

A trait that is missing has its pending impls of the type evaluated first (`force_pending_trait_impls_for_type_name`), as the other checks of a trait do.

## Test

`tests/lazy-toplevel-bindings.test.yo`, "a dyn of a type whose impls stand below".
