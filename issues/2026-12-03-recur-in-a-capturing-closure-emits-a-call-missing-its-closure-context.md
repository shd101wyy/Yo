# `recur` inside a capturing closure emits a self-call with no closure context

**Severity:** S2 — a valid program that recurses with `recur` inside a closure that has captures fails at the C compiler ("too few arguments to function call, expected 2, have 1"). Calling the closure by its own name is not available (it is anonymous), so the workaround is to restructure the recursion, or to use a `fn` literal with an implicit capture, which is not the same program.

- Filed: 2026-12-03, finding 1 of the SICP feasibility audit (`plans/backlog/SICP_IN_YO.md`). Found while writing a SICP chapter-1 iterative process (`sqrt`'s `good-enough?`/`improve` pair) as nested local closures.
- Status: open.
- No duplicate: no doc under `issues/` names `recur` and `closure_context` together. The nearest neighbour is [`2026-10-24-recur-lends-a-local-mut-by-value-in-c.md`](2026-10-24-recur-lends-a-local-mut-by-value-in-c.md), which is about argument *modes* in `generate_recur`, not the callee's hidden first parameter.

## Reproducer

`issues/repros/2026-12-03-recur-in-a-capturing-closure-emits-a-call-missing-its-closure-context.yo`:

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  k := i32(1);
  (g : Impl(Fn(n : i32) -> i32)) = ({ k }(n : i32) => cond(
    (n <= i32(1)) => i32(1),
    true => (k + recur(n - i32(1)))
  ));
  assert(g(i32(3)) == i32(3), "capturing recur");
});
export(main);
```

Expected: the program runs and the assertion holds (`k + k + 1 = 3`).

## Output

On the published v0.2.82 seed (`yo 0.2.82`, bundled std), 2026-12-03. `yo check` accepts the program (`evaluator OK`); `yo compile … --optimize 1`:

```text
/…/sicp-rec.c:3041:300: error: too few arguments to function call, expected 2, have 1
 3041 |     int32_t _file____… = closure_yo_id_11372390721360982749000000(((int32_t)__yo_sub_chk_s(…
      |                          ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~                                     ^
/…/sicp-rec.c:3033:22: note: 'closure_yo_id_11372390721360982749000000' declared here
 3033 | static inline int32_t closure_yo_id_11372390721360982749000000(void* closure_context, int32_t __yo_v_n) {
1 error generated.
yo: error: compile: C compiler failed (exit 1) on /tmp/sicp-rec.c
```

The same input under `--emit-c` shows the two call sites side by side — the ordinary one carries the context, the `recur` one does not:

```c
/* the call through the binding, emitted by the ordinary call path */
int32_t _file____User_temp_… = closure_yo_id_11372390721360982749000000(&(__yo_v_g), 3);

/* the `recur` self-call, emitted by generate_recur */
int32_t _file____User_temp_… = closure_yo_id_11372390721360982749000000(
    ((int32_t)__yo_sub_chk_s((long long)(__yo_v_n), (long long)(1), …)));
```

A `fn` literal with an **implicit** capture (`(fn(n : i32) -> i32)(cond(… recur(…) …))` over an outer `k`) is rejected earlier, at `yo check`, with E0401 "Variable k not found" — that is the separate finding filed as `2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.md`.

## Root cause

`generate_recur` (`src/codegen/exprs/recur.yo`) builds the callee name from `context.base.current_function_name` and then appends only the argument list:

```yo ignore
      call_code := context.base.current_function_name.clone();
      call_code.push_str("(");
      call_code.push_string(&args_list);
      call_code.push_str(")");
```

For a closure, `current_function_name` is the closure's own C function, whose first C parameter is the hidden `void* closure_context` (`generate_function_prototype`, `src/codegen/functions/declarations.yo:107`, driven by `is_closure_fn(func_id)`). The ordinary static-dispatch path does not call that function with a bare name at all — it goes through the capture struct (`src/codegen/exprs/closures.yo`, the `is_closure_fn` branch at `:503`) or, for an `Impl(Fn)` local, through `impl_closure_call_map`, which is keyed by capture-struct id (`register_impl_closure_call_mappings`, same file). `generate_recur` predates the closure context and is reached unchanged for a closure body.

`Closures.yo`'s context for the body is already available at the point `generate_recur` runs: `context.current_closure_captures`, `current_closure_capture_frame_level` and `current_closure_capture_type_c_name` are set by the enclosing generation loop (`src/codegen/functions/generation.yo`, the `is_closure_fn` arm that reads `get_closure_capture_info`), and are `None` for a plain function. A `recur` inside a non-closure function must keep emitting the bare call, so the fix is conditional on them.

## Fix direction

In `generate_recur`, when the current function is a closure, emit the self-call through the same path an ordinary call through the closure value takes: pass the capture struct's address as the first argument (`&(<cap>*)closure_context` — the body's own context, since a `recur` is a call to itself), and keep the ABI-argument handling for the user parameters unchanged. Two details to pin while fixing:

1. `context.current_function_type` must be the closure's type so `fn_abi_param_is_ptr` still lines up after the extra leading argument; the existing `_apply_ref_amp` call builds `abi_is_ptr` from it.
2. The `FnOnce` arm: a closure typed `FnOnce` owns its captures, and a `recur` after a capture was moved out is a use-after-move. If the evaluator cannot reject that, the fix should reject `recur` inside an `FnOnce` closure with a message naming the by-name alternative (a `fn` item at module level, or a struct method).

## Test

The reproducer becomes `tests/recur.test.yo`'s capturing-closure case (it currently covers only module-level and non-capturing forms). The test fails at the C compiler before the fix and passes after it.
