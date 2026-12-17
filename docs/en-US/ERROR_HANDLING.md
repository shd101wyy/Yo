# Error Handling

How a Yo program reports and handles failure. A function that can fail
returns a `Result(T, E)`; a value that may be absent is an `Option(T)`;
`try(expr)` passes a failure on; the `Error` trait and `AnyError` carry an
error whose type the caller does not need to know. A failure the program
cannot continue past is a panic (the runtime aborts on overflow,
out-of-bounds and the like: [SYNTAX.md](./SYNTAX.md#arithmetic-and-failure-semantics)).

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
processes, sockets and every `Reader` and `Writer`, `NetError` for address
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
- **Handling stays a `match`.** A caller that handles one member and passes
  the rest on matches that member and returns everything else as it came.
- **A nested result flattens with one `try` per layer.** A timeout over a
  fallible future is `Result(Result(T, E), TimeoutError)`. With `From(E)` and
  `From(TimeoutError)` on the body's error type,
  `try(try(io.await(timeout(f, d, io))))` passes either failure on.
- When the set of sources is open, or a caller only reports the failure,
  return `AnyError` instead and keep the typed enums underneath.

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
it ends the process, in whichever thread or task it happens. `Thread.join` and a
`JoinHandle` never return a panic; a program that must outlive a failing piece of
work runs it in a child process (`std/process`).

For more examples, see `tests/error.test.yo` and `tests/try.test.yo`.
