# VERDICTS-98 — coroutines: values both ways (Fable 5.2, 2026-11-29)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.

Fact base: `origin/develop` `821253424` and the released v0.2.80; `plans/backlog/GENERATORS.md` (VERDICTS-97), ERRORS_AS_VALUES (VERDICTS-96), ALLOCATION_FREE_ASYNC, REFERENCES_AND_ORIGINS (O1–O10 and its §7 findings), `plans/reference/TRAIT_COHERENCE.md`, SPEC_AND_PROOF, DEFAULT_ON_VERIFICATION, `docs/en-US/FORMAL_VERIFICATION.md`, `std/prelude.yo`. Probes, the C model and the sketches are in `v98-probes/` beside this file. Two binaries ran every probe: the v0.2.80 seed and a develop-built `yo 0.2.80` with the tree's std. *Judgment* marks an assessment; everything else was read or run.

The assumed world is GENERATORS.md's: ERRORS_AS_VALUES through E-5, ALLOCATION_FREE_ASYNC through AFA-7, origins and `Escapable` as planned. This verdict designs; it does not adopt.

**Verdict: a coroutine is a `coro` block, the `gen` block with a parameter. Its value implements `Coroutine(R)`, and a borrowed resume argument is good for one resume.**

```yo ignore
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
```

