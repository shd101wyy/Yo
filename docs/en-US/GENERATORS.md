# Generators and coroutines

A function that suspends in the middle of its body and continues later is a
**suspendable body**. Yo has two heads for it, and both build one frame, a
value the compiler lays out where the body is written:

| Head | Takes at each step | Hands out | Ends with | The value implements |
| --- | --- | --- | --- | --- |
| `gen(() => body)` | nothing | `yield(v)` | nothing | `Iterator(Item := Y)` |
| `coro((first : R) => body)` | a value of type `R` | `yield(v)` | a value of type `T` | `Coroutine(R)(Yield := Y, Return := T)` |

A generator is a sequence a consumer **pulls** with `next` or `for`. A
coroutine is a conversation: the body asks with `yield(request)` and
continues with the answer its holder passes to `resume`. Neither adds a
colour to functions: only the body that is written as one suspends, a
function it calls runs to its end inside one step, and a step returns to the
statement after the call that made it.

## Generators: pull a sequence

`gen` takes a closure literal with no parameter; a capture list names what
the body takes from outside. Creating a generator runs none of its body and
allocates nothing. `yield(v)` hands `v` to the consumer and suspends; the
next `next()` continues after it. `return()` or the end of the body finishes
it, and a finished generator answers `.None` every time.

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

// A generator function: an ordinary function whose result is the generator.
evens :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      yield(i);
      i = (i + i32(2));
    });
  })
);

// A local the body walks is consumed, so no borrow of a place that moves
// with the generator is held across a `yield`. `split`'s pieces are views of
// `text`, so the generator owns its words: it yields each `to_owned()`.
words :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    // The split iterator borrows the capture `text`, and a suspended
    // generator is a value that can move (E0942): own the words first.
    parts := text.split(" ").map(w => w.to_owned()).collect(ArrayList(String));
    for(parts, p => {
      yield(p);
    });
  })
);

// A captured reference points outside the generator: it may be walked
// across a `yield`.
flatten :: (fn(rows : &ArrayList(ArrayList(i32))) -> Impl(Iterator(Item := i32)))(
  gen({ rows }() => {
    for(rows, row => {
      for(row, x => {
        yield(x.*);
      });
    });
  })
);

