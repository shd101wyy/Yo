# `addr_of` of a reference-typed field takes the referent's address

**Severity:** S2 — a program that `yo check` accepts fails to compile its C. `addr_of(self.r)`, where the field `r` is a reference (`&i32`) and the result is typed `*&i32` (a pointer to the field), is emitted as the address of the value the reference points to (`int32_t*`). clang rejects the return (`-Werror,-Wincompatible-pointer-types`).

**Status:** FIXED in v0.2.99.

**Found:** 2026-12-21, by lane `v91-k1`. `UnsafeCell(&i32).get()` (the prelude's `addr_of(self._value)`) is this shape, and K1's rows over a bare reference payload in `tests/unsafe-cell.test.yo` would not compile. The user-newtype form below needs no cell. It is reachable on develop since R0 (#2579): a raw pointer carries no origin, so `*&i32` is no longer walled. v0.2.90 stops it at E0909 instead.

Also met on 2026-12-22 by lane `v91-fix-k1-origins` (H2), once a `&mut` under an `UnsafeCell` is no longer E0909: `UnsafeCell(&mut i32).get()` and `.get_mut()` (`&mut self._value`) fail their C the same way (`returning 'int *' from a function with result type 'int32_t **'`). `tests/unsafe-cell.test.yo`'s cell-over-`&mut` row wraps the `&mut` in a struct instead.

## Reproducer

`issues/repros/2026-12-21-addr-of-a-reference-typed-field.yo`:

```yo
pragma(Pragma.AllowUnsafe);
_N :: newtype(r : &i32);
impl(_N, slot : (fn(self : &Self) -> *&i32)(addr_of(self.r)));
main :: (fn() -> unit)({
  x := i32(1);
  n := _N(r : &x);
  p := n.slot();
  _ := unsafe(p.*.*);
});
export(main);
```

```text
c6.c:2137:10: error: incompatible pointer types returning 'int32_t *' (aka 'int *') from a function with result type 'const int32_t **' (aka 'const int **') [-Werror,-Wincompatible-pointer-types]
```

The emitted body is `return (&(*((int32_t*)(*__yo_v_self))));`: the field place `self.r` is read as the dereference of the reference it holds. The same happens in `UnsafeCell(T).get` at `T := &i32`.

## Root cause

Not traced. The evaluator types `addr_of(self.r)` as a pointer to the field, a pointer to a reference. The codegen for a reference-typed place emits the place as its referent (the convention that makes `addr_of(r.*)` and a reference field's reads work), so `&` takes the referent's address. The fix belongs where a field place of reference type is emitted under `addr_of` and `&mut`: there the operand is the slot, not the referent. A related form: `UnsafeCell(&i32).get_mut()` (`&mut self._value`) returns a `&mut &i32`, which the evaluator rejects when spelled in a signature ("a reference to a reference") but not at a generic instantiation.

## Test

The reproducer becomes a test with the fix. The `tests/unsafe-cell.test.yo` rows over `UnsafeCell(&i32)` then read through `get()` again; today they read by value (`into_inner`), with a comment citing this issue.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "addr_of a field that holds a reference is the address of the field". `tests/unsafe-cell.test.yo` reads `UnsafeCell(&i32).get()` again.
