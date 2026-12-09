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
it is E0935.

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

To recover instead of passing the failure on, `match` at the call. The arms
see the caller's locals:

```yo ignore
entries := match(
  io.await(read_dir(Path.new(dir.clone()), io)),
  .Ok(entries) => entries,
  .Err(_) => ArrayList(DirEntry).new()
);
```

## The `Error` trait and `AnyError`

`Error` is the trait an error type implements (it requires `Display`).
`AnyError` is `Box(Dyn(Error, Clone))`: an owned error of any type that
implements `Error` and `Clone`, for a function whose failures come from more
than one source, the way Rust programs use `Box<dyn Error>` or `anyhow::Error`.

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
// `try` passes a MathError on from a body whose error type is AnyError:
impl(AnyError, From(MathError)(from : (e -> dyn(Box.new(e)))));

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

Every error enum the standard library returns has its `From` impl into
`AnyError`, so `try` passes it on from an `AnyError` body. `root_cause` and
`error_chain` (`std/error`) walk an error's `source()` chain, and `Context`
wraps an error with a message.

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

For more examples, see `tests/error.test.yo` and `tests/try.test.yo`.
