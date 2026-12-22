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

## Root cause (to confirm)

The clause is evaluated by the proving-mode predicate pass, which binds the function's parameters for its own evaluation. A reference parameter is bound there as a reference over its own name (`name`'s origin is `name`), not over the origin its type declares (`static`). So passing it to a `&(str, static)` parameter fails the empty-origin rule (E0923). Wrapped in `!`, the failed argument match surfaces as E0610 instead. The body's binder (`_build_def_time_body_env`) keeps the declared origin, which is why the body passes. Three places bind a parameter (AGENTS.md, Common pitfalls), and the predicate pass does not mirror the def-time binder's origin for a declared-`static` reference.

## Fix

Bind a reference parameter in the predicate pass over the origin its type declares, as the def-time binder does. Add a cli-case `check-a-clause-passes-a-static-str-parameter-on` with the reproducer (rc 0). It fails before the fix and passes after. Once the seed carries the fix, restore the clause `_clause_calls_in` dropped (`plans/backlog/SEED_VERSION_AUTOMATION.md`; `!ast_expr_is_fn_call_of(e, name, Option(usize).None) || (r >= usize(1))`).
