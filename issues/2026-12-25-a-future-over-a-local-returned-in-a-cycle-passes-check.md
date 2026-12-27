# A future over a local, returned inside a cycle of functions, passes `check`

**Severity:** S2 — `yo check` accepts a function that returns a future holding a reference to its own local, when the callee is a function of the same cycle whose body is still being evaluated; the C compiler then refuses the emitted C, so no wrong program was seen to run.

- Filed: 2026-12-25, found writing the rejecting twins of `result-holds-*` (LOAN_FACTS_PASS §4.6).

## Reproducer

`issues/repros/2026-12-25-a-future-over-a-local-returned-in-a-cycle-passes-check.yo`:

```yo
{ String } :: import("std/string");
// A cycle through two functions.
_even :: (fn(text : &String, n : usize, io : Io) -> Impl(Future(usize)))({
  owned := n;
  io.async({ text, owned }(e : Io) => cond((owned == usize(0)) => text.len(), true => e.await(_odd(text, owned - usize(1), e))))
});
_odd :: (fn(text : &String, n : usize, io : Io) -> Impl(Future(usize)))({
  local := text.clone();
  _even(&local, n, io)
});
main :: (fn(io : Io) -> unit)({
  s := String.from("a");
  got := io.await(_even(&s, usize(2), io));
  _ := got;
});
export(main);
```

`yo check` (v0.2.93): no error. `yo compile`:

```text
r7.c:9097:31: error: initializing '__yo_t_8017826704483567047 *' (aka 'struct __yo_t_8017826704483567047_struct *') with an expression of incompatible type '_file____tmp__temp_54178463500323550030_fut_t'
yo: error: compile: C compiler failed (exit 1) on r7.c
```

With `_odd` written before `_even` and called from `main`, the program is refused as it should be:
E0912, "Cannot return a value holding `local`" at `_even(&local, n, io)`. A function that returns
`recur(&local, ...)` after an early `return(io.async(...))` is accepted by `check` too.

## Root cause

The parameters that a returned future holds are recorded when the callee's body has been evaluated
(`_note_fn_future_result_roots`, `src/evaluator/utils.yo`) and read at the call
(`_callee_future_result_origins`, `src/evaluator/calls/function.yo`). In a cycle the call is met first. No record
is read as "holds none", where it means "not known".

## Fix

The loans pass takes every parameter where it has no verdict on the callee, so the switch (LOAN_FACTS_PASS §8.5)
closes it for a body the builder lowers. The invalid C is a bug of its own, near
[`2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type`](2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md).
Not fixed in the tree checker (§12: `waits`).
