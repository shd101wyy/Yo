# A runtime extern called as a plain function in an `AllowUnsafe` file is E1301, or emits an undeclared C function

**Severity:** S3 — an internal compiler error where a diagnostic belongs. Safe code that calls a
runtime extern by name is rejected with a clear error that ends "a file that genuinely needs
the raw entry point declares `pragma(Pragma.AllowUnsafe)`". A file that does so and calls
`__yo_io_await(fut, io)` or `__yo_io_spawn(fut, io)` as a plain function call gets E1301 ("a
bug in the Yo compiler, not in your program"), and `__yo_join_handle_await(h)` called the same
way is emitted as a C call to a function the generated C never defines, so the C compiler
fails. The three compile when they are written as methods: `io.await(fut)`, `io.spawn(fut)`
and `h.await()`.

Found on 2026-12-13 by the read-only diagnosis of lane `jhb`, while it looked for the cause of
that lane's stage-1 build failure (which was a different thing: the wrong builder). Reproduces
on v0.2.87 and on develop `48856db8d` (a stage-1 binary of develop `cf636d473`; the path
below is the same on both commits).

## Reproducer

Three standalone programs under `issues/repros/`, each with `pragma(Pragma.AllowUnsafe);`:

- `2026-12-13-a-runtime-extern-called-as-a-plain-function-io-await.yo`
- `2026-12-13-a-runtime-extern-called-as-a-plain-function-io-spawn.yo`
- `2026-12-13-a-runtime-extern-called-as-a-plain-function-join-handle-await.yo`

The first and the second:

```text
$ yo compile <repro>.yo
error[E1301]: internal compiler error: an executor lowering (io.spawn, a sync-context await) found no Io expression to call through
This is a bug in the Yo compiler, not in your program — please report it:
https://github.com/shd101wyy/Yo/issues
help: run `yo explain E1301` for more information
```

The third passes the evaluator and fails in the C compiler (gcc 15.2.0's wording; clang's
differs):

```text
repro.c:8961:72: error: implicit declaration of function ‘__yo_join_handle_await’; did you mean ‘__yo_join_handle_abort_raw’? [-Wimplicit-function-declaration]
 8961 |   … = __yo_join_handle_await(__yo_v_h);
repro.c:8961:72: error: invalid initializer
yo: error: compile: C compiler failed (exit 1) on repro.c
```

## Root cause

The prelude declares the three as `extern("Yo", …)` functions and binds them as methods:
`await : __yo_io_await` and `spawn : __yo_io_spawn` on `Io`, `await : __yo_join_handle_await`
on `JoinHandle` (`std/prelude.yo`). The evaluator marks a call of one of them by the callee's
name, however it is spelled (`record_io_builtin_call`,
`src/evaluator/calls/function.yo`; `_is_builtin_call` in
`src/evaluator/async/await-analysis.yo`), so `is_io_await_call` and `is_io_spawn_call` are
true for a plain function call too. Codegen then reads the `Io` to go through from the call's
RECEIVER: `io_call_receiver` (`src/codegen/exprs/await.yo`) recognizes a method call only,
and its `.None` reaches `io_vtable_lowering_code` unguarded
(`src/codegen/exprs/await.yo:67`; the sync-context await at `await.yo:210`, `io.spawn` at
`src/codegen/exprs/generation.yo:677`), which raises E1301.

`is_join_handle_await_call` (`src/evaluator/async/await-analysis.yo`) tests the method shape
instead, so a plain `__yo_join_handle_await(h)` is not recognized as the builtin
(`src/codegen/exprs/generation.yo:1100`): it is emitted as an ordinary call of an extern
whose C definition does not exist, because the builtin is always lowered inline.

E1301's own documentation says no Yo source reproduces it by construction
(`src/diagnostics-registry.yo`); these two programs do.

## Fix direction (not done)

Decide once for every runtime extern: a plain function call of a builtin whose lowering
needs a receiver is an error that names the method spelling (`io.await(fut, io)`), reported
in the evaluator with the file and line of the call; or it is lowered like the method, with
the `Io` taken from the parameter the declaration names. `__yo_join_handle_await` follows the
same rule. A test per spelling goes in `tests/cli-cases/`.
