# Coroutines: a `coro` block, the `gen` block with a parameter, whose value implements `Coroutine(R)`

> **Landed; moved from `backlog/` on 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`).** C-1 to C-4, CV-1a and CV-1b are built (v0.2.89 and v0.2.90) and this is the design of `coro`. Open, with no release: C-5 (traces, delegation, lending yields, a fixed-origin resume argument), on demand; Q4 to Q6, Q10 to Q13 and Q15 as §11 leaves them. Since [`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) K0 (v0.2.92) no command proves CV-1b's clauses: CI's internal tests judge them with Z3 until K4, and builds prove again at K6. CV-1a's run-time checks stay.

**Status: adopted 2026-11-29 (VERDICTS-98); C-1 built in v0.2.89: `coro`, the prelude's `Coroutine` and `CoroutineState`, C1–C13 and C16, `tests/coroutines.test.yo`, the corpus in `target` mode. C-3 built in v0.2.89: C14, and CV-1a (§6, [VERDICTS-118](../verdicts/VERDICTS-118-cv1-coroutine-contracts.md)): `accepts`, `yields` and `completes` checked at run time. CV-1b built in v0.2.90: their proofs (§6, "CV-1b as built"), Q14 closed by two facts the verifier derives. C-4 built in v0.2.90: the docs (a section of `docs/en-US/GENERATORS.md` and its `zh-CN` twin, `CAPABILITIES.md`'s "Handlers that suspend"), the pack entry, `yo explain` for E0943–E0945; `std/http/wire.yo` frames with a `coro`, `message_framer`, and suggestion 10.4 is adopted (§10, "C-4's framer"), and the iterator adapter has no use (Q12). C-2 built in v0.2.90: the prelude's `Box(C) <: Coroutine(R)` with `C : ?Sized`, so a box of a coroutine and the erased form `Box(Dyn(Coroutine(R)(Yield := Y, Return := T)))` resume as the coroutine does; the `Dyn` rows run (`p08a`, and `p08b` with its bindings spelled; without them `resume` is E0614); C12's `yo fix` repair boxes the recursive call (§10, "C-2 as built").** Designed by VERDICTS-98 (Fable 5.2) at the maintainer's request for Rust-like stackless coroutines with values flowing both ways, and for a `coro(...)` builtin that mirrors `gen(...)`. The maintainer adopted it on 2026-11-29 in two steps: §11's option (b), so [`GENERATORS`](GENERATORS.md) G-1 builds the general suspendable body (GENERATORS.md §6, "The general body"), and then the `coro` surface itself. C-1 follows G-3 (C-1 and C-3 in v0.2.89, C-2 and C-4 in v0.2.90). Only §9's two hard gates can stop it: the executable model's verdict on the rules, and the shared body working for `gen`. `gen` was adopted on 2026-12-08 behind two gates on G-1's merge (GENERATORS §9). C-1 builds on G-1's general body. `gen` and `coro` ship in 0.3, before v0.3.0 (maintainer, 2026-12-08, amending VERDICTS-100): a gate miss on G-1 is more repair rounds, and if G-1 or C-1 slips the 0.3 freeze and v0.3.0 move with it; nothing moves to v0.3.x. Audited 2026-12-01 ([#2215](https://github.com/shd101wyy/Yo/issues/2215)); the rulings are folded into §1–§11, and each finding's status is in "Audit #2215" at the end.

**Amended 2026-12-10 ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md), adopted by the maintainer):** `gen` and `coro` stay two heads of one suspendable body (§4, §11); `coro` ships in 0.3 as planned; two eval arms are added to §9 row 3; no std adapter to `Iterator` in 0.3 (Q12).

The fact base is `origin/develop` `821253424` and the released v0.2.80. The reasoning, the measurements, the ranked options and the full probe table are in the coordinator's `VERDICTS-98.md`; its probes, C model and sketches are the `v98-probes/` directory beside it. Probe names below (`p04`, `t4`, …) are files there. *Judgment* marks an assessment.

This plan assumes the world [`GENERATORS`](GENERATORS.md) assumes: [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) through E-5, [`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md) through AFA-7, [`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) O1–O10. It also assumes GENERATORS.md itself: every rule here is stated as a difference from a `G` rule.

Related: [`TRAIT_COHERENCE`](TRAIT_COHERENCE.md) (why no blanket impl, §4), [`SPEC_AND_PROOF`](SPEC_AND_PROOF.md) and [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) (§6), [`POST_VBD_PLAN`](../backlog/POST_VBD_PLAN.md) (lanes and the release map).

## 0. Scope

**A coroutine is a generator that also takes a value at each resume and returns a value when it ends.** It is not an effect handler, and no algebraic effect comes back (VERDICTS-96 is final).

- **What it is not.** A handler is found by a lookup from a callee, receives a continuation, and may resume it zero or many times or exit non-locally. Here only the body suspends (C5), only the holder of the value resumes it, and a resume returns to the statement after the call.
- **What it makes possible.** A body that yields a request and receives the answer: a parser asks for bytes, a handshake asks for the peer's line. That is a one-frame, one-shot exchange written by hand, and it is as far as it goes: no callee can perform, so nothing composes into an effect system.
- **`resume` is an ordinary call, so F8 holds.** The body leaves a resume in four ways: a `yield`, a `return`, a failed `try`, and falling off the end. Each is a normal return of the `resume` call to its direct caller with a `CoroutineState` value; a panic ends the process. A contract on `resume` sees every exit (§6).
- **What adopting it amends.** GENERATORS.md §0's "`yield` takes no value back" becomes a statement about a `gen` body, where the resume type is `unit`. Its §11 row that rejects a resume value points here. Nothing else in §0 changes: no continuation is a value, no function is suspendable because of a parameter, and coroutines add no colour.

## 1. The design