- **Surface.** `coro({ caps }(first : R) => body)`, the maintainer's candidate, is the right one. One parameter fixes `R`; no parameter means `R = unit`. `yield(v)` is an expression whose value is the next resume's argument. The body's value is the `Return` (§1).
- **One body, two faces.** `gen` and `coro` share one kind of body, one set of rules, one meaning of `yield` and one lowering. They differ in the value they build: a `gen` value is an `Iterator` and is fused; a `coro` value is a `Coroutine(R)` and traps when resumed after completion. There is no blanket `Iterator` impl for coroutines (§2).
- **The one new soundness rule.** An elided origin in `R` is fresh at each `resume`, and a value that carries it may not be live across a `yield`. This is what Rust cannot express for coroutines (rust-lang/rust#68923, open since 2020). In Yo it is the rule an `Fn` parameter already has, plus G6's liveness check over one more origin (§3).
- **`resume` is an ordinary call.** Every exit of the body is a normal return of `resume` to its direct caller. No handler is looked up and no continuation is a value, so F8 holds and VERDICTS-96 stands (§3.6).
- **Lowering.** The generator's struct and step function, with the argument as a C parameter. No argument slot in the frame. In the model a coroutine costs 0.8–1.1 times its hand-written state machine when `resume` inlines, and the generator-plus-queue workaround costs up to 2.5 times (§4).
- **Verification.** Per-step contracts `accepts`, `yields`, `completes` on the creating function, staged after the surface. Nothing is lost relative to today: a hand-written `resume` is outside the verifier's subset now (§5).
- **Recommendation.** Option (b): G-1 builds the general body, and the `coro` surface lands later behind its own entry condition, no earlier than v0.2.91. Confidence 60% (§8).
- **Found while probing.** One S1 (a use after free that passes `yo check`, no coroutine in it), one S2, two S3. Filed on the branch (§9).

---

## 0. Scope, and what it amends

GENERATORS.md §0 says "`yield` takes no value back" and §11 rejects a resume value as "a coroutine with a protocol: the handler with a continuation that §0 excludes". The brief asks for the best sound design of exactly that feature, and for an honest judgment of whether Yo should have it.

Two statements have to be kept apart.

- **What a coroutine is not.** It is not an effect handler. A handler is found by a lookup from a callee, receives a continuation, and may resume it zero or many times or exit non-locally. None of that exists here: only the body suspends (C5), only the holder of the value resumes it, and a resume returns to the statement after the call. §3.6 states this as the F8 argument.
- **What it does make possible.** A body that yields a request and receives the answer is a one-frame, one-shot, shallow handler written by hand. That is the point of the feature (a parser asks for bytes; a handshake asks for the peer's line), and it is as far as it goes: no callee can perform, so nothing composes into the effect system VERDICTS-96 deleted.

Adopting C-1 amends one sentence of GENERATORS.md §0: "`yield` takes no value back" becomes true of a `gen` body, where the resume type is `unit`. Nothing else in §0 changes. No function is suspendable because of a parameter, no continuation is a value, and coroutines add no colour: a `Coroutine(R)` is driven by plain calls.

## 1. Surface and types

### 1.1 The trait and the state

Both are plain Yo. This block passes `yo check` on the seed and on the develop-built binary, and the hand-written coroutine and the generic consumer under it compile and run (`mean 10`, `mean 15`, `done 2`; probe `p02f`).

```yo
{ println } :: import("std/fmt");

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

// What `running_mean` lowers to, written by hand.
// state 0 = unstarted, 1 = suspended at the yield, 2 = done
Mean :: struct(state : u32, sum : i64, n : i64);

impl(
  Mean,
  Coroutine(i64)(
    Yield : i64,
    Return : i64,
    resume : (fn(self : &mut Self, arg : i64) -> CoroutineState(i64, i64))({
      cond(
        (self.state == u32(2)) => __yo_panic("coroutine resumed after completion"),
        true => ()
      );
      cond(
        (arg < i64(0)) => {
          self.state = u32(2);
          .Complete(self.n)
        },
        true => {
          self.state = u32(1);
          self.sum = (self.sum + arg);
          self.n = (self.n + i64(1));
          .Yielded(self.sum / self.n)
        }
      )
    })
  )
);

// A generic consumer. The bound applies the trait, then binds its associated types.
step :: (fn(generic(C : Type, Y : Type, T : Type), c : &mut C, a : i64, where(C <: Coroutine(i64)(Yield := Y, Return := T))) -> Option(Y))(
  match(c.resume(a), .Yielded(v) => .Some(v), .Complete(_) => .None)
);
finish :: (fn(generic(C : Type, Y : Type, T : Type), c : &mut C, where(C <: Coroutine(i64)(Yield := Y, Return := T))) -> Option(T))(
  match(c.resume(i64(-1)), .Yielded(_) => .None, .Complete(r) => .Some(r))
);

main :: (fn() -> unit)({
  mut(c) := Mean(state : u32(0), sum : i64(0), n : i64(0));
  match(step(&mut c, i64(10)), .Some(v) => println(`mean ${v}`), .None => println(`done`));
  match(step(&mut c, i64(20)), .Some(v) => println(`mean ${v}`), .None => println(`done`));
  match(finish(&mut c), .Some(n) => println(`done ${n}`), .None => println(`still running`));
});
export(main);
```

Decisions in these twelve lines:

| Decision | Choice | Reason |
| --- | --- | --- |
| `R` | A trait parameter, as Rust's | One hand-written type may implement `Coroutine(A)` and `Coroutine(B)`; coherence is per trait instance. A `coro` literal implements one |
| `Yield`, `Return` | Associated types | Each impl fixes them; a consumer binds them with `(Yield := Y, Return := T)` |
| `self` | `&mut Self`, no `Pin` | A coroutine never borrows from itself (C6), so it is an ordinary movable value (O5) |
| The state | Two variants | A third "done" variant would make every consumer match an arm it must never reach |
| The names | `Coroutine`, `CoroutineState`, `Yielded`, `Complete`, `resume` | Rust's, which is the prior a model has; `resume` is a method name and is not reserved |
| Where | The prelude, beside `Iterator` | The `coro` builtin's type names the trait, as `gen`'s names `Iterator` |

**The spelling of the bound, as built.** `Coroutine(i64)(Yield := Y, Return := T)` works today in a `where` bound and in an `Impl(...)` parameter (probes `p02f`, `p02g`; `Add(T)(Output := T)` works the same way, `p02h`, on both binaries). The one-application form `Coroutine(i64, Yield := Y, Return := T)` is E0603 (`p02a`, `p02b`, `p02d`), and `.github/instructions/yo-syntax.instructions.md` documents only that failure. No file in `std/`, `src/`, `tests/` or `docs/` uses the working form. The plan keeps one spelling, apply then bind, and asks E0603 to name it.

**Two forms the design needs are broken today**, both faces of bugs GENERATORS.md already filed: a function result typed `Impl(Coroutine(i64)(Yield := i64, Return := i64))` leaves `Yield` abstract (E0610, `p02e`), and `&mut Dyn(Coroutine(i64))` passes `check` and emits invalid C in the `Dyn` thunk (`p08a`, `p08b`). They block C-1 as they block G-1 and G-2.

### 1.2 The constructor: `coro(...)` mirrors `gen(...)`

The maintainer's candidate is `coro({ caps }(first : R) => body)`, with `yield(v)` evaluating to the next resume argument. It is the primary candidate here, and after weighing it against six alternatives it is the verdict.

| Candidate | Verdict |
| --- | --- |
| **`coro({ caps }(first : R) => body)`** | **Adopt.** One word of difference from `gen`, visible at the head of the expression; the parameter list says what flows in; everything else is the `gen` block |
| `coroutine(...)` | The same design with a longer word. `gen` is already an abbreviation, and `coro` pairs with it. *Judgment*: a model's prior for "coroutine" is the async feature of Kotlin, Python and C++, which is a reason to prefer the shorter, less loaded word |
| `gen` with a parameter | The block's kind, its trait and its completion behaviour would change with a parameter count. Implicit; rejected on "explicit over implicit" |
| Rust RFC 2781's "magic mutation": the parameter is rebound at each resume | A binding that changes without an assignment. It contradicts E0902 and the reading of every other parameter in the language |
| Python's shape: no parameter, the first resume must send nothing | The priming rule. Python raises `TypeError` for a non-`None` first `send`; JavaScript silently drops the first `next(v)` |
| Typestate: `resume(self : Self, arg : R) -> Step(Self, Y, T)` | Exact (a finished coroutine cannot be resumed), but the frame is copied in and out at every step and the value cannot sit in a field or be resumed in a loop without rebinding |
| A capability parameter, `(input : Resume(R)) =>` | GENERATORS.md §11's rejection of `Yield(T)`: a token that cannot be passed is not a capability |

The six points the maintainer asked to have specified:

**(1) How the parameter list fixes `R`.**

- Exactly one parameter: its type is `R`. The annotation may be omitted when the slot gives `R`; with neither, it is an error, and an annotation that disagrees with the slot is E0601.
- No parameter: `R = unit`, and a resume is written `c.resume(())`.
- Two or more parameters: an error. One resume passes one value; a tuple or a struct carries several (`Feed` in §6).
- The parameter binds the **first** resume's argument, and only that. Each later argument is the value of the `yield` that suspended. This asymmetry is the one cost of the shape, and it gives the loop its form: `mut(x) := first; while(…, { …; x = yield(…); })`.

**(2) Is `gen(f)` exactly `coro(f)` with `R = unit` and `Return = unit`?** For the body, the frame, the rules and the lowering: yes, exactly, and the compiler should have one implementation. For the value: no. `gen(f)` is its own builtin whose value implements `Iterator(Item := Y)`; `coro(f)` builds a value that implements `Coroutine(R)(Yield := Y, Return := T)`. Neither value implements the other's trait. §2 gives the reasons, which are probed.

**(3) How `yield` is typed in each.** `yield(e)` checks `e : Y` and has type `R`. In a `gen` body `R` is `unit`, so `yield(e)` has type `unit`: G3 as written. A `gen` body must have type `unit` and `return(v)` with a value is an error; a `coro` body has type `T`.

**(4) Does `yield` mean the same in both?** Yes: "suspend the innermost `gen` or `coro` body, hand `e` to whoever resumed it, and evaluate to what the next resume passes". One reserved name, one rule (C4), one diagnostic page. A distinct word for the two-way form would say that two things differ when they do not.

**(5) Reserved names.** `coro` joins `gen` and `yield`. Counted as words in `.yo` files under `src/`, `std/` and `tests/` at the fact base: `coro` 0, `coroutine` 0, `Coroutine` 0, `CoroutineState` 0 (`gen` 27 and `yield` 851 are G-0b's and G-1's sweep). `Coroutine` and `CoroutineState` are ordinary prelude exports, not reserved words; the prelude text checks on the v0.2.80 seed, so only the builtin is seed-gated. `Generator`, `GeneratorState` and `send` get E0401 help lines that name the Yo spelling.

**(6) `yo explain` and the error-code family.** One family for the suspendable body, shared by both words, in the E09xx band (last used: E0929). The numbers are proposals; the registry assigns them in G-1.

| Code | Rules | Says |
| --- | --- | --- |
| E0930 | G4, C4 | `yield` outside a `gen` or `coro` body, or inside a closure nested in one |
| E0931 | G6, C6, C16 | A value is live across this `yield` that cannot be: a borrow of the body's own local, or a value that carries the resume argument's origin |
| E0932 | G1, G3, C1, C3 | The body's form: not a closure literal; two or more parameters; a `gen` with a parameter or a `return(v)` (help: `coro`); `R` not known |
| E0933 | G12, C12 | The frame contains itself |
| E0934 | G13, C13 | `io.await` in the body |
| E0935 | G14 | `try` in a `gen` body whose item is not a `Result` |

Where a rule is an instance of an existing rule it keeps the existing code: E0601 for a `yield` operand, a resume argument or a body value of the wrong type; E0923 for a value whose origin the result or the target does not name (C2, the store in C16); E0911 and E0912 for the consumer's loans; E0909 for an escape; E0612 for a second impl; E0407 for the reserved names. Each `yo explain` page covers `gen` and `coro` in one text with one example per word.

### 1.3 The forms

```yo ignore
// A coroutine function: an ordinary function whose result is the coroutine.
// Captures are listed like a closure's. The parameter is the first resume's argument.
handshake :: (fn(user : String) -> Impl(Coroutine(String)(Yield := String, Return := Result(Session, HandshakeError))))(
  coro({ user }(greeting : String) => {
    cond(greeting.starts_with(`220`) => (), true => return(.Err(.BadGreeting)));
    hello := yield(`HELO ${user}`);
    cond(hello.starts_with(`250`) => (), true => return(.Err(.Refused)));
    auth := yield(`AUTH ${user}`);
    cond(auth.starts_with(`235`) => (), true => return(.Err(.Denied)));
    .Ok(Session(user : user))
  })
);

// The consumer: a call and a match. No new statement form.
drive_mean :: (fn(inputs : &ArrayList(i64)) -> unit)({
  mut(c) := running_mean();
  for(inputs, x => {
    match(
      c.resume(x.*),
      .Yielded(mean) => println(`mean ${mean}`),
      .Complete(n) => {
        println(`done after ${n}`);
        return();
      }
    );
  });
});
```

- **`return(v)`** ends the coroutine: the resume in progress returns `.Complete(v)`. Falling off the end is `return` of the body's value.
- **Resuming after completion traps.** It is defined behaviour, a panic with exit code 134 like an index out of bounds, and it is the `default:` arm of the state switch, so it costs nothing on the hot path and is never elided. A fused coroutine is not available: after completion there is no `T` left to return. This is also Rust's rule.
- **A panic inside `resume`** ends the process. Yo has no unwinding, so there is no poisoned state to define.
- **No `yield_from`.** Delegation is a loop over the inner coroutine's steps. It is written out in v1 and is an open question (Q6), because with a resume value the loop has to route arguments as well as items.

## 2. `gen` and `coro`: one body, two values

A generator is the `R = unit`, `Return = unit` coroutine in its body and its frame. Its value is something else, for three reasons that were probed.

| | `gen` value | `coro` value |
| --- | --- | --- |
| Trait | `Iterator(Item := Y)` | `Coroutine(R)(Yield := Y, Return := T)` |
| After the body ends | `next` is `.None` every time (G10) | `resume` traps (C10) |
| `try(e)` on `.Err` | Yields the `.Err`, then ends (G14) | Leaves through `Return`, as in any body (C14) |
| Consumer | `for`, every adapter | `resume` and a `match` |

**No blanket impl `Coroutine(unit)(Yield := Y, Return := unit)` gives `Iterator`.** A user can write it today and `for` works over it (probe `p03a`), but:

- **It is not fused.** A `next` after the `.None` resumes a completed coroutine and traps (`p03a`, exit 134). An `Iterator` whose `next` can abort the process after `.None` breaks G10 and every adapter that relies on it.
- **It takes `Iterator`'s one blanket slot.** Two blanket impls of one trait with different bounds are E0612 at the second (`p03c`). std could never add another.
- **It forbids a hand-written `Iterator` on any coroutine type.** The blanket plus a concrete impl on the same type is E0612 (`p03b`).

Rust reached the same place: generators and coroutines are separate there, and the bridge is the explicit `iter::from_coroutine`. Yo's bridge is the same shape: a std adapter (working name `from_coroutine`) that wraps a `Coroutine(unit)(Yield := Y, Return := unit)` with a done flag and implements `Iterator(Item := Y)`. It coexists with a `Box(I)` forwarding impl (`p03d`). It is written when a use appears; in most cases the author should have written `gen`.

## 3. The soundness rules

C1–C15 mirror G1–G15 number for number. C16 is the one rule with no generator counterpart. A row's "Rejects" names the code; "Safe because" is the argument for the programs that pass.

| Rule | Statement | Rejects | Safe because |
| --- | --- | --- | --- |
| **C1, form** | `coro(c)`: `c` is a closure literal with zero or one parameter. One parameter's type is `R`; none means `R = unit`. Each `coro` expression has its own anonymous type `C` | E0932: two or more parameters, not a literal, `R` unknown | The frame's layout is known where the expression is written |
| **C2, type** | `C <: Coroutine(R)(Yield := Y, Return := T)`. `Y` and `T` come from the slot, else from the first `yield` and the body's value. Every origin `Y` or `T` names is one `C` carries (C7): never a place in the body, and never the per-resume origin (C16) | E0601 for a mismatch; E0923 for `yield(&local)`, `yield(first)`, a reborrow through a `&mut` capture | What leaves `resume` names only places that outlive the coroutine's type, so the consumer's ordinary loan rules cover it |
| **C3, body** | The parameter binds the first resume's argument. `yield(e)` is an expression: `e : Y`, value of type `R`. The body's value and every `return(v)` have type `T` | E0601 | `yield` is typed like a call |
| **C4, placement** | `yield` is legal only lexically inside a `gen` or `coro` body and belongs to the innermost one. A nested closure or `fn` literal is another body | E0930 | The suspension points of a frame are the `yield`s in its own text |
| **C5, only the body suspends** | A function the body calls cannot yield for it | E0930 (there is no `yield` to write) | No frame but the coroutine's own is suspended, so there is no stack to save. This is also what keeps it from being a handler (§3.6) |
| **C6, no self-reference** | A borrow whose origin is the body's own local, a by-value capture, or a reborrow through a `&mut` capture may not be live across a `yield`. A borrow whose origin is outside the coroutine may | E0931 | The frame holds no pointer into itself, so moving it is a `memcpy` (O5) |
| **C7, origins and `Send`** | `C` carries the origins of its borrowing captures by the rule of a borrowing future (G7). `C` is `Escapable` iff it has no origin. `C` is `Send` iff its captures and the locals live across a `yield` are, and its body reaches no non-`Send` global (D1). `R`, `Y` and `T` do not enter | E0911, E0912 at the consumer; E0602 at a `Send` bound | `R`, `Y`, `T` values only pass through a `resume` call on the calling thread. What stays in the frame between resumes is exactly the captures and the crossing locals |
| **C8, value** | `C` is move-only with drop glue. It may be moved before its first resume, between two resumes and after completion. `resume` borrows it `&mut` for the call. It is not `Clone` | E0901 for a use after move; E0911 for a second borrow during `resume` | One owner, exclusive access while the body runs |
| **C9, drop** | An unstarted coroutine drops its captures. A suspended one drops the locals live at its suspension point, newest first, then its captures. A completed one drops nothing more. An argument is moved into `resume` and owned by the body; a yielded or returned value is moved out | — | Every value has one owner at each state; the drop walk is the per-state walk AFA generates |
| **C10, completion** | After the body ends, `resume` traps | Run time: exit 134 | Defined behaviour; no value of `T` is invented |
| **C11, one type per slot** | `Impl(Coroutine(R)(…))` is static dispatch: one concrete type per slot; no `Impl` field; no `Impl` result in a `Dyn` method or a bare `fn` type | E0601, with the help naming `Box(Dyn(Coroutine(R)(…)))` | As G11 |
| **C12, no cycle** | A coroutine whose frame would contain itself is an error at the use that closes the cycle; the repair is a box | E0933 | The frame has a finite size |
| **C13, no await** | `io.await` lexically inside a `coro` body is an error; the form is reserved for async coroutines | E0934 | A sync frame has no task to suspend |
| **C14, `try`** | `try(e)` in a `coro` body is E-1's rule unchanged: legal iff `T` is a `Result` or `Option` it converts into, and on failure the resume returns `.Complete(.Err(…))` | E-1's diagnostic | The exit is a `return`, which C3 already types |
| **C15, contract** | `accepts`, `yields`, `completes` in the `ensures` of the function that returns the coroutine (§5) | — | §5 |
| **C16, the per-resume origin** | In `Coroutine(R)`, an elided origin inside `R` is fresh at each `resume`. A value whose type carries it may not be live across a `yield`; a value with drop glue is live until its drop. It cannot be yielded or returned (C2) or stored where it would outlive the resume | E0931 across a `yield`; E0923 for a yield, a return or a store | §3.2 |

### 3.1 The per-resume origin, as built today

The trait's method is `resume : (fn(self : &mut Self, arg : R) -> …)`. With `R = &mut ArrayList(i64)` the impl's parameter is `arg : &mut ArrayList(i64)`, an elided reference parameter, and REFERENCES_AND_ORIGINS O2 gives each elided `&` in a parameter type its own origin per call. That is Rust's `for<'a>`. Today's checker already gives the hand-written model both halves of C16.

This block passes `yo check`, compiles and runs (`a has 1`, `b has 1`, `b has 2`, `a has 3`, `done`; probe `p04`). The coroutine is resumed with borrows of two different locals, one of them in an inner scope that ends while the coroutine lives on, and the consumer writes `a` between two resumes:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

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

Fill :: struct(state : u32, next : i64);

impl(
  Fill,
  Coroutine(&mut ArrayList(i64))(
    Yield : usize,
    Return : unit,
    resume : (fn(self : &mut Self, arg : &mut ArrayList(i64)) -> CoroutineState(usize, unit))(
      cond(
        (self.next >= i64(4)) => {
          self.state = u32(2);
          .Complete(())
        },
        true => {
          self.state = u32(1);
          arg.push(self.next);
          self.next = (self.next + i64(1));
          .Yielded(arg.len())
        }
      )
    )
  )
);

main :: (fn() -> unit)({
  mut(c) := Fill(state : u32(0), next : i64(0));
  mut(a) := ArrayList(i64).new();
  match(c.resume(&mut a), .Yielded(n) => println(`a has ${n}`), .Complete(_) => ());
  {
    mut(b) := ArrayList(i64).new();
    match(c.resume(&mut b), .Yielded(n) => println(`b has ${n}`), .Complete(_) => ());
    match(c.resume(&mut b), .Yielded(n) => println(`b has ${n}`), .Complete(_) => ());
  };
  a.push(i64(100));
  match(c.resume(&mut a), .Yielded(n) => println(`a has ${n}`), .Complete(_) => ());
  match(c.resume(&mut a), .Yielded(n) => println(`a has ${n}`), .Complete(_) => println(`done`));
});
export(main);
```

The other half: a hand-written `resume` that stores its argument in the state is rejected, whether the field's origin is elided or declared (`p05a`, `p05b`; a struct of borrows, `p04c`):

```text
error[E0923]: Cannot store `.Some(arg)` through `self` … each elided `&` in a parameter type is its own origin
```

So C16 asks the checker for nothing new on the consumer's side and nothing new for a hand-written impl. What it adds is the same judgment inside a `coro` body, where "the state" is not a field the author writes but every local that lives across a `yield`.

### 3.2 Why a per-resume argument cannot dangle

The body is checked with one rigid origin per way in: ρ₀ for the parameter and ρᵢ for the value of the i-th `yield` expression. "Rigid" means no origin the coroutine's type carries contains it and it contains none of them. Let a ρ-value be a value whose type names some ρ. The claim: **when `resume` returns, no ρ-value is reachable.** A ρ-value can leave the running segment in these ways only.

| Exit | Closed by |
| --- | --- |
| The result of `resume`: a yielded or returned value | C2: `Y` and `T` name only origins `C` carries, and ρ is rigid (E0923) |
| The frame: a local that lives across a `yield` | C16's liveness clause (E0931). A local that does not live across the `yield` is dead at the suspension. A local whose type gains ρ by flow inference (`seen.push(world)`) is a ρ-value and falls under the same clause |
| A place reached through a capture | A capture's type is fixed when the coroutine is created and names no ρ. A store through a `&mut` capture is invariant (O3-3): E0923. A push into a by-value capture changes that capture's flow set to include ρ, which makes the capture a ρ-value live across a `yield`: E0931 |
| A module-level place or a spawned task | These need a `static` origin or `Escapable` (O10); ρ is neither: E0909 |
| A callee | A callee stores an argument only where its own signature allows, which is a holder the body passed. That holder is then a ρ-value in the body and is covered by the rows above (induction on the callee's own check) |
| A closure or an inner coroutine that captures a ρ-value | Its type carries ρ (G7, C7), so it is a ρ-value itself |
| A panic | The process ends; nothing runs afterwards |

Three details make the rule usable instead of merely safe.

- **Rebinding is free.** In `x = yield(v)` the old value of `x` is dead at the `yield`, because the assignment overwrites it before any read. So a loop that keeps "the current argument" in one `mut` local is accepted (`running_mean`, the decoder of §6). The check is liveness, as G6's is, not scope.
- **Drop is a use.** A ρ-value with drop glue that is still owned at a `yield` is live there, because its drop runs later. The repair is to consume or drop it before the `yield`. A struct of plain references (`Feed`) has no drop glue and is not affected.
- **The consumer's side is the ordinary call rule.** `c.resume(&w)` lends `w` for the call. The result names no lent origin (C2), so the loan ends at the semicolon, and `w` may be written before the next resume (`p04`).

The proof is relative to O1–O10 as designed. §9's S1 is a hole in the built checker in this neighbourhood, and the reason the next reading is reserved.

**The fixed-origin reading is reserved.** A hand-written impl may spell the origin, `impl(generic(p : Origin), Keep(p), Coroutine(&(ArrayList(i64), p))(…))`, and then keep the argument across resumes: the coroutine's type carries `p`, and the consumer's lend lasts as long as the coroutine (`p05c` runs; a place outside `p` is E0923, `p05d`). That is sound in principle and it is what Rust's coroutines do today. But a write to the lent place while the coroutine holds it is **accepted** by both binaries (`p05e`), which is the S1 of §9. A `coro` literal whose parameter spells an origin is therefore an error in v1 (Q4).

### 3.3 Borrows across a `yield`, and what may be yielded

| Borrow | Across a `yield` | As a yielded item |
| --- | --- | --- |
| Of the body's own local, or of a by-value capture | No (C6, E0931), as G6. Repairs: consume, index, or capture by reference from outside | No (C2, E0923), as G2 |
| A copy of a captured `&T`, or a `&` to a field reached through a captured `&` | Yes | Yes: its origin is the capture's (`p07c`, `p07d` run; the coroutine may move while the item is live) |
| A reborrow through a captured `&mut` | No | No. The built rule already says so for the hand-written form: E0923 "origin does not name `self`" (`p07a`). Otherwise the consumer's item and the capture would be two live `&mut` to one place at the next resume |
| The resume argument, or a reborrow of it | No (C16) | No (C2) |

**Lending yields are an open question (Q5), and Yo is closer to them than Rust.** A hand-written iterator with `Item : &i64` whose `next` returns a reference into `self` is accepted, and the consumer gets the lending reading: moving the iterator while the item is live is E0911, and a generic function that calls `next` twice with the first item still live is E0911 in that instantiation (`p06`, `p06b`). The same reading would let a coroutine yield a reference into its own frame or into the resume argument, good until the next resume. It needs a rule for what an elided `&` in a `Yield :=` binding of an `Impl` result means, and a soundness pass of its own. v1 rejects it.

### 3.4 Captures, moves, `Send`, dispatch

- **Captures** follow the future's rule, as G7 amends it. They inherit the open S1 `issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md`, which blocks C-1 as it blocks G-1.
- **Moves.** No `Pin`: C6 and C16 leave no pointer into the frame and none from the frame to a dead place. `p01` moves a hand-written coroutine between resumes.
- **`Send`.** A coroutine created on one thread and resumed on another is fine when its captures and crossing locals are `Send` and D1 finds no non-`Send` global in the body. A non-`Send` resume argument does not make the coroutine non-`Send`: it is used on the thread that passes it and is gone at the next `yield` when it is borrowed (C16), or it is a crossing local when it is owned, and then it counts.
- **Dispatch.** Static per slot (C11). The erased form is `Box(Dyn(Coroutine(R)(Yield := Y, Return := T)))`, blocked today by the filed `Dyn` bug. Storing a coroutine in a struct field needs either the box or a way to name an `Impl` result type (GENERATORS Q3). That question weighs more here than for generators: a protocol object usually lives in a connection struct.

### 3.5 `try` and panics

`try` needs no coroutine rule. E-1 says `try(e)` returns the converted error from the innermost body; in a `coro` body the innermost body's result type is `T`, so `T` must be a `Result` (or `Option`) and the resume returns `.Complete(.Err(…))`. The handshake of §1.3 would read better with it:

```yo ignore
handshake :: (fn(user : String) -> Impl(Coroutine(String)(Yield := String, Return := Result(Session, HandshakeError))))(
  coro({ user }(greeting : String) => {
    try(expect(&greeting, `220`, HandshakeError.BadGreeting));
    hello := yield(`HELO ${user}`);
    try(expect(&hello, `250`, HandshakeError.Refused));
    auth := yield(`AUTH ${user}`);
    try(expect(&auth, `235`, HandshakeError.Denied));
    .Ok(Session(user : user))
  })
);
```

G14 (a `gen` body yields the error and ends) is the special case for a body with no result channel. The two rules do not conflict: each sends the error out through the one channel the body has for ending.

### 3.6 Why F8 holds, and why no effect comes back

F8 is the requirement that a contract sees every exit of the function it is on. For a coroutine there are two functions to look at.

- **The creating function** returns the coroutine value. Its exits are its own `return`s.
- **`resume`** is an ordinary method call. The body leaves it in exactly four ways: a `yield`, a `return`, a failed `try`, and falling off the end. Each is a normal return of the `resume` call, to its direct caller, with a `CoroutineState` value. A panic ends the process. There is no fifth way: no non-local exit, no handler frame to search for, no continuation handed to another function, and nothing a callee of the body can do to suspend it (C5).

So a postcondition on `resume` (§5's `yields` and `completes`) covers every exit, and a caller of `resume` reasons about it as about any call. The suspended frame is first-class only as an owned, move-only value with one operation, which is what a generator already is. What VERDICTS-96 deleted was `ctl` and `unwind`: performing from a callee, handler lookup, and exits that skip frames. None returns.

## 4. Lowering

One C struct and one `resume` function per `coro` expression, on the frame code AFA writes and G-1 parameterises.

```c
struct running_mean_coro { uint32_t state; int64_t sum; int64_t n; };   /* tag, locals live across the yield */

static inline CoroutineState_i64_i64 running_mean_coro_resume(struct running_mean_coro* c, int64_t arg) {
  int64_t x;
  switch (c->state) {
    case 0: goto start;
    case 1: goto yield_9_11;
    default: __yo_panic("coroutine resumed after completion");
  }
start:
  c->sum = 0;
  c->n = 0;
  x = arg;                                   /* the parameter `first` */
  while (x >= 0) {
    c->sum += x;
    c->n += 1;
    c->state = 1;
    return (CoroutineState_i64_i64){ .tag = Yielded, .value = c->sum / c->n };
yield_9_11:
    x = arg;                                 /* the value of yield(...) is this resume's argument */
  }
  c->state = 2;
  return (CoroutineState_i64_i64){ .tag = Complete, .value = c->n };
}
```

- **No argument slot in the frame.** The argument is the C parameter. At a resumption label, the value of the `yield` expression is that parameter. An owned argument that is still used after a later `yield` is a crossing local like any other and gets a field then; a borrowed one cannot be (C16).
- **State.** 0 unstarted, 1..k one per `yield`, k+1 completed. The trap is the `default:` arm.
- **Everything else is the generator's**: the per-state drop walk, children before parents, the cycle check, `--max-frame-size`, `#line`, one label per `yield` named by its position.
- **`--allocator fixed`, no runtime, wasm.** No allocation; the only runtime symbol is the panic the trap calls; a `switch` and `goto` in one C function, so no Asyncify and no `setjmp`.

### 4.1 Measured: the model

`v98-probes/model/m3_coro.c`, gcc 14.3 and clang 21.1.7 at `-O2`, best of 7, on a box at load 15. **hw** is a hand-written state machine, **co** is the lowering above, **gq** is the workaround a generator-only language forces: a generator that reads from a shared byte queue the consumer fills, with a "need more" item. Workload P is a length-prefixed frame decoder over 50,331,702 bytes (166,729 frames) fed in chunks; workload M is the running mean for 200 million steps.

| Workload P, chunk bytes | co/hw, `resume` inlined (gcc, clang) | co/hw, out of line (gcc, clang) | gq/hw, inlined (gcc, clang) | gq/hw, out of line (gcc, clang) |
| --- | --- | --- | --- | --- |
| 1 | 0.91, 1.11 | 1.11, 1.35 | 2.32, 1.71 | 2.24, 2.49 |
| 16 | 0.84, 0.98 | 0.81, 1.07 | 1.37, 1.24 | 1.49, 1.35 |
| 256 | 0.97, 0.87 | 1.01, 1.01 | 0.88, 0.90 | 1.13, 0.90 |
| 4096 | 0.90, 0.97 | 0.83, 1.06 | 0.98, 1.29 | 1.01, 1.70 |
| 65536 | 1.07, 0.83 | 0.98, 1.03 | 1.23, 1.03 | 0.91, 1.28 |

| Workload M | co/hw inlined (gcc, clang) | co/hw out of line (gcc, clang) |
| --- | --- | --- |
| running mean | 1.08, 0.97 | 0.62, 1.01 |

- `sizeof`: workload P, hw 24, co 24, gq 32 plus the heap queue. Workload M, hw 16, co 24 (the hand-written mean keeps no state tag).
- The coroutine lowering is at parity with the hand-written machine: 0.81–1.11 except one cell (1.35: clang, out of line, one-byte chunks). A rerun of the two out-of-line builds gave 1.08 for that cell and 0.84–1.23 over all ten (`model/m3_coro.rerun-*.out`).
- The gcc out-of-line 0.62 for workload M repeats (0.66 in the rerun); there the hand-written step is the slower function. It was not investigated and is not a claim that coroutines are faster.
- The queue workaround costs 1.7–2.5 times at one-byte chunks and 1.2–2.0 at sixteen (the rerun included), and it copies every chunk. At large chunks it is noise.
- The box was loaded, so differences under about 15% mean nothing.

### 4.2 What G-1 should build

G-1 is an L-sized PR that writes the suspendable body once. If it writes it for `(R, Y, T) = (unit, Y, unit)` only, C-1 reopens the evaluator's body checker, the liveness rule and the step-function emitter. If it writes the general body, C-1 is a builtin name, a trait and diagnostics.

1. **One body kind with three type parameters.** The checker carries `resume_type`, `yield_type`, `return_type`; `gen` instantiates them at `(unit, Y, unit)`.
2. **`yield` is an expression** of type `resume_type`. AFA already hoists a value-producing suspension out of an expression for `io.await`.
3. **G6 is written over a set of origins that end at a suspension.** For `gen` the set is the frame. `coro` adds the per-resume origin.
4. **The step emitter takes** an argument list (empty for `gen`), the after-completion arm (`.None` or the trap), and the completion constructor (`.None` or `.Complete(v)`).
5. **G-0c's executable typing model and corpus** take the resume argument from the start, so §7's rows run in `today` mode against the hand-written twins before any compiler work.

*Judgment*: this adds 150–300 lines to G-1 and removes the largest part of C-1. It is not measured.

## 5. Verification

### 5.1 What a contract can say

The contract sits where G15's does: in the `ensures` of the function that returns the coroutine. Three per-step forms, each a predicate over one resume.

```yo ignore
running_mean :: (
  fn(
    ensures(accepts(c, a => (a < i64(1000000)))),
    ensures(yields(c, (a, v) => (v >= i64(0)))),
    ensures(completes(c, (a, n) => ((a < i64(0)) && (n >= i64(0)))))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    mut(sum) := i64(0);
    mut(n) := i64(0);
    mut(x) := first;
    while(x >= i64(0), {
      invariant((sum >= i64(0)) && (n >= i64(0)));
      sum = (sum + x);
      n = (n + i64(1));
      x = yield(sum / n);
    });
    n
  })
);
```

`a` is the argument of the resume the clause speaks about, as it was on entry.

| Form | Meaning | Body side | Consumer side |
| --- | --- | --- | --- |
| `accepts(c, a => P)` | A `requires` of `resume` | Assumed for the parameter and for each `yield`'s value | Proved at each verified `c.resume(a)`; it keeps its run-time entry check, as every `requires` does |
| `yields(c, (a, v) => P)` | An `ensures` of `resume` on the `.Yielded(v)` arm; G15 with the argument in scope | Proved at each `yield` | Assumed in the `.Yielded(v)` arm |
| `completes(c, (a, r) => P)` | An `ensures` on the `.Complete(r)` arm | Proved at each `return` and at the body's end | Assumed in the `.Complete(r)` arm |

In the example, `yields` follows from the loop invariant and `completes` from the loop's exit condition: ordinary proofs about a `while`. The example shows the forms and is not a finished proof: the sums can overflow, and an absence-of-run-time-errors proof would need a bound on the number of steps as well as the one `accepts` puts on each input.

**The producer's side is where a `coro` body is better than a hand-written state machine.** The body is a sequential program. An invariant that holds across resumes is a loop invariant, stated once, and ownership gives the frame rule: nothing outside the coroutine can change a crossing local between two resumes, so what was true at a `yield` is true when the body continues. In a hand-written machine the same invariant has to be restated as a predicate over the state tag and the fields, and re-proved by every arm of the `resume` match.

### 5.2 Stages

| Stage | With | Content |
| --- | --- | --- |
| **CV-0** | C-1 | A `coro` body is outside the subset and is reported so, never as a silent pass. A consumer's `c.resume(a)` is an opaque call that may change `c` and nothing else it was not lent. The trap after completion is a run-time check that is never elided |
| **CV-1** | C-3, lane E | `accepts`, `yields`, `completes`: stage 1 of G15 with one more binder. The run-time asserts in non-verify builds |
| **CV-2** | On demand | Histories: ghost sequences `sent(c)` and `yielded(c)`, a `completed(c)` predicate that turns the trap into a proof obligation, trace contracts ("the i-th answer matches the i-th request") |

### 5.3 What DEFAULT_ON_VERIFICATION loses

Nothing relative to today. `yo verify` on a hand-written `resume` with an `ensures`, and on its consumer, reports both as `subset — cannot verify: parameter outside the integer/bool/array subset` (probe `p10a`, Z3 5.1.0): a `&mut` struct receiver is outside the subset now. Relative to the planned struct subset there is an ordering cost: a hand-written machine becomes verifiable when structs enter the subset, and a `coro` body waits for CV-1. During that window the choice is between a proved state machine and an unproved sequential body. *Judgment*: for the protocol code this feature is for, that window should be short or the feature misses Yo's niche; CV-1 belongs in the same release train as C-1, not after it.

## 6. The case for it

Four programs, each judged on whether a coroutine is the right tool. The sketches parse (`yo fmt --check` on each); their hand-written twins check, compile and run.

**A push parser (sans-IO).** The parser owns no I/O. Whoever has bytes resumes it with a chunk and a sink; it suspends when the chunk is used up. An async task can feed it without the parser being async, which fills the gap GENERATORS Q13 leaves until async generators exist.

```yo ignore
Sink :: struct(total : u64, frames : u64);
Feed :: struct(input : &ArrayList(u8), out : &mut Sink);

// Frames are a 2-byte little-endian length and that many payload bytes.
decoder :: (fn() -> Impl(Coroutine(Feed)(Yield := unit, Return := unit)))(
  coro((first : Feed) => {
    mut(feed) := first;
    mut(i) := usize(0);
    while(true, {
      while(i == feed.input.len(), {
        feed = yield(());
        i = usize(0);
      });
      b0 := u32(feed.input(i));
      i = (i + usize(1));
      while(i == feed.input.len(), {
        feed = yield(());
        i = usize(0);
      });
      mut(need) := (b0 | (u32(feed.input(i)) << u32(8)));
      i = (i + usize(1));
      mut(sum) := u64(0);
      while(need > u32(0), {
        while(i == feed.input.len(), {
          feed = yield(());
          i = usize(0);
        });
        sum = (sum + u64(feed.input(i)));
        i = (i + usize(1));
        need = (need - u32(1));
      });
      feed.out.total = (feed.out.total + sum);
      feed.out.frames = (feed.out.frames + u64(1));
    });
  })
);

feed_all :: (fn(chunks : &ArrayList(ArrayList(u8))) -> u64)({
  mut(d) := decoder();
  mut(sink) := Sink(total : u64(0), frames : u64(0));
  for(chunks, chunk => {
    match(d.resume(Feed(input : chunk, out : &mut sink)), .Yielded(_) => (), .Complete(_) => ());
    println(`${sink.frames} frames so far`);
  });
  sink.total
});
```

`feed` is rebound by each `yield`, so no `Feed` lives across one (C16). The consumer reads `sink` between resumes. The hand-written twin (`p04b`, runs) is 45 lines with three numbered states against 32; the gain is that the control state is the program counter. The cost is visible too: the refill loop is written three times, because C5 allows no helper to yield.

**A protocol state machine.** The handshake of §1.3 is 10 lines. Its hand-written twin (`examples/e1_handshake_by_hand.yo`, runs) is 41: a phase enum, a struct, and a `match` whose every arm sets the next phase. This is the strongest case. The script reads top to bottom, and "what comes after the greeting" is the next line and not a state name to look up.

**A simulation driver.** The controller is resumed once per tick with a borrow of the world, and the driver mutates the world between ticks. This is the program Rust's coroutines cannot type today.

```yo ignore
World :: struct(tick : u64, load : i64);
Action :: enum(Idle, Spawn(count : i64), Shed(count : i64));

controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := Action, Return := u64)))(
  coro({ limit }(first : &World) => {
    mut(over) := u64(0);
    mut(load) := first.load;
    mut(tick) := first.tick;
    while(tick < u64(1000), {
      action := cond(
        (load > limit) => {
          over = (over + u64(1));
          Action.Shed(count : (load - limit))
        },
        (load < (limit / i64(2))) => Action.Spawn(count : i64(1)),
        true => Action.Idle
      );
      world := yield(action);
      load = world.load;
      tick = world.tick;
    });
    over
  })
);

run :: (fn() -> unit)({
  mut(world) := World(tick : u64(0), load : i64(0));
  mut(ctl) := controller(i64(100));
  while(true, {
    match(
      ctl.resume(&world),
      .Yielded(action) => apply(&mut world, action),
      .Complete(over) => {
        println(`over the limit ${over} times`);
        break;
      }
    );
  });
});
```

**An incremental hasher is not a case.** A hasher's control state is trivial: absorb, absorb, finish. A struct with `update` and `finish` is shorter, is `Clone`, and is already how `std`'s digests are written. Writing it as a coroutine would be the feature looking for a use.

**The demand in the tree is weak.** `std` has no explicit resumable state-machine struct. The one candidate is `std/http/wire.yo` (828 lines), which re-scans its accumulated buffer inside an `io.async` loop; a push parser would remove the re-scan. The digest `update` impls were looked at and are not candidates. No example repository was censused.

**Costs.** One more reserved word. A second consumer protocol beside `Iterator`, which no adapter covers. One new soundness rule that must hold in the checker and in the model. Docs in two languages, a pack entry, six `yo explain` pages shared with `gen`. Verifier work (CV-1) that has to follow closely. A feature name whose prior, for a model, is mostly async.

## 7. Corpus rows

Each row is a program for the executable typing model (G-0c) and then for `tests/`. "Today" is the verdict of the hand-written twin on the develop-built binary, where one exists. Sketches for every row are in `v98-probes/examples/` or are the probe named.

Negative rows:

| Row | Shape | Expect | Rule | Today (twin) |
| --- | --- | --- | --- | --- |
| `coro-arg-live-across-yield` | `first : &World`; `yield(a)`; then `first.load` | E0931 | C16 | — |
| `coro-arg-reborrow-across-yield` | `r := &first.items;` `yield(())`; `r.len()` | E0931 | C16 | — |
| `coro-arg-in-crossing-collection` | A body local `seen : ArrayList(&World)` used after a `yield`; `seen.push(world)` | E0931 | C16 | E0923 (`p05a`) |
| `coro-arg-holder-dropped-after-yield` | A value with drop glue holding the argument, still owned at a `yield` | E0931 | C16 | — |
| `coro-arg-in-closure-across-yield` | A closure that captures the argument, called after a `yield` | E0931 | C16 | — |
| `coro-arg-stored-through-mut-capture` | `{ out }` with `out : &mut ArrayList(&World)`; `out.push(world)` | E0923 | C16 | E0923 (`p05b`, `p04c`) |
| `coro-arg-yielded` | `yield(first)` with `first : &World` | E0923 | C2 | — |
| `coro-arg-returned` | The body's value is the last argument | E0923 | C2 | — |
| `coro-arg-origin-spelled` | A `coro` parameter typed `&(World, p)` | E0932 (reserved, Q4) | C16 | accepted, and unsound (`p05e`) |
| `coro-borrow-of-local-across-yield` | `r := &local;` `yield(())`; `r.*` | E0931 | C6 | — |
| `coro-yield-ref-to-local` | `yield(&local)` | E0923 | C2 | — |
| `coro-yield-mut-reborrow-of-capture` | `{ out }`, `out : &mut Pair`; `yield(&mut out.a)` | E0923 | C2, C6 | E0923 (`p07a`) |
| `coro-two-parameters` | `coro((a : i32, b : i32) => …)` | E0932 | C1 | — |
| `coro-resume-type-unknown` | `coro((x) => …)` with no slot | E0932 | C1 | — |
| `coro-yield-wrong-type` | `Yield := i32`, `yield(true)` | E0601 | C3 | — |
| `coro-resume-wrong-argument` | `c.resume(true)` at `Coroutine(i64)` | E0601 | C3 | E0601 (`t1`) |
| `coro-yield-in-nested-closure` | `yield` inside a closure in the body | E0930 | C4 | — |
| `coro-item-place-written-while-live` | An item that borrows a captured place; the place written while the item is live | E0911 | C7 | E0911, naming the item (`t4`) |
| `coro-used-after-move` | `d := c;` `c.resume(…)` | E0901 | C8 | E0901 (`t2`) |
| `coro-clone` | `c.clone()` | E0610 | C8 | E0610 (`t5`) |
| `coro-not-send` | An `Rc` local live across a `yield`; the coroutine sent to a thread | E0602 | C7 | — |
| `coro-two-at-one-slot` | Two `coro` expressions in the arms of one `cond` | E0601 | C11 | — |
| `coro-frame-contains-itself` | A recursive coroutine function resumed from its own body, unboxed | E0933 | C12 | — |
| `coro-await-in-body` | `io.await(…)` in a `coro` body | E0934 | C13 | — |
| `coro-try-non-result-return` | `try(e)` with `Return := i64` | E-1's code | C14 | — |
| `coro-as-for-source` | `for(c, …)` over a coroutine | E0610, help names `gen` and the adapter | §2 | E0610, no `into_iter` (`t3`) |
| `coro-blanket-iterator` | A user's blanket `Iterator` impl over `Coroutine(unit)` beside another blanket impl | E0612 | §2 | E0612 (`p03b`, `p03c`) |
| `gen-with-parameter` | `gen((x : i32) => …)` | E0932, help names `coro` | G1 | — |
| `gen-return-value` | `return(i32(1))` in a `gen` body | E0932, help names `coro` | G3 | — |

Positive rows:

| Row | Shape | Expect | Rule | Today (twin) |
| --- | --- | --- | --- | --- |
| `coro-running-mean` | §0's example; `x = yield(…)` | runs: 10, 15, done 2 | C1–C3 | runs (`p01`, `p02f`) |
| `coro-zero-parameter` | `coro(() => { yield(i32(1)); true })`; `c.resume(())` | runs | C1 | — |
| `coro-arg-per-resume-places` | Resumed with borrows of two locals, one in an inner scope; the first written between resumes | runs | C16 | runs (`p04`) |
| `coro-arg-struct-of-borrows` | §6's decoder | runs; ASan clean | C16 | runs (`p04b`) |
| `coro-arg-rebound-by-yield` | `x = yield(v)` with `x : &World`, read before the next `yield` | accepted | C16 | — |
| `coro-arg-owned-across-yield` | `first : String` used after a `yield` | accepted; the frame owns it | C9 | — |
| `coro-capture-ref-across-yield` | A captured `&ArrayList(T)` read on both sides of a `yield`; an item `&T` with the capture's origin | runs | C6, C2 | runs (`p07c`, `p07d`) |
| `coro-moved-between-resumes` | Moved into another binding and into a `Box` between resumes | runs | C8 | runs (`p01`) |
| `coro-dropped-suspended` | Dropped while suspended with a `String` local live | ASan and LSan clean | C9 | — |
| `coro-dropped-unstarted`, `coro-dropped-complete` | The other two drop states | ASan and LSan clean | C9 | — |
| `coro-resume-after-complete` | A resume after `.Complete` | compiles; exit 134 with the message | C10 | exit 134 (`p03a`) |
| `coro-generic-consumer` | `where(C <: Coroutine(i64)(Yield := Y, Return := T))` and the `Impl` parameter form | runs | C2, C11 | runs (`p02f`, `p02g`) |
| `coro-boxed-dyn` | `Box(Dyn(Coroutine(i64)(Yield := i64, Return := i64)))` | runs | C11 | blocked by the filed `Dyn` bug (`p08a`, `p08b`) |
| `coro-try-result-return` | §3.5's handshake | runs; an early `.Err` completes | C14 | runs (`e1`) |
| `coro-send-across-thread` | Owned captures; created on one thread, resumed on another | runs; TSan clean | C7 | — |
| `coro-nested` | A coroutine that owns and resumes another, by value | runs | C12 | — |
| `gen-unchanged` | Every row of GENERATORS.md §9.1 | the same verdicts | G1–G15 | — |

## 8. Ranked options and the recommendation

| | Option | For | Against | Confidence it is right |
| --- | --- | --- | --- | --- |
| **(b)** | **G-1 builds the general body; the `coro` surface lands later behind its own entry condition** | The marginal cost in G-1 is small and avoids writing the body checker twice. The decision on the surface is taken with G-4's evidence about how models write `gen`, and after the prerequisites that block both are fixed | G-1 carries code whose second user is not yet adopted | **60%** |
| (c) | Keep GENERATORS.md §11's rejection | Tree demand is one candidate. A state struct works today. Every feature is surface for a model to get wrong | The protocol and push-parser cases are real for a systems language; the hand-written form is 4 times longer for a handshake and its invariants are harder to state; the design is cheap once G-1 exists | 22% |
| (a) | Ship `coro` with generators in G-1 | One PR, one docs pass, one model update | G-1 is already L and already blocked by two filed bugs and an S1. No eval evidence for the consumer side. CV-1 would trail by several releases | 13% |
| | Another surface (typestate, a capability) | — | §1.2 | 5% |

**Recommendation: (b).** In release terms:

| Step | Release | Content |
| --- | --- | --- |
| C-0a | now | The plan (`plans/backlog/COROUTINES.md`), the four findings filed |
| C-0b | v0.2.83–87, with G-0c | The typing model and corpus take the resume argument; §7's rows in `today` mode; the C model's table; a census of hand-written resumable machines in std and the example repositories; the eval arm |
| G-1 | v0.2.88–89 | Builds §4.2's general body |
| The decision | v0.2.90 | The maintainer, with G-4's results and C-0b's evidence |
| C-1 | v0.2.91 at the earliest | `coro` reserved; the trait and the state in the prelude; C1–C13 and C16; the lowering; the diagnostics |
| C-2 | after C-1 | `Box(C)` forwarding, the `Dyn` form, the cycle repair, the benchmarks |
| C-3 | with or right after C-1 | C14; CV-1 |
| C-4 | one release after C-1 | Docs in both languages, the pack, `yo explain`, the std adapter, `std/http/wire.yo` |
| C-5 | on demand | Histories, `yield_from`, lending yields, the fixed-origin argument, async coroutines |

Confidence in the parts (*Judgment*):

| Claim | Confidence |
| --- | --- |
| The rules are sound relative to O1–O10 as designed | 80% |
| `coro` mirroring `gen` is the right surface | 75% |
| A parameter for the first argument and `yield`'s value for the rest | 70% |
| Trap after completion | 75% |
| No blanket `Iterator` impl | 90% |
| Yo should ship coroutines eventually | 60–65% |

**What would move the recommendation.**

- Toward (a): the C-0b census finds several hand-written resumable machines in std or the example repositories, and the eval arm shows models writing push tasks more correctly with `coro` than with a state struct.
- Toward (c): the typing model finds a row C1–C16 cannot reject; the eval shows consumer loops (the `match` on `resume`, the first-argument rotation) failing more often than the state struct they replace; or AFA's frame code turns out not to be shareable.

## 9. Found while probing

Filed on the branch, each with a reproducer under `issues/repros/` and its output on both binaries.

| Finding | Probe | Severity | Issue |
| --- | --- | --- | --- |
| A holder with a spelled origin, lent `&mut` to a method or a free function that stores an argument of that origin, does not freeze the lent place afterwards. `yo check` passes on both binaries; ASan reports a heap use after free. No coroutine is involved. The field-write and constructor forms are rejected correctly (E0911) | `p05e`, `p05f`, `v_a`; controls `v_b`, `v_c`, `p05d` | **S1** | `issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md` |
| A generic trait impl whose method calls itself passes `yo check` and emits a call to an undeclared C function; the same recursion in a concrete impl runs | `p03f`, `n2a`; control `n2b` | S2 | `issues/fixed/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function.md` |
| `Keep(p)` where `Keep` is a plain struct reports E0901 "`Origin` is move-only" with the help `derive(Origin, Copy, Clone)` | `v_d` | S3 | `issues/2026-11-29-a-plain-struct-applied-to-an-origin-reports-origin-as-move-only.md` |
| `.Some(&self.xs(k))`, a reference to an element indexed through a reference field as a variant payload, is E0610 "No method `xs`"; the same expression as a function's tail is accepted | `t9b`, `u1`–`u9` | S3 | `issues/fixed/2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload.md` |

Not refiled, because they are faces of issues GENERATORS.md filed on 2026-11-28: an `Impl(Coroutine(R)(…))` result leaves `Yield` abstract (`p02e`), and the `Dyn` forms (`p08a`, `p08b`).

A documentation fact, corrected on the branch: `.github/instructions/yo-syntax.instructions.md` said an associated-type binding works only on a bare trait name. `Add(T)(Output := T)` and `Coroutine(i64)(Yield := Y, Return := T)` work on both binaries (`p02f`, `p02g`, `p02h`).

## 10. LLM authorship

**What exists.** I found no study of models writing two-way coroutines in any language, and I ran no pilot: unlike VERDICTS-97's eager shim for generators, no library shim can model a suspended body that takes values back. What follows is prior, not measurement.

| Language | The two-way form | What a model has seen |
| --- | --- | --- |
| Rust | `#[coroutine]` closures and `Coroutine<R>`, unstable; called `Generator` until 2023 | Little, and half of it under the old name. Stable Rust writes these as hand-written state machines or as `async` |
| Python | `x = yield v` and `gen.send(v)` (PEP 342) | Common in old code, rare since `async`. The priming rule (the first `send` must be `None`) is a known trap |
| JavaScript | `gen.next(v)` | Rare outside libraries (redux-saga); the first `next(v)` value is silently dropped |
| Kotlin | None in std: `sequence { }` is one-way, and "coroutine" means async | The word points at `suspend` and `launch` |
| C++20 | A custom promise type can return a value from `co_yield` | Rare; `std::generator` is one-way |
| Lua | `coroutine.resume(co, v)` and `coroutine.yield(v)`, stackful | Common in Lua, and the semantics match |

*Judgment*: three consequences for the design.

- **The word is loaded.** "Coroutine" means async to most of what a model has read. `coro` beside `gen`, taught in one pack entry as "`gen` with values in", is the best available mitigation.
- **The parameter shape removes the one documented trap.** There is no priming step: the first resume carries a real argument and the parameter receives it.
- **The consumer side is the risk.** A `for` loop cannot drive a coroutine. Every consumer writes the `match` on `resume` and decides what to pass next. That is where I expect first-attempt errors, and it is what the eval arm must measure before the decision: the same push tasks as a state struct and as a `coro`, graded on first-attempt compile and on behaviour.

## Probes

All under `v98-probes/p/` unless noted. "dev" is the develop-built binary; where the seed was also run the result was the same unless stated.

| Probe | Shape | Result |
| --- | --- | --- |
| `p01` | The trait, the enum, a hand-written coroutine moved between resumes | checks on both; runs |
| `p02a`, `p02b`, `p02d` | `Coroutine(i64, Yield := i64, Return := i64)` in an `Impl` result, a bound, an `Impl` parameter | E0603 |
| `p02c` | The plain bound `where(C <: Coroutine(i64))` | accepted |
| `p02f`, `p02g` | `Coroutine(i64)(Yield := Y, Return := T)` in a bound and in an `&mut Impl(…)` parameter | run |
| `p02h` | `where(T <: Add(T)(Output := T))` | runs on both (42) |
| `p02e` | `-> Impl(Coroutine(i64)(Yield := i64, Return := i64))` | E0610: no method `fmt` on `Yield` |
| `p03a` | A user's blanket `Iterator` over `Coroutine(unit)` | `for` works; a `next` after `.None` exits 134 |
| `p03b` | The blanket plus a concrete `Iterator` impl | E0612 |
| `p03c` | Two blanket impls of one trait | E0612 |
| `p03d`, `p03e` | The blanket plus `Box(I)` forwarding; forwarding alone (`self.*.*.next()`) | run |
| `p03f`, `n2a`, `n2b` | A generic impl method that calls itself; the concrete control | C error; the control runs |
| `p04`, `p04b` | A per-resume `&mut` argument; a struct of borrows | run |
| `p04c`, `p05a`, `p05b` | The per-resume argument stored in the state | E0923 |
| `p05c`, `p05d` | The fixed-origin argument stored; a place outside the origin | runs; E0923 |
| `p05e`, `p05f`, `v_a` | The lent place written while the holder is live | **accepted**; ASan use after free |
| `v_b`, `v_c` | The same store as a field write, as a constructor lend | E0911 |
| `v_d` | `Keep(p)` on a plain struct | E0901 naming `Origin` |
| `p06`, `p06b` | `Item : &i64` returning a reference into `self`; through a generic function | the lending reading: E0911 |
| `p07a` | A `&mut` reborrow through a `&mut` field as the item | E0923 |
| `p07b` | A `&` reborrow through a `&mut` field | E0601 |
| `p07c`, `p07d` | A copy of a `&` field; a field through a `&` field, the iterator moved while the item is live | run |
| `p08a`, `p08b` | `Box(Dyn(Coroutine(…)))`; `&mut Dyn(Coroutine(i64))` | E0610; C error in the thunk |
| `p10a` | `yo verify` on a hand-written `resume` and its consumer | both outside the subset |
| `t1`, `t2`, `t3`, `t5` | Corpus twins: a wrong resume argument; a use after move; a coroutine as a `for` source; `clone` | E0601; E0901; E0610; E0610 |
| `t4` | An item that borrows a captured place; the place written while the item is live | E0911, naming the item |
| `t6`–`t9b`, `u1`–`u9` | `self.xs(k)` and `&self.xs(k)` through a reference field, by position | accepted, except under `&` in a variant payload (E0610) and in a local borrow (E0927) |
| `examples/e1`, `e2` | The hand-written handshake; the ordinary spellings the sketches use | run |
| `examples/s1`–`s5` | The `coro` sketches | parse (`yo fmt --check`) |
| `model/m3_coro.c` | The C model of §4.1 | `model/m3_coro.out` |

## Sources

- Rust: `core::ops::Coroutine` and `CoroutineState` (https://doc.rust-lang.org/std/ops/trait.Coroutine.html); RFC 2033, experimental coroutines; RFC 3513, `gen` blocks; RFC pull request 2781 (the resume argument: a closure parameter against the value of `yield`); rust-lang/rust issue 68923, "Coroutines should be able to implement `for<'a> Coroutine<&'a mut T>`", open since 2020-02-07; `core::future`'s `ResumeTy`, the raw-pointer wrapper `async` lowering uses because of that issue; `core::iter::from_coroutine`.
- Python: PEP 342, coroutines via enhanced generators (`send`, the priming rule).
- The tree: the plans and probes named in the fact base.

## Maintainer summary

A coroutine can be added to Yo soundly and cheaply, as `coro({ caps }(first : R) => body)`: your `gen` block with one parameter, where `yield(v)` hands `v` out and evaluates to the next resume's argument, and the body's value is the result. `gen` and `coro` are one kind of body with one meaning of `yield`; they build different values (an `Iterator`, fused; a `Coroutine(R)`, which traps if resumed after it finished), and no blanket impl connects them. The one new rule is that a borrowed resume argument lasts for one resume and may not be alive across a `yield`; today's checker already enforces both halves of it on a hand-written state machine, and it lets Yo type the simulation-driver pattern that Rust has had an open issue about since 2020. `resume` is an ordinary call, so contracts see every exit and no effect system returns. My recommendation is to have G-1 build the general body (a small addition), keep the `coro` surface behind its own decision at v0.2.90 with evidence from an eval and a census, and ship it no earlier than v0.2.91 with its contract forms close behind; I hold that at 60%, against 22% for keeping the rejection and 13% for shipping it with generators. Probing found a use after free that `yo check` accepts today (S1, unrelated to coroutines but next to the rule), plus an S2 and two S3; all four are filed.