main :: (fn() -> unit)({
  mut(sum) := i32(0);
  for(evens(i32(10)), v => {
    sum = (sum + v);
  });
  assert(sum == i32(20), "0 + 2 + 4 + 6 + 8");
  // A generator is an Iterator: `next`, the adapters and a move all work.
  mut(g) := evens(i32(6));
  assert(g.next() == Option(i32).Some(i32(0)), "first");
  mut(h) := g;
  assert(h.next() == Option(i32).Some(i32(2)), "second");
  mut(n) := usize(0);
  for(words(String.from("a bc d")), w => {
    n = (n + w.len());
  });
  assert(n == usize(4), "1 + 2 + 1");
  mut(r1) := ArrayList(i32).new();
  r1.push(i32(1));
  r1.push(i32(2));
  mut(rows) := ArrayList(ArrayList(i32)).new();
  rows.push(r1);
  mut(total) := i32(0);
  for(flatten(&rows).map(x => (x * i32(10))).take(usize(2)), v => {
    total = (total + v);
  });
  assert(total == i32(30), "10 + 20");
});
export(main);
```

- The value is an anonymous, move-only type that implements
  `Iterator(Item := Y)`. A function returns it as `Impl(Iterator(Item := Y))`.
  `for`, every adapter, `next` and a `where(I <: Iterator(Item := Y))` bound
  take it as they take a hand-written iterator. It may move before the first
  `next`, between two calls and after it ends. It is not `Clone`.
- `Y` comes from the slot the `gen` is written in (the function's result), or
  from the first `yield`. A `yield`'s operand may not borrow a place inside the
  body: `yield(&local)` is E0923.
- The body has no parameter and no result: `gen((x : i32) => ...)` and
  `return(v)` are E0943. Pass a value in through the capture list. A sequence
  with a value to give back, or one that is told something at each step, is a
  coroutine.
- A generator that must be stored where only one type fits (two generators at
  one slot, a struct field) is the erased `Box(Dyn(Iterator(Item := Y)))`.
- **What a frame holds.** A local bound before a loop that yields is a field
  of the generator; a value read inside the loop and last used before the
  `yield` is not. A suspended generator moves by `memcpy`, so a borrow of its
  own locals or of a by-value capture may not be live across a `yield`
  (E0942): consume the collection (`for(xs, ...)`), walk positions
  (`for(xs.indices(), i => ...)`), or capture a reference from outside.
  Dropping a suspended generator drops exactly the locals and captures it
  still owns.
- A recursive generator walks its recursive call through a box,
  `for(Box.new(walk(...)), v => yield(v))`; without it the frame would contain
  itself (E0944, and `yo fix` writes the box). A generator that borrows (one
  that captures `t : &Tree`, say) is boxed the same way: a box carries exactly
  its payload's origins, so the box holds the generator's borrow of `t`
  (`walk` below). An explicit stack in one generator (`in_order` below) is the
  fast form: a boxed level is an allocation, and each item passes through
  every level.
- A generator over a borrowed source can yield references into it:
  `for(rows, row => for(row, s => yield(s)))` with
  `-> Impl(Iterator(Item := &String))` copies no string (`strings` below).
- `try(e)` in a `gen` body is for an item that is a `Result`: on `.Err(x)` the
  generator yields `.Err(From.from(x))` as its next item and ends. When the
  item is not a `Result`, `try` is E0946.
- `io.await` in a body is E0945. A body that awaits is an `io.async` body or
  a `Stream` ([ASYNC_AWAIT.md](./ASYNC_AWAIT.md)).

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// A recursive generator walks its recursive call through a box, so each
// level's frame is its own allocation.
countdown :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    if(n > i32(0), {
      yield(n);
      for(Box.new(countdown(n - i32(1))), v => {
        yield(v);
      });
    });
  })
);

ParseError :: enum(Bad);
parse :: (fn(s : &String) -> Result(i32, ParseError))(
  cond((s.len() == usize(0)) => .Err(.Bad), true => .Ok(i32(1)))
);

// `try` yields the failure as the last item and ends the generator.
numbers :: (fn(a : String, b : String) -> Impl(Iterator(Item := Result(i32, ParseError))))(
  gen({ a, b }() => {
    yield(.Ok(try(parse(&a))));
    yield(.Ok(try(parse(&b))));
  })
);

main :: (fn() -> unit)({
  mut(sum) := i32(0);
  for(countdown(i32(3)), v => {
    sum = (sum + v);
  });
  assert(sum == i32(6), "3 + 2 + 1");
  mut(items) := i32(0);
  for(numbers(String.from("1"), String.from("")), _r => {
    items = (items + i32(1));
  });
  assert(items == i32(2), "one value, then the failure");
});
export(main);
```

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

Node :: struct(value : i32, left : i32, right : i32);
Tree :: struct(nodes : ArrayList(Node));

// A generator that borrows is boxed as one that owns: the box carries the
// borrow of `t`. Each level is an allocation, and each item passes through
// every level.
walk :: (fn(t : &Tree, at : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, at }() => {
    if(at >= i32(0), {
      for(Box.new(walk(t, t.nodes(usize(at)).left)), v => {
        yield(v);
      });
      yield(t.nodes(usize(at)).value);
      for(Box.new(walk(t, t.nodes(usize(at)).right)), v => {
        yield(v);
      });
    });
  })
);

// The same walk with no box: the path to the next item is on an explicit
// stack, one frame for the whole walk.
in_order :: (fn(t : &Tree, root : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, root }() => {
    mut(stack) := ArrayList(i32).new();
    mut(at) := root;
    while(true, {
      while(at >= i32(0), {
        stack.push(at);
        at = t.nodes(usize(at)).left;
      });
      match(
        stack.pop(),
        .None => {
          break;
        },
        .Some(i) => {
          yield(t.nodes(usize(i)).value);
          at = t.nodes(usize(i)).right;
        }
      );
    });
  })
);

// Over a borrowed source, an item may be a reference into it.
strings :: (fn(rows : &ArrayList(ArrayList(String))) -> Impl(Iterator(Item := &String)))(
  gen({ rows }() => {
    for(rows, row => {
      for(row, s => {
        yield(s);
      });
    });
  })
);

