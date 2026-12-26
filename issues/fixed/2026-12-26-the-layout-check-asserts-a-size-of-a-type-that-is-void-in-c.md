# The layout check asserts a size for a type that is `void` in C

**Severity:** S3 (only with the knob `YO_LAYOUT_CHECK`, which CI's language suite sets)
**Status:** FIXED 2026-12-26 on `v0295/layout-void`
**Found:** 2026-12-26, by develop's CI on df41513d36: `tests/zero-sized-pointee.test.yo`

## Reproducer

```yo
Marker :: newtype(it : unit);
```

used behind a pointer in a program that is compiled with `YO_LAYOUT_CHECK=1`.

```
error: static assertion failed due to requirement 'sizeof(void) == 0': layout: __yo_t_… has 0 bytes
```

## Cause

A newtype of `unit` is `typedef void …` in C. The layout engine says 0 bytes,
as `size_of` does; gcc and clang give `sizeof(void)` as 1, an extension, since
`void` has no size. The two are never compared in a program, because no value of
such a type is declared in C.

## Fix

A type whose shape ends in a type without storage gets a comment and no
assertion, like the types the engine has no answer for.

## Test

`tests/cli-cases/layout-check-skips-a-newtype-of-unit`, and
`tests/zero-sized-pointee.test.yo` under the knob.
