# A struct with one `static` field and one borrowed field accepts only static values

**Severity:** S2

**Found:** 2026-12-23, by lane `deref-store-root`, writing `tests/origins/unsound/param-origin-by-value-static-field-pos.yo`. v0.2.91 has it. A false rejection: no program is accepted wrongly.

## Reproducer

`tests/origins/accepted/a-struct-with-one-static-field-and-one-borrowed-field-accepts-only-static-values-1.yo`:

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

The same refusal without a struct over two origins in the program: the iterator of a list whose elements hold a `static` reference (v0.2.95, found 2026-12-28).

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Case :: struct(name : &(str, static), n : i64);
derive(Case, Copy, Clone);
main :: (fn() -> unit)({
  cases := ArrayList(Case).from([Case(name : "a", n : i64(1)), Case(name : "b", n : i64(2))]);
  for(&cases, one => println(`${one.name}`));
});
export(main);
```

```
error[E0923]: Cannot return a value holding `self`: the result is declared over the empty origin `static`, which holds only values that borrow no place, and the value holds `self`.
```

The result of `into_iter` is `ArrayListIter(T, p)`, whose `T` spells `static`. A loop over `cases.indices()` is accepted.

## Cause (read, not traced)

`type_spells_checked_static` is true when `static` stands at any checked position of a type. `bind_join` and `place_write_join` apply the static rule only when the holder's type names no other origin (`holder_names.len() == 0`); `bind` (`src/evaluator/utils.yo`), which registers a `:=` binding, applies it without that condition, and the call's parameter check appears to do the same.

## Fix

Not on develop yet. Written on `v0293/static-in-holder`, planned for v0.2.94. A type that mixes `static` with another origin is checked member by member when it is built.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-struct-with-one-static-field-and-one-borrowed-field-accepts-only-static-values-1.yo`, `tests/origins/accepted/a-struct-with-one-static-field-and-one-borrowed-field-accepts-only-static-values-2.yo` (`scripts/origins-unsound.sh`).
