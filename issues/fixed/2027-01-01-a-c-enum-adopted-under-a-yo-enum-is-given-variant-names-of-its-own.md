# A C enum adopted under a Yo `enum` is given variant names that the header does not have

**Severity:** S2: a valid program ends in an error of the C compiler about generated code.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed in v0.2.100. Releases to v0.2.99 have it. `--backend llvm` compiled the program and printed `warm`.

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

## Root cause

An adopted type emits no C definition of its own, and for an enum the definition is also what declares the constants `HEAT_COLD` and `HEAT_WARM` that every variant is printed as.

## Fix

A variant of an adopted enum is printed as its number, `((Heat)1)` (`get_enum_variant_c_name`, `src/codegen/utils/index.yo`). Nothing compares the numbers with the header's constants: the manual says so. Test: the CLI case `a-headers-type-has-the-size-that-c-says`.
