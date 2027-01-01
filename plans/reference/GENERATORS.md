# Generators: a `gen` block that `yield`s, a movable value that implements `Iterator`

> **Landed; moved from `backlog/` on 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`).** G-1 to G-4 are built (v0.2.87 to v0.2.91) and this is the design of `gen`. Open, with no release: G-5 (the stage-2 contracts `seq_of`, `yielded`, `produced`) and G-6 (leaf-direct recursion), both on demand; §8's exception (five stable iterators stay hand-written); Q2, Q3, Q8 and Q11; and the rows `scripts/generators-corpus.sh` defers, of which the `agen-*` rows wait for [`ASYNC_GENERATORS`](../backlog/ASYNC_GENERATORS.md) AG-1. Since [`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) K0 (v0.2.92) no command proves §7's clauses (G15b): CI's internal tests judge them with Z3 until K4, and builds prove again at K6. The run-time checks stay.

**Status: ADOPTED 2026-12-08 (VERDICTS-100); G-1 built in v0.2.87: G-1a the suspension-kind parameter, G-1b `gen` and `yield` (the body rules, E0941–E0946, the frame on AFA's step code); G-1's Generation B in v0.2.88 (the `IoVTable` entry is `yield_now`). Both gates passed on G-1's own build: §9.2's table in repair round 1′ (`89cf3ebe2`, VERDICTS-109) and §9.3's gate run in round 0. G7's origin built in v0.2.90, for an opaque result at a call and for a generator where it is written (§2, "As built"). §9.3's scope run ran on the v0.2.89 release on 2026-12-16 (§9.7). G-4 built in v0.2.90 (branch `v0290/g4`; §8 "As built"): std's four converted, the user page, the pack and `yo explain`. G-2's borrowing recursive generator built in v0.2.91 on N2d's `Box` half (B1: a box carries exactly its payload's origins; §4 "As built"). Open: the rows `scripts/generators-corpus.sh` defers to named docs.** Design ready (VERDICTS-97, 2026-11-28); the question is [`issues/questions/2026-11-28-generators-on-frames.md`](../../issues/questions/2026-11-28-generators-on-frames.md). Designed by VERDICTS-97 (Fable 5.2) at the maintainer's request ("Can we start designing the generator now assuming the ERRORS_AS_VALUES.md will be already implemented?"); the maintainer approved landing it as the plan of record on 2026-11-28. The decision was taken at v0.2.86 on conditions 1, 4 and 5; conditions 2 and 3 are G-1's merge gates. Audited 2026-11-28 ([#2145](https://github.com/shd101wyy/Yo/issues/2145)): the corrections are folded into §2 (G2, G7, G11), §7, §8, §9.1 and §10, and what stays open is under §11, "Found by the 2026-11-28 audit". The coroutine audit ([#2215](https://github.com/shd101wyy/Yo/issues/2215), 2026-12-01) changed G7 (`Sync`), G9, §6 ("The general body", item 4; the mid-loop `return`), §9.5's counts and §10; its record is COROUTINES.md, "Audit #2215".

**Amended 2026-12-10 ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md), adopted by the maintainer):** `gen` and `coro` stay two heads of one suspendable body, and the user docs and the pack teach them as one concept (§10, §11). Nothing in G-1b changes.

The fact base is `origin/develop` `bab404f2e` and the released v0.2.80. The reasoning, the measurements and the ranked alternatives are in the coordinator's `VERDICTS-97.md`; its probes, C model, census scripts and eval harness are the `v97-probes/` directory beside it. *Judgment* marks an assessment.

This plan assumes the world its prerequisites build: [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) through E-5 (`try`, no `ctl`, no `unwind`), [`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md) through AFA-7 (frames, static `Impl(Trait)` slots, no cell fallback), and [`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) O1–O10 with [`BORROW_CHECKER_COMPLETENESS`](../backlog/BORROW_CHECKER_COMPLETENESS.md) P4.

Related: [`CAPABILITIES_AND_HANDLERS`](../archive/CAPABILITIES_AND_HANDLERS.md) §5 (the record this started from), [`ASYNC_ITERATION_STREAM`](ASYNC_ITERATION_STREAM.md) (`Stream`), [`SPEC_AND_PROOF`](SPEC_AND_PROOF.md) and [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) (the contract form of §7), [`POST_VBD_PLAN`](../archive/POST_VBD_PLAN.md) (lanes and the release map).

## 0. Scope

**Yo's handlers are lexical ([`LEXICAL_HANDLERS`](../backlog/LEXICAL_HANDLERS.md)): a trait value passed by argument, and a `gen` or `coro` body stepped by its holder. No continuation is a value apart from the coroutine itself, and no function is suspendable because of a parameter.** This replaces the position of 2026-11-28 ("Generators plus explicit capabilities are Yo's complete answer. Yo will not add algebraic effects or general handlers."); the maintainer decided the replacement on 2026-12-05 (LEXICAL_HANDLERS M7).

- **The accepted cost** is the absence of effect polymorphism ("colouring"): the sync, async and fallible variants of a combinator are written separately.
- **What would reopen it:** that bridging duplication keeps growing in std after E-3 and AFA. §12 makes it measurable.
- **What this means for the design.** No continuation is a value. In a `gen` body `yield` takes no value back (its resume type is `unit`; a `coro` body's `yield` evaluates to the resume argument, [`COROUTINES`](COROUTINES.md)). No function is suspendable because of a parameter. A sync generator is an `Iterator` and an async one would be a `Stream`, so generators add no colour of their own.

## 1. The design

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
});
export(main);
```

- **`gen(closure)`** is an expression. The closure is a literal with no parameters; its captures follow the closure rules (an implicit capture is by value, a capture list is exhaustive). Creating a generator runs none of its body and allocates nothing.
- **`yield(v)`** is a statement of the `gen` body. It hands `v` to the consumer and suspends; the next `next()` continues after it.
- **The value** is an anonymous, move-only type that implements `Iterator(Item := T)`. A function returns it as `Impl(Iterator(Item := T))`. `for`, every adapter, `next`, a `where(I <: Iterator(Item := T))` bound and `Box(Dyn(Iterator(Item := T)))` accept it as they accept a hand-written iterator.
- **There is no capability.** A `Yield(T)` value could not be passed to a function, captured or stored, because only the `gen` body suspends; a value with one legal use is a keyword with extra spelling (VERDICTS-97 §1.1).
- **There is no resume value and no completion value.** The body's type is `unit`; `return()` ends the generator.
- **The name.** `gen` and `yield` become reserved builtin names. The task's cooperative yield is `yield_now(io)`, which `std/async/waker.yo` already exports with the same body as `std/async`'s `yield` (§10, G-0b).

**A generator is a value, not a place.** [`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md) makes a started future a place, which works because `Future` has no method a user can call. `Iterator.next` is called by the user and every adapter holds its source by value, so a suspended generator must be a value. Its invariant:

> A generator suspended at a `yield` points only outward. It moves by memcpy like any value. While a `next` call runs, it is borrowed `&mut` and cannot move.

That is O5 applied to a struct the compiler writes: no `Pin`, no immovable type, no new kind of place. It costs rule G6 below.

## 2. The rules

