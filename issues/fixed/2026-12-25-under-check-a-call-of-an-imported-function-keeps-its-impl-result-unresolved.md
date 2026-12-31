# Under `check`, a call of an imported function keeps its `Impl(...)` result unresolved

**Severity:** S3 — `yo check` types a call differently from `yo compile`: the call's `Impl(...)` result has no
hidden type when the callee's body was evaluated by another module. No diagnostic of today was found to read the
difference; the YIR builder is the first reader, and under `check` it could not lower the caller.

**Status:** FIXED 2026-12-25 on `v0294/ir-spine`. Regression test: the cli case
`check-and-compile-lower-the-same-caller-of-an-imported-wrapper`.

**Found:** 2026-12-25 by the `ir-spine` lane, from the bodies the builder counted `skipped: unresolved Impl` under
`check` and lowered under `compile`.

## Reproducer

Two modules and any std.

```yo
// lib.yo
answer_later :: (fn(generic(P : Type), p : &P, io : Io) -> Impl(Future(i32)))(
  _answer(i32(41), io)
);
_answer :: (fn(x : i32, io : Io) -> Impl(Future(i32)))({
  io.async(io => {
    x + i32(1)
  })
});
export(answer_later);
```

```yo
// main.yo
{ answer_later } :: import("./lib.yo");
joins_through_the_wrapper :: (fn(io : Io) -> Impl(Future(i32)))({
  a := i32(1);
  answer_later(&a, io)
});
main :: (fn(io : Io) -> unit)({
  _n := io.await(joins_through_the_wrapper(io));
});
export(main);
```

## Observed (a stage 1 of `v0294/ir-families` e309e59f03)

```text
$ YO_YIR=dump:joins_through_the_wrapper yo check main.yo 2>&1 | grep -E '^body |unresolved'
[yir] skipped: unresolved Impl: 3
$ YO_YIR=dump:joins_through_the_wrapper yo compile main.yo --emit-c --skip-c-compiler 2>&1 | grep -E '^body |unresolved Impl'
body joins_through_the_wrapper  kind=fn  closed  complete  phase=built
[yir] skipped: unresolved Impl: 1
```

Under `check` the result of `answer_later(&a, io)` is the bare `Impl(Future(i32))`, and so are the result of the
instance of `answer_later` and of `joins_through_the_wrapper`. Under `compile` each hides the future of `_answer`'s
`io.async` block. (The one body both commands count is the prelude's, which is another matter.) Both commands
accept the program.

## Root cause

A function whose body is an `io.async` block is registered with its declared, bare `Impl(Future(R))`
(`calls/function-type.yo`: "the call reads the body's type"). A call of it gets the hidden type from the callee's
BODY stamp: `calls/function.yo` reads `expr_info_table_get(&ctx.expr_info_table, <the callee's body>)` and stamps
the call with that body's type.

`check` gives each demand-loaded module its own ExprInfo table and drops it when the module is done
(`module-manager.yo`, `_no_shared_expr_info_table`); `compile` shares one. The instance of `answer_later` is made
while main.yo is evaluated, so its body's call of `_answer` is evaluated against main.yo's table, where
`_answer`'s body has no stamp. The bridge took that for a function still being evaluated (a recursive call) and
left the result bare. The instance's own body result is recorded with its cache entry
(`SpecializedFunctionCache.body_result`), so the bare type was recorded there and every later call of the instance
read it.

`specialized_body_result` already keeps a specialization's body result past its table
(issues/fixed/2026-12-05-d3-misses-a-dropped-join-future-when-std-async-made-the-same-scoped-handle-instance-first.md).
Nothing kept the result of a function that is no specialization.

## Fix

While a module's table is alive, the loader summarizes the bodies evaluated into it
(`summarize_function_bodies`, issues/fixed/check-cannot-see-function-bodies-from-other-modules.md). It now also
keeps, for each function that declares an `Impl(...)` result, the type its body's stamp has, one resolved level
opened (`note_function_body_result`, `src/expr-info.yo`). The bridge in `calls/function.yo` reads it where the
table has no stamp (`function_body_result`), before it takes the call for a recursive one, and
`specialized_body_type` reads it after the specialization's record. `purge_mutation_summaries` drops the kept
results of a module that is evaluated afresh, and `mutation_summary_entry_count` counts them, so the LSP plateau
test covers them.

`compile` never summarizes (one table), so nothing is kept there and its calls are typed as before.
