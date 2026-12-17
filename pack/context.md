# Yo — context pack for coding agents

pack-version: 4 — shipped with the toolchain; `yo context` prints this file.
It covers the LANGUAGE only. APIs come from `yo context --list` (modules),
`yo context <module> [name]` (signatures, docs) and
`yo context --search <query>`. Every example is a complete
program that compiles and runs.

## What Yo is

A statically typed, expression-oriented language compiled to C11, with no
garbage collector: every value has one owner, the last use moves it, copies
are explicit (`.clone()`) except for `Copy` types, and a borrow checker checks
every reference (`&T`, `&mut T`). `Rc(T)` and `Arc(T)` are the only shared
handles. Async runs one event loop per thread. No operator precedence, no
overloading; diagnostics carry repairs.

## The toolchain loop

```bash
yo check main.yo           # type-check; run after EVERY edit
yo fix main.yo             # apply diagnostics' repairs
yo explain E0901           # a diagnostic's full explanation, offline
yo compile main.yo -o app  # emit C, run the C compiler
yo test ./tests            # run *.test.yo files
yo fmt file.yo             # format; --check verifies
yo build                   # a project: build.yo + yo.toml (yo init creates both)
```

- `check` reports errors in `test(...)` bodies only with `--test-bodies`;
  `--error-format json` emits spans and repairs.
- One rule fires only in codegen (a hollow `io.async` body, E0905): gate async
  code with `yo compile main.yo --skip-c-compiler`.

## Syntax essentials

```yo
{ assert } :: import("std/assert");

grade :: (fn(s : i32) -> &(str, static))(
  cond(
    (s >= i32(90)) => "A",
    (s >= i32(60)) => "B",
    true => "F" // `true` closes a cond
  )
);

main :: (fn() -> unit)({
  a := i32(2);
  b := i32(3);
  y := ((a + b) * i32(4)); // no precedence: group mixed operators
  z := (a - b - i32(1)); // one operator chains left: ((a - b) - 1)
  r := .{ x : a, y : b }; // `.{ ... }` is a record value
  mut(s) := r; // no `...`: move, then assign
  s.x = a;
  { x, y : ry } := s; // `{ names }` on a binding side picks fields
  v := {
    t := (x + ry);
    t * i32(2) // any other `{ ... }` is a block; it yields its tail
  };
  if(z < i32(0), assert((v == i32(10)) && (grade(y) == "F"), "cond"));
});
export(main);
```

- A function is `name :: (fn(a : A) -> R)(body);`: the parenthesized type,
  then the body. `::` binds at compile time, `:=` at run time; module-level
  `::`, `impl` and `derive` are order-independent. Only `export`ed names leave
  a module; `main` returns `unit` and is exported.
- A parameter default is `(k : T) ?= v`, fixed at the definition
  (`--doc FUNCTIONS`).
- Parenthesize wherever two different operators meet, including the right side
  of `:=`, `=`, a field's `:` and an arm's or closure's `=>` (`x := (a + b);`,
  `.Some(q) => (q != u8(0))`), or it is E0003. The operator set is closed:
  `**x` is two `*`s (a power is `x.pow(n)`). Yo has no compound assignment:
  `x += 1` is E0010, written `x = (x + 1)`.
- A bare `{ ... }` in expression position is a block (`{}` is unit); a `,` or
  `label : value` inside one is E0007. `(a, b)` is a tuple (`Tuple(A, B)`,
  `t.0`, `(a, b) := t`; `(lo : a, hi : b)` is an error: use a struct). `[x,]`
  is a one-element array (`[x]` is a slice).
- Control flow is calls: `cond(...)`, `match(...)`, `while(c, body)`,
  `return(v)`, `return()`; `break`/`continue` are bare; `if(c, a)`
  and `if(c, a, b)` are sugar for `cond`. Sibling arms have one type (a block
  ending in `;` is `unit`). `return(...)` is the last expression of its block,
  and a `-> unit` function writes `return()` (`unit` alone is the type).
- Integer literals take their type from the slot; otherwise write `i32(1)`.
  Distinct integer types never mix implicitly; `usize(n)` converts. Overflow,
  division by zero and out-of-bounds indexing trap (`wrapping_add` wraps).