```yo ignore
// A coroutine function: an ordinary function whose result is the coroutine.
// The parameter is the first resume's argument. `yield(v)` hands `v` out and
// evaluates to the next resume's argument. The body's value is the result.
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

// Captures are listed like a closure's. `return(v)` ends the coroutine early.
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

The trait and the state are plain Yo, added to the prelude beside `Iterator`. This block passes `yo check` on the v0.2.80 seed and on a develop-built binary:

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

| Decision | Choice | Reason |
| --- | --- | --- |
| The constructor | `coro({ caps }(first : R) => body)` | The maintainer's candidate. One word of difference from `gen`, at the head of the expression; the parameter list says what flows in |
| `R` | Exactly one parameter: its type. No parameter: `unit`, and a resume is `c.resume(())`. Two or more: an error | One resume passes one value; a tuple or a struct carries several. The annotation may be omitted only when the slot gives `R` |
| The first argument | Bound by the parameter; each later one is the value of the `yield` that suspended | No priming step (Python's `send(None)`, JavaScript's dropped first `next(v)`). The cost is the loop's shape: `mut(x) := first; while(…, { …; x = yield(…); })` |
| `yield` | One word and one meaning for `gen` and `coro`: suspend the innermost body, hand out the operand, evaluate to the next resume's argument. Its type is `R`, which is `unit` in a `gen` body | G3 is unchanged |
| The result | The body's value; `return(v)` ends early | `Return := Result(U, E)` is how a coroutine fails (C14) |
| After completion | `resume` traps: a panic, exit 134, like an index out of bounds | No `T` is left to return, so a fused coroutine cannot exist. It is the `default:` arm of the state switch and is never elided |
| Asking whether it is done | `Coroutine(R)` has no `is_complete`; the last resume result is the completion signal. A holder that may be asked again stores `Option(C)` and sets it to `.None` on `.Complete`. CV-2's `completed(c)` is a ghost predicate | Audit #2215, ruling 9: the trait keeps two members, and the idiom already exists |
| `self` | `&mut Self`, no `Pin` | A coroutine never borrows from itself (C6): an ordinary movable value (O5) |
| The trait's shape | `R` a trait parameter; `Yield`, `Return` associated types; two state variants | Rust's shape and names, which is the prior a model has |
| Reserved names | `coro` joins `gen` and `yield`. `Coroutine`, `CoroutineState` are prelude exports; `resume` is a method name. `accepts` and `completes` join `yields` as spec forms: a binding of either name is E0407 | `coro`, `coroutine`, `Coroutine`, `CoroutineState` occur 0 times as words in `.yo` files under `src/`, `std/`, `tests/` |

**The bound is spelled apply, then bind**: `Coroutine(i64)(Yield := Y, Return := T)`. It works today in a `where` bound and in an `Impl(...)` parameter, as `Add(T)(Output := T)` does (`p02f`, `p02g`, `p02h`). The one-application form `Coroutine(i64, Yield := Y, Return := T)` is E0603, and that diagnostic should name the working form (Q2).

## 2. The rules

C1–C15 mirror G1–G15 number for number; each row says only what differs. C16 has no generator counterpart. Codes E0930–E0935 are proposals for one family shared by `gen` and `coro` (below; the family is renumbered from E0933 when it lands); a rule that is an instance of an existing rule keeps the existing code.

| Rule | Statement | Rejected as | Why accepted programs are safe |
| --- | --- | --- | --- |
| **C1, form** | `coro(c)`: `c` is a closure literal with zero or one parameter. One parameter's type is `R`; none means `R = unit`. Each `coro` expression has its own anonymous type `C` | E0932 | The frame's layout is known where the expression is written |
| **C2, type** | `C <: Coroutine(R)(Yield := Y, Return := T)`. `Y` and `T` come from the slot, else from the first `yield` and the body's value. Every origin `Y` or `T` names is one `C` carries (C7): never a place in the body, never the per-resume origin (C16). No `yield` and no slot: E0613 (help: a body that never yields is a closure; or give the slot). With a slot, a body with no `yield` is legal | E0601 for a mismatch; E0923 for `yield(&local)`, `yield(first)`, a reborrow through a `&mut` capture; E0613 with no `yield` and no slot | What leaves `resume` names only places that outlive the coroutine's type, so the consumer's loan rules cover it |
| **C3, body** | The parameter binds the first resume's argument. `yield(e)` is an expression: `e : Y`, value of type `R`. The body's value and every `return(v)` have type `T`. At a reference `R` the `yield` is a reference expression, as a call returning `&T` is: it binds (`w := yield(e)`), re-points (`w = yield(e)`, BORROW_CHECKER_COMPLETENESS P1b-1), is passed to a reference parameter and is read through `.` ([VERDICTS-117](../verdicts/VERDICTS-117-coro-yield-rebind.md)) | E0601 | `yield` is typed like a call |
| **C4, placement** | G4, for the innermost `gen` or `coro` body | E0930 | The suspension points of a frame are the `yield`s in its own text |
| **C5, only the body suspends** | G5 | E0930 | No frame but the coroutine's own is suspended. This is also what keeps a coroutine from being a handler (§0) |
| **C6, no self-reference** | G6: a borrow whose origin is the body's own local, a by-value capture, or a reborrow through a `&mut` capture may not be live across a `yield`. Every value evaluated before a `yield` and used after it is a crossing value, named or not; C6, C16 and C9 apply to it as to a local (`f(&n, yield(v))` is E0931; `combine(make_string(), yield(v))` is accepted, the temporary a frame slot). There is no two-phase receiver in 0.3: a method call whose auto-borrowed receiver is a body local, a by-value capture or a `&mut` capture, with a `yield` in its arguments, is E0931 with the help `v := yield(e); buf.push(v);` (decision 28; the shape of E0910's `v.push(grow(&mut v))`) | E0931 | The frame holds no pointer into itself, so moving it is a `memcpy` |
| **C7, origins, `Send` and `Sync`** | G7. `C` is `Send` iff its captures and the locals live across a `yield` are, and its body reaches no non-`Send` global (D1). `C` is `Sync` iff its captures and the crossing locals are, by the same judgment with the marker swapped, D1 walk included. `R`, `Y` and `T` do not enter | E0911, E0912 at the consumer; E0602 at a `Send` bound | `R`, `Y`, `T` values pass through a `resume` call on the calling thread. What stays in the frame between resumes is the captures and the crossing locals |
| **C8, value** | G8. `resume` borrows the coroutine `&mut` for the call | E0901; E0911 | One owner, exclusive access while the body runs |
| **C9, drop** | G9 (captures and crossing locals are frame slots dropped by state). An argument is moved into `resume` and owned by the body; a yielded or returned value is moved out. A discarded `yield(e);` drops the received argument at the resumption label (the end of that statement); it is never a frame field. A `yield` in value position is a temporary, dropped with its statement's temporaries, also when the value is discarded further out (the branch value of a `cond` or `match` written as a statement): under C16, a received argument with drop glue that carries the resume origin is then live across a later `yield` of that statement's block (E0942), and the repair is the statement form in the branch, `cond(k => { yield(e); }, …)` (the 0.3 rule; round 2 of the C-1 review). A completed coroutine drops nothing more | — | Every value has one owner in each state |
| **C10, completion** | After the body ends, `resume` traps. (G10 is the generator's: fused) | Run time: exit 134 | Defined behaviour; no value of `T` is invented |
| **C11, one type per slot** | G11, for `Impl(Coroutine(R)(…))`. The erased form is `Box(Dyn(Coroutine(R)(Yield := Y, Return := T)))`, which is `Escapable`: a coroutine that borrows (a capture `cfg : &Config`) erases only to `Box(Dyn(Coroutine(R)(…), p))`, which waits on N2f ([`POST_VBD_PLAN`](../backlog/POST_VBD_PLAN.md)) | E0601, with the help naming the erased form; IMPL_POSITION (G11's positional rule) for a struct field, a bare `fn` type, a `Dyn` method | As G11 |
| **C12, no cycle** | G12 | E0933 | The frame has a finite size |
| **C13, no await** | G13 | E0934; the help: "keep the body free of I/O and let the driver await between resumes; a sequence that awaits is `gen({ … }(io : Io) => …)`". Until ASYNC_GENERATORS AG-1 lands, that form is itself E0943, so C-1's help keeps the first half only ("…, passing what it awaited as the resume argument"; `issues/fixed/2026-12-14-the-coroutine-diagnostics-name-an-unavailable-form-and-only-gen.md`) | A sync frame has no task to suspend |
| **C14, `try`** | E-1's rule unchanged: `try(e)` is legal iff `T` is a `Result` or `Option` the failure converts into, and the resume then returns `.Complete(.Err(…))`. (G14 is the generator's: a body with no result channel yields the error and ends) | E-1's diagnostic | The exit is a `return`, which C3 types |
| **C15, contract** | `accepts`, `yields`, `completes` in the `ensures` of the function that returns the coroutine (§6) | — | §6 |
| **C16, the per-resume origin** | In `Coroutine(R)`, an elided origin inside `R` is fresh at each `resume`. A value whose type carries it may not be live across a `yield`; a value with drop glue is live until its drop. It cannot be yielded or returned (C2) or stored where it would outlive the resume. In a bound, an elided origin in a trait argument is fresh at each call of the trait's methods ([`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) O7-b), so a fixed-origin impl does not satisfy `Coroutine(&T)`. `R`, as written on the parameter or as given by the slot, may contain no spelled origin: E0932 at the `coro` expression (Q4). The `coro` surface is per-resume only in v1 | E0931 across a `yield`; E0923 for a yield, a return or a store; E0932 for a spelled origin | §3 |

What C16 rejects, and the accepted form:

```yo ignore
World :: struct(tick : u64, load : i64);

controller_bad :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    while(true, {
      yield(first.load > limit); // error: `first` is live across this yield (read again on the next turn)
    });
  })
);

// Each resume's argument is read before the next `yield`; `world` is rebound by it.
controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    mut(world) := first;
    while(true, {
      world = yield(world.load > limit);
    });
  })
);

// The consumer lends the world for one resume and may write it before the next.
run :: (fn() -> unit)({
  mut(world) := World(tick : u64(0), load : i64(0));
  mut(ctl) := controller(i64(100));
  while(world.tick < u64(1000), {
    match(
      ctl.resume(&world),
      .Yielded(over) => cond(over => shed(&mut world), true => ()),
      .Complete(_) => ()
    );
    world.tick = (world.tick + u64(1));
  });
});
```

### Diagnostics

One family for the suspendable body, shared by both words. The numbers are proposals, written before E0930–E0932 were taken (`E_GHOST_FN_FORM`, `E_TEMPLATE_SPEC_INVALID`, `E_ENSURES_ON_UNWINDING_INSTALLER`): the family starts at E0933, so the six codes below shift by three (E0930 becomes E0933, …, E0935 becomes E0938), and the registry assigns them in G-1. Each `yo explain` page covers `gen` and `coro` in one text with one example per word.

| Code | Rules | Says |
| --- | --- | --- |
| E0930 | G4, C4, G5, C5 | `yield` outside a `gen` or `coro` body, or inside a closure nested in one |
| E0931 | G6, C6, C16 | A value, named or not, is live across this `yield` that cannot be: a borrow of the body's own local, a method receiver borrowed before a `yield` in its arguments, or a value that carries the resume argument's origin |
| E0932 | G1, G3, C1, C3, C16 | The body's form: not a closure literal; two or more parameters; a `gen` with a parameter or a `return(v)` (the help names `coro`); `R` not known; an origin spelled in `R`, on the parameter or by the slot |
| E0933 | G12, C12 | The frame contains itself |
| E0934 | G13, C13 | `io.await` in the body |
| E0935 | G14 | `try` in a `gen` body whose item is not a `Result` |

Codes are assigned when G-1 and C-1 land, never reserved ahead (ruling of 2026-12-01: E0933 went to the SPEC lane's PR 2, which landed first). The numbers in this section and in §8 are this plan's placeholders. The C-0b corpus spells them as rule names (`tests/generators/corpus.tsv`).

Drafts of the texts that are new here:

```text
error: `first` is live across this `yield`
  help: a borrowed resume argument is lent for one resume. Read what you need before the
        `yield`, or keep the next argument: world = yield(...)

error: a `coro` body takes one parameter, the first resume's argument
  help: pass several values as a tuple or a struct: coro((first : Tuple(A, B)) => ...)

error: this `gen` body has a parameter
  help: a generator takes no value at a resume; a body that does is written coro((first : R) => ...)

error: this value carries the resume argument's origin and cannot be yielded
  help: the consumer's borrow ends when `resume` returns; yield an owned value or a copy

error: `buf` is borrowed across this `yield` as the receiver of `push`
  help: bind the resumed value first: v := yield(e); buf.push(v);

error: the old value of `line` carries the resume argument's origin and is dropped after this `yield`
  help: move it into the operand, or `drop(line)` before the `yield`

error: `Mean` is a coroutine, not an iterator
  help: resume it: match(c.resume(arg), .Yielded(v) => ..., .Complete(r) => ...).
        A body with no resume value and no result is written gen(() => ...)
```

`Generator`, `GeneratorState` and `send` get E0401 help lines that name `Coroutine`, `CoroutineState` and `resume`.

## 3. The per-resume origin

**As built.** The trait's method is `resume : (fn(self : &mut Self, arg : R) -> …)`. With `R = &mut ArrayList(i64)` the impl's parameter is an elided reference parameter, and O2 gives each elided `&` in a parameter type its own origin per call. Today's checker already gives a hand-written coroutine both halves of C16. This block passes `yo check` on the seed and the develop-built binary, compiles and runs (`a has 1`, `b has 1`, `b has 2`, `a has 3`, `done`): the coroutine is resumed with borrows of two locals, one in an inner scope that ends while the coroutine lives on, and `a` is written between two resumes.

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

A hand-written `resume` that stores its argument in the state is E0923 today, with the field's origin elided or declared (`p05a`, `p05b`, `p04c`). So C16 asks the checker for nothing new at the consumer and nothing new for a hand-written impl. It adds the same judgment inside a `coro` body, where the state is every local that lives across a `yield`.

This is the rule Rust cannot express for a coroutine: its coroutine types implement `Coroutine<&'x mut T>` for one lifetime, and rust-lang/rust issue 68923, open since 2020, asks for the `for<'a>` form. Yo needs no higher-ranked type, because the per-call origin of a parameter already exists for `Fn`. For a bound, O7-b says so: an elided origin in a trait argument of `X <: Tr(A…)` (a `where`, an `Impl(…)`, a `Dyn(…)`) is fresh at each call of `Tr`'s methods, and an impl satisfies that position only if its origin there is free. Audit #2215's finding 1 showed the compiler did not check it: a fixed-origin `Keep(p)` satisfied `where(C <: Coroutine(&ArrayList(i64))(…))`, kept the consumer's per-call borrow, and ASan reported `stack-use-after-scope`. That S1, filed against trait-bound matching, is fixed (E0602): `issues/fixed/2026-12-01-a-fixed-origin-impl-satisfies-a-bound-whose-reference-argument-is-elided.md`.

**Why a per-resume argument cannot dangle.** The body is checked with one rigid origin per way in: one for the parameter and one for the value of each `yield` expression. Rigid means no origin the coroutine's type carries contains it. In the compiler each is a rigid origin name the base checker sees (the parameter's, and one per `yield` expression), never the empty origin, which is `static`. C2's exits and the store exits are E0923 and E0909 from O3 and O10 on that name; the body pass that tracks ρ-bindings enforces the liveness clause and is not the only check of any exit ([VERDICTS-117](../verdicts/VERDICTS-117-coro-yield-rebind.md)). Call a value whose type names one a ρ-value. When `resume` returns, no ρ-value is reachable, because each way out of the running segment is closed:

