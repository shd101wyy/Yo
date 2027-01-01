# A C enum adopted under a Yo `enum` is given variant names that the header does not have

**Severity:** S2: a valid program ends in an error of the C compiler about generated code.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: open. In v0.2.98 as well. `--backend llvm` compiles the program and prints `warm`.

`heat.h`:

```c
typedef enum { COLD, WARM } Heat;
static inline Heat heat_now(void) { return WARM; }
```

```yo
{ println } :: import("std/fmt");
Heat :: enum(Cold, Warm);
c_include("\"heat.h\"", Heat : Type, heat_now : (fn() -> Heat));
main :: (fn() -> unit)({
  h := if(i32(unsafe(heat_now())) == i32(1), Heat.Warm, Heat.Cold);
  println(match(h, .Cold => "cold", .Warm => "warm"));
});
export(main);
```

```text
fixme.c:2145:15: error: use of undeclared identifier 'HEAT_WARM'
```

A header whose constants happen to be `HEAT_COLD` and `HEAT_WARM` compiles.

## Workaround

Do not adopt the enum. Declare the C function with the result `i64`, which holds the values of every C enum (`heat_now : (fn() -> i64)`), and make the Yo enum from the number.

## Root cause

An adopted type emits no C definition of its own, and for an enum the definition is also what declares the constants `HEAT_COLD` and `HEAT_WARM` that every variant is printed as.

## Fix direction

Print a variant of an adopted enum as its discriminant's number, converted to the C type, or refuse the adoption with a coded error.
