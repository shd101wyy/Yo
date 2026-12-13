# A coroutine's parameter is assigned but never declared when its local never crosses a `yield`

**Severity:** S1 — `yo check` accepts the program; the C compiler rejects it (`use of undeclared identifier`), so a valid coroutine cannot be built.

## Symptom

`tests/cli-cases/contracts-runtime-coro-completes-fails-at-each-exit` failed to compile:

```text
ret.c:3026:9: error: use of undeclared identifier '__yo_v_first'
ret.c:3063:9: error: use of undeclared identifier '__yo_v_first'
```

Reproducer (`tmp/v3`, a coroutine whose body is `{ first }`):

```yo
exits :: (fn() -> Impl(Coroutine(i64)(Yield := unit, Return := i64)))(
  coro((first : i64) => { first })
);
```

`yo check` passes; `yo compile --skip-c-compiler` emits a step that reads the parameter from a C local it never declares:

```c
static inline int …_step(…, int64_t __yo_arg) {
  sm->__yo_param_0 = __yo_arg;  // first, the first resume's argument
  *__yo_res = __yo_v_first;     // the local, declared nowhere
```

## Root cause

`_emit_gen_functions` (`src/codegen/exprs/gen.yo`) builds the step's `sm_var_map` and puts the coroutine's synthetic parameter slot `__closure_param_0` in it. `emit_frame_step_body` (`src/codegen/async/state-machine.yo`) then replaces `context.state_machine_variables` with the map it builds from the frame analysis, which does not carry that synthetic entry. A parameter read therefore fell through to the name-based C local path and rendered `__yo_v_first`, which the prologue declares only when the parameter is a **step-local** (`param_c_local`), not when it is a frame field.

## Fix

`emit_frame_step_body` gains an `entry_sm_vars` parameter (`.None` for an `io.async` block): the caller's synthetic entries are merged into the map the body builds, when not already present. `_emit_gen_functions` passes the `__closure_param_0` entry. A parameter read then resolves to its frame field (`sm->__yo_param_0`, or the step's C local when `param_c_local` is set), as both prologue branches already emit.

## Tests

- `tests/cli-cases/contracts-runtime-coro-completes-fails-at-each-exit`: compile failed before, passes after.
- `tests/coroutines.test.yo`'s C14 and CV-1a cases.