## Types, traits, generics

```yo
{ assert } :: import("std/assert");
{ Display, Debug, Formatter } :: import("std/fmt");
{ String } :: import("std/string");

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone, Eq(Point), Debug);
// Display is written by hand: `fmt` writes into the Formatter.
impl(
  Point,
  Display(
    fmt : (fn(self : &Self, f : &mut Formatter) -> unit)({
      f.write(&self.x);
      f.write_str(",");
      f.write(&self.y);
    })
  )
);

Norm :: trait(
  norm1 : (fn(self : &Self) -> i32)
);
impl(
  Point,
  Norm(norm1 : (fn(self : &Self) -> i32)(self.x.abs() + self.y.abs()))
);
impl(
  Point,
  flip : (fn(self : Self) -> Self)(Point(x : self.y, y : self.x)) // inherent
);

// A generic function: T is inferred from the argument.
describe :: (fn(generic(T : Type), x : &T, where(T <: Display)) -> String)(
  `<${x.to_string()}>`
);

main :: (fn() -> unit)({
  p := Point(x : i32(3), y : i32(-4));
  q := p; // Copy: p stays usable
  assert((p == q) && (p.flip().norm1() == i32(7)), "copied; methods");
  assert(describe(&p).len() > usize(2), "generic call");
});
export(main);
```

- Constructors take named fields. Variants are declared without a dot
  (`enum(Leaf, Node(v : i32))`) and built or matched with one (`.Some(v)`). A
  type names itself `Self` in its definition (`next : Option(Box(Self))`).
- No overloading; operators are trait methods (`Eq`, `Ord`, `Add`, ...).
- Derivable: `Copy` (with `Clone`), `Clone`, `Eq(T)`, `Ord(T)`, `Hash`,
  `Default`, `Debug` (import `std/fmt`); other traits, `Display` (`println`,
  `${x}`) included, are written `impl`s (E0635). `to_string()` and
  `debug_string()` come with `Display` and `Debug`.
- `impl(...)` statements end with `;`. A generic impl:
  `impl(generic(T : Type), where(T <: Display), ArrayList(T), ...)`.
- `<:` is the bound operator, read *implements*: `where(T <: Tr)`, several
  `T <: (A, B)`. A name's `:` takes a type, never a trait: `where(T : Tr)` is
  E0624, `a : Tr` E0625; a value: `Impl(Tr)`, `&Dyn(Tr)` (`dyn(&x)`).
  `Tr.m(c)` is E0628 (use `(C <: Tr).m`). Use `T` only via its bounds
  (E0634); a `T` literal: `T.from_int_literal(0)`.
- A generic type is a compile-time function, used as `Pair(i32)`:
  `Pair :: (fn(comptime(A) : Type) -> comptime(Type))(struct(a : A, b : A));`
- A function returning a compile-time value (`-> comptime(T)`, `-> Type`)
  declares its locals with `::` (E1104); `mut(x) :: v` makes one reassignable.

## Ownership: values by default

- **Three kinds of type.** `Copy` (integers, floats, `bool`, `&T` and
  types you `derive(T, Copy, Clone)`) copies bit for bit. Explicit-copy
  (`String`, collections, `Box`, `Rc`, `Arc` and types holding them) copies
  only through `x.clone()`. Move-only (no `Clone`, or a `Drop` impl: files,
  locks, `&mut T`) never copies.
- **The last use moves.** `y := x`, a by-value argument, a store, a capture
  and a return move a non-`Copy` value; a later use is E0901, whose help names
  the repair. There are no partial moves: copy the field, borrow it, or move
  the whole value apart (`{ a, b } := x` consumes an owned `x`, as
  `match(x, …)` does; `{ a, b } := &x` lends each field, read with `a.*`).
- **Bindings are immutable** unless declared `mut(x) := v` /
  `(mut(x) : T) = v`. Reassigning, lending `&mut`,
  calling a `&mut self` method or writing a field of an unmarked binding is
  E0917. A parameter is never reassigned (E0902): copy it into a `mut` local.
