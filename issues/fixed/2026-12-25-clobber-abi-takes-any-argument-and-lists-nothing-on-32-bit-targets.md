# `clobber_abi` takes any argument, and lists nothing on 32-bit x86 and arm

**Severity:** S1 — on a 32-bit x86 or arm target the C compiler is told of no register, flag or memory the block changes

**Status:** FIXED 2026-12-25 on `v0295/asm-options-and-strings`: E0967. Regression tests: "an option that another one
would discard is an error" in `tests/asm-operands.test.yo` (the argument) and the cli case
`asm-clobber-abi-has-no-list-on-i686` (the target).

Found 2026-12-25 while looking for arguments of an `asm` that nothing reads. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
main :: (fn(io : Io) -> unit)({
  unsafe(asm("nop", clobber_abi("C")));
});
export(main);
```

`yo compile main.yo --target i686-unknown-linux-gnu --emit-c --skip-c-compiler` accepts it, and the statement has an
empty clobber list:

```c
  __asm__ __volatile__ (
      "nop"
      : 
      : 
      : 
  );
```

On every target `clobber_abi("Rust")`, `clobber_abi("C", "C")` and `clobber_abi()` are accepted too and mean
`clobber_abi("C")`.

## Cause

`_parse_clobbers` (`src/codegen/exprs/asm.yo`) reads no argument of `clobber_abi` and has a register list for x86-64 and
arm64 only; the other arms push nothing. The evaluator checked only that each argument is a compile-time string.

## Fix

`_check_clobber_abi` (`src/evaluator/builtins/asm.yo`) takes the one argument `"C"` and refuses the 32-bit targets
(E0967). The manual names `clobber(…)` as the way to list the registers there.
