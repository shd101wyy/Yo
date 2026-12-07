# Capabilities

A Yo function can use only what it is handed. I/O, allocation and failure all
show in its signature:

| Capability   | How a function gets it                          | Example parameter or result |
| ------------ | ----------------------------------------------- | --------------------------- |
| I/O, async   | an `Io` parameter                               | `io : Io`                   |
| Allocation   | an `Allocator` argument                         | `alloc : Allocator`         |
| Failure      | a `Result` result                               | `-> Result(i32, String)`    |
| Anything else | a value of a trait type, passed as a parameter  | `out : &mut H`, `where(H <: Emit)` |

So **the signature is the capability list**. The type checker makes it hold
in both directions: a body cannot reach an `Io` it was not handed, and a
caller cannot leave out a parameter. A function with no `Io` parameter does
no I/O. A function that does not return a `Result` does not fail with a value
its caller has to handle.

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