| Rule | Statement |
| --- | --- |
| **G1, form** | `gen(c)`: `c` is a closure literal with no parameters. Each `gen` expression has its own anonymous type `G` |
| **G2, type** | `G <: Iterator(Item := T)`. `T` comes from the expected type when the slot gives one, otherwise from the first `yield`; every `yield(e)` checks `e : T`. `yield(&mut place)` asks for a place that may be written, as `y := &mut place` does (E0908 behind a `&`, E0919 behind an `Rc`), and its element accesses are `index_mut` (added 2026-12-26). Every origin `T` names is one `G` carries (G7): an item may not name a place inside the body, so `yield(&local)`, `yield(&capture.field)` of a by-value capture and `yield(x)` from `for(&local, x => …)` are errors. G6 is a liveness rule and does not catch them (the borrow's last use in the body is the `yield`). A yielded `&mut` keeps its origin live in the consumer, so the place the generator walks is not reached any other way meanwhile. Two items may be held at once: the item's origin is the walked place's and not `next`'s receiver's, and the body is what may not hand out one place twice (E0911 there; until 2026-12-28 the consumer's second `next()` was refused instead) |
| **G3, body** | The body has type `unit`. `return()` ends the generator; `return(v)` with a value is an error. `yield(e)` has type `unit` |
| **G4, placement** | `yield` is legal only lexically inside a `gen` body and belongs to the innermost one. The body's `while`, `for`, `cond`, `match` and blocks are part of it; a nested closure or `fn` literal is another body |
| **G5, only the body suspends** | A function the body calls cannot yield for it. A callee returns a generator and the body walks it |
| **G6, no self-reference** | A borrow whose origin is the body's own local, or a by-value capture, may not be live across a `yield`. A borrow whose origin is outside the generator may. A borrow of a module-level place may not be live across a `yield` (decision 18 rule 3, as for a call) |
| **G7, origins** | `G` carries the origins of its borrowing captures by the rules of a borrowing **future** (O4, O8, "As built"), not a closure's: for a `{ xs }` capture of a reference parameter the two differ today, and §1's `flatten` is that shape (§11, the 2026-11-28 audit). A binding freezes those places until the generator's last use, returning one whose origin names a local is E0912, a reference parameter's origin forwards by substitution. `G` is `Escapable` iff it has no origin. `G` is `Send` iff its captures and the locals that live across a `yield` are, **and its body reaches no non-`Send` global, judged as a closure's is (D1: `function_reaches_non_send_global` over the body)**. `G` is a struct the compiler writes, and judged by its fields alone it is `Send` whatever its body does between two yields; that was `issues/fixed/function-values-bypass-the-d1-reach-walk.md` for closures. `G` is `Sync` iff its captures and the locals live across a `yield` are, by the same judgment as `Send` with the marker swapped, D1 walk included; `R`, `Y`, `T` do not enter (COROUTINES audit #2215, ruling 7) |
| **G8, value** | `G` is move-only with drop glue. It may be moved before its first `next`, between two `next` calls and after it has finished. It is not `Clone` |
| **G9, drop** | A capture is a frame slot initialised at state 0. Dropping a generator suspended at state k drops exactly the slots — captures and crossing locals alike — that are initialised and not moved out at k, in reverse order of initialisation; that set is kept by a flag per drop-bearing slot, AFA's `__yo_mv_` flags set at init, cleared at a store and set at a move or a scope-end drop (VERDICTS-100), not by a per-state table. An unstarted generator drops its captures. Every exit (the body's end, `return`, a failed `try`) drops what is still owned before it sets the finished state; a finished generator drops nothing (COROUTINES audit #2215, ruling 3) |
| **G10, fused** | After the body ends, `next` returns `.None` every time |
| **G11, one type per slot** | `Impl(Iterator(Item := T))` is static dispatch: two generators at one slot is an error whose help names `Box(Dyn(Iterator(Item := T)))`, a struct field cannot be typed `Impl(Iterator(...))`, and, as for a future (ALLOCATION_FREE_ASYNC §2's fourth rejection), a `Dyn` trait method, a bare `fn` type or a function-pointer type cannot have the result `Impl(Iterator(...))`: a caller has no concrete type behind it. An `Impl(Fn(...) -> Impl(Iterator(...)))` parameter stays generic. Inside another type, `-> Option(Impl(Iterator(...)))` or a parameter of such a type, it is E0644 for every `Impl(...)` (v0.2.97, DECISIONS `GENERATORS.impl-whole-type`) |
| **G12, no cycle** | A generator whose frame would contain itself, directly or through other generators, is an error at the use that closes the cycle. The repair is a box (§4) |
| **G13, no await** | `io.await` lexically inside a no-parameter `gen` body is an error. A body that awaits is the one-parameter form of [`ASYNC_GENERATORS`](../backlog/ASYNC_GENERATORS.md), which G-1b rejects under G1 until AG-1 |
| **G14, `try`** | `try(e)` in a `gen` body is legal iff `T` is `Result(U, E)` and the error converts through `From`. On `.Err(x)` it yields `.Err(From.from(x))` and ends the generator (§5) |
| **G15, contract** | `yields(g, v => P)` in the `ensures` of the function that returns `g` (§7) |

**As built (G7 at a call, v0.2.90, `v0290/gen-loan`).** An opaque value result (`Impl(...)` bound to neither a `Fn` trait nor `Future`), itself or inside the result type (`-> Option(Impl(Iterator(...)))`), of a function that takes a reference parameter carries the elided origin, every reference parameter (Q4), read from the signature and never from the body (`note_opaque_result_origins`). The binding that receives the call freezes every place the call lent (E0911, `&mut` exclusively and `&` read-only, to the binding's last use), returning one that borrows a local is E0912, and spawning one is E0909 (`tests/generators/corpus/`: `gen-returns-borrow-of-local`, `gen-borrowed-place-written`, `gen-borrowing-at-spawn`, `coro-item-place-written-while-live`; [`issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md`](../../issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md)).

**As built (G7 where a generator is written, v0.2.90, `v0290/gen-capture`).** The value a `gen` or `coro` makes has, as its origin, the places its closure's captures borrow: a `{ &mut xs }` or `{ &s.items }` entry, what a captured reference binding refers to (`{ b }`), and a borrow a captured value holds, each in its entry's mode (`capture_borrow_origin`). Its type carries the elided origin argument whenever the capture struct records such a borrow. So `g := gen({ &mut xs }() => …)` freezes `xs` until `g`'s last use (E0911), returning a generator that borrows a local is E0912, and the generator is not `Escapable` (E0909 in a box, an `Rc` or a spawned future; `gen-borrowing-in-rc`). A sub-generator that borrows a body's local is a borrow across a `yield` (E0942, `gen-sub-generator-borrows-local`). Its drop is the compiler's and reads through no capture, so a binding's loans end at its last use unless a value the frame owns has a drop that uses them (O-4, `note_gen_drop_uses_roots`) ([`issues/fixed/2026-12-15-a-local-generator-does-not-freeze-the-places-its-capture-list-borrows.md`](../../issues/fixed/2026-12-15-a-local-generator-does-not-freeze-the-places-its-capture-list-borrows.md)). Both halves follow option A of [the question](../../issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md), whose every row now holds.

What G6 rejects, and the two repairs:

```yo ignore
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

A captured reference points outside the generator and is free across a `yield`:

```yo ignore
flatten :: (fn(rows : &ArrayList(ArrayList(i32))) -> Impl(Iterator(Item := i32)))(
  gen({ rows }() => {
    for(rows, row => {
      for(row, x => {
        yield(x.*);
      });
    });
  })
);
```

**Against the rest of the language:**

- `for` keeps its parse-time desugaring: a generator is an iterator, and the blanket `into_iter` makes it a source. [`issues/blanket-into-iter-is-not-an-intoiterator-impl.md`](../../issues/blanket-into-iter-is-not-an-intoiterator-impl.md) applies to it as to any iterator.
- A generator is never a `DoubleEndedIterator`.
- An `IntoIterator` impl names its `IntoIter` type, and a generator's type has no name (§11, Q3).
- A `gen` expression in a compile-time context is an error on day one (§11, Q7).

### Diagnostics

The texts are drafts; codes are assigned in G-1 and the cli goldens record the final wording.

```text
error: `yield` outside a `gen` body

error: this `yield` is inside a closure, not in the `gen` body
  help: a closure is its own body; walk the values instead: for(xs, x => yield(x))

error: `parts` is borrowed across this `yield`
  help: a suspended generator is a value that can move, so it cannot hold a borrow of its own
        local. Consume it (for(parts, p => ...)), walk positions (for(parts.indices(), i => ...)),
        or capture it by reference from outside the generator

error: this `yield` has type `i64`; the generator's item is `i32`

error: the generator of `walk` contains itself (walk -> walk)
  help: box the recursive use: for(Box.new(walk(t, n.left)), v => yield(v))

error: two different generators flow into one `Impl(Iterator(Item := i32))` slot
  help: a slot holds one type; use Box(Dyn(Iterator(Item := i32))) to hold either

error: `io.await` in a `gen` body
  help: a generator cannot await; await first and walk the result, or implement `Stream`

error: `try` in a `gen` body whose item is `i32`
  help: `try` yields the error and ends the generator, so the item must be a `Result`;
        match on the value instead
```

## 3. Why this shape

One paragraph each; VERDICTS-97 has the argument and the alternatives.

- **A block, not a kind of function.** `gen` is `io.async(closure)` without the capability. Functions stay functions, and the signature `-> Impl(Iterator(Item := T))` says what a caller gets.
- **A value, not a place.** The 72 iterators in std are values that move while started, and every adapter holds one by value. The place form (a cold value started in the consumer's frame, with borrows across a `yield` legal) would make a started generator something that is not an `Iterator`, and every adapter would need a twin: a new colour.
- **Rust's choices, reached from Yo's rules.** RFC 3513's `gen` blocks have a unit completion, no resume argument, no borrow across a `yield`, `?` that yields the error and stops, and delegation by a `for` loop. The RFC itself calls the borrow limit "a severe and surprising limitation" and leaves it open; §9.3's owned-source row is Yo's answer to it. Yo adds the contract (§7) and the static cycle error with its box repair (§4).

## 4. Recursion and nesting

Nesting is free: a `for` over another generator keeps it in a hidden local, which is a field of the frame, so the child's struct is embedded in the parent's.

```yo ignore
header_then_rows :: (fn(rows : &ArrayList(ArrayList(i32))) -> Impl(Iterator(Item := i32)))(
  gen({ rows }() => {
    yield(i32(rows.len()));
    for(flatten(rows), v => yield(v));
  })
);
```

Recursion cannot embed (G12). The box is written, and `yo fix` can write it:

```yo ignore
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
```

- `Box(G)` is enough for recursion: the box is static, because the recursive call's type is the function's own result type. std gains one forwarding impl, `Box(I) <: Iterator` when `I <: Iterator`.
- **As built (G-2, v0.2.88).** Inside its own `gen` body a recursive call has the generator's type, made at the first such call and kept once the body is evaluated (`recursive_gen_result`); E0944 carries the box as a `yo fix` repair. The prelude's `Box(I) <: Iterator` takes `I : ?Sized`, so a `Box(Dyn(Iterator(Item := T)))` is a `for` source too. **A generator that borrows is boxed the same way (v0.2.91):** `walk` above captures `t : &Tree`, so its generator carries an origin (G7), and since B1 `Box(T)` carries exactly `T`'s origins (REFERENCES_AND_ORIGINS O4 row 4, decision `N2d-box`), so the box holds the borrow of `t` and E0944 offers the repair for it as for any generator ([`issues/fixed/2026-12-12-a-recursive-generator-that-borrows-cannot-be-boxed.md`](../../issues/fixed/2026-12-12-a-recursive-generator-that-borrows-cannot-be-boxed.md); `tests/generators.test.yo`'s `in_order`, `tests/cli-cases/fix-boxes-a-recursive-generator-that-borrows`). Before it, a boxed recursion shared its source by `Rc` (`walk(t : Rc(Tree), at : i32)`, each level `Rc.clone(&t)`), and the repair was offered only for a generator that carried no origin. `dyn(Box.new(g))` over such a generator stays E0909: `Dyn(Trait)` is `Dyn(Trait, ∅)`. Measured on W8 (§9.2, a boxed walk over a shared tree against W5's explicit stack): 21.6 times the instructions per item under gcc, 12.7 under clang, two allocations per item.
- **A recursive call consumed inside one step needs no box** (it ends before the `yield`, so it is no field of the frame: `subtree_size` in `tests/generators.test.yo`), and its C is a cycle of `always_inline` functions, the step, the `Iterator` method and `next`. The step of a generator on such a cycle is emitted `static inline` without the attribute, the one out-of-line call on the cycle, because gcc rejects a recursive `always_inline` at `-O0` ([`issues/fixed/2026-12-13-a-recursive-generator-consumed-without-a-box-fails-gcc-15-at-o0.md`](../../issues/fixed/2026-12-13-a-recursive-generator-consumed-without-a-box-fails-gcc-15-at-o0.md)).
- Two different generators at one slot use the erased form, `dyn(Box.new(g))` at a `Box(Dyn(Iterator(Item := T)))` slot.
- **A recursive generator is slow.** Each level is an allocation and each item passes through every level. In the model it is 35–55 times the explicit stack (§6). The idiom for a deep traversal is one generator with the stack as a local, which is at parity with the hand-written iterator:

```yo ignore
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

The docs and the pack state both the idiom and the cost.

## 5. Errors

Generators are not an error mechanism. A failure is a value, and a generator's value is its item.

```yo ignore
numbers :: (fn(text : &str) -> Impl(Iterator(Item := Result(i64, ParseError))))(
  gen({ text }() => {
    for(text.split(","), field => {
      n := try(parse_i64(field.trim()));
      yield(.Ok(n));
    });
  })
);

total :: (fn(text : &str) -> Result(i64, ParseError))({
  mut(sum) := i64(0);
  for(numbers(text), r => {
    sum = (sum + try(r));
  });
  .Ok(sum)
});
```

- **`Result` items, not a `Result` at completion.** `Iterator` has no slot for a completion value, and `Stream` already puts a failure in the item.
- **`try` in a `gen` body** leaves the body through its failure channel, as `try` does in a function, a closure and an `io.async` body. A generator's channel is its item: `try` yields the `.Err` and ends the generator (G14).
- **A failure that does not end the sequence** is `yield(.Err(e))` by hand.
- **In the consumer**, `try(r)` in the `for` body returns from the consuming function, because `for` is desugared and its body is not a closure.
- A sync generator cannot do I/O (G13), so its failures are parse, decode and validation errors.
- **As built (G-3's G14, v0.2.88, with G-2).** In a `gen` body `try(e)` expands to `match(e, .Ok(v) => v, .Err(x) => { yield(.Err(From.from(x))); return(); })` (`From` only when the two error types differ). The item must be a `Result`: another item, or an item not known yet at the `try` (no slot and no `yield` before it), is E0946; a `try` on an `Option` is E0934, and an error type with no `From` E0935, as in any body.

## 6. Lowering

One C struct and one `next` function per `gen` expression, built on the frame code AFA writes.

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
```

- `gen(...)` is the struct literal: state 0 and the captures.
- A local that does not live across a `yield` stays a C local.
- A `for` that contains a `yield` keeps its hidden iterator in the frame; when that iterator is another generator its struct is nested and its `next` is a direct call.
- The drop glue is a switch on the state (G9): the walk AFA generates for an abort.
- `--max-frame-size N` asserts on the struct, as for an async frame.

| Shared with async (AFA's frame code, parameterised by the kind of suspension) | Not used by a generator |
| --- | --- |
| Numbering the suspension points; the state switch (`state-code-gen.yo`, `state-machine-naming.yo`) | The task header and `__YO_FUTURE_PREFIX` |
| Liveness across a suspension, which decides the frame's fields (`compute_cross_boundary_variables`) | The pending status, the continuation, wakers |
| Hoisting a suspension out of the middle of an expression | The `Io` bundle slot |
| The per-state drop walk | The executor ABI and every `runtime-*.yo` file |
| Children emitted before parents; the cycle check on the embedding graph (AFA-1's await graph) | `BoxFuture` |
| `--max-frame-size`; `#line` on the generated code | |

| Concern | Answer |
| --- | --- |
| Allocation | None: the value is a struct. A box appears only where the source writes `Box.new` |
| `heap.Tlsf`, no libc | A generator calls no runtime symbol |
| wasm32-wasi, emscripten | A `switch` and `goto` in one C function: no Asyncify, no `setjmp`, no computed goto |
| Readable C | Confined to `gen` bodies, with `#line`, one label per `yield` named by its position, fields named after the locals |
| Frame size | Every crossing local has its own field at first; overlapping disjoint live ranges is a later optimisation shared with AFA |

### The general body

Adopted 2026-11-29 ([`COROUTINES`](COROUTINES.md) option (b)). G-1 writes the suspendable body once, so that a `coro` surface, if §9 of that plan adopts it, adds a builtin name, a trait and diagnostics rather than reopening the body checker, the liveness rule and the step emitter:

1. **One body kind with three type parameters**, `resume_type`, `yield_type`, `return_type`; `gen` instantiates them at `(unit, Y, unit)`.
2. **`yield` is an expression** of type `resume_type`. AFA already hoists a value-producing suspension out of an expression for `io.await`.
3. **G6 is written over a set of origins that end at a suspension.** For `gen` the set is the frame; `coro` adds the per-resume origin.
4. **The step emitter takes** an argument list (empty for `gen`), the arm after completion, and the completion constructor. The list is empty only for `gen`: a by-value `unit` parameter lowers to a `uint8_t` C parameter, so a `coro` at `Coroutine(unit)` has a one-argument `resume` (its `Dyn` vtable entry too) where `gen`'s `next` has none. Key the parameter's emission on the body being a `coro`, not on `is_unit(resume_type)` (COROUTINES audit #2215, finding 7.3).
5. **G-0c's executable model and corpus take the resume argument from the start**, so COROUTINES.md §8's rows run in `today` mode against the hand-written twins before any compiler work.
6. **Early exits from anywhere.** A `return` (and a failed `try`) from inside nested blocks, loops and `match`es lowers to G9's drops of the live locals and unmoved captures, then the finished state. A `return` in an `if` in a `while` after an await already lowers (v0.2.85, measured under ASan by VERDICTS-100); `std/http/wire.yo:643` still avoids one, and G-1 covers the shape it names, since COROUTINES §1's `handshake` relies on it.

No `coro` syntax, trait or diagnostic is part of G-1.

### The model's numbers

`v97-probes/model/m2_gen.c` (VERDICTS-97 §5.3): each workload as a hand-written iterator and as the lowering above, gcc 14.3 and clang 21.1 at `-O2`, with `next` free to inline and forced out of line. A model written by hand, not compiler output; ratios of generator to hand-written:

| Workload | gcc | clang | gcc, out of line | clang, out of line |
| --- | --- | --- | --- | --- |
| W1 count `0..n` | 1.04 | 1.00 | 1.18 | 1.18 |
| W2 `filter` then `map`, a generator over a generator | 3.2 | 0.57 | 1.01 | 1.43 |
| W3 flatten rows × cols | 0.95 | 0.71 | 0.87 | 0.97 |
| W4 words of a buffer | 0.95 | 0.94 | 1.02 | 1.00 |
| W5 tree, the stack as a local | 1.04 | 1.10 | 1.27 | 0.94 |
| W6 an owned buffer live across the yield, with drop glue | 0.98 | 1.00 | 1.02 | 1.01 |
| W7 create, take 3, drop | 1.29 | 1.00 | 1.26 | 1.61 |
| W5 tree, recursive with a box per call | 48 | 55 | 39 | 35 |

- A single generator costs what its hand-written iterator costs.
- W2 under gcc is the outlier: gcc does not thread one state switch through the other. The benchmark gate names it.
- No workload but boxed recursion allocates.

G-0c re-measured this table with the drop glue a compiler would emit and two workloads corrected (§9.5): the single-generator rows hold, W6 under clang does not.

*Judgment on size:* about 2,000–3,000 lines without tests (evaluator 700–1,000, codegen on the shared walker 500–800, the first verifier tier 400–600), and 5–7 lane-weeks for G-1 to G-4. If AFA's frame code cannot be parameterised, codegen is about twice that.

## 7. Contracts

**Stage 1, day one: every item satisfies a predicate.**

```yo ignore
evens :: (
  fn(
    n : i32,
    requires(n >= i32(0)), requires(n <= i32(2147483646)),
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

sum_below :: (
  fn(n : i32, requires(n >= i32(0)), requires(n <= i32(2147483646)), ensures(r >= i64(0))) -> (r : i64)
)({
  mut(acc) := i64(0);
  mut(count) := i32(0);
  for(evens(n), v => {
    invariant(acc >= i64(0), count >= i32(0), count <= n, acc <= (i64(count) << i64(31)));
    if(count < n, {
      acc = (acc + i64(v));
      count = (count + i32(1));
    });
  });
  acc
});
```

Both are the proof fixtures (`tests/spec/fixtures/valid/yields-evens.yo`, `yields-sum-below.yo`), corrected by G15b from this section's first text (lane `v0289/g15b`, its DESIGN QUESTIONs 1 and 2). `evens` needs `n <= i32(2147483646)`: at `n == i32(2147483647)` the last `i + i32(2)` wraps and `i >= i32(0)` breaks. `sum_below` bounds its own count: a clause says what each item satisfies and nothing about how many come, so the first text's `invariant(acc >= i64(0))` alone is not inductive (`acc + i64(v)` can wrap) and is refuted (`tests/spec/fixtures/negative/yields-sum-unbounded.yo`).

- **`yields(g, v => P)`** is a specification form, legal in an `ensures` whose labelled result `g` is an iterator: every `g.next()` that returns `.Some(v)` satisfies `P`.
- **It is written on the function**, because a caller verifies against the signature. The function's `Impl(Iterator(...))` result is one `gen` expression (G11), so the clause names that expression's `yield` sites.
- **`P` reads** `v` and the function's parameters as they were at the call. A `&` parameter's referent is frozen while `g` lives only where `G` borrows it (G7), so `P` reads a `&` parameter only through a place `G`'s type names; any other read through a reference is `old(...)`, and so is a `&mut` parameter's referent. A `&` parameter the body never borrows is not frozen: a consumer that changes its referent between two `next` calls would be assumed a fact about a state that no longer holds, the F8 shape. **A run-time `old(e)` is evaluated once, when the generator is created,** and its value is a capture of `G`: the one thing creation may run.
- **The producer** owes `P[e/v]` at each `yield(e)`. A `try` that yields an `.Err` (G14) is a yield site.
- **The consumer** assumes `P[x/v]` at the head of each iteration of `for(f(args), x => …)` and in the `.Some(x)` arm of a `next`.
- **In every mode** the clause lowers to an `assert` at each `yield` site. `yo compile --proved-checks erase` never removes one: it strips only proved `ensures` asserts.

**There is no `yield requires`.** Dafny needs it, with `reads` and `modifies`, because its caller and its iterator share a heap. In Yo the places a generator borrows are frozen while it lives (G7) and nothing else reaches its locals, so the verifier's state for the body is unchanged across a `yield`, except for what an opaque call would also change (module-level `mut` places and shared cells, outside the subset today).

**Stage 2, G-5: the whole sequence.**

```yo ignore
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

- `seq_of(g)` is the sequence a generator produces: a function of its initial captures. `yielded()` in the body is the ghost sequence of the items so far, and `produced(g)` in a consumer's `invariant` works as it does for a list.
- A clause naming `seq_of(g)` is assumed by a caller that may never run the generator to its end, so the body must be total: every loop needs `decreases`, as in a `lemma` ([`SPEC_AND_PROOF`](SPEC_AND_PROOF.md) §4.3). Stage 1 needs no such rule: a `yields` fact is used only at an item that was received.

**As built (G-3's G15a, v0.2.88; split from G15b by the coordinator, 2026-12-12).** `yields` is a spec form (`BF_YIELDS`, `evaluate_yields`): ghost-only, `v` bound to an item of the labelled result's `Item`. Its form rules are E0948: two arguments, an `ensures` argument of its own (not inside `&&` or any other expression), the function's labelled result, a `P` that can run at a `yield` (no `forall`, `exists` or `logic` call until G15b proves one), no `return` before the `gen` expression the body ends in, and `P` reading a `&mut` parameter or a parameter the generator does not capture only through `old(...)` (`splice_yields_checks`; a clause no check reaches is an error, never silence: VERDICTS-118 amendment 3, `issues/fixed/2026-12-13-a-yields-clause-nothing-checks-is-accepted-in-silence.md`). Where `ensures` runs as asserts, each `yield(x)` of the generator the body ends in (after any statements before it) becomes `{ __yo_yields_item := x; assert(P'); yield(__yo_yields_item) }`, each `old(e)` is bound on entry, before the body's first statement, and captured by the generator, and a `try`'s `.Err` item runs the same asserts (`gen_body_yields_checks`). G15a reported every function with a `yields` clause as a `subset-error`, never `ok`. **As built (G-3's G15b, v0.2.89).** The verifier proves the clause at both ends of the item: the producer owes `P[e/v]` at each `yield(e)` and each `.Err` item a `try` yields (`yields#K@row:col`, the item a declared constant `__yo_yield_item<n>`), and the consumer assumes `P[x/v]` at the head of each iteration of a `for` over a call to the generator (or a name that holds one) and in the `.Some(x)` arm of a `next`. A generator `for` needs a leading `invariant(...)` (the havoc rule over the iterator it desugared to, an implicit `break` at the head) and a `next()` result's `.None` stays reachable. `P` reads each parameter at its entry term in the producer and at the call's argument in the consumer, and E0948 accepts a parameter `P` reads only when the generator captures it as itself (`{ n }`, `{ &n }`, `{ n : n }`), so the run-time assert reads the same value (`issues/fixed/2026-12-14-a-yields-clause-reads-a-capture-named-for-another-parameter.md`). The assert at each `yield` stays in every mode: `--proved-checks erase` strips only proved `ensures` asserts (`v0289/se`). Two soundness rules came with the second reader: a `for` or a `next()` over a hand-written iterator's result assumes nothing (a `subset-error`: no `yield` owes its clause, `issues/fixed/2026-12-14-a-consumer-assumes-a-hand-written-iterators-yields-clause.md`), and a call to a function whose body ends in a `gen` expression and that has a `&mut` parameter is a `subset-error` (its generator may write the argument after the call returns, wherever it is consumed, `issues/fixed/2026-12-14-a-generator-writes-its-mut-argument-after-the-call.md`). The proof fixtures are §9.4's four (`valid/yields-evens`, `valid/yields-sum-below`, `negative/yields-off-by-one`, `negative/yields-try-forbidden-err`) plus `valid/yields-next-arm`, `valid/yields-old`, `negative/yields-next-none-arm`, `negative/yields-sum-unbounded`, `negative/yields-for-without-invariant`, `negative/yields-mut-param-generator` and `negative/yields-hand-written-consumer`; `tests/internal/verifier-negative.test.yo` runs them.

**In the verifier's subset on day one (G-3):** a function whose body is exactly one `gen` expression, with `yields` clauses; `while` with invariants, `cond`, `match`, contracted calls and `try` in its body; a `for` over a call to such a function, with a leading `invariant`.

**Outside it on day one**, each a `subset-error` or `outside-subset` and never a silent `ok`: `seq_of(g)`, `yielded()` and `produced(g)`; a `gen` expression that is not a function's whole body; a `yields` clause on a hand-written iterator's result, and a `for` or `next()` over one; a call to a generator function with a `&mut` parameter; a contract carried through an adapter or a `Dyn`; termination of the consumer's loop.

## 8. std

Census of `bab404f2e` (`v97-probes/census/iterators.py`): 72 `Iterator` impls, 33 in the prelude, 29 with a `DoubleEndedIterator` impl on the same type.

| Group | Count | Verdict | Reason |
| --- | --- | --- | --- |
| Ranges | 20 | stay | `DoubleEndedIterator`, `Copy`, the hottest iterators in the language |
| `_ArrayIter`, `StringChars`, `StringBytes`, `StringCharIndices`, `StringLines`, `ArrayListIter`, `ArrayListIterPtr`, `DequeIter`, `IterRev` | 9 | stay | `DoubleEndedIterator` |
| Adapters (`IterMap` … `IterPeekable`, without `IterRev`) | 11 | stay | Named exported types, `Clone`/`Copy` derives, extra methods |
| Other `IntoIterator` targets: the owning `…Iter` types and the `…Cursor` / `…CursorMut` types | 17 | stay | An impl must name its `IntoIter` type (§11, Q3, Q8) |
| Other raw-pointer iterators (`…IterPtr`) | 6 | stay | Unsafe-facing |
| `HashMapKeys`, `HashMapValues`, `RegexMatchIter`, `ErrorChain` | 4 | G-4 converted (v0.2.90) | Returned by a method, forward-only, no named-type contract; each in an `unstable` module |
| `ArrayListChunks`, `ArrayListWindows`, `BTreeMapKeys`, `BTreeMapValues`, `BTreeMapRange` | 5 | stay | Exported by name and returned by name (`chunks`, `windows`, `keys`, `values`, `range`) from modules whose `## Stability` is `stable`, where std changes additively only. A generator's type has no name (Q3), so the conversion changes five signatures and strands five exports; it needs an exception the maintainer grants (§11, the 2026-11-28 audit) |

**As built (G-4, v0.2.90, `v0290/g4`).** `HashMap.keys()` and `values()` are `gen` blocks over `self.iter()`
(`-> Impl(Iterator(Item := &K))`, `&V`), `error_chain` one over `source()`, and `Regex.find_iter` one that owns
its copies of the pattern, the VM and the input. The four type names are gone from std's exports (Q3).
`HashMapValuesMut` stays a struct: it is not in the four. Two consequences: `find_iter`'s result now borrows `self`
and `input` for its life (G7, Q4: the elided origin names every reference parameter, whatever the body captures),
as Rust's `Matches<'r, 'h>` does; and std's `src/` callers (`m.keys().cloned().collect(...)`) compile under the
v0.2.89 seed unchanged. The conversion found four compiler defects. Fixed on the branch:
[`next()` on a generic function's `Impl(Iterator)` result](../../issues/fixed/2026-12-16-next-on-a-generic-functions-impl-iterator-result-has-no-item.md)
(`m.keys().next()`), with it [a generic free function's generator that yields references](../../issues/fixed/2026-12-16-a-generic-functions-gen-body-reads-its-item-type-unresolved.md),
and [a `&Dyn` capture's lent copy and value read](../../issues/fixed/2026-12-16-a-gen-that-captures-a-dyn-reference-parameter-emits-invalid-c.md)
(`error_chain`). Fixed in v0.2.91: [a `&Dyn` match binding read after a `yield`](../../issues/fixed/2026-12-16-a-dyn-reference-match-binding-read-after-a-yield-reads-the-c-local.md)
(S1).

*Judgment.* 4 of 72 (9 with that exception) and none of the hot ones; the compiler has no `Iterator` impl. std is not the case for generators. The case is what users and models write (a tokenizer, a traversal, a paged reader, a combinatorial sequence) and each new std API that would otherwise need a struct and an impl. §9.3 measures it.

## 9. The entry condition

The question document asks for four things. Each is specified here and built by G-0c with no compiler change.

### 9.1 The executable typing model and its corpus

In the shape of N0 ([`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md), "N0 as built"; `tests/origins/model.yo`):

- **The corpus:** `tests/generators/corpus/<id>.yo`, plain files that `yo test` never runs, spelled in the syntax G-1 will land. `tests/generators/corpus.tsv` gives each row its rule, its kind, the diagnostic expected once the rules land and what today's compiler does with it. `scripts/generators-corpus.sh` has a `today` mode (every row parses) and a `target` mode (the verdict matches).
- **The model:** `tests/generators/model.yo`, a reference checker of G1–G14 over a toy language (bindings, borrows with origins, calls, `while`, `for`, `yield`, `gen` with a capture list, `Box`), a few hundred lines, that the corpus runs through.

| Rule | Negative rows |
| --- | --- |
| G1 | `gen` of a named closure; of a closure with a parameter; of a block |
| G2 | two `yield`s of different types; a `yield` that disagrees with the slot's `Item`; no `yield` and no expected type; `yield(&local)`; `yield(x)` from `for(&local, x => …)`; `yield(&capture.field)` of a by-value capture; a yielded `&mut` from a `&mut` capture, held across the next `next()` |
| G3 | `return(v)` with a value; a non-unit tail; `yield(v)` used as a value |
| G4 | `yield` outside any `gen`; in a closure inside the body; in a `fn` literal inside the body |
| G5 | a helper function that calls `yield` |
| G6 | `for(&local, …)` with a `yield` in the body; `r := &mut local` used after a `yield`; `for(&by_value_capture, …)` with a `yield`; a sub-generator that captures `&local`, walked with a `yield`; a cursor over a local held across a `yield`; a borrow of a module-level place across a `yield` |
| G7 | returning a generator that captures `&local`; a write to a place a live generator borrows; a borrowing generator at `io.spawn`; one in an `Rc`; one whose body writes a `mut(G)` global, judged `Send`; one whose body reads a non-`Sync` global, judged `Send` |
| G8 | use after move; `g.clone()` |
| G11 | two generators in two `cond` arms at one slot; a struct field typed `Impl(Iterator(...))`; a bare `fn` type and a `Dyn` method whose result is `Impl(Iterator(...))` |
| G12 | direct recursion without a box; mutual recursion through two generator functions |
| G13 | `io.await` in a `gen` body |
| G14 | `try` with a non-`Result` item; `try` on an `Option`; an error type with no `From`; before G-3 lands, any `try` in a `gen` body, rejected with G14's help rather than as a value returned from a `unit` closure |

Positive controls (18): a capture by value; a `&` capture used across a `yield`; a `&mut` capture written across a `yield`; a re-borrow of a local after each `yield`; a consumed local; an index walk; a nested `for` over a captured list; §1's `flatten` (a `{ xs }` capture of a reference parameter, walked across a `yield`); a yielded `&mut` dropped before the next `next()`; delegation; boxed recursion; an explicit stack; a move before the first `next`; a move between two `next` calls; a drop while suspended with an owned local; `Box(Dyn(...))` at a slot; a generator as the hidden iterator of a `for` in an `io.async` body with an `await` in the loop; `try` with a `Result` item.

**Gate:** the model accepts every positive control and rejects every negative row for the recorded rule. Each rule interaction it finds is recorded in this plan.

### 9.2 The benchmarks

- **Before the compiler:** `m2_gen.c` moves to `scripts/bench/models/`, extended with the drops a compiler would emit.
- **With G-1b** (moved from G-2 by VERDICTS-100): `scripts/bench/generators.yo` and `scripts/bench-generators.sh`: each workload of §6 as a hand-written `Iterator` and as a `gen` block. Measured as AFA-0 measures (`perf stat -e instructions:u` at N and at 0, the difference over N), plus allocations, `sizeof` of each frame and `nm --size-sort` on `next`; clang and gcc at `-O2`.

**§9.2 (M1).** Both arms are Yo source compiled by the G-1 branch build at `--optimize 2`; user-space instructions per item, generator ÷ hand-written `Iterator`; gcc 14 and clang 21. "Natural" leaves the C compiler free to inline `next`. "Out of line" consumes both arms through `Box(Dyn(Iterator(Item := T)))`. Ratios are not gated out of line: on a 4-instruction loop a ratio measures the loop (W1/clang 1.50 is +9 instructions).

| Row | Natural | Out of line | Model today (gcc, clang) |
| --- | --- | --- | --- |
| W1, W3, W4, W5 (stack as a local) | ≤ 1.25, both compilers | generator − hand ≤ 24 instructions per item, both compilers | natural ≤ 1.18; out of line +5/+9, +2/−1, +3/+4, +11/+6 |
| W6 (owned buffer, drop glue) | ≤ 1.25, both compilers; the emitter owns an inlining policy for the step | ≤ 24 | natural 0.92, 5.47 (1.00 inlined); out of line +19/+12 |
| W2, W7 | ≤ 1.5 under clang; recorded under gcc; W2 investigated above 2.0 | recorded | 1.56/0.62, 1.26/0.24 |
| Allocations per item, every row but boxed recursion | 0 beyond the hand-written arm's | | 0 |
| `sizeof` the frame | W1, W3, W4 ≤ hand + 8 bytes; W6 ≤ hand + 16 (one drop flag) | | +8 each |
| Boxed recursion, leaf-direct | recorded (with G-2): W8, gcc 21.6, clang 12.7; 2 allocations per item (one box per call, a leaf's two empty calls included) | | 17–30, 2.5–2.7 |

**"One repair round"** (condition 2). Round 0 is the first complete table on the G-1 branch build. If a gated cell misses, the author gets one change set to the emitter, inside the G-1 PR; the benchmark sources, the hand-written twins and these thresholds are frozen from round 0. Then the complete table is measured again, every cell. A gated cell that still misses starts another round the same way, until every gated cell passes in one complete table. A measurement fault shown in both arms (as G-0c's W4 and W6 corrections were) is fixed once and restarts round 0. The test for such a fault is in the sources, not the numbers: the two arms of a row must keep the same values across items, as the model's arms do. A row whose arms differ there is corrected in the `gen` arm, so the hand-written twin stays the yardstick, by the bench lane and not by the emitter's author (VERDICTS-109). Since 2026-12-08 (maintainer) a miss no longer drops `gen`; a round still running at the v0.2.87 cut moves the freeze and v0.3.0 (§9, "The decision").

### 9.3 The authorship eval

- **Arms.** H: a hand-written `Iterator`. K: `gen`. Each gets a one-page guide of the same length with one worked example of the same task.
- **Tasks (8).** `flatten`; `runs`; `in_order` over an index-linked tree; a tokenizer whose item is `Result(Token, LexError)`; **owned source** (split an owned `String` and yield its pieces: built to meet G6); `chunks` with a partial last chunk; **merge** of two sorted sources (the consumer steps two iterators by `next`); an unbounded sequence consumed through `take`.
- **Models and samples.** At least three model tiers; ten samples per model, arm and task.
- **Protocol.** One attempt from the guide and `yo context`; then up to three repair rounds, each given the compiler's diagnostics.
- **Measures.** First-attempt pass (parse, check, the task's tests); rounds to pass; solution lines; diagnostics by code.
- **Stage E-a, on a released compiler.** Arm K runs through a text prepass and an eager shim (`v97-probes/eval/prepass.py`, `gen_shim.yo`; both reference solutions produce the same output on v0.2.80). It covers `flatten`, `runs`, `in_order`, `chunks` and, once `try` has shipped, the tokenizer. It cannot check G6, the box rule or laziness.
- **Stage E-b, on the G-1 branch build, in two runs.** The gate run (M2, below: six tasks, with the real rules) decides G-1's merge. The scope run (all eight tasks and a ninth) is in v0.2.90, on the v0.2.89 release build, and gates nothing.

**§9.3 (M2), the gate run.** On the G-1 branch build: arms H and K, guides of equal length (within 10% in words; E-a's were 183 and 303) with the same worked example, three model tiers, ten samples per model, arm and task, one attempt and up to three repair rounds. Six tasks, the ones a G-1 build supports in full: `flatten`, `runs`, `chunks`, **owned source**, **merge**, the **unbounded sequence** through `take`. That is 180 runs an arm.

| Gate | Passes when | Why this number |
| --- | --- | --- |
| **E1**, the value form | Owned source, arm K (30 runs): not both of "more than 25% of first attempts fail on G6" and "fewer than 80% of those pass after one repair round" | VERDICTS-97's row, unchanged. If only the first half holds, E1 passes and Q11 is priced for v0.3.x |
| **E2**, correctness no worse | K's pooled first-attempt pass rate ≥ H's − 5 points, and K's pass rate within three rounds ≥ H's − 2 points | At 180 an arm and rates near 95% the standard error of the difference is 2.3 points |
| **E3**, the gain | Passing K solutions average ≤ 0.80 of H's lines | E-a: 0.63 |

E2 and E3 share their repair rounds: the diagnostics' wording and help, `yo explain` and guide K may change (rules, tasks, grader and guide H are frozen), then both arms run again with fresh samples; a miss starts another round, with the thresholds unchanged. E1 has none: its definition already contains the repair. K ≥ H + 10 points is recorded as "a correctness gain" and gates nothing.

**The scope run** (not a gate), in v0.2.90 on the v0.2.89 release build (ran 2026-12-16: §9.7): all eight tasks (`in_order` needs G-2's `Box(I) <: Iterator` for G12's repair, the tokenizer G-3's `try`) and a ninth, `flatten` yielding `&String` (Q8, restated). Its diagnostics-by-code table shapes G-4, as COROUTINES §9's rows 2 and 3 shape C-4.

The thresholds are VERDICTS-100's *Judgment*, set before any G-1 table exists (§11, Q1).

A six-program pilot ran for VERDICTS-97 (Haiku, Sonnet and Opus; one sample per cell; `flatten`, `runs`, `in_order`): K passed 3 of 3 and H 2 of 3 (one parse error, E0003), and the K solutions were 0.6 of the H ones in lines. It proves the harness and is not a rate.

### 9.4 The contract form

§7 is the specification. The fixtures, written as plain files by G-0c and joined to `tests/spec` by G-3:

| Fixture | Expected |
| --- | --- |
| `evens` with its `yields` clause (§7's text, with the bound its step needs) | proves (`valid/yields-evens`) |
| `sum_below`, which relies on it (§7's text, bounding its own count) | proves (`valid/yields-sum-below`); the first text's unbounded sum is refuted (`negative/yields-sum-unbounded`) |
| a generator that yields `i + i32(1)` under the same clause | refuted, with the item as the counter-example |
| a `try` that yields an `.Err` the clause forbids | refuted at the `try` |
| a clause that reads a `&mut` parameter's referent without `old` | a form error |
| a `yields` clause on a function that returns a hand-written iterator | `subset-error`, not `ok`; so is a `for` or a `next()` over its result (`negative/yields-hand-written-consumer`) |
| the clause in `runtime` mode with a violating generator | the assert fires at the `yield` |

### 9.5 G-0c as built

Built on the branch `v0283/gen0` (v0.2.83, filler), against the v0.2.82 candidate. Nothing here changes the compiler.

- **The model.** `tests/generators/model.yo`, about 2,800 lines, not the few hundred §9.1 guessed. It is a reference checker of G1–G15 and of COROUTINES C1–C16 over a toy language: bindings, `&` and `&mut` with origin sets, calls, closures, `while`, `for`, `gen`, `coro`, `yield` as an expression, `resume`, `Box`, `try`, module-level places. One body kind takes the resume argument (§6, "The general body"); `gen` is its `(unit, Y, unit)` case. It also holds an interpreter that suspends for real. Each instance has its own control stack, every cell carries a liveness stamp, and moving a generator relocates its frame, so a dangling read is observed rather than inferred. Ablations switch off C16, G6 and the consumer's call rule.
- **The corpus.** `tests/generators/corpus/`, 120 programs: 64 `gen-` rows and 56 `coro-` rows, from §9.1, COROUTINES §8 (ten of them from COROUTINES audit #2215), and seven the model found. `tests/generators/corpus.tsv` records each row's rule, kind, verdict and twin. Where G-1 or C-1 has not assigned a code, the verdict is the rule's name: YIELD_PLACEMENT, LIVE_ACROSS_YIELD, BODY_FORM, FRAME_CYCLE, AWAIT_IN_BODY, TRY_ITEM, IMPL_POSITION. `tests/generators/model-corpus.test.yo` runs every row through the model, plus 66 runs in the interpreter, which lowers a `yield` nested in an operand by hoisting the operands before it into frame temporaries (audit #2215 finding 3). 40 are positive rows: 39 run clean, and `coro-resume-after-complete` traps as specified. 26 are negative rows with a rule ablated (C16, G6, the consumer's call rule, or C16 and the call rule together): 22 read a dangling reference, 2 a stale one, and 2 run clean (findings c and d below).
- **The twins.** `tests/generators/twins/` holds 18 hand-written state machines from VERDICTS-98's probes. Each row's `twin` column records today's verdict: 7 run (one exits 134 by design), three E0923, three E0610, two E0911, one E0601, one E0901, one E0612.
- **The gate.** `scripts/generators-corpus.sh today` checks that every program and fixture parses and is formatted, that `yo check` on every program gives its `today` verdict (E0401 at the first name G-1 or C-1 adds, or a named open issue doc), and that every twin behaves as recorded: 264 passed, 0 failed, 1 known (`coro-arg-in-closure-across-yield`, `issues/2026-11-29-the-e0003-help-for-a-capture-list-closure-leads-to-expected-a-function-type.md`) on a stage 1 of v0.2.83's branch. The `yo check` step was added after audit #2215 found 12 programs the parse-only gate passed failing evaluation; it also found 15 programs with plain errors (a missing `String` import, a wrong `std/cell` path, a runtime `::` global, unparenthesized annotated bindings, a closure bound to a `fn` type), now repaired.
- **The fixtures** of §9.4: `tests/generators/spec/` (seven files), `tests/generators/spec.tsv`.
- **The census** of §12: `scripts/census-colour-twins.py`.

**The model's verdict.** It accepts every positive row and rejects every negative row for its rule. It found no negative row the rules cannot reject, so item 1 of the decision below does not fire. With its rule ablated, every ablated negative row but two reads a dangling or stale reference. Those two are the rows of findings c and d, which the rules reject without needing to. The interactions it found:

| | Finding | Rows | Reading |
| --- | --- | --- | --- |
| a | G2's yielded `&mut` from a `&mut` capture holds only when the capture is moved into the walk. A reborrow through the capture names the capture, and is COROUTINES C2's E0923 row | `gen-yielded-mut-dropped-before-next`, `gen-yielded-mut-held-across-next` | The two plans agree; G2's row needs no change |
| b | Under the general body `yield(v)` is an expression of type `unit` in a `gen`. `u := yield(v)` is legal; `yield(v) + i32(1)` is E0610 (no `+` takes a `unit` operand; recorded as E0601 until G-1b) | `gen-yield-bound-to-unit` (new positive), `gen-yield-used-as-value` | G3's "used as a value" means used as a non-`unit` value |
| c | Q11: the box-source borrow is rejected for the reason Q11 gives. With G6 ablated the same program runs clean | `gen-box-source-borrowed` | Evidence that Q11's relaxation is sound; its price is one origin rule |
| d | A `&mut` capture can be walked across `yield`s once, by moving it. A second walk reborrows a place outside the frame (as in Q11), and is rejected by G6; ablated, it runs clean | `gen-walk-mut-capture-twice` | The same relaxation would cover it |
| e | G12 is about the frame: recursion whose result is consumed between two `yield`s embeds no generator in itself | `gen-recursion-not-across-yield` (new positive) | G12's detection follows the frame's fields, not the call graph |
| f | An element borrowed from a captured `&ArrayList` can be yielded: its origin is the capture's | `gen-yield-borrowed-element` (new positive) | Q8, restated: the function-level form works in the model |

**The benchmarks** (`scripts/bench-generator-models.sh`; the C in `scripts/bench/models/generators.c`). This is `m2_gen.c` with the drop glue each workload needs and an allocation counter, plus two corrections. W4's buffer was a frame field where the hand-written form has a local. W6's buffer was never read, so clang deleted the stores. User-space instructions per item, generator ÷ hand-written, gcc 14.3 and clang 21.1 at `-O2`, 10⁶ items, counted by `perf stat`:

| Workload | gcc | gcc, out of line | clang | clang, out of line |
| --- | --- | --- | --- | --- |
| W1 count `0..n` | 1.00 | 1.25 | 1.00 | 1.50 |
| W2 `filter` then `map` | 1.56 | 1.33 | 0.62 | 1.41 |
| W3 flatten rows × cols | 0.80 | 1.07 | 0.80 | 0.97 |
| W4 words of a buffer | 1.00 | 1.05 | 1.06 | 1.06 |
| W5 tree, the stack as a local | 0.73 | 1.35 | 1.18 | 1.18 |
| W6 an owned buffer, drop glue | 0.92 | 1.61 | 5.47 | 1.30 |
| W7 create, take 3, drop | 1.26 | 1.20 | 0.24 | 1.54 |
| W5 tree, boxed recursion | 30.3 | 20.9 | 17.2 | 17.2 |
| W5 tree, leaf-direct (G-6) | 2.70 | 2.50 | 2.47 | 2.47 |

- **W6 under clang:** the hand-written loop costs 9.5 instructions per item. The generator costs 52, the same as out of line: clang does not inline the generator's 226-byte step. Spilling the buffer at the `yield` does not help (6.21).
- **Out of line:** W1 on clang (1.50), W5 on gcc (1.35) and W6 on both (1.61, 1.30) are above §9.2's draft 1.25. The thresholds are the maintainer's (Q1); these are the numbers, not a verdict.
- **Allocations:** none for any non-recursive generator. W6 makes its one buffer in both forms. Boxed recursion makes 2,000,001 for 10⁶ items.
- **Frame size**, hand-written / generator, in bytes: W1 16/24, W2 16/40, W3 40/48, W4 16/24, W5 520/552, W6 32/40. W1, W3 and W4 are one word over the hand-written struct, which is §9.2's bound.

**Stage E-a** (`scripts/eval/generators/`: `run-e-a.sh`, `grade.py`, the pilot's guides, prepass and eager shim, and `chunks` added to its three tasks). The runs used Haiku, Sonnet and Opus, 10 samples per model and arm, 60 one-shot `claude -p` runs in sequence on the v0.2.81 seed. Each run had only `yo context` and a Write tool for its one file. Each task was graded on its own: the task function's dependency closure, with the head and the task's harness.

| Model | H: `flatten` `runs` `in_order` `chunks` | H: all four | K: `flatten` `runs` `in_order` `chunks` | K: all four |
| --- | --- | --- | --- | --- |
| Haiku | 10, 10, 9, 10 | 9/10 | 10, 10, 9, 10 | 9/10 |
| Sonnet | 10, 10, 10, 10 | 10/10 | 10, 10, 10, 10 | 10/10 |
| Opus | 10, 10, 10, 10 | 10/10 | 10, 10, 10, 10 | 10/10 |

- **Pooled first-attempt pass:** H 119 of 120, K 119 of 120. H's one failure is E0901: Haiku's `in_order` copies a `TreeNode`, which is not `Copy`. K's one failure is a wrong answer: Haiku's `in_order` yields the node's index instead of its value.
- **Solution lines** of passing tasks average 29.5 for H and 18.7 for K, so K is 0.63 of H. Per model, H/K: Haiku 29.9/20.1, Sonnet 30.4/17.4, Opus 28.1/18.6.
- **Cost of a run**, H against K: 46 s against 36 s on average, and output tokens 12,961/9,114 (Haiku), 3,151/2,027 (Sonnet) and 4,147/3,060 (Opus). The 60 runs took 41 minutes and cost USD 7.98.
- **What it cannot show.** These tasks do not separate the arms on first-attempt pass. It does not test G6, the box rule or laziness, since the eager shim runs every generator to the end. Its guides are the pilot's, 183 words for H and 303 for K, not the equal lengths §9.3 asks for. E-b, on a G-1 build, has the four tasks E-a lacks (the tokenizer, owned source, merge, an unbounded sequence) and the repair rounds.
- **A grader fault, fixed and re-graded.** The first grading failed 21 H tasks. 19 were `flatten` attempts (9 Haiku, 10 Opus; E0610 and E0401): the file's first form opened with a comment, so its definition was never recorded. The 21st was Haiku's `runs` in the sample with the E0901 above: a comment naming the next task pulled `in_order` into its closure. `grade.py` is fixed, and the 60 saved solutions were re-graded with no new generations. The logs keep both gradings.

### 9.6 G-1 gates as measured

The instruments, written before the G-1b build exists and frozen at its round 0:

- **M1** (§9.2): `scripts/bench/generators.yo` holds W1–W7 as hand-written `Iterator`s and as `gen` blocks, the item `i64`, consumed through a generic function ("natural") and through `Box(Dyn(Iterator(Item := i64)))` made by a function that picks the arm at run time ("out of line"). A box holds no reference (E0909), so out of line W3, W4 and W5 own their source; natural they borrow it, as §1's `flatten` does. `scripts/bench-generators.sh` builds it with gcc and clang at `--optimize 2`, counts `instructions:u` at N and at N unconsumed (W3–W5 build their source in the setup), counts allocations with valgrind on a `--allocator system` build, prints `size_of` each iterator and the out-of-line `next` steps (`nm --size-sort`), checks that both arms print the same sum, and judges every gated cell. On a compiler without `gen` it builds the hand-written arms alone.
- **M2** (§9.3): `scripts/eval/generators/run-e-b.sh`, `grade-e-b.py`, `summarize-e-b.py` and `e-b/` (the six tasks, guides H and K of 288 and 297 words with E-a's worked example, the harnesses, reference solutions, the expected output recorded from `ref-H.yo`). Each sample is one attempt and up to three repair rounds, each a fresh `claude -p` session given its previous file and the failing tasks' diagnostics; every task is graded on its own with the real compiler. The owned-source task is `words(text : String)`; E1 reads its round-0 diagnostics for G6's code.

**Round 0** (2026-12-10, the G-1b stage 1 `70b8bfebc` with its own std, x86_64 WSL2, gcc 14.3 and clang 21.1, `perf stat -e instructions:u`, 10⁶ items; raw results in the coordinator's `research/g1b-gates/m1-r0` and `m2-r0`):

M1 misses. Instructions per item, hand / gen and gen ÷ hand; out of line, every `gen` arm crashes (CRASH) or yields nothing (WRONG):

| Workload | gcc | clang | Out of line, both compilers |
| --- | --- | --- | --- |
| W1 count `0..n` | 12 / 59 = 4.92 | 10 / 10 = 1.00 | CRASH |
| W2 `filter` then `map` | 44 / 251 = 5.70 | 37 / 147 = 3.97 | CRASH (gcc), WRONG (clang) |
| W3 flatten rows × cols | 25 / 78 = 3.12 | 21 / 57 = 2.72 | CRASH, WRONG |
| W4 words of a buffer | 51 / 132 = 2.60 | 79 / 132 = 1.66 | CRASH, WRONG |
| W5 tree, the stack as a local | 99 / 179 = 1.81 | 87 / 135 = 1.55 | CRASH, WRONG |
| W6 an owned buffer, drop glue | 28 / 115 = 4.11 | 78 / 110 = 1.41 | CRASH |
| W7 create, take 3, drop | 85 / 209 = 2.46 | 22 / 22 = 1.00 | CRASH |

- **Passes:** W1 and W7 natural under clang; no generator allocates beyond its hand-written twin.
- **Frames**, hand / gen in bytes: W1 16/32, W2 16/160, W3 40/104, W4 16/88, W5 40/112, W6 48/96; all four gated rows miss.
- **Causes seen in the emitted C:** the step and `next` functions have external linkage, so gcc does not inline them (clang inlines W1's); every crossing local carries a `__yo_mv_` flag, `Copy` ones included, and the step writes it on every store; the state is an `int32_t`; a borrowed capture also keeps a copy of its referent in the frame (W3's `__yo_lent_` field). Out of line, `Box.new` of a generator allocates `size_of(G)` folded to 1 byte at compile time and copies the whole frame into it, a heap overflow (repro: a boxed `count_gen` stepped through `Box(Dyn(Iterator(Item := i64)))`).

**Round 1** (2026-12-10, `6982e1a03`: `size_of(G)` read from the C layout, `static inline` step, `next` and drop, move flags only on drop-bearing slots, the narrowest state type; the same harness and thresholds; `research/g1b-gates/m1-r1`). M1 still misses, in 8 cells. Natural gen ÷ hand and out-of-line gen − hand, round 0 → round 1:

| Workload | gcc natural | clang natural | gcc out of line | clang out of line | Frame, hand / gen |
| --- | --- | --- | --- | --- | --- |
| W1 | 4.92 → 1.00 | 1.00 → 1.00 | CRASH → +5 | CRASH → +7 | 16 / 32 → 24 |
| W2 | 5.70 → 0.73 | 3.97 → **2.46** | CRASH → +57 | WRONG → +41 | 16 / 160 → 104 |
| W3 | 3.12 → 1.04 | 2.72 → 1.05 | CRASH → +8 | WRONG → +4 | 40 / 104 → **80** |
| W4 | 2.60 → 1.09 | 1.66 → 1.14 | CRASH → +24 | WRONG → **+43.5** | 16 / 88 → **64** |
| W5 | 1.81 → 1.09 | 1.55 → 1.16 | CRASH → +12 | WRONG → +16 | 40 / 112 → 88 |
| W6 | 4.11 → **3.28** | 1.41 → **1.29** | CRASH → **+50** | CRASH → +23 | 48 / 96 → **72** |
| W7 | 2.46 → 0.69 | 1.00 → 1.00 | CRASH → +10 | CRASH → +21 | — |

Bold cells miss (W2's gate is clang's 1.5; its gcc and out-of-line cells are recorded). No generator allocates beyond its twin. Causes in the emitted C:

- **Dead values kept in the frame.** A local whose last use is the `yield` operand (W3's and W6's `v`), a `for`'s `Option` temporary and its binding (W2's `var_for_temp`, `x`) and a hoisted temporary (W6) are frame fields, stored on every item. W4's `b` does not cross its `yield` either.
- **A borrowed capture keeps a copy of its referent** (`__yo_lent_` fields: W3 24 bytes, W4, W5).
- **W6's step is not inlined by gcc** (818 bytes with its setup loop). It also emits the "save the old value" `memcpy` for an `i64` element assignment, which has nothing to drop, and keeps it in a frame field. The buffer writes may alias the frame's fields, so every crossing local is reloaded after them (the model's W6-spill form keeps them in C locals for one step).

**Round 2** (2026-12-11, `c3e332a09`, rebased on develop `bf1505a0f`: crossing locals by exclusive `yield` sites, conditions and copied scrutinees read in place, result temporaries handed to their consumer, an `Impl(Iterator)` result taking `&T` by pointer so no lent copy, `always_inline` step and `next`; `research/g1b-gates/m1-r2`). M1 misses in 3 cells:

| Workload | gcc natural | clang natural | gcc out of line | clang out of line | Frame, hand / gen |
| --- | --- | --- | --- | --- | --- |
| W1 | 12 / 12 = 1.00 | 10 / 10 = 1.00 | +5 | +11 | 16 / 24 |
| W2 | 44 / 38 = 0.86 | 37 / 32 = 0.86 | +9 | +22 | 16 / 56 |
| W3 | 24 / 17 = 0.71 | 21 / 18 = 0.86 | +7 | +3 | 40 / 48 |
| W4 | 51 / 51.5 = 1.01 | 79.5 / 83.5 = 1.05 | +23 | **+42.5** | 16 / **32** |
| W5 | 99 / 106 = 1.07 | 86 / 98 = 1.14 | +12 | +16 | 40 / 64 |
| W6 | 17 / 23 = **1.35** | 78 / 54 = 0.69 | +21 | +18 | 48 / 56 |
| W7 | 85 / 59 = 0.69 | 22 / 22 = 1.00 | +10 | +26 | — |

W6's hand twin fell from 29 instructions per item (round 1) to 17 under gcc, where the C compiler now folds `k = 64` through `HOwn` into a mask. The same twin built by develop stage 1s without G-1b costs 28 (`aa2947f32` and `93f05bf02`, `research/g1b-gates/w6-twin-*`), so the change comes with round 2's compiler, not with develop. The generator's setup passes the frame's `buf` to a `push` that is not inlined, so the frame escapes and `k` is reloaded and divided by.

**Instrument correction** (2026-12-11, VERDICTS-109). W4's `gen` arm bound `n := buf.len()` before its loop, so it kept three words across each `yield` where `HWords` keeps two and reads the length in every `next`; the model's arms both keep two. The arm now reads the length at the head of each iteration, as the twin does. The hoisted form's cost on `c3e332a09` stays on record: a 32-byte frame against 16, and +23.0 (gcc) and +42.5 (clang) instructions per item out of line, because a length loaded from the frame is not known to equal the buffer's and the per-byte bounds check stays. Rounds 0–2 above were measured on the first instrument. Round 0 restarts.

**Round 0′** (2026-12-11, `c3e332a09` again, the corrected instrument `3e659d51c`; `research/g1b-gates/m1-r0p`). M1 misses in one cell, W6 gcc natural. Every other cell is as in round 2 except W4:

| Workload | gcc natural | clang natural | gcc out of line | clang out of line | Frame, hand / gen |
| --- | --- | --- | --- | --- | --- |
| W1 | 1.00 | 1.00 | +5 | +11 | 16 / 24 |
| W2 | 0.86 | 0.86 | +9 | +22 | 16 / 56 |
| W3 | 0.71 | 0.86 | +7 | +3 | 40 / 48 |
| W4 | 51 / 51.5 = 1.01 | 79.5 / 79.5 = 1.00 | +6 | +18 | 16 / 24 |
| W5 | 1.07 | 1.14 | +12 | +16 | 40 / 64 |
| W6 | 17 / 23 = **1.35** | 0.69 | +21 | +18 | 48 / 56 |
| W7 | 0.69 | 1.00 | +10 | +27 | — |

No generator allocates beyond its twin.

**Round 1′** (2026-12-11, `89cf3ebe2` on develop `7d20cdb7c`: late frame entry, VERDICTS-109; the instrument of round 0′; `research/g1b-gates/m1-r1p`). **M1 passes: every gated cell, in one complete table.**

| Workload | gcc natural | clang natural | gcc out of line | clang out of line | Frame, hand / gen |
| --- | --- | --- | --- | --- | --- |
| W1 | 12 / 12 = 1.00 | 10 / 10 = 1.00 | +5 | +11 | 16 / 24 |
| W2 | 44 / 38 = 0.86 | 37 / 32 = 0.86 | +9 | +22 | 16 / 56 |
| W3 | 24 / 18 = 0.75 | 21 / 18 = 0.86 | +7 | +3 | 40 / 48 |
| W4 | 51 / 51.5 = 1.01 | 79.5 / 79.5 = 1.00 | +6 | +18 | 16 / 24 |
| W5 | 99 / 106 = 1.07 | 87 / 97 = 1.12 | +12 | +15.5 | 40 / 64 |
| W6 | 17 / 21 = 1.23 | 78 / 40 = 0.51 | +24 | +18 | 48 / 56 |
| W7 | 85 / 59 = 0.69 | 22 / 22 = 1.00 | +10 | +27 | — |

No generator allocates beyond its twin. The margins are thin in two cells: W6 under gcc is 1.23 against 1.25, and out of line +24.0 against 24.

M2 passes. 60 sessions of round 0 and 3 repair sessions, USD 9.68:

| | H | K |
| --- | --- | --- |
| First attempt (of 180) | 176 (97.8%) | 179 (99.4%) |
| Within three rounds | 180 | 180 |
| Mean lines of passing tasks | 31.9 | 21.3 |

- **E1** passes: no first attempt of the owned-source task fails on G6 (E0942, 0 of 30).
- **E2** passes (99.4% against 97.8% − 5; 100% against 100% − 2). **E3** passes: 0.67 (E-a: 0.63).
- H's four first-attempt failures are E0926 (Opus's `flatten` ×2, `runs`, `chunks`); K's one is E0623 (Sonnet's `words`). Lines per task, H / K: `flatten` 28.3/14.1, `runs` 28.2/19.0, `chunks` 26.3/15.8, `words` 27.9/23.7, `merge` 60.4/42.3, `ramps` 20.1/13.0.

### 9.7 The scope run as measured

**2026-12-16, on the v0.2.89 release** (`yo 0.2.89`, its bundled std, x86_64 WSL2; raw results in the coordinator's `research/g-scope-run`). Not a gate (§9.3); it shapes G-4.

- **The kit** is the gate run's, extended: `scripts/eval/generators/scope/` holds `e-b/`'s six tasks verbatim and three more, `in_order` (E-a's text and harness), `tokens` (the tokenizer: the head adds `Token`, `LexError` and a fallible `read_number`, so `try` is the natural spelling) and `flatten_strs` (Q8 restated: `&ArrayList(ArrayList(String))` to `&String` items). Guides H and K are `e-b/`'s (288 and 297 words) with "six" read "nine". `run-e-b.sh`, `grade-e-b.py` and `summarize-e-b.py` take the kit as `EB_KIT`; `run-e-b.sh manual` steps one sample for an author that is not a `claude -p` session, with the same prompts, files and grades.
- **The author** was the lane agent itself (Claude Opus 5.5 in Claude Code), as the lane brief directs: one sample per arm, attempt 0 from the guide, the task and `yo context` only, then the kit's repair prompts. It is not a rate (one sample per cell, one model), and the author is not naive: it had read this plan (§2, §4, §5, §9) and wrote the three new tasks' harnesses before its attempts; it never opened `ref-H.yo` or `ref-K.yo`. `tokens`' first harness did not check (the harness's own `push_str` of a `String`, E0601); it was fixed and both arms' round 0 regraded before any repair prompt was read.

| | H | K |
| --- | --- | --- |
| First attempt (of 9) | 8 | 7 |
| Within three rounds | 8 | 9 (rounds 0/1/2: 7/1/1) |
| Mean lines of passing tasks | 32.0 | 20.3 (0.64 of H) |

Lines per task, H / K: `flatten` 29/9, `runs` 27/14, `chunks` 26/21, `words` 26/21, `merge` 48/40, `ramps` 22/13, `in_order` 27/22, `tokens` 51/34, `flatten_strs` —/9. Both arms pass `e-b/`'s six at the first attempt, as in M2.

Diagnostics by code, every round (a run that failed with no code is listed by what it did):

| Task | Arm | Round 0 | Round 1 | Round 2 | Round 3 |
| --- | --- | --- | --- | --- | --- |
| `in_order` | K | E0901 (`n := t.nodes(usize(root))`: the head's `TreeNode` is move-only) | E0944 (the recursive form; the generator borrows `t`, so no box repair) | pass (the explicit stack) | |
| `tokens` | K | wrong output, no code: every input yields nothing | pass (the slice re-read in each iteration) | | |
| `flatten_strs` | H | E0926 (`rows := self.rows`) | E0927 (`&rows(r)(c)`) | E0912 (`row.index(c)` through a local) | E0923 (`s := self.rows.index(r).index(c)` returned): no pass |

- **`in_order`.** The task's signature borrows the tree (`t : &Tree`), so G-2's `Box(I) <: Iterator` could not repair it until a box could hold a value that carries an origin (§4 "As built"; B1 landed that in v0.2.91, and E0944 now boxes it). E0944 withheld its box repair and its help offered the explicit stack first; the next round passed with §4's `walk_flat`. E0901 is not a generator rule: its help offered `derive` on a type the task fixes, or a move of an owner behind a `&` ([issue](../../issues/2026-12-16-e0901-on-a-move-only-element-behind-a-reference-offers-no-borrow.md)).
- **`tokens`.** `try` in the `gen` body (G14) was right at the first attempt. The run yielded nothing because a `&[u8]` local bound before the loop (`bytes := src.as_str().as_bytes()`) read as empty: a `&str` or `&[T]` local live across a `yield` or an `await` was a C local while its reads named its frame field, S1, [fixed on the lane's branch](../../issues/fixed/2026-12-16-a-str-or-slice-local-across-a-suspension-reads-as-empty.md). Regraded on the fix (`7a3d5ee8c`), K's round-0 file passes 8 of 9, all but `in_order`.
- **`flatten_strs` (Q8).** Arm K passed at the first attempt in 9 lines: `for(rows, row => for(row, s => yield(s)))` yields `&String` items borrowed through the captured reference, which answers Q8's restated row for a borrowed source. Arm H did not pass in three rounds: each diagnostic's help led to the next error, and its last two are [a projection bound to a local through a reference field rooted in `self`](../../issues/fixed/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field-is-rooted-in-self.md) (S2, fixed in v0.2.91); std's `ArrayListIter` returns its projection without a local, which is accepted.
- **No G6 error** (E0942) in either run, on `words` or elsewhere.

**What it changes in G-4.** E0944's help for a recursive generator that borrows now says why no box is offered and writes the explicit stack out (on the fix, `in_order`'s round-1 file reads "this generator borrows through a reference it captured, and a box holds no value that borrows: walk the recursion with an explicit stack in one generator, …") (that cli-case became `tests/cli-cases/fix-boxes-a-recursive-generator-that-borrows` in v0.2.91, when B1 let the box hold the borrow). The user page and the pack's entry say that a recursive generator that borrows is walked with an explicit stack, and that a borrowed source's elements can be yielded as references. The kit runs unchanged under `claude -p` (`EB_KIT=…/scope run-e-b.sh`) when a three-tier table is wanted.

### The decision

**Taken 2026-12-08 (VERDICTS-100): `gen` is adopted.** G-1 is a draft stacked on E-6c-2 and merges in v0.2.87 when M1 and M2 pass on its branch build. Each gate is a number, so no further verdict is needed.

| | Condition | State |
| --- | --- | --- |
| 1 | The model finds a negative row the rules cannot reject | Did not fire: 120 of 120 rows on `84f9882de` |
| 2 | The compiler's output meets §9.2 (repair rounds until it does), and a non-recursive generator does not allocate | **Merge gate M1** |
| 3 | An authorship gain, and G6 holding | **Merge gate M2**: §9.3's E1, E2 and E3. The eight-task run, in v0.2.90 on the v0.2.89 release build, shapes G-4 and gates nothing (§9.7) |
| 4 | AFA lands in a shape the lowering cannot share | Did not fire. G-1 reuses the suspension walk, the liveness, the single-pass step, the drop flags, the early-exit drops and the await graph. It does not inherit the task wrapper, the abort walk, the captures-only value or a move flag on every local |
| 5 | No program asks for generators | Answered by the maintainer's request of 2026-12-01 |

- **A gate miss is more repair rounds.** M1 and M2 stay quality bars on G-1's merge, with VERDICTS-100's thresholds exactly (including the provisional reading of M2: correctness no worse, at most 0.80 of the lines). A miss does not drop the feature: the lowering (M1), or the guides, the diagnostics and `yo explain` (M2), are repaired round by round until the bar is met, and G-1 stays a draft meanwhile. A failure of E1 reopens Q6.
- **Slip.** `gen` (G-1…G-4) and `coro` (C-1…C-4) ship in 0.3, before v0.3.0 (maintainer, 2026-12-08). If G-1 or C-1 misses its planned release, the 0.3 feature freeze (v0.2.90) and v0.3.0 move with it; nothing moves to v0.3.x. VERDICTS-100's two fall-backs and its slip rule are void (its "Amended 2026-12-08" section). LH-4 is not covered by this: it keeps [`LEXICAL_HANDLERS`](../backlog/LEXICAL_HANDLERS.md)'s own rule.
- **§6, "The general body", item 6:** a `return` inside a loop after an await already lowers (v0.2.85); G-1 covers the shape `std/http/wire.yo:643` names. **G9:** the set is kept by a flag per drop-bearing slot, AFA's `__yo_mv_` flags, not by a per-state table.

## 10. The PRs

Nothing before the decision changes the compiler's language. Releases assume AFA-7 and E-5 at v0.2.86 and follow [`POST_VBD_PLAN`](../archive/POST_VBD_PLAN.md) §4's map to v0.3.0. **The decision moved from v0.2.88 to v0.2.86 on 2026-12-01** (the maintainer asked for `gen` and `coro` in 0.3, which answers §9's condition 5) **and was taken on 2026-12-08 (VERDICTS-100): adopted.** `gen` and `coro` ship in 0.3 (maintainer, 2026-12-08): a gate miss is more repair rounds, and a slip of G-1 or C-1 moves the freeze and v0.3.0, not the features (§9, "The decision").

| PR | Release | Seed | Content | Size | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **G-0a** | now | no | This plan; the four findings below filed | S | refs check; fmt |
| **G-0b** | any time (landed in v0.2.83) | no | Delete `std/async`'s `yield` (it duplicates `yield_now`); sweep `tests/` (569 lines), `docs/` (54) and the pack (1) | S, mechanical | develop's battery; cli-diff |
| **G-0c** | v0.2.83, as filler | no | §9.1's model and corpus, taking the resume argument (§6, "The general body"); §9.2's C model; §9.3's stage E-a; §9.4's fixtures; §12's census script. Built on `v0283/gen0`; results in §9.5 | M | the corpus in `today` mode |
| **G-0d** | v0.2.85 | no | **Landed 2026-12-05** (one cause: a bound's `Item := T` never typed a trait member read through it). Fix the two blockers below. A third, `Item := &T` read as a local borrow (COROUTINES audit #2215, finding 4), landed in v0.2.83 ahead of this slot | S–M each | their probes as tests |
| **The decision** | v0.2.86 | — | Taken 2026-12-08: adopted; §9 | — | — |
| **G-1a** | v0.2.87 | A | **Built** (branch `v0287/g1a`). The suspension-kind parameter of the shared lowering, no language change. The kind is a field of each suspension point, one walk returns both kinds under one numbering, liveness answers per kind, body facts are independent fields, and the checker keeps one stack of suspendable bodies (ASYNC_GENERATORS §5, K1–K3 and K8; K4–K7 not foreclosed) | M | the empty emit-diff of `src/main.yo`; an internal test with a two-kind detector |
| **G-1b** | v0.2.87 | A | `gen` and `yield` reserved; the general body (§6); G1–G11 and G13, with G12's detection (without it a recursive generator's embedding is infinite; only its repair waits for G-2); the lowering on AFA's frame code; the drop walk; the diagnostics; `tests/generators.test.yo`. Reserving `yield` also renames every place that still spells it after G-0b: the `IoVTable` executor entry (the prelude's `yield :` field, used by `std/sys/future.yo`), the effect operation `yield : Yield` in `tests/algebraic-effects.test.yo` and in `tests/internal/formatter_fixtures/` 13 and 14, and the native I/O entry label `yield` in `tests/internal/io-native-runtime.test.yo` (below) | L | `target` mode; ASan; M1 (§9.2) and M2 (§9.3); written as a draft from the v0.2.86 cut, stacked on E-6c-2 |
| **G-2** | v0.2.88 (the borrowing recursive generator: v0.2.91, on N2d's `Box` half; slipped from v0.2.90) | A | **Built** (branch `v0288/gen2`, with G-3's G14; §4 "As built", §9.2's W8; the borrowing recursive generator in v0.2.91, branch `v0291/cells-b1`). G12's `yo fix` repair; `Box(I) <: Iterator`; the boxed-recursion row of §9.2 (the benchmarks themselves moved to G-1b). Beside it, the generic-impl matcher fix for `Box(C) <: Coroutine(R)` (COROUTINES §10, audit #2215 finding 5) | M | §9.2's boxed-recursion row |
| **G-3** | v0.2.88 (G15b: v0.2.89) | A | G14 (`try`) **built with G-2** (§5 "As built"); **G15a built** (§7 "As built": `yields`, E0948, the run-time asserts); **G15b built** (§7 "As built": the verifier's producer and consumer proofs) | M | §9.4's fixtures (three in G15a, four in G15b) |
| **G-4** | v0.2.90 (slipped from v0.2.89) | B | **Built** (branch `v0290/g4`, §8 "As built"). std converts §8's four; docs in both languages; the pack; `yo explain` for the new codes | M | develop's battery; `markdown-yo` rebuilt. The user page `docs/en-US/GENERATORS.md` (with its `zh-CN` twin) and the pack's "Suspendable bodies" entry landed with COROUTINES C-4 (v0.2.90, branch `v0290/docs`) and cover `gen` and `coro`; G-4 added §9.7's changes to them (the explicit stack for a borrowing recursion, a borrowed source's `&T` items, E0944's help and `yo explain` text) and the other pages below (`TRAITS.md`, `ERROR_HANDLING.md`, `yo-syntax.instructions.md`) |
| **G-5** | on demand | A, B | Stage 2 contracts: `seq_of`, `yielded`, `produced` | M–L | — |
| **G-6** | on demand | A, B | Leaf-direct recursion; overlapped frame fields. Async generators left this row on 2026-12-08: ASYNC_GENERATORS AG-0b…AG-3 | L each | — |

- **Seed gating.** G-1 adds two builtin names and no prelude text. std writes `gen` one release after the compiler has it (G-4). G-0b needs no seed: `yield_now` is in v0.2.80's std.
- **Order.** G-0b must land before G-1 reserves `yield`.
- **`yield` beyond G-0b.** Reserving `yield` at G-1 also hits the `IoVTable` executor entry: `std/sys/future.yo`'s `yield :: fn(io)`, `vtable.*.yield`, the prelude's `yield :` field, and the native entry label `yield` (`native_io_entry_c_name`, `tests/internal/io-native-runtime.test.yo`). G-1 renames it (to `yield_now` or similar) as a Generation A/B pair: the compiler emits and accepts the new name in A, and std and the prelude switch in B, once the seed has A. The effect operation `(yield : Yield)` in `tests/algebraic-effects.test.yo` and the formatter fixtures 13 and 14 are G-1's to rename unless E-5 has deleted them first. Done: Generation A in G-1b (v0.2.87: the native fill reads the label `yield` as `yield_now`), Generation B in v0.2.88 (the prelude's field and `std/sys/future.yo` say `yield_now`, and the compiler's reading of `yield` is deleted).
- **The general body.** Adopted 2026-11-29: G-1 builds §6's general body, with `gen` as its `(unit, T, unit)` case ([`COROUTINES`](COROUTINES.md) option (b), estimated 150–300 lines more in G-1). The `coro` surface is adopted too and is COROUTINES.md's C-1, after G-3.

**Found while probing (v0.2.80), filed with G-0a.** Probes are in `v97-probes/`; each doc has a reproducer under `issues/repros/` and its output under the v0.2.80 seed and a stage 1 of develop. They are general bugs, fixed whether or not generators are adopted.

| Finding | Probe | Severity | Blocks | Issue |
| --- | --- | --- | --- | --- |
| A function result typed `Impl(Iterator(Item := i32))`: `for` over it is E0610, and `it.next()` passes `yo check` and emits C that initialises one `Option` struct from another | `p01_impl_iterator_result.yo`, `p01b_impl_iterator_next.yo` | S2 | G-1 | [`issues/fixed/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c.md`](../../issues/fixed/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c.md) |
| `Box(Dyn(Iterator(Item := i32)))` passes `yo check`; the `Dyn` thunk for `next` casts a struct in the emitted C | `p01d_dyn_iterator.yo` | S2 | G-2 | [`issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md`](../../issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md) |
| A generic `F` bounded by `FnOnce(g : &mut ArrayList(T))` with `T` a `comptime` parameter passes `yo check`; the C passes a pointer to the wrong struct. A `.None` at `x : Option(T)` has the same cause | `p02a_generic_fnonce_sink.yo` | S2 | — | [`issues/2026-11-28-an-argument-typed-from-a-parameter-that-names-a-comptime-type-keeps-the-type-abstract.md`](../../issues/2026-11-28-an-argument-typed-from-a-parameter-that-names-a-comptime-type-keeps-the-type-abstract.md) |
| The same callback as an `Impl(FnOnce(...))` parameter: E0610, no method `new` on `ArrayList(T)`. Narrowed: any `comptime(T)` that no runtime parameter's type names leaves `T` abstract in the body, so S2 rather than the S3 VERDICTS-97 judged | `p02b_comptime_t_impl_fnonce.yo` | S2 | — | [`issues/2026-11-28-a-comptime-type-that-no-runtime-parameter-names-is-abstract-in-the-body.md`](../../issues/2026-11-28-a-comptime-type-that-no-runtime-parameter-names-is-abstract-in-the-body.md) |

No file in `std/`, `src/`, `tests/` or `docs/` spells `Impl(Iterator(` or `Dyn(Iterator(` today, which is why the first two went unseen.

**Documentation that changes at G-4** (the user docs describe only the current language): a new `docs/en-US/GENERATORS.md` with its `zh-CN` twin, which says when to push with a handler and when to pull with `gen`; `ASYNC_AWAIT.md` (`yield_now`, at G-0b); `TRAITS.md`'s iterator section; `FORMAL_VERIFICATION.md` (`yields`); `ERROR_HANDLING.md` (`try` in a `gen` body); `pack/context.md`; `.github/instructions/yo-syntax.instructions.md` (the reserved names, the `gen` form). The page is written for both heads: C-4 adds its section to `GENERATORS.md` and no second page is created; the pack has one entry, "Suspendable bodies", which G-4 writes with the `gen` line and C-4 completes. Both say what a frame holds (VERDICTS-109): "A local bound before a loop that yields is a field of the generator; a value read inside the loop and last used before the `yield` is not." G-1 has no user page to carry it; the sentence waits for G-4's.

## 11. Rejected, and open

| Alternative | Reason |
| --- | --- |
| A generator function marked by an `out : Yield(T)` parameter, with `generator(f, args)` | A new kind of function with rules for `Yield(T)` in every position a type can stand; delegation by a plain call is the unboxed cycle, and a call has no value to box. Re-examined 2026-12-08 (VERDICTS-101) with `ctl`/`unwind` gone and LEXICAL_HANDLERS adopted: stands. `Io` itself does not let a callee suspend its caller; the capability form of producing values is the push form, a handler parameter (`out : &mut H`, `where(H <: Emit)`). |
| A `gen` block with a capability parameter, `(out : Yield(T)) =>` | The same semantics plus a token that cannot be passed. Re-examined 2026-12-08 (VERDICTS-101) with `ctl`/`unwind` gone and LEXICAL_HANDLERS adopted: stands. `Io` itself does not let a callee suspend its caller; the capability form of producing values is the push form, a handler parameter (`out : &mut H`, `where(H <: Emit)`). |
| The place form: a cold value started in the consumer's frame, borrows across a `yield` legal | A started generator would not be an `Iterator`; every adapter would need a twin. Reconsidered only on §9.3's evidence |
| A function is a generator because its body contains `yield` (C#, Python, JavaScript) | The body changes the function's kind with nothing in the signature |
| Push only: the body calls the consumer (Go's range-over-func) | No `next`: no `zip`, no `peekable`, no manual stepping; an early exit is a flag the author must test |
| A resume value; Rust's `Coroutine`; Python's `send` | Not a `gen` body: `yield` takes no value back here. The two-way form is a separate `coro` block in [`COROUTINES`](COROUTINES.md) (VERDICTS-98, adopted 2026-11-29); its scope section says why a resume value is an ordinary call's argument and not the handler with a continuation that §0 here excludes |
| A completion value | A second consumer protocol beside `Iterator` |
| A `yield_all` / `yield from` form | Sugar for `for(sub, v => yield(v));`; added only on eval evidence |
| An explicit item type argument | The slot or the first `yield` already fixes it |
| Heap-allocated generator objects (C#, Python, Kotlin `sequence`, C++20 by default) | Allocation per generator; fails `heap.Tlsf` budgets for no gain |
| Stackful coroutines | Assembly per target, a stack to size, no portable wasm (VERDICTS-95 §2.4) |
| Effekt and Koka handlers | §0 |
| Only `coro`: a generator is a zero-parameter `coro` with a `unit` result, made an `Iterator` by a std adapter or by an impl the compiler writes for that shape ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md)) | It removes a word and no concept: `Iterator` stays, so a body that makes one still needs a spelling. The adapter is that spelling with a done flag, without G14, and outside the verifier's subset; the compiler-written impl changes a value's traits with a parameter count. Neither can make a `Stream`. `gen` is the compiler-written impl selected by a written word |
| A task and a channel | 580 ns per item (VERDICTS-95 `g01b`) |

Open questions:

| | Question | Position |
| --- | --- | --- |
| **Q1** | §9.2's and §9.3's thresholds | Set 2026-12-08 (VERDICTS-100), before any G-1 table: §9.2's table with its repair-round rule, and §9.3's gates E1–E3. "More reliably" is read as correctness no worse (within 5 points on first attempt) at no more than 0.80 of the lines, because E-a's 119/120 in both arms leaves no room for a 10-point margin |
| **Q2** | `Clone` for a generator whose state is `Clone` | Not on day one. A copy of a suspended generator is a fork of the iteration; wait for a use |
| **Q3** | Naming an `Impl` result type, so that an `IntoIterator` impl can name a generator as its `IntoIter` | One question with ALLOCATION_FREE_ASYNC's Q7 (naming an async function's future type). Not answered here; it bounds §8 |
| **Q4** | The spelling of a borrowing generator's origin in a signature | Whatever a borrowing future's result spells; elided means every reference parameter, as for a projection |
| **Q5** | `try` in a `gen` body: yield the error and end (G14), or an error | G14 as written (VERDICTS-97: 70%). The strict reading changes one rule and nothing else |
| **Q6** | A generator that borrows its own locals across a `yield` | The place form; only if M2's E1 (the owned-source task) fails |
| **Q7** | A `gen` expression at compile time | An error on day one: the evaluator has no suspension |
| **Q8** | Yielding a `for(&xs, x => …)` item | Needs the item to be a first-class `&(T, xs)`; today `return(x)` is E0912. Until then the cursor types stay hand-written |
| **Q9** | Async generators (`Stream`) | Designed 2026-12-08 (VERDICTS-101): [`ASYNC_GENERATORS`](../backlog/ASYNC_GENERATORS.md). `gen({ caps }(io : Io) => body)` is a `Stream`; `Stream.next` already has the shape; an aborted `next` ends the generator. AG-1 in v0.3.1 |
| **Q10** | Recursion at O(1) per item | Leaf-direct resume (C++23 `std::generator`): 3.3–6.8 ns per item in the model against 65–86. It needs an erased generator type with a third resume status. G-6, on demand |

**Recomputing a crossing local.** A local bound to a pure read of an unchanged capture (`n := buf.len()` before the loop) could be recomputed after each `yield` and leave the frame. It needs a purity fact and an immutability fact the compiler does not have. Not planned; §9.6's instrument correction has the measured cost.

### Found by the 2026-11-28 audit

The audit is [#2145](https://github.com/shd101wyy/Yo/issues/2145). Its corrections sit in the rules they belong to; these stay open.

| | Question | Position |
| --- | --- | --- |
| **Q8, restated** | Yielding a borrowed item | Q8 above is both narrower and larger than its row. Narrower: at function level a `for(xs, x => …)` item over a `&ArrayList(i32)` parameter is returned today, in two forms (seed v0.2.80); E0912 is for a by-value source, which is right, and for the closure body (Q12). Larger: under Q8 the delegation idiom `for(sub, v => yield(v))` works for owned items only, so two borrowing generators cannot compose, and none of the eight E-b tasks yields a reference (§1's `flatten` yields `x.*`, a copy). Either a G-1 prerequisite (the element's origin forwards through `for(&xs, x => …)`) or a ninth task, `flatten : &ArrayList(ArrayList(String)) -> Impl(Iterator(Item := &String))`, with its first-attempt rate in §9.3's table. Measured by the scope run (§9.7): arm K yielded `&String` from a borrowed source at the first attempt, arm H did not pass in three rounds |
| **Q11** | A repair G6 rejects: box the source | `src := Box.new(text); for(&src.*, …)` is rejected because the borrow's origin names the local `src`, though its target is the heap and the frame may move. It is the general repair for an owned source: it needs neither an owning iterator nor an index walk, the two §2 lists. It costs one origin rule (a borrow behind a `Box` local may cross a `yield`; the handle and the borrow are fields of one frame and drop newest first). Price it before E-b: a rejected row here with its reason, or repair 3 in §2 |
| **Q12** | The rule a `gen` body's captures follow | G7 says a borrowing future's. A closure's `{ xs }` capture of a reference parameter copies the reference, and the body could lend a shared copy `&mut` (S1, fixed: [`issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md`](../../issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md)); a shared copy is read-only in the body now, as G7 assumes. G-1's gate carries §1's `flatten` as a positive control on a real build |
| **Q13** | The async half | Answered: an async generator is a `Stream`, an existing colour, so §0's sentence holds for both halves. Until AG-1, an I/O-bound lazy sequence is a hand-written `Stream`, or a blocking reader in a sync `gen` body |
| **§8's exception** | The five stable-module iterators | Converting them needs the maintainer to grant an exception to the additive-only rule, by name. Until then §8 counts four |

## 12. Measuring the cost of colouring

§0's reopening condition is made measurable by one script, run on every release and reported on the roadmap.

A **colour twin** is one higher-order operation that std exports in more than one colour.

| Count | Definition | `bab404f2e` |
| --- | --- | --- |
| **T_sa** | combinator names defined both in the blanket impls over `Iterator` and over `Stream` | 7 of 25 (`collect`, `filter`, `filter_map`, `for_each`, `map`, `skip`, `take`); 201 lines on the two sides |
| **T_f** | a name whose callback returns a `Result`, beside a sibling whose callback does not | 0 |
| **T_m** | a module under both `std/sync` and `std/async` with the same exported type | 2 (`channel`, `mutex`); 2,101 lines |
| **B** | written-out stream loops (`io.await(s.next(io), io)` in a `while`) outside std | `src/` 0, `tests/` 24; the example repositories not yet counted |

- **The script.** `scripts/census-colour-twins.py`, from the prototype `v97-probes/census/colour_twins.py`. The prototype guesses T_f from `try_` and `_exn` prefixes and three of its hits are non-blocking lock variants, so the real one reads signatures from `yo context`'s index. Built by G-0c. It reads `yo context`'s index of the binary's bundled std, never with `--path` (see [`issues/fixed/2026-12-01-context-path-over-a-std-copy-degrades-and-poisons-the-bundled-index.md`](../../issues/fixed/2026-12-01-context-path-over-a-std-copy-degrades-and-poisons-the-bundled-index.md)), and stops on a degraded index. On the v0.2.82 candidate:
  - **T_sa** is 7 of 36: the index finds 36 blanket `Iterator` combinators where the prototype counted 25. The 7 twins hold 201 lines.
  - **T_f** is 0. Of 39 `try_`, `_result` or `_exn` name pairs, none has a callback that returns a `Result`.
  - **T_m** is 2, `channel` (`Channel`, `Receiver`, `Sender`, `TryRecvError`) and `mutex` (`Mutex`), 2,114 lines.
  - **B** is 0 in `src/`, 10 in `tests/` and 0 in `markdown-yo`. The prototype's 24 for `tests/` counted every awaited `next`; 14 of them are single awaits outside any `while`.
- **The baseline** is taken at the first release that has both E-3 and AFA-7: E-3 deletes the `_exn` twins and AFA reshapes `Stream`.
- **The trigger (*Judgment*; the maintainer's to set):** the scope of §0 is reopened if, within six releases of the baseline, T_sa + T_f more than doubles, or the twin lines outside the two module pairs pass 1,500, or B in the example repositories grows in three consecutive releases.
- **What generators do to it.** They remove no twin; they make one cheap. An adapter written as a generator is a body of a few lines where it is a struct and an impl today, so lines per twin should fall after G-4.
