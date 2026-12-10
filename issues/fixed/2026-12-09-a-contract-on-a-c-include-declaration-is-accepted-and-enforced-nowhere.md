# A contract on a `c_include` declaration is accepted and enforced nowhere

**Severity:** S3 — a `requires` or `ensures` written on a `c_include`/`extern` declaration type-checks, and then no assert, no proof and no assumption uses it; the program runs as if the clause were absent.

Found 2026-12-09 while ruling on DEFAULT_ON_VERIFICATION D11a (`plans/verdicts/VERDICTS-104.md`, "`extern` and `c_include`"). `yo 0.2.85` built from `origin/develop` `c0f1d5d87`.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.AllowUnsafe);
c_include(
  "<stdlib.h>",
  abs :
    (fn(x : int, requires(x > int(-100)), ensures(r < int(0))) -> (r : int))
);
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println(unsafe(abs(int(-200))));
});
export(main);
```

```text
$ yo check tmp/fixme.yo
check: tmp/fixme.yo — evaluator OK
$ yo compile tmp/fixme.yo -o fixme && ./fixme
200
```

The call breaks the `requires` (-200 is not above -100) and the result breaks the `ensures` (200 is not below 0). Neither stops the program. On a function with a body the same clauses abort with `requires failed: …`.

## What the verifier does with it

It ignores the clauses as well. With `abs` declared over `i32` with `ensures(r == i32(7))`, a contracted caller `f` whose body is `unsafe(abs(x))`, in a `verify+` module, is outside the subset whatever the declaration says:

```text
subset   fn@tmp/fixme.yo:10 [verify+] — cannot verify: call to an uncontracted, untyped callee
         unsafe(abs(x))
```

So the clause is not a silent assumption either. No proof rests on it. The defect is that it reads as a check and is none.

## Root cause

Read, not traced to a line. The run-time form of a contract is spliced into the body of the function that carries it. A declaration has no body, so nothing is spliced, and the evaluator of the declaration (`src/evaluator/exprs/extern.yo`) accepts the clauses without rejecting them or registering a call-site check.

## Fix

VERDICTS-104's ruling, recorded as D11a item 7: a declaration with no body may not carry a contract. `requires`, `ensures`, `decreases` and `assumed()` on a `c_include` or `extern` function type become a compile error that names the wrapper as the place for the clause. It is scheduled with DEFAULT_ON_VERIFICATION S2b (v0.2.88). A `requires` checked at each call site is an open question of that plan (§5), not part of this fix.

The fixing PR adds the test: the reproducer above must fail to compile, and `rg -n "requires\(|ensures\(" std/libc std/sys` must find no clause on a declaration (none today).

## Fixed

v0.2.88, DEFAULT_ON_VERIFICATION step S2b (lane `sf`, branch `v0288/s2b`). `reject_ffi_member_contract` (`src/evaluator/exprs/extern.yo`), called for every member of an `extern(...)` and a `c_include(...)` before its type is evaluated, rejects a `requires`, `ensures`, `decreases` or `assumed()` anywhere in the member as E0946 (`yo explain E0946`), with the help line that names the wrapper. Test: `tests/internal/verifier-assumed.test.yo`, "a contract on a c_include declaration is E0946", over `tests/spec/fixtures/invalid/contract-on-c-include.yo` (the reproducer above). `yo check ./std` passes, so no std declaration carries a clause.
