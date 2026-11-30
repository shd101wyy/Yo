# VERDICTS-97 — generators: the design (Fable 5.2, 2026-11-28)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.

Fact base: `origin/develop` `bab404f2e`; `issues/questions/2026-11-28-generators-on-frames.md`; ERRORS_AS_VALUES, ALLOCATION_FREE_ASYNC, REFERENCES_AND_ORIGINS (O4, O5, O8, O10), CAPABILITIES_AND_HANDLERS §5, ASYNC_ITERATION_STREAM, SPEC_AND_PROOF, DEFAULT_ON_VERIFICATION and `docs/en-US/FORMAL_VERIFICATION.md`; VERDICTS-95 §1–§2 and VERDICTS-96 §3 with their probes; `std/prelude.yo`'s iterator section and `src/codegen/async/`. New for this verdict, all under `v97-probes/`: 6 probe files run with the installed v0.2.80, a C model of the lowering (`model/m2_gen.c`, gcc 14.3 and clang 21.1), two census scripts over an export of `std/`, an eval harness that runs on v0.2.80, and a six-program authorship pilot. Public sources are listed at the end. Nothing in the repository was edited or filed.

The assumed world is the brief's: ERRORS_AS_VALUES and ALLOCATION_FREE_ASYNC are fully implemented, ZIG_STYLE_ALLOCATORS C0 has landed, and origins and `Escapable` are as planned. This verdict designs; it does not adopt. The decision to adopt stays behind the entry condition of the question document, after AFA-7 and E-5.

**Verdict: a generator is a `gen` block that `yield`s. Its value is an ordinary, movable value that implements `Iterator`, and it never borrows from itself.**

```yo ignore
evens :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      yield(i);
      i = (i + i32(2));
    });
  })
);
```

- **Surface.** `gen(closure)` is an expression and `yield(v)` is a statement of its body. There is no capability value: a `Yield(T)` token that cannot be passed to anything is not a capability (§1).
- **The name.** Generators take `yield`. The task yield is `yield_now(io)`, which std already has: `std/async`'s `yield` and `std/async/waker`'s `yield_now` are the same function today (§1.3).
- **A value, not a place.** This is the one point where a generator must differ from a future. `Future` has no method a user can call, so AFA can make a started future a place. `Iterator.next` is called by the user, and every adapter moves the iterator it wraps. So a suspended generator is a value, and O5 applies to it unchanged: a borrow of the body's own local may not be live across a `yield` (§2.2).
- **Nothing new for the consumer.** `for`, every adapter, `next`, `Box(Dyn(Iterator(...)))` and generic bounds work as they do for a hand-written iterator. Generators add no colour (§2.4).
- **No resume value and no completion value.** The body's type is `unit`. A fallible generator has `Result` items, and `try` in its body yields the `.Err` and ends it (§4).
- **Lowering.** One C struct and one `next` function with a state switch, built on the frame code AFA writes. No allocation, no runtime symbol, plain C11. In the model a generator costs 0.7–1.3 times its hand-written iterator when `next` inlines (§5).
- **Recursion is the weak case.** A recursive generator boxes each recursive use and costs O(depth) per item: 35–55 times an explicit stack in the model. The same walk with the stack as a local of one generator is at parity (§3).
- **Contract.** `ensures(yields(g, v => P))` on the function that returns the generator. It is proved at each `yield` and assumed at each item. Ownership makes Dafny's `yield requires` unnecessary (§6).
- **std is not where this pays.** 72 `Iterator` impls exist; 9 could become generators and none of the hot ones. The gain is in user programs and new APIs (§8).

Confidence (*Judgment*):

| Claim | Confidence |
| --- | --- |
| The `gen` block with a lexical `yield` is the right surface | 70% |
| A generator is a movable value under O5, not a started place | 75% |
| No resume value, no completion value | 90% |
| `try` in a `gen` body yields the error and ends the generator | 70% |
| The `yields` contract form | 65% |
| The lowering shares at least half of its codegen with AFA's frames | 70%; it depends on AFA as built |
| The entry-condition package will pass: model 85%, benchmarks 80%, eval margin 55% | about 40% that all three pass |

What would change my mind:

1. **The eval's owned-source task** (§9.3). If the no-self-borrow rule fails more than a quarter of first attempts and is not repaired in one round, the value form is the wrong one and the choice is the place form (rank 4) or nothing.
2. **AFA as built.** If its frame code is so specific to tasks that a generator needs a second state-machine lowering, the size estimate of §10 doubles and the decision should wait.
3. **A program that needs a value sent into the generator.** That is a coroutine, which the scope below excludes.
4. **The model.** A row of the negative corpus that the rules of §2 accept.

## 0. Scope

The maintainer's position (2026-11-28), recorded here and in the draft plan: generators plus explicit capabilities are Yo's complete answer, and Yo will not add algebraic effects or general handlers. The accepted cost is the absence of effect polymorphism: sync, async and fallible variants of a combinator are written separately. §13 proposes how to measure that cost.

Two consequences for this design:

- Nothing in it is a step towards handlers. No continuation is a value, `yield` takes no value back, and no function is suspendable because of a parameter.
- A sync generator is an `Iterator`, so it adds no fourth variant. An async generator would be a `Stream`, an existing colour (§2.5).

## 1. Surface syntax

### 1.1 The three candidates

