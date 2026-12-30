# A constant with the address of a header's function stops the LLVM printer

**Severity:** S3 — behind `YO_BACKEND=auto`, which is not the default. The compiler stops, and no wrong program is made.

`yo test ./tests/c-function-value.test.yo` with `YO_BACKEND=auto`:

```
LLVM writer: object_data in @__yo_user_main: a part is an address no linker knows (at src/codegen/llvm/writer.yo:318:3)
yo: error: test: ./tests/c-function-value.test.yo — 0 of 12 tests in this batch ran: the batch failed to compile (exit != 0).
```

A function that shows it:

```yo ignore
{ toupper, tolower } :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32), tolower : (fn(c : i32) -> i32));
cased :: (fn(up : bool, c : i32) -> i32)({
  both := [unsafe(toupper), unsafe(tolower)];
  at := if(up, usize(0), usize(1));
  (both(at))(c)
});
```

## Root cause

A name of a header may be a macro or a `static inline` function, so the printer asks C for its address when the program
runs (`_address_in_c`, `src/codegen/llvm/calls.yo`). A constant of an aggregate type is an object of the module, whose
addresses a linker fills. The lowered body now holds such an array as a constant, and the printer put the answer of the
call into the object. The compiler of the first batch of v0.2.97 did not reach this.

## Fix

`known_constant` (`src/codegen/llvm/data.yo`) copies the constant to the frame and stores there the addresses that no
linker knows. A static with such an address is left to C, with a reason that is counted.

Test: `cased` in the CLI case `backend-auto-links-ir-with-the-c-chunks`; `tests/c-function-value.test.yo` under
`YO_BACKEND=auto`.
