# Error Handling

How a Yo program reports and handles failure. A function that can fail
returns a `Result(T, E)`; a value that may be absent is an `Option(T)`;
`try(expr)` passes a failure on; the `Error` trait and `AnyError` carry an
error whose type the caller does not need to know. A failure the program
cannot continue past is a panic, and
[a panic ends the process](#a-panic-ends-the-process).

## Which kind of failure is it?

| Failure | Examples | What happens |
| --- | --- | --- |
| The machine fails | power loss, a memory fault in hardware | Nothing a program can do |
| The stack is exhausted | recursion without end | The operating system ends the process (SIGSEGV on Linux and macOS, exit status 139), and nothing in the program runs after it. On Linux and macOS a line on stderr names the thread: `stack overflow in the main thread, whose stack has 8 MiB` ([how deep a call can go](./FUNCTIONS.md#how-deep-a-call-can-go)) |
| A contract is violated | a false `requires` or `assert`, integer overflow, an index out of bounds, a lock taken twice by one thread | A panic: the message and its location go to stderr and the process aborts (exit status 134 on Linux and macOS) |
| Memory runs out | the allocator refuses a request | `.Err` with `AllocError.OutOfMemory` from an operation that can say so (`try_push` and the other `try_` methods); a panic from one that cannot (`push`, `Box.new`) |
| The operation fails | a missing file, a closed connection, text that does not parse, a key that is not in the map | A value: `Result(T, E)`, or `Option(T)` when absence is the only failure |
| A task is aborted | `handle.abort()`, a `timeout` that ran out | A value: the task's locals are dropped, and awaiting its handle gives `.None` ([ASYNC_AWAIT.md](./ASYNC_AWAIT.md#cancelling-a-task)) |

The first three end the program. The last two are values the caller handles.
Memory is the one the caller chooses.

One question decides which side a failure of your own function is on: **could
the caller have ruled it out by checking the arguments?**

- **Yes: it is a contract violation.** The caller has a bug. Write the
  condition as a `requires`, which panics when it is false. A message after the
  condition, `requires(i < xs.len(), "no such row")`, is printed with it.
- **No, it depends on the world** (a file, the network, what a user typed): it
  is a `Result`. The caller cannot avoid it, so the type makes the caller
  handle it.

```yo
{ ArrayList } :: import("std/collections/array-list");

EmptyInput :: struct();

// The caller can compare `i` with `xs.len()`: a contract.
nth :: (fn(xs : &ArrayList(i32), i : usize, requires(i < xs.len())) -> i32)(xs(i));

// The list comes from outside, and an empty one is an ordinary case: a value.
largest :: (fn(xs : &ArrayList(i32)) -> Result(i32, EmptyInput))({
  if(xs.is_empty(), return(.Err(EmptyInput())));
  mut(best) := xs(usize(0));
  for(xs, x => {
    if(x.* > best, {
      best = x.*;
    });
  });
  .Ok(best)
});
```

The operations that panic, with their messages, are listed under
[Arithmetic and Failure Semantics](./SYNTAX.md#arithmetic-and-failure-semantics).

## Result

```yo
{ assert } :: import("std/assert");
{ println } :: import("std/fmt");

DivisionError :: enum(DivideByZero, Overflow);

safe_div :: (fn(a : i32, b : i32) -> Result(i32, DivisionError))(
  cond(
    (b == i32(0)) => .Err(.DivideByZero),
    true => .Ok(a / b)
  )
);

main :: (fn() -> unit)({
  match(
    safe_div(i32(10), i32(2)),
    .Ok(value) => assert(value == i32(5), "10 / 2"),
    .Err(.DivideByZero) => println("cannot divide by zero"),
    .Err(.Overflow) => println("overflow")
  );
  // The methods Rust has: unwrap, expect, unwrap_or, map, map_err, and_then, ok, is_err, ...
  assert(safe_div(i32(1), i32(0)).unwrap_or(i32(-1)) == i32(-1), "fallback");
});
export(main);
```

The standard library returns `Result` from everything that can fail, with a
real error enum where one covers the function (`IoError` for files,
processes, sockets and every `Read` and `Write`, `NetError` for address
parsing and name lookup, `CryptoError`, `JsonError`, `EncodingError`,
`UrlError`, …). An asynchronous function
returns a future of a `Result`, `Impl(Future(Result(T, E)))`, and is
awaited with `io.await(f)`.

## Propagating with `try`

`try(expr)` unwraps a `Result` or an `Option`, or ends the body it is written
in with the failure:

- on a `Result(T, E)`, `.Ok(v)` gives `v`, and `.Err(e)` returns `.Err(e)`
  from the enclosing function, closure or `io.async` body;
- on an `Option(T)`, `.Some(v)` gives `v`, and `.None` returns `.None`.

The body must return the same kind: a `Result` operand needs a body whose
result is a `Result`, an `Option` operand one whose result is an `Option`
(E0934). Convert between them with `opt.ok_or(err)` and `res.ok()`. When the
body's error type is not the operand's, the error is converted by value
through the body's error type's `From` impl, as Rust's `?` does; without one
it is E0935 ([One error enum over several](#one-error-enum-over-several)).

```yo
{ assert } :: import("std/assert");

ParseError :: enum(Empty, NotADigit);
ConfigError :: enum(Bad(e : ParseError), Missing);
impl(ConfigError, From(ParseError)(from : (e -> ConfigError.Bad(e : e))));

digit :: (fn(s : &str) -> Result(i32, ParseError))(
  cond(
    (s.len() == usize(0)) => .Err(.Empty),
    (s == "7") => .Ok(i32(7)),
    true => .Err(.NotADigit)
  )
);

// Both `try`s return a `ParseError` as a `ConfigError` (through `From`).
sum :: (fn(a : &str, b : &str) -> Result(i32, ConfigError))({
  x := try(digit(a));
  y := try(digit(b));
  .Ok(x + y)
});

main :: (fn() -> unit)({
  assert(match(sum("7", "7"), .Ok(v) => (v == i32(14)), .Err(_) => false), "both digits");
  assert(match(sum("7", ""), .Err(.Bad(.Empty)) => true, _ => false), "the second failed");
});
export(main);
```

The early exit is an ordinary `return(...)`. The locals that are live at it
are dropped (a value the operand moved is not dropped again), and a
function's run-time `ensures` is checked on the value it returns. Inside a
closure or an `io.async` body, `try` returns from that closure or body, not
from the function around it; in an `io.async` body it works over an awaited
result, `try(io.await(f))`. A `test(...)` body returns no value, so `try`
is not available there: `match` the value, or call `expect`.

In a `gen` body, `try` ends the generator, which returns nothing: the item
type must be a `Result` (E0946 otherwise), and on `.Err(e)` the generator
yields `.Err(From.from(e))` as its last item. In a `coro` body it completes
the coroutine with the failure as its result
([GENERATORS.md](./GENERATORS.md)).

To recover instead of passing the failure on, `match` at the call. The arms
see the caller's locals:

```yo ignore
entries := match(
  io.await(read_dir(&dir, io)),
  .Ok(entries) => entries,
  .Err(_) => ArrayList(DirEntry).new()
);
```

## The `Error` trait and `AnyError`

`Error` is the trait an error type implements (it requires `Display`).
`AnyError` is `Box(Dyn(Error))`: an owned, move-only error of any type that
implements `Error`, for a function whose failures come from more than one
source, the way Rust programs use `Box<dyn Error>` or `anyhow::Error`.

```yo
{ Error, AnyError } :: import("std/error");
{ Display, println } :: import("std/fmt");

// An error enum writes its `Display` impl, one message per variant, and
// `Error()`. A variant's payload binds positionally in its arm:
//   .NotFound(path)  =>  `not found: ${path}`
MathError :: enum(DivisionByZero, NegativeSqrt);
impl(
  MathError,
  Display(
    fmt : (
      (self, f) -> f.write(
        &match(
          self,
          .DivisionByZero => `Division by zero`,
          .NegativeSqrt => `Square root of a negative number`
        )
      )
    )
  ),
  Error()
);
derive(MathError, Clone);
// `try` passes a MathError on from a body whose error type is AnyError with
// nothing written here: every error implementing `Error` and `Clone`
// converts into `AnyError` (std/error's one blanket `From` impl).

checked_div :: (fn(a : i32, b : i32) -> Result(i32, MathError))(
  cond((b == i32(0)) => .Err(.DivisionByZero), true => .Ok(a / b))
);

run :: (fn(a : i32, b : i32) -> Result(i32, AnyError))({
  q := try(checked_div(a, b));
  .Ok(q + i32(1))
});

main :: (fn() -> unit)({
  match(
    run(i32(1), i32(0)),
    .Ok(v) => println(`${v}`),
    .Err(err) => {
      println(`error: ${err.*}`); // error: Division by zero
      // Downcast back to the concrete type, borrowing it:
      match(downcast(&err.*, MathError), .Some(_) => println("a MathError"), .None => ());
    }
  );
});
export(main);
```

Every error implementing `Error` and `Clone` converts into `AnyError` — one
blanket `From` impl in `std/error` boxes it — so `try` passes any such error
on from an `AnyError` body and no per-type impl is written. `source()` lends
an error's cause as an `Option(&Dyn(Error))`; `root_cause(&err.*)` and
`error_chain(&err.*)` (`std/error`) walk that chain without copying, and
`Context` wraps an error with a message.

## One error enum over several

A function that calls functions failing with different error enums returns a
third enum, with one variant per source that holds it, and one `From` per
source. One `impl` statement lists the conversions, so it is also the list of
what the enum absorbs:

```yo
{ assert } :: import("std/assert");
{ Display } :: import("std/fmt");
{ Error } :: import("std/error");

ParseError :: enum(Empty, NotADigit);
impl(ParseError, Display(fmt : ((self, f) -> f.write(&match(self, .Empty => `empty input`, .NotADigit => `not a digit`)))));
impl(ParseError, Error());
NetError :: enum(Down);
impl(NetError, Display(fmt : ((self, f) -> f.write(&match(self, .Down => `network down`)))));
impl(NetError, Error());

// One variant per source error, each holding it.
AppError :: enum(Parse(e : ParseError), Net(e : NetError), Timeout);
impl(
  AppError,
  Display(fmt : ((self, f) -> f.write(&match(self, .Parse(e) => `parse: ${e}`, .Net(e) => `net: ${e}`, .Timeout => `timed out`))))
);
impl(AppError, Error());
// Every conversion `try` may make into `AppError`, in one statement.
impl(AppError, From(ParseError)(from : (e -> .Parse(e))), From(NetError)(from : (e -> .Net(e))));

digit :: (fn(s : &str) -> Result(i32, ParseError))(
  cond(
    (s.len() == usize(0)) => .Err(.Empty),
    (s == "7") => .Ok(i32(7)),
    true => .Err(.NotADigit)
  )
);
fetch :: (fn(n : i32) -> Result(i32, NetError))(
  cond((n > i32(7)) => .Err(.Down), true => .Ok(n * i32(2)))
);

run :: (fn(s : &str, limit : i32) -> Result(i32, AppError))({
  n := try(digit(s));
  m := try(fetch(n + limit));
  .Ok(m)
});

// Handle one member, pass the rest on.
run_or_zero :: (fn(s : &str) -> Result(i32, AppError))(
  match(
    run(s, i32(0)),
    .Err(.Parse(.Empty)) => .Ok(i32(0)),
    other => other
  )
);

main :: (fn() -> unit)({
  assert(match(run("7", i32(0)), .Ok(v) => (v == i32(14)), .Err(_) => false), "both succeed");
  assert(match(run("x", i32(0)), .Err(.Parse(.NotADigit)) => true, _ => false), "a ParseError");
  assert(match(run("7", i32(1)), .Err(.Net(.Down)) => true, _ => false), "a NetError");
  assert(match(run_or_zero(""), .Ok(v) => (v == i32(0)), .Err(_) => false), "handled");
  assert(match(run_or_zero("x"), .Err(e) => (`${e}` == "parse: not a digit"), .Ok(_) => false), "passed on");
});
export(main);
```

- **The conversion is checked.** A `from` that builds the wrong variant is a
  type error at the constructor, and a variant that gains a field breaks the
  line that builds it. A missing conversion is E0935 at the `try`, which
  prints the line to add when one variant holds the operand's error:
  `` impl(AppError, From(ParseError)(from : (e -> .Parse(e)))); ``.
- **A leaf stays a leaf.** `ParseError` takes in no other failure: no `From`
  of an enum or a struct is written for it, and no variant holds a type that
  implements `Error`. When the body's error type is such an enum, E0935 does
  not ask for a variant in it; it prints the enum over both failures and its
  `impl`, ready to paste.
- **There is no `ParseError | NetError`.** `|` between two types is E0642,
  and its help prints the same two lines.
- **Handling stays a `match`.** A caller that handles one member and passes
  the rest on matches that member and returns everything else as it came.
- **A nested result flattens with one `try` per layer.** A timeout over a
  fallible future is `Result(Result(T, E), TimeoutError)`. With `From(E)` and
  `From(TimeoutError)` on the body's error type,
  `try(try(io.await(timeout(f, d, io))))` passes either failure on.
- When the set of sources is open, or a caller only reports the failure,
  return `AnyError` instead and keep the typed enums underneath.

### Widening and narrowing

A caller of a function that already combines failures often adds one of its own, or
handles one and passes the rest on. Both are declared enums again:

```yo
{ println } :: import("std/fmt");

DbError :: enum(ConnectionLost);
RenderError :: enum(BadTemplate);
UserError :: enum(Db(e : DbError), NotFound(id : i32));
impl(UserError, From(DbError)(from : (e -> .Db(e))));

// Widening: the variants of `UserError` and one more. The `From` of `UserError`
// matches variant to variant, so no enum is nested in another.
PageError :: enum(Db(e : DbError), NotFound(id : i32), Render(e : RenderError));
impl(
  PageError,
  From(UserError)(from : (e -> match(e, .Db(d) => .Db(d), .NotFound(id) => .NotFound(id)))),
  From(RenderError)(from : (e -> .Render(e)))
);

find :: (fn(id : i32) -> Result(i32, DbError))(cond((id < i32(0)) => .Err(.ConnectionLost), true => .Ok(id)));
user :: (fn(id : i32) -> Result(i32, UserError))({
  v := try(find(id));
  cond((v == i32(7)) => .Ok(v), true => .Err(.NotFound(id)))
});
render :: (fn(u : i32) -> Result(i32, RenderError))(cond((u > i32(100)) => .Err(.BadTemplate), true => .Ok(u + i32(1))));
page :: (fn(id : i32) -> Result(i32, PageError))({
  u := try(user(id));
  .Ok(try(render(u)))
});

// Narrowing: `NotFound` is handled, and the type says that it is gone.
RestError :: enum(Db(e : DbError), Render(e : RenderError));
page_or_404 :: (fn(id : i32) -> Result(i32, RestError))(
  match(
    page(id),
    .Ok(v) => .Ok(v),
    .Err(.NotFound(_)) => .Ok(i32(404)),
    .Err(.Db(e)) => .Err(.Db(e)),
    .Err(.Render(e)) => .Err(.Render(e))
  )
);

main :: (fn() -> unit)({
  println(`${page_or_404(i32(7)).is_ok()} ${page_or_404(i32(8)).is_ok()} ${page_or_404(i32(-1)).is_err()}`);
});
export(main);
```

- **Widening** can also nest the enum, `User(e : UserError)` with
  `` From(UserError)(from : (e -> .User(e))) ``. That is one line instead of a
  `match`, and a caller then looks one level deeper, `.Err(.User(.NotFound(_)))`.
- **A new failure is caught.** With one more variant in `UserError`, the
  `match` of the `From` is E0607 until it says what the variant becomes.
- **Narrowing** is worth an enum when callers rely on the failure being gone.
  When they do not, return the wide enum and hand the rest on with
  `other => other`.

## One kind of exit

A function leaves only through its own `return`, and `try(...)` is one: its
failure arm returns from the function it is written in. Nothing else hands a
value to the caller, so the function's result type, and its `ensures` when it
has one, cover every value a caller receives
([FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#one-kind-of-exit)).

That is why a failure is a `Result` value and not a jump to some other
frame: the caller sees it in the type, decides what to do with it, and a
contract describes it like any other result. It is also why a handler passed
as a parameter ([CAPABILITIES.md](./CAPABILITIES.md#handlers)) cannot end its
caller: its operation returns, and an operation that can fail returns a
`Result` the caller passes on with `try`. A panic is not an exit to a caller:
it ends the process.

## A panic ends the process

A panic writes its message and location to stderr, flushes stdout and aborts
the process. It does so wherever it happens: in `main`, in the body of a
`Thread`, in a `ThreadPool` task and in an async task.

- **Nothing runs after it.** The other threads and tasks stop where they are.
  No `Drop` runs, so a temporary directory or a lock file stays on disk.
- **Nothing returns it.** `Thread.join`, `ThreadPool.join_all` and a
  `JoinHandle` give what a body returned; a body that panicked returns nothing,
  and the thread that would have waited for it is gone too. No function of the
  standard library turns a panic into a value.
- **Nobody sees half-finished work.** Because the process ends, no thread can
  read data that a panicking thread left half-written behind a lock, and a
  lock has no "poisoned" state to check.

A program that must outlive a failing piece of work runs that work in a child
process, and reads the exit status:

```yo
{ Command } :: import("std/process/command");
{ println } :: import("std/fmt");

main :: (fn(io : Io) -> unit)({
  match(
    io.await(Command.new("./convert-one-file").arg("input.txt").status(io)),
    .Ok(status) => cond(
      status.success() => println("converted"),
      true => println("the converter failed; the next file goes on")
    ),
    .Err(e) => println(`the converter did not start: ${e}`)
  );
});
export(main);
```

For more examples, see `tests/error.test.yo` and `tests/try.test.yo`.
