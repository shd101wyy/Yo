# YIR does not lower some bodies of the test suite

**Severity:** S3 — nothing reads YIR for a result yet. Each body is one that the C and LLVM printers, the loan pass and the prover cannot take from YIR, so the printer's switch (v0.2.98) needs the list to be empty.

A survey (`YO_YIR=survey`) over `tests/` on 2026-12-27, at 62ff14b5e6 (the first YIR merge, #2786, has the same lowering). `src/` and `std/` have none.

| Where | What the survey says | Owner |
| --- | --- | --- |
| `async/combinators` 782, `http/http` 1406 and 1424, `process/command` 349 | V4 and V7 on operands of type `Impl(Future(...))` | the branch that lowers futures of a parameter |
| `async/io-async-operand` 66, 73, 74, 91 | `io.async` of a function value | none |
| `closure-capture-list` 1415 | `recur` of a future or a generator | none |
| `closure` 587, `explicit-allocators` 195 and 199, `unsafe-cast-rc-borrow` 17 and 28, `unsized-places` 378 | an expression with no lowering | none |
| `generic-instantiation-compat` 180, 186, 189 | a variable of an enclosing body | none |
| `constant-address-store` 154, 160, 169, `constant-object-identity` 95, `ptr-constant-address` 63 | a constant that holds the address of another | the branch that puts a constant's data in the body |
| `spec/refine-types` 52, 133, 152 | nothing binds a type argument computed at compile time | `issues/2026-12-27-yir-refuses-a-call-whose-result-type-is-computed-from-a-compile-time-value.md` |

The numbers are the lines of the bodies. When the two branches have landed, survey again and keep what is left.
