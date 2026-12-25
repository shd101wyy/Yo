# An `impl` generic over an origin or a `usize` alone does not find a sibling left to its default

**Severity:** S2 — a valid program is refused with E0610. Since `Index` states its bound (#2760), that is every `Index` impl over such a type that writes no `has_index`.

**Status:** FIXED (v0.2.94). Found 2026-12-25 by the origins corpus on develop, row
`tests/origins/unsound/element-read-own-index-pos.yo`. The published v0.2.93 has the defect for a trait of the program's
own.

```yo
Tr :: trait(
  (ok : (fn(self : &Self) -> bool)) ?= (self -> true),
  get : (fn(self : &Self, requires(self.ok(), "ok")) -> i32)
);
A :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : Option(&(i32, p))));
impl(generic(p : Origin), A(p), Tr(get : (fn(self : &Self) -> i32)(i32(1))));
```

```
error[E0610]: No method "ok" on A(origin(p)): the type has no field or method with that name.
```

A call of `self.ok()` in the body of `get` fails the same way.

| The impl's binders | Before |
| --- | --- |
| `p : Origin`; `p : Origin, q : Origin`; `N : usize` | E0610 |
| `T : Type`; `T : Type, p : Origin` | accepted |
| none | accepted |

## Root cause

A generic impl collects its members into one registry entry, and adds the trait's `?=` defaults after the last written
member (`src/evaluator/values/impl.yo`, "Fill trait `?=` DEFAULT methods"). A member's body over an open type waits for
an instance, when the entry is complete. An origin and a `usize` leave the types concrete, so such an impl's members are
evaluated where the impl is written. A lookup there finds the written siblings
(`force_in_flight_field`), and not a default.

`in_flight_instance_members`, added by #2750 for the member that hides behind another instance's, does supply the
default. Its caller `_add_in_flight_instance` (`src/env.yo`) returned at once when the lookup had found nothing.

## Fix

The caller asks in that case too, for a method call and for `Self.m()`, and a lookup that found nothing makes the member
of the impl being evaluated a candidate.

Test: `tests/trait-default-origin-impl.test.yo`: one origin, two, an origin beside a type, a `usize`, `Index` and
`IndexMut`, a bound over such a type, and a default that the impl writes after its caller.
