# VERDICTS-95 — real handlers (the Effekt audit), and "keep `ctl`/`unwind` and make it correct" (Fable 5.2, 2026-11-28)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `origin/develop` `c1f2221be`; VERDICTS-94 and VERDICTS-89 with their probes; 13 new probe files run with the installed v0.2.80 and its bundled std; one C model of three lowerings (`v95-probes/e/m1_gen.c`); public papers and docs (listed at the end). Nothing in the repo was edited or filed.

Two inputs arrived after VERDICTS-94 and change the weighing, not the facts:

- The maintainer (2026-11-28): "I personally tend to keep algebraic effect as that makes Yo different from Rust." Differentiation from Rust is treated here as a product goal beside verification, model authorship and explicitness.
- The decision rule: a "delete" verdict means `ctl`/`unwind` bugs are filed and not fixed; any other verdict means a concrete plan to get them right.

**Verdict: keep, and do not delete. Fix the core now, under an honest name. Make the handlers real after ALLOCATION_FREE_ASYNC, on the frame protocol async is already getting. Decide the error style of `std/` and `src/` separately, on VERDICTS-94's measured pilot.**

- Real handlers are feasible for Yo, and Yo is unusually well placed for them. Explicit capability parameters already mark every function a suspension can pass through, and AFA's "a started frame is a place that never moves" already makes a borrow across a suspension legal without `Pin` (§2.1, §2.3).
- The route is the existing state-machine lowering. Stack switching needs per-architecture assembly, separate stacks and a way to run drops on a discarded stack, and it has no portable wasm target today (§2.4).
- Today's surface is forward-compatible. `return(v)` (resume now) and `unwind(v)` (discard) are the two cheap cases of a real handler. What is missing is the third case: the handler keeps the continuation (§2.1, §2.2).
- Real handlers do not subsume `async` at the surface and should not try to. They share its lowering. They do replace the thread-local flag protocol, which is where the defects are (§2.5).
- Option (d) in full is 13 PRs and 7–9 lane-weeks. Its core, 8 PRs of size S or M, closes every soundness finding of VERDICTS-94 and of this verdict, and two of those PRs were already in VERDICTS-94's delete plan (§3).
- (d) alone adds little differentiation: its one capability beyond `Result` plus a closure has 5 users, all in tests. (e) adds a lot: Rust has no stable generators and no handlers. So (d) is worth doing as the first half of (e), and not as a destination (§4).
- Probing found two more defects, one of them type confusion in safe code, and one limitation that blocks an everyday shape (§7).

Confidence (*Judgment*): 85% that the state-machine route is the right one if handlers are built. 75% that generators and lexical one-shot handlers (H-1 to H-3) can be made sound on AFA frames; 50% that they land by v0.2.90. 60% that fixing the core is the right first move; it is the first move of ranks 1, 3 and 4 below. 40% that the whole recommended path is the best one, against 30% for VERDICTS-94's delete. Without the differentiation goal I would repeat VERDICTS-94.

## 1. The Effekt audit: what real handlers would add

"Real" means the handler of an operation receives the rest of the computation as a one-shot value and may run code after resuming it, resume it later, or drop it.

| Use | What Yo has today | Would real handlers add something Yo needs? |
| --- | --- | --- |
| Generators | Hand-written `next` state machines: 84 in `std/` (34 in the prelude), 0 `Iterator` impls in `src/` | **Yes, the clearest gain.** Straight-line code instead of a state struct. Rust's `gen` blocks are still unstable (unstable book, checked 2026-11-28) |
| Iterators | The `Iterator` trait and its adapters | Only through generators |
| Coroutines: an incremental parser, a protocol state machine, a game script | Nothing. Each is written as an explicit state enum | **Yes, the systems case.** A fixed-size frame, no allocation, no runtime |
| Code after the resume: a bracket, a scope that sees how the rest ended | Not expressible. `issues/retired/with-lock-and-with-permit-cannot-see-an-unwind.md` is this gap | Useful, not urgent |
| A stateful capability (count, log, inject) | A closure: `&mut Impl(FnMut(...))` (VERDICTS-94 p04) | No |
| Async as a library | Built in, fused with I/O at 1.00–1.01 of the raw operation; AFA in flight | No. Rebuilding it gains nothing a user sees |
| Schedulers, channels, mutexes | `Park` and `Waker` (`std/async/waker.yo`): a first-class one-shot continuation of a task. `Channel` and `Mutex` are library code on it; a simulated `Io` is an interface value | No. Yo has this already |
| Backtracking, nondeterminism | Nothing | No. It needs multi-shot, which ownership rules out: a frame holds move-only locals |

- *Judgment:* the table's third column.
- A generator written with today's async costs about 580 ns per item (a task and a capacity-1 channel, probe g01b) against 0.9 ns for the hand-written `Iterator` (g01a). Today's cells are not a substrate for this.
- *Judgment.* The tree shows no pressing need: the compiler has no `Iterator` impl at all. Real handlers are bought for differentiation and for a class of programs Yo does not have yet, not for a measured need. That is a reason to stage them behind a gate, not a reason against them.