| Exit | Closed by |
| --- | --- |
| The result of `resume` | C2: `Y` and `T` name only origins `C` carries (E0923) |
| The frame: a local that lives across a `yield` | C16's liveness clause (E0931). A local whose type gains the origin by flow inference (`seen.push(world)`) is a ρ-value under the same clause |
| A place reached through a capture | A capture's type is fixed when the coroutine is created. A store through a `&mut` capture is invariant (O3-3): E0923. A push into a by-value capture makes that capture a ρ-value live across a `yield`: E0931 |
| A module-level place or a spawned task | These need a `static` origin or `Escapable` (O10): E0909 |
| A callee | A callee stores an argument only where its signature allows, in a holder the body passed; that holder is then a ρ-value in the body (induction on the callee's own check) |
| A holder reached through the resume argument itself (`first.out.push(first.world)`, with `Feed :: struct(world : &World, out : &mut ArrayList(&World))`) | On an elided `Feed`, `first.out.push(first.world)` is E0923 in the body: O2 gives each elided `&` its own origin, and v1 has no spelling for a per-resume origin shared by two fields of `R` (audit #2215, ruling 5). C-0b's model first read both places as one ρ and closed it at the consumer, by the ordinary call rule (O3-3, E0911); it now gives E0923 in the body (a pointee that names ρ admits no value carrying it), and with that rule and the call rule both ablated `coro-arg-stored-in-arg-holder` reads a dangling reference. The compiler checked neither: a by-value `Feed` holding `&T` and `&mut Option(&T)` passed `yo check` and dropped the write-back into an inline constructor's `&mut` field (ASan `stack-use-after-scope`; audit #2215, finding 2). That S1 is fixed (E0923 in the body, E0911 at the consumer): `issues/fixed/2026-12-01-a-by-value-struct-parameter-stores-one-reference-field-through-another.md` |
| A closure or an inner coroutine that captures a ρ-value | Its type carries the origin, so it is a ρ-value |
| A panic | The process ends |

- **Rebinding keeps the post-RHS order.** `x = yield(e)` evaluates `e`, moves it out, suspends, resumes, drops the old `x`, and stores. Rebinding is free for a value with no drop glue: the old value is dead at the `yield`, and the check is liveness, as G6's is, not scope. An old `x` with drop glue is a crossing local, and if it carries the resume origin it is E0931, with the help "move it into the operand, or `drop(x)` before the `yield`". A discarded `yield(e);` drops the received argument at the resumption label, never in a frame field (C9).
- **Unnamed values cross too.** Every value evaluated before a `yield` and used after it is a crossing value (C6): `f(first, yield(v))` keeps `first` past the suspension and is E0931, as `buf.push(yield(v))` is for its receiver.
- **Drop is a use.** A ρ-value with drop glue still owned at a `yield` is live there. The repair is to consume or drop it first. A struct of plain references has no drop glue (Q11).
- **The consumer's side is the ordinary call rule.** `c.resume(&w)` lends `w` for the call; the result names no lent origin, so the loan ends with the statement.

The argument is relative to O1–O10 as designed, and it is what C-0b's executable model has to confirm, with an ablation that switches C16 off and shows each negative row of §8 turning into a dangling read.

**The fixed-origin reading is reserved (Q4).** A hand-written impl may spell the origin, `impl(generic(p : Origin), Keep(p), Coroutine(&(ArrayList(i64), p))(…))`, and keep the argument across resumes: the type carries `p`, and the consumer's lend lasts as long as the coroutine (`p05c` runs; a place outside `p` is E0923, `p05d`). That is sound in principle and is the only reading Rust has. But both binaries accepted a write to the lent place while the coroutine holds it (`p05e`): §7's S1, now fixed. Under O7-b a fixed-origin impl is usable on a concrete receiver; against a bound that spells the origin it is E0602 until Q4's model rows land, and one type cannot implement both forms (E0612, O1). Q4 stays reserved: a `coro` whose `R` spells an origin, on the parameter or through the slot, is E0932.

**What may cross a `yield`, and what may be yielded:**

| Borrow | Across a `yield` | As a yielded item |
| --- | --- | --- |
| Of the body's own local, or of a by-value capture | No (C6), as G6 | No (C2), as G2 |
| A copy of a captured `&T`, or a `&` to a field reached through a captured `&` | Yes | Yes: its origin is the capture's (`p07c`, `p07d`) |
| A reborrow through a captured `&mut` | No | No. The built rule says so for the hand-written form: E0923, the origin "does not name `self`" (`p07a`) |
| The resume argument, or a reborrow of it | No (C16) | No (C2) |

## 4. `gen` and `coro`

A `gen` body is the `R = unit`, `Return = unit` `coro` body: one kind of body, one set of rules, one meaning of `yield`, one lowering, and one implementation in the compiler ([`GENERATORS`](GENERATORS.md) §6, "The general body"). The two builtins build different values.

| | `gen` value | `coro` value |
| --- | --- | --- |
| Trait | `Iterator(Item := Y)` | `Coroutine(R)(Yield := Y, Return := T)` |
| After the body ends | `next` is `.None` every time (G10) | `resume` traps (C10) |
| `try(e)` on `.Err` | Yields the `.Err`, then ends (G14) | Leaves through `Return` (C14) |
| Consumer | `for`, every adapter | `resume` and a `match` |

**There is no blanket impl from `Coroutine(unit)(Yield := Y, Return := unit)` to `Iterator`.** A user can write one today, and `for` works over it (`p03a`), but:

- **It is not fused.** A `next` after the `.None` resumes a completed coroutine and traps (`p03a`, exit 134).
- **It takes `Iterator`'s one blanket slot.** Two blanket impls of one trait with different bounds are E0612 at the second (`p03c`; [`TRAIT_COHERENCE`](TRAIT_COHERENCE.md) rule 3).
- **It forbids a hand-written `Iterator` on any coroutine type** (`p03b`, E0612).

The bridge is explicit, as Rust's `iter::from_coroutine` is: a std adapter that wraps a coroutine with a done flag and implements `Iterator` (Q12). It is written when a use appears; in most cases the author should have written `gen`.

**Why two words for one body** ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md)). The head word fixes what the body's types do not: the trait, what happens after the end, where `try` sends a failure, and the consumer. A per-type `Iterator` impl written by the compiler for every `coro` whose `R` and `Return` are `unit` would be coherent (it is what G-1b writes for `gen`), and it is rejected because it is implicit: the traits of a value would follow from a parameter count and from whether the body ends in a value, and one value would have two protocols that disagree after the end. `gen` is that impl selected by a written word.

## 5. Lowering, and what G-1 builds

One C struct and one `resume` function per `coro` expression: the generator's lowering (GENERATORS.md §6) with three differences.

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

- **No argument slot in the frame.** The argument is the C parameter; at a resumption label the value of the `yield` expression is that parameter. An owned argument still used after a later `yield` is a crossing local like any other; a borrowed one cannot be (C16). For `R = unit` the parameter is still there: a by-value `unit` lowers to a `uint8_t` C parameter, so `Coroutine(unit)`'s `resume` takes one argument where a generator's `next` takes none (GENERATORS.md §6, "The general body", item 4).
- **Crossing values include unnamed ones.** An operand evaluated before a `yield` nested in the same expression and used after it becomes a frame field when AFA's hoisting lifts the suspension out of the expression, and the per-state drop walk covers it (C6, C9). A method receiver is borrowed before its arguments, so a `yield` in the arguments of a call on a body local is E0931 rather than a borrow into the frame.
- **Early exits.** A `return(v)` or a failed `try` from inside nested blocks, loops and `match`es drops the live locals and the unmoved captures, then sets the finished state (G9). `std/http/wire.yo:643` records that today's async state-machine lowering does not lower a mid-loop `return`; G-1 and AFA-3 lower it, since a coroutine body relies on it (§1's `handshake`).
- **The arm after completion** is the trap, where a generator's returns `.None`.
- **The completion constructor** is `.Complete(v)`, where a generator's is `.None`.
- Everything else is shared: the per-state drop walk, children before parents, the cycle check, `--max-frame-size`, `#line`, one label per `yield`. No allocation, no runtime symbol but the panic, a `switch` and `goto` in one C function for every target.

### The model's numbers

`v98-probes/model/m3_coro.c`, gcc 14.3 and clang 21.1.7 at `-O2`, best of 7, on a loaded box (differences under about 15% mean nothing). **hw** is a hand-written state machine, **co** the lowering above, **gq** the workaround a generator-only language forces: a generator reading a shared byte queue the consumer fills. Workload P is a length-prefixed frame decoder over 50 MB fed in chunks.

| Chunk bytes | co/hw, `resume` inlined (gcc, clang) | co/hw, out of line (gcc, clang) | gq/hw, inlined (gcc, clang) | gq/hw, out of line (gcc, clang) |
| --- | --- | --- | --- | --- |
| 1 | 0.91, 1.11 | 1.11, 1.35 | 2.32, 1.71 | 2.24, 2.49 |
| 16 | 0.84, 0.98 | 0.81, 1.07 | 1.37, 1.24 | 1.49, 1.35 |
| 256 | 0.97, 0.87 | 1.01, 1.01 | 0.88, 0.90 | 1.13, 0.90 |
| 4096 | 0.90, 0.97 | 0.83, 1.06 | 0.98, 1.29 | 1.01, 1.70 |
| 65536 | 1.07, 0.83 | 0.98, 1.03 | 1.23, 1.03 | 0.91, 1.28 |

The frame is 24 bytes for hw and co, and 32 plus a heap queue for gq. A running mean over 200 million steps gives co/hw 1.08 and 0.97 inlined; out of line, 1.01 on clang and 0.62 on gcc, where the hand-written step is the slower function (repeatable, not investigated, and not a claim).

