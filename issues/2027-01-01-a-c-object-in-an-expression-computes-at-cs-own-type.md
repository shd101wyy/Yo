# A C global or macro in an expression computes at C's own type

**Severity:** S1: a wrong value without a message, in code without `unsafe`; a shift can be undefined in C.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: open, planned for v0.2.100. In v0.2.98 as well, and in v0.2.99. `--backend c` only.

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

## Workaround

Bind the object to a name of its Yo type first. C converts the value there, and every use reads the variable:

```yo ignore
(total : i32) = TOTAL;
(count : i64) = COUNT;
(bits : u64) = flags;
(on : bool) = mode;
println(total % i32(10));
```

All four values are right then, at `--optimize 0` and `2`, in v0.2.98 as well. In a header of your own, a macro written with parentheses and a cast, `#define TOTAL ((int32_t)(200 - 1))`, is right too; a global has no such form.

## Root cause

The value of a C object is printed as its bare C name (`_outside`, src/codegen/yir/printer.yo, and `prim`, src/codegen/yir/ops.yo). C gives the name its own type, `unsigned` and not `uint64_t`, and puts a macro's text into the expression without parentheses, so the operators around it bind to its parts.

## Fix direction

A read of a C object is printed as `((T)(NAME))`, where `T` is the C type of its Yo type. A write and an address keep the bare name.
