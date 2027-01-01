# A C global or macro in an expression computes at C's own type

**Severity:** S1: a wrong value without a message, in code without `unsafe`; a shift can be undefined in C.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed in v0.2.100. Releases to v0.2.99 have it, with `--backend c` only.

## Reproducer

`mac.h`:

```c
#define TOTAL 200 - 1
#define COUNT 100000
static unsigned flags = 7;
static int mode = 2;
```

```yo
{ println } :: import("std/fmt");
c_include("\"mac.h\"", TOTAL : i32, COUNT : i64, flags : u64, mode : bool);
main :: (fn() -> unit)({
  println(TOTAL % i32(10));
  println(COUNT.wrapping_mul(COUNT));
  println((flags << u64(32)) >> u64(32));
  println(mode == true);
});
export(main);
```

`yo compile fixme.yo --cflags "-I." -o fixme && ./fixme`:

| Expression | Printed | Right, and what `--backend llvm` prints |
| --- | --- | --- |
| `TOTAL % i32(10)` | 199 | 9 |
| `COUNT.wrapping_mul(COUNT)` | 1410065408 | 10000000000 |
| `(flags << u64(32)) >> u64(32)` | 0, or 4294967295 at `--optimize 2` | 7 |
| `mode == true` | false | true |

A `bool` field of an adopted struct over a C `int` that holds 2 is compared in the same way.

## Root cause

The value of a C object is printed as its bare C name (`_outside`, src/codegen/yir/printer.yo, and `prim`, src/codegen/yir/ops.yo). C gives the name its own type, `unsigned` and not `uint64_t`, and puts a macro's text into the expression without parentheses, so the operators around it bind to its parts.

## Fix

- A value read of a header's object, or of a field of a header's struct, is printed `((T)(NAME))`, where `T` is the C type of its Yo type (`place_value`, `src/codegen/yir/places.yo`). C casts no record: one is printed `(NAME)`. A step into it starts from `(NAME)`, and a pointer is converted before it is followed. Writes and addresses keep the bare name.
- The result of a header's call is printed in parentheses: it may be a macro of several operators.
- `&mut f.b` and a kept `&f.b` of a `bool` field that is no `_Bool` in the header are E0968, as for a bit-field: the address is one of an `int`.
- `--backend llvm` refused a struct with such a `bool` (E1510). It reads the integer there and compares it with 0. It also refused a header's struct that has a field of another header's struct, when it met the outer one first. To write such a field, `f.b = v`, is still E1510 there.

Tests: `tests/c-include-yo-types.test.yo`, and the CLI case `a-value-of-a-header-has-its-yo-type`.
