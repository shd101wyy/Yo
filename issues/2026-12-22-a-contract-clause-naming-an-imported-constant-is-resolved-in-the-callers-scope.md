# A contract clause naming an imported constant is resolved in a caller's scope

**Severity:** S1 (a clause silently takes a same-named definition of another
module: the verifier reports a false `ok`, and for a trait's clauses the
run-time check is wrong too, so nothing fires under the default
`--proved-checks keep`). Filed as S2, for the E0601 below; re-triaged
2026-12-22 by lane v92-clause-scope.

**Found:** 2026-12-22, lane v92-v121 (VERDICTS-121 refreshed onto develop
`9b0d753442`), while giving `expr_contains_own_continue`
(`src/expr-traversal.yo`) its S6a `ensures`.

## The silent cases (S1)

Measured with a develop-built binary (`49793c7018`) and Z3 5.1.0. In all of
them `consts.yo` holds `LIMIT :: i32(10); export(LIMIT);`, and the module that
declares the clause imports it.

### At a call site, the caller's constant is used

```yo ignore
// callee.yo
{ LIMIT } :: import("./consts.yo");
cap :: (fn(x : i32, ensures(r == LIMIT)) -> (r : i32))(LIMIT);
export(cap);
```

```yo ignore
// main.yo
{ cap } :: import("./callee.yo");
LIMIT :: i32(99);
use :: (fn(x : i32, ensures(r == i32(99))) -> (r : i32))(cap(x));
main :: (fn() -> unit)({ _ := use(i32(1)); });
export(main);
```

`yo check` reports a false proof, and the compiled program aborts:

```text
  ok       fn@main.yo:2 [verify+] — 1 obligation(s) proved; rests on run-time checked: fn@callee.yo:1
ensures failed: r == i32(99)
```

A callee's `requires(x > LIMIT)` is discharged with the caller's `LIMIT` in the
same way, and so is a clause that calls a function whose name the caller also
defines. In these cases a run-time check still fires: a `requires` entry check
is never erased, and the six call-site programs run under `--proved-checks
erase` (`ensures`, `requires`, function name, array guard, guard in a `match`
arm, loop invariant) kept the check that the false proof covers. If the caller
has no such name, the fact is lost ("call to a callee without contracts").

### A trait's clause uses the implementing module's constant

```yo ignore
// callee.yo
{ LIMIT } :: import("./consts.yo");
Q :: trait(
  q : (fn(self : &Self, x : i32, requires(x > LIMIT), ensures(r == LIMIT)) -> (r : i32))
);
export(Q);
```

```yo ignore
// main.yo
{ Q } :: import("./callee.yo");
LIMIT :: i32(0);
A :: struct(a : i32);
impl(A, Q(q : (fn(self : &Self, x : i32) -> (r : i32))(i32(0))));
main :: (fn() -> unit)({ v := A(a : i32(1)); _ := v.q(i32(5)); });
export(main);
```

1. **The inherited run-time check.** The call breaks both declared clauses
   (5 is not above 10, and 0 is not 10). The compile and the run exit 0 under
   `keep` and under `erase`: the check spliced into the literal reads `LIMIT`
   as 0. Controls: with `{ LIMIT } :: import("./consts.yo");` in place of
   `LIMIT :: i32(0);`, the run aborts with `requires failed: x > LIMIT`; with
   no `LIMIT` in `main.yo`, the compile fails with E0401 at the trait's
   clause, although the clause is valid where it is declared.
2. **`impl-variance`.** With a scalar receiver and an impl that states its own
   clauses, `impl(i32, Q(q : (fn(self : &Self, x : i32, requires(x > i32(0)),
   ensures(r == i32(0))) -> (r : i32))(i32(0))))`, the report is
   `ok impl-variance@main.yo … 2 obligation(s) proved` and the run exits 0.
   Nothing checks variance at run time. Control, importing the constant:
   `refuted impl-variance@main.yo`, and the compile exits 1.

### Versions

Not a regression of v0.2.91. With the v0.2.90 seed, the call-site case gives
the same false `ok` under `pragma(Pragma.Verify);`, and the coordinator saw the
inherited check fail to fire there too. Since S6a (`1517ab4fc5`) proves every
module by default, v0.2.91 reaches the false proofs without a pragma.

Not tested yet: coroutine step clauses (`yields`, `accepts`, `completes`) and
the instances of a generic function.

## The E0601 case: reproducer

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

Read in the code; the fix has not confirmed it yet.

- `_contract_instance` (`src/evaluator/builtins/contracts.yo`) evaluates the
  callee's clauses in the caller's `Environment`, with the parameters and the
  return label pushed on top. Every other name is looked up in the caller.
- `register_impl_variance_task` evaluates the trait's clauses in the
  implementing module's environment, and an inherited clause
  (`inherited_contract_clauses`) is spliced into the literal's body, so it
  resolves there.
- An unbound name reads as `unit` only while
  `ctx.is_evaluating_contract_predicate` is set
  (`src/evaluator/exprs/identifer-and-operator.yo`): that fallback stands in
  for parameters and the return label at signature time, but it accepts any
  name. `_contract_instance` does not set the flag, so the path that raises the
  E0601 above is still not isolated.

## Workaround in the tree

`expr_contains_own_continue`'s clause spells `"continue"`, with a comment that
cites this doc. When this is fixed, the clause goes back to `BK_CONTINUE`,
and the reproducer above becomes the test.