main :: (fn() -> unit)({
  mut(nodes) := ArrayList(Node).new();
  nodes.push(Node(value : i32(2), left : i32(1), right : i32(2)));
  nodes.push(Node(value : i32(1), left : i32(-1), right : i32(-1)));
  nodes.push(Node(value : i32(3), left : i32(-1), right : i32(-1)));
  t := Tree(nodes : nodes);
  mut(order) := i32(0);
  for(in_order(&t, i32(0)), v => {
    order = ((order * i32(10)) + v);
  });
  assert(order == i32(123), "1, 2, 3");
  mut(walked) := i32(0);
  for(walk(&t, i32(0)), v => {
    walked = ((walked * i32(10)) + v);
  });
  assert(walked == i32(123), "1, 2, 3 through the boxes");
  mut(row) := ArrayList(String).new();
  row.push(String.from("ab"));
  row.push(String.from("c"));
  mut(rows) := ArrayList(ArrayList(String)).new();
  rows.push(row);
  mut(n) := usize(0);
  for(strings(&rows), s => {
    n = (n + s.len());
  });
  assert(n == usize(3), "no string is copied");
});
export(main);
```

## Coroutines: take a value at each resume

`coro` takes a closure literal with one parameter, or none, and its value
implements `Coroutine(R)`. The prelude declares both names:

```yo
CoroutineState :: (fn(comptime(Y) : Type, comptime(T) : Type) -> comptime(Type))(
  enum(
    Yielded(value : Y),
    Complete(value : T)
  )
);

Coroutine :: (fn(comptime(R) : Type) -> comptime(Trait))(
  trait(
    Yield : Type,
    Return : Type,
    resume : (fn(self : &mut Self, arg : R) -> CoroutineState(Self.Yield, Self.Return))
  )
);
```

The bound is spelled apply, then bind: `Coroutine(i64)(Yield := Y, Return := T)`,
in an `Impl(...)` result, a parameter or a `where` bound. The one-application
form `Coroutine(i64, Yield := Y, Return := T)` is E0603.

- The body's parameter is the type `R` and receives the **first** resume's
  argument; the value of each `yield(v)` is the **next** resume's argument.
  There is no priming call. A body with no parameter has `R = unit`, and a
  resume is `c.resume(())`. Two or more parameters are E0943: one resume
  passes one value, so pass a tuple or a struct.
- The annotation may be left out only when the slot spells `Coroutine(R)`
  (the function's result); otherwise `R` is unknown (E0943).
- `yield(v)` hands out a `Y` and evaluates to an `R`. The body's value, and
  every `return(v)`, is a `T`. `Y` and `T` come from the slot, else from the
  first `yield` and the body's value. A body with no `yield` and no slot is
  E0613: it is a closure.
- Each `coro` expression has its own anonymous, move-only type. It has no
  `Clone`, is not an iterator (`for` over it is E0610, and a hand-written
  `Iterator` impl for it is E0612), and is `Send` when its captures and the
  locals it keeps across a `yield` are. A function returns it as
  `Impl(Coroutine(R)(Yield := Y, Return := T))`.

```yo
{ assert } :: import("std/assert");

// The first resume's argument is the body's parameter. `yield(v)` hands `v`
// to the resumer and evaluates to the next resume's argument.
running_mean :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    mut(sum) := i64(0);
    mut(n) := i64(0);
    mut(x) := first;
    while(x >= i64(0), {
      sum = (sum + x);
      n = (n + i64(1));
      x = yield(sum / n);
    });
    n
  })
);

main :: (fn() -> unit)({
  mut(c) := running_mean();
  match(c.resume(i64(10)), .Yielded(m) => assert(m == i64(10), "mean of 10"), .Complete(_) => assert(false, "not done"));
  match(c.resume(i64(20)), .Yielded(m) => assert(m == i64(15), "mean of 10 and 20"), .Complete(_) => assert(false, "not done"));
  // A negative value ends the loop: the body's value is the result.
  match(c.resume(i64(-1)), .Yielded(_) => assert(false, "done"), .Complete(n) => assert(n == i64(2), "two values"));
});
export(main);
```

## Resuming: the holder's side

`resume` is an ordinary method call, so the holder reads the answer with a
`match` and no new statement form exists.

- A step returns normally to the statement after the call: `.Yielded(v)` at a
  `yield`, `.Complete(r)` when the body ends, whether by `return(v)`, by its
  last value or by a failed `try`. A panic ends the process, as anywhere.
- `resume` borrows the coroutine `&mut` for the call, and the coroutine is a
  value: it may move between two resumes (into another binding, into a `Box`)
  and be dropped suspended, which drops the locals and captures
  it owns at that state.
- **A completed coroutine traps.** A `resume` after `.Complete` panics with
  exit code 134, as an index out of bounds does: no `T` is left to return.
  `Coroutine` has no `is_complete`; the last answer is the signal, so a
  holder that may be asked again records `.Complete` itself.
- A coroutine's `Impl` type has no name. A driver that parks one to resume
  it later spells the type with `type_of`: `mut(parked) := Option(type_of(c)).None;`,
  then `parked = .Some(c);`. A driver in an `io.async` body may hold a coroutine
  across an `await`; the `coro` body itself may not await.
- A function generic over a coroutine takes it through a bound,
  `where(C <: Coroutine(i64)(Yield := String, Return := i64))`, as the driver
  in [CAPABILITIES.md](./CAPABILITIES.md#handlers-that-suspend) does.
- A resume argument is moved into the call and owned by the body; a yielded or
  returned value is moved out. A `yield(v);` written as a statement drops the
  argument it receives where the body resumes.

## The resume argument can borrow

`R` may be a reference: `Coroutine(&World)`, `Coroutine(&mut ArrayList(u8))`.
Each `resume` lends its argument **for that one call**, and the caller may
write the place again before the next. So a value that carries the argument's
borrow may not be live across a `yield`: the parameter, the value of each
`yield`, a reborrow, a struct that holds one, a temporary. The body reads what
it needs before the `yield` and takes the next argument from the `yield`
itself. `R` spells no origin: the elided one is fresh at each resume, so a value the
body keeps across a `yield` is owned.

```yo
World :: struct(tick : u64, load : i64);
shed :: (fn(w : &mut World) -> unit)({
  w.load = i64(0);
});