- **Drops** run at scope end, early exit and reassignment; a destructor is
  `impl(T, Drop(drop : (fn(self : &mut Self) -> unit)(...)))`. `drop(x)` ends
  a value early.

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

Account :: struct(name : String, balance : i64);
derive(Account, Clone); // String is Clone, not Copy

balance_of :: (fn(a : &Account) -> i64)(a.balance); // reads
deposit :: (fn(a : &mut Account, amount : i64) -> unit)({
  a.balance = (a.balance + amount); // writes the caller's value
});
// Takes ownership; a struct pattern moves the field out of the owned value.
close :: (fn(a : Account) -> String)(
  match(a, { name, balance : _ } => name)
);

main :: (fn() -> unit)({
  mut(acct) := Account(name : `ada`, balance : i64(10));
  deposit(&mut acct, i64(5)); // the call site marks the lend
  b := balance_of(&acct);
  backup := acct.clone(); // an explicit copy
  name := close(acct); // last use of acct: moved
  assert((b == backup.balance) && (name == `ada`), "lent, then moved");
});
export(main);
```

## References and the borrow checker

- **Parameters**: `x : T` by value (copy or move), `x : &T` read-only,
  `x : &mut T` exclusive. The call site repeats the sigil, `f(&x)`,
  `f(&mut x)` (a mismatch is E0914); receivers, temporaries and a reference
  passed whole take none. `&p` on a `&T` place (`h.r`, `s : &str`) is a `&&T`.
- **`.*` names the referent**: `r.*` reads, `r.* = v` writes. Operators do not
  look through references (`n + 1` with `n : &i32` is E0926); fields, methods
  and indexing do (`r.x`, `r.len()`, `r(i)`).
- **Local borrows**: `y := &place`, `y := &mut place`. A borrow is live until
  its last use and freezes its place meanwhile: no write or move under `&`,
  no access at all except through it under `&mut` (E0911). `&T` is `Copy`; a
  `&mut T` moves (`a := m`, then a use of `m` is E0901), and `a := &mut m.*`
  reborrows instead.
- Writing through `&` is E0908. A later argument may read what an earlier one
  lends (`xs.push(xs.len())`) but not move or `&mut`-lend it; overlapping
  lends with a `&mut` (`f(&mut s, &s)`) are E0910.
- A function may return `&T`/`&mut T` rooted at a reference parameter (the
  argument stays frozen while the result lives); a reference to a local cannot
  escape (E0912).
- **Origins** are Yo's lifetimes, usually elided: `-> &(i32, s)` borrows
  only from parameter `s`; `generic(p : Origin)` declares one, and a struct
  holding a reference takes `comptime(p) : Origin`. No reference may live in a
  collection element, a heap cell, a global or another thread.

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

Grid :: struct(a : i32, b : i32);

// A returned reference is rooted at a reference parameter.
larger :: (fn(g : &mut Grid) -> &mut i32)(
  cond((g.a >= g.b) => &mut g.a, true => &mut g.b)
);

main :: (fn() -> unit)({
  mut(g) := Grid(a : i32(1), b : i32(2));
  r := larger(&mut g); // g is frozen until r's last use
  r.* = i32(20); // `.*` reads and writes the referent
  assert(g.b == i32(20), "written through the reference");

  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  xs.push(i32(xs.len())); // a later argument may read xs
  for(&mut xs, x => {
    x.* = (x.* + i32(1)); // each element in place
  });
  xs(usize(0)) = i32(100); // indexing is a place
  assert((xs(usize(0)) + xs(usize(1))) == i32(102), "walked");
});
export(main);
```

- `for(&xs, x => ...)` reads (the body may read `xs`), `for(&mut xs, x => ...)`
  writes in place (the body may not name `xs`), `for(xs, x => ...)` consumes
  `xs`; `for(xs.indices(), i => ...)` walks positions. Maps:
  `for(&m, (k, v) => ...)`.
