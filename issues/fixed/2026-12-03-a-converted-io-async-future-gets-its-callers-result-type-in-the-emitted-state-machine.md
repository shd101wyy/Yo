# A `try` in a fused `io.async` wrapper completes its caller, and the C does not compile

**Severity:** S2. A valid program fails at the C compiler (rc 1) when the wrapper's and the caller's result types differ. When they are the same, the C compiles and the caller completes early with the wrapper's error: a silent miscompile. It blocked ERRORS_AS_VALUES E-3b (`std/process/command.yo`) and E-3c (`std/net/udp.yo`).

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b), with a stage 1 of `07a6dc06b` (develop `abce3de78` + E-3a + E-3b).
- Reduced and fixed: 2026-12-04 by lane v84-fix-smres. It reproduces on develop with the v0.2.83 seed. The bug was in await-site fusion (`plans/reference/ASYNC_AWAIT_SITE_FUSION.md`), not in the evaluator.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
_leaf :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(io.async((e : Io) => n));
_check :: (fn(n : i32) -> Result(i32, String))(
  cond((n < i32(0)) => .Err(String.from("negative")), true => .Ok(n))
);
// A fusable wrapper whose block leaves early through `try`.
_checked :: (fn(n : i32, io : Io) -> Impl(Future(Result(i32, String), Io)))(
  io.async(e => {
    r := e.await(_leaf(n, e), e);
    .Ok(try(_check(r)) * i32(2))
  })
);
// Its caller has another result type.
_caller :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async(e => {
    v := match(e.await(_checked(n, e), e), .Ok(x) => x, .Err(_) => i32(-1));
    v + i32(1)
  })
);
main :: (fn(io : Io) -> unit)({
  a := io.await(_caller(i32(4), io), io);
  b := io.await(_caller(i32(-4), io), io);
  println(`${a} ${b}`);
});
export(main);
```

`yo compile tmp/fixme.yo` with the v0.2.83 seed:

```text
fusion: tmp/fixme.yo:16:16 fused (callee tmp/fixme.yo:8:4)
tmp/fixme.c:10704:20: error: assigning to 'int32_t' (aka 'int') from incompatible type '__yo_t_13686085663323763165' (aka 'struct __yo_t_13686085663323763165_struct')
yo: error: compile: C compiler failed (exit 1) on tmp/fixme.c
```

The fix prints `9 0`.

On E-3b, `tests/process/command.test.yo` failed the same way, once for each of the three `Reader.read`/`Writer.write` members that await `_pipe_read`/`_pipe_write`:

```text
tests/process/.yo_selftest_batch_1412860_1_0.bin.c:33673:20: error: assigning to 'size_t' (aka 'unsigned long') from incompatible type '__yo_t_17746981739994970420' (aka 'struct __yo_t_17746981739994970420_struct')
            sm->result = __yo_sm_ret32;
```

On E-3c, `std/net/udp.yo`'s `_recv_from` (`try(NetError.check(r))` in its block) is fused into `recv_from_bytes`, whose result type is another struct (`sm->result = __yo_sm_ret9;`).

## Cause

Await-site fusion runs a single-await `io.async` wrapper's block inside its caller's state machine. A `return` in that block would complete the caller. So v1 rejected such a block in `async_wrapper_fusion_verdict` (`src/expr-traversal.yo`), and left the exit label of the plan's §3.1 rule 6 for later.

The rejection used `expr_tree_contains_return`, a raw-AST walk, and `try(...)` is not a `return` in the AST. The evaluator expands it to a `match` whose failure arm is `return(.Err(...))`, recorded as a macro expansion. So once E-3 converted std's wrappers (`.Ok(usize(try(IoError.check(n))))`), the verdict said "fusable". Codegen then lowered the expansion's `return` with `context.in_async_state_machine`, which is the caller's machine: `sm->result = <the wrapper's Result>; sm->state = -1;`, typed and completed as the caller.

The earlier small repros were clean because they awaited the wrapper from a caller with the same result type. There the C compiles and only the early completion is wrong.

## Fix

The plan's §3.1 rule 6, implemented. While `emit_fused_await` (`src/codegen/exprs/async.yo`) lowers a fused block, it sets `FunctionGenerationContext.fused_site_exit` with three things:

- the site's result lvalue (its result field, or the C local);
- the block's own result type;
- a fresh `__yo_fz_exit_N` label.

`generate_return` (`src/codegen/exprs/return.yo`) handles a `return` in that block in four steps:

1. It snapshots the value with the block's type.
2. It runs its drops and the block's pending drops, as the wrapper's own state machine would.
3. It stores the value in the site's lvalue.
4. It jumps to the label.

The label stands after the block's scope-end drops and before the site's end releases. A block's own state machine clears the exit while it is generated, so a `return` there still completes that machine. Explicit `return`s use the same path, so the verdict now rejects only an `unwind` ("the block unwinds"), which still leaves the enclosing function.

Regression tests are in `tests/async/fusion.test.yo`:

- a `try` exit to a caller with another result type, both inline and after a real suspension;
- a `try` exit to a caller with the same result type;
- explicit `return`s before and after the await, with a local the exits release.
- a closure's own `return` inside a fused block, which leaves only the closure.

The `async-await-fusion-*` cli-cases now report their early-return wrapper as fused. `a-box-future-is-one-task-block` now counts the await of std's `sleep` (whose block ends in `return(())`) as a fused await instead of an embedded frame; the cell counts are unchanged.