## 2. The design

### 2.1 The observation that makes it cheap

Three facts already in the tree line up.

1. **The surface has two of the three cases.** In Koka's terms an operation's handler is `fun` (returns into the caller), `final ctl` (never resumes) or `ctl` (holds the continuation). Yo's `return(v)` and `unwind(v)` are the first two (VERDICTS-94 §1). The pack already teaches them in continuation vocabulary.
2. **Capability passing is the colouring.** A function can perform an operation only if it was handed the capability, so every function between a perform and its handler has the capability in its signature. A type-directed selective transform needs no inference: the parameter list says which functions are suspendable. This is Effekt's capability-passing compilation, with Yo's explicit parameters doing the work of Effekt's inferred ones.
3. **AFA builds the frame protocol.** `resume(frame, task)` returns pending, ready or aborted; a child frame is embedded in its parent; an abort walk drops live locals in place (ALLOCATION_FREE_ASYNC §3). A perform is a fourth status, "performed, for handler H", propagated the same way. A handler that drops the continuation is the abort walk.

### 2.2 The surface (a sketch; spellings are open)

```yo ignore
// 1. An interface is a record of operations, as today. The field type says what a handler may do.
Emit :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(emit : (ctl(v : T) -> unit))
);

// 2. A performer takes the capability. Passing `out` marks a call that may suspend.
evens :: (fn(n : i32, out : Emit(i32)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    out.emit(i);
    i = (i + i32(2));
  });
});

// 3. `handle` installs a handler for one expression. A clause may capture: it cannot leave the frame.
total :: (fn(n : i32) -> i32)({
  mut(sum) := i32(0);
  handle(
    Emit(i32)(emit : ({ &mut sum }(v) => { sum.* = (sum.* + v); return(()) })),   // resume now
    out => evens(n, out)
  );
  sum
});

// 4. Discard the continuation: `unwind` ends the `handle` expression, and the recovery sees locals.
first_over :: (fn(n : i32, limit : i32) -> Option(i32))(
  handle(
    Emit(i32)(emit : ({ limit }(v) => cond((v > limit) => unwind(.Some(v)), true => return(())))),
    out => { evens(n, out); .None }
  )
);

// 5. Keep the continuation: name it. Code after the resume runs when the rest has finished.
traced := handle(
  Scope(enter : ({ &mut depth }(name, k) => {
    depth.* = (depth.* + i32(1));
    r := k.resume(());
    depth.* = (depth.* - i32(1));
    r
  })),
  s => work(s)
);

// 6. A generator is a body whose handler is a `for` loop.
for(gen(out => evens(i32(10), out)), v => println(v));
```

### 2.3 Typing rules

- **T1, operation kinds.** A capability field is `fn(ps) -> R` (the handler is a function), `ctl(ps) -> never` (the handler never resumes) or `ctl(ps) -> R` (the handler holds the continuation). After VERDICTS-89 and K-5 below, `ctl(ps) -> R` with `R` other than `never` has no use in `std/` or `src/`, so it can take the general meaning with no new keyword.
- **T2, suspendable functions.** A function or closure is suspendable iff a parameter or capture type contains a `ctl(ps) -> R` operation. Its call is a suspension point of its caller. No extra rule is needed for the caller: it can only hold the capability as a parameter (so it is suspendable) or as the binder of a `handle` body (so it is the root frame).
- **T3, the delimiter.** `handle(h, cap => body) : A`. The body's value is the expression's value. `unwind(a)` in a clause ends the expression with `a : A`.
- **T4, clauses.** A clause for `ctl(ps) -> R` is `(ps) => ...` or `(ps, k) => ...` with `k : Resume(R, A)`.
  - `return(v)` resumes in tail position. It is a loop in the emitted C, with no stack growth.
  - `k.resume(v) : A` runs the rest of the body to its end and consumes `k`. A second use is E0901, the rule `io.await` already uses for a future (A1). A resume that is not in tail position nests one C frame per outstanding resume.
  - Dropping `k` drops the suspended frames' live locals, newest first. A continuation is affine: resumed at most once.
- **T5, scoping by origin.** `cap` and `k` carry the origin of the `handle` slot. They are not `Escapable` (O10): returning one, storing one in an `Rc`, a module-level binding or a `Dyn(Trait)`, and capturing one in a spawned body are E0909 or E0912 by the existing rules. A closure that does not escape may capture them once P4 (second-class closures) lands. This replaces the control-bound predicate, which enumerates positions and misses two (§7, F6).
- **T6, borrows across a perform.**
  - A borrow of a performer's own local, live across a perform: legal, by O5 as AFA restates it. The frame is a started place, in the `handle` slot of the installing frame, and it never moves. `handle` adds one kind of started place to AFA's four; the invariant is unchanged.
  - A reference parameter of an operation (`ctl(buf : &mut Buf) -> usize`): the clause may use it until `k` is resumed or dropped. Its origin is `k`'s place, so a use after `k.resume(...)` is E0911.
  - A reference result of an operation: its origin must be named by the capability's type (`Source(p)`, as `Cursor(T, p)` does).
  - A clause's captures are frozen for the extent of the `handle`. The body cannot name them (E0911); it reaches them only by performing.
