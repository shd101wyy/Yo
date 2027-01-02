# Capabilities

Capabilities are explicit: a function cannot use its caller's event loop, an
allocator other than the global one or a capability the program defines unless
it is handed one. Event-loop I/O,
placement in an allocator and failure all show in its signature:

| Capability   | How a function gets it                          | Example parameter or result |
| ------------ | ----------------------------------------------- | --------------------------- |
| I/O, async   | an `Io` parameter                               | `io : Io`                   |
| Allocation   | an `Allocator` argument                         | `alloc : Allocator`         |
| Failure      | a `Result` result                               | `-> Result(i32, ParseError)` |
| Anything else | a value of a trait type, passed as a parameter  | `out : &mut H`, `where(H <: Emit)` |

So **the signature is the capability list**, apart from the operations
below that every function may perform. The type checker makes it
hold in both directions: a body cannot reach an `Io` it was not handed, and a
caller cannot leave out a parameter. A function with no `Io` parameter starts
no operation on its caller's event loop, unless it reads an `Io` that a module's
own variable keeps ([below](#outside-the-table)). A function
that does not return a `Result` does not fail with a value its caller has to
handle.

## What every function may do

These operations take no capability, and any function may perform them. Each
is a blocking call on process-wide state, which the event loop has no
operation for, or a read of a fact about the process. Every other operation of
std takes an `Io`, an `Allocator` or a value the caller hands over, such as an
open `File`.

| Operation | std | Why it needs no capability |
| --- | --- | --- |
| Write to standard output and standard error | `println`, `print`, `eprintln`, `eprint` (`std/fmt`) | A blocking write to a descriptor every process has. Reading standard input takes `io` |
| Read and change the environment, the arguments and the standard directories | `std/env`: `env.var`, `env.vars`, `env.set_var`, `env.remove_var`, `args`, `current_dir`, `set_current_dir`, `current_exe`, `home_dir`, `config_dir`, `cache_dir`, `temp_dir` | Process-wide state, read or set by one call that does not wait on a device |
| Read a clock | `Instant.now`, `SystemTime.now`, `DateTime.now_utc` (`std/time`) | One `clock_gettime`. Waiting for a time goes through `io`: `sleep(d, io)` |
| Block the thread | `sleep_blocking` (`std/time`) | It stops the thread, and every task on it. It is for threads that run no event loop |
| Draw a random number from the thread's generator | `rand_u32`, `rand_u64`, `rand_f64`, `rand_bool`, `rand_below`, `rand_range`, `rand_range_inclusive` (`std/rand`) | Thread-local state seeded from the OS. A seeded `Rng` is a value, passed like any other, for a reproducible run |
| Read random bytes from the operating system | `random_bytes`, `random_u32`, `random_u64`, `random_f64`, `random_range`, `uuid_v4` (`std/crypto/random`) | One call for bytes the OS always has. They are for keys and tokens |
| Log, and set the logger's level, output and sink | `std/log`: `trace` to `error` and their `_target` and `_lazy` forms, `set_level`, `get_level`, `set_output`, `set_timestamps`, `set_sink`, `clear_sink`, `init_from_env` | One process-wide logger, which `main` configures once |
| Query and set the terminal | `std/term`: `is_terminal`, `size`, `term_size`, `supports_color`, `enter_raw_mode`, `restore_mode` | A control call on a standard descriptor |
| Install a signal handler | `on_signal`, `off_signal` (`std/signal`) | A process-wide disposition, set by one call. The handler interrupts the program at any point: it may set an atomic flag that the program reads, and nothing else. It may not allocate, take a lock or print. Nothing checks this, and a handler that does more can corrupt memory ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#what-this-doesnt-guarantee)) |
| Read a fact about the process or the machine | `id`, `platform`, `arch` (`std/process`); `available_parallelism`, `thread_id`, `cpu_id` (`std/thread`) | Read-only |
| End the process | `exit` (`std/process`); `panic` and a failed `assert` (`std/assert`) | An end, not a result: nothing after it runs |
| Start a thread | `Thread(T).spawn`, `ThreadPool.new`, `spawn`, `spawn_on` (`std/thread`) | A thread's body is handed an `Io` for the new thread's own event loop, so a function that holds no `Io` can do I/O on another thread. It never reaches its caller's loop. A program that uses threads for CPU work has no `Io` to hand them |
| Allocate on the global allocator | every creation with no `alloc` argument (`Box.new(x)`, `ArrayList(T).new()`); `Allocator.global()` | The default placement. Placing in another allocator takes that allocator |

### Outside the table

- `unsafe` code can call C directly ([FFI.md](./FFI.md)).
- `std/sys` is the thin layer over the system calls under the modules above. Its
  operations that wait take an `Io`; its direct calls (`umask`, `statfs`,
  `mkdtemp`, …) block and take none ([STD_SYS_MODULE.md](./STD_SYS_MODULE.md)).
- A module's own variables are the program's state: any function in scope reads
  them by name. An `Io` or a handler that the program stores in one is within
  reach of all of them, because the program chose so.

## One kind of exit

A function leaves only through its own `return`, and `try(...)` is one. So a
caller always receives what the function returned, and the function's type
and its `ensures` describe every result. A failure is therefore a value, the
`Err` of a `Result` ([ERROR_HANDLING.md](./ERROR_HANDLING.md#one-kind-of-exit)),
and a handler passed as a parameter cannot end the function that called it.

## Reporting capabilities: `yo effects`

`yo effects <file-or-dir>` reads the list off the function type of every
exported top-level `fn`, every method of an exported type and every member of
an exported trait, without reading bodies, so an agent or a sandbox can ask
"may this code do I/O, allocate, run code I hand it, or fail?". For a module
with a trait `Emit`, a struct `Ctx :: struct(io : Io, sink : Box(Dyn(Emit)))`
and a type `Conn` with a method `ping`:

```text
lib.yo
  Emit.emit: (none)
  Conn.ping: io : Io [io]; -> Result(i32, i32) [fallible]
  evens: out : &mut H [handler: Emit]
  each: f : Impl(FnMut(x : i32) -> unit) [handler: FnMut]
  with_ctx: c : &mut Ctx [io, handler: Emit]
  sort: xs : &mut ArrayList(T) [handler: Ord]
  add: (none)
  later: io : Io [io]; -> Impl(Future(Result(i32, String))) [suspends, fallible]
  numbers: -> Impl(Iterator(Item :: Result(i64, String))) [lazy, fallible]
```

A parameter's type is walked whole: through struct fields and enum payloads,
type arguments (`Box`, `Rc`, `Option`, `ArrayList`), references and pointers,
and array, slice and tuple elements. What the walk finds gives the parameter
its kinds:

- `io`: the prelude `Io`, or a `JoinHandle`/`ScopedJoinHandle` (waiting on a
  handle may drive the loop of the `Io` its task was started under).
- `alloc`: the prelude `Allocator`.
- `handler`: a value whose code the caller supplies, with its traits named.
  It is a type variable or an `Impl(...)` bounded by a trait that declares a
  method (static dispatch), or a `Dyn(...)` or a function value (dynamic
  dispatch); an `Fn`, `FnMut` or `FnOnce` bound is one. A marker bound
  (`Send`, `Copy`) or an unbounded type variable is not: the body can only
  move or drop such a value.
- `duck`: a type variable named in a `duck(...)` clause.

A parameter prints as written, its reference included (`c : &mut Ctx`). A
result has kinds of its own:

- `suspends`: stepping it needs an `Io`: `Impl(Future(T))`, `BoxFuture(T)`,
  `Impl(Stream(...))`.
- `lazy`: a plain call steps it: `Impl(Iterator(...))`,
  `Impl(Coroutine(...))`, a returned `Impl(Fn(...))`, and their
  `Box(Dyn(...))` forms.
- `fallible`: it is a `Result`, or a future's output, an iterator's or
  stream's `Item` or a coroutine's `Return` is one.

So `(none)` means that no parameter holds an `Io`, an `Allocator` or code the
caller supplies, and that the result is an eager value that is not a
`Result`. A generic function is reported once, as written, and its report
holds for every instantiation.

`--json` prints one object per module:
`{"file", "functions": [{"name", "owner", "generics", "effects"}]}`.
`owner` is the type or trait of a method (`null` for a top-level `fn`), and
`generics` lists each type variable as `{"name", "bounds", "duck"}`. An
effect has `param`, `type`, `via` (`"param"`, `"implicit"` or `"result"`) and
`kinds`:

- a parameter's effect adds `path`, the field path to what was found
  (`"c.sink"`); a handler adds `traits` and `dispatch` (`"static"` or
  `"dyn"`);
- the result's effect (`"param": "result"`) adds `protocol` (`"future"`,
  `"stream"`, `"iterator"`, `"coroutine"`, `"fn"` or `null`), `erased` (a
  boxed form) and `fallible_in` (`"value"`, `"output"`, `"item"`,
  `"return"` or `null`).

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

## Handlers that suspend

An operation that answers by returning cannot wait: a function has no way to
stop and be continued later by someone else. A computation that has to ask a
question and continue with the answer, possibly after the holder has done
something else, is written as a **coroutine**
([GENERATORS.md](./GENERATORS.md#coroutines-take-a-value-at-each-resume)). Its
body `yield`s the request and receives the answer as the value of the `yield`;
the code that holds the coroutine is the handler, and it answers by calling
`resume`.

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// The interface the driver answers with: an ordinary trait.
Lookup :: trait(
  lookup : (fn(self : &mut Self, name : &String) -> i64)
);

Table :: struct(base : i64, asked : usize);
impl(
  Table,
  Lookup(
    lookup : (fn(self : &mut Self, name : &String) -> i64)({
      self.asked = (self.asked + usize(1));
      self.base + i64(name.len())
    })
  )
);

// The computation cannot call the handler: it suspends and says what it needs.
total :: (fn() -> Impl(Coroutine(i64)(Yield :: String, Return :: i64)))(
  coro((_first : i64) => {
    a := yield(String.from("alpha"));
    b := yield(String.from("be"));
    a + b
  })
);

// The driver holds the coroutine and the handler, and resumes with each answer.
run :: (
  fn(generic(C : Type, H : Type), c : &mut C, env : &mut H, where(C <: Coroutine(i64)(Yield :: String, Return :: i64)), where(H <: Lookup)) -> i64
)({
  mut(answer) := i64(0);
  while(true, {
    match(
      c.resume(answer),
      .Yielded(name) => {
        answer = env.lookup(&name);
      },
      .Complete(r) => {
        return(r);
      }
    );
  });
  i64(0)
});

main :: (fn() -> unit)({
  mut(c) := total();
  mut(env) := Table(base : i64(100), asked : usize(0));
  r := run(&mut c, &mut env);
  assert(r == i64(207), "105 + 102");
  assert(env.asked == usize(2), "two requests");
});
export(main);
```

- The continuation is the coroutine value. It is move-only, so it resumes
  once per answer and cannot be copied; the holder may move it between
  resumes and stop resuming at any point: dropping a suspended coroutine drops
  the locals it owns at that state.
- Only the `coro` body suspends. A function the body calls cannot `yield` for
  it (E0941): the helper computes what the body hands out, `yield(helper(...))`,
  and the body's own text holds each `yield`.
- The first `resume` supplies the body's parameter, so nothing is asked before
  the first `yield`. The value of each later `yield` is the answer to the
  request it handed out.
- The body does not `io.await` (E0945). A driver that has to wait for the
  answer awaits it between two resumes, in its own `io.async` body, which may
  hold the coroutine across the `await`. A driver that resumes later parks the
  coroutine as `Option(type_of(c))`, since its `Impl` type has no name.
- The protocol can be stated with `accepts`, `yields` and `completes` on the
  function that returns the coroutine; they run as asserts at each step
  ([GENERATORS.md](./GENERATORS.md#contracts-per-step-accepts-yields-completes)).
- A coroutine is not a handler a callee can find: a resume returns to the
  statement after the call, and the failure of a step is the coroutine's
  `Return`, a `Result`, so the one-kind-of-exit rule holds on both sides.

## A handler's contract

A call through a handler is a trait call: the caller relies on the contract
the trait declares, never on an implementation. The handler's trait states
what an operation needs (`requires`) and promises (`ensures`); a function that
takes the handler as `Impl(Tr)`, as a bounded type variable or as `&Dyn(Tr)`
relies on it for every handler. Each `impl` answers for the same contract, and
an `impl` member that declares no clause inherits the trait's and asserts it at
run time. A trait
whose contract speaks about the state behind `self` names that state through
an observer, a `self : &Self` member the contract reads. The rules and
examples are in
[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#trait-contracts-variance--inheritance),
[the observers](./FORMAL_VERIFICATION.md#observers-a-contract-about-a-handlers-state)
and
[the generic call rule](./FORMAL_VERIFICATION.md#generic-functions).

## See also

- [ASYNC_AWAIT.md](./ASYNC_AWAIT.md): `Io`, futures and tasks.
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md): allocator arguments.
- [ERROR_HANDLING.md](./ERROR_HANDLING.md): `Result`, `try` and `AnyError`.
- [TRAITS.md](./TRAITS.md): traits, `Impl` and `Dyn`.
- [GENERATORS.md](./GENERATORS.md): `gen`, `coro` and `resume`.
- [CLOSURES.md](./CLOSURES.md): a closure as a one-operation handler.
- [FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md): contracts, observers and the call rule.
