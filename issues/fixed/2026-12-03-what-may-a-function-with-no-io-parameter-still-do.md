# What may a function with no `io` parameter still do?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-03 by the Effect-TS audit lane ([`plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md`](../../plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md), FX6).

**Decided 2026-12-09: the recommendation, A now and B after v0.3.0.** The maintainer adopted FX6 (with FX1) on 2026-12-09. A landed in v0.2.87 (lane `v87-fx`): `docs/en-US/CAPABILITIES.md` and `docs/zh-CN/CAPABILITIES.md` carry the ambient set as a closed table. B is adopted and scheduled after v0.3.0. See "Resolution" below.

## The question

[`ERRORS_AS_VALUES`](../../plans/reference/ERRORS_AS_VALUES.md) describes Yo's capabilities as "explicit interface values (`io : Io`, allocators by argument, no ambient authority, `yo effects`)". Its §7 plans a `CAPABILITIES.md` at E-5 that says "a callee cannot use what it was not handed", and a README line that says "I/O, allocation and failure are in every signature".

Two things in the tree are outside those sentences. Neither is a bug: each follows from a rule that was decided on purpose.

**1. Rule 2 of [`IO_INTERFACE_AND_STD_RUNTIME`](../../plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md): "A blocking syscall is not an `Io` operation."** So these take no `io`, and any function may call them:

| Operation | Where |
| --- | --- |
| Write to stdout and stderr | `println`, `eprintln` |
| Read the environment, the arguments, the working directory; change the working directory | `std/env`: `env.var`, `args`, `current_dir`, `set_current_dir` |
| Read the clocks | `Instant.now`, `SystemTime.now` (`std/time/instant.yo`) |
| Block the thread | `sleep_blocking` (`std/time/sleep.yo`) |
| Draw from the thread's random generator | `rand_u64` and its siblings (`std/rand.yo`) |
| Read and set the logger's level, output and sink | `std/log` |
| End the process | `std/process`'s `exit` |
| Start a thread | `Thread(T).spawn` (`std/thread.yo`) |

**2. Starting a thread hands its body an `Io`.** `Thread(T).spawn` takes `Impl(FnOnce(io : Io) -> T, Send)` and no `io` of its own, so a function that was handed no `Io` can obtain one. This program was checked, compiled and run on a develop-built binary (`49b26f1f4`) with the tree's std at `55ae1f102`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Thread } :: import("std/thread");
{ Path } :: import("std/path");
{ read_to_string } :: import("std/fs/file");
{ Exception, IoExn } :: import("std/error");

// No `io` in the signature, and no pragma in this file.
peek :: (fn() -> usize)({
  t := Thread(usize).spawn((io : Io) => {
    exn := Exception(throw : (e -> unwind(usize(0))));
    s := io.await(read_to_string(&Path.new(`/etc/hostname`), io), IoExn(io : io, exn : exn));
    s.len()
  });
  t.join()
});

main :: (fn() -> unit)({
  n := peek();
  println(`read ${n} bytes with no io parameter`);
});
export(main, peek);
```

```text
$ ./p1
read 8 bytes with no io parameter
$ yo effects p1.yo
p1.yo
  main: (none)
  peek: (none)
```

`yo effects` reads signatures, so its `(none)` is true of the signature. It is not true of the function.

## Why it matters now

- E-6 removes the effect row from `Future`. After E-6c the parameter list is the only record of what a function can do, and `yo effects` is the only tool that reads it.
- E-5 writes the capability sentences into the user docs. They should be the ones the tree satisfies.
- Effect, the library built around a requirements channel, has the same split and states it: five default services (`Clock`, `ConfigProvider`, `Console`, `Random`, `Tracer`) are usable everywhere and do not appear in the `R` type (<https://effect.website/docs/requirements-management/default-services/>). The lesson is the stated list, not the particular five.

## Options

| | Option | Cost |
| --- | --- | --- |
| A | **State the ambient set.** `CAPABILITIES.md` carries the table above as a closed list: what any function may do without being handed a value. The sentence becomes "a callee cannot use the event loop, an allocator or a user capability it was not handed". `Thread(T).spawn` is in the list, with the note that it grants an `Io` | A doc table at E-5 |
| B | A, and **`yo effects` reports it**: a second column of ambient kinds (`stdout`, `env`, `clock`, `rand`, `log`, `exit`, `thread`), computed over bodies by the reach walk D1 already has (`src/evaluator/effects/mutation-summary.yo`), from a tag on the std functions that are the leaves | M (*judgment*): a tag on about 30 std functions, one summary bit set, the report, both doc languages |
| C | **Close the thread door**: `Thread(T).spawn(f, io)` takes the spawner's `io` as a permit | Breaks every sync program that uses threads for CPU work (`main :: (fn() -> unit)` in the pack's own example), and buys little while row 1 stays open |
| D | **Thread everything**: a `Clock`, `Env` and `Console` value beside `io` | A parameter on most functions in the tree. Effect, with inference to carry the cost, chose not to |

## Recommendation

A at E-5, B after 0.3, never C or D.

- A costs one table and makes two sentences true.
- B is what makes "this function is pure" a checked claim, for a model reading a signature or a reviewer reading a diff. It is a report, not a type-system feature: no signature changes, nothing is rejected.
- C treats one row of the table as special. If the thread row is ever closed, it is closed with the rest, and that is D.
- D is the design Effect's own default services argue against.

Decide before E-5 writes `CAPABILITIES.md` (v0.2.86).

## Resolution

Decided 2026-12-09 by the maintainer's adoption of FX6: option A in v0.2.87, option B after v0.3.0, never C or D.

- **A, done.** `CAPABILITIES.md` (both languages) gains "What every function may do", a closed table of the operations any function may perform with no capability handed to it, each with the std names checked by grep on develop `666973058` and the reason it is ambient. Its opening sentence is now "a Yo function cannot use its caller's event loop, an explicit allocator or a capability the program defines unless it is handed one", and "a function with no `Io` parameter does no I/O" became "starts no operation on its caller's event loop". The table has every row of the list above, `Thread(T).spawn` included, and adds what the list missed: the terminal (`std/term`), signal handlers (`std/signal`), facts about the process and machine (`id`, `platform`, `arch`, `available_parallelism`, `thread_id`, `cpu_id`), `panic` and a failed `assert` beside `exit`, `ThreadPool.new`/`spawn`/`spawn_on` beside `Thread(T).spawn`, and allocation on the global allocator (every creation with no `alloc` argument, `Allocator.global()`). `unsafe` code and a module's own variables are named as outside the table. The `yo effects` section says the report reads signatures, so a function that prints or starts a thread reports `(none)`.
- **B, adopted and scheduled after v0.3.0.** `yo effects` reporting ambient kinds per function, computed over bodies (FX6 step 2 in the plan). Not started.
