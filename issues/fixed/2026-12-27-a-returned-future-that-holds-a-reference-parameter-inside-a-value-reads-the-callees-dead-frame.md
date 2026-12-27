# A returned future that holds a `&` parameter inside another value reads the callee's dead frame

**Severity:** S1. `yo check` accepts the program, it has no `unsafe`, and the emitted C reads a stack frame that has
returned.

**Status:** fixed (v0.2.96). Tests: `tests/async-await.test.yo`, `tests/closure-capture-list.test.yo`.

- Filed: 2026-12-27, by the lane that makes the loan-facts pass the borrow checker (v0.2.96, B4).
- Component: `src/types/utils.yo`, `_result_may_point_into_params` (read by `fn_param_is_ptr_borrow`).
- Seen with the released 0.2.93 and with a build of `580a887f97`.

## Reproducer

`issues/repros/2026-12-27-a-returned-future-that-holds-a-reference-parameter-inside-a-value-reads-the-callees-dead-frame.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
_opt :: (fn(generic(p : Origin), t : Option(&(String, p)), io : Io) -> Impl(Future(usize)))(io.async({ t }(e : Io) => match(t, .Some(x) => x.len(), .None => usize(0))));
_outer :: (fn(kept : &String, io : Io) -> Impl(Future(usize)))(_opt(.Some(kept), io));
main :: (fn(io : Io) -> unit)({
  s := String.from("a text of main that is long enough for the heap");
  println(`${io.await(_outer(&s, io))}`);
});
export(main);
```

The program is right: `s` outlives the future. `yo check` ends with 0. With `--optimize 0 --sanitize address`:

```text
ERROR: AddressSanitizer: stack-use-after-return
READ of size 24
  This frame has 1 object(s):
    [32, 56) '__yo_v_kept.byval' <== Memory access at offset 32 is inside this variable
```

The same happens when the parameter is inside a struct over an origin (`_work(V(kept)(text : kept, n : usize(1)), io)`), with
that struct in a local or made by a call.

## Root cause

C receives a `&T` parameter by value unless it may outlive the call (decision 34). `_result_may_point_into_params` says yes
for a reference, for a type that carries an origin and for every `Impl(...)` result but a future. A future was left out
because its body keeps its own copy of a parameter that its capture list names (`_lent_param_capture_fields`,
`src/codegen/exprs/async.yo`). A parameter that reaches the future inside another value has no such copy:

```text
static inline ..._fut_t yo_id_...(__yo_t_9864683030842784116 __yo_v_kept, ...) {
  ... .__yo_v_Some = { .__yo_v_value = (&(__yo_v_kept)) } ...
```

E0909 ("This future borrows the `&` parameter ... through a value it captures") refuses the case where the function's own
`io.async` captures the value. It does not see a value handed to another function that makes the future.

## Why it matters for the loan-facts pass

The pass accepts more right programs of this shape than the tree checker (a holder in a local whose method makes the
future), and each of them reads the dead frame. So this has to be fixed before the pass decides (LOAN_FACTS_PASS §8.5
item 2).

## Fix

`_result_may_point_into_params` says yes for a future, so a function that returns one takes its `&T` parameters by pointer, and
the future holds the caller's place however it reaches it. The caller keeps the place while the future lives (E0911, E0912).

With that, an `io.async` body that names a `&` parameter without a capture list has a pointer to capture. VERDICTS-44 R-CAP-1
had already decided what such a capture means, and it was not built: it is the entry `{ name }`, a copy of the reference. It
holds for closures, `io.async`, `gen`, `coro` and `Thread.spawn` bodies alike (`_reference_copy_entry`,
`src/evaluator/values/anonymous-function.yo`; decision `VERDICTS-44.implicit-capture-of-a-reference`). A fused await passes and
declares pointer parameters as a call does (`emit_fused_await`, `src/codegen/exprs/async.yo`).
