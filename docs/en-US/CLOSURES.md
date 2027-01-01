# Closures

Closures: their syntax, what they capture and how, capture lists, `FnOnce`
and `FnMut`, and the static (`Impl(Fn(...))`) and dynamic (`Dyn(Fn(...))`) forms.
Named functions are in [FUNCTIONS.md](./FUNCTIONS.md).

## Overview

A closure, `x => e` or `(x, y) => { … }`, is an anonymous function that may use the variables around it. It compiles to a **capture struct** holding them. How that struct is stored and called depends on the type it is given:

- **`Impl(Fn(...))` — static dispatch, not reference counted.** The compiler monomorphizes the closure into its own function, passes the capture struct **by value**, and emits a direct call. No heap allocation, no vtable, no reference count. Each closure has its own distinct type (see [Closure Type Restrictions](#closure-type-restrictions)), so this form cannot hold two different closures in one variable. A closure is one function, so `Fn(...)` declares no type parameter: `f : Impl(Fn(generic(T : Type), x : T) -> T)` is error E0649, and the function that takes `f` declares `T`.
- **`Box(Dyn(Fn(...)))` and `&Dyn(Fn(...))` — dynamic dispatch.** The value is a fat pointer of `{data, vtable}` ([TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)): `dyn(Box.new(f))` moves the capture struct into a heap box the `Box` owns, and `dyn(&f)` borrows a closure where it is, with no allocation; a borrowed one is called as `d.*(x)`. Use this when closures of different types must share one type — storing them in a collection, returning them from different branches, or accepting any callable. The erasure is always written, at a binding, a field, an argument and a result alike; a plain `dyn(f)` of a closure, a named `fn` or an `Impl(Fn(...))` value is E0620. A callable passed bare into a `Dyn(Fn(...))` slot (`(d : Dyn(Fn() -> i32)) = f`, `run(f)`, `S(cb : f)`, a body ending in `f`) is error E0618, whose note names `dyn(Box.new(f))`; `yo fix <path>` wraps a named callable. An `Impl(Fn(...))` slot is not an erasure and takes the closure bare.

In both cases the *captured values* follow the usual rules: a captured `Rc` handle is owned by the capture and released when the capture is dropped.

## Basic Closure Syntax

A closure literal needs a place that names its type: a parameter, a field, a result, or a binding
with the type written out. `f := (x => (x + 1))` alone is an error. There are two ways to bind one to a name:

1. **Write the type on the binding:**

```yo
test_closure :: (fn() -> unit)({
  x := i32(1);

  // The closure's type, written with Impl
  (closure : Impl(Fn(y : i32) -> i32)) = (y => (x + y));

  assert(closure(i32(1)) == i32(2));
  assert(closure(i32(2)) == i32(3));
});
```

2. **Apply the closure type to a body:**

```yo
test_closure :: (fn() -> unit)({
  x := i32(1);

  ClosureType :: Impl(Fn(y : i32) -> i32);
  closure := ClosureType(x + y);

  assert(closure(i32(2)) == i32(3));
});
```

Both closures hold their own copy of `x`. A closure that writes a variable of
its environment borrows it in a [capture list](#capture-lists).

The type may also stand in place, `f := Impl(Fn(y : i32) -> i32)(body)`:
it is the capturing twin of a `(fn(...) -> R)(body)` definition, which captures
nothing (E0408, [Local definitions](FUNCTIONS.md#local-definitions)). It captures by the rules of a `=>` closure
without a capture list.

## Closure Capture Semantics

Closures capture variables from their environment:

- **Value types** (primitives, structs) are captured by value: a `Copy` value is copied, any other is moved in
- **A `&T` reference** (a `&T` parameter, `self : &Self`, `y := &x`, a `match` or `for` binding) is captured by copying the reference, so the closure refers to what it refers to: `() => p.len()` is `{ p }() => p.len()`. To keep a value of its own, the closure captures one: `{ n : p.* }`, or `{ s : p.clone() }`. A `&mut T` reference is captured only in a [capture list](#capture-lists)
- **A shared cell** (`Rc`, `Arc`) is captured as a handle the closure owns; a second handle is spelled in the capture list, `{ data : Rc.clone(&data) }`
- A closure that changes its own by-value state is typed `FnMut` ([below](#call-repeatedly-closures-fnmut)); typed `Fn`, the write is an error

```yo
test_capture :: (fn() -> unit)({
  // Value type - the closure's own copy
  mut(counter) := i32(0);

  // Shared cell - the closure owns a second handle
  data := Rc.new(RefCell(i32).new(i32(42))); // `std/sync/refcell`

  (mut(closure) : Impl(FnMut(increment : i32) -> i32)) = ({ counter, data : Rc.clone(&data) }(increment) => {
    counter = (counter + increment); // Modifies the closure's own copy
    data.*.replace_with(v => (v.* + increment)); // Modifies the shared cell
    return(counter);
  });

  closure(5);
  // counter is still 0 (the closure has its own copy)
  // data.*.with(v => v.*) is now 47 (the shared cell)
});
```

## Capture lists

A closure may list its captures in a field list before its parameters:

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  k := i32(3);
  w := i32(10);
  mut(z) := i32(0);
  (mut(h) : Impl(FnMut(m : i32) -> i32)) = ({ k, &w, &mut z }(m : i32) => {
    z.* = (z.* + m); // writes the caller's `z` through the borrow
    k + w.* + z.*
  });
  println(`${h(i32(1))}`); // 14

  s := `hello`;
  (g : Impl(Fn() -> usize)) = ({ n : s.len(), name : &s }() => (n + name.len()));
  println(`${g()}`); // 10

  mut(count) := i32(0);
  (i32(1) .. i32(4)).for_each({ &mut count }(x : i32) => {
    count.* = (count.* + x);
  });
  println(`${count}`); // 6
});
export(main);
```

- **Entries.** `x` (or `x : e`) is a by-value field: plain data copies, a
  value that is not implicitly copyable moves. `y : &p` and
  `z : &mut p` borrow the place `p`; `&y` and `&mut z` are the puns of
  `y : &y` and `z : &mut z`. The left of an entry names the field, and the
  sigil on the right carries the mode.
- **A reference binding is captured by copying the reference.** The entry `y`
  (or `r : y`) of a reference binding (a `&T` parameter, `self : &Self`, `y := &x`, a `match` or `for` binding)
  copies the reference, not the value it refers to: a `&T` is `Copy`, so `y`
  stays usable, and the closure's origin is what `y` refers to (`x`), not the
  binding `y`. The copy keeps the reference's mode: the body reads through a
  copied `&T`, and writing what it refers to, or lending it `&mut`, is E0908.
  `{ q : &p.field }` projects and `{ m : &mut m.* }` reborrows a
  `&mut T`; the by-value entry `{ m }` of a `&mut` binding moves the reference
  into the closure, which writes through it, and a later use of `m` is E0901. A closure that captures any value carrying an
  origin by value (a holder `h`, a reference copy) carries that origin: it
  cannot be returned over the local the origin names, and that local is frozen
  while the closure lives. A copied `&T` parameter (`{ p }`, `{ self }`) carries
  the parameter's origin, so the closure is a borrowing closure: it is called
  where it is made, and returning it over the local the origin names is E0912;
  boxing it into a `Dyn(Fn(...))` is E0909 (a `Dyn` payload may not borrow).
- **The list is exhaustive.** With a list the body may read only the listed
  captures and module-level items; `{}()` captures nothing. Without a list,
  capture stays implicit: a name the body reads is the entry `name`. A closure,
  an `io.async` body, a `gen` and a `coro` body, and a `Thread.spawn` body
  follow this one rule.
- **Lending a literal.** A borrow marker in front of a literal lends the whole
  literal: `&mut { &mut z }(x) => …` is `&mut ({ &mut z }(x) => …)`, and
  `&x => …`, `&() => …` and `&(x, y) => …` are lent closures. A by-value slot
  takes the literal without the marker (E0914).
- **What a borrow may name.** A place rooted at a named local binding: not a
  temporary, not a module-level binding, and not through an `Rc`/`Arc` (or any
  pointer dereference) — capture the handle instead,
  `{ &r }() => r.*.items.len()`. A `&mut` place must be writable. A `&`
  capture is read-only in the body.
- **A borrowing closure is an origin-carrying value**, and so is anything built
  from it (a copy, a tuple or record holding it, a closure capturing it). It may
  be bound to a local, called, lent, moved into a by-value `Impl(FnOnce(...))`,
  `Impl(Fn(...))` or generic `F` slot, and returned under the return rule: a
  result rooted at a local or by-value parameter is E0912, one rooted at a
  reference parameter's place is accepted when the result names it. It may not
  be stored in a field, an owned `Dyn`, a generic argument of a type constructor
  (`ArrayList(type_of(f))`), an `io.async` body or a slot carrying `Escapable`
  or `Send` (E0909), and it may not outlive what it borrows (E0911/E0912). A
  `&mut` capture also makes the closure move-only (E0901 on a copy).
- **A closure that can be called again does not hand out what its `&mut` capture
  refers to**, as in Rust: `{ &mut x }() => x.as_str()` at an `FnMut` slot is
  E0912, because the next call could write what the first result reads. Return
  an owned value, or let the caller pass the place as a parameter. A closure
  with a capture list at an `FnOnce` slot is called once and may return it. What
  the captured value itself refers to (a `&str` read out of a captured list) may
  be returned at every call.
- **`Copy` and `Clone` follow the capture record**, as in Rust: a closure is
  `Copy` (`Clone`) exactly when every by-value capture is. A closure whose
  captures are all `&` is `Copy`; one that owns a `String`, an `Rc` or a
  collection is explicit-copy, so `d := c` moves it (a later `c` is E0901,
  whose note names `c.clone()`); `c.clone()` clones each by-value capture and
  copies the rest. A `&mut` capture makes the closure neither, and
  `where(T <: Copy)` rejects a closure that is not `Copy` (E0602).
  Passing a closure to a by-value parameter moves it even when it is `Copy`; to use it again,
  pass `f.clone()`, or a closure that calls it, `{ &f }(v) => f.*(v)`.
- **Borrowed places are frozen while the closure lives**: no access to a
  `&mut`-captured place, no write or move of a `&`-captured one (E0911). A
  bound capture-list closure's borrow captures are ordinary loans of the
  binding: each lasts from the binding to the closure's last use (its last
  call), or to the end of its scope when the capture record's type reaches a
  `Drop` that reads the root.
- **Call arguments are exclusive.** A closure that holds a `&mut` capture is
  lent exclusively, so a call may not also pass anything that reaches the
  borrowed place, the receiver and a called closure included (E0910):
  `bump({ &z }() => z.*, &mut z)` is rejected. A `Copy` value passed by value
  is copied before the call and reaches nothing, so `self.mix(self.tail)`
  with a `u64` field is accepted.
- A capture list on a `->` function literal or an `io.async` body is an
  error, and `{ x }(y) => …` is not a `match` arm pattern (a record pattern is
  `{ x, y } => …`).

## Call-once closures: `FnOnce`

`FnOnce(...) -> R` is the closure trait whose call consumes the closure.
A closure with a capture list,
typed `FnOnce(...)`, owns its by-value captures, so its body may move one out:

```yo
take :: (fn(t : Token) -> i32)(t.n);
t := Token(n : i32(5));
(send : Impl(FnOnce() -> i32)) = ({ t }() => take(t)); // moves `t` out, no copy
send(); // consumes `send`
// send();                                               // E0901: `send` was moved by the call above

run_once :: (fn(f : Impl(FnOnce() -> i32)) -> i32)(f());
k := i32(3);
(add : Impl(Fn() -> i32)) = ({ k }() => k);
run_once(add); // an `Fn` serves for one call
```

- **The call consumes the closure.** A second call, or any later use, is
  E0901 pointing at the first call. The body drops the captures it did not
  move when the call ends. A closure that is never called drops its captures
  with its owner.
- **`Fn` implies `FnMut`, which implies `FnOnce`.** An `Fn(...)` or
  `FnMut(...)` closure is accepted wherever `FnOnce(...)` is required. An
  `FnOnce` closure passed where `Fn(...)` or `FnMut(...)` is required is E0913.
- **Only an API the closure escapes into can call it once.** Take it by value,
  `f : Impl(FnOnce(...))`; calling an `FnOnce` closure through a
  borrowed parameter is E0901. A closure that holds a reference fills a
  by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot: the call
  holds the loan, and the callee is checked with the closure's concrete type.
  A slot carrying `Escapable` or `Send` keeps E0909 at the call. The
  `Option`/`Result` combinators and the `Iterator` consumers (`for_each`,
  `fold`, `any`, …) take their callback this way, so a named
  closure moves in bare (`opt.map(g)`; `&mut g` is E0914, a reference to a
  closure is not callable at a by-value slot) and `{ name }(x) => name` may give
  its capture away where the callback runs once. To call `g` again afterwards, pass a closure that calls it:
  `opt.map({ &mut g }(v) => g.*(v))`. A callback that std may call again is lent,
  `f : &mut Impl(FnMut(...))`.
  Like every owned value, a by-value closure called on some arms of a
  `cond`/`match` is dropped, uncalled, at the end of the others.
- **Moving a capture out needs `FnOnce` and a capture list.** Against
  `Fn(...)`, whose call borrows the captures so the closure can run again, a
  move out is E0913 at the moving line. An implicit capture
  cannot be moved out either (E0913 names the capture-list spelling).
- `Box(Dyn(FnOnce(...) -> R))` holds any call-once closure; its call consumes it too.

## Call-repeatedly closures: `FnMut`

`FnMut(...) -> R` is the closure trait whose call borrows the closure
exclusively, `self : &mut Self`.
Its body may write its own state — the by-value entries of its capture list —
and its `&mut` captures, and the write persists from one call to the next:

```yo
(mut(tick) : Impl(FnMut() -> i32)) = ({ n : i32(0) }() => {
  n = (n + i32(1)); // the closure's own state
  n
});
tick(); // 1
tick(); // 2

twice :: (fn(f : &mut Impl(FnMut() -> i32)) -> i32)(f() + f());
twice(&mut tick); // 3 + 4: the callee writes the caller's closure
twice({ n : i32(10) }() => {
  n = (n + i32(1));
  n
}); // a literal is a temporary, lent exclusively
```

- **The call borrows the closure exclusively**, like `xs.push(v)`. So the
  closure is called through a `mut(f)` binding, a `f : &mut Impl(FnMut(...))`
  parameter, a `(mut(d) : Box(Dyn(FnMut(...))))` or a temporary. Calling it
  through an unmarked binding or a by-value parameter is E0917 (rebind a
  parameter: `mut(g) := f;`), through `f : &Impl(FnMut(...))` or a
  `&Dyn(FnMut(...))` E0908, and while a borrow of it is live E0911.
- **`Fn` implies `FnMut`.** An `Fn(...)` closure is accepted wherever
  `FnMut(...)` is required. A closure typed `FnMut(...)` passed where
  `Fn(...)` is required, or erased into a `Dyn(Fn(...))`, is E0913: that slot may
  call it again through a shared borrow. An `FnOnce` closure is not an
  `FnMut` (E0913).
- **A by-value entry is writable only under `FnMut`.** The same body typed
  `Fn(...)` or `FnOnce(...)` writing an entry is E0917: there the write would
  reach a per-call copy. Under `FnOnce`, rebind the entry (`mut(m) := n;`).
  The entry outlives each call, so it may not keep a reference to the call's
  parameter (`last = .Some(v)` with `v : &T`, E0923) or to a local of the body
  or one of the closure's own by-value entries (E0912); store an owned value,
  or a borrow capture (`{ o : &x, last : Option(&T).None }`, `last = .Some(o)`).
- **An implicit capture is written only under an owning `FnMut` or `FnOnce`.**
  An `Fn(...)` closure, or a literal lent to a borrowing parameter
  (`run(&(() => …))`), that writes a capture it names in its body — `s = …`,
  `s.push_str(…)`, `grow(&mut s)` — is E0913: the record holds the closure's
  copy of `s`, a bitwise alias of the caller's in a borrowed literal, so the
  write would release storage the caller still owns. Borrow the place instead,
  `{ &mut s }(...) => …` at an `FnMut` slot. A `&` capture entry is read-only:
  calling an `FnMut` closure through `{ r : &f }` is E0908.
- **An `FnMut` closure is move-only.** It derives neither `Copy` nor `Clone`,
  whatever its captures are: a copy would fork its state. `Box(Dyn(FnMut(...)))` is
  move-only too.
- **A `Sync` slot rejects it.** `Impl(Fn(...), Sync)` may call the closure
  from several threads at once, so a closure that writes a `&mut` capture or
  its own state is rejected there, naming `FnMut`.
- **A `&mut`-capturing literal at an `Fn(...)` slot is E0913.** A literal
  that holds a `&mut` capture is `FnMut(...)` by its captures alone. It fills
  the by-value slot of an `Option`/`Result` combinator or an `Iterator`
  consumer, and the `f : &mut Impl(FnMut(...))` slot of std's other
  non-escaping callbacks (`retain`, `sort_by`, the `with_lock` bodies, `RefCell.with`,
  `Once.call_once`, the `*_lazy` loggers). std takes an `Fn` only where the
  callback is shared, stored beyond the call, or called from another thread.

## Closure Type Restrictions

Each closure has a unique type, even if they look identical:

```yo
// This will fail - each closure has a distinct type
test_error :: (fn() -> unit)({
  closure : Impl(Fn(y : i32) -> i32);

  cond(
    some_condition() => {
      a := 1;
      closure = (y => (y + a)); // Type 1
    },
    true => {
      b := 1;
      closure = (y => (y + b)); // Type 2 - different!
    }
  );
  // Error: no two closures, even if identical, have the same type
});
```

A function's `Impl(Fn(...))` result is the type of the one closure that its body returns, captures
included. A closure that captures what the function itself returns would have a type that contains
itself, which is E0648. The body may call that result, but it may not pass it to a generic function
either, which is compiled for a type that is not known yet. A boxed result has one type at every level:

```yo
repeated :: (fn(n : i64) -> Rc(Dyn(Fn(x : i64) -> i64)))({
  if(n == i64(0), return(dyn(Rc.new((x : i64) => x))));
  rest := repeated(n - i64(1));
  dyn(Rc.new({ rest }(x : i64) => (rest.*(x) + i64(1))))
});
```

A closure is never a bare function pointer. A parameter or field declared `fn(...) -> R` holds a
named function or a capture-free `->` literal; a `=>` closure needs a closure-carrying type:

```yo
takes_ptr :: (fn(f : (fn(a : i32) -> i32), v : i32) -> i32)(f(v));
takes_fn :: (fn(f : Impl(Fn(a : i32) -> i32), v : i32) -> i32)(f(v));
k := i32(10);
takes_ptr(double, 5); // OK: a named fn
takes_ptr(y => (y + k), 5); // error[E0605]: a closure (`=>`) cannot be used where the function-pointer type ... is expected
takes_fn(y => (y + k), 5); // OK
```

The closure's body is checked against the result of the `Fn(...) -> R` it is passed as:
`takes_fn(x => true, 5)` is an E0604.

A closure's type can instantiate a container. `ArrayList(type_of(k))` holds copies of `k`, and
two closures' lists are two types, so a closure cannot go into another closure's list:

```yo
(k1 : Impl(Fn() -> unit)) = (() => println(&a));
(k2 : Impl(Fn() -> unit)) = (() => println(&s));
mut(l1) := ArrayList(type_of(k1)).new();
l1.push(k1); // OK
l1.push(k2); // error: k2 is a different closure type
```

To keep different closures in one collection, store them as `Box(Dyn(Fn(...)))`.

## A closure as a handler

A function that takes a closure takes a handler for one operation: the call
is the operation and the capture list is the handler's state
([CAPABILITIES.md](./CAPABILITIES.md#handlers)). The slot's trait says how the
handler is lent: `Fn` may be called by several holders, `FnMut` is lent
exclusively and may keep state, `FnOnce` answers once and is consumed. A
`&mut` capture lends the caller's own place, as `{ &mut total }` does below.

```yo
{ assert } :: import("std/assert");

// A closure is a handler for one operation: its call is the operation, its
// capture list is the handler's state.
evens :: (fn(n : i32, emit : &mut Impl(FnMut(v : i32) -> unit)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    emit(i);
    i = (i + i32(2));
  });
});

main :: (fn() -> unit)({
  mut(total) := i32(0);
  evens(i32(10), { &mut total }(v : i32) => {
    total.* = (total.* + v);
  });
  assert(total == i32(20), "0 + 2 + 4 + 6 + 8");
});
export(main);
```

A handler with several operations, or one that is stored, is a type that
implements a trait. `gen` and `coro` take a closure literal too: its
capture list names what the body takes from outside, and the generator or
coroutine owns those captures in its frame
([GENERATORS.md](./GENERATORS.md)).

## Closures over Shared Cells

A closure that captures a shared cell owns a handle to it; the cell's payload changes through a `RefCell`:

```yo
{ assert } :: import("std/assert");
{ RefCell } :: import("std/sync/refcell");

make_incrementer :: (fn(start : Rc(RefCell(i32))) -> Impl(Fn() -> i32))({
  return(() => {
    start.*.with_mut((n : &mut i32) => {
      n.* = (n.* + 1);
    });
    start.*.with((n : &i32) => n.*)
  });
});

demo :: (fn() -> unit)({
  counter := Rc.new(RefCell(i32).new(0));
  inc := make_incrementer(Rc.clone(&counter));

  assert(inc() == 1);
  assert(inc() == 2);
  assert(counter.*.with((n : &i32) => n.*) == 2);
});
```

For more examples, see `tests/closure.test.yo`.
