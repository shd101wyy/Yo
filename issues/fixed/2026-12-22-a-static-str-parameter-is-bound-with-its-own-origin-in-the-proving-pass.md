# A `&(str, static)` parameter is bound with its own origin in the proving pass, so a clause cannot pass it on

**Severity:** S2 — `yo check`, `yo compile` and `yo build` reject a valid contract on a target file (E0610 or E0923). The same function passes `yo test` and the v0.2.90 seed. The workaround is to leave the parameter out of the clause.

**Found:** 2026-12-22, by lane `v92-k0` (PROOF_KERNEL K0). Its stage 1 failed `check ./src` on `_clause_calls_in`'s `ensures` (`src/verifier/driver.yo`). It reproduces with a develop-built binary from the v0.2.91 integration run (`yo-49793c7018`). It does not reproduce with the v0.2.90 seed, so this is a regression of the v0.2.91 cycle.

## Reproducer

```yo
is_x :: (fn(s : &(str, static)) -> bool)(s.* == "x");

count_x :: (fn(name : &(str, static), ensures(!is_x(name) || (r == usize(1)))) -> (r : usize))(
  if(is_x(name), usize(1), usize(0))
);

main :: (fn() -> unit)({
  _ := count_x("x");
});
export(main);
```

`yo check f.yo` with a develop-built binary, rc=1:

```text
error[E0610]: No matching call found with arguments:
!(is_x(name))
  --> f.yo:3:47
  |
3 | count_x :: (fn(name : &(str, static), ensures(!is_x(name) || (r == usize(1)))) -> (r : usize))(
  |                                               ^
yo: error: check: 1 file(s) failed evaluator coverage
```

Without the `!` (`ensures(is_x(name) || (r == usize(0)))`) the underlying error shows:

```text
error[E0923]: Cannot keep this value in `s`: its type is declared over the empty origin `static` (`&(str, static)`), which holds only values that borrow no place, and the value holds `name`.
```

The function body makes the same call, `is_x(name)`, and is accepted. `yo test` of the same code as a test file passes, because a test file's functions are not verification targets.

## Root cause

Confirmed as filed. The proving pass (`src/evaluator/calls/function-type.yo`) bound a reference parameter at its
pointee type with the reference flags, and not at its declared slot, so the binding's origin was its own name. The
body's binder keeps the slot: a `&(str, static)` parameter is a static view there, bound by value.

Not a regression of the origin rules. The v0.2.90 seed gives the same E0610 and E0923 under
`pragma(Pragma.Verify);`; S6a (`1517ab4fc5`) made that pass run for every module.

Which declared origins were affected (each with a control that has no clause and passes):

| Clause over | Before |
| --- | --- |
| `&(str, static)`, also in a generic function | E0923, or E0610 under `!` |
| `&(i32, static)` | E0923 |
| `v.*` on a `&i32` parameter in a `law`, or in an `impl-variance` task | E0621 |
| a named origin, `&mut`, a slice, a holder `Option(&(str, p))` or `Option(&(str, static))` | accepted |

## Fix

One binder, `bind_clause_name` (`src/evaluator/builtins/contracts.yo`), binds a clause's parameters and result label
from their declared slots, for every environment a clause is evaluated in: the function's own proof, an inherited
contract's, a law's, `impl-variance` and a call.

A `&(str, static)` **result** read in an `ensures` is still refused, by the run-time check's binding of it:
`issues/fixed/2026-12-22-an-ensures-that-reads-a-static-str-result-is-refused.md`.

## Verification

`tests/cli-cases/check-a-clause-passes-a-static-reference-on` holds every row above, checked, compiled and run. It
fails before the fix.

The clause that `_clause_calls_in` (`src/verifier/driver.yo`) left out waits for a seed that carries this fix
(`plans/backlog/SEED_VERSION_AUTOMATION.md`).
