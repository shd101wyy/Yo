# Lexical handlers: a handler is a value, an operation is a trait call, resumption is a coroutine

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** The status below holds. Not built: LH-0a's corpus (there is no `tests/handlers/`), LH-3 (the handler literal), LH-E (`scripts/eval/` has no handler kit), the rest of LH-5b's docs, and LH-6. §10 still says LH-3 is "v0.2.89 if its eval shows a gain"; the status line is right (v0.3.1 by M2). §7's `verify+` and `runtime` modes are deleted (DEFAULT_ON_VERIFICATION S6a), and since PROOF_KERNEL K0 (v0.2.92) no build proves; the interface's contract (D9, D10) is unchanged and is checked at run time.

**Status: Adopted 2026-12-05 (maintainer: M1–M8 as recommended in §12). LH-0b landed (v0.2.85); LH-1 landed with GCM-4 and LH-2 after it (v0.2.88, §8). LH-3 did not land in v0.2.89 (LH-E has not run), so it is v0.3.1 by M2. LH-4 is built for v0.2.90 (branch `v0290/lh4`): the driver rows run under ASan, and the `t01` fixture asserts at run time; COROUTINES CV-1b, built in v0.2.90, refutes it under `verify` (`tests/internal/verifier-negative.test.yo`, `coro-handler-ends-early.yo`: `clamp` refuted, `clamp_answered` proved).** The maintainer chose the direction on 2026-12-05: lexically passed, capability-passing-style, one-shot handlers, with the constraint that they must not weaken formal verification. This document is the design (Fable 5.2); §12 records the decisions. LH-0b landed in v0.2.85; LH-5a is built (branch `v0287/lh5a`); LH-5b is built for what has landed (v0.2.90, branch `v0290/docs`: tier 1, the resuming tier on `coro`, the call rule and observers; the handler literal and LH-4's evidence are not written up); LH-2 landed in v0.2.88 (observers on a concrete receiver and OB3 in #2450; OB2 and VERDICTS-114's F2 after GCM-4); LH-4 is built (branch `v0290/lh4`, §8); nothing else is. The inherited-contract defect of §7.5 (M3, LH-0b) is S1; LH-0b fixes it in v0.2.85 (`issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md`), ahead of this plan.

The fact base is `origin/develop` `8dcba322d` and 26 probe files run on a develop-built v0.2.83 binary (`yo-afa4c-cdbf3f881`) with the tree's `std` and Z3 5.1.0. Each probe named below (`p01`, `v02`, `f2`, …) is a file in the author's scratch directory `lexh-probes/`; the probe sources are not in the tree, and LH-0a's corpus (§8) is where they land. Evidence labels: **measured** (I ran it), **read** (from a plan or the source), **recalled** (another language, from memory, not re-checked today). *Judgment* marks an assessment.

This plan assumes the world its neighbours build: [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) through E-5 and E-6c (no `ctl`, no `unwind`, no effect row), [`ALLOCATION_FREE_ASYNC`](../reference/ALLOCATION_FREE_ASYNC.md) through AFA-7, [`GENERATORS`](../reference/GENERATORS.md) G-1 and [`COROUTINES`](../reference/COROUTINES.md) C-1 and C-3, the generic contract model (GCM-0 to GCM-4, [`GENERIC_CONTRACT_MODEL`](../reference/GENERIC_CONTRACT_MODEL.md), and the rulings it records), and [`REFERENCES_AND_ORIGINS`](REFERENCES_AND_ORIGINS.md) O1–O10.

Related: [`VERDICTS-96`](../verdicts/VERDICTS-96.md) (why `ctl` and `unwind` go, and the route it left open in §3), [`CAPABILITIES_AND_HANDLERS`](../archive/CAPABILITIES_AND_HANDLERS.md) (the superseded design, whose T1–T9 this plan does not adopt), [`SPEC_AND_PROOF`](../reference/SPEC_AND_PROOF.md), [`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md), [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md), [`COMPOSABLE_EFFECTS`](COMPOSABLE_EFFECTS.md) (research, 2026-12-18: what Effect-TS-style composition is over this plan's handlers; nothing adopted).

## 0. Summary

The design adds no control mechanism. It names a discipline over things Yo has or has already planned, closes the verification gaps that discipline exposes, and adds one expression form.

| Part of an effect system | In Yo |
| --- | --- |
| An effect interface | A `trait`. Its operations are its methods and its contract is their `requires` and `ensures` |
| A handler | A value of a type that implements the trait: a named type, a closure (one operation), or the new handler literal `impl(closure)` |
| Installing a handler | Binding that value in a scope |
| Finding the handler | Nothing to find: it is a parameter of the function that uses it |
| An operation the handler answers (tier 1) | A method call. It returns to its call site |
| An operation that fails | A `Result` and `try`. Errors are not effects |
| An operation that must suspend its caller and continue later (tier 2) | The caller is a `coro` body, the operation is `yield(request)`, and the handler is the code that holds the coroutine and calls `resume`. The continuation is the coroutine value, one-shot because it is move-only |
| Scope of a capability | Origins: a handler that borrows cannot outlive what it borrows, and a function lent a handler cannot keep it |
| Verification | A call through a handler is a trait call, proved from the interface's contract. Each implementation is proved against that contract once |

**What it does not give.** A handler cannot suspend a function written in direct style. A computation that is resumed later is written as a `coro` (or `gen`, or `io.async`) body, and a helper that needs to ask a resuming handler returns a coroutine that its caller steps. That is the accepted price of having no stack switching, no state-machine transform selected by a parameter's type and no second exit from a function. It is the first decision the maintainer has to confirm (§12, M1).

**Sizes.** One prerequisite soundness fix (S–M), two verifier pieces that are a slice of work GCM-4 already schedules (M each), one new expression form (M), docs and a std helper (S–M). *Judgment:* 4–5 lane-weeks in all, against 10–12 for the archived H-0 to H-4.

## 1. Motivation

**The request.** The maintainer wants handlers back in the capability-passing style of Effekt, on the one route VERDICTS-96 left open, and without the verification failures that verdict measured.

**What VERDICTS-96 found.** The deleted mechanism was capability parameters plus one checked non-local exit. All of its cost and every verification failure came from the exit: `unwind` hands a value to a function other than the one that was called, so no contract sees it (probes v01–v03 there). The capability half ("a signature says what a function can do") never depended on `ctl` and was kept.

**What a handler is for.** Sorted by what the handler does with the computation that called it (Koka's operation kinds, recalled):

| The handler… | Koka | Examples | Share of real use |
| --- | --- | --- | --- |
| answers and the caller continues | `fun` (tail-resumptive) | a clock, a logger, a random source, state, a reader of configuration, an allocator, dependency injection for tests, "ask what to do about this error" | Most. Koka's evidence-passing work exists because these dominate (recalled). In Yo they were never `ctl` handlers: they are `Io`, the allocators and trait values already |
| never returns to the caller | `final ctl`, exceptions | failure | All 96 named handlers of `src/` before E-4 were `Exception` (VERDICTS-96, read) |
| keeps the caller suspended and continues it later, once | `ctl`, one-shot | generators, an incremental parser fed by its driver, a scheduler, async | None in the tree: the deleted mechanism could not hold a continuation (read). Few programs, high value |
| continues the caller more than once | multi-shot | backtracking search, probabilistic programming | Excluded (§9) |

The first row needs no continuation at all: it is a function call on a value. The second row is `Result`. Only the third needs a suspended computation, and Yo is already building exactly that for `gen` and `coro`. So the design question is not "how do handlers capture continuations" but "what is still missing when handlers are trait values and continuations are coroutines". The probes answer it:

| Fact | Probe | Evidence |
| --- | --- | --- |
| A trait with a handler struct, a generic performer (`where(H <: Emit)`) and an erased performer (`&mut Dyn(Emit)`) check, compile and run today | `p01` | measured: `sum 20` twice |
| A handler that borrows the installer's local carries the local's origin. Writing the local while the handler lives is E0911; boxing the handler to return it is E0909; a performer that stores the handler reference it was lent is E0923 | `p02`, `p03`, `p03b`, `p03c` | measured |
| A handler lent to an `io.async` body works across an `await`; spawning that future is E0909 | `a01`, `a02` | measured: `r 3 n 2 sum 3` |
| A bundle is a struct of handler references (`&mut Dyn(Log)`, `&Dyn(Clock)`) | `b01` | measured: `n 84` |
| A closure passed to `&mut Impl(FnMut(...))` is a struct on the caller's stack and a direct `static inline` call: no allocation | `c01` | measured, read in the emitted C |
| Trait-method contracts work on a receiver in the verifier's subset: a wrong implementation is REFUTED at its `impl` with a counter-example, a call on a concrete receiver proves from the trait's contract, and the caller of a generic performer proves through the performer's contract | `v02`, `v06` | measured |
| A generic performer's own body, calling a bound's member, is a subset error: "call to an uncontracted, untyped callee" | `v02` (`deadline`) | measured |
| A struct receiver, a `&Dyn(Tr)` receiver and a closure call are outside the subset | `v01`, `v05` | measured |
| A contract that reads the handler's state through another member of the trait is a subset error | `v03` | measured |
| **An inherited trait contract is not asserted at run time, and `verify+` says it is.** A verified caller proves a divisor from it and the program stops at that division | `v04`, `v04b`, `v04c`, `f2` | measured; §7.5; fixed by LH-0b (v0.2.85) |
| The handler literal's spelling parses and formats today; the only error is the evaluator's ("impl requires a receiver type and at least one field") | `s03` | measured |
| The v01 shape of VERDICTS-96, written as a driver over a hand-written coroutine twin, trips the installer's `ensures` at run time | `t01` | measured: `ensures failed`, exit 134 |

This plan calls the first row **tier 1** (a handler that answers, §3) and the third **tier 2** (a handler that resumes later, §4). Tier 1 exists as a language feature today and is half verified. Tier 2 is G-1 and C-1. What is missing is listed in §8.

## 2. Decisions

| # | Decision |
| --- | --- |
| **D1** | **An effect interface is a `trait`.** No `effect` former and no `ctl` type former. Every existing trait with methods is already one (`Iterator`, `Reader`, `Writer`, `Hasher`) |
| **D2** | **An operation is a trait method, and a call to it returns to its call site.** Static dispatch through `where(H <: Tr)` or `Impl(Tr)`; erased dispatch through `&Dyn(Tr)` or `&mut Dyn(Tr)`. A handler has no way to end, restart or skip its caller |
| **D3** | **A handler is a value.** Three ways to make one: a named type with an `impl`; a closure, for a one-operation interface (`Fn`, `FnMut`, `FnOnce`); the handler literal `impl(closure)` (§3.4), the one new form |
| **D4** | **A handler is passed as an argument, and lent by default** (`h : &H`, `h : &mut H`). There is no implicit passing, no ambient lookup and no installation statement. Several handlers travel as separate parameters or as a plain struct of references; there are no rows |
| **D5** | **Scope is origins, and nothing else.** A handler that borrows carries the origins of what it borrows (O4, O8). A lent handler has a per-call origin (O2), so the callee cannot keep it unless its signature says so. No new second-class kind is added |
| **D6** | **Errors are not effects.** A failing operation returns `Result(T, E)` and the performer writes `try`. A handler that wants to stop its performer returns a value that says so |
| **D7** | **Resumption is a coroutine.** A computation that is suspended and continued later is a `coro` body (COROUTINES C-1): its requests are `yield`s, and its handler is whoever holds the value and calls `resume`. One-shot is ownership: `resume` borrows the coroutine `&mut`, and the value is move-only and not `Clone`. No `handle` expression, no continuation named `k`, no function that is suspendable because of a parameter (GENERATORS §0, COROUTINES C5 stand) |
| **D8** | **A contract speaks about a stateful handler through observers**: contract-free `&Self` members of the same trait, read in its clauses (§7.4) |
| **D9** | **A call through a handler is verified from the interface's contract, never from the handler** (§7.2). Each implementation owes the interface's contract once, at its `impl` (§7.3) |
| **D10** | **Every clause of an effect interface can run**, so in `verify+` an obligation that is not proved keeps a run-time assert. The prerequisite is the fix of §7.5 |
| **D11** | **The lowering adds nothing.** A static call is a direct C call, an erased one an indirect call through the `Dyn` table, a literal is a closure record, a coroutine is G-1's frame. Nothing allocates unless the source writes `Box` |
| **D12** | **`Io` and `Allocator` are unchanged.** They are lexical handlers in their erased, `Copy` form (§6) |
| **D13** | **Excluded:** multi-shot resumption, dynamic handler lookup, effect rows and effect polymorphism over suspension, deep handlers over direct-style code, implicit capability parameters (§9) |

## 3. Tier 1: a handler that answers

### 3.1 The interface, the handler and the performer

This block checks, compiles and runs today (`p01`):

```yo
{ println } :: import("std/fmt");

// An effect interface is a trait. An operation is a method.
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

// The performer takes the handler as a parameter: static dispatch.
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

- **The signature is the capability list.** `evens` can emit and can do nothing else. `yo effects` reads this without bodies, as it does for `io : Io`.
- **Three ways to take a handler**, all existing: `out : &mut H` with `where(H <: Emit)` (one copy of the performer per handler type, calls inline), `out : &mut Impl(Emit)` (the same, without naming `H`; `s02`), `out : &mut Dyn(Emit)` (one copy of the performer, one indirect call per operation).
- **The receiver kind is part of the interface.** `self : &mut Self` is an operation that changes the handler's state, and the handler is then lent exclusively. `self : &Self` is one that several holders may call; a handler shared between two concurrent tasks needs it (§5).

### 3.2 A handler that closes over the installer's state

The handler's type carries the origin of what it borrows (`p02`, runs today; `Emit` and `evens` are §3.1's):

