# A conversion of an enum with a discriminant that does not fit the number type is an internal error

**Severity:** S2: a program that v0.2.98 compiles is refused, with a message about the compiler.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: open. A regression of v0.2.99: v0.2.98 prints `1`.

```yo
{ println } :: import("std/fmt");
Level :: enum(Low = 1, High = 300);
code :: (fn(l : Level) -> u8)(u8(l));
main :: (fn() -> unit)(println(code(.Low)));
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function yo_id_…: constant: the constant 300 of type u8
```

`i32(b)` of an enum with the discriminant 4294967296 is the same, and v0.2.98 gives 0 for that variant, as the conversion of an `i64` does. `--backend llvm` ends with E1510 and the same reason.

## Workaround

Convert to a type that holds every discriminant, and that number to the one you need: `u8(u16(l))`.

## Root cause

The conversion picks a constant for each variant, and a constant that does not fit its type has no C. The number is not reduced to the type first.

## Fix direction

Give each variant's constant the value that the conversion of a number of that size gives.
