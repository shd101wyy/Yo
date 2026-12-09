# Capabilities

A Yo function cannot use its caller's event loop, an explicit allocator or a
capability the program defines unless it is handed one. Event-loop I/O,
placement in an allocator and failure all show in its signature:

| Capability   | How a function gets it                          | Example parameter or result |
| ------------ | ----------------------------------------------- | --------------------------- |
| I/O, async   | an `Io` parameter                               | `io : Io`                   |
| Allocation   | an `Allocator` argument                         | `alloc : Allocator`         |
| Failure      | a `Result` result                               | `-> Result(i32, String)`    |
| Anything else | a value of a trait type, passed as a parameter  | `out : &mut H`, `where(H <: Emit)` |

So **the signature is the capability list**, apart from the closed set of
operations below that every function may perform. The type checker makes it
hold in both directions: a body cannot reach an `Io` it was not handed, and a
caller cannot leave out a parameter. A function with no `Io` parameter starts
no operation on its caller's event loop. A function that does not return a
`Result` does not fail with a value its caller has to handle.

## What every function may do

These operations take no capability, and any function may perform them. Each
is a blocking call on process-wide state, which the event loop has no
operation for, or a read of a fact about the process. The list is closed: an
operation std adds outside it takes an `Io`, an `Allocator` or a value the
caller hands over.

| Operation | std | Why it needs no capability |
| --- | --- | --- |
| Write to standard output and standard error | `println`, `print`, `eprintln`, `eprint` (`std/fmt`) | A blocking write to a descriptor every process has. Reading standard input takes `io` |
| Read and change the environment, the arguments and the standard directories | `std/env`: `env.var`, `env.vars`, `env.set_var`, `env.remove_var`, `args`, `current_dir`, `set_current_dir`, `current_exe`, `home_dir`, `config_dir`, `cache_dir`, `temp_dir` | Process-wide state, read or set by one call that does not wait on a device |
| Read a clock | `Instant.now`, `SystemTime.now`, `DateTime.now_utc` (`std/time`) | One `clock_gettime`. Waiting for a time goes through `io`: `sleep(d, io)` |
| Block the thread | `sleep_blocking` (`std/time`) | It stops the thread, and every task on it. It is for threads that run no event loop |
| Draw a random number from the thread's generator | `rand_u32`, `rand_u64`, `rand_f64`, `rand_bool`, `rand_below`, `rand_range`, `rand_range_inclusive` (`std/rand`) | Thread-local state seeded from the OS. A seeded `Rng` is a value, passed like any other, for a reproducible run |
| Log, and set the logger's level, output and sink | `std/log`: `trace` to `error` and their `_target` and `_lazy` forms, `set_level`, `get_level`, `set_output`, `set_timestamps`, `set_sink`, `clear_sink`, `init_from_env` | One process-wide logger, which `main` configures once |
| Query and set the terminal | `std/term`: `is_terminal`, `size`, `term_size`, `supports_color`, `enter_raw_mode`, `restore_mode` | A control call on a standard descriptor |
| Install a signal handler | `on_signal`, `off_signal` (`std/signal`) | A process-wide disposition, set by one call |
| Read a fact about the process or the machine | `id`, `platform`, `arch` (`std/process`); `available_parallelism`, `thread_id`, `cpu_id` (`std/thread`) | Read-only |
| End the process | `exit` (`std/process`); `panic` and a failed `assert` (`std/assert`) | An end, not a result: nothing after it runs |
| Start a thread | `Thread(T).spawn`, `ThreadPool.new`, `spawn`, `spawn_on` (`std/thread`) | A thread's body is handed an `Io` for the new thread's own event loop, so a function that holds no `Io` can do I/O on another thread. It never reaches its caller's loop. A program that uses threads for CPU work has no `Io` to hand them |
| Allocate on the global allocator | every creation with no `alloc` argument (`Box.new(x)`, `ArrayList(T).new()`); `Allocator.global()` | The default placement. Placing in another allocator takes that allocator |

Two things are outside the table: `unsafe` code, which can call C directly
([FFI.md](./FFI.md)), and a module's own variables, which any function in
scope reads by name and which are the program's state rather than a
capability std grants. A capability the program stores in one is ambient
because the program chose so.

## One kind of exit