```yo
// The handler borrows the installer's local: its type carries the origin.
SumInto :: (fn(comptime(p) : Origin) -> comptime(Type))(
  struct(total : &mut(i64, p))
);
impl(
  generic(p : Origin),
  SumInto(p),
  Emit(
    emit : (fn(self : &mut Self, v : i32) -> unit)({
      self.total.* = (self.total.* + i64(v));
    })
  )
);

// The installer: `h` borrows `total`, so `total` is readable again when `h`'s block ends.
main :: (fn() -> unit)({
  mut(total) := i64(0);
  {
    mut(h) := SumInto(total)(total : &mut total);
    evens(i32(10), &mut h);
  };
  println(`sum ${total}`);
});
```

That is a type constructor and an `impl`, thirteen lines, for one line of behaviour, and the origin parameter is the kind of annotation a model gets wrong. A one-operation interface already has the short form, a closure with a capture list (`b02`):

```yo
main :: (fn() -> unit)({
  mut(total) := i64(0);
  (i32(0) .. i32(10)).for_each({ &mut total }(v : i32) => {
    total.* = (total.* + i64(v));
  });
});
```

A closure **is** a handler literal for an interface with one operation: it is passed explicitly, it captures the installer's places, it is second-class when it borrows (E0909), and its call returns to the call site. §3.4 generalises it to interfaces with several operations.

### 3.3 Bundles

A bundle is a struct whose fields are handler references. It checks and runs today (`b01`):

```yo
Log :: trait(
  note : (fn(self : &mut Self, v : i64) -> unit)
);
Clock :: trait(
  now : (fn(self : &Self) -> i64)
);

// A bundle is a struct of handler references. It is passed like any value.
Env :: struct(log : &mut Dyn(Log), clock : &Dyn(Clock));

stamp :: (fn(env : &mut Env) -> unit)({
  env.log.note(env.clock.now());
});
```

- There is no row type, no bundle polymorphism and no rule about which bundle fits which. A function that needs two of five handlers takes those two, or a smaller struct.
- The static form is a type constructor over the two handler types, `Env :: (fn(comptime(L) : Type, comptime(C) : Type, where(L <: Log, C <: Clock)) -> comptime(Type))(struct(log : &mut L, clock : &C))`, with the performer generic over both (`b02`, runs today).
- This is what replaces bucket B of VERDICTS-96 (bundles and rows, about 2,100 lines) once E-6c deletes it: nothing.

### 3.4 The handler literal: `impl(closure)`

The one new form. It is to a trait with several operations what a closure literal is to `Fn`.

```yo ignore
main :: (fn() -> unit)({
  mut(total) := i64(0);
  mut(calls) := i32(0);
  evens(
    i32(10),
    impl({ &mut total, &mut calls }() => Emit(
      emit : (
        (v : i32) => {
          total.* = (total.* + i64(v));
          calls.* = (calls.* + i32(1));
        }
      ),
      flush : (() => ())
    ))
  );
  println(`sum ${total} in ${calls} calls`);
});

// State owned by the handler, and a handler that forwards to an outer one it captured.
counted :: (fn(inner : &mut Impl(Emit)) -> unit)({
  evens(
    i32(10),
    impl({ inner : &mut inner.*, n : i32(0) }() => Emit(
      emit : (
        (v : i32) => {
          n = (n + i32(1));
          inner.emit(v);
        }
      ),
      flush : (() => inner.flush())
    ))
  );
});
```

"Forwarding to the outer handler" is a call on a captured name. That is what *lexical* means here: which handler an operation reaches is decided by the text, never by a search.