| | Shape | Assessment (*Judgment*) |
| --- | --- | --- |
| **K, recommended** | `gen({ caps }() => body)` with `yield(v)` in the body; a generator function is an ordinary function whose result type is `Impl(Iterator(Item := T))` | One new expression form and one new statement. Functions stay functions. It is `io.async(closure)` without the capability, and generators need no capability because yielding grants no authority |
| C-fn, the coordinator's sketch | `walk :: (fn(n : &Node, out : Yield(i32)) -> unit)`, `out.yield(v)`, `generator(walk, &root)` | A new kind of function: one that can be called only by `generator(...)` or by another generator function. It needs rules for `Yield(T)` in a struct, a closure capture, a `Dyn` method, a function-pointer type and a generic bound. Its attraction is delegation by a plain call, and that is exactly where it breaks: the natural recursive `walk(&n.left, out)` is the unboxed cycle (§3), and a call has no value to box |
| C-block | `gen((out : Yield(i32)) => body)` with `out.yield(v)` | K with a token. `out` cannot be passed to a function, captured by a closure, stored or returned, because any of those needs a suspendable callee (CAPABILITIES_AND_HANDLERS T2, T8 and H-6, which the scope excludes). A value whose only legal use is `out.yield(v)` is a keyword with extra spelling, and it invites the one thing the language cannot accept |
| `yield`-keyword function | A function whose body contains `yield` is a generator (C#, Python, JavaScript) | The body changes the function's kind with no mark in the signature. Yo's signature is its capability list; this would be the first exception |

Why "explicit capabilities" does not pick C. `io : Io` and an allocator are capabilities because a callee cannot do I/O or allocate without being handed one, and the hand-off shows in its signature. A yield cannot be handed to a callee in this design: only the `gen` body suspends (§2.1, G5). What is explicit about a generator is its type: `-> Impl(Iterator(Item := i32))` tells a caller what it gets, which `out : Yield(i32)` in a parameter list does less directly.

### 1.2 The forms

```yo ignore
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

main :: (fn() -> unit)({
  for(evens(i32(10)), v => println(`${v}`));
  // A generator is an Iterator: adapters, `next` and a move all work.
  for(evens(i32(100)).map(x => (x.* * x.*)).take(usize(3)), v => println(`${v}`));
  mut(g) := evens(i32(6));
  first := g.next();
  mut(h) := g;
  second := h.next();
  // A generator made in place.
  mut(fib) := gen(() => {
    mut(a) := u64(0);
    mut(b) := u64(1);
    while(true, {
      yield(a);
      next := (a + b);
      a = b;
      b = next;
    });
  });
  for(fib.take(usize(10)), v => println(`${v}`));
});
export(main);
```

- `gen` takes one closure literal with no parameters. Its captures follow the closure rules as they are (decisions 35 and 38): an implicit capture is by value, and a capture list is exhaustive.
- Creating a generator runs none of its body.
- The body's type is `unit`. `return()` ends the generator.
- Every example in this document and in the draft plan parses with v0.2.80's parser (`v97-probes/examples/`, `yo fmt --check`).

### 1.3 The name clash

`yield` is bound today in `std/async/index.yo` as the task's cooperative yield, and `std/async/waker.yo` exports `yield_now` with the same body. That is an alias, which the tree's own rule forbids.

- **Delete `std/async`'s `yield`; keep `yield_now`** (tokio's name). 569 lines in `tests/`, 54 in `docs/` and 1 in the pack change; `src/` has no call.
- **`gen` and `yield` join the reserved builtin names** (`is_reserved_builtin_binding_name`). `gen` is bound once in the tree, in a cli-case fixture.
- The rename needs no seed (`yield_now` is in v0.2.80's std) and is worth doing whether or not generators are adopted. It must land before the compiler reserves `yield`.

*Judgment:* `yield(v)` for generators is the highest-prior spelling a model has for this construct, and `yield_now` is the highest-prior spelling for the other one.

### 1.4 Completion value and resume value

| Question | Answer | Reason |
| --- | --- | --- |
| A value at completion? | No. The body is `unit` | `Iterator.next` has no slot for it. A second result type would make a generator something other than an `Iterator`, which is a new colour. Rust's RFC 3513 makes the same choice |
| A value sent in at resume? | No | It makes `yield` an expression with a type, the generator a coroutine with a protocol, and the handler with a continuation the scope excludes. Neither audit found a program that needs it |
| A delegation form (`yield from`)? | No. `for(sub, v => yield(v));` is the spelling | It is one line, it needs no rule, and the sub-generator's frame is embedded either way (§3). Add a form only if the eval shows models stumbling |

## 2. Typing rules

### 2.1 The rules

| Rule | Statement |
| --- | --- |
| **G1, form** | `gen(c)`: `c` is a closure literal with no parameters. Each `gen` expression has its own anonymous type `G`, as each closure literal does |
| **G2, type** | `G <: Iterator(Item := T)`. `T` comes from the expected type when the slot gives one, otherwise from the first `yield`; every `yield(e)` checks `e : T` |
| **G3, body** | The body has type `unit`. `return()` ends the generator; `return(v)` with a value is an error. `yield(e)` has type `unit` |
| **G4, placement** | `yield` is legal only lexically inside a `gen` body, and belongs to the innermost one. Inside the body's `while`, `for`, `cond`, `match` and blocks it is fine. Inside a nested closure or `fn` literal it is an error: that is another body |
| **G5, only the body suspends** | A function the body calls cannot yield for it. Composition is by value: the callee returns a generator and the body walks it |
| **G6, no self-reference** | A borrow whose origin is the body's own local, or a by-value capture, may not be live across a `yield`. A borrow whose origin is outside the generator (a `&` or `&mut` capture, a captured reference parameter) may. A borrow of a module-level place may not be live across a `yield` (decision 18 rule 3, as for a call) |
| **G7, origins** | `G` carries the origins of its borrowing captures, by the rules a borrowing closure and a borrowing future already follow (O4, O8): a binding freezes those places until the generator's last use, returning one whose origin names a local is E0912, and a reference parameter's origin forwards by substitution. `G` is `Escapable` iff it has no origin, and `Send` iff its captures and its locals that live across a `yield` are |
| **G8, value** | `G` is a move-only value with drop glue. It may be moved before its first `next`, between two `next` calls and after it has finished. It is not `Clone` |
| **G9, drop** | Dropping a suspended generator drops the locals live at its suspension point, newest first, then its captures. An unstarted one drops its captures; a finished one drops nothing |
| **G10, fused** | After the body ends, `next` returns `.None` every time |
| **G11, one type per slot** | `Impl(Iterator(Item := T))` is static dispatch, as AFA makes every `Impl(Trait)` slot: two generators at one slot is an error whose help names `Box(Dyn(Iterator(Item := T)))`, and a struct field cannot be typed `Impl(Iterator(...))` |
| **G12, no cycle** | A generator whose frame would contain itself, directly or through other generators, is an error at the use that closes the cycle. The repair is a box (§3) |
| **G13, no await** | `io.await` lexically inside a `gen` body is an error. The form is reserved for async generators (§2.5) |
| **G14, `try`** | `try(e)` in a `gen` body is legal iff `T` is `Result(U, E)` and the error converts through `From`. On `.Err(x)` it yields `.Err(From.from(x))` and ends the generator (§4) |
| **G15, contract** | `yields(g, v => P)` in the `ensures` of the function that returns `g` (§6) |

Who may suspend: only a `gen` body, only at a `yield` written in it. Is `yield` second-class: there is nothing to be first- or second-class; no value stands for the suspension.

### 2.2 The central decision: a value, not a place

AFA's invariant is "a value of future type is always cold; starting it consumes it into a place that never moves; a started future is not a value". It holds because the only operations on a future are consume, borrow for `state`, and drop. ALLOCATION_FREE_ASYNC §6 says what a first-class started future would be for: "only a user-written `poll`".

`Iterator` is that case. `next` is called by the user, `IterMap(I, B, F)` holds its source by value, `zip` steps two sources in turn, and a lexer keeps its character iterator in a field. The 72 iterators in std are all values that move while started. A generator exists to replace a hand-written `next`, so it has to produce the same kind of thing.

So the invariant for a generator is the same sentence with a different subject:

> A generator suspended at a `yield` points only outward. It moves by memcpy like any value. While a `next` call runs, it is borrowed `&mut` and cannot move.

- This is O5 applied to a struct the compiler writes. A hand-written iterator cannot hold a reference into itself either.
- The precedent is already in the language: an `FnMut` closure that stores a reference to its own by-value entry or to a body local is E0912 today. A generator is an `FnMut() -> Option(T)` whose state includes its locals.
- No `Pin`, no immovable type, no new kind of place.

What G6 rejects, and the repairs:

```yo ignore
// G6: a borrow of the body's own local may not be live across a `yield`.
words_bad :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    parts := text.split(" ");
    for(&parts, p => {
      yield(p.clone()); // error: `parts` is borrowed across this yield
    });
  })
);

// Repair 1: consume the local instead of borrowing it.
words_owned :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    parts := text.split(" ");
    for(parts, p => {
      yield(p);
    });
  })
);

// Repair 2: walk positions; the borrow of `parts` ends before each `yield`.
words_indexed :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    parts := text.split(" ");
    for(parts.indices(), i => {
      yield(parts(i).clone());
    });
  })
);
```

*Judgment.* This is the design's real cost. Rust's RFC 3513 accepts the same restriction for the same reason and lists lifting it as an unresolved question. The data a generator walks is usually captured from outside, where a borrow is free: in the pilot (§7) no program met the rule. The eval has a task built to meet it (§9.3), and its result is the first thing that would change this verdict.

The alternative, rank 4 in §11, keeps AFA's invariant literally: a `gen` value is cold, `for` starts it in a hidden slot of the consuming frame, and a borrow across a `yield` is legal. Its price is that a started generator is not an `Iterator`: adapters cannot hold it, `zip` cannot step it, and a function cannot return a pipeline built on it. Every adapter would need a second, generator-shaped twin. That is a new colour, bought to remove a restriction hand-written iterators already live with.

### 2.3 What a generator value is

| Property | Answer |
| --- | --- |
| Type | Anonymous, one per `gen` expression; spelled `Impl(Iterator(Item := T))` in a result or a parameter slot, `Box(Dyn(Iterator(Item := T)))` when erased |
| Size | State tag + captures + locals live across a `yield` + the hidden iterators of `for` loops that contain a `yield`. The C compiler knows it; `size_of` lowers to C `sizeof`, as an unknown size already does |
| `Drop` | Generated: a switch on the state (G9). The same walk AFA generates for an abort |
| Movability | Always (G8) |
| `Send`, `Escapable` | Structural (G7) |
| `Clone`, `Copy` | No. Open question 2 of the draft plan |
| Creation | A struct literal: the state is 0 and the captures are stored. No body code runs, nothing is allocated |
| At compile time | A `gen` expression in a compile-time context is an error on day one: the evaluator has no suspension |

### 2.4 `Iterator`, `IntoIterator`, `for`, adapters

- A generator implements `Iterator`. The blanket `into_iter` makes it a `for` source, so `for` keeps its parse-time desugaring unchanged.
- Adapters, `collect`, `sum`, `peekable` and a `where(I <: Iterator(Item := T))` bound accept it with no change.
- `DoubleEndedIterator`: never. A generator runs forwards.
- An `IntoIterator` impl names its `IntoIter` type, and a generator's type has no name. The 20 types std uses there stay hand-written unless a way to name an `Impl` result appears. AFA's Q7 has the same need for a future type; it is one open question, not two.
- The open issue `issues/blanket-into-iter-is-not-an-intoiterator-impl.md` applies to a generator as to any iterator.

Two prerequisites are broken on v0.2.80 (§12): a function result typed `Impl(Iterator(Item := T))` is rejected by `for` and emits invalid C through `next`, and `Box(Dyn(Iterator(Item := T)))` emits invalid C. No file in `std/`, `src/`, `tests/` or `docs/` uses either spelling. They are bugs today and blockers for G-1.

### 2.5 `Stream` and async generators: deferred

A `gen` body that awaits would implement `Stream`. It is deferred, and G13 keeps the door open by rejecting an `io.await` in a `gen` body, so the later meaning is not a change of behaviour.

What it needs first:

- AFA-8, and `Stream.next` reshaped for it (`self : &mut Self`, a borrowing future).
- A rule for a `next` future dropped while the body is suspended at an `await`. AFA's abort walk covers the frame; the generator's own state after it does not exist yet.
- The value invariant still holds: during a `next` future the generator is borrowed `&mut` and cannot move, so a borrow across an `await` is legal, and G6 still applies at each `yield`.

*Judgment:* reopen when std's hand-written `Stream` impls (8 today) or §13's count of written-out stream loops grow.

## 3. Recursion and nesting

Nesting is free. A `for` over another generator keeps that generator in a hidden local, which is a field of the frame, so the child's struct is embedded in the parent's:

```yo ignore
// Delegation is a `for` over the other generator: its frame is embedded in this one.
header_then_rows :: (fn(rows : &ArrayList(ArrayList(i32))) -> Impl(Iterator(Item := i32)))(
  gen({ rows }() => {
    yield(i32(rows.len()));
    for(flatten(rows), v => yield(v));
  })
);
```

Recursion cannot embed: the frame would contain itself (G12). As with AFA's unboxed cycle, it is an error with a `yo fix` repair, and the box is written:

```yo ignore
// A recursive generator boxes the recursive use: a frame cannot contain itself.
walk :: (fn(t : &Tree, at : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, at }() => {
    cond(
      (at < i32(0)) => {
        return();
      },
      true => ()
    );
    n := t.nodes(usize(at));
    for(Box.new(walk(t, n.left)), v => yield(v));
    yield(n.value);
    for(Box.new(walk(t, n.right)), v => yield(v));
  })
);

// The same walk with the stack as a local: no box, and one frame per item instead of one per level.
walk_flat :: (fn(t : &Tree, root : i32) -> Impl(Iterator(Item := i32)))(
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
```

- **What must be explicit:** `Box.new(...)` around the recursive use. `Box(G)` is enough: the box is static, not erased, because the recursive call's type is the function's own result type. std needs one forwarding impl, `Box(I) <: Iterator` when `I <: Iterator`.
- **Two different generators at one slot** need the erased form, `dyn(Box.new(g))` at a `Box(Dyn(Iterator(Item := T)))` slot.
- **The cost.** Each level is an allocation, and each item passes through every level on its way out.

Measured on the model (§5; in-order walk of a perfect tree, 4,194,303 nodes, depth 22):

| Lowering | ns per item, four builds |
| --- | --- |
| hand-written iterator, explicit stack | 1.6 – 2.5 |
| one generator with the stack as a local (`walk_flat`) | 1.6 – 2.4 |
| recursive generator, a box per call (`walk`) | 65 – 86 |
| the same with leaf-direct resume (C++23 `std::generator`) | 3.3 – 6.8 |

- *Judgment.* Teach `walk_flat` as the idiom, and say in the docs and the pack what `walk` costs. All three pilot models chose the explicit stack from one sentence of guidance.
- Leaf-direct resume (the root handle points at the running leaf, and a finished child hands back to its parent) removes the O(depth) factor. It needs an erased generator type with a third resume status, so it is not `Iterator`-shaped. It is G-6, on demand, and not part of the day-one design.

## 4. Errors

Generators are not an error mechanism. A failure is a value, and for a generator the value it has is its item.

```yo ignore
// A fallible generator: the failure is an item. `try` in a `gen` body whose Item is
// `Result(T, E)` yields the `.Err` and ends the generator.
numbers :: (fn(text : &str) -> Impl(Iterator(Item := Result(i64, ParseError))))(
  gen({ text }() => {
    for(text.split(","), field => {
      n := try(parse_i64(field.trim()));
      yield(.Ok(n));
    });
  })
);

// The consumer propagates with `try` as for any `Result`.
total :: (fn(text : &str) -> Result(i64, ParseError))({
  mut(sum) := i64(0);
  for(numbers(text), r => {
    sum = (sum + try(r));
  });
  .Ok(sum)
});

// An error that does not end the sequence is yielded by hand.
lenient :: (fn(text : &str) -> Impl(Iterator(Item := Result(i64, ParseError))))(
  gen({ text }() => {
    for(text.split(","), field => {
      yield(parse_i64(field.trim()));
    });
  })
);
```

| Question | Answer |
| --- | --- |
| `Result` items, or a `Result` at completion? | Items. A completion value is not expressible through `Iterator` (§1.4). `Stream` already puts a failure in the item (ASYNC_ITERATION_STREAM) |
| What does `try` mean in a `gen` body? | `try` leaves the innermost body through that body's failure channel (E-1: a function, a closure, an `io.async` body). A generator's channel is its item, so `try` yields the `.Err` and ends the generator. RFC 3513 gives `?` the same meaning |
| When is it legal? | Only when `Item` is `Result(U, E)` and the error converts through `From` (G14). `try` on an `Option`, or with any other item type, is an error whose help spells the `match` |
| A failure that does not end the sequence? | `yield(.Err(e))` by hand, and continue |
| In the consumer? | `try(r)` in the `for` body returns from the consuming function, because `for` is desugared and its body is not a closure |

*Judgment:* 70%. The cost is that `try` does two things in a row here, which is less explicit than the four-line `match`. The gain is that the most common fallible generator, a parser or decoder over in-memory data, reads like the function it replaces. If the maintainer prefers the stricter reading, G14 becomes "`try` in a `gen` body is an error", and nothing else changes.

A sync generator cannot do I/O (G13), so its failures are parse, decode and validation errors.

## 5. Lowering

### 5.1 The C shape

```c
struct evens_gen { uint32_t state; int32_t n; int32_t i; };   /* tag, capture, local live across the yield */

static inline Option_i32 evens_gen_next(struct evens_gen* g) {
  switch (g->state) { case 0: goto start; case 1: goto yield_5_7; default: return (Option_i32){ .tag = None }; }
start:
  g->i = 0;
  while (g->i < g->n) {
    g->state = 1;
    return (Option_i32){ .tag = Some, .value = g->i };       /* yield(i) at 5:7 */
yield_5_7:
    g->i = g->i + 2;
  }
  g->state = 2;                                                /* finished: next is None from now on */
  return (Option_i32){ .tag = None };
}

static inline void evens_gen_drop(struct evens_gen* g) {       /* a switch on the state; empty here */
  g->state = 2;
}
```

- `gen(...)` is the struct literal `{ .state = 0, .n = n }`.
- A local that does not live across a `yield` stays a C local; `next` jumps past its declaration (the rule `compute_cross_boundary_variables` already applies to an `io.async` body).
- A `for` loop that contains a `yield` keeps its hidden iterator in the frame. When that iterator is another generator, its struct is nested, and the C compiler sees a direct call to its `next`.
- `--max-frame-size N` asserts on the struct, as for an async frame.

### 5.2 What is shared with async, and what is not

| Shared (AFA's frame code, parameterised by the kind of suspension) | Not used by a generator |
| --- | --- |
| Numbering the suspension points and emitting the state switch (`state-code-gen.yo`, `state-machine-naming.yo`) | The task header and `__YO_FUTURE_PREFIX` |
| Liveness across a suspension, which decides the frame's fields (`compute_cross_boundary_variables`) | The pending status, the continuation, wakers |
| Hoisting a suspension out of the middle of an expression | The `Io` bundle slot |
| The per-state drop walk (AFA-3's abort walk) | The executor ABI and every `runtime-*.yo` file |
| Child structs emitted before parents; the cycle check on the embedding graph (AFA-1's await graph) | `BoxFuture`: `Box(G)` and `Box(Dyn(Iterator))` are ordinary boxes |
| `--max-frame-size`; `#line` on the generated code | |

A generator's `next` has two outcomes, an item or the end, and returns `Option(T)` directly.

*Judgment on size:* the evaluator's `gen`, `yield` and rules G1–G14 are 700–1,000 lines; G6 reuses the "live across an `await`" check; codegen on the shared walker is 500–800 lines; the first verifier tier is 400–600. About 2,000–3,000 lines with tests excluded, and 5–7 lane-weeks. If AFA's frame code cannot be parameterised, codegen is about twice that.

### 5.3 Measured: the model

`v97-probes/model/m2_gen.c` writes each workload three ways: the hand-written iterator, the lowering of §5.1, and the body as a plain loop with the consumer inlined at the `yield` (the floor). It is a model written by hand, not compiler output. Unlike VERDICTS-95's `m1`, `next` is not forced out of line; the `-DNOINL` builds model a `Dyn` call or a `next` in another unit. Best of seven on a box at load 13, so read ratios, not nanoseconds.

ns per item:

| Workload | gcc hand / gen | clang hand / gen | gcc out-of-line hand / gen | clang out-of-line hand / gen |
| --- | --- | --- | --- | --- |
| W1 count `0..n` | 0.28 / 0.29 | 0.18 / 0.18 | 1.37 / 1.61 | 1.39 / 1.64 |
| W2 `filter` then `map`, each a generator over the one below | 0.58 / 1.84 | 0.82 / 0.47 | 6.18 / 6.27 | 5.77 / 8.26 |
| W3 flatten rows × cols | 0.40 / 0.38 | 0.55 / 0.39 | 2.14 / 1.87 | 1.87 / 1.81 |
| W4 words of a 64 MB buffer | 11.40 / 10.81 | 12.79 / 12.01 | 13.83 / 14.10 | 14.33 / 14.31 |
| W5 tree, stack as a local | 1.55 / 1.61 | 1.57 / 1.73 | 1.81 / 2.30 | 2.50 / 2.35 |
| W6 an owned buffer live across the yield, with drop glue | 0.43 / 0.42 | 0.18 / 0.18 | 3.28 / 3.33 | 2.95 / 2.98 |
| W7 create, take 3, drop | 1.25 / 1.61 | 0.34 / 0.34 | 4.00 / 5.03 | 3.23 / 5.21 |

- **A single generator costs what its hand-written iterator costs** when `next` inlines: 0.71–1.10 of it under clang and 0.95–1.29 under gcc.
- **Out of line** it is 0.87–1.27 of the iterator, with two rows higher under clang (W2 1.43, W7 1.61).
- **The one outlier is W2 under gcc**, a generator over a generator: 3.2 times the adapter chain, where clang makes it faster than the chain (0.57). gcc does not thread the two state switches through each other. The benchmark gate names this row (§9.2).
- **Code size** of `next` out of line: 0.9–2.4 times the hand-written one (`gcount_next` 103 bytes against 62 under gcc; `gflat_next` 132 against 150), and 3.5 times for the `map` wrapper under gcc (183 bytes against 52).
- **Allocations:** none in any workload but boxed recursion.

VERDICTS-95's `m1` put embedded frames at +10% to +40% with every function forced out of line. `m2` agrees for the out-of-line builds and shows the inlined case is at parity.

### 5.4 The other targets

| Concern | Answer |
| --- | --- |
| Zero allocation | By construction: the value is a struct. A box appears only where the source writes `Box.new` |
| `heap.Tlsf`, no libc | A generator calls no runtime symbol. A boxed one allocates through the global allocator like any `Box` |
| wasm32-wasi, emscripten | A `switch` and `goto` in one C function: no Asyncify, no `setjmp`, no computed goto |
| Readable C | State-machine C is the least readable C Yo emits. It stays inside `gen` bodies, with `#line`, a label per `yield` named by its position, and fields named after the locals |
| Debugging | A breakpoint in a `gen` body is a breakpoint in `next`; the locals that cross a `yield` are fields of `*g` |
| Frame size | The first version gives every crossing local its own field. Overlapping fields whose live ranges are disjoint is a later optimisation, shared with AFA |
| For-site fusion | Running the body as a plain loop with the consumer inlined at the `yield` is the model's "push" row. It gains nothing over an inlined `next` under clang and is needed only if the benchmarks miss. Not planned |

## 6. Verification

### 6.1 The contract form

Prior art, and what Yo keeps of it:

| System | Form | In Yo |
| --- | --- | --- |
| Dafny `iterator` | `yield ensures`: true at each yield. `yield requires`: owed by the caller before each `MoveNext`. `ensures`: true when the body ends. A ghost history `xs` per yield parameter | `yield ensures` becomes `yields`. `yield requires` is not needed (below). The history is stage 2 |
| Creusot | `produces(a, visited, b)` and `completed` relations on any iterator | Yo's `produced(xs)` for a verified `for` is already this. Stage 2 extends it to a generator |

**Stage 1, day one: every item satisfies a predicate.**

```yo ignore
// The per-item contract: every value the result yields satisfies the predicate.
evens :: (
  fn(
    n : i32,
    requires(n >= i32(0)),
    ensures(yields(g, v => ((v >= i32(0)) && (v < n) && ((v % i32(2)) == i32(0)))))
  ) -> (g : Impl(Iterator(Item := i32)))
)(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      invariant((i >= i32(0)) && ((i % i32(2)) == i32(0)));
      yield(i);
      i = (i + i32(2));
    });
  })
);

// The consumer may assume it for each item.
sum_below :: (fn(n : i32, requires(n >= i32(0)), ensures(r >= i64(0))) -> (r : i64))({
  mut(acc) := i64(0);
  for(evens(n), v => {
    invariant(acc >= i64(0));
    acc = (acc + i64(v));
  });
  acc
});
```

- `yields(g, v => P)` is a specification form, legal in an `ensures` whose labelled result `g` is an iterator. It means: every `g.next()` that returns `.Some(v)` satisfies `P`.
- **Where it is written:** on the function, because a caller verifies against the signature. A function's `Impl(Iterator(...))` result is one `gen` expression (G11), so the clause names that expression's `yield` sites.
- **What `P` may read:** `v`, and the function's parameters as they were at the call. A `&` parameter's referent is frozen while `g` lives, so its call-time value is its value. A `&mut` parameter is read as `old(...)`.
- **Producer:** at each `yield(e)`, the obligation `P[e/v]`. A `try` that yields an `.Err` (G14) is a yield site.
- **Consumer:** at the head of each iteration of `for(f(args), x => …)`, and in the `.Some(x)` arm of a `next`, assume `P[x/v]`.
- **Without a verify pragma:** the clause lowers to an `assert` at each `yield` site, as an `ensures` lowers to an assert at each exit.

**Why there is no `yield requires`.** Dafny needs it, with `reads` and `modifies`, because the caller and the iterator share a heap, and the caller may change what the iterator reads between two steps. In Yo the places a generator borrows are frozen for as long as it lives (G7), and nothing else can reach its locals. So across a `yield` the verifier's state for the body is unchanged, except for what an opaque call would also change: module-level `mut` places and shared cells, which are outside the subset today. The frame rule comes from ownership.

**Stage 2, later: the whole sequence.**

```yo ignore
// Stage 2: the whole sequence. `yielded()` is the ghost sequence of the items so far.
copy_of :: (
  fn(xs : &ArrayList(i32), ensures(seq_of(g) == seq_of(xs))) -> (g : Impl(Iterator(Item := i32)))
)(
  gen({ xs }() => {
    mut(i) := usize(0);
    while(i < xs.len(), {
      invariant(i <= xs.len(), yielded() == seq_take(seq_of(xs), i));
      decreases(xs.len() - i);
      yield(xs(i));
      i = (i + usize(1));
    });
  })
);
```

- `seq_of(g)` is the sequence a generator produces. It is a function of the generator's initial captures: a sync generator does no I/O and nothing interleaves with it.
- A clause that names `seq_of(g)` is assumed by a caller that may never run the generator to its end. So the body must be total: every loop in it needs `decreases`, as in a `lemma`. This is the rule SPEC_AND_PROOF's `r06` and `r17` are about. Stage 1 does not need it: a `yields` fact is used only at an item that was received.
- `produced(g)` in a consumer's `invariant` then works for a generator as it does for a list.

### 6.2 What the verifier needs, and the subset on day one

| Piece | Size (*Judgment*) |
| --- | --- |
| Walk a `gen` body as a function body whose entry state is the enclosing function's, with captures bound to its parameters | S–M |
| The `yield` rule: one obligation per `yields` clause; havoc what an opaque call havocs; nothing else | S |
| `for` over a call to a contracted generator function: a havoc loop with a leading `invariant`, and `P` assumed at its head | M: today a `for` over anything but a list variable is a subset error |
| The form checks: what `P` may read; `yields` on a result that is not a `gen` expression | S |
| The run-time lowering to asserts | S |

In the subset on day one:

- a function whose body is exactly one `gen` expression (a generator function), with `yields` clauses;
- `while` with invariants, `cond`, `match`, calls with contracts, and `try` (after E-1v) in its body;
- a `for` over a call to such a function, with a leading `invariant`.

Outside it on day one, each a `subset-error` or `outside-subset` and never a silent `ok`:

- `seq_of(g)`, `yielded()`, `produced(g)` (stage 2);
- a `gen` expression that is not a function's whole body;
- a `yields` clause on a hand-written iterator's result: the obligation falls on its `next`, which needs an invariant on `self`;
- a contract carried through an adapter or a `Dyn`;
- termination of the consumer's loop.

*Judgment:* the form is sound for partial correctness and the first tier is about one lane-week for lane E. A generator therefore enters the verifier with a contract on day one, which a handler clause could not.

## 7. LLM authorship

### 7.1 What exists

- I found no benchmark of models writing generators in a language they have not seen. VERDICTS-95 §2.7's sources apply: success in a low-resource language tracks how much of the idiom the model has seen.
- The idiom is as common as an idiom gets: `yield` in Python, JavaScript and C#, `sequence { yield(x) }` in Kotlin. A `gen` block is Rust's reserved spelling.
- *Judgment.* The keyword form steers a model the right way. Python, JavaScript and C# all teach that `yield` must be in the generator's own body and that delegation is a loop or `yield from`. A capability parameter teaches the opposite: a value is something you pass to a helper or capture in a closure, and both are errors here.

### 7.2 A pilot, run for this verdict

Six fresh agents (Haiku, Sonnet and Opus; one arm each), one attempt, no compiler, only `yo context` and a one-page guide. Three functions: `flatten`, `runs` (run-length groups) and `in_order` over an index-linked tree. Arm H writes iterators by hand. Arm K writes `gen` blocks, which run on v0.2.80 through a text prepass and an eager shim (`v97-probes/eval/`).

| Model | H: hand-written `Iterator` | K: `gen` |
| --- | --- | --- |
| Haiku | fails to parse (E0003: an ungrouped condition in a `cond` arm) | passes |
| Sonnet | passes | passes |
| Opus | passes | passes |
| Solution lines (no blanks or comments) | 86, 93, 88 | 49, 61, 59 |

- This is a smoke test of the harness with one sample per cell. It is not a rate. The six programs and their grades are in `v97-probes/eval/out/` and `pilot-results.txt`.
- What it does show: the harness works today, a generator solution is about 0.6 of the hand-written one in lines, and the one failure was a general syntax slip in the longer program. Shorter programs give a model fewer places to slip.
- What it cannot show: the eager shim checks neither G6, the box rule nor laziness. No K program borrowed a local across a `yield` or wrote a `yield` in a closure, and all three used the explicit stack for the tree, but the tasks did not push them to.

§9.3 designs the eval that would measure it.

## 8. std impact

Census of `origin/develop` `bab404f2e` (`v97-probes/census/iterators.py`): 72 `Iterator` impls, 33 of them in the prelude, 29 with a `DoubleEndedIterator` impl on the same type. (VERDICTS-95 counted 84 on an earlier commit.)

| Group | Count | Verdict | Reason |
| --- | --- | --- | --- |
| Ranges (`Range(T)`, `RangeInclusive(T)`) | 20 | stay | `DoubleEndedIterator`, `Copy`, 11-line bodies, and the hottest iterators in the language |
| `_ArrayIter`, `StringChars`, `StringBytes`, `StringCharIndices`, `StringLines`, `ArrayListIter`, `ArrayListIterPtr`, `DequeIter`, `IterRev` | 9 | stay | `DoubleEndedIterator` |
| Adapters (`IterMap` … `IterPeekable`, without `IterRev`) | 11 | stay | Named exported types, `Clone`/`Copy` derives, extra methods (`peek`). Written once |
| `IntoIterator` targets not counted above: owning `…Iter` and the `…Cursor` / `…CursorMut` types | 17 | stay | An impl must name its `IntoIter` type (§2.4). The cursors also need yielded references to be first-class |
| Raw-pointer iterators (`…IterPtr`) not counted above | 6 | stay | Unsafe-facing, pointer arithmetic |
| `HashMapKeys`, `HashMapValues`, `BTreeMapKeys`, `BTreeMapValues`, `BTreeMapRange`, `ArrayListChunks`, `ArrayListWindows`, `RegexMatchIter`, `ErrorChain` | 9 | candidates | Returned by a method, forward-only, no named-type contract. `RegexMatchIter.next` is 64 lines and is the clearest win |

- *Judgment.* 9 of 72, and none of the hot ones. The rest stay hand-written for `DoubleEndedIterator`, for a nameable type or for speed that is already at the floor.
- The compiler has no `Iterator` impl at all (VERDICTS-95).
- So the case for generators is not std. It is what users and models write: a tokenizer, a traversal, a paged reader, a combinatorial sequence. And it is each new std API that today would need a struct and an impl. The size of that gain is what the eval measures, and a weak result there is a reason not to adopt (§10).

## 9. The entry-condition package

Four pieces, all buildable before AFA lands, none touching the compiler.

### 9.1 The executable typing model and its corpus

In the shape of N0 (REFERENCES_AND_ORIGINS, "N0 as built"):

- **The corpus:** `tests/generators/corpus/<id>.yo`, plain files that `yo test` never runs, spelled in the syntax G-1 will land, with `tests/generators/corpus.tsv` giving each row its rule, its kind, the diagnostic expected once the rules land, and what today's compiler does with it. `scripts/generators-corpus.sh` has a `today` mode (every row parses) and a `target` mode (the verdict matches).
- **The model:** `tests/generators/model.yo`, written in Yo as `tests/origins/model.yo` is: a reference checker of G1–G14 over a toy language (bindings, borrows with origins, calls, `while`, `for`, `yield`, `gen` with a capture list, `Box`), a few hundred lines, that the corpus runs through. It accepts every positive control and rejects every negative row for the recorded rule.
- **Negative rows, at least these 33:**

| Rule | Rows |
| --- | --- |
| G1 | `gen` of a named closure; `gen` of a closure with a parameter; `gen` of a block |
| G2 | two `yield`s of different types; a `yield` that disagrees with the slot's `Item`; no `yield` and no expected type |
| G3 | `return(v)` with a value; a non-unit tail; `x := yield(v)` used as a value |
| G4 | `yield` outside any `gen`; in a closure inside the body (`xs.for_each(x => yield(x))`); in a `fn` literal inside the body |
| G5 | a helper function that calls `yield` |
| G6 | `for(&local, …)` with a `yield` in the body; `r := &mut local` used after a `yield`; `for(&by_value_capture, …)` with a `yield`; a sub-generator that captures `&local`, walked with a `yield`; a cursor over a local held across a `yield`; a borrow of a module-level place across a `yield` |
| G7 | returning a generator that captures `&local`; a write to a place a live generator borrows; a borrowing generator at `io.spawn`; one in an `Rc` |
| G8 | use after move; `g.clone()` |
| G11 | two generators in two `cond` arms at one slot; a struct field typed `Impl(Iterator(...))` |
| G12 | direct recursion without a box; mutual recursion through two generator functions |
| G13 | `io.await` in a `gen` body |
| G14 | `try` with a non-`Result` item; `try` on an `Option`; an error type with no `From` |

- **Positive controls, at least these 16:** a capture by value; a `&` capture used across a `yield`; a `&mut` capture written across a `yield`; a re-borrow of a local after each `yield`; a consumed local (`for(local, …)`); an index walk; a nested `for` over a captured list; delegation; boxed recursion; an explicit stack; a move before the first `next`; a move between two `next` calls; a drop while suspended with an owned local; `Box(Dyn(...))` at a slot; a generator as the hidden iterator of a `for` in an `io.async` body with an `await` in the loop; `try` with a `Result` item.

*Gate:* the model accepts all positives and rejects all negatives; every finding about a rule interaction is recorded in the plan, as N0's were.

### 9.2 The benchmarks

- **Now:** `m2_gen.c` moves to `scripts/bench/models/`, extended with the drops a compiler would emit, and its table goes into the plan.
- **With G-1:** `scripts/bench/generators.yo` and `scripts/bench-generators.sh`, each workload of §5.3 written twice, as a hand-written `Iterator` and as a `gen` block. Measured as AFA-0 measures: `perf stat -e instructions:u` at N and at 0, the difference over N; allocations counted; `sizeof` of each frame; `nm --size-sort` on `next`. Built with clang and with gcc at `-O2`.

| Row | Gate |
| --- | --- |
| W1, W3, W4, W5 (stack as a local), W6: instructions per item | ≤ 1.25 of the hand-written iterator, both compilers |
| W2 (a generator over a generator), W7 (create, take 3, drop) | ≤ 1.5 under clang; recorded under gcc, with W2 investigated if it stays above 2 |
| Allocations per item, every row but boxed recursion | 0 |
| Frame size, W1, W3, W4 | ≤ the hand-written struct plus one word |
| Boxed recursion | recorded, not gated: the docs state the cost |

### 9.3 The authorship eval

- **Arms.** H: hand-written `Iterator`. K: `gen`. Each arm gets a one-page guide of the same length with one worked example of the same task (`v97-probes/eval/arm_H.md`, `arm_K.md`).
- **Tasks, eight.** `flatten`; `runs`; `in_order` over an index-linked tree; a tokenizer whose item is `Result(Token, LexError)` (`try`); **owned source** (split an owned `String` and yield its pieces: built to meet G6); `chunks` with a partial last chunk; **merge** of two sorted sources (the consumer steps two iterators by `next`); an unbounded sequence consumed through `take`.
- **Models and samples.** At least three model tiers, ten samples per model, arm and task.
- **Protocol.** One attempt from the guide and `yo context`. Then up to three repair rounds, each given the compiler's diagnostics.
- **Measures.** First-attempt pass (parse, check, the task's tests); rounds to pass; solution lines; diagnostics by code.
- **Stage E-a, on a released compiler, before any compiler work.** Arm K runs through `prepass.py` and the eager shim `gen_shim.yo`. The harness and both reference solutions are in `v97-probes/eval/` and produce identical output. It covers `flatten`, `runs`, `in_order`, `chunks` and, once `try` has shipped, the tokenizer. It cannot check G6, the box rule or laziness.
- **Stage E-b, on the G-1 branch build.** All eight tasks with the real rules. This stage decides.

| Result of E-b | Reading |
| --- | --- |
| K's pooled first-attempt pass rate is at least 10 points above H's, and its repair rounds are no higher | the authorship gain is real |
| The owned-source task: more than 25% of first attempts fail on G6, and fewer than 80% of those are repaired in one round | the value form is wrong (see "what would change my mind", 1) |
| K is within 10 points of H | no authorship case; the decision rests on the benchmarks and on demand |

*Judgment on the thresholds:* they are mine and are for the maintainer to move before the eval runs, not after.

### 9.4 The contract form

§6 is the specification. The package adds fixtures, written now as plain files and joined to `tests/spec` with G-3:

| Fixture | Expected |
| --- | --- |
| `evens` with its `yields` clause | proves |
| `sum_below`, which relies on it | proves |
| a generator that yields `i + i32(1)` under the same clause | refuted, with the item as the counter-example |
| a `try` that yields an `.Err` the clause forbids | refuted at the `try` |
| a clause that reads a `&mut` parameter's referent without `old` | a form error |
| a `yields` clause on a function that returns a hand-written iterator | `subset-error`, not `ok` |
| the clause in `runtime` mode with a violating generator | the assert fires at the `yield` |
| a caller that uses `seq_of(g)` of a generator whose loop has no `decreases` (stage 2) | a form error |

## 10. Staging

Nothing below changes the compiler before the decision. Releases assume AFA-7 and E-5 at v0.2.86.

| PR | Release | Seed | Content | Size |
| --- | --- | --- | --- | --- |
| **G-0a** | now | no | The plan (`plans/backlog/GENERATORS.md`); the findings of §12 filed; §13's census script | S |
| **G-0b** | any time | no | Delete `std/async`'s `yield`; sweep `tests/`, `docs/` and the pack to `yield_now` | S, mechanical |
| **G-0c** | v0.2.83–87, filler | no | The model and corpus (§9.1); the C model checked in (§9.2); eval stage E-a (§9.3); the contract fixtures (§9.4) | M |
| **G-0d** | before G-1 | no | Fix the two blockers of §12: an `Impl(Iterator(Item := T))` result and `Box(Dyn(Iterator(Item := T)))` | S–M each |
| **The decision** | v0.2.88 | — | The maintainer, on G-0c's results. E-b needs a branch build of G-1, so G-1 is written as a draft PR before the decision and merged after it | — |
| **G-1** | v0.2.88–89 | A | `gen` and `yield` reserved; G1–G11 and G13; the lowering on AFA's frame code; the drop walk; the diagnostics; `tests/generators.test.yo`; the corpus in `target` mode | L |
| **G-2** | v0.2.89 | A | G12 with its `yo fix` repair; `Box(I) <: Iterator`; the benchmarks and their gate; ASan suites | M |
| **G-3** | v0.2.89–90 | A | G14 (`try`); G15 stage 1 in the verifier and the run-time asserts (lane E) | M |
| **G-4** | v0.2.90 | B | std converts its candidates (§8); docs in both languages; the pack; `yo explain` for the new codes | M |
| **G-5** | on demand | A, B | Stage 2 contracts (`seq_of`, `yielded`, `produced`) | M–L |
| **G-6** | on demand | A, B | Async generators; leaf-direct recursion; overlapped frame fields | L each |

- **Seed gating.** G-1 adds two builtin names and no prelude text, so it needs no seed. std may write `gen` one release after the compiler has it (G-4).
- **Size.** G-1 to G-4 are 5–7 lane-weeks (*Judgment*).
- **Before the decision:** G-0a to G-0d. They are documents, a model, an eval on a shim, a rename that stands on its own, and two bug fixes.

**What would make me recommend not adopting:**

1. The model finds a negative row the rules cannot reject without a rule this document does not have.
2. The compiler's output misses the benchmark gate after one repair round, or a non-recursive generator allocates.
3. E-b shows no authorship gain, or shows G6 failing as the table of §9.3 describes.
4. AFA lands in a shape the lowering cannot share, so that generators bring a second state-machine lowering.
5. At v0.2.88 no program asks for them: std's candidates are 9, the compiler has none, and if the example repositories have none either, the feature has no user and should wait for one.

## 11. Ranked alternatives

| Rank | Design | Weight | One-line reason (*Judgment*) |
| --- | --- | --- | --- |
| 1 | **K: a `gen` block with a lexical `yield`; a movable value that implements `Iterator`** | 70% | The smallest change that produces the thing std's iterators already are |
| 2 | C-block: the same with `(out : Yield(T)) =>` | 12% | The same semantics plus a token that cannot be passed |
| 3 | C-fn: generator functions marked by a `Yield(T)` parameter, `generator(f, args)` | 8% | A new kind of function, and delegation by call is the unboxed cycle |
| 4 | The place form: a cold value started in the consumer's frame, borrows across a `yield` legal | 7% | AFA's invariant kept literally, at the price of a started generator not being an `Iterator` and every adapter needing a twin |
| 5 | A function is a generator because its body contains `yield` | 2% | The body changes the function's kind with nothing in the signature |
| 6 | Push only: the body calls the consumer | 1% | No `next`, so no `zip`, no `peekable`, no manual stepping |

Rejected, one line each:

| Alternative | Reason |
| --- | --- |
| Rust `gen` blocks (RFC 3513) | Not rejected: the model. Unit completion, no resume value, no borrow across a `yield`, `?` yields the error and stops, delegation by `for`. Yo adds the contract, the static cycle error with a box repair, and needs no `Pin` story because `Future` and `Iterator` were never unified |
| Rust's `Coroutine` trait | Resume arguments, a return type and `Pin`: the coroutine the scope excludes |
| C# iterators | A heap object per call, a re-enumerable `IEnumerable` beside the enumerator, failure by exception at `MoveNext` |
| Python generators | Heap frames, `send` / `throw` / `close`, a return value through `StopIteration`: four protocols where one is wanted |
| JavaScript generators | Python's, plus `return()` and `throw()` on the object |
| Kotlin `sequence { }` | `yield` is a method on an implicit receiver in a restricted-suspension scope, over a heap continuation: the capability form with the capability hidden |
| Go range-over-func | Push: `yield` returns a `bool` the author must test after every call, and a pull needs `iter.Pull` on a coroutine |
| C++20 coroutines, `std::generator` | A heap frame unless the optimiser elides it, and a promise-type protocol. Its `elements_of` is the leaf-direct recursion kept as G-6 |
| Effekt and Koka handlers | General handlers; excluded by the scope, and outside the verifier |
| Stackful coroutines (Lua, OCaml 5 fibers, Boost.Context) | Assembly per target, a stack to size, no portable wasm; VERDICTS-95 §2.4 |
| Internal iteration only (`for_each` with a closure returning `ControlFlow`) | Expressible today; it is push, and an early exit must be threaded by hand through every level |
| A capability passed to helper functions (CAPABILITIES_AND_HANDLERS T2) | Suspendable functions and, at the next step, suspendable closures through generic functions (H-6) |
| A completion value (`Generator(Item, Return)`) | A second consumer protocol beside `Iterator` |
| A `yield_all` / `yield from` form | Sugar for one line; add it only on eval evidence |
| An explicit item type argument, `gen(i32, () => …)` | The slot or the first `yield` already fixes it, and a literal is already typed |
| A library macro that writes the state machine | Macros are gated and leaving; liveness and drops need the compiler |
| Iterating in a thread or a task with a channel | 580 ns per item (VERDICTS-95 `g01b`) |

## 12. Found while probing (v0.2.80; to be filed by the coordinator, after a check on develop)

| # | Finding | Probe | Severity (*Judgment*) |
| --- | --- | --- | --- |
| 1 | A function result typed `Impl(Iterator(Item := i32))`: `for` over it is E0610 ("No method `into_iter` on `Impl(Iterator)`"); `it.next()` passes `yo check` and the emitted C initialises one `Option` struct from another | `p01_impl_iterator_result.yo`, `p01b_impl_iterator_next.yo` | S2; blocks G-1 |
| 2 | `Box(Dyn(Iterator(Item := i32)))`: passes `yo check`; the `Dyn` thunk for `next` casts a struct in the emitted C | `p01d_dyn_iterator.yo` | S2; blocks G-2 |
| 3 | A generic `F` bounded by `FnOnce(g : &mut ArrayList(T))` with `T` a `comptime` parameter: passes `yo check`; the C passes a pointer to the wrong struct | `p02a_generic_fnonce_sink.yo` | S2 |
| 4 | The same callback as an `Impl(FnOnce(...))` parameter: E0610, no method `new` on `ArrayList(T)` | `p02b_comptime_t_impl_fnonce.yo` | S3 |
| 5 | `std/async`'s `yield` and `std/async/waker`'s `yield_now` are one function under two names | — | an alias; G-0b |

`p01c_generic_param.yo` is the positive control: a named iterator type through a generic `where(I <: Iterator(Item := i32))` consumer and through `map` and `take` compiles and runs.

## 13. Measuring the cost of colouring

The coordinator asked for a way to make "the bridging duplication keeps growing in std" measurable. Proposed: three counts, taken by one script on every release, with the trigger stated in advance.

A **colour twin** is one higher-order operation that std exports in more than one colour.

| Count | Definition | Today (`bab404f2e`) |
| --- | --- | --- |
| **T_sa**: sync/async combinator twins | names defined both in the blanket impls over `Iterator` and over `Stream` | 7 of 25 `Iterator` combinators (`collect`, `filter`, `filter_map`, `for_each`, `map`, `skip`, `take`); 201 lines on the two sides |
| **T_f**: fallible twins | a name whose callback returns a `Result`, beside a sibling whose callback does not (`try_fold` beside `fold`) | 0 |
| **T_m**: module twins | a module that exists under `std/sync` and `std/async` with the same exported type | 2 (`channel`, `mutex`); 2,101 lines |
| **B**: bridge sites in user code | written-out stream loops (`io.await(s.next(io), io)` in a `while`) in `src/`, `tests/` and the example repositories | `src/` 0, `std/` 13, `tests/` 24 |

- `v97-probes/census/colour_twins.py` is the prototype. It finds T_sa by name and guesses T_f from `try_` and `_exn` prefixes; three of its hits today are non-blocking lock variants, not colours, which is why the definition above is by the callback's result type. The real script should read signatures from `yo context`'s index, not from source text.
- **Baseline:** taken at the first release that has both E-3 and AFA-7, because E-3 deletes the `_exn` twins and AFA changes `Stream`.
- **Trigger (*Judgment*):** reopen the scope decision if, within six releases of the baseline, T_sa + T_f more than doubles, or the twin lines outside the two module pairs pass 1,500, or B in the example repositories grows in three consecutive releases.
- **What generators do to these numbers.** They do not remove a twin. They make a twin cheap: an adapter written as a generator is a five-line body instead of a struct and an impl. So lines per twin should fall after G-4, and if they do not, that is evidence too.

## Sources

- Rust RFC 3513, "gen blocks" (rust-lang.github.io/rfcs/3513-gen-blocks.html), read 2026-11-28: unit completion, no resume argument, "`gen` blocks cannot hold references across `yield` points", `?` yields the converted residual and stops, delegation by a `for` loop.
- The Dafny Reference Manual, "Iterator types": `yield requires`, `yield ensures`, the history fields, `MoveNext` and `Valid()`.
- Denis and Jourdan, "Specifying and Verifying Higher-order Rust Iterators" (TACAS 2023): Creusot's `produces` and `completed`.
- The C++23 `std::generator` and `std::ranges::elements_of` (P2502), for recursive delegation.
- Go 1.23 release notes and the `iter` package documentation, for range-over-func and `iter.Pull`.
- Kotlin's `sequence` and `SequenceScope` documentation.
- VERDICTS-95 §2.4 and §2.7 for the compilation routes and the low-resource authorship sources.

The Rust RFC and the Dafny manual were fetched for this verdict; the rest are cited from prior knowledge and VERDICTS-95.

## Maintainer summary

Generators are designed and ready for their entry condition; nothing is adopted. A generator is `gen({ captures }() => body)` with `yield(v)` in the body, and a function returns one as `Impl(Iterator(Item := T))`. Its value is a plain movable struct that implements `Iterator`, so `for`, every adapter and `next` work unchanged and no new colour appears; the price is one rule, that a borrow of the body's own local may not be live across a `yield`, which is the rule hand-written iterators and Rust's `gen` blocks already have. The coordinator's capability sketch is not recommended: a `Yield(T)` value that cannot be passed to anything is a keyword with extra spelling. Async's `yield(io)` becomes `yield_now(io)`, a name std already exports. There is no resume value and no completion value; a fallible generator has `Result` items and `try` yields the error and stops. The lowering is one struct and one `next` on AFA's frame code, with no allocation; in a C model it costs 0.7 to 1.3 times a hand-written iterator when inlined, and a recursive generator is 35 to 55 times slower than an explicit stack, so the explicit stack inside one generator is the idiom. The contract is `ensures(yields(g, v => P))`, proved at each `yield` and assumed at each item. std would convert 9 of its 72 iterators, so the case rests on user code and on the authorship eval: a six-program pilot passed 3 of 3 with `gen` against 2 of 3 by hand at 0.6 of the lines, which proves the harness and not a rate. Before AFA lands the work is a model with a negative corpus, the benchmark model, the eval on a shim, the contract fixtures, the `yield_now` rename and two prerequisite bug fixes found while probing; after it, four PRs over v0.2.88 to v0.2.90 and 5 to 7 lane-weeks.
