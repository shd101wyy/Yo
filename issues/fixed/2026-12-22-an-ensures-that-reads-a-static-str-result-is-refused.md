# A function with a `&(str, static)` result and an `ensures` does not compile

**Severity:** S3 (valid code is refused at compile time; without the `ensures`, the same function is accepted).

**Fixed (2026-12-31):** the reproducer compiles and runs; the repairing commit was not identified. Pinned in `tests/contracts-every-return.test.yo`.

**Found:** 2026-12-22, by lane v92-clause-scope. A develop-built binary (`49793c7018`) refuses the same programs with
the same codes.

## Reproducer

```yo
keep :: (fn(s : &(str, static), ensures(r.len() == s.len())) -> (r : &(str, static)))(s);
main :: (fn() -> unit)({
  _ := keep("x");
});
export(main);
```

`yo check f.yo`, rc=1:

```text
error[E0601]: Incompatible types:
- Expected: str
- Given   : &str
  --> f.yo:1:87
```

Other forms, each refused whatever the clause says:

| Result position | Error |
| --- | --- |
| a static parameter, `s`; a call that returns one, `g(v)` | E0601 |
| a literal, `"x"`; `if(v, "x", "y")`; a `match` of literals | E0604: `Function body has type str, but the declared result type is &str` |
| a literal, with the result passed on, `ensures(is_x(r))` | E0914: ``lend `__yo_contract_ret_0` with `&__yo_contract_ret_0` `` |

Written by hand, `w := s; assert(…); w` and `w := "x"; assert(is_x(w), …); w` are accepted. A contract with only
`requires` binds no result.

## Root cause (partly traced)

The run-time `ensures` check binds the exit's value to `__yo_contract_ret_K`, asserts, and yields the name
(`_checked_exit`, `src/evaluator/builtins/contracts.yo`).

- For a place (`s`, already rewritten to the marked `addr_of(s.*)`), `_bind_contract_exit_reference`
  (`src/evaluator/exprs/initialization-assignment.yo`) binds the name as a reference over the pointee, `str`. A
  `&(str, static)` slot is a static view (`is_static_view_slot`), a value everywhere else.
- `result_exits_as_ref` (`src/evaluator/calls/function-type.yo`; the twin in `src/evaluator/values/anonymous-function.yo`)
  then leaves the name at the exit bare, so it reads as a `str`.
- For a literal, the name takes the ordinary `:=` path and has type `str` there. Why it differs from the hand-written
  binding is not traced.

## Fix and test

Bind the name of a static view slot at the slot's own type, as `_build_def_time_body_env` binds such a parameter, and
yield it through `rewrite_projection_tails` like every other reference result. Test: the forms above, run, with a
false `ensures` that must fire, in `tests/cli-cases/check-a-clause-passes-a-static-reference-on`.