| Rule | Statement |
| --- | --- |
| **HL1, form** | `impl(c)` with exactly one argument: a closure literal with no parameters, whose body is one trait application `Tr(member : clause, …)` (`Tr(A)(…)` for a parameterised trait; an associated type is an entry `Item : T`, as in an `impl`). It is an expression. `impl` with two or more arguments keeps its meaning |
| **HL2, type** | Each literal has its own anonymous type `L`, and `L <: Tr`. It fills an `Impl(Tr)` slot, a `&Impl(Tr)` or `&mut Impl(Tr)` parameter (bare, as a closure literal does) and a generic `H` with `where(H <: Tr)`. It is erased like any value: `dyn(&mut h)`, `dyn(Box.new(h))` |
| **HL3, clauses** | One clause per required member; a member with a default may be left out. A clause is a parenthesised closure literal whose parameters are the member's without `self`, typed from the trait. A clause has no capture list of its own and no `self`; clauses do not call each other |
| **HL4, captures** | The capture list of `c` is the handler's record, and it is exhaustive: a clause reads the listed entries and module-level items only. A literal with no list captures nothing. The entry forms are a closure's: `x`, `x : e` by value, `&y`, `&mut z` (decision 35) |
| **HL5, receiver** | A member's receiver decides what its clause may do with the record, by the closure rules: `self : &Self` is an `Fn` body (no write to an entry, no write through a `&mut` capture), `self : &mut Self` an `FnMut` body (entries are state kept across calls), `self : Self` an `FnOnce` body (may move a by-value entry out; the call consumes the handler) |
| **HL6, origins** | `L` carries the origins of its borrowing captures, by the rules of a borrowing closure as built (E0909, E0910, E0911, E0912), and follows P4 when closures become first-class. `L` is `Escapable` iff it has no borrowing capture. `Copy`, `Send` and `Sync` are judged as a closure's with the same record and bodies, the D1 reach walk included |
| **HL7, contracts** | A clause writes no `requires` or `ensures`. It inherits the member's, and owes it in its own task, as an `impl` member written as a literal does (§7.3) |
| **HL8, in a suspendable body** | Inside a `gen` or `coro` body a literal that borrows a body local may not be live across a `yield` (G6, C6). Inside an `io.async` body it may be live across an `await`: the frame is a started place (AFA §1) |
| **HL9, compile time** | A literal in a `comptime` context is an error on day one |

**Lowering.** The record is the closure environment struct: a value in the installer's frame. Each clause is one C function taking the record's address. `c01` shows the existing shape: the performer is specialised for the record type and calls the clause directly. No allocation, no table unless the source writes `dyn`.

**Diagnostics** (drafts; codes are assigned when LH-3 lands, never reserved ahead):

```text
error: this handler literal has no clause for `flush`
  help: `Emit` requires `emit` and `flush`; add flush : (() => ...)

error: `total` is not in this handler's capture list
  help: a handler literal reads only what it lists; write impl({ &mut total }() => Emit(...))

error: this clause writes `n`, and `peek` takes `self : &Self`
  help: a clause for a `&Self` operation only reads the handler's state

error: a clause cannot declare a contract
  help: it inherits the contract of `Emit.emit`; put a stronger promise on a named type's impl
```

**Why `impl` and not `handler`.** `impl` is already reserved, already means "the implementation of a trait", and its value form pairs with the type `Impl(Tr)`. `handler` is an identifier in the tree: 404 word occurrences in `src/`, 56 in `std/`, 286 in `tests/` (measured), among them the parameter labels of `std/http/server.yo` and `std/signal.yo`. A reserved builtin name cannot be bound (E0407), so reserving it renames call-site labels in std.

## 4. Tier 2: a handler that resumes later

### 4.1 Which operations need it

| A program wants | Tier | Spelling |
| --- | --- | --- |
| A clock, a logger, randomness, configuration, a test double | 1 | a trait call |
| State threaded through a traversal | 1 | a handler with `&mut Self` operations |
| "This input is bad: skip it, replace it, or stop?" | 1 | an operation that returns the decision; `.Stop` becomes `return(.Err(e))` in the performer |
| A resource bracket (`with_lock`, a transaction) | 1 | a function taking a closure |
| A lazy sequence | 2 | `gen` |
| A parser or protocol that asks its driver for the next input | 2 | `coro` |
| Cooperative tasks, a scheduler, a simulation stepped by its owner | 2 | `coro` values in a queue |
| I/O that waits | 2, built in | `io.async` and `io.await` |
| Backtracking, sampling one computation many times | none | excluded |

The test is one question: **must the caller of the operation stop, and continue only when someone else decides?** If the handler can produce the answer before returning, it is tier 1.

### 4.2 The mapping

| Effect-handler term | In Yo |
| --- | --- |
| The handled computation | A `coro` body (a `gen` body when no value comes back) |
| Performing a resuming operation | `answer := yield(request)` |
| The handler | The code that owns the coroutine value `c` and calls `c.resume(answer)` |
| The continuation | `c` itself, suspended at a `yield` |
| Resume | `c.resume(a)`: an ordinary call that returns `.Yielded(request)` or `.Complete(result)` |
| One-shot | `resume` takes `&mut self`; `c` is move-only and not `Clone` (C8). Resuming "the same continuation twice" has no spelling: after a resume, `c` is the next continuation |
| Resume later | Move `c` into a field, an `Option(C)`, a queue (`Box(Dyn(Coroutine(R)(…)))`) and resume it from there |
| Discard the continuation | Stop calling `resume` and let `c` drop. The per-state drop walk (G9) releases what the body owned. No code of the body runs |
| The value of the handled expression | Whatever the driver's own expression evaluates to. It flows to the installer's `return` like any value |

```yo ignore
// The computation: a `coro` body that asks for lines until it has a whole message.
read_message :: (fn() -> Impl(Coroutine(String)(Yield := Need, Return := Result(Message, ParseError))))(
  coro((first : String) => {
    header := try(parse_header(first));
    mut(body) := ArrayList(String).new();
    while(body.len() < header.lines, {
      line := yield(.Line);
      body.push(line);
    });
    .Ok(Message(header : header, body : body))
  })
);

// The handler: the driver. It answers each request, here by awaiting the socket between two resumes.
receive :: (fn(conn : &TcpStream, io : Io) -> Impl(Future(Result(Message, NetOrParse))))(
  io.async({ conn : &conn.* }(io : Io) => {
    mut(c) := read_message();
    mut(done) := Option(Result(Message, ParseError)).None;
    while(done.is_none(), {
      line := try(io.await(read_line(conn, io)));
      match(
        c.resume(line),
        .Yielded(_) => (),
        .Complete(r) => {
          done = .Some(r);
        }
      );
    });
    done.unwrap().map_err(e => NetOrParse.from(e))
  })
);
```

- **The parser is synchronous and does no I/O; the driver awaits.** This is the shape a handler-based design is praised for (one protocol body, any transport), reached without making the parser's functions asynchronous.
- **A `try` in the driver that fails drops `c`.** That is "the handler aborts the computation", and it is the driver's own early `return`, which E-0b and E-1v already cover. The loop ends at `.Complete`, so the coroutine is never resumed after it finished (C10's trap).
- **A helper that needs to ask** returns its own coroutine and the body steps it, forwarding requests up and answers down. The helper's frame is a field of the caller's frame (GENERATORS §4), so nesting allocates nothing. The loop is written out in v1 (COROUTINES Q6).

### 4.3 What G-1, C-1 and C-3 must provide

Everything below is already in those plans; this list is the dependency, not a new requirement, except the last row.