- `xs.iter()` / `xs.iter_mut()` lend (Rust's), `xs.into_iter()` consumes.
  Map entries are `Tuple(K, V)` (`kv.0`, `kv.1`).
- `xs(i)` copies a `Copy` element; `xs.get(i)` lends `Option(&T)` (so do
  `first`, `last`, map `get`; `get_mut` lends `&mut`): `.cloned()` owns it.
Full rules: `yo context --doc OWNERSHIP_AND_BORROWING`.

## Pattern matching

```yo
{ assert } :: import("std/assert");

Shape :: enum(Circle(r : i32), Rect(w : i32, h : i32), Empty);

area :: (fn(s : &Shape) -> i32)(
  match(
    s, // matching through a reference: bindings are references
    .Circle(r) => (r.* * r.* * i32(3)),
    (.Rect({ w, h }) && (w.* > i32(0))) => (w.* * h.*), // pick fields; guard
    .Rect(_, _) => i32(0),
    .Empty => i32(0)
  )
);

main :: (fn() -> unit)({
  s := Shape.Rect(w : i32(2), h : i32(3));
  assert(area(&s) == i32(6), "rect");
  o := Option(Shape).Some(Shape.Circle(r : i32(1)));
  k := match(&o, .Some(.Circle(_) | .Empty) => i32(1), _ => i32(2)); // borrows o
  m := match(o, .Some(sh) => area(&sh), .None => i32(0)); // consumes o
  assert((k == i32(1)) && (m == i32(3)), "nested or-pattern");
});
export(main);
```

- A match takes its scrutinee like a parameter: an owned non-`Copy` value is
  consumed, `match(&x, ...)` borrows, `match(&mut x, ...)` binds writable
  places (`v.* = ...`), a reference scrutinee binds references. Through a `&`
  scrutinee a `&mut` payload binds as `&`: a write through it is E0908.
- Forms: literals, `_`, bindings, nested variants, or-patterns `(a | b)`,
  ranges `(0 .. 10)`, guards `(p && (cond))`, `(whole := p)`, tuples.
- A variant pattern has parentheses exactly when the variant has fields:
  `.Empty`, `.Rect(w, h)`, `.Rect(w : p)`, and `.Rect(..)` for "any payload"
  (`..` alone; elsewhere it is E0609). A bare `.Rect`, `.Rect()` or
  `.Empty(..)` is E0626, which `yo fix` repairs.
- Exhaustiveness is checked (E0607 names the missing case); an arm that can
  never run is E0608. A bare name binds unless it is a `::` constant in scope.

## Closures

```yo
{ assert } :: import("std/assert");

apply_twice :: (fn(f : Impl(Fn(x : i32) -> i32), x : i32) -> i32)(f(f(x)));

main :: (fn() -> unit)({
  k := i32(10);
  // No capture list: the closure captures what it names, by value.
  assert(apply_twice(x => (x + k), i32(1)) == i32(21), "captured k");

  mut(total) := i32(0);
  (i32(1) .. i32(3)).for_each({ &mut total }(x) => {
    total.* = (total.* + x); // a &mut capture writes the caller's local
  });
  assert(total == i32(3), "1 + 2");
});
export(main);
```

- A capture list names every capture: `x` (by value), `&y`, `&mut z`,
  `name : expr` (`{ h : Rc.clone(&h) }`); `{}` captures nothing. Captured
  places stay frozen while the closure lives.
- `Fn` reads its captures, `FnMut` writes them (call it through a `mut`
  binding or `&mut`), `FnOnce` moves one out (`Thread.spawn` and `io.async`
  bodies).
- Combinator closures take the item as Rust's do: by value (`opt.map(v => …)`,
  `it.fold(…)`), lent for `filter`, `min_by(_key)`, `max_by(_key)`,
  `partition` (`x : &A`). `Option`/`Result` combinators consume their receiver
  (`opt.as_ref().map(…)` borrows); `zip`/`enumerate` yield a `Tuple`.
- Only `=>` closures capture (in a `fn` item an outer run-time local is
  E0408); none fills a `fn(...)` slot (E0605): take `Impl(Fn(...))`.

## Strings, Option, Result, errors