// `world` is rebound by each `yield`: the argument of the resume in
// progress is the one read.
controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    mut(world) := first;
    while(true, {
      world = yield(world.load > limit);
    });
  })
);

main :: (fn() -> unit)({
  mut(world) := World(tick : u64(0), load : i64(150));
  mut(ctl) := controller(i64(100));
  // The consumer lends the world for one resume and may write it before the next.
  while(world.tick < u64(3), {
    match(
      ctl.resume(&world),
      .Yielded(over) => cond(over => shed(&mut world), true => ()),
      .Complete(_) => ()
    );
    world.tick = (world.tick + u64(1));
  });
});
export(main);
```

What the rule rejects, and the repair:

```yo expect=E0942
World :: struct(tick : u64, load : i64);

controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    while(true, {
      yield(first.load > limit);
    });
  })
);
```

`first` is read again after the `yield`, and by then the lend has ended. The
repair is the `controller` above. A borrowed argument may not leave the body
either: `yield(first)` and `return(first)` are E0923.

## Ending a coroutine: `return`, `try` and the result

The result is how a coroutine succeeds or fails: `Return := Result(U, E)`.
`return(v)` ends it early. `try(e)` is legal when `T` is a `Result` (or an
`Option`) the failure converts into, and the resume then answers
`.Complete(.Err(...))`: the exit is a `return`, so the result type describes
every value a holder receives. On every exit the body drops the locals it
still owns before it finishes.

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

HandshakeError :: enum(BadGreeting, Refused);
derive(HandshakeError, Eq(HandshakeError));
Session :: struct(user : String);

expect :: (fn(line : &String, code : &str) -> Result(unit, HandshakeError))(
  cond(line.starts_with(code) => .Ok(()), true => .Err(.Refused))
);

// `return(v)` ends the coroutine early; `try` completes it with the failure.
handshake :: (fn(user : String) -> Impl(Coroutine(String)(Yield := String, Return := Result(Session, HandshakeError))))(
  coro({ user }(greeting : String) => {
    cond(greeting.starts_with("220") => (), true => return(.Err(.BadGreeting)));
    hello := yield(`HELO ${user}`);
    try(expect(&hello, "250"));
    .Ok(Session(user : user))
  })
);

main :: (fn() -> unit)({
  mut(c) := handshake(String.from("ann"));
  match(c.resume(String.from("220 hi")), .Yielded(line) => assert(line == String.from("HELO ann"), "HELO"), .Complete(_) => assert(false, "not done"));
  match(c.resume(String.from("554 no")), .Yielded(_) => assert(false, "refused"), .Complete(r) => assert(r.is_err(), "the failure is the result"));
});
export(main);
```

## Contracts per step: `accepts`, `yields`, `completes`

A function that returns a coroutine states what each step does in the
`ensures` of its labelled result. Three clauses, each a whole argument of
`ensures(...)`:

| Clause | States | Checked |
| --- | --- | --- |
| `accepts(c, a => P)` | each resume's argument `a` satisfies `P` | where each resume enters |
| `yields(c, (a, v) => P)` | each value `v` a resume yields satisfies `P`, `a` being that resume's argument | before each `yield` |
| `completes(c, (a, r) => P)` | the result `r` the body ends with satisfies `P` | before each `return`, at the body's end and at a failed `try` |