| Need | Where it is | Status |
| --- | --- | --- |
| Resume with a value: `yield` is an expression of the resume type | GENERATORS §6, "The general body", items 1–2 | adopted, G-1 |
| A `return` or a failed `try` from anywhere in the body | the same, item 6 | adopted, G-1 |
| Dropping a suspended body releases exactly what it owns | G9, C9 | adopted, G-1 |
| A child coroutine held across a `yield` is embedded, and a cycle is an error with a box repair | G12, C12 | G-1 detects, G-2 repairs |
| The handler may lend its own state for one step (`c.resume(&world)`), and the body cannot keep it | C16, the per-resume origin | C-1; the model's ablation rows exist (G-0c) |
| A contract at each suspension point: what the body may assume about an answer, what it promises about a request and about its result | COROUTINES §6: `accepts`, `yields`, `completes` (Dafny's `yield requires` and `yield ensures`, recalled) | CV-1, with C-3; audit #2215's items 6.2–6.4 must close first |
| The erased, storable form, for a scheduler's queue | `Box(Dyn(Coroutine(R)(…)))`, C11 | C-2, after the matcher fix |
| **New:** a driver in an `io.async` body holds a coroutine across an `await` | GENERATORS §9.1 has the positive control for a generator ("a generator as the hidden iterator of a `for` in an `io.async` body with an `await` in the loop") | LH-4: the corpus row `coro-driver-awaits-between-resumes`, and its test in `tests/coroutines.test.yo` under ASan, with the driver's early `return` and an `abort` while the coroutine is suspended in the async frame |

Not needed: a `handle` form, a continuation type, `io.await` inside a `coro` body (C13 stands), or any change to C5.

### 4.4 Several operations with different answer types

A `coro` has one resume type. An interface with two resuming operations whose answers differ (`Line` answered by a `String`, `Deadline` by an `Instant`) is written with a request enum and an answer enum, and the body matches on the answer:

```yo ignore
line := match(yield(.Line), .Line(s) => s, _ => return(.Err(.Protocol)));
```

The arm that "cannot happen" is the cost. Two things could remove it, and neither is in v1:

- **A one-step protocol contract**, `answers(c, (request, a) => P)`: the driver proves that each answer fits the request it answers, and the body assumes it. It is the smallest history contract (the previous yielded value only), and the verifier then proves the arm unreachable.
- **A derived protocol**: from a trait, the request enum, the answer enum and typed `ask` forms.

*Judgment:* wait. Both of COROUTINES §1's examples, and the parser above, have one answer type. Decide on the eval's evidence and on a real program (§11, Q5).

## 5. Ownership, origins and async

No rule is added. This table says which existing rule gives which guarantee.

| Guarantee | Rule | Probe |
| --- | --- | --- |
| A handler that borrows the installer's state cannot outlive it | the handler's type carries the origin (O4, O8); returning it is E0912, boxing it into `Dyn(Tr)` or an `Rc` is E0909 (O10) | `p03` |
| While the handler lives, the installer reaches the lent state only through it | freeze by origin (decision 42): E0911 | `p03b` |
| A performer lent a handler cannot keep it | each elided `&` in a parameter type is its own origin (O2): E0923. A performer that does keep it spells a shared origin in its signature, where the caller sees it | `p03c` |
| A future that holds a lent handler is awaited where it is made | a borrowing future is second-class (A2): E0909 at `io.spawn` | `a02` |
| Two live holders cannot both change a handler | `&mut` is exclusive: E0911 | — (the general rule) |
| A continuation is resumed at most once from a given point | `resume` takes `&mut self`; the coroutine is move-only (C8): E0901 on a use after a move | COROUTINES `t2` |
| A suspended computation cannot dangle | G6, C6 and C16: a suspended frame points only outward | G-0c's model, 120 rows |
| A handler crosses threads only when its state may | `Send` and `Sync`, structural, plus the D1 reach walk for a literal's clauses (HL6) | — |

**"Second-class" is a property of how a handler is passed, not of what it is.** A handler that owns its state (`Sum`) is an ordinary value and may be stored anywhere; nothing about it can dangle. A handler that borrows is origin-bounded. A handler passed by reference cannot be retained. The only handlers a callee can keep are the `Copy` ones handed over by value, `Io` and `Allocator`, and that is today's behaviour (§6; §11, Q7).

**Async.** Measured in `a01`; the performer captures the lent handler for the future's whole life:

```yo
Log :: trait(
  note : (fn(self : &mut Self, v : i32) -> unit)
);

// An async performer: the handler is lent for the future's whole life, across the await.
work :: (fn(generic(L : Type), log : &mut L, io : Io, where(L <: Log)) -> Impl(Future(i32)))(
  io.async({ log : &mut log.* }(io : Io) => {
    log.note(i32(1));
    io.await(sleep(Duration.from_millis(i64(1)), io));
    log.note(i32(2));
    i32(3)
  })
);
```

| Situation | Answer |
| --- | --- |
| A handler lent to an async performer | A borrowing capture, as above. The future is second-class: awaited where it is made |
| A handler a spawned task owns | Captured by value. The task is spawnable when the handler is `Escapable` |
| One handler used by two scoped children (`io.spawn_scoped`, AFA-4d) | Lend it `&`, so its operations take `self : &Self` and its state is a `Cell` or `RefCell`. Async is single-threaded per thread, so no lock is involved. Two children holding `&mut` is E0911 |
| An operation that itself does I/O | A member that returns `Impl(Future(Result(T, E)))`, as std's `Reader` and `Writer` do. Static dispatch only; through `Dyn` it returns `BoxFuture(T)` (AFA §2, the fourth rejection) |
| A handler literal built inside an `io.async` body | A slot of the frame when it lives across an `await`; it may borrow body locals (HL8) |
| A resuming handler that needs I/O | The driver awaits between two resumes (§4.2). The coroutine is a crossing local of the async frame |
| A task is aborted | The abort walk drops the frame's handlers and suspended coroutines in place. No handler code runs; cleanup is `Drop` |

**Frames and allocation.** A handler value is a field of whichever frame binds it: the C stack in a sync function, the task block in an `io.async` body. An erased handler is a two-word reference. A coroutine is a struct sized by the C compiler, embedded in its holder; `--max-frame-size` asserts on it as on an async frame. The only allocations are the ones AFA and GENERATORS already name: a spawned task block, a `Box` the source writes for recursion or for a queue.

## 6. Relation to what exists

| Piece | Relation | Change |
| --- | --- | --- |
| **`Io`** | A lexical handler in its erased form with a hand-written table: `struct(ctx, vtable)`, `Copy`, `!Send`, passed explicitly (read, `std/prelude.yo`). Its plain operations are tier 1. `io.async`, `io.await` and `io.spawn` are the built-in resuming tier, with the executor as the handler that holds the suspended frames | None. It stays a `Copy` struct: every embedded frame stores the `Io` it runs under (AFA §1). Writing your own `Io` is [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md), which is "implement this interface", the same act as writing any handler |
| **`Allocator`** | The same shape, `Send` | None |
| **`Result` and `try`** | Errors are not effects (D6), for the three reasons of VERDICTS-96: a failure in the result is a value the `ensures` already describes (v04 there); std has one failure mechanism; a handler that ends its caller is `unwind`. A recoverable failure is a tier-1 operation that returns the decision | None |
| **`gen`** | A `gen` body is the performer of a one-operation effect whose operation takes a `T` and answers `unit`, and its consumer is the handler. That reading explains it and adds nothing to it: there is still no `Yield(T)` value (GENERATORS §1) | None |
| **`coro`** | The general resuming body (D7) | None; §4.3 lists what this plan relies on |
| **Closures** | `Fn`, `FnMut` and `FnOnce` are the one-operation interfaces, and a closure literal is the one-clause handler literal. HL1–HL9 reuse the capture list, the record, and the receiver-kind rules | The literal generalises them; nothing is replaced |
| **Trait contracts** | The interface's contract (variance and inheritance, V6 task 1) | The run-time gap of §7.5 is fixed; observers are added (§7.4) |
| **The generic contract model** | Makes "one trait member for every `H`" true, which is what lets a performer be proved once (GCM ruling 5) | LH-1 is a slice of GCM-4 |
| **`yo effects`** | Reads capability parameters from signatures | Lists trait-typed handler parameters too (LH-5a, v0.2.87) |
| **Effect rows, `IoExn`, bundles** | Deleted by E-6c | Not replaced (§3.3) |

**What can be deleted or unified as a result: nothing in the compiler, and that is the point.** The plan's saving is what it keeps from being built: a `ctl` type former, a `handle` expression, a continuation type, evidence parameters, a status return on every capability-taking function, and the verifier's exception lever. The one unification is conceptual and shows up in the docs: closures, `Io`, allocators, iterators' consumers and coroutine drivers are one idea with one set of rules.

**What this plan amends.**

- GENERATORS §0 said "Yo will not add algebraic effects or general handlers" (agreed 2026-11-28). The maintainer approved the replacement on 2026-12-05 (M7), and it is applied there: "Yo's handlers are lexical ([`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md)): a trait value passed by argument, and a `gen` or `coro` body stepped by its holder. No continuation is a value apart from the coroutine itself, and no function is suspendable because of a parameter." The three consequences listed under it stand unchanged, and so does the accepted cost: colouring. This plan removes no colour twin; §12 of GENERATORS keeps measuring.
- COROUTINES §0's "It is not an effect handler" stays true of the mechanism (no lookup, no non-local exit); add a pointer here for the pattern.
- ERRORS_AS_VALUES §7's `CAPABILITIES.md` page gains the handler pattern when it is written at E-5.

## 7. Verification

### 7.1 Where it stands today (measured)

| Shape | Today | Probe |
| --- | --- | --- |
| A wrong implementation on a subset receiver | REFUTED at the `impl`, with a counter-example (`impl-inherits@…:now/ensures#0`, `floor = …, self = …`) | `v02` |
| A call on a concrete subset receiver | proved from the trait's contract | `v02`, `v06` |
| The caller of a generic performer | proved through the performer's contract (`2 obligation(s) proved`) | `v02` |
| A generic performer's body | `subset`: "call to an uncontracted, untyped callee" at `clock.now(floor)`. Proved since LH-1 (v0.2.88) | `v02` |
| A struct handler, a `&Dyn(Tr)` handler | `subset`: "parameter outside the integer/bool/array subset". Since LH-1 the `&Dyn(Tr)` performer proves; a struct handler stays outside (S5) | `v01` |
| A closure handler | `subset`: "call to an uncontracted, untyped callee" | `v05` |
| A clause that reads another member (`self.count()`) | `subset`: "call to a callee without contracts (not spec-transparent…)" | `v03` |
| A clause-less impl's inherited `ensures` at run time | not asserted | `v04`, `v04b` |

Nothing above is a silent `ok`. What is missing is reach, plus one soundness defect (§7.5).

LH-0b (v0.2.85) moved two rows: a clause-less `impl` member written as a literal now asserts the inherited contract at run time, and its refutation is reported on the literal's own task, not an `impl-inherits@…` task; a member bound to a named function that declares no clause is E0633 (§7.3).

### 7.2 How a call through a handler is verified

Let `h` have a type the body knows only through a trait: `h : &H` or `&mut H` with `where(H <: Tr)`, `&Impl(Tr)`, `&Dyn(Tr)`. Let `op` be a member of `Tr` with `requires(P)` and `ensures(Q)`. For the call `r := h.op(a)`:

1. **Resolve.** `op` is `Tr`'s member. Under the contract model this is the same member for every `H`, so the body is proved once (GCM ruling 5). A `duck(H)` binder is verified per instantiation instead, and reported so.
2. **Prove `P`** with the arguments substituted, on the caller's path condition. An observer in `P` (§7.4) is applied to the current term for `h`.
3. **Rebind.** If the receiver is `&mut`, `h` becomes a fresh term; each `&mut` argument likewise. If the receiver is `&`, `h` is unchanged. Nothing else changes: the caller holds the only access to everything it can name (the handler's own referents are frozen to everyone else while it lives, §5), so the frame rule is the one a contracted call already has.
4. **Assume `Q`** over the result and the new term, with `old(…)` reading the term before the call.
5. A handler value itself is **opaque**: passed on, lent, never read or compared, as `Box(Dyn(…))` values are since E-1v.

This is the rule the verifier applies today to a contracted callee and to a list method, with the callee's contract taken from the trait. It does not look at any implementation, so the erased and the static performer are proved by the same task.

On a concrete receiver (the installer's side) the contract is the implementation's own, which implies the trait's by §7.3. This is what the verifier does today (`v02`, `v06`).

### 7.3 What each implementation owes

Existing machinery (V6 task 1), unchanged:

- An `impl` that declares clauses owes `trait.requires ⇒ impl.requires` and `impl.ensures ⇒ trait.ensures` (the `impl-variance@…` task), and its body owes its own clauses.
- An `impl` member written as a literal and declaring none inherits the trait's clauses, registered under the literal as declared ones: its body owes them in its own task, and asserts them at run time. A member bound to a named function cannot inherit; one that declares no clause is E0633 (LH-0b).
- A handler literal's clause is the second case (HL7).

So the proof is modular in both directions: a performer never depends on a handler, a handler never depends on a performer, and adding a handler adds only its own tasks.

### 7.4 Observers: contracts about a stateful handler

A logger that promises "the count grew by one" has to name the count. The trait declares it as a member, and the clauses read it:

```yo ignore
Counter :: trait(
  // An observer: `&Self`, no contract. Its meaning is its body in each impl.
  count : (fn(self : &Self) -> i64),
  tick : (
    fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) ->
      unit
  )
);

twice :: (
  fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) ->
    unit
)({
  c.tick();
  c.tick();
});
```

| Rule | Statement |
| --- | --- |
| **OB1** | An observer is a member with a `self : &Self` receiver, no `&mut` parameter, a result and no `requires` or `ensures`, that a clause of a member of the same trait reads. A clause of a function bounded by the trait may read it and does not make one. Any other member in a clause is the existing error (a contracted function is not callable from a specification, SPEC_AND_PROOF §4.2) |
| **OB2** | On a receiver known only through the trait, an observer is an uninterpreted function of the receiver's term: equal terms give equal results, and nothing else is known |
| **OB3** | In each `impl`, an observer's body must be a legal `logic` body over `self` (one expression, no loop, no assignment, no `unsafe(...)`, no module-level `mut`, no call outside §4.2's table, the callees transitively). This is checked in every mode. On a concrete receiver the observer means that body |
| **OB4** | An observer is executable, so a clause that calls one can run, and D10 holds |

**As built (LH-2, v0.2.88).** OB1 needs a definition that an `impl` can be checked against, so a member is an observer when it has the signature (a `self : &Self` receiver, no clause) *and* a clause of a member of the same trait calls it on a `Self`-typed parameter. Taken alone, the signature would make every `impl` of `PartialEq.eq`, and of every other contract-free `&Self` member, subject to OB3. A bounded function's clause may read an observer of its bound; a contract-free member that no clause of its trait reads stays outside the subset there, since no `impl` of it was checked to be a function of its receiver. OB2 is `_observer_app_term` in `src/verifier/vc.yo`: one uninterpreted function per member and argument sorts, reached through GCM-4's bound-member record, which now also records observers. OB3's form error is E0637. On a concrete receiver the observer is A3's spec-transparent call: the verifier now resolves a method callee through the call node, which also fixes the misleading reason of §8's third finding. VERDICTS-114 ([`../verdicts/VERDICTS-114-lh2-observer-definition.md`](../verdicts/VERDICTS-114-lh2-observer-definition.md)) confirmed this definition and found that E0637 checked only the body's form, so an observer that called an impure function gave a false proof through a bound (`issues/fixed/2026-12-12-an-observer-that-calls-an-impure-function-gives-a-false-proof.md`). With its F2 (`v0288/lh2b`), the signature also has no `&mut` parameter and a result other than `unit`. E0637 walks the evaluated body and each callee's body transitively. A callee may be an operator, a field read, a value former, a `logic` function, the list model's `len`, `is_empty` or `get`, an observer through a bound, or a contract-free function that passes the same check. A contracted function, a function value, an `extern` function, `unsafe(...)` and a read of a module-level `mut` are errors. A callee is judged when E0637 reaches it, never when its module is summarized (`issues/fixed/2026-12-13-the-observer-callee-memo-raised-check-rss-past-the-ratchet.md`): through its ExprInfo where its body was evaluated into the table at hand, else through its names, which resolve in the environment its module's finished walk keeps or, for a generic `impl`'s member (whose body is evaluated only at its specializations), in the `impl`'s, the callee's own binders and parameters included. A builtin type name applied to a value, a type applied to its type arguments, a leading-dot variant path, a variant qualified by its enum or by a generic enum's type constructor (by that constructor's own variant set), and the list model's reads are what they are in an evaluated body (`issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-conversion.md`, `issues/fixed/2026-12-13-a-callee-judged-by-its-names-is-e0637-for-a-type-qualified-variant.md`). A field read there has the type the receiver's struct declares for the field, so a list read on a field of a generic `impl`'s receiver, `self.xs.len()` on `xs : ArrayList(T)`, is the list model's read (`issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-list-read-on-a-field.md`). A callee that the names still do not resolve is an error: it fails closed.

This extends SPEC_AND_PROOF §4.2's row "executable, no contract, functional body" from a function to a trait member. A `logic` member (erased, for a ghost model such as "the sequence of everything logged") is the natural next step and is not in v1 (§11, Q3).

**What the installer learns.** After `evens(n, &mut s)` with `s : Sum`, the performer's `ensures` speaks through observers, and on the concrete `Sum` they mean their bodies, so the installer gets a fact about `s.total`. For a handler that *borrows* installer state (§3.2, a literal with `&mut total`), v1 is weaker: when the handler's loan ends, the lent places are unknown. The installer that needs a proved fact owns the state in the handler and reads it back. Tracking a reference field through the record is listed in §8 as on demand.

### 7.5 The run-time side, `verify+`, and a false proof found while probing

D2 of DEFAULT_ON_VERIFICATION: the default mode is `verify+`, and its promise for an obligation it cannot prove is that the run-time assert stays. An interface's clauses are built from executable expressions and observers (OB4), so they can run. A clause with a quantifier cannot, here as anywhere: no mode splices it, and a result that rests on it unproved is capped (DEFAULT_ON_VERIFICATION S0, S2).

| Obligation | Refuted | Not proved (solver limit, or outside the subset) |
| --- | --- | --- |
| `op`'s `requires` at a call through a handler | the build fails, with the counter-example | The implementation's entry assert runs. It checks the implementation's own `requires`, which the trait's implies (§7.3), and that is enough: everything the caller goes on to assume is the `ensures`, which holds whenever the implementation's `requires` did |
| An implementation's `ensures` (declared or inherited) | the build fails | The assert on every `return` of the implementation runs (E-0b) |
| A performer's own `ensures` | the build fails | Its assert on every `return` runs |
| `verify` mode | the build fails | the build fails |

**The second row was false for an inherited contract, until LH-0b (v0.2.85).** Measured before it:

- `v04b`: two wrong implementations of `Clock.now` with `ensures(t >= floor)` on the trait. The one that repeats the clause stops with "ensures failed"; the one that inherits it prints `1` for a floor of 100.
- `v04c`: the same under `Pragma.VerifyOrAssert`. The report says `subset impl-inherits@…:now` and "(verify+ fallback: the runtime assert stays)". The binary prints `d 1` and exits 0.
- `f2`: one `verify+` module. The implementation's body is outside the subset and breaks the promise; `share` divides by `clock.now(i64(1))`.

```yo
pragma(Pragma.VerifyOrAssert);

Clock :: trait(
  now : (fn(self : Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);

Cell :: struct(v : i64);

// Its body is outside the subset and breaks the promise. It declares no clause, so it inherits the trait's.
impl(
  i32,
  Clock(
    now : (fn(self : i32, floor : i64) -> (t : i64))({
      c := Cell(v : i64(self));
      c.v
    })
  )
);

// Proved from the interface's contract: the divisor is at least 1.
share :: (fn(clock : i32, total : i64, requires(total >= i64(0)), ensures(r <= total)) -> (r : i64))({
  d := clock.now(i64(1));
  total / d
});
```

`share` is `ok`, "3 obligation(s) proved". `share(i32(0), i64(10))` stops with "integer division or remainder by zero (at main.yo:25:10)". v0.2.83 still emits that guard; S6b erases it. This is VERDICTS-96's F8 with a different exit: the verifier registers the inherited clauses for its own task, and the run-time lowering does not splice them into the method.

It is not caused by this plan, and it is its first prerequisite (LH-0b). The fix: a clause-less impl method, and a literal's clause, get the trait's clauses spliced exactly as a declared clause is, on entry and on every `return`. LH-0b does this in v0.2.85 (`issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md`): a literal that declares no clause carries the trait's clauses as its own, and a member bound to a named function that declares none is E0633.

### 7.6 The resuming tier

- **`c.resume(a)` is a call.** Its contract is the creating function's `accepts`, `yields` and `completes` (CV-1). The driver proves `accepts` at each resume and assumes `yields` in the `.Yielded` arm and `completes` in the `.Complete` arm. The body assumes `accepts` at its parameter and at each `yield`, and owes `yields` at each `yield` and `completes` at each `return` and at its end.
- **Every way out of a resume is a return to the direct caller** (COROUTINES §0): a `yield`, a `return`, a failed `try`, the body's end. A panic ends the process.
- **Discarding is a drop.** It creates no obligation and no assumption. `completes` is assumed only in an arm that received `.Complete`, so a computation that was abandoned never had anything promised on its behalf.
- **The installer's own `ensures`** sees the driver's value like any other. `t01` is VERDICTS-96's v01 in this shape: the driver's handler arm ends the computation early with 99 under `ensures(r <= i32(10))`, and the run-time check fires where v01 printed 99.
- **Until CV-1**, a `coro` body is `subset`, never a silent `ok` (CV-0).

### 7.7 Why each failure VERDICTS-96 measured does not recur

| What VERDICTS-96 found | Here |
| --- | --- |
| **v01, v01c.** A handler's `unwind(99)` leaves the installer past its `ensures`; under `verify+` the report says the assert stays | No handler can make a function exit. An operation returns to its call site (D2); the installer's value reaches its `ensures` on a `return` (E-0b). The driver twin fails the check (`t01`) |
| **v02, v03.** A verified caller proves an index and a divisor from a contract a handler's `unwind` broke | A function has one kind of exit, and the `ensures` describes the value on it. The remaining instance of this shape is §7.5, which is a missing assert, not a second exit, and is fixed first |
| **v11, v12.** An early `return` skipped the run-time `ensures` | Fixed by E-0b and E-1v; unrelated to handlers |
| **v01's subset error at the handler literal** ("uncontracted, untyped callee") | A handler's operations are impl methods with the interface's contract. A literal's clause inherits the interface's contract and owes it in its own task (HL7) |
| **"The `unwind` half is not local":** the value is produced in another function and delivered to a frame chosen at run time, so verifying the installer means tying a statement in the literal to the installer's `ensures` and forgetting everything the callee could reach | Nothing is delivered across frames. A performer either returns, and its `ensures` holds, or it is a coroutine suspended at a `yield`, a named point with a `yields` clause. The verifier never havocs "whatever the callee reached before it stopped" |
| **"A second path that owes nothing, and the only one the program survives"** (SPEC_AND_PROOF §2.1) | No path is added. The paths are `return`, panic, and for a coroutine a `yield`, which is a return of `resume` |
| **96 installers outside the subset; lever L2 (about 1,000 verifier lines) for the normal path only; `throws(P)` undesigned** | An installer is a function that builds a value and makes calls. No lever specific to handlers exists; LH-1 is GCM-4's widening of the abstract scope |
| **"Use inside a specification: never"** (a function that takes a handler means what its caller's value makes it mean) | Still never spec-transparent, and that stays (§7.8). A specification speaks through the interface's contract and its observers |
| **"The handlers of (e): outside the subset; a protocol specification is research"** | The per-step forms are designed (CV-1) and are Dafny's known form. Whole-history protocol contracts stay outside (§7.8) |
| **New defect classes of (d)+(e):** continuation affinity; borrows across a perform; boxed recursion; suspendable closures through generic higher-order functions | Affinity is a move-only value (E0901). Borrows across a suspension are G6, C6 and C16, modelled with ablations in G-0c. Boxed recursion is G12. The fourth is excluded (C5) |

### 7.8 What stays outside the subset

Each is reported as `subset` or `outside-subset`; none is a silent `ok`.

- **Until the named piece lands:** a struct handler's own method bodies (S5's struct subset; until then the asserts of §7.5 are their check); a `coro` body (CV-1).
- **In v1, by design:**
  - a handler whose state is behind a `Cell` or `RefCell` (`&Self` operations that change state): its observers read through a cell;
  - a closure handler: `Fn` types carry no contract; an interface that needs one is a trait (§11, Q6);
  - an operation that returns a future: an `io.async` body is outside the subset today;
  - facts about installer state that a borrowing handler changed (§7.4);
  - whole-history properties of a resuming handler: that an answer fits its request (§4.4), that a driver resumes until completion, that a scheduler is fair (CV-2);
  - facts carried through `Box(Dyn(Coroutine(…)))`: the per-step clauses are dropped at the erasure (COROUTINES §6, ruling 2).
- **Never:** a function that takes a handler as a spec-transparent function.

## 8. The pieces

Sizes: S up to two days, M up to a week, L one to two weeks. Lanes are those of `plans/README.md`.

| PR | Content | Size, lane | Depends on | Seed | Tests and probes |
| --- | --- | --- | --- | --- | --- |
| **LH-0a** | This plan in `plans/backlog/`, adopted; the amendment of §6 applied to GENERATORS §0; the roadmap and README entries. The S1 finding below is LH-0b's, fixed in v0.2.85; the two S3 findings and `tests/handlers/corpus/` with `corpus.tsv` in `today` mode, from the probes (G-0c's shape), follow as a separate PR | S, any | — | no | refs check; fmt; the corpus parses and each row gives its recorded verdict |
| **LH-0b** | §7.5: an inherited trait contract is asserted at run time, on entry and on every `return`, for static and `Dyn` dispatch; the `verify+` report is true. A trait-dispatched call in a verified module uses the trait's contract when the implementation lives in another module | S–M, E | — | no | `v04`, `v04b`, `v04c`, `f1`, `f2` as fixtures: each wrong handler stops at its `ensures`; `scripts/verify-both-modes.py` gains a trait-inherit fixture. Landed in v0.2.85: `tests/cli-cases/contracts-runtime-inherited`, `tests/contracts-inherited.test.yo`, `tests/internal/verifier-trait-variance.test.yo` |
| **LH-1** | §7.2 on abstract receivers: a bound's contracted member called in a generic body, on an `Impl(Tr)` parameter and on a `&Dyn(Tr)`/`&mut Dyn(Tr)` receiver; a handler value as an opaque parameter | M, E | GCM-3 (a body's member resolves through its bound); it is the contracted-member slice of GCM-4 | no | `v01`, `v02` performers prove; a performer that breaks its own `ensures` is refuted with a counter-example; a `duck(H)` performer is reported per instantiation. **Landed in v0.2.88 with GCM-4** (`plans/reference/GENERIC_CONTRACT_MODEL.md`, "GCM-4"): `v01`'s `deadline` and `deadline_dyn` and `v02`'s generic performer prove; `tests/spec/fixtures/{valid/generic-bound-member,negative/generic-bound-member-false,negative/generic-duck-performer}.yo` |
| **LH-2** | §7.4: observers (OB1–OB4), the `&mut` receiver rebinding, the check of an observer's body at each `impl` | M, E | LH-1 | no | `v03` proves; a `tick` that adds two is refuted; an observer with a loop is a form error; an observer that calls an impure function is E0637 (VERDICTS-114 F2, `p1-impure-observer.yo`); the clause runs in `runtime` mode. **Landed in v0.2.88**: `tests/spec/fixtures/{valid/observer-concrete,valid/observer-generic,valid/observer-calls,negative/observer-tick-adds-two,negative/observer-generic-false}.yo`, `tests/cli-cases/{observers-form-and-run-time,an-observer-calling-an-impure-function-is-e0637}` |
| **LH-E** | The authorship eval for the literal, on G-0c's harness (`scripts/eval/generators/`): four tasks (a sink that sums, a logger with two operations and a count, a decorator that forwards, a test double for a clock), each as a named type with an `impl` and as a literal; three models of different sizes, ten samples per cell; first-attempt pass, repair rounds, lines | S, D | a draft build of LH-3 | — | decides LH-3's release (§10) |
| **LH-3** | The handler literal: HL1–HL9, the anonymous type and its impl registration, the clause typing, the diagnostics, the lowering on the closure record, `yo fmt`, the LSP's hover and `yo doc` | M, A | the closure capture machinery as built; nothing in std | A only: `impl` is already reserved and no prelude text changes; std may use it one release later | `tests/handlers.test.yo`; the corpus in `target` mode (negative rows: a missing clause, an unlisted capture, a write in a `&Self` clause, a clause with a contract, a borrowing literal returned, boxed, spawned, live across a `yield`); ASan; an emit-diff of `src/main.yo` with no change |
| **LH-4** | The resuming tier's evidence: corpus rows for the driver patterns (answer in a loop; finish early, the body's owned locals dropped; store in an `Option(C)` and resume later; a driver in an `io.async` body awaiting between resumes); the `t01` shape as a `coro` with CV-1 clauses; a std `drive` helper only if a use exists | S–M, A and E | C-1, C-3 | no | the rows run under ASan; the `t01` fixture is refuted under `verify` and asserts under `runtime`. **Built (branch `v0290/lh4`)**: four corpus rows, `tests/generators/corpus/coro-driver-{answers-in-a-loop,finishes-early,resumes-from-option,awaits-between-resumes}.yo`, with their reference-model verdicts and runs, each run under ASan and LSan as a "the resuming tier" test of `tests/coroutines.test.yo`; `t01` with `accepts`, `yields` and `completes` is `tests/spec/fixtures/negative/coro-handler-ends-early.yo`, and `tests/cli-cases/contracts-runtime-coro-handler-ends-early` stops at its `ensures`. Under `verify` CV-1b (v0.2.90) refutes `clamp` and proves `clamp_answered` (`issues/fixed/2026-12-15-a-caller-of-a-coroutine-function-with-per-step-clauses-blames-an-uncontracted-callee.md`). No `drive` helper: no function in `std/`, `src/` or the corpus would call one, and each driver pattern exits its loop differently |
| **LH-5a** | `yo effects` complete (VERDICTS-101): a full type walk; the kind `handler` for an abstract trait-typed parameter or field, naming its traits; `lazy` and `suspends` for a result; methods and trait members listed; a generic function reported once | S–M, D | E-6c-2 | no | three cli-cases; `CAPABILITIES.md` in both languages. Built (branch `v0287/lh5a`): `tests/cli-cases/effects-handlers`, `effects-results-and-walk`, `effects-methods-and-traits`. The methods of a generic type (a type constructor's impls) are not listed yet |
| **LH-5b** | Docs in both languages: `CAPABILITIES.md` gains "Handlers" (tier 1 as it exists at E-5; the literal and the resuming tier when they land); `TRAITS.md`, `CLOSURES.md`, `FORMAL_VERIFICATION.md` (the call rule, observers); the pack; `yo-design.instructions.md` (the "Handlers (`ctl`, `unwind`)" section is replaced); `yo explain` for the new codes | S–M, D | each part follows its piece | no | `scripts/check-docs.py`. **Built** (v0.2.90, branch `v0290/docs`): `CAPABILITIES.md` "Handlers that suspend" (the resuming tier on `coro`, a driver that answers with a tier-1 handler) and "Proving against a handler's contract"; `TRAITS.md` "A trait as an interface"; `CLOSURES.md` "A closure as a handler"; `FORMAL_VERIFICATION.md` "A coroutine's steps" (the call rule and observers were written with LH-1 and LH-2); the pack's handler bullet; `yo-design.instructions.md`. No new code: E0633 and E0637 were explained with LH-0b and LH-2. Left: the literal (LH-3) and LH-4's driver patterns |
| **LH-6** | On demand, each on a program that asks: the one-step protocol contract or a derived protocol (§4.4); delegation sugar (COROUTINES Q6); `logic` members of a trait; installer-side facts through a borrowed capture; std interfaces for ambient authority (a clock, randomness, the environment) | M–L each | — | — | — |

*Judgment on size:* LH-0b 100–200 lines; LH-1 300–500 and LH-2 300–400 in the verifier; LH-3 600–900 across the evaluator and codegen, most of it shared with closures. Not measured.

**Found while probing (v0.2.83 develop build).** The first two are fixed by LH-0b (v0.2.85): `issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md` and `issues/fixed/2026-12-05-a-verified-caller-misses-the-contract-an-impl-in-a-runtime-module-inherits.md`. The third is fixed by LH-2: `issues/fixed/2026-12-05-a-clause-calling-a-contract-free-method-blames-a-recursive-logic-function.md`.

| Finding | Probe | Severity | Blocks |
| --- | --- | --- | --- |
| A clause-less impl method does not assert the trait contract it inherits; `verify+` reports "the runtime assert stays"; a verified caller in the same module proves a divisor from it and the program stops at the proved division | `v04`, `v04b`, `v04c`, `f2` | **S1** (a false proof, as F8 was) | everything here; LH-0b. **Fixed in v0.2.85** |
| A verified caller does not see the trait's contract when the clause-less implementation is in a `runtime`-mode module: "call to a callee without contracts" | `f1` | S3 (a lost proof, sound) | LH-0b. **Fixed in v0.2.85** |
| A clause that calls a contract-free member on a concrete receiver is refused as "recursive logic function without a resolvable body": the text names the wrong cause | `v03` | S3 | LH-2 replaces it. **Fixed in v0.2.88** |

## 9. Deliberately excluded

| Excluded | Why | What would reopen it |
| --- | --- | --- |
| **Deep handlers over direct-style code**: a handler that suspends a performer which was not written as a suspendable body (the archived T2 and H-3; Effekt's and Koka's general case) | In C11 without stack switching, every frame between the performer and the handler must be a state machine, chosen by a parameter's type. That is a status return on every capability-taking function, suspendable closures through generic higher-order functions (the archived H-6, "where Rust's effect generics and Zig's colourless async stalled"), and a function whose callers cannot tell from its body whether a call returns once. It is also what the verifier cannot treat as a call | (1) GENERATORS §12's colour-twin trigger fires. (2) A census of written-out delegation loops in std and the example repositories passes a number the maintainer sets (*Judgment:* 20). (3) A program must turn a push-style API it does not own into a pull-style one. Any of these reopens it with the frame code of G-1 as the base, and with a verification design as an entry condition |
| **Multi-shot resumption** | A frame is move-only and owns values with drop glue; copying a suspended frame forks its owned state (GENERATORS Q2). OCaml 5 chose one-shot for the same reason and checks it at run time (recalled); Yo checks it by ownership | A program that needs it (search, sampling) and a `Clone` rule for a frame whose crossing locals are all `Clone` |
| **Dynamic handler lookup, implicit capability parameters** | Explicit over implicit. A signature that omits a capability cannot be read by `yo effects`, by a model or by the verifier | Not expected |
| **Effect rows; polymorphism over whether a callee suspends** | Bucket B was about 2,100 lines and lost three designs to the bundle seam (VERDICTS-94 §5). The minimal form that stays is an ordinary bound, `where(H <: Tr)`: polymorphism over *which* handler | With deep handlers only |
| **A `handle` expression and a continuation named `k`** | The driver's `match` on `resume` is that expression, and `c` is that name | Delegation sugar, on the eval's evidence |
| **A handler that ends its caller** | It is `unwind` | Not expected: VERDICTS-96 |
| **A capability caste** (a type that is second-class whatever it holds) | Origins already bound every handler that can dangle; a caste would be a second escape analysis | Authority scoping as a product requirement (§11, Q7) |
| **A blanket bridge from `Fn` to one-operation traits**, or the reverse | Two blanket impls of one trait are E0612 (TRAIT_COHERENCE rule 3) | A use |

## 10. Schedule

Against the roadmap of 2026-12-04. A row is a target, not a gate.

| Release | Lexical handlers | Beside |
| --- | --- | --- |
| v0.2.85 | LH-0a; LH-0b | GCM-1; G-0d |
| v0.2.86 | LH-5b's first part, inside E-5's `CAPABILITIES.md`: tier 1 as it exists | E-5, E-6c-1; the generators decision (taken: adopted) |
| v0.2.87 | LH-3 written as a draft PR; LH-E runs on it; LH-5a (after E-6c-2) | GCM-3; G-1 |
| v0.2.88 | LH-1 (inside GCM-4); LH-2 | GCM-4; G-2, G-3 |
| v0.2.89 | LH-3 merges if LH-E shows a gain and lane A has room; otherwise v0.3.1 (it did not: v0.3.1) | C-1, C-3 |
| v0.2.90 | LH-4; LH-5b, with C-4's docs | the 0.3 freeze |
| v0.3.x | LH-6 on demand; LH-3 if it slipped | — |

- **Earliest release with a true claim.** v0.2.88: "a handler is a trait value passed by argument, and a function that uses one is proved against the interface's contract". The literal is v0.2.89 at the earliest. The resuming tier is as early as `coro` (v0.2.89–90).
- **`gen` was adopted on 2026-12-08**, and `gen` and `coro` ship in 0.3 (maintainer, same day), so a G-1 gate miss does not move `coro`. If G-1 or C-1 slips, the 0.3 freeze and v0.3.0 move with it, and tier 1 is unaffected. LH-4 is not part of the directive and keeps this plan's own rule (§10's table: it depends on C-1 and C-3).
- **Lane E is the constraint.** v0.2.88–89 already hold GCM-4, G-3, CV-1 and S4. LH-1 is not extra work: it is the part of GCM-4 that makes a contracted bound member usable, specified here. LH-2 is extra, and slips to v0.3.1 before anything else of lane E's does.
- **The 0.3 surface.** If LH-3 lands by v0.2.89, "the handler literal `impl(closure)`" joins the list under "v0.3.0 is the final 0.3 surface". If not, 0.3's sentence is the v0.2.88 claim, which adds no syntax.