- `"..."` is a reference to static UTF-8 bytes, `&(str, static)`: a
  parameter takes `s : &str`; a function, field or element that keeps a
  literal is typed `&(str, static)` (a bare `str` there is E0619). A
  backtick literal is an owned `String` with `${expr}` interpolation (`Display`);
  `${x:>8}`, `${f:.2}` take a Rust format spec (E0931), and
  `${x:?}` writes `Debug`.
  `String` is a value (`mut(s)` to `push_str`, `.clone()` to copy); indices
  are bytes. `s.as_str()`, `&s.*`, `&s(a .. b)` lend it as a `&str` (not
  `&(str, static)`, E0923); the owned copy is `s.substring(a, b)`. Reads
  (`split`, `trim`, `parse`) are `str`'s.
- `Option(T)` (`.Some(v)` / `.None`) is absence; `Result(T, E)` is a
  recoverable failure with an error enum, never `Result(_, String)`; an error
  type implements `Display` and `Error` (+`Clone` boxes into `AnyError`,
  std/error). std's I/O fails with `IoError`.
- `try(r)` is Rust's `r?`: the `.Ok` value, or `return(.Err(e))` from the
  enclosing fn, closure or `io.async` body (`From`-converted, else E0935); on
  an `Option`, the `.Some` value or `return(.None)`. Same kind both sides
  (E0934); not in `test(...)`. `opt.ok_or(err)`/`res.ok()` convert.
- Several error enums: a variant holding each, and
  `impl(E, From(A)(from : (e -> .A(e))), From(B)(…));`.
- `opt == .None` needs `Eq` on the payload (E0610); `is_none()` and `match`
  work for every `T`.
- `unwrap`/`expect` are E0611 outside unsafe and test files: `match`,
  `unwrap_or`, `map`, ... (`assert`/`panic` are for bugs).

```yo
{ assert } :: import("std/assert");
{ Display } :: import("std/fmt");
{ Error } :: import("std/error");

ParseError :: enum(Empty, BadDigit(at : usize));
impl(
  ParseError,
  Display(fmt : ((self, f) -> f.write(&match(self, .Empty => `empty`, .BadDigit(at) => `bad digit at ${at}`)))),
  Error()
);

first_digit :: (fn(s : &str) -> Result(u8, ParseError))({
  if(s.len() == usize(0), return(.Err(.Empty)));
  c := s.as_bytes()(usize(0));
  cond(
    ((c >= u8(48)) && (c <= u8(57))) => .Ok(c - u8(48)),
    true => .Err(.BadDigit(at : usize(0)))
  )
});

main :: (fn() -> unit)({
  v := match(first_digit("7"), .Ok(n) => n, .Err(_) => u8(0));
  e := match(first_digit("x"), .Ok(_) => `ok`, .Err(err) => err.to_string());
  assert((v == u8(7)) && (e == `bad digit at 0`), "parsed, rendered");
});
export(main);
```

## Sharing: Box, Rc, Arc, Weak, RefCell, std/sync

- `Box(T)` is a unique heap cell. `Rc(T)` (one thread) and `Arc(T)`
  (threads) share one cell; a second handle is `Rc.clone(&h)`. `h.*` is the
  payload: `.` never reads through a handle, so a member is `h.*.x` (`h.x` is
  E0623; a `&Box(T)` binding takes two stars, `b.*.*.x`). The payload is
  read-only (E0919): mutate through `RefCell(T)` (`h.*.with_mut`) or
  `Rc.make_mut(&mut h)`.
- `Box`, `Rc` and `Arc` implement `Display`, `Debug`, `Eq`, `Ord` and `Hash`
  by payload.
- Std implements `Eq`, `Ord`, `Hash`, `Default` and `Debug` for `bool`,
  tuples of 2 to 4 elements, `Option`, `Array` and `ArrayList` (`Result` has no
  `Default`), and `Eq`, `Default` and `Debug` for `HashMap`, `HashSet`,
  `Deque` and `OrderedMap`, when the elements do: a pair is a `HashMap` key,
  `derive(T, Debug)` over such fields compiles. Five or more elements: a struct.
- A cycle of strong handles leaks; put a `Weak` on the back edge
  (`Rc.downgrade(&h)`, `w.upgrade()`).
