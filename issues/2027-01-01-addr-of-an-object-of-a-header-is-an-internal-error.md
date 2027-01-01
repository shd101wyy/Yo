# `addr_of` of an object of a header is an internal error

**Severity:** S2: a program that `yo check` accepts has no C.

- Filed: 2027-01-01, found while the values of a header's objects were repaired, and by the prover's fourth reader with `static long long gi = 7;` bound as `gi : i64`.
- Status: open. v0.2.98 as well: there the C compiler refuses the text, `expected expression`.

`g.h` is `static unsigned flags = 7;`.

```yo
{ println } :: import("std/fmt");
c_include("\"g.h\"", flags : uint);
main :: (fn() -> unit)({
  q := unsafe(addr_of(flags).*);
  println(&q);
});
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: refused
at g.yo:3:24
```

`--backend llvm` ends with E1510 and the same reason. Reading `flags` works. `&flags` as an argument works too: the call is lent a copy.

## Workaround

A function of your own header that returns the address: `static unsigned *flags_at(void) { return &flags; }`.

## Root cause

Not known. The lowering (`src/evaluator/yir-build/`) refuses the operand of `addr_of` when it is a C object.

## Fix direction

Lower it to the address of the object's place. An object whose C type has another size or is no `bool` needs the check that a field has (E0968), and a macro that is a value (`SUMM : i64`) has no address, which C refuses too: that one stays an error, with a code.
