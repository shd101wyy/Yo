# A bit-field of a struct that is computed at compile time keeps more bits than C does

**Severity:** S3 — one program reads two values for the same expression, without a word from the compiler. It needs a C struct with a bit-field and a
value that does not fit in it.

Found on 2027-01-01 with the fixture `tests/prove-yir/adopted.yo`. The tree of v0.2.100 does it; v0.2.98 was not tried.

```yo
{ println } :: import("std/fmt");
Bits :: struct(low : u32, high : u32);
c_include("\"adopted.h\"", Bits : Type); // uint32_t low : 3; uint32_t high : 29;
folded :: (fn() -> u32)(match(Option(Bits).Some(Bits(low : u32(9), high : u32(2))), .Some(b) => b.low, .None => u32(0)));
kept :: (fn(n : u32) -> u32)(match(Option(Bits).Some(Bits(low : n, high : u32(2))), .Some(b) => b.low, .None => u32(0)));
main :: (fn() -> unit)(println(`${folded()} ${kept(u32(9))}`));
export(main);
```

`yo compile … --cflags -Itests/prove-yir` prints `9 1`.

## Cause

Where all fields are known, the value of the whole expression is computed by the evaluator, which has the Yo struct and not the header's. At run time C stores 9 in three bits
and reads 1. E0638 compares the type of each field with the header's and cannot tell a bit-field from its type.

## Direction

Either a `c_include` of a struct with a bit-field is an error, or a struct of C's has no value at compile time. The first also answers
[the older issue](2026-12-30-a-struct-of-a-header-with-a-bit-field-is-accepted-and-then-fails-in-c.md), and C can test it: the address of a bit-field does not compile.
