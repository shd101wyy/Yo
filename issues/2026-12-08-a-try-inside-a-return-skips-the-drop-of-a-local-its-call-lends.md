# A `try` inside a `return` skips the drop of a local its call lends

**Severity:** S2. The compiler leaks its argument list on every call whose funcval runtime evaluation fails. A def-time trial is such a failure: its error is swallowed and evaluation goes on. Under ASan the internal tests fail.

Found 2026-12-08 by lane v86-p1p4 while gating STD_RUST_ALIGNMENT P-1. Develop's C shows the defect too: P-1 only made the failing path run in a test. Status: open.

## The defect

`_evaluate_function_call_unanchored` (`src/evaluator/calls/function.yo`) ends its funcval arm with:

```yo ignore
return(.Ok(try(_evaluate_funcval_runtime_call(expr, …, &runtime_arg_exprs, &evaled_arg_infos, …))));
```

In the C a stage 1 emits for `src/main.yo`, the `try`'s error exit drops the arm's other locals but not `runtime_arg_exprs`. The two neighbouring exits drop it: the `__yo_effect_escaped` exit and the normal return. Two trees were compiled with one stage 1 of the P-1 tree, and both show it:

| Tree | error exit of that `try` drops `runtime_arg_exprs` |
| --- | --- |
| develop (bfadf49ba) | no |
| P-1 | no |

Binding the call first (`fv_rt_call := _evaluate_funcval_runtime_call(…); return(.Ok(try(fv_rt_call)));`) does not change it either. So the cause is not that the lend sits inside the `return` expression. The local is left out of the error exit's drops while the call that lends it is live.

## How it showed

Reproducer: `issues/repros/2026-12-08-try-in-return-skips-lent-local-drop.yo`, the runtime-mode case of the test as a program.
`tests/internal/verifier-list-len.test.yo` fails its runtime-mode case: LeakSanitizer reports 3 × 32 bytes from `runtime_arg_exprs.push(...)`. Compiling `tests/internal/compile.test.yo`'s fixtures leaked the same way (3 of 6 tests).

The failing call was a def-time trial of P-1's first `ArrayList.get`/`Deque.get` body, `.Some(&self(index))`. It raised E0914 ("`&self(index)` lends a temporary"), which the trial swallowed:

```text
[swallow] error[E0914]: `&self(index)` lends a temporary, and parameter "value" would hold that reference by value: …
```

`YO_DEBUG_SWALLOW=1 yo check` lists that error on the P-1 tree, for the runtime fixture `tests/spec/fixtures/valid/dml-list-get-runtime.yo` and for a program that calls every getter. It does not list it on develop.

## Mitigation in the P-1 PR

`get` reads through the buffer pointer, `.Some(&_ptr.add(index).*)`, as develop's by-value `get` did. With that, the swallowed-error profile of both programs matches develop's, and the internal test passes.

## Fix direction

Make the `try` error exit drop every live local that it does not move, lent ones included. The test is to restore `.Some(&self(index))` in `ArrayList.get` and run `tests/internal/verifier-list-len.test.yo`: it fails under its default ASan run today and passes after.