A function leaves only through its own `return`, and `try(...)` is one. So a
caller always receives what the function returned, and the function's type
and its `ensures` describe every result. A failure is therefore a value, the
`Err` of a `Result` ([ERROR_HANDLING.md](./ERROR_HANDLING.md#one-kind-of-exit)),
and a handler passed as a parameter cannot end the function that called it.

## Reporting capabilities: `yo effects`

`yo effects <file-or-dir>` reads the list off the function type of every
exported top-level `fn`, without reading bodies, so an agent or a sandbox can
ask "may this code do I/O, allocate, or fail?":

```text
lib.yo
  add: (none)
  parse: -> Result(i32, String) [fallible]
  tick: io : Io [io]
  fill: alloc : Allocator [alloc]
  later: io : Io [io]; -> Impl(Future(Result(i32, String))) [fallible]
```

- A parameter of the prelude `Io` type, or of a struct or enum with an `Io`
  field, is kind `io`.
- A parameter of the prelude `Allocator` type (or a struct holding one) is
  kind `alloc`.
- A `Result` result, or a future of one, is kind `fallible`.

`--json` prints one object per module:
`{"file", "functions": [{"name", "effects": [{"param", "type", "via", "kinds"}]}]}`,
with `"via": "param"` for a parameter and `"via": "result"` (and
`"param": "result"`) for a fallible result.

The report reads signatures only, so an operation from
[the table above](#what-every-function-may-do) does not show in it: a
function that prints, or starts a thread, reports `(none)`.

## Handlers

When a function needs a capability Yo has no type for (report progress,
collect output, ask for a value), the capability is a trait and the handler
is a value of a type that implements it. The function takes the handler as a
parameter, like any other:

```yo
{ println } :: import("std/fmt");

// An interface is a trait. An operation is a method.
Emit :: trait(
  emit : (fn(self : &mut Self, v : i32) -> unit)
);

// A handler is a value of a type that implements it.
Sum :: struct(total : i64);
impl(
  Sum,
  Emit(
    emit : (fn(self : &mut Self, v : i32) -> unit)({
      self.total = (self.total + i64(v));
    })
  )
);

// The function takes the handler as a parameter: static dispatch.
evens :: (fn(generic(H : Type), n : i32, out : &mut H, where(H <: Emit)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    out.emit(i);
    i = (i + i32(2));
  });
});

// The same, through an erased handler.
evens_dyn :: (fn(n : i32, out : &mut Dyn(Emit)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    out.emit(i);
    i = (i + i32(2));
  });
});

main :: (fn() -> unit)({
  mut(s) := Sum(total : i64(0));
  evens(i32(10), &mut s);
  println(`sum ${s.total}`);
  mut(t) := Sum(total : i64(0));
  evens_dyn(i32(10), dyn(&mut t));
  println(`sum ${t.total}`);
});
export(main);
```

- `evens` can emit and can do nothing else; its signature says so.
- There are three ways to take a handler:
  - `out : &mut H` with `where(H <: Emit)`: one copy of the function per
    handler type, and calls inline.
  - `out : &mut Impl(Emit)`: the same, without naming `H`.
  - `out : &mut Dyn(Emit)`: one copy of the function, and one indirect call
    per operation.
- The receiver kind is part of the interface. `self : &mut Self` is an
  operation that changes the handler's state, and the handler is lent
  exclusively for the call. `self : &Self` is one that several holders may
  call at once.
- An operation answers by returning. A handler that cannot answer returns a
  `Result` from its operation, and the function passes the failure on with
  `try`: an operation never ends the function that called it.

A record of function values is the lighter form when the handler holds no
state: `Callbacks :: struct(report : (fn(code : i32) -> unit))`, called as
`cb.report(i32(3))`. A function value written with `->` cannot capture the
caller's runtime locals (use a closure, `=>`, and an `Impl(Fn(...))`
parameter for that).

## See also

- [ASYNC_AWAIT.md](./ASYNC_AWAIT.md): `Io`, futures and tasks.
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md): allocator arguments.
- [ERROR_HANDLING.md](./ERROR_HANDLING.md): `Result`, `try` and `AnyError`.
- [TRAITS.md](./TRAITS.md): traits, `Impl` and `Dyn`.
