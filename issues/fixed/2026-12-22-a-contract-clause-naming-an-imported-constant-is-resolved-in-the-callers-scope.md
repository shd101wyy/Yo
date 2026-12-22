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

### The other readers of a clause

Each with the caller's (or implementing module's) `LIMIT` at 0 or 99:

- A **generic instance**: a false `ok` for its `ensures` and its `requires`; the run-time check fired.
- A **coroutine's** `accepts` and `yields`, read at `resume`: a false `ok`; `accepts failed` at run time.
- An **inherited `yields`**: the run exits 0 and nothing fires. Control: `yields failed`.
- A **`requires` that calls a `logic` predicate** has no run-time check. With the caller's own `lg` in place of the
  callee's, the report is `ok`, the run exits 0, and nothing ever checked the precondition. Control: refuted.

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

## Root cause

A clause is stored as syntax and evaluated again by each reader, and only the function's own proof did so in the scope
that declares it:

- `_contract_instance` (`src/evaluator/builtins/contracts.yo`) evaluated the callee's clauses in the caller's
  `Environment`, with the parameters and the return label pushed on top.
- `register_impl_variance_task` evaluated the trait's clauses in the implementing module's environment.
- An inherited clause (`inherited_contract_clauses`, and `splice_yields_checks` for a per-step one) was spliced into
  the implementing literal's body and resolved there.

An unbound name read as a `unit` value while `ctx.is_evaluating_contract_predicate` was set
(`src/evaluator/exprs/identifer-and-operator.yo`). That fallback stood in for the parameters and the result label, which
every reader binds by now; it accepted any other name too.

## Fix

- A trait member's contract records the scope it was declared in (`ClauseScope`, `src/env.yo`), and a literal that
  inherits it carries that scope. A function's own contract needs no record: its captures are its scope.
- A call evaluates the callee's clauses in that scope plus the parameters, and never in the caller's.
- An inherited run-time check is spliced as `__yo_clause_scope("<scope>", e)`, which evaluates `e` in the recorded
  scope, with only the parameters and the compiler's own names taken from the body around it. The same wrapper carries
  the trait's clauses in an `impl-variance` task.
- The `unit` fallback is deleted. A name the declaring scope does not bind is E0401, also in a loop's `invariant`, and
  an `ensures` that fails with E0401 at a call is an error instead of being dropped.

## Verification

Each fails before the fix (`49793c7018`):

- `tests/internal/verifier-generics.test.yo`, two tests over `tests/spec/fixtures/valid/clause-scope/` and
  `tests/spec/fixtures/negative/clause-scope.yo`: every reader proves with the declaring module's constant and refutes
  the claim that holds only with the caller's.
- `tests/cli-cases/check-a-clause-is-read-where-it-is-declared`, `run-an-inherited-clause-in-its-traits-scope` and
  `check-a-clause-naming-nothing-is-e0401`.

The in-tree E0601 reproducer above, `expr_contains_own_continue`'s clause with `BK_CONTINUE` on `integ/v0292-v121`
(`4a11e32adf`), checks `src/evaluator/exprs/while.yo` with rc=0 on the fixed compiler (rc=1 before). Which call read
the unbound name as `unit` was never isolated: three small programs did not reproduce it.

## Workaround to restore

`expr_contains_own_continue`'s clause (`src/expr-traversal.yo` on `integ/v0292-v121`) spells `"continue"`, with a
comment that cites this doc. It goes back to `BK_CONTINUE` on that branch.