On a generator the same word has one binder, `yields(g, v => P)`
([FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#a-generators-items-yields)).

```yo
{ assert } :: import("std/assert");

exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000)))), yields(c, (a, v) => (v == (a * i64(2)))), completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);

main :: (fn() -> unit)({
  mut(c) := exchange();
  match(c.resume(i64(5)), .Yielded(v) => assert(v == i64(10), "5 doubled"), .Complete(r) => assert(r >= i64(5), "completed at once"));
  match(c.resume(i64(7)), .Yielded(v) => assert(v == i64(14), "7 doubled"), .Complete(r) => assert(r >= i64(7), "at least the argument"));
});
export(main);
```

- **They run.** Each clause is an assert at its sites, as an `ensures` is,
  and a violated one stops the program. Under `yo compile --proved-checks
  erase` a proved `yields` or `completes` assert leaves the body; an `accepts`
  check stays, as a `requires` entry guard does.
- **The verifier proves them** (CV-1b): the body owes `yields` at each `yield`
  and `completes` at each exit, the coroutine's parameter is assumed to meet
  `accepts`, and each `c.resume(a)` owes `accepts` of `a` and assumes the
  clause its arm sees. A function that states one proves `ok` when it does; a
  `yields` or `completes` clause that cannot run is accepted only in a module
  the command proves, where it is proved at every site or the command fails
  (D17); anywhere else it is E0948. A `coro` body with no clause, and a `resume` on a coroutine
  the function did not create, stay outside the subset.
- **Reading the arguments.** A clause reads the argument of the resume it is
  about. A `&mut` argument, and an owned one the body takes, is read through
  `old(...)`, taken where the resume enters: `old(buf.len())`. A clause reads a
  parameter of the function that the body captures as itself (`{ limit }`)
  directly, and any other parameter only through `old(...)`.
- **Form.** A clause that is part of a larger predicate, names something other
  than the labelled result, sits on a function whose body does not end in the
  `coro` expression (`return(coro(...))` does not), reads what it may not, or cannot run as a check is
  E0948. A `yields` or `completes` clause that cannot run is the exception in
  a module a command proves: no site checks it, and that command fails unless
  the verifier proves it at every site (DEFAULT_ON_VERIFICATION D17). In a
  module no command proves (a test file under `yo test`, a dependency) it is
  E0948, as an `accepts` clause that cannot run is anywhere.
  A clause on a hand-written coroutine (a struct with an `impl` of
  `Coroutine`) is E0948 too: it states its contract on `resume`.

## Choosing a head

| You want | Write |
| --- | --- |
| A lazy sequence of items | `gen`; the result is an `Iterator` |
| A computation that asks and is answered, one frame, one holder | `coro`, and the holder calls `resume` |
| A computation that awaits I/O between steps | an `io.async` body, or a `Stream` |
| A capability the function calls and gets an answer from | a handler: a trait value passed as a parameter ([CAPABILITIES.md](./CAPABILITIES.md#handlers)) |
| An operation whose answer arrives later | a coroutine that yields the request; the holder answers ([CAPABILITIES.md](./CAPABILITIES.md#handlers-that-suspend)) |

Only the body of a coroutine suspends, only the holder of the value resumes it,
and a resume returns to the statement after the call. No function suspends
because of a parameter's type. std has no adapter from a coroutine to an `Iterator`: an iterator written from
a body is a `gen`.

## Diagnostics

| Code | Says |
| --- | --- |
| E0941 | `yield` outside a `gen` or `coro` body, or inside a closure or `fn` literal nested in one |
| E0942 | a value is live across a `yield` that cannot be: a borrow of the body's own local or a by-value capture, a method receiver borrowed before a `yield` in its arguments, or a value that carries the resume argument's lend |
| E0943 | the body's form: not a closure literal, a `gen` with a parameter or a `return(v)`, a `coro` with two or more parameters, a resume type that is not known or spells an origin |
| E0944 | the frame contains itself; box the recursive use (`yo fix` writes the box) |
| E0945 | `io.await` in the body |
| E0946 | `try` in a `gen` body whose item is not a `Result` |
| E0948 | a malformed per-step clause |
| E0923 | a yielded, returned or stored value holds the resume argument's lend |
| E0613 | a `coro` with no `yield` and no slot to give its types |

`yo explain E0942` shows the page for a code.
