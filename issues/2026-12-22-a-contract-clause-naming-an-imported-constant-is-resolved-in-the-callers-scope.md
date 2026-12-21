# A contract clause naming an imported constant is resolved in a caller's scope

**Severity:** S2 (a valid program is rejected with E0601; the workaround is to
spell the constant's value in the clause, or to import the constant in every
calling module)

**Found:** 2026-12-22, lane v92-v121 (VERDICTS-121 refreshed onto develop
`9b0d753442`), while giving `expr_contains_own_continue`
(`src/expr-traversal.yo`) its S6a `ensures`.

## Reproducer

The reproducer is in-tree. A three-file reduction (a constant module, a
callee whose `ensures` names the imported constant, a caller that does not
import it, the call in a `cond` condition and in an `||` operand) checks
clean, so the trigger also needs something `src/evaluator/exprs/while.yo`'s
import graph has. That is not isolated yet.

On develop `9b0d753442`, give `expr_contains_own_continue` the clause with the
constant:

```yo ignore
expr_contains_own_continue :: (
  fn(e : &AstExpr, ensures(!ast_expr_is_fn_call_of(e, BK_CONTINUE, Option(usize).None) || r)) -> (r : bool)
)(
```

and check its caller:

```sh
yo check src/evaluator/exprs/while.yo --std-path ./std
```

## Error (verbatim)

```text
error[E0601]: Cannot unify incompatible types:
Expected: "str"
Given: "unit"
    --> src/expr-traversal.yo:129:55
    |
129 |   fn(e : &AstExpr, ensures(!ast_expr_is_fn_call_of(e, BK_CONTINUE, Option(usize).None) || r)) -> (r : bool)
    |                                                       ^^^^^^^^^^^
help: run `yo explain E0601` for more information
```

`check ./src` fails the same way in 21 files: every module whose import graph
reaches `while.yo`'s call.

## What is established

- The error does not come from the branch's own code. v91-fix-arm-drop's
  stage 1 (develop code from before VERDICTS-121) gives the same error on
  the same tree.
- `yo check src/expr-traversal.yo` alone passes. The clause type-checks in its
  own module, where `BK_CONTINUE` is imported from `src/expr.yo`.
- Adding `BK_CONTINUE` to `while.yo`'s import of `../../expr.yo`, and changing
  nothing else, makes `check src/evaluator/exprs/while.yo` pass. So the clause's
  name is looked up in the calling module's environment, and an unbound name
  there reads as a `unit` value instead of E0401.
- Spelling the value (`"continue"`) in the clause passes, as does any name
  the caller also binds. `ast_expr_is_fn_call_of` is imported by both modules.

## Root cause (partial)

Some path that evaluates a callee's `ensures` at a call site, so a clause
whose names are all in scope at the callee, evaluates it in the caller's
`Environment` instead of the callee's definition environment. In that
environment, an unbound module-level name yields a `unit`-typed value rather
than raising E0401. The S6a spec machinery (the call-site probe or splice of
a callee's contract) is the likely site, since a function-call name the
caller lacks (`debug_knob` in `ffi_census_all`'s clause, called from
`src/codegen/functions/*.yo`) has not shown the error. Which path it is was
not isolated in the lane.

## Workaround in the tree

`expr_contains_own_continue`'s clause spells `"continue"`, with a comment that
cites this doc. When this is fixed, the clause goes back to `BK_CONTINUE`,
and the reproducer above becomes the test.