**ROADMAP line** (lane A, after the coroutines sentence; detail stays here):

> Lexical handlers (`LEXICAL_HANDLERS`): a handler is a trait value passed by argument and proved against the interface's contract (v0.2.88, with GCM-4); a resuming one is a `coro` and its driver; the handler literal `impl(closure)` in v0.2.89 if its eval shows a gain; no new control mechanism.

## 11. Open questions

| | Question | Recommendation |
| --- | --- | --- |
| **Q1** | The literal's spelling | `impl({ caps }() => Tr(op : (clause), …))`. It parses and formats today (`s03`), reserves no word and pairs with `Impl(Tr)`. Rejected: `handler(…)` (reserving it renames std parameter labels, §3.4); a capture list per clause (two clauses cannot both hold `&mut total`); an anonymous `struct` with a local `impl` (a `fn` literal does not capture, E0408) |
| **Q2** | May a clause call another clause, or name the handler? | No in v1 (HL3). Shared logic is a local closure the record captures, or a named type. Revisit on LH-E's failures |
| **Q3** | Observers: executable members (OB1–OB4), or `logic` members of the trait | Executable in v1: a clause that can run keeps the `verify+` fallback true (D10). `logic` members follow when a contract needs a ghost model; such a clause has no run-time fallback, so a result that rests on an unproven implementation is capped at `unproven`, as for a lemma (SPEC_AND_PROOF §4.3) |
| **Q4** | Should a performer's contract be allowed to require a *stronger* handler than the trait promises? | That is a second trait with a supertrait bound, `where(H <: MonotonicClock)`. No per-call-site refinement of a handler's contract |
| **Q5** | Several resuming operations with different answer types (§4.4) | An enum of requests and an enum of answers in v1. Choose between `answers` and a derived protocol on a real program; neither before C-4 |
| **Q6** | A contract on a one-operation handler written as a closure | None. `Fn` types carry no clauses; an operation with a contract is a trait with one method, and the literal makes that as short as a closure |
| **Q7** | Should a `Copy` handle (`Io`, `Allocator`) be made non-retainable, so that no callee can keep an authority | Not in this plan. It is a product decision about authority, with a large migration; origins already cover everything that can dangle |
| **Q8** | A handler literal's type in a struct field | The same question as GENERATORS Q3 and AFA Q7 (naming an `Impl` result type). Until then a stored handler is a named type or `Box(Dyn(Tr))` |
| **Q9** | A default member that calls other members: is it proved once | Yes, against the trait's own contracts, as GCM ruling 2 scopes default bodies. No new rule |
| **Q10** | LH-E's thresholds | The maintainer sets them before the eval runs. *Judgment:* adopt the literal for 0.3 if its pooled first-attempt pass rate is at least 10 points above the named-type arm's, or equal with at most 0.7 of the lines |
| **OBQ** | A marker for an observer that no clause of its own trait reads, so that a bounded function or a subtrait can speak through it. It is one question with SPEC_AND_PROOF open question 3 (a marker for a spec-transparent function): one word for both, or none | No marker in 0.3 (VERDICTS-114): the trait's author writes a clause that reads the member. Trigger: the first trait in `std/` or an example repository that needs an observer none of its own clauses reads; S6c's sweep counts them. Decided after v0.3.0, with PROVED_BY_DEFAULT stage A |

