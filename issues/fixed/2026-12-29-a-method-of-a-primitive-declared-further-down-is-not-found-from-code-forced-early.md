# A method of `str` declared further down is not found from code that is forced early

**Severity:** S2 — valid programs are refused, one of them with the error inside `std`.

**Found:** 2026-12-29, by an independent test of the borrow checker. v0.2.95 refuses it too. **Status:** fixed (v0.2.97).

## Reproducer

```yo
S :: struct(n : i32);
_first :: (fn() -> i32)(S(n : i32(1)).count("y"));
impl(S, count : (fn(self : &Self, t : &str) -> i32)(t.chars2()));
impl(str, chars2 : (fn(self : &Self) -> i32)(i32(1)));
main :: (fn() -> unit)({
});
export(main);
```

```text
error[E0610]: No method "chars2" on str: the type has no field or method with that name.
```

With the two `impl`s in the other order it compiles. `impl` registration is order-independent within a module (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`).

The same hole makes a user's `impl` break `std`:

```yo
{ String } :: import("std/string");
Get :: trait(get : (fn(self : Self) -> i32));
impl(generic(p : Origin), &(String, p), Get(get : (fn(self : Self) -> i32)(i32(1))));
main :: (fn() -> unit)({
});
export(main);
```

```text
error[E0610]: No method "chars" on str: the type has no field or method with that name.
Receiver slot types probed: str, &str, &mut str, &&str.
     --> std/string/string.yo:2081:64
2081 |   chars : (fn(self : &Self) -> StringChars(self))(self.as_str().chars()),
```

## Root cause

A member lookup that misses forces the pending impls of the receiver's head name (`force_pending_impls_for_type_name`, `src/evaluator/context.yo:3980`), and returns at once when the name is empty (line 3982). `type_head_name_for_impl_forcing` (line 4221) gives no name to `str`, the integers, `bool` or a tuple, so a pending `impl(str, ...)` is never forced.

In the second program the reference impl changes which members of `String` are looked up first while `std/string` is walked: `impl(str, Equivalent(String))` misses `String.as_str` and forces the `impl(String, chars : ...)` block, whose body calls `str.chars` of an impl that the walk has not reached and cannot be forced. Which lookup the reference impl changes was not traced; the trace is `YO_DEBUG_LAZY=1`.

## Fix

`type_head_of` (`src/evaluator/context.yo`) records what a built-in type is written as beside the head name, and a lookup of a NAMED member that misses on a type with no name forces the pending impls under that written name that declare the member, and no other: forcing every impl of a built-in type on a miss evaluated `std/fmt`'s `impl(i32, …)` before `Formatter`'s was registered. So a trait default that no block declares is still not found further down. A trait-bound question (`missed` is `.None`) still forces nothing for a built-in type. A tuple still has no written name.

Tests: the last two cases of `tests/lazy-toplevel-bindings.test.yo`; before the fix the file does not compile (the E0610 above).

## What to write instead on v0.2.96 and earlier

Declare the `impl` of a built-in type above the first code that needs it. For the second program, implement the trait for `String` with `self : &Self`.
