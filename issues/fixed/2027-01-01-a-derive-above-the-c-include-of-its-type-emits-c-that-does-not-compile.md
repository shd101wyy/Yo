# A `derive` above the `c_include` that adopts its type emits C that does not compile

**Severity:** S2: the program is correct and no C compiler takes what Yo writes for it.

- Filed: 2027-01-01, found by a review of the prover's rules for C headers.
- Status: fixed in v0.2.100.

## Reproducer

`fields.h`:

```c
typedef union { uint32_t x; uint32_t y; } Both;
```

```yo
Both :: struct(x : u32, y : u32);
derive(Both, Copy, Clone);
c_include("\"fields.h\"", Both : Type);
main :: (fn() -> unit)({
  a := Both(x : u32(1), y : u32(2));
  b := a.clone();
  _n := b.y;
});
export(main);
```

```text
error: invalid filename for #line directive
```

The same program with the `derive` below the `c_include` compiled. A function
above it that lends a `bool` of the type got the address of C's `int`, and a
`c_include` above the struct itself was "Variable `Both` is already defined".

## Root cause

The evaluator learned that a type is a header's when it met the `c_include`
(`register_adopted_extern_c_type`). A `derive`, an `impl` or a function above it
was evaluated with a plain Yo struct, whose fields have addresses. So the derived
`clone` lent its fields, and the check that C has an address for each
(`_ffi_address_checker`) was written under the `#line` of the generated impl,
whose text is no file name.

## Repair

A module's walk reads the names that its `c_include`s declare as types before it
evaluates a statement (`_header_types_of`, `src/evaluator/context.yo`). The
definition of a type with one of these names makes it the header's at once
(`note_type_of_a_header`), wherever the `c_include` stands. A `c_include` above
the type defines it first (`define_type_of_a_header`).

What is left: a type of another module. That module does not know of the
`c_include`, and when it has a number for the size the adoption is E0638.

Test: `tests/cli-cases/a-headers-type-is-the-headers-wherever-its-c-include-stands`.
