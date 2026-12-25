# Generic impls for two values of a type constructor's argument are refused as duplicates

**Severity:** S2: a valid program is refused with E0612.

Found 2026-12-25 by lane impl-resolution. Measured with the released v0.2.93.

## Reproducer

```yo
Un :: trait(un : (fn(self : &Self) -> i32));
_G :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(a : Array(T, N)));
impl(generic(T : Type), _G(T, usize(3)), Un(un : (fn(self : &Self) -> i32)(i32(1))));
impl(generic(T : Type), _G(T, usize(4)), Un(un : (fn(self : &Self) -> i32)(i32(2))));
```

```text
error[E0612]: Trait "Un" is already implemented for type "_G(T, 4)" (first impl: i6-i-value-receivers-ok.yo:4:1). A type implements a trait at most once.
```

`_G(T, usize(3))` and `_G(T, usize(4))` are two types, and no type is both.

## Root cause

The header's text (`_decl_identity_key_of`, `src/evaluator/values/impl.yo`) names a nominal type by its constructor and
its type arguments. A value argument is recorded there as `unit`, so the two receivers have one text. Their fields
differ, `Array(T, 3)` and `Array(T, 4)`, and are not compared.

## Fix

Fixed 2026-12-25 (v0.2.95): where two receivers have a value argument, their fields are compared, so `Array(T, 3)` and
`Array(T, 4)` keep them apart. A value argument that no field uses is recorded nowhere in the type, so two such impls are
still E0612. Test: `tests/impl-overlap.test.yo`.
