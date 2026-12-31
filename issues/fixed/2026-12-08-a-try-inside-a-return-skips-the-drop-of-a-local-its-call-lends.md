# A `try` inside a `return` skips the drop of a local its call lends

**Severity:** S2. The compiler leaks its argument list on every call whose funcval runtime evaluation fails. A def-time trial is such a failure: its error is swallowed and evaluation goes on. Under ASan the internal tests' leak verdict fails; CI runs them with `YO_TEST_LEAK_VERDICT=0`, so it does not see this.

Found 2026-12-08 by lane v86-p1p4 while gating STD_RUST_ALIGNMENT P-1. It is develop's: the reproducer leaks the same 3 × 32 bytes on develop `bfadf49ba`. Status: fixed on `v0293/try-exit-drops-lent-local` (v0.2.93).

## Root cause

The title names one shape of it. A local that some path moves is not in its scope's drop list, so the evaluator gives
the drop to each `return` taken before the move (`_attach_early_return_only_drop_to_returns`, `src/evaluator/exprs/begin.yo`).
That walk attached the drop to a `return(...)` and stopped there: it never entered the operand. An exit inside the
operand, by `try` or by a nested `return`, left without the drop, and the local leaked. The call does not have to lend
the local, and no `try` is needed:

```yo ignore
f :: (fn(fail : bool, early : bool) -> Result(ArrayList(i32), i32))({
  xs := ArrayList(i32).new();
  if(early, {
    return(.Ok({
      if(fail, {
        return(.Err(i32(3)));
      });
      ArrayList(i32).new()
    }));
  });
  .Ok(xs)
});
```

`f(true, true)` leaked `xs`. The same held in a loop body, a closure, an async body and a `match` arm. A local that no
path moves was dropped, and so was one whose exit is bound first (`r := try(g(&xs)); return(.Ok(r));`), which is why
this section and the next, written before the cause was known, look at the `try` and at the lend.

## Fix

The walk enters the operand of a `return` as it enters the arguments of any other call, with the same rule for a local
that is an earlier by-value argument. Test: `tests/return-operand-exit-drops.test.yo`, which counts drops; 10 of its 11
rows failed before the fix, and the 11th guards against a second drop.

## The defect, as first seen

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

Reproducer: `issues/repros/2026-12-08-try-in-return-skips-lent-local-drop.yo`, the runtime-mode case of `tests/internal/verifier-list-len.test.yo` as a program. Run locally, that case fails on its leak verdict: LeakSanitizer reports 3 × 32 bytes from `runtime_arg_exprs.push(...)`.

Built with `-g` and run, the reproducer leaks the same 3 × 32 bytes from the same `push` on two trees:

| Tree | Leak |
| --- | --- |
| develop `bfadf49ba` | 3 × 32 B (plus 1 B from a module-init literal) |
| P-1 (`0c26c4798`) | 3 × 32 B |

The C was instrumented to print the exit `_evaluate_function_call_unanchored` takes while `runtime_arg_exprs` is live. All three leaks leave through the `try`'s error exit above. With `YO_DEBUG_SWALLOW=1`, each exit is followed by the swallowed error of a def-time trial of an `ArrayList` function. All three are the same E0601, in `ensure_total_capacity`'s `self._ptr = .Some(typed_ptr)` (`std/collections/array-list.yo:351` on develop). Develop's `yo check` swallows the same three:

```text
[swallow] error[E0601]: Incompatible types for field "value":
- Expected: *(T)
- Given  : *(T)
These are two different declarations with the same name.
```

The other two give `*(Item)` and `*(unit)`. An earlier P-1 `ArrayList.get`, `.Some(&self(index))`, also failed a def-time trial, with E0914 ("`&self(index)` lends a temporary"). The P-1 PR reads through the buffer pointer instead, `.Some(&_ptr.add(index).*)`, as develop's by-value `get` did. That only keeps a further failing trial away; it is not a fix for this leak.

## Fix direction, as first proposed

Make the `try` error exit drop every live local that it does not move, lent ones included. The test is `tests/internal/verifier-list-len.test.yo` run locally without `YO_TEST_LEAK_VERDICT=0`: its runtime-mode case fails on the leak verdict today and passes after. The three E0601 trials are a separate question: why a def-time trial of these `ArrayList` functions sees two `T`s.
