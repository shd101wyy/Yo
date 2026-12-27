# A value of a newtype over `unit` emits a `void` C variable

**Severity:** S2: a valid program passes `yo check` and its C does not compile.

**Status:** fixed (v0.2.96)

Found 2026-12-26 by lane opaque-last, while testing a list whose element type has size 0. `ArrayList(Z)` over the same `Z` and a method on a `Z` fail in the same way. No opaque type is involved.

## Reproducer

```yo
Z :: newtype(u : unit);
main :: (fn() -> unit)({
  _z := Z(u : ());
});
export(main);
```

```text
error: variable has incomplete type '__yo_t_11289005006712109748' (aka 'void')
  __yo_t_11289005006712109748 _file____home_temp_92684487585824670600 = ((__yo_t_11289005006712109748)());
```

## Cause

A newtype is emitted as a typedef of its field's type, so a newtype over `unit` is a typedef of `void`. The places that leave out a variable, a parameter or an argument of type `unit` do not see that such a newtype has the same C type: here the constructor's temporary and the binding are both declared.

## Fix, when it is taken

Judge "has no C value" on the type behind the newtype. `tests/zero-sized-pointee.test.yo` covers pointers to such a type; this needs a test that holds values of it.

## Fix (2026-12-27)

A newtype was a C typedef of its field's type, and of `void` for `unit`. It is now
`typedef struct { uint8_t _zst[0]; }`, as an `Array(T, 0)` is, so its variables, fields, parameters, array elements
and enum payloads are C values with no byte, and `size_of` stays 0 (the cli case
`layout-check-skips-a-newtype-of-unit` pins that). A construction is `((T){})`.

Test: `tests/zero-sized-pointee.test.yo`, "a newtype of unit has values".
