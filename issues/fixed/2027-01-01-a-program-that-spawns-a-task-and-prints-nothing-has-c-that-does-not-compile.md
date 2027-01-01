# A program that spawns a task and prints nothing has C that does not compile: `unknown type name` in `Option(Allocator)`

**Status:** fixed in v0.2.99

**Severity:** S2 — the first program of the async manual does not build through the C backend (the default). A regression: v0.2.98 compiles it.

**Found:** 2027-01-01, by compiling the programs of `docs/` for the trial of VERDICTS-142 A2. CI runs `yo check` on them, which emits no C.

## Reproducer

```yo
main :: (fn(io : Io) -> unit)({
  task1 := io.async((io : Io) => i32(1));
  handle1 := io.spawn(task1);
  result1 := handle1.await();
});
export(main);
```

```
error: unknown type name '__yo_t_12115896269206693146'
  925 |     __yo_t_12115896269206693146 __yo_v_value;
      |     ^
1 error generated.
yo: error: compile: C compiler failed (exit 1)
```

The line is in the payload of `Option(Allocator)`, whose struct is emitted, while the struct of `Allocator` is not.

| Compiler | Result |
| --- | --- |
| v0.2.98, the release | compiles, exit 0 |
| v0.2.99 tree (`1f7c4027f3`), C | the error above |
| v0.2.99 tree, LLVM | compiles, exit 0 |
| v0.2.100 tree (`7aaabd8bca`), C | the error above |

With `io.await(io.async(...))` in place of the spawn it compiles. `docs/en-US/ASYNC_AWAIT.md` has two such programs, the first and the one at line 1271.

## Cause

The printer compares the types of both sides of every assignment before it writes a body (`src/codegen/yir/agree.yo`, new in v0.2.99), and it compared them by their C names. To ask for the C name of a type that the walk over the program did not collect declares it on demand, and that declares the type alone, not the types it holds (`issues/fixed/2027-01-01-a-type-declared-on-demand-is-declared-without-the-types-it-holds.md`). `Option(Allocator)` stands in an assignment of the task, and nothing in the C of the program uses it.

## Fix

Two types of one key have one C name, so the comparison looks at the keys first and does not ask for a name then. Test: `tests/cli-cases/a-task-in-a-program-that-prints-nothing`.
