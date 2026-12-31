# YIR does not lower some bodies of the test suite

**Severity:** S3 — on such a body the tree checker decides instead of the loan-facts pass, and says so on standard error. Each body is one that the C and LLVM printers, the loan pass and the prover cannot take from YIR, so the printer's switch (v0.2.98) needs the list to be empty.

A survey (`YO_YIR=survey`) over the 476 files of `tests/` on 2026-12-27, with the futures of function values and the data of constants (#2793) in the compiler: 4 faults, 10 bodies with an expression that is not lowered. `src/` and `std/` have none.

| Where | What the survey says | Owner |
| --- | --- | --- |
| `closure-capture-list` 1415 | `recur` of a future or a generator | none |
| `closure` 587 (a generic function whose value is a closure of one of two arms), `unsized-places` 378 | an expression with no lowering | none |
| `generic-instantiation-compat` 180, 186, 189 | a variable of an enclosing body | none |
| `c-function-value` 302 | a constant record that holds a C function | `issues/fixed/2026-12-27-yir-refuses-a-constant-record-that-holds-a-c-function.md` |
| `spec/refine-types` 52, 133, 152 | nothing binds a type argument computed at compile time | `issues/fixed/2026-12-27-yir-refuses-a-call-whose-result-type-is-computed-from-a-compile-time-value.md` |

The numbers are the lines of the bodies.

Since then (the switch of the borrow checker, v0.2.96): a block, a `cond` or a `match` whose value is a closure is
lowered, and so is `unsafe.cast` of an owning handle; `explicit-allocators` and `unsafe-cast-rc-borrow` left the table.
Lowered, and without a verdict of the pass:

| Where | Why |
| --- | --- |
| `closure` 167 | validator rule V4: two `Impl(Fn(i32) -> i32)` of one spelling, whose hidden types differ |
| `closure` 719, 739, 758 | a value of a hidden type at a type variable, or at the capture record, `two types of different shapes` |
