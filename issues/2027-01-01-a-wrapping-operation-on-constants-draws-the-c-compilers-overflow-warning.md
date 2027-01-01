# A wrapping operation on constants draws the C compiler's overflow warning

**Severity:** S3 — a right program prints a warning about generated C at every build; its result is right.

Found 2027-01-01 while the examples of the v0.3.0 notes were run, with the compiler of develop (v0.2.99's code).

```yo
main :: (fn() -> unit)({
  _a := i32.MAX.wrapping_add(i32(1));
});
export(main);
```

`yo compile w.yo -o w --cc clang`:

```text
w.c:1086:49: warning: overflow in expression; result is -2'147'483'648 with type 'int32_t' (aka 'int') [-Winteger-overflow]
 1086 |   __yo_l1 = ((int32_t)(((int32_t)2147483647ULL) + ((int32_t)1ULL)));
```

gcc says the same as `-Woverflow`. With `--backend llvm` there is no warning.

## Cause

`__yo_op_add_wrap` is printed as the C operator at the signed type. `-fwrapv` defines the result, so the program is right, but both compilers warn when the two operands are constants.

## What to do

Print the wrapping operations at the unsigned type of the same width, `(int32_t)((uint32_t)a + (uint32_t)b)`, or fold them when both operands are known.