- **T7, one-shot.** There is no multi-shot form and no `Clone` for a continuation.
- **T8, what cannot be suspended in place.** A recursive suspendable call needs a box (AFA's rule for an unboxed cycle, with the same `yo fix` repair). A `Dyn` method or function-pointer type cannot be suspendable (AFA §2, rejection 4). A generic higher-order function called with a suspendable closure is the hard case and is staged last (H-6).
- **T9, first-class continuations.** `k` is second-class by default, as Effekt's are. A scheduler that stores continuations needs the body in a box (a task-shaped block, as `BoxFuture`), and then `k` is `Escapable` when the body's captures are. Optional (H-5): `Park`/`Waker` already serve the scheduler case.

### 2.4 The compilation route

| Route | Used by | What it needs | For Yo |
| --- | --- | --- | --- |
| **Selective state machines on capability-typed functions** | C#/Rust/C++ coroutines; Effekt's and Koka's CPS variants are relatives | Yo's `src/codegen/async` lowering and AFA's embedding | **Chosen.** Plain C11 on every target, drops run by the abort walk, no runtime, no allocation at static sites |
| Evidence passing with yield bubbling | Koka's C backend | Each frame on the way out adds a heap closure to the continuation | Yo's flag protocol is this without the capture. It needs a counted closure per captured frame, so it fails `--allocator fixed` and "no allocation" |
| Stack switching in the runtime | OCaml 5 fibers; Lexa (C plus x86-64 assembly); libmprompt | Assembly per architecture; a stack per continuation and its sizing; unwinding a discarded stack to run drops, which C11 cannot do portably | Rejected. O(1) per perform at any depth, but no wasm32-wasi, no portable C, and a discarded continuation needs the flag protocol or unwind tables anyway |
| WasmFX (typed continuations) | wasm only | The stack-switching proposal: phase 3 by secondary sources; V8 behind a flag; Wasmtime x86_64 Linux only and off by default; no C compiler emits it | Not a target for a compiler that emits C, as far as I can tell |

*Judgment:* the table's last column. The first three columns are from the papers and docs listed under Sources.

The C model `m1_gen.c` (hand-written, no drops, a loaded box, best of five, so ratios only):

| Workload | Hand-written iterator | Embedded frames | Separate stack |
| --- | --- | --- | --- |
| a chain, 0 levels between perform and handler | 3.0 ns/item | 3.6 | 38.8 |
| 3 levels | 10.3 | 14.0 | 33.1 |
| 8 levels | 31.4 | 34.6 | 38.6 |
| a recursive tree walk, 4M nodes, depth 22 | 4.8 (explicit stack) | 166.4 (a boxed frame per call, each item passes 22 frames) | 39.9 |

- *Judgment.* Embedded frames cost about what the iterator adapters a user writes today cost (+10% to +40%), and both grow with the depth of the chain. Stack switching is flat and loses below about 8 levels.
- Recursion is the route's weak case: O(depth) per item and a box per call. C++23's `std::generator` shows the repair (the handler resumes the leaf frame directly). It is an optimisation for H-5, not a redesign.

| Cost | Assessment (*Judgment* unless a number is cited) |
| --- | --- |
| Code size | One struct and one resume function per suspendable function instance. A generic over a capability is instantiated per capability type, as any generic is |
| Compile time | The live-range walk (`compute_cross_boundary_variables`) per suspendable body, and switch-heavy C. Only capability-taking functions pay |
| Run time | The model above. A `return(v)` handler stays a direct call when the C compiler sees the clause |
| Readable C | State-machine C is the least readable C Yo emits. It stays confined to functions that take a `ctl` capability, with `#line` and named states. Under (c), errors are straight C; that is a point for (c) |
| `--allocator fixed`, no runtime | Zero allocation at static sites. A sync `handle` is its own driver loop on the C stack and needs no executor. A recursive call or a first-class continuation allocates one block, placed by an `alloc` argument |
| wasm32-wasi, emscripten | Plain C: no Asyncify, no JSPI, no stack switching |
| AFA's invariant | Unchanged. A cold body is its captures; the `handle` slot is a started place; `k` is a second-class view of it |

### 2.5 One mechanism instead of three?

- **`async`: shares the lowering, keeps its surface.** `Io`'s operations are compiler-known for fusion, the per-platform runtimes and the abort rules. Expressing `io.await` as a user `ctl` operation would re-derive 20,000 lines of runtime-facing codegen for no user-visible change, in the releases where AFA and the `Io` interface are moving the same files. Revisit only if the IO plan's §5 experiment ports a backend to Yo.
- **`ctl`/`unwind`: replaced underneath.** With T2, a function that takes a control capability returns a status. With no suspension point it is an ordinary C function with a status return, as a block with no `await` is a `sync_fut_t` today; with one it is a frame. An unwind is the "aborted, for handler H" status. The thread-local flag, the value buffer and the install-site guess go (most of the 1,600 back-half lines of VERDICTS-94's bucket X), and with them the defect classes of F1, F4 and F5.
- **Bundles (`Future(T, E)`, about 2,100 lines).** They exist because a frame-bound handler cannot be stored in a future. Once a handler carries an origin (T5), a cold future that captures one is an ordinary borrowing future (`Future(T, p)`, A2). VERDICTS-94's question E-6 is then answered "no row".
- *Judgment.* The honest count is two mechanisms in the compiler (plain functions; status-protocol functions) and three in the surface (`Result` data, capabilities with handlers, `async`).

### 2.6 Verification

| Construct | Treatment | Status |
| --- | --- | --- |
| A perform of an `fn` operation | A call to an uninterpreted function with the operation's declared contract (`issues/retired/2026-10-14-effect-operation-contracts.md`) | Needs operation contracts; no continuation involved |
| A perform of a `ctl(ps) -> never` operation | An exit path with no `ensures` obligation: lever L2 | Standard (Why3 `raises`, JML `signals`, SPARK `Exceptional_Cases`). Size L |
| A perform of a general `ctl(ps) -> R` operation, seen from the performer | The same call-with-contract, plus "may not return". A perform can change only what it was lent and marked globals: the handler's captures are disjoint from the performer's places by exclusivity | Sound for partial correctness. The frame rule comes from ownership, which is a gain over languages with ambient handlers |
| A `handle` expression, a clause with `k`, a generator consumed by `for` | Needs a protocol specification (Dafny's `iterator` with `yield ensures`; Hazel in Iris for handlers) | Outside the subset initially, as `io.async` bodies and closures are today |

- *Judgment.* DEFAULT_ON_VERIFICATION loses nothing it has: async bodies and effect parameters are outside the subset now.
- It gains nothing either until operation contracts land. `Result` remains the one failure form that proves today (VERDICTS-94 p09). That is the argument for moving `std/`'s and `src/`'s errors to `Result` whatever happens to handlers (§5).

### 2.7 LLM authorship

*Judgment throughout; I found no benchmark of models writing Koka or Effekt.*

- **What exists.** Studies of low-resource languages (MultiPL-E follow-ups: R and Racket drop most) and of no-resource ones (arXiv 2606.16827: under 20% pass@1) say a model's success tracks how much of the idiom it has seen. Yo is no-resource by construction and teaches everything through the pack, so the question per feature is which high-resource idiom it maps to.
- **What transfers.** `yield` generators (Python, JavaScript, C#), `try`/`catch`, `Result` and `?`, `async`/`await`. A generator body and a `for` over it are high-prior.
- **What does not.** A handler clause that names its continuation, and capability records. The tree's own evidence: 73 of 100 catch handlers in `src/` discard the error (VERDICTS-94 §2), and probe q10 shows the everyday shape, failing from inside a callback, is rejected today.
- **What the sketch changes.** `handle` sees locals and its clauses capture, so a catch reads like `try`/`catch`. `return(v)` and `unwind(v)` keep their meanings. `k` appears only in the rare clause that needs it.
- H-0 below makes this a gate: the same tasks written with generators and handlers and with iterators and closures, from a pack page, before any compiler work.

### 2.8 Size, staging and releases

S is up to two days, M up to a week, L one to two weeks, XL more. A lane-week is one agent lane for a week, gate time included.

| PR | Release | Seed | Content | Size | Gate |
| --- | --- | --- | --- | --- | --- |
| **H-0** | v0.2.85–86, no compiler code | no | `plans/HANDLERS_ON_FRAMES.md`. An executable model of T1–T9 with a negative corpus, as N0 did for origins. `m1_gen.c` extended with drops and the abort walk. Benchmarks: generator, tree walk, incremental parser. The model-authorship eval of §2.7 | M | **Go or no-go by the maintainer**, on the eval and the model's numbers |
| **H-1** | v0.2.87 | A | `handle(h, cap => body)` on today's lowering: the delimiter is an expression, and a clause may capture (needs K-7). `unwind` ends the `handle`. A handler literal outside a `handle` becomes an error with a `yo fix` repair | L | The catch sites of the tree rewritten by the repair; cli-diff |
| **H-2** | v0.2.88 | A | A `ctl(ps) -> R` operation performed in a `handle` body suspends it: the frame in the `handle` slot, `k`, `return` as a loop, drop as the abort walk. `gen` and `for`. Needs AFA-3 and AFA-7 | L | ASan suites; `m1`'s chain within 1.5× of the hand-written iterator; 0 allocations |
| **H-3** | v0.2.89–90 | A | Suspendable functions (T2): embedded children, boxed recursion, the status return for every capability-taking function. Deletes the flag protocol, the value buffer and the install-site code | L to XL | Fixpoint; emit-diff of `src/main.yo` explained; hello-world has 0 unwind tests |
| **H-4** | v0.2.90 | B | std: the generator bridge to `Iterator`, docs in both languages, the pack, `yo effects` reporting `suspends`. The docs page takes the name "effect handlers" | M | develop's battery; `markdown-yo` rebuilt |
| **H-5** | v0.2.91, on demand | A, B | Boxed first-class continuations (T9); a perform that crosses an `io.await`; the direct-leaf resume for boxed recursion | L | Decided by H-4's users |
| **H-6** | a question, filed with H-3 | — | Suspendable closures through generic higher-order functions. Rust's effect-generics work and Zig's removed colourless async both stalled here | XL | — |

- *Judgment.* H-0 to H-4 are about 10–12 lane-weeks. This is research-grade: 75% that H-1 to H-3 can be made sound, 50% that H-3 lands by v0.2.90, 35% that H-6 is ever worth building.
- Nothing here starts before AFA-3 except H-0, which is a document, a model and an eval.

## 3. Option (d): keep `ctl` and `unwind`, and make them correct

### 3.1 What "correct" requires

| # | Item | What it closes | Size | Release |
| --- | --- | --- | --- | --- |
| — | VERDICTS-89 PR A and PR B | The generic-resume S1; the fall-through abort | S, S–M | v0.2.81, v0.2.81–82 (unchanged) |
| **K-1** | A synchronous frame catches an unwind only when `__yo_unwind_target` is one of its own handlers; `_call_is_handler_installation` goes | F1 (S1), F4 (S2) | M | v0.2.82 |
| **K-2** | A frame saves the in-flight unwind's value and target before it runs its drops and restores them after. Today it re-arms only the flag | F5 (S1, §7); the docs' "do not unwind from a `Drop` impl" caveat | M | v0.2.82, after VBD row 14 |
| **K-3** | A `ctl` value is not an `fn`; a closure at a `ctl` slot is an error; a control-bound value cannot be written through a `&mut` (the stopgap for F6). A call through a plain function value then never unwinds, so the may-unwind decision is exact | F3, F2, F6; hello-world's 26 flag tests go to 0 | M | v0.2.82 |
| **K-4** | A `-> never` call compiles in statement position and coerces through a field or a parameter (VERDICTS-89 findings 2 and 3). Code after a `never` call is accepted today with no diagnostic (q11), so the flip has no unreachable-code fallout | The blockers of `-> never` | S + S | v0.2.82–83 |
| **K-5** | `Exception.throw : (ctl(error : AnyError) -> never)`. A `yo fix` repair; `generic` on a `ctl` is an error; `ResumableException` (0 users) and the generic-resume code (about 925 lines) are deleted | The encoding of "does not return" as a polymorphic result | M | compiler v0.2.83, std one seed later |
| **K-6** | Delete the dead effect code (about 1,200 lines) | — | S | v0.2.82–83 |
| **K-7** | A handler value carries the origin of its installer. The control-bound predicate and its 11 call sites are replaced by O3, O4 and O10. A non-escaping closure may capture a handler once P4 lands | The escape rules as one structural check (five fixed issues and F3, F6 were positions the enumeration missed); q10; it is also what lets bundles go (§2.5) | L | v0.2.83–84, lane A, after N2c–N2f |
| **K-8** | Unwind through embedded frames as AFA's `aborted` status with a target; the abort walk drops in place | `issues/retired/2026-11-26-an-effect-unwound-tasks-locals-are-dropped-when-its-last-handle-is-released.md` (S2) | M, inside AFA-3 | v0.2.83–84 |
| **K-9** | The other open issues, one PR each: the borrow-assert escape (S1), the Windows heap corruption on a throw inside `io.async` (S2), the unwinding closure's temp (S2), the conditional-unwind leak (S3), the shared-cell diagnostic (S3). The two bundle issues wait for K-7 and the row question of §2.5 | 5 of the 9 open issues; 2 more by K-7, 1 by PR A, 1 by K-8 | 5 × S–M | v0.2.83–85 |
| **K-10** | Docs and positioning (§3.3); the three false sentences of VERDICTS-94 §9 | The name | S | v0.2.82 |
| **K-11** | An unwinding call is elaborated as the early exit `try(expr)` produces. `try` exits in the middle of an expression with temporaries live, which is the unwind-path problem; build it once | The largest historical defect class (drops, temporaries and flags on unwind paths); deletes about 480 unwind-only lines | L | v0.2.84–85, after L-1 |
| **K-12** | Verifier lever L2: a throw is an exit path; a call to a throwing callee splits; an `Exception` parameter is an opaque token | 13.7% of `src/` signatures enter the subset | L | v0.2.85–86, lane E |

- *Judgment:* every size here is an estimate from reading the code, not from a spike.
- **Core (K-1 to K-6, K-8, K-10): 8 PRs, S or M, about 3–4 lane-weeks.** It closes F1–F6 and the generic-resume encoding. K-1 and K-3 are VERDICTS-94's E-0b; K-6 is its E-0c.
- **Full (all of it): 13 PRs, 7–9 lane-weeks, v0.2.82–86.** K-11 and K-12 are needed only if `std/` and `src/` keep throwing through `exn` (§5).
- The 6 open questions (`issues/questions/`) are answered by the plan: operation contracts by §2.6; the by-value row and the two bundle items by K-7; `with_lock` cannot see an unwind by H-2's code after the resume; a test whose unwind escaped fails.

### 3.2 What (d) keeps, and what it costs

| | Against (c) delete | Against (b2) exceptions only |
| --- | --- | --- |
| **Keeps** | No 154-file migration and no performance gate. The installer chooses the policy (recover, collect, panic at the throw site). Propagation without changing result types; several independent failure channels. The `ctl` front half that (e) generalises. It stays reversible: (c) can still be taken later | A handler that answers at a fixed type and may also unwind (5 handlers, all in tests). It is the kernel that (e) redefines |
| **Costs in lines** | About 5,000 effect-only lines stay (7,100 less the dead code and the generic resume, plus K-7 and K-2), and about 1,000 new verifier lines with K-12. (c) ends at about 2,100 and then 0 | About 300 more than (b2)'s 4,700 |
| **Costs in defects** | The mechanism keeps its history: about 60 fixed issues, 9 open, and ten findings in two days of probing (VERDICTS-89's four, VERDICTS-94's four, two here). The core closes the identity, value and escape classes by construction. The drop class stays open until K-11 | The same |
| **The seam** | Two failure mechanisms once L-1 lands, with D1's rule to choose between them, `try_*` twins, and an error value lost at every `spawn`. It disappears from `std/` only if `std/` picks one style | The same |
| **The verifier** | K-12 must be built, and handlers stay outside the subset | The same |

*Judgment.* (d) in full, with `exn` as std's error mechanism, buys a sound version of what Yo has. That is worth less than its price unless it is the base of (e).

### 3.3 The name

- Retire "algebraic effects" now, in every option. No equational theory is stated and no continuation is captured.
- **Until H-3: "capabilities and handlers".** Docs page `CAPABILITIES_AND_HANDLERS.md`. README line: "Explicit capabilities with lexically scoped handlers: I/O, allocation and failure are parameters; a handler answers an operation or ends the computation that raised it. No ambient authority."
- "Checked exceptions as capabilities" is accurate for half the feature and reads as Java. "Explicit capabilities with checked escape" is accurate and says nothing about resuming. Neither survives (e).
- **After H-3: "effect handlers"**, qualified as "one-shot, lexically scoped, allocation-free". That is the term Effekt and Koka use, and by then it is true.

## 4. Differentiation from Rust

| Differentiator | Standing today | Depends on this decision? |
| --- | --- | --- |
| Verification in the language: contracts, a built-in Z3 pipeline, default-on planned | The strongest. Rust needs an external tool | Only through the error style: `Result` contracts prove today |
| Comptime: types as values, no macros | Real and shipped | No |
| A toolchain written for models: coded diagnostics with repairs, `yo fix`, `yo explain`, the pack, no precedence, no overloading | Real and shipped | No |
| Readable C11 from one portable `yo.c`; `--allocator fixed`; wasm | Real and shipped | Slightly: frames are the least readable C |
| References with origins, no lifetime annotations in the common case, no `Pin`, a borrow across an `await` | Real; parity items in flight | No |
| Explicit capabilities: `io : Io`, allocators by argument, `yo effects` | Real. Rust has ambient I/O and a global allocator | No. It holds under every option |
| Handlers | (a), (d): a badge that is half true today and modest when honest. (e): generators, coroutines and scoped handlers with borrows across suspension, allocation-free, checked. Rust has none of it stable | **Yes** |

*Judgment, the four points below.*

- **(d) under an honest name: small.** What it does beyond `Result` plus a closure is let one handler choose at run time between answering and aborting. Five handlers in the tree do that.
- **(e): large, and specific to Yo.** Rust's generators have waited years on self-borrows and `Pin`. Yo's answer is already decided (O5, AFA §1) and its capability parameters already do the colouring.
- **Being like Rust in error handling costs nothing.** `Result` and `?` are a part of Rust that people do not want changed. Differentiate where Rust is weak.
- **(e) on (c) or on (d)?** (e) reuses none of the flag protocol, none of the generic resume and none of the bundles. It reuses the `ctl` type former and the handler-literal checks (about 1,000 front-half lines), and it needs K-7, `handle` and AFA-3 on either base. So deleting first makes the compiler work slightly easier (frames never have to interoperate with the flag) and the product worse: the surface is gone for four or more releases and is then rebuilt. Engineering is equal within about two lane-weeks. On the maintainer's goal, (d) is the better base, and the cheapest step that keeps (e) open is the core of §3.1, which is needed anyway while 1,866 throw sites run on the mechanism.

## 5. All options, ranked

| Rank | Path | Differentiation | Verifier | Effect-only lines at the end | Size | Confidence it is the right path (*Judgment*) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **(d) core now, (e) on frames after AFA; the error style of `std/` and `src/` decided by VERDICTS-94's pilot** | Large when H-3 lands; honest and modest before | `Result` where the pilot moves errors; handlers outside the subset, as async is | About 5,000 until H-3 replaces the flag protocol; bundles deletable after K-7 | Core 8 PRs, 3–4 lane-weeks; H-0 to H-4, 10–12 lane-weeks | 40% |
| 2 | (c) delete; generators later as a feature of their own, or never | None from this area | Best | 2,100, then 0 | 8 PRs, 5–6 lane-weeks | 30% |
| 3 | (d) in full, `exn` stays std's error mechanism, no (e) | Small | Needs K-12 | About 5,000, plus 1,000 in the verifier | 13 PRs, 7–9 lane-weeks | 12% |
| 4 | (b2) exceptions only | Small | Needs K-12 | About 4,700 | 5 PRs plus the core | 8% |
| 5 | (e) now, replacing `ctl`/`unwind` and `async` with one mechanism | Large, late | Worst: async is rewritten | — | XL several times, in the files AFA and the `Io` plan are changing | 5% |
| 6 | (a) keep as is | A claim that is false | — | 7,100 | 0 | 3% |

- The first move of ranks 1, 3 and 4 is the same core, which puts 60% behind it.
- **The error style is a separate decision from the mechanism.** VERDICTS-94 bundled them. Its E-1 (`try`, v0.2.83) and E-2 (the pilot and the evals, with the ±3% gate) proceed unchanged and decide whether `std/` and `src/` move to `Result`. My position is unchanged: they should, at 65%, because the verifier proves `Result` today and models write it. If they move, K-11 and K-12 are not built, `Exception` leaves `std/error`, and the mechanism carries only what it is uniquely for. If they stay, K-11 and K-12 are scheduled.
- **VERDICTS-94's E-5 (delete `ctl` and `unwind`) is withdrawn.** H-3 replaces their lowering instead.
- **If H-0's gate says no**, the fallback is rank 2: with errors already on `Result`, the deletion is small and VERDICTS-94's E-5 is taken as written.

## 6. The recommendation as a schedule

Under the maintainer's rule this is "not delete": the bugs are fixed.

| Release | Mechanism (K) | Error style (VERDICTS-94's E) | Handlers (H) |
| --- | --- | --- | --- |
| v0.2.81 | Untouched. VERDICTS-89 PR A. F5–F7 filed with F1–F4 (docs only) | — | — |
| v0.2.82 | K-1, K-2, K-3, K-10; PR B; K-4, K-6 as lanes allow. Before AFA-2 starts on the same files | — | — |
| v0.2.83 | K-5 (compiler); K-7 starts; K-9's S1 | E-1 `try`; E-2 pilot and evals: **decision 2** | — |
| v0.2.84 | K-5 (std, on the new seed); K-7; K-8 inside AFA-3; K-9 | E-3 if decision 2 says `Result` | — |
| v0.2.85–86 | K-9's rest; K-11 and K-12 only if errors stay on `exn` | E-4a–d | H-0: **decision 3** |
| v0.2.87–88 | — | — | H-1, H-2 |
| v0.2.89–90 | — | — | H-3, H-4; the name changes |

- Fixed now: F1–F6, VERDICTS-89's four findings, the 2026-10-24 S1, the 2026-11-26 S2, the Windows S2, the closure-temp S2 and the two S3s. Filed and left until K-7: the two bundle issues.
- Capacity: the core is one lane for two releases (v0.2.82–83). K-7 belongs to lane A, K-8 to the AFA lane, K-12 to lane E. Nothing here displaces VBD, AFA or the `Io` plan.

## 7. Findings to file (seen in passing; I filed nothing)

5. **F5 (S1): a `Drop` impl that handles its own failure replaces the value of the unwind in flight.** `mid` holds a `Guard` and calls an outer handler that unwinds `i32(100)`. `Guard.drop` calls `quiet()`, which installs its own handler, catches its own unwind of `-1` and returns normally. `outer()` then returns `-1` (q01). With an outer result of `Option(Box(i32))` and an inner value of `String`, the installer reads a freed string as its result: ASan heap-use-after-free (q01b). The drop never unwinds out, so the docs' caveat ("do not unwind from a `Drop` impl") does not cover it. Root: one thread-local value buffer and target for all unwinds; a frame re-arms only the flag after its drops (`__yo_effect_escaped = 1` after the drop sequence in the emitted C).
6. **F6 (S2; S1 with F1): a handler leaves its install frame through a `&mut` parameter.** `stash(slot : &mut Option(Raise))` writes its local handler into the caller's slot (q04), and `stash(slot : &mut Slot)` into a struct field (q05). Both pass `yo check`; calling the handler later aborts with "unhandled effect unwind escaped to top level". Called from a frame that installs a handler of another result type, the program prints nothing and exits 0 (q04b). The escape rules enumerate result types, pointers, module bindings, counted cells and closure captures (q02, q06, q08, q09, q07 are rejected correctly) and miss a store through a reference.
7. **F7 (S3, expressiveness): a callback cannot fail through a capability.** A closure passed to a higher-order function may not capture a handler even when it cannot escape (q10), so `each(xs, x => raise(...))` is unwritable. Rule 4 of the docs states it; K-7 lifts it.

## 8. Maintainer summary

Real effect handlers are feasible for Yo, and better suited to it than to most languages: explicit capability parameters already mark every function a suspension passes through, origins already allow a borrow across a suspension without `Pin`, and ALLOCATION_FREE_ASYNC is building the frame protocol they need, so a handler that keeps its continuation is one more resume status and not a new runtime. Today's `return` and `unwind` are the two cheap cases of that design. I therefore recommend keeping `ctl` and `unwind` and not deleting them. First, make the core sound in v0.2.82–84 with eight small or medium PRs (catch by identity, the unwind value saved across drops, `ctl` is not `fn`, `-> never`, the dead code, a new name: "capabilities and handlers"); this closes the six soundness findings, two of them new today. Second, decide the error style of `std/` and the compiler separately, on the v0.2.83 pilot VERDICTS-94 already planned: I still expect `Result` and `try` to win there, because the verifier proves `Result` today and models write it, and that takes the load off the mechanism without removing it. Third, after AFA lands, build the real thing on frames in v0.2.87–90 behind a go/no-go gate: a `handle` expression whose clauses can capture, generators, suspendable functions, and the deletion of the thread-local flag protocol where the defects live. That is the differentiator Rust cannot match; keeping today's mechanism under a better name is not. Keeping everything and fixing all of it, with `exn` as std's error mechanism, costs 13 PRs and 7–9 lane-weeks plus the verifier's exception lever, and I rank it below both this path and plain deletion. It is a close call: 40% for this path against 30% for deletion, and without the differentiation goal I would still say delete.

## Probes

`~/Workspace/Yo-wt/v0273/fable/v95-probes/`, v0.2.80 and its bundled std; binaries and emitted C deleted after the runs. `d/run1.log`–`run3.log` and `e/g01.log`, `e/m1_gen.out` hold the output.

| Probe | Shape | Result |
| --- | --- | --- |
| d/q01 | a `Drop` impl that catches its own unwind while an outer unwind is in flight | `outer() = -1`, expected 100 (F5) |
| d/q01b | the same with a `String` inner value and an `Option(Box(i32))` outer result | check OK; ASan heap-use-after-free (F5) |
| d/q02, q06, q08 | a handler in a `Box` result, behind `&mut ArrayList(Raise)`, in an `Option` result | rejected (control-bound) |
| d/q03 | a handler through a generic identity, used in its own frame | accepted, correctly |
| d/q04, q05 | a handler written through `&mut Option(Raise)`, through `&mut Slot` | check OK; "unhandled effect unwind escaped to top level" (F6) |
| d/q04b | q04, then called from a frame with its own handler of another type | check OK; no output, rc 0 (F6 with F1) |
| d/q07, q09 | a handler captured by a spawned `io.async` body, by a closure that stores it | rejected |
| d/q10 | a non-escaping callback that fails through a captured handler | rejected (F7) |
| d/q11 | statements after a call to a `-> never` function | accepted, no diagnostic |
| e/g01a, g01b | 100M items through a hand-written `Iterator`; 1M through a task and a capacity-1 channel | 0.09 s (0.9 ns/item); 0.58 s (580 ns/item) |
| e/m1_gen.c | a C model: iterator, embedded frames, separate stack; chains of depth 0, 3, 8 and a tree walk | the table in §2.4 |

## Sources

- Effekt: Brachthäuser, Schuster, Ostermann, "Effects as Capabilities" (OOPSLA 2020), https://se.cs.uni-tuebingen.de/publications/brachthaeuser20effekt.pdf; Schuster et al., "Compiling Effect Handlers in Capability-Passing Style" (ICFP 2020), https://ps.informatik.uni-tuebingen.de/publications/schuster20capability.pdf; Müller et al., "From Capabilities to Regions" (OOPSLA 2023), https://pl.cs.uni-tuebingen.de/publications/mueller23capabilities-preprint.pdf; https://effekt-lang.org/publications
- Koka: Xie and Leijen, "Generalized Evidence Passing for Effect Handlers" (ICFP 2021); Leijen, "Type Directed Compilation of Row-Typed Algebraic Effects" (POPL 2017). Cited from memory; not re-fetched.
- OCaml 5: Sivaramakrishnan et al., "Retrofitting Effect Handlers onto OCaml" (PLDI 2021). Cited from memory; not re-fetched.
- Lexa: Ma, Ge, Lee, Zhang, "Lexical Effect Handlers, Directly" (OOPSLA 2024), https://dl.acm.org/doi/10.1145/3689770; Ma, Ge, Jung, Zhang, "Zero-Overhead Lexical Effect Handlers" (OOPSLA 2025), https://dl.acm.org/doi/10.1145/3763177
- Wasm stack switching: https://effect-handlers.org/talks/stack-switching-wasmcg-feb2025.pdf; https://docs.wasmtime.dev/stability-wasm-proposals.html; https://github.com/bytecodealliance/wasmtime/issues/10248. The phase-3 status comes from secondary sources only.
- Rust `gen` blocks: https://doc.rust-lang.org/stable/unstable-book/language-features/gen-blocks.html
- Zig: https://news.ycombinator.com/item?id=45746020 and https://news.ycombinator.com/item?id=44545949 (secondary; 0.16 ships `std.Io`, with no stackless coroutines)
- Models and low-resource languages: https://arxiv.org/abs/2606.16827; https://arxiv.org/abs/2501.19085; https://arxiv.org/abs/2410.03981