## 12. Decisions (record, 2026-12-05)

The maintainer decided all eight as recommended below, on 2026-12-05. The table is kept as the record; the "Decided" column states what each decision binds.

| | Decision | Recommendation | Decided |
| --- | --- | --- | --- |
| **M1** | **Is this what "one-shot effect handlers" means for Yo?** A handler answers by returning; a computation that is resumed later is a `coro`, `gen` or `io.async` body stepped by its holder; a handler cannot suspend direct-style code (§0, §9). The alternative is the archived H-3 and H-6 | Yes. It is the only form in which a call through a handler stays an ordinary call for the verifier, and the reopening conditions of §9 are measurable. Confidence 75% that this is the right cut; the main risk is that it reads as "traits and coroutines, renamed", which is accurate and is the reason it verifies | Adopted. A handler answers by returning; a resumable computation is a `coro`, `gen` or `io.async` body stepped by its holder; no deep handlers |
| **M2** | **The handler literal**: adopt it, spelled `impl(closure)`, and place it in 0.3 or after | Adopt, gated on LH-E. v0.2.89 if the eval shows a gain and lane A has room; otherwise v0.3.1. It is the only new syntax in the plan | Adopted: the literal is spelled `impl(closure)`, gated on LH-E (v0.2.89 if the eval shows a gain, otherwise v0.3.1) |
| **M3** | **LH-0b now.** The inherited-contract defect of §7.5 is a false proof in shipped compilers, independent of this plan | File it as S1 and fix it in v0.2.85, whatever is decided about the rest | Adopted. The defect is S1; LH-0b is that fix, in v0.2.85 |
| **M4** | **Observers as executable members** (Q3) | Yes for v1 | Adopted: observers are executable, contract-free `&Self` members in v1 |
| **M5** | **Lane E's order in v0.2.88–89**: LH-2 against G-3, CV-1 and S4 | LH-2 yields. Tier 1 without observers still proves stateless interfaces and every performer's own obligations | Adopted: LH-2 yields to G-3, CV-1 and S4 |
| **M6** | **The words.** Positioning stays "explicit capabilities". The pattern is called "handlers" in the docs, on the `CAPABILITIES.md` page; "lexical handlers" where the contrast with lookup matters; never "algebraic effects" | As stated. A README sentence when v0.2.88 makes it true: "Handlers are values: a capability is a trait object you pass, and the verifier proves each use against its contract." | Adopted: docs say "handlers" and "lexical handlers", never "algebraic effects"; positioning stays "explicit capabilities" |
| **M7** | **GENERATORS §0's amended sentence** (§6), since the original was an agreement of 2026-11-28 | Approve the wording there | Approved: the amended sentence is applied to GENERATORS §0 (the maintainer's decision, 2026-12-05) |
| **M8** | **Typed multi-operation protocols** (Q5): wait for a program | Wait | Adopted: wait for a program |