**Re-measured by C-0b** as a benchmark (`scripts/bench-generator-models.sh`, `scripts/bench/models/coroutines.c`). The counts are user-space instructions from `perf stat` rather than times, so they are deterministic on a loaded box. Workload P, per byte, ratio to hw (hw's own count in brackets):

| Chunk bytes | co/hw (gcc, clang) | co/hw, out of line (gcc, clang) | gq/hw (gcc, clang) | gq/hw, out of line (gcc, clang) |
| --- | --- | --- | --- | --- |
| 1 | 1.08, 1.00 (39.9, 71.8) | 1.10, 1.09 | 1.95, 1.35 | 1.70, 1.70 |
| 16 | 1.03, 0.98 | 1.04, 1.07 | 1.29, 1.18 | 1.30, 1.46 |
| 256 | 1.00, 0.99 | 1.00, 1.00 | 1.03, 1.02 | 1.05, 1.12 |
| 4096 | 1.00, 0.98 | 0.99, 0.98 | 1.01, 1.00 | 1.03, 1.06 |
| 65536 | 1.00, 0.98 | 0.99, 0.98 | 1.01, 1.00 | 1.02, 1.06 |

For the running mean, co/hw is 1.09 (gcc) and 1.01 (clang) inlined, and 1.25 and 1.13 out of line. The 0.62 above was a timing artefact; counted, the hand-written step is not the slower one. Neither form allocates, while gq allocates its queue. The frames are 24 bytes for hw and co and 32 for gq in P, and 16 and 24 for hw and co in the mean.

### What G-1 builds

Adopted 2026-11-29 (option (b), §11) and moved to [`GENERATORS`](GENERATORS.md) §6, "The general body": G-1 writes the suspendable body once, for a resume type, a yield type and a return type, and `gen` is its `(unit, Y, unit)` case. The `coro` surface, adopted the same day, is C-1 (§10).

*Judgment*: 150–300 lines more in G-1, and C-1 shrinks from an L to an M. Not measured.

## 6. Contracts

The contract sits where G15's does: in the `ensures` of the function that returns the coroutine. Three per-step forms, each a predicate over one resume; `a` is that resume's argument.

```yo ignore
running_mean :: (
  fn(
    ensures(accepts(c, a => (a < i64(1000000))), yields(c, (a, v) => (v >= i64(0))), completes(c, (a, n) => ((n >= i64(0)) && (n <= i64(1000000)))))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    mut(sum) := i64(0);
    mut(n) := i64(0);
    mut(x) := first;
    while((x >= i64(0)) && (n < i64(1000000)), {
      invariant((n >= i64(0)) && (n <= i64(1000000)) && (sum >= i64(0)) && (sum <= (n * i64(1000000))) && (x < i64(1000000)));
      sum = (sum + x);
      n = (n + i64(1));
      x = yield(sum / n);
    });
    n
  })
);

// A script: each clause relates a value that leaves to the argument of the same resume.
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

// A `&mut` argument: `old(...)` is its value when the resume began.
fill :: (
  fn(
    ensures(accepts(c, buf => (buf.len() < usize(4096))), yields(c, (buf, n) => (n == (old(buf.len()) + usize(1)))))
  ) -> (c : Impl(Coroutine(&mut ArrayList(u8))(Yield := usize, Return := unit)))
)(
  coro((first : &mut ArrayList(u8)) => {
    first.push(u8(0));
    mut(n) := first.len();
    while(true, {
      buf := yield(n);
      buf.push(u8(0));
      n = buf.len();
    });
  })
);
```

`running_mean` stops after a million items because nothing else bounds `sum`: `accepts` bounds one argument, not how many arrive (VERDICTS-118 `d1`, `d2`).

| Form | Meaning | Run-time check (CV-1a) | Body side (CV-1b) | Consumer side (CV-1b) |
| --- | --- | --- | --- | --- |
| `accepts(c, a => P)` | A `requires` of `resume` | Where a resume enters: at the body's start for the parameter, where each `yield` resumes for its value. Kept as every `requires` entry guard is, under both values of `--proved-checks` | Assumed there | Proved at each verified `c.resume(a)` |
| `yields(c, (a, v) => P)` | An `ensures` of `resume` on the `.Yielded(v)` arm: G15 with the argument in scope | Before each `yield`, after its operand | Proved at each `yield` | Assumed in the `.Yielded(v)` arm |
| `completes(c, (a, r) => P)` | An `ensures` on the `.Complete(r)` arm | Before each `return(r)`, at the body's end, at a `try`'s failure exit (C14) | Proved at each | Assumed in the `.Complete(r)` arm |

**What a clause reads.**

- `v` or `r`: the value about to leave. One that is not `Copy` is read through a borrow, as in G15.
- The function's parameters, by G15's rule (GENERATORS §7): one the coroutine captures is read directly; a `&mut` parameter, or one it does not capture, only through `old(...)`, taken once when the coroutine is made.
- `a`, as a parameter of `resume` is read in a contract:

  | | `R <: Copy` (a value, a shared `&T`) | Any other `R` (`&mut T`, an owned type that is not `Copy`) |
  | --- | --- | --- |
  | `accepts` | read directly | read directly: the check runs before the body owns the argument |
  | `yields`, `completes` | read directly | only inside `old(...)`: `old(e)` is `e` evaluated where the resume enters, after the `accepts` check; its value is `Copy` |

  An owned argument is moved into the body, so its state on entry is the only one a clause can state. Through a `&mut` there is a second state, the referent when the resume returns: a plain read of `a` is reserved for it, as `x.*` beside `old(x.*)` in an `ensures` (Q15), and is E0948 in CV-1a. One `old(...)` reads `a` or the function's parameters, not both. An `old(...)` that reads `a` in `accepts` is E0948.
- `yields` takes one binder on an `Iterator` result and two on a `Coroutine` result; `_` names a binder the clause does not read.

**Where the checks are.** `yields` and `completes` are checked wherever an `ensures` is asserted, `accepts` wherever a `requires` entry guard is: every module once DEFAULT_ON_VERIFICATION SE has landed. `--proved-checks erase` removes a `yields` or `completes` check only when CV-1b has proved it, by SAFE_MODE_5B §5.1. It never removes an `accepts` check: that guard is what makes `accepts` an enforced assumption for the body's proofs, and its callers reach it through `Impl`, a generic or a `Dyn` that names no creating function. The slot that holds `a` and the `old(...)` snapshots are set where a resume enters and are never frame fields.

**E0948**, the form error G15a introduced, covers the three forms: a wrong binder count (the help gives the shape for that result); a first argument that is not the function's labelled coroutine result; a clause that is not a whole `ensures(...)` argument; a function whose body does not end in the `coro` expression (a hand-written coroutine states its contract on `resume`); a parameter or `a` read outside the rules above; a predicate that cannot run, except a `yields` or `completes` clause in a module whose every function must be proved (`pragma(Pragma.Verify);`), where the verifier proves it instead (CV-1b, D14). *Widened by DEFAULT_ON_VERIFICATION D17 (v0.2.91):* the exception covers every module the verifier proves, `verify+` included, and there such a clause fails the build unless it is proved at every site (its report's `no_fallback` is `yields#N` or `completes#N`). An `accepts` that cannot run stays E0948 everywhere: the body's proofs assume it, and only its check makes that sound.

