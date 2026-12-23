# A struct with one `static` field and one borrowed field accepts only static values

**Severity:** S2

**Found:** 2026-12-23, by lane `deref-store-root`, writing `tests/origins/unsound/param-origin-by-value-static-field-pos.yo`. v0.2.91 has it. A false rejection: no program is accepted wrongly.

**Fixed:** 2026-12-23.

## Reproducer

`issues/repros/2026-12-23-a-struct-with-one-static-field-and-one-borrowed-field-accepts-only-static-values.yo`:

```yo
{ println } :: import("std/fmt");
G :: i32(7);
Mix :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(k : &(i32, static), r : &(i32, p)));
main :: (fn() -> unit)({
  x := i32(1);
  m := Mix(x)(k : &G, r : &x);
  println(`${m.k.*} ${m.r.*}`);
});
export(main);
```

```
error[E0923]: Cannot keep this value in `m`: its type is declared over the empty origin `static` (`Mix(origin(x))`), which holds only values that borrow no place, and the value holds `x`.
```

`m`'s type names `x`, so it may hold a reference to `x`. Passing `Mix(x)(k : &G, r : &x)` to a parameter `m : Mix(p)` gives the same error at the call.

## Cause (read, not traced)

`type_spells_checked_static` is true when `static` stands at any checked position of a type. `bind_join` and `place_write_join` apply the static rule only when the holder's type names no other origin (`holder_names.len() == 0`); `bind` (`src/evaluator/utils.yo`), which registers a `:=` binding, applies it without that condition, and the call's parameter check appears to do the same.

## Fix direction

One condition for all of them. A field-by-field check would be exact: the `static` field takes only a static value, the other one a value of its origin. Adding the condition alone accepts a non-static value at `k` unless the constructor's own field check refuses it, so a row for `Mix(x)(k : &x, r : &x)` (E0923) goes with the fix.

## Fix

The rule for a whole value applies where the type is over `static` alone (`type_holds_only_static`). A type that mixes `static` with another origin is checked member by member when it is built (`static_member_check`), and a part read back from a parameter is judged by the parameter's declared type (`_static_parameter_part`). A `static` parameter may stand in a result that names another origin.

Rows: `tests/origins/unsound/static-beside-a-borrowed-field*.yo`, `static-part-of-a-parameter-pos.yo`.

Still refused: `h = _ka(m)` for `_ka : fn(m : Two(a, b)) -> Option(&(X, a))` at `Two(static, y)`. A call's result holds every origin of the holder it is given.
