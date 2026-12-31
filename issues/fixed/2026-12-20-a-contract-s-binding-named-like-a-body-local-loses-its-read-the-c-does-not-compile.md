# A contract's pattern binding named like a local of the body loses the read of its reference: the C does not compile

**Severity:** S2 — a valid program fails to build with C errors that name generated code (`passing argument 1 of 'yo_id_…' from incompatible pointer type`) and no Yo diagnostic; the trigger is a name the writer of the clause has no reason to avoid, and `yo check` passes. It is not a miscompile: in every case the two C types differ, so the C compiler refuses the file. Renaming the clause's binding is the workaround.

**Fixed (2026-12-31):** the reproducer compiles and prints `false` three times; the repairing commit was not identified. Pinned in `tests/contracts-every-return.test.yo`.

- Filed: 2026-12-20 (the coordinator, gating the [`VERDICTS-123`](../../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md) implementation: the stage-1 build of `feat/loop-clauses-in-the-head` at `88c55656e4` failed on `src/expr.yo`'s `while_parts`, whose clause bound `inv` and `dec` beside the body's locals of the same names — ten errors, after every `check` had passed).
- Status: open when filed.

## Reproducer

`issues/repros/2026-12-20-a-contract-s-binding-named-like-a-body-local-loses-its-read-the-c-does-not-compile.yo`. `g`'s clause binds `inv` and `dec` from the result; its body has locals `inv` and `dec`, and three of its four return sites come after them: the two inside the loop fail (one call each for `inv` and `dec`). `h`'s parameter is a reference to a cell handle (`&Rc(T)`), which C passes as the handle.

```text
$ yo compile issues/repros/2026-12-20-a-contract-s-binding-named-like-a-body-local-loses-its-read-the-c-does-not-compile.yo --emit-c --skip-c-compiler -o repro
$ cc -std=c11 -fsyntax-only repro.c
repro.c:3213:97: error: passing argument 1 of 'yo_id_9091783088417005221000000' from incompatible pointer type [-Wincompatible-pointer-types]
repro.c:3222:99: error: passing argument 1 of 'yo_id_9091783088417005221000000' from incompatible pointer type [-Wincompatible-pointer-types]
repro.c:3278:99: error: passing argument 1 of 'yo_id_9091783088417005221000000' from incompatible pointer type [-Wincompatible-pointer-types]
repro.c:3287:101: error: passing argument 1 of 'yo_id_9091783088417005221000000' from incompatible pointer type [-Wincompatible-pointer-types]
```

The line numbers are one run's; `yo compile` itself exits 0.

| The program | C errors |
| --- | --- |
| The reproducer as written | 4 |
| Its clause's bindings renamed (`inv_clause`, `dec_clause`) | 0 |
| The same clause in a function with eight return sites and no local of either name | 0 |
| The clause reads the binding through `.*` instead of passing it on (`for_clause.*.is_none()`) | 0 |
| `src/expr.yo`'s `while_parts` as first written, through a root that calls it | 10; 0 after the rename |

Measured 2026-12-20 with the v0.2.90 seed (`yo 0.2.90`, `~/Workspace/Yo-wt/v91-seed090/bin/yo`). The tree-built compiler was not measured: the branch's stage 1 could not be built before the rename.

## Root cause

Read from the emitted C of one function; the place in `src/codegen/` that decides the read was not traced.

A contract is checked at every return. At the two return sites of `while_parts` that come before the body's locals exist, the check of `match(&parts.*.invariant, .Some(inv) => ast_expr_is_fn_call_of(inv, …))` is:

```c
__yo_t_2658405462449154896* __yo_pat___yo_v_inv = &((*__yo_v_parts).__yo_v_invariant);
__yo_t_2658405462449154896* __yo_v_inv = __yo_pat___yo_v_inv;
bool t = yo_id_14623923324870759305000000((*__yo_v_inv), …);
```

At the five return sites inside the loop, the body's local `inv` (`__yo_v_inv`, an `Option(AstExpr)`) is in scope, so the clause's binding of the same source name is renamed, and the call no longer reads it:

```c
__yo_t_2658405462449154896* __yo_v_inv_s0 = &((*__yo_v_parts).__yo_v_invariant);
bool t = yo_id_14623923324870759305000000(__yo_v_inv_s0, …);
```

`ast_expr_is_fn_call_of`'s parameter is `e : &AstExpr`, and `AstExpr` is an `Rc`: the callee receives the handle, so a reference to one owes a read (`*`) wherever it is passed on. The renamed binding is a pointer to the slot and is emitted as the argument itself: `AstExpr*` (a `struct … **`) where the callee takes `AstExpr`. A use through `.*` reads the slot and is right, which is why `_evaluate_head_clauses`' clause (`for_clause.*.is_none()`, the same collision) compiled.

## Fix shape

Decide the read of a by-reference binding from what the binding is, wherever the contract check emits a call argument for a pattern binding — not by a lookup that the renaming defeats. A regression test is the reproducer's shape compiled to C and type-checked (the internal test suite already compiles fixtures in process: `tests/internal/compile.test.yo`); it fails before the fix on the C, not on a Yo diagnostic.

Until then a clause's bindings are named for the clause (`inv_clause`, `dec_clause`, `for_clause_out` in `src/expr.yo` and `src/evaluator/exprs/while.yo`), and `.github/instructions/yo-design.instructions.md` says so.
