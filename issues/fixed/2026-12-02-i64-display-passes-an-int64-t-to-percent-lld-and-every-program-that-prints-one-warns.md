# `i64`'s `Display` passes an `int64_t` to `%lld`, and every program that prints one gets a `-Wformat` warning

**Severity:** S3 (a C warning in every program that interpolates an `i64`; the
value prints correctly on LP64 and LLP64, but the call's argument type does not
match its conversion, which C leaves undefined)

Seen in all four E-2 eval programs (`plans/reference/ERRORS_AS_VALUES.md` §4).

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println(`${i64(-5)}`);
});
export(main);
```

## The warning (verbatim, `yo compile d.yo --cc clang`, x86_64 Linux)

```text
d.c:3113:103: warning: format specifies type 'long long' but the argument has type 'int64_t' (aka 'long') [-Wformat]
 3113 |   int _file____home_temp_41781896764413695035 = snprintf(((char*)(__yo_v_buffer_ptr)), 32ULL, "%lld", __yo_v_v);
      |                                                                                                ~~~~   ^~~~~~~~
      |                                                                                                %ld
```

The program prints `-5`.

## Cause

`std/fmt/display.yo`, `impl(i64, Display(...))`: the empty-spec arm is
`_snprintf_into("%lld", i64, self, f)`. `i64` is `int64_t`, which is `long` on
LP64 targets. The `longlong` impl in the same file passes a `long long` and is
correct. `std/time/duration.yo:147` and `std/testing/bench.yo:63` pass `i64`
to `%lld` the same way.

**2027-01-02: fixed** (GitHub #3251, the same of `u64` and `%llu`). Each value is converted to the type that its
conversion names, in `std/fmt/display.yo`, `std/time/duration.yo`, `std/testing/bench.yo` and `StringBuilder.write_hex`.
Test: `tests/cli-cases/compile-prints-every-integer-without-a-format-warning`, with `-Werror=format`.

## Fix

Convert to `longlong` before the call (`_snprintf_into("%lld", longlong,
&longlong(self.*), f)`), and the same at the two other sites. The test compiles
an `i64` interpolation with `-Werror=format` (a cli-case), which fails before.
