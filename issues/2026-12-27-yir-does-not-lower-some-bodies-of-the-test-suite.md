# YIR does not lower some bodies of the test suite

**Severity:** S3 — nothing reads YIR for a result yet. Each body is one that the C and LLVM printers, the loan pass and the prover cannot take from YIR, so the printer's switch (v0.2.98) needs the list to be empty.

A survey (`YO_YIR=survey`) over the 476 files of `tests/` on 2026-12-27, with the futures of function values and the data of constants (#2793) in the compiler: 4 faults, 10 bodies with an expression that is not lowered. `src/` was not surveyed again, `std/` has none.

| Where | What the survey says | Owner |
| --- | --- | --- |
| `closure-capture-list` 1415 | `recur` of a future or a generator | none |
| `closure` 587, `explicit-allocators` 195 and 199, `unsafe-cast-rc-borrow` 17 and 28, `unsized-places` 378 | an expression with no lowering | none |
| `generic-instantiation-compat` 180, 186, 189 | a variable of an enclosing body | none |
| `c-function-value` 302 | a constant record that holds a C function | `issues/2026-12-27-yir-refuses-a-constant-record-that-holds-a-c-function.md` |
| `spec/refine-types` 52, 133, 152 | nothing binds a type argument computed at compile time | `issues/2026-12-27-yir-refuses-a-call-whose-result-type-is-computed-from-a-compile-time-value.md` |

The numbers are the lines of the bodies.