- `Rc.strong_count(&h)` and `Arc.strong_count` read the count; a value has none.
- `Mutex(T)`, `RwLock(T)`, `WaitGroup`, the `Atomic*` types and the other
  `std/sync` types are move-only values. Share one across threads as
  `Arc(Mutex(T))`: give each thread its own `Arc.clone(&a)`, captured by
  value; `a.*` names the `Mutex` (`a.*.with_lock(v => ...)`). `RefCell` is
  single-threaded; a shared `Copy` counter or flag is a `Cell(T)`
  (`std/sync/cell`: `c.get()`, `c.set(v)`).
- `Dyn(Trait)` lives behind `Box`, `Rc` or `&`: `dyn(Box.new(v))`.

```yo
{ assert } :: import("std/assert");
{ RefCell } :: import("std/sync/refcell");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  shared := Rc.new(RefCell(i32).new(i32(0)));
  other := Rc.clone(&shared); // a second handle to the same cell
  other.*.with_mut(v => {
    v.* = (v.* + i32(1)); // written through the RefCell door
  });
  seen := shared.*.with(v => v.*);

  total := Arc.new(Mutex(i32).new(i32(0)));
  mine := Arc.clone(&total); // the spawned thread's own handle
  t := Thread(unit).spawn({ mine }(io : Io) => {
    mine.*.with_lock(v => {
      v.* = (v.* + i32(1));
    });
  });
  t.join();
  assert((seen == i32(1)) && (total.*.with_lock(v => v.*) == i32(1)), "shared");
});
export(main);
```

## Capabilities, async, threads

- A function uses only what it is handed: `io : Io`, an allocator argument, a
  `Result` for failure (`yo effects` lists them). It leaves only through its
  own `return` (`try` is one). A handler is a trait value passed as a
  parameter (`out : &mut H` with `where(H <: Emit)`, `Impl(Emit)` or
  `&mut Dyn(Emit)`); `out.emit(v)` returns to the call and cannot end its
  caller. A handler that must wait is a `coro` its holder resumes
  (`--doc CAPABILITIES`).

- Async runs on ONE event-loop thread per thread and a task never migrates:
  async state needs no mutexes or atomics. `io.async((io : Io) => body)`
  builds a lazy future that `io.await(f)` runs once or `io.spawn(f)`
  starts. `io.await` suspends only when written in the `io.async` body
  itself; in a function the task calls, it blocks. A future's type is
  `Impl(Future(T))`; a fallible one is
  `Future(Result(T, E))`, read with `try(io.await(f))`. `Dyn(Future(...))` is
  E0614: keep tasks as `ArrayList(JoinHandle(T))` (`join_all`).
- `h.await()` waits on the task's own `Io`: `Option(T)`, `.None` if aborted.
- `Impl(Future(T))` is one concrete future: different or recursive futures
  are boxed, `BoxFuture.new(f)`, a `BoxFuture(T)` (E0630, E0936).
- `io.spawn_scoped(f)`: a child that may borrow its frame; await its
  `ScopedJoinHandle(T)` before the block ends (E0938).
- `io : Io` is a value: `main`, a `Thread` and a pool task are handed their
  thread's one. What suspends or submits takes it (`File.open`, `sleep`,
  `std/sys` operations); blocking calls (`println`) do not. Pass `io` on;
  never build one.

```yo
{ assert } :: import("std/assert");
{ yield_now } :: import("std/async/waker");

double_later :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io)); // suspends this task; others run
    n * i32(2)
  })
);

main :: (fn(io : Io) -> unit)({
  a := io.spawn(double_later(i32(1), io)); // a JoinHandle
  b := io.await(double_later(i32(5), io));
  ra := match(a.await(), .Some(v) => v, .None => i32(0)); // .None: aborted
  assert((ra == i32(2)) && (b == i32(10)), "both tasks ran");
});
export(main);
```

- Threads (`Thread` and `ThreadPool` in `std/thread`, `Channel` in
  `std/sync/channel`) are for CPU parallelism; only `Send` values cross.

## Suspendable bodies: `gen` and `coro`

- `gen({ caps }() => body)` is `Impl(Iterator(Item := Y))`: `for`, `next`,
  adapters. `yield(v)` hands `v` out; no parameter, no `return(v)` (E0943).