**`accepts` where the creating function is no longer named** (audit #2215, ruling 2). Where the verifier walks a function in which a coroutine with `accepts(c, a => P)` flows to a static type that no longer names its creating function (a generic `C`, an `Impl(Coroutine(R))` parameter, a `Dyn` coercion), the verifier proves `∀ a : R. P(a)`, refuting with a counter-example, and the `yields` and `completes` facts are dropped there. A consumer-side `requires(accepts(c, a => Q))` with `Q ⇒ P` is CV-2.

**A `coro` body is easier to verify than the state machine it replaces.** The body is a sequential program: an invariant that holds across resumes is a loop invariant, stated once, and ownership gives the frame rule (nothing outside the coroutine changes a crossing local between two resumes). In a hand-written machine the same invariant is a predicate over the state tag and the fields, proved again by every arm of the `resume` match.

| Stage | With | Content |
| --- | --- | --- |
| **CV-0** | C-1 | A `coro` body is outside the subset and is reported so, never as a silent `ok`. A consumer's `c.resume(a)` is an opaque call that may change `c` and what it was lent. The trap after completion is a run-time check that is never elided |
| **CV-1a** | C-3 (v0.2.89) | `accepts`, `yields`, `completes` as spec forms; E0948; the run-time checks above; a function that states one is `subset-error` in the verifier, never `ok`. §6's fixtures in `tests/generators/spec/` (VERDICTS-118) |
| **CV-1b** | v0.2.90 (built) | The proofs: stage 1 of G15 with one more binder. The body owes `yields` and `completes` at their sites and assumes `accepts` where a resume enters; a consumer owes `accepts` at `c.resume(a)` and assumes the arm's clause; a proved check is erased by SAFE_MODE_5B §5.1. Needs Q14 |
| **CV-2** | on demand | Histories: ghost sequences of the arguments sent and the values yielded, a ghost `completed(c)` predicate that turns the trap into a proof obligation, trace contracts; a consumer-side `requires(accepts(c, a => Q))` |

### CV-1b as built

- **The body.** The verifier walks the raw body of the `coro` expression the function ends in, as G15b walks a `gen` body. The closure's parameter is a fresh constant, the argument of the first resume, and every `accepts` clause is assumed of it. A `yield(e)` owes each `yields` clause of `e` and the argument in hand (`yields#K@row:col`), then binds the next argument fresh and assumes `accepts` of it. A `return(r)`, a `try`'s failure and the body's end owe each `completes` clause (`completes#K@row:col`). A clause reads the parameters at their values on entry, and `old(e)` is `e` where the resume entered.
- **Loops (Q14).** A loop whose body yields changes the argument in hand, so the verifier havocs it at the head and assumes `accepts` of the new one. Two facts it derives and checks tie it back to the program, with no new name: a local `l` that only `l = yield(e)` writes in the loop is the argument at every head (true on entry, checked at each back-edge); and a `while(true, …)` whose first statement is a `yield` of a name or a literal owes that `yield`'s clause at the loop's entry and back-edges and assumes it at the head. §6's three examples prove with these.
- **The consumer.** A call to a function with per-step clauses hands back a coroutine the walk follows by name. `c.resume(a)` owes each `accepts` clause of `a` (`accepts#K@row:col`) and its result carries the facts `.Yielded(v) ⇒ yields(a, v)` and `.Complete(r) ⇒ completes(a, r)`, on the path from the resume on, so a `match` arm or any later test of the state sees them. A coroutine passed to any call (`c`, `&c`, `&mut c`) owes `accepts` of an arbitrary argument there (ruling 2, `__yo_coro_any_arg` in a counter-example), and its facts do not follow it. A `resume` on a coroutine the function did not create (a generic `C`, an `Impl` parameter) stays outside the subset (CV-0).
- **Erasure.** Under `--proved-checks erase` a `yields` or `completes` clause's checks leave the body when the function is `ok` and every site that owed the clause proved it with no unenforced assumption (SAFE_MODE_5B §5.1). `accepts` checks always stay.
- **Fixtures.** §6's three examples and the violations are in `tests/spec/fixtures/valid/` and `negative/` (`coro-*.yo`), each with a case in `tests/internal/verifier-negative.test.yo`; `tests/generators/spec.tsv` names them.

**What [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) loses: nothing relative to today.** `yo verify` on a hand-written `resume` with an `ensures`, and on its consumer, reports both as outside the subset (`p10a`): a `&mut` struct receiver is not in it now. Relative to the planned struct subset there is an ordering cost: a hand-written machine becomes provable when structs enter the subset, and a `coro` body waits for CV-1. *Judgment*: for protocol code that window has to be short, so CV-1 belongs with or right after C-1.

## 7. Found while probing

Filed with this plan. Each doc has a reproducer under `issues/repros/` and its output on the v0.2.80 seed and a develop-built binary. They are general bugs, fixed whether or not coroutines are adopted.

| Finding | Probe | Severity | Blocks | Issue |
| --- | --- | --- | --- | --- |
| A holder with a spelled origin, lent `&mut` to a method or a free function that stores an argument of that origin, does not freeze the lent place afterwards. `yo check` passes; ASan reports a heap use after free. No coroutine is involved | `p05e`, `p05f`, `v_a` | **S1** | Q4 | [`issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`](../../issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md) |
| A generic trait impl whose method calls itself passes `yo check` and emits a call to an undeclared C function; the same recursion in a concrete impl runs | `p03f`, `n2a` | S2 | — | [`issues/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function.md`](../../issues/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function.md) |
| `Keep(p)` where `Keep` is a plain struct reports E0901, "`Origin` is move-only", with the help `derive(Origin, Copy, Clone)` | `v_d` | S3 | — | [`issues/2026-11-29-a-plain-struct-applied-to-an-origin-reports-origin-as-move-only.md`](../../issues/2026-11-29-a-plain-struct-applied-to-an-origin-reports-origin-as-move-only.md) |
| `.Some(&self.xs(k))`, a reference to an element indexed through a reference field as a variant payload, is E0610 "No method `xs`"; the same expression as a function's tail is accepted | `t9b`, `u1`–`u9` | S3 | — | [`issues/2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload.md`](../../issues/2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload.md) |

**Prerequisites C-1 shares with G-1** (already filed; each has a coroutine face):

| Issue | Coroutine face | Blocks |
| --- | --- | --- |
| [`issues/fixed/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c.md`](../../issues/fixed/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c.md) | A result typed `Impl(Coroutine(i64)(Yield := i64, Return := i64))` leaves `Yield` abstract: E0610, no method `fmt` on `Yield` (`p02e`) | C-1 |
| [`issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md`](../../issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md) | `Box(Dyn(Coroutine(i64)(Yield := i64, Return := i64)))` is E0610 on `Yield` (`p08a`); `&mut Dyn(Coroutine(i64))` passes `check` and the thunk is invalid C (`p08b`; E0614 since C-2, [`issues/fixed/2026-12-15-a-dyn-that-leaves-an-associated-type-unbound-emits-invalid-c.md`](../../issues/fixed/2026-12-15-a-dyn-that-leaves-an-associated-type-unbound-emits-invalid-c.md)) | C-2 |
| [`issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md`](../../issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md) | C7's capture rule is G7's | C-1 |
| [`issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md`](../../issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md) (audit #2215, finding 4; fixed in v0.2.83) | `Yield := &T`, `Return := &T`, `Item := &T` failed `yo check` | G-1, C-1 |
| [`issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`](../../issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md) (audit #2215, finding 5, S2) | `impl(generic(C, R), where(C <: Coroutine(R)), Box(C), Coroutine(R)(…))` never matches: `R` is not bound by `Box(C)` (E0602, E0623) | `Box(C) <: Coroutine(R)` forwarding (v0.2.88, §10) |
| Audit #2215's two S1s, both fixed: `issues/fixed/2026-12-01-a-by-value-struct-parameter-stores-one-reference-field-through-another.md` and `issues/fixed/2026-12-01-a-fixed-origin-impl-satisfies-a-bound-whose-reference-argument-is-elided.md` | A fixed-origin impl satisfies an elided bound (finding 1); a by-value `Feed` loses its write-back (finding 2) | C-1, hard; by v0.2.87, target v0.2.83 |

**As-built facts the design rests on** (both binaries):

- `Tr(args)(Assoc := T)` binds an associated type of a parameterised trait (`p02f`, `p02g`, `p02h`). No file in `std/`, `src/`, `tests/` or `docs/` used the form; `.github/instructions/yo-syntax.instructions.md` now records it.
- An impl with `Item : &i64` whose `next` returns a reference into `self` gives the consumer the lending reading: moving the iterator while the item is live is E0911, also inside a generic function, per instantiation (`p06`, `p06b`). Q5 builds on it.
- An item typed with an impl's origin parameter is tracked into the consumer: writing the place while the item is live is E0911 and names the item (`t4`).

## 8. The corpus

Each row is a program for G-0c's executable typing model and then for `tests/`. "Today" is the verdict of the hand-written twin on the develop-built binary, where one exists.

Negative rows:

| Row | Shape | Expect | Rule | Today (twin) |
| --- | --- | --- | --- | --- |
| `coro-arg-live-across-yield` | `first : &World`; `yield(a)`; then `first.load` | E0931 | C16 | — |
| `coro-arg-reborrow-across-yield` | `r := &first.items;` `yield(())`; `r.len()` | E0931 | C16 | — |
| `coro-arg-in-crossing-collection` | A body local `seen : ArrayList(&World)` used after a `yield`; `seen.push(world)` | E0931 | C16 | E0923 (`p05a`) |
| `coro-arg-holder-dropped-after-yield` | A value with drop glue that holds the argument, still owned at a `yield` | E0931 | C16 | — |
| `coro-arg-in-closure-across-yield` | A closure that captures the argument, called after a `yield` | E0931 | C16 | — |
| `coro-arg-stored-through-mut-capture` | `{ out }` with `out : &mut ArrayList(&World)`; `out.push(world)` | E0923 | C16 | E0923 (`p05b`, `p04c`) |
| `coro-arg-yielded` | `yield(first)` with `first : &World` | E0923 | C2 | — |
| `coro-arg-returned` | The body's value is the last argument | E0923 | C2 | — |
| `coro-arg-origin-spelled` | A `coro` parameter typed `&(World, p)` | E0932 (Q4) | C16 | E0911 (`p05e`; §7's S1 is fixed) |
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
| `coro-as-for-source` | `for(c, …)` over a coroutine | E0610, the help names `gen` and the adapter | §4 | E0610, no `into_iter` (`t3`) |
| `coro-blanket-iterator` | A user's blanket `Iterator` impl over `Coroutine(unit)` beside another blanket or a concrete impl | E0612 | §4 | E0612 (`p03b`, `p03c`) |
| `coro-arg-stored-in-arg-holder` | The argument stores its own `world` into its own `out` (§3's exit table) | E0923 in the body (ruling 5; the model first gave E0911 at the consumer, reading one ρ for both fields) | C16, O3-3 | — (found by C-0b's model) |
| `coro-capture-stored-in-arg-holder` | A captured `&World` pushed into the argument's `&mut ArrayList(&World)` | E0923 | C16 | — (found by C-0b's model) |
| `coro-arg-subexpr-across-yield` | `use_two(first, yield(i64(0)))` with `first : &World` | E0931 | C16 | — (audit #2215) |
| `coro-local-ref-subexpr-across-yield` | `use_two(&n, yield(i64(0)))` with `n` a body local | E0931 | C6 | — (audit #2215) |
| `coro-receiver-across-yield` | `buf.push(yield(()))` with `buf` a body local | E0931, the help binds the value first | C6 | — (audit #2215) |
| `coro-slot-origin-spelled` | `coro(first => …)` at a slot `Coroutine(&(World, p))` | E0932 (Q4) | C16 | — (audit #2215) |
| `coro-no-yield-no-slot` | `c := coro((x : i64) => (x + i64(1)))` | E0613 | C2 | — (audit #2215) |
| `coro-zero-param-non-unit-slot` | `coro(() => …)` at a slot `Coroutine(i64)` | E0601 | C1 | — (audit #2215) |
| `coro-impl-in-struct-field` | A struct field typed `Impl(Coroutine(unit)(…))` | IMPL_POSITION (G11's positional rule) | C11 | — (audit #2215) |
| `coro-impl-in-fn-type` | A bare `fn` type whose result is `Impl(Coroutine(unit)(…))` | IMPL_POSITION | C11 | — (audit #2215) |
| `coro-impl-in-dyn-method` | A `Dyn` trait method whose result is `Impl(Coroutine(unit)(…))` | IMPL_POSITION | C11 | — (audit #2215) |
| `coro-yield-arg-in-static-holder` | `S.r = .Some(yield(v))` with `S.r : Option(&(World, static))`; twin with `first` | E0923 | C16, O10 | — (VERDICTS-117) |
| `coro-yield-arg-to-static-param` | `keep(yield(v))` with `keep : fn(r : &(World, static))`; twin with `first` | E0923 | C16, O10 | — (VERDICTS-117). A test of `tests/coroutines.test.yo`, with the struct-of-borrows twin `keep(f.world)`, not a corpus row: the reference checker has no `static` origin |
| `coro-arg-stored-in-global` | `G = .Some(first)` and `G = .Some(yield(v))` with a module-level `G : Option(&(World, static))` | E0923 | C16, O10; needs VERDICTS-117's F15 fix | — (VERDICTS-117) |
| `coro-yield-arg-*` | A twin of each C16 and C2 negative row with the ρ-value taken from a `yield`, at `&T` and at `&mut T` | as the original | C16, C2 | — (VERDICTS-117) |
| `coro-arg-projection-across-yield`, `coro-arg-mut-projection-across-yield`, `coro-yield-arg-projection-across-yield`, `coro-yield-arg-mut-projection-across-yield` | `r := first.load_ref()` (a `-> &T` / `-> &mut T` method), or the same through `w := yield(v)`; `yield(v)`; `r.*` | E0931 | C16 (the `&mut` twins are C6's too: a reborrow through a `&mut` binding of the frame) | — (the C-1 review's second reader, finding F-B) |
| `gen-with-parameter` | `gen((x : i32) => …)` | E0932, the help names `coro` | G1 | — |
| `gen-return-value` | `return(i32(1))` in a `gen` body | E0932, the help names `coro` | G3 | — |

Positive rows:

| Row | Shape | Expect | Rule | Today (twin) |
| --- | --- | --- | --- | --- |
| `coro-running-mean` | §1's example; `x = yield(…)` | runs: 10, 15, done 2 | C1–C3 | runs (`p01`, `p02f`) |
| `coro-zero-parameter` | `coro(() => { yield(i32(1)); true })`; `c.resume(())` | runs | C1 | — |
| `coro-arg-per-resume-places` | Resumed with borrows of two locals, one in an inner scope; the first written between resumes | runs; pending on P1b-1a (VERDICTS-117) | C16 | runs (`p04`; §3's block) |
| `coro-arg-struct-of-borrows` | The frame decoder: `Feed :: struct(input : &ArrayList(u8), out : &mut Sink)` | runs; ASan clean | C16 | runs (`p04b`) |
| `coro-arg-rebound-by-yield` | `x = yield(v)` with `x : &World`, read before the next `yield` | accepted; pending on P1b-1a (VERDICTS-117) | C16 | — |
| `coro-arg-owned-across-yield` | `first : String` used after a `yield` | accepted; the frame owns it | C9 | — |
| `coro-capture-ref-across-yield` | A captured `&ArrayList(T)` read on both sides of a `yield`; an item `&T` with the capture's origin | runs | C6, C2 | runs (`p07c`, `p07d`) |
| `coro-moved-between-resumes` | Moved into another binding and into a `Box` between resumes | runs | C8 | runs (`p01`) |
| `coro-dropped-suspended` | Dropped while suspended with a `String` local live | ASan and LSan clean | C9 | — |
| `coro-dropped-unstarted`, `coro-dropped-complete` | The other two drop states | ASan and LSan clean | C9 | — |
| `coro-temp-dropped-suspended` | `combine(make_string(), yield(()))`, dropped while suspended there | accepted; the temporary is a frame slot the drop walk frees | C9, C6 | — (audit #2215) |
| `coro-resume-after-complete` | A resume after `.Complete` | compiles; exit 134 with the message | C10 | exit 134 (`p03a`) |
| `coro-generic-consumer` | `where(C <: Coroutine(i64)(Yield := Y, Return := T))` and the `Impl` parameter form | runs | C2, C11 | runs (`p02f`, `p02g`) |
| `coro-boxed-dyn` | `Box(Dyn(Coroutine(i64)(Yield := i64, Return := i64)))` | runs | C11 | runs (`p08a`; C-2: `d.resume(x)` through the box, `p08b` with its bindings) |
| `coro-try-result-return` | §1's handshake written with `try` | runs; an early `.Err` completes | C14 | runs (the hand-written handshake, `examples/e1`) |
| `coro-send-across-thread` | Owned captures; created on one thread, resumed on another | runs; TSan clean | C7 | — |
| `coro-nested` | A coroutine that owns and resumes another, by value | runs | C12 | — |
| `coro-arg-fresh-binding` | `w := yield(v)` at `&T` and `&mut T` | runs | C3, C16 | — (VERDICTS-117) |
| `coro-arg-fresh-then-repoint` | `w := yield(v); world = w;` | runs | C3, C16 | — (VERDICTS-117) |
| `coro-arg-two-fresh-in-one-scope` | Two successive `w1 := yield(..)`, `w2 := yield(..)` in the body's top scope, at `&World` and at `Feed` | accepted | C16 | — (VERDICTS-117) |
| `gen-unchanged` | Every row of GENERATORS.md §9.1 | the same verdicts | G1–G15 | — |

### C-0b as built

Built with GENERATORS G-0c on the branch `v0283/gen0` (v0.2.83). The model, the corpus, the twins and the `today` gate are shared, and are described in GENERATORS §9.5.

- **§8's rows.** Every row above has a program in `tests/generators/corpus/`, 56 `coro-` rows (46 at C-0b, ten from audit #2215) plus §8's two `gen-` rows. The reference checker gives each one its expected verdict. For COROUTINES' placeholder codes it gives the rule name: LIVE_ACROSS_YIELD for E0931, BODY_FORM for E0932, YIELD_PLACEMENT for E0930, FRAME_CYCLE for E0933 and AWAIT_IN_BODY for E0934.
- **The C16 ablation.** With C16 switched off, eight negative rows are accepted and each run reads a dangling reference: six of §8's seven C16 rows, and C2's `coro-arg-yielded` and `coro-arg-returned`. The seventh, `coro-arg-origin-spelled` (Q4), is still E0911 at the consumer, as its twin is today; forced to run, it reads a stale value. The fixed-origin reading is sound.
- **The twins**, recorded in the manifest's `twin` column, against the "Today" column above. Each agrees with it, except that `coro-arg-origin-spelled` is now E0911. `coro-boxed-dyn` is still blocked by the filed `Dyn` bug (E0610).
- **Found by the model.** §3's exit table missed the row for a holder reached through the resume argument itself (now in the table). C16's rigidity also cuts the other way: a captured reference cannot be stored into the argument's holder (`coro-capture-stored-in-arg-holder`), because nothing relates the capture's origin to the per-resume one. Both are rows above.
- **Crossing values** (audit #2215, finding 3). The model first checked a `yield` only at statement level, so `f(first, yield(v))` and `f(&n, yield(v))` were accepted. It now carries the values evaluated before a nested `yield` and used after it (earlier arguments, an auto-borrowed receiver) as crossing values, and its interpreter lowers a nested `yield` as AFA's expression hoisting does, each earlier operand to a frame temporary. With C16 or G6 ablated, the three new negative rows read a dangling reference.
- **The C model's table** is a benchmark (§5, "Re-measured by C-0b").
- **§9's census** (row 2): `scripts/census-resumable-machines.py` finds a struct with a field typed by an enum of the same file, and a method that both `match`es on that field and assigns it. It runs on the v0.2.82 candidate's std and on `markdown-yo`, the one example repository cloned on the census machine; the others were not counted. It found no resumable machine. Its one std hit, `HashMapEntry._slot : BucketProbe` (`or_insert`), is an entry API that runs once, not a machine. On `src/` it finds none either. Its only hit in `tests/` is the handshake twin, which also shows that the detector finds a real machine. Its zero is a lower bound (audit #2215, finding 9.4): it misses a phase kept in an integer, `bool` or `Option` field, an enum imported from another module, `cond((self.state == …) => …)` dispatch, and a step method whose phase a helper method advances.
- **§9's eval arm** (row 3): `scripts/eval/coroutines/`. The three tasks are a framed decoder (`decoder()` resumed with `u8`), a handshake (`handshake(user)` resumed with `String`) and a tick-driven controller (`controller()` resumed with `&World`, C16's program). Each has a producer and a consumer. Arm S writes the producer as a state struct with a hand-written `Coroutine(R)` impl; arm C writes it as a `coro`. Each guide has the same worked example. A harness per task drives the consumers. `validate.sh` compiles each reference with each harness against the recorded output; `ref-S.yo` passes on the v0.2.82 candidate. The grading scheme (whole, producer, consumer) is in the script's header. The arm runs on a C-1 build. `guide-C.md` banned `yield` inside a `for(xs, x => …)` callback, which C4 and G4 allow; it now says what `guide-K.md` says (audit #2215, finding 9.1). Lengths: guide-C 271 words (267 before), guide-S 240.

## 9. The gates

**The case.** VERDICTS-98 §6 writes four programs out.

| Program | Is a coroutine the right tool? |
| --- | --- |
| A protocol handshake | **Yes, the strongest case.** 10 lines against 41 for the hand-written twin (a phase enum, a struct, a `match` whose every arm sets the next phase). The script reads top to bottom |
| A push parser (sans-IO) | Yes. The parser owns no I/O and an async task can feed it, which fills the gap GENERATORS Q13 leaves until async generators exist. 32 lines against 45, and the refill loop is written at each of its three sites, because C5 allows no helper to yield |
| A simulation driver resumed with `&World` each tick | Yes, and it is the program C16 exists for |
| An incremental hasher | **No.** Its control state is trivial; a struct with `update` and `finish` is shorter and `Clone` |

**The demand in the tree is weak.** `std` has no explicit resumable state-machine struct. One candidate: `std/http/wire.yo` re-scans its accumulated buffer inside an `io.async` loop; C-4 converted it (§10, "C-4's framer"). The example repositories were not censused.

**The costs.** One more reserved word; a second consumer protocol beside `Iterator` that no adapter covers; one new soundness rule in the checker and the model; docs in two languages and a pack entry; CV-1 close behind; a feature name whose prior, for a model, is mostly async (VERDICTS-98 §10 found no study of models writing two-way coroutines, and no pilot was possible without a build).

**The gates and the evidence**, produced by C-0b, G-1b's eval gate run (GENERATORS §9.3, M2) and G-1. Rows 1 and 4 are gates: C-1 does not merge until each holds. Rows 2 and 3 shape C-1 to C-5's scope (the docs' examples, the diagnostics, whether delegation (Q6) comes early); they do not decide whether `coro` ships.

| | Evidence | Kind | Reads as |
| --- | --- | --- | --- |
| 1 | The executable model accepts §8's positive rows and rejects its negative rows, and the ablation of C16 turns each negative row into a dangling read | **Gate** | The rules are right; without this, no C-1. If C16 alone fails, v1 ships with owned resume arguments only and the borrowed form waits for a sound rule |
| 2 | A census of hand-written resumable machines (a state tag plus a step method) in `std` and the example repositories | Scope | Demand: which machines C-4 converts and which the docs show |
| 3 | An eval arm: the same push tasks (a framed decoder, a handshake, a tick-driven controller) written as a state struct and as a `coro`, on a C-1 build with P1b-1a, graded on first-attempt compile and on behaviour, with the consumer loop graded separately | Scope | Where models go wrong, so the diagnostics, the `yo explain` pages and the pack target it. The consumer side is where errors are expected |
| 4 | G-1 is merged behind its gates M1 and M2 (GENERATORS §9), with the corpus green in `target` mode | **Gate** | Whether the shared body, its diagnostics and its repairs work for models at all (G-4, in C-1's release, is too late to gate it) |

Two more arms run on the same C-1 build ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md); recorded, not gates). **B:** GENERATORS §9.3's six tasks written as `from_coroutine(coro(() => …))`, the adapter given in the head file, against arm K's recorded numbers. **X:** one file with three of the six iterator tasks and the three push tasks, one guide that is the planned pack entry; the measure is the wrong-head rate on first attempts (a `coro` where an iterator is asked, a `gen` with a parameter or a `return(v)`, `for` over a coroutine, `resume` on a generator), by tier.

Q1 is answered by this split: the gates are pass or fail, and rows 2 and 3 carry no threshold.

## 10. The PRs

The releases follow [`POST_VBD_PLAN`](../backlog/POST_VBD_PLAN.md) §4's map to v0.3.0. The generators decision moved from v0.2.88 to v0.2.86 on 2026-12-01 (the maintainer asked for `gen` and `coro` in 0.3; taken 2026-12-08, VERDICTS-100: `gen` adopted, the benchmark and eval conditions are quality bars on G-1's merge, M1 and M2, repaired until met, and the maintainer's directive of the same day puts `gen` and `coro` in 0.3 whatever they read), and C-1 moved from v0.2.90–91 to v0.2.89 with it. See GENERATORS.md §10.

| PR | Release | Seed | Content | Size | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **C-0a** | now | no | This plan; §7's four findings filed; GENERATORS.md §10 and §11, the plan index and the roadmap point here | S | refs check; fmt |
| **C-0b** | v0.2.83, with G-0c | no | The typing model and corpus take the resume argument; §8's rows in `today` mode; the C16 ablation; the C model's table as a benchmark; §9's census script; the eval arm's tasks. Built on `v0283/gen0`; results in §8, "C-0b as built" | M | the corpus in `today` mode |
| **G-1** | v0.2.87 | A | Builds the general body (GENERATORS.md §6, "The general body") | — | — |
| **Matcher fix** | v0.2.88, beside G-2's `Box(I) <: Iterator` | no | **Landed with G-2** (`tests/impl.test.yo`). A generic impl whose trait argument the receiver does not bind (audit #2215, finding 5): general S2 work in `src/evaluator/values/impl.yo`, tested on the hand-written twin | M | the issue's reproducers as tests |
| **C-1** | after G-3, v0.2.89 | A | `coro` reserved; `Coroutine` and `CoroutineState` in the prelude; C1–C13 and C16; the lowering; the diagnostics; CV-0; `tests/coroutines.test.yo`; the coroutine benchmarks on the C-1 build; the `yield`'s rigid origin and the `static`-exit rows (VERDICTS-117) | M | §9's gates; the corpus in `target` mode; §5's table on the C-1 build; ASan; an emit-diff of `src/main.yo` with no change |
| **C-2** | v0.2.90 | A | **Built** (below). The `Box(C) <: Coroutine(R)` prelude impl (`C : ?Sized`); the `Dyn` rows; C12's `yo fix` repair | M | the `Dyn` rows run |
| **C-3** | v0.2.89 | A | C14; CV-1a (§6): the three forms, E0948, the run-time checks at every exit kind including a `try` failure; VERDICTS-118's hand-overs 1, 4, 5 and 6 (2 and 3, a registry of check sites, had no reader and were removed: CV-1b records the sites its proofs need) | M | §6's fixtures (`tests/generators/spec.tsv`); the three violation cli-cases; `tests/generators/model.yo` renames its `accepts` |
| **CV-1b** | v0.2.90, after G15b | A | **Built** (lane `cv1b`): the proofs (§6, "CV-1b as built") | M | the fixtures' CV-1b column |
| **P1b-1a** | v0.2.89 | no | R-ASSIGN for call and chain leaves (BORROW_CHECKER_COMPLETENESS §7); flips the two pending rows and C-1's E0942 help | S–M | its rows in both spellings; G-B negatives under ASan |
| **C-4** | v0.2.90, after P1b-1a | B | Docs in both languages; the pack; `yo explain`; the iterator adapter if a use exists; `std/http/wire.yo`. Limited to the C-1/C-3 surface: no `Box(C)` forwarding, no `Dyn`; the docs' erased-form section merges after C-2 or in v0.3.0's docs pass; the docs are a section of `GENERATORS.md`; the pack entry is completed, not added. **Built** (branch `v0290/docs`): `docs/en-US/GENERATORS.md` and its twin (G-4 had not landed, so the page carries the `gen` half too), the pack's "Suspendable bodies" entry, `yo explain` text for E0943–E0945 now covering `coro`, E0941, E0942 and E0948 already did; no adapter (Q12: no program turns a coroutine it does not own into an iterator); `std/http/wire.yo` is built ("C-4's framer" below). | M | develop's battery |
| **C-5** | on demand | A, B | CV-2; delegation; lending yields; the fixed-origin argument | L each | — |

- **Seed gating.** C-1 adds one builtin name. The prelude text (the trait and the enum) is plain Yo that the v0.2.80 seed accepts, so it can land in the same PR. std writes `coro` one release later (C-4).
- **Blocked by** §7's three shared prerequisites, as G-1 and G-2 are, and by audit #2215's two S1s (O7-b's bound matching, the `Feed` write-back): hard C-1 prerequisites, landing by v0.2.87 (target v0.2.83). Finding 4 (`Item := &T`) landed in v0.2.83, ahead of its G-0d slot.
- **If the matcher fix slips**, 0.3 ships with `b.*.resume(arg)` and the forwarding impl moves to v0.3.x. (It did not: C-2 landed the impl.)

**C-2 as built** (v0.2.90):

- **The forwarding impl.** `std/prelude.yo` has `impl(generic(C : ?Sized, R : Type, Y : Type, T : Type), where(C <: Coroutine(R)(Yield := Y, Return := T)), Box(C), Coroutine(R)(…))`, whose `resume` resumes `self.*.*`. A box of a `coro` value, of a hand-written coroutine and of the erased form is resumed by `b.resume(arg)` and meets a `where(C <: Coroutine(R)(…))` bound.
- **The erased form.** At `C := Dyn(Coroutine(i64)(…))` the impl's `R`, `Y` and `T` occur only in its where clause, and the matcher read a trait argument only from the impl registries, never from a `Dyn`'s list: `d.resume(x)` was E0623 and the bound E0602 ([`issues/fixed/2026-12-15-a-forwarding-impl-binds-no-trait-argument-from-a-dyn.md`](../../issues/fixed/2026-12-15-a-forwarding-impl-binds-no-trait-argument-from-a-dyn.md), a user trait reproduces it). `p08a` already ran through `d.*.resume(x)`.
- **`p08b`**, `&mut Dyn(Coroutine(i64))` with no bindings, cannot run: the `Dyn` erases `Yield` and `Return` with the concrete type, so `resume` has no one C type. It passed `check` and emitted a struct cast; a member that names an associated type the `Dyn` leaves unbound now has no vtable slot, and calling it is E0614, one diagnostic naming every unbound type with the binding to write as its help (per member, as for `Self`; Rust's E0191 on the type was rejected: `TRAIT_OBJECTS.dyn-unbound-assoc-per-member`) ([`issues/fixed/2026-12-15-a-dyn-that-leaves-an-associated-type-unbound-emits-invalid-c.md`](../../issues/fixed/2026-12-15-a-dyn-that-leaves-an-associated-type-unbound-emits-invalid-c.md); `Dyn(Iterator)` had the same bug). The borrowed erased form is `&mut Dyn(Coroutine(i64)(Yield := i64, Return := i64))`, and it runs; lent a `coro` value (`dyn(&mut c)`, `c` typed by the `Impl(...)` result) it emitted a vtable whose `resume` wrapper was never written, as `dyn(&mut g)` of a generator did ([`issues/fixed/2026-12-15-a-dyn-over-a-lent-impl-value-emits-a-vtable-without-its-wrappers.md`](../../issues/fixed/2026-12-15-a-dyn-over-a-lent-impl-value-emits-a-vtable-without-its-wrappers.md)).
- **C12's repair.** E0944 on a coroutine boxes the call the kept local is bound from, `inner := Box.new(depth(n - 1))`, as G-2's does for a generator, and `yo fix` writes it (`tests/cli-cases/fix-boxes-a-recursive-coroutine`). A coroutine that carries an origin is not offered the repair (E0909, as G-2).
- **Tests.** `tests/coroutines.test.yo`'s C-2 section (the box, two coroutine types at one `Box(Dyn(…))` slot resumed four ways, the lent `&mut Dyn(…)`, E0614 without bindings; `boxed_depth` resumes its box directly), `tests/impl.test.yo` and `tests/dyn.test.yo` for the two fixes.

**C-4's framer** (v0.2.90, `std/http/wire.yo`):

- §9's one candidate, `read_http_message_buffered`'s read loop, re-ran the whole framing decision over its accumulated buffer after every read (the header search, the field parse, a full `dechunk`), quadratic in a message read in many pieces. It is now `message_framer`, a `coro` resumed with `&ArrayList(u8)`: the first resume hands it the bytes carried from the previous message, each later one a read's bytes, and an empty list after the first is the close. It yields `()` to ask for more and frames as it goes, each byte scanned a bounded number of times; the `io.async` loop is its driver and holds it across each `await`.
- **Suggestion 10.4 adopted** (`plans/DECISIONS.tsv` `COROUTINES.10-4`). C2 forbids completing with a borrow of the last argument, so the framer cannot hand back the next message's bytes as a view of the read. Three readings were weighed. A count, `Framed(message, consumed)`, leaves the leftover in the driver's buffer, which copies it into the connection's carry once. An owned `rest : ArrayList(u8)` in the result is a second copy, out of the frame. A framer that never takes bytes past its boundary needs a driver that knows the boundary, which is the framer's job. The count is the one that is C2-legal at no extra copy.
- **The resume type is `&ArrayList(u8)`, not `&[u8]`**: a `coro` resumed with a slice reference emitted invalid C (`issues/fixed/2026-12-16-a-coro-whose-resume-type-is-a-slice-reference-emits-invalid-c.md`, fixed in v0.2.91).
- **The body binds no received argument.** Each refill is `data = _appended(data, yield(()))`: a binding `bytes := yield(())` in one loop was E0942 at the `yield` of a later loop (`issues/fixed/2026-12-16-a-coro-resume-binding-in-a-loop-is-called-live-across-every-later-yield.md`), and `take(&mut data, bytes)` made `data` a carrier of the resume origin whatever its type (`issues/fixed/2026-12-16-a-coro-local-lent-mut-beside-a-borrowed-resume-argument-is-e0942.md`). Both were checker false positives, fixed in v0.2.91; the shape the framer uses is the one C6 asks for anyway, since a `&mut data` beside the `yield` would be a frame borrow across it. `wire.yo` is in the compiler's own build graph, so the natural refill (`bytes := yield(()); n_in = _append(&mut data, bytes);`) and a `&[u8]` resume type wait for a seed that carries the fixes (`plans/backlog/SEED_VERSION_AUTOMATION.md`, "the framer's refills").
- **One behaviour change, a fix**: `max_bytes` now bounds the message's own bytes, so the next message's bytes in the same read no longer make a fitting message `ResponseTooLarge` (`issues/fixed/2026-12-16-max-bytes-counts-the-next-messages-bytes-that-arrive-in-the-same-read.md`).

## 11. Rejected, and open

Ranked options (VERDICTS-98 §8; *Judgment*):

| | Option | Confidence it is right |
| --- | --- | --- |
| **(b)** | **G-1 builds the general body; the `coro` surface lands later behind §9's gates. Adopted 2026-11-29, with the surface** | **60%** |
| (c) | Keep GENERATORS.md §11's rejection | 22% |
| (a) | Ship `coro` with generators in G-1 | 13% |
| | Another surface | 5% |

Rejected surfaces:

| Alternative | Reason |
| --- | --- |
| `coroutine(...)` | The same design with a longer word; `gen` is already an abbreviation. The long word's prior is async |
| `gen` with a parameter | The block's kind, trait and completion behaviour would change with a parameter count |
| The parameter rebound at each resume (Rust RFC pull request 2781's "magic mutation") | A binding that changes without an assignment; it contradicts E0902 |
| No parameter, and a first resume that must send nothing (Python) | The priming rule, a known trap |
| Typestate: `resume(self : Self, arg : R)` returning the coroutine back | Exact, but the frame is copied in and out at every step and the value cannot sit in a field or be resumed in a loop without rebinding |
| A capability parameter, `(input : Resume(R)) =>` | GENERATORS.md §11's rejection of `Yield(T)` |
| A third state variant for "already done" | Every consumer would match an arm it must never reach |
| A fused coroutine | After completion no `T` is left to return |
| A blanket `Iterator` impl for `Coroutine(unit)` | §4 |
| A distinct word for the two-way `yield` | It would say two things differ that do not |
| Only `coro`, no `gen` | GENERATORS §11's row ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md)) |
| One word, with the protocol chosen by the slot's type | The same text would be an `Iterator` at one slot and a `Coroutine` at another, and a binding with no slot would have no reading |

Open questions:

| | Question | Position |
| --- | --- | --- |
| **Q1** | §9's thresholds | Answered 2026-11-29: rows 1 and 4 are pass-or-fail gates; rows 2 and 3 shape scope and carry no threshold |
| **Q2** | The spelling of a parameterised trait with bindings | Keep one: `Tr(args)(Assoc := T)`. E0603 on the one-application form gains a help line that names it |
| **Q3** | Naming an `Impl` result type, so that a struct field can hold a coroutine unboxed | One question with GENERATORS Q3 and ALLOCATION_FREE_ASYNC Q7. It weighs more here: a protocol object usually lives in a connection struct. Until then, the box, and for a borrowing coroutine `Box(Dyn(…, p))` after N2f (C11) |
| **Q4** | A `coro` whose `R` spells an origin, on the parameter or through the slot (the fixed-origin reading: the argument may be kept across resumes, and the consumer's lend lasts as long as the coroutine) | Reserved, E0932 in v1; the `coro` surface is per-resume only. Sound in principle and expressible by hand on a concrete receiver; against a bound that spells the origin it is E0602 until its rows are in the model (O7-b, audit #2215 ruling 1) |
| **Q5** | Lending yields: an item that borrows the frame or the resume argument, good until the next resume | Not in v1 (C2). The hand-written form already has the lending reading (§7). Needs a rule for an elided `&` in a `Yield :=` binding of an `Impl` result, and its own soundness pass |
| **Q6** | Delegation (`yield_from`) | Written out as a loop in v1. With a resume value the loop routes arguments as well as items, so sugar is worth more here than for `gen`; decided on eval evidence |
| **Q7** | `io.await` in a `coro` body | **Not planned** (VERDICTS-101). A sans-IO `coro` with an async driver, an async generator ([`ASYNC_GENERATORS`](../backlog/ASYNC_GENERATORS.md)) and a handler value in an `io.async` body cover the cases found. C13 stays; the spelling `coro({ … }(first : R, io : Io) => …)` is reserved. Reopened when, in std plus the example repositories, the census counts three coroutines whose `Yield` is an enum of requests each answered by one `io.await` and nothing else; or two `Impl(Stream)` results whose last item only carries a summary; or a filed program must step two awaiting sessions in turn |
| **Q8** | `Clone` | As GENERATORS Q2: not on day one |
| **Q9** | A `coro` expression at compile time | An error on day one, as GENERATORS Q7 |
| **Q10** | Histories and trace contracts | CV-2, on demand |
| **Q11** | C16's "drop is a use" for a type whose drop never reads through the origin (`ArrayList(&T)`) | Strict in v1: such a value is live until its drop. Relaxing it needs a per-type fact the checker does not have |
| **Q12** | The iterator adapter over `Coroutine(unit)(Yield := Y, Return := unit)` | Not in 0.3 ([VERDICTS-106](../verdicts/VERDICTS-106-gen-and-coro.md)): an iterator from a body is written `gen`. The eval's arm B carries an adapter in its head file. Written when a program needs to turn a coroutine it does not own into an iterator |
| **Q13** | Infinite coroutines (`Return := never`) | Not in 0.3 (audit #2215, ruling 10). Infinite coroutines use `Return := unit` and a `.Complete(_) => ()` arm in v1; loop divergence plus uninhabited-variant exhaustiveness is one additive post-0.3 change. Today `while(true, …)` with no `break` types `unit` (E0604 against `-> never`), and a `never` payload does not make a variant uninhabited (E0607: the arm is still required) |
| **Q14** | A name, in the body, for the argument of the resume in progress. Without one a clause that reads `a` proves only where no loop head lies between the argument's binding and the exit ([VERDICTS-118](../verdicts/VERDICTS-118-cv1-coroutine-contracts.md) `d3`–`d5`) | Closed by CV-1b without a name: the verifier proves `l == a` itself for a local `l` that only `l = yield(e)` writes in a loop, and pins the argument at the head of a `while(true, …)` that opens with a `yield` (§6, "CV-1b as built"). A ghost form waits for a fixture neither fact covers |
| **Q15** | A plain read of `a` at a `&mut` argument in `yields` and `completes`: the referent when the resume returns | Reserved, E0948 in CV-1a and still in CV-1b, which needed neither reading for §6's fixtures. Either run (the entry pointer kept for the resume) or a clause that must be proved (D14) |

## Audit #2215

[#2215](https://github.com/shd101wyy/Yo/issues/2215) audited this plan on 2026-12-01 against `0dcef6622`; the maintainer's coordinator accepted the advisor's eleven rulings the same day. One line per finding:

| # | Finding | Status | Where |
| --- | --- | --- | --- |
| 1 | `Coroutine(R)` conflates per-resume and fixed-origin impls; `Keep(p)` satisfies an elided bound (live S1) | Ruling 1: O7-b in REFERENCES_AND_ORIGINS, cited by C16; Q4 stays reserved; the surface is per-resume only in v1. The S1, filed against trait-bound matching, is fixed: `issues/fixed/2026-12-01-a-fixed-origin-impl-satisfies-a-bound-whose-reference-argument-is-elided.md`; a hard C-1 prerequisite | §2 C16, §3, §7, §10, Q4 |
| 2 | A by-value `Feed` bypasses E0923 and the write-back (live S1); §3's row 6 was false about today | Ruling 5: E0923 on an elided `Feed`. The S1 is fixed: `issues/fixed/2026-12-01-a-by-value-struct-parameter-stores-one-reference-field-through-another.md`; a hard C-1 prerequisite | §3 row 6, §7, §8 |
| 3 | Values evaluated before a `yield` and used after it were unchecked | Ruling 8: crossing values, no two-phase receiver (E0931 with a help). `tests/generators/model.yo` tracks them; four rows | §2 C6, §3, §5, §8 |
| 4 | `Item := &T`, `Yield := &T`, `Return := &T` failed `yo check` | Fixed in v0.2.83: [`issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md`](../../issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md) | §7, §10 |
| 5 | `Box(C) <: Coroutine(R)` cannot match | Filed S2: [`issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`](../../issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md); the matcher fix at v0.2.88, C-2 keeps the prelude impl | §7, §10 |
| 6 | §6's contracts | 6.1 decided (ruling 2). 6.2–6.4 decided by [VERDICTS-118](../verdicts/VERDICTS-118-cv1-coroutine-contracts.md): the example is rewritten with a bounded count and a script twin (6.2; the body-side name is Q14); `a` is read directly iff `R` is `Copy`, otherwise through `old(...)` taken where the resume enters (6.3); G15's parameter rule is inherited as built and §6's fixtures are in `tests/generators/spec/` (6.4). | §6 |
| 7 | Lowering and drop | Ruling 3 (G9/C9), ruling 4 (`x = yield(e)`, a discarded `yield(e);`); the `R = unit` ABI note and the mid-loop `return` requirement | §2 C9, §3, §5; GENERATORS §2 G9, §6 |
| 8 | Rule and model gaps | Ruling 5 (slot origin, E0932), ruling 6 (E0613), ruling 7 (`Sync`); the three C11 rows and `coro-zero-param-non-unit-slot`; the N2f note | §2 C2, C7, C11, C16, §8 |
| 9 | Eval, census and schedule | `guide-C.md` fixed; the census's blind spots noted; ruling 11 (gate 4 names E-b, row 3 a C-1 build, C-4 limited to C-1/C-3, the matcher at v0.2.88, the benchmarks at v0.2.89) | §8, §9, §10 |
| 10 | Suggestions | 10.1 is ruling 1; 10.2 is ruling 9 (`Option(C)`); 10.3 is ruling 10 (Q13). 10.4, the HTTP framer completing with `(message, consumed_bytes)`, is adopted by C-4 (`Framed.consumed`, §10); 10.5 is the list of findings 3, 8 and 9.1, all done here | §1, §11 |
