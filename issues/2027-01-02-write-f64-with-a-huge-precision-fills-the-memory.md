# `StringBuilder.write_f64` with a huge precision fills the memory

**Severity:** S3: a program asks for a precision that C's `snprintf` refuses, and never gets an answer.

**Status: OPEN.** Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies, by reading. The value was confirmed: `snprintf(..., "%.*f", 2147483647, 1.5)` returns -1, and `usize` of it is 18446744073709551615.

```yo ignore
b.write_f64(f64(1.5), i32.MAX);
```

## Root cause

`write_f64` (`std/string/string-builder.yo`) asks `snprintf` for the length, converts the answer to `usize`, and pushes that many zero bytes. A text longer than `INT_MAX` is answered with -1, so the loop pushes until the allocation fails.

## Fix

Panic when the length is negative, before the loop.