- `coro((first : R) => { x := yield(v); .. })` is a
  `Coroutine(R)(Yield := Y, Return := T)`. `c.resume(arg)` answers
  `.Yielded(v)` or `.Complete(r)`; `first` takes the first argument,
  `yield(v)` the next. `return(v)` or a failed `try` completes it; resuming
  then panics. Park one as `Option(type_of(c))`.
- `yield` is in the body itself (E0941); no borrow of a local or by-value
  capture lives across it (E0942): consume with `for(xs, ..)`. A
  recursive `gen` boxes its call, or keeps an explicit stack when it borrows
  (E0944); no `io.await`.
- `R = &T` is lent for one resume: `w = yield(v)`. `accepts`/`yields`/
  `completes` in `ensures` run as asserts, unproved (`--doc GENERATORS`).

## Unsafe code and FFI

Only a file declaring `pragma(Pragma.AllowUnsafe);` may hold raw pointers
(`addr_of(x)` gives `*(T)`; `&x` never does), dereference them or call C.
Wrap each such operation in `unsafe(...)` (required for C calls) with a
`// SAFETY:` comment: `unsafe(p.* = (p.* + i32(1)))`. Examples:
`yo context --doc FFI`.

## Modules, projects, tests

- `{ a, b } :: import("std/...")` picks names, `m :: import("./m.yo")` binds
  the module, `{ ... } :: import("m")` takes everything; a bare `import("m");`
  binds nothing. The prelude is implicit.
- File, directory and package names are kebab-case
  (`std/collections/array-list`); identifiers are `snake_case`/`PascalCase`.
- A field or method named `_x` is private to its module and its
  same-directory siblings (E0405).
- Dependencies live in `yo.toml` (`yo add user/repo`); `yo install` fetches
  them, and `import("dep/...")` resolves through the nearest manifest.
- Tests live in `*.test.yo` files (`unwrap` is allowed there). `assert` is not
  in the prelude:

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

test("push then len", {
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  assert(xs.len() == usize(1), "one element");
});
```

## Names that are not Rust's

Std keeps Rust's method names; the types below differ on purpose. A Rust
name that does not resolve (E0401) gets a help line naming the Yo spelling.

| Rust | Yo |
| --- | --- |
| `Vec<T>`, `vec![..]` | `ArrayList(T)` (`std/collections/array-list`), `ArrayList(T).from([..])` |
| `VecDeque`, `BinaryHeap`, `PathBuf` | `Deque`, `PriorityQueue`, `Path` (owned) |
| `AsRef<Path>` | `&P, P <: ToPath`: pass `"a.txt"`, `&s`, `&p` |
| `char` | `rune` (`char` is C's 8-bit type) |
| `PartialEq`/`Eq`, `PartialOrd`/`Ord` | `Eq(T)`, `Ord(T)` |
| `collect::<Vec<_>>()`, `parse::<i32>()`, `into()` | `it.collect(ArrayList(i32))`, `s.parse(i32)`, `x.into(i64)`: the type is an argument |
| `u8::try_from(n)`, `n.try_into()` | `n.try_into(u8)`, `u8.try_from(n)`: `Result(u8, TryFromIntError)`; `u8(n)` truncates |
| `m.lock()`, `c.borrow_mut()` | `m.with_lock(v => ..)`, `c.with_mut(v => ..)` on `RefCell`; no guards |
| `thread::spawn`, `JoinHandle<T>` | `Thread(T).spawn((io : Io) => ..)`, `t.join()` |
| `expr?` | `try(expr)`: a builtin, not an operator |
| `sync::Weak`, `atomic::Ordering` | `ArcWeak`, `MemoryOrder` |

## Where to look next

- `yo context --docs` lists the manuals, `--doc INDEX` maps them by topic,
  `--doc STRINGS` prints one. Contracts (`requires`, `ensures`) are proved by
  `yo verify` (`--doc FORMAL_VERIFICATION`).
- A spec-only function is `logic((fn(...) -> T)(body))`; a proved claim is
  `lemma(...)` (a `unit` function with an `ensures`), cited as `ghost(name(args));`.
