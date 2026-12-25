# What to take from Hylo: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** H3 landed: `sink(x) : T` is deleted (#2531, E0009), so the rows and §6/§7 that present the deletion as open are done. Not built: H1 (a guard value for the async `Mutex`), H5 (its question was never filed; VERDICTS-121 answered the panic clause), H7, H9 (a rider on N3) and H12.

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. A change that had to land "before the freeze or in 0.4" may land in 0.3.x under the roadmap's rule for a breaking change.

**Status:** BACKLOG research (Fable, 2026-12-16), written at the maintainer's request as a language-lessons study of Hylo (formerly Val). Nothing here is adopted; each candidate ends with a recommendation, a slot and what would decide it. The Hylo member of the candidate catalogues ([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md), [`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md), [`GOOSE_ADOPTION_CANDIDATES.md`](../archive/GOOSE_ADOPTION_CANDIDATES.md)), with one extra rule: **Yo already adopted Hylo's model once and left it** (§0), so this document does not propose mutable value semantics or second-class references again. Its question is narrower: given first-class references with origins (decisions 42 and 43), which Hylo ideas still pay?

**Fact base.** `~/Workspace/Yo-wt/integ-v0290-final` at `92858b5c8` (the v0.2.90 release candidate), read only. Probes ran `yo check` with the binary of `~/Workspace/Yo-wt/integ-v0290-g1` and that tree's `std`; nothing was compiled or run. Probe sources are in `/tmp/fable-hylo/probes/` and in no repository; the ones a claim rests on are inlined. Labels: **measured** (a probe or a count run today), **read** (a tree path or a Hylo source), *Judgment* (an assessment), *(verify)* (not run to ground; the adopting PR must).

**Hylo sources and their limits.** Read 2026-12-16; the list is in §9. Three limits. The language tour, the specification and the forum threads were read through a fetch tool that summarizes a page: a quotation below is the text that tool returned in quotation marks, and only the six from `functions-and-methods` were asked for verbatim. The `.hylo` and `.swift` files were read as files. The specification was read to character 100,000 of 106,028. The JOT paper's PDF could not be read on this box; its arXiv preprint was read instead. Hylo is unreleased: its tour says the concurrency design is "still under design", and its maintainers have not surfaced remote parts (§3, H6).

**Rulings respected.** Decisions 42 and 43 are not reopened. The 0.3 surface freezes at v0.2.94, so a slot is 0.3.x, 0.4 or later unless the item adds no surface or removes some before the freeze. Today's audit ([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8) owns N3 (must-consume types) and N13 (scoped projections); this document refines both and repeats neither.

## 0. The history: Yo adopted Hylo's model, then left it

### 0.1 What was adopted, and when

| Date | What | Record |
| --- | --- | --- |
| 2026-06-12 | The strictest second-class design Yo ever had: "`ref` exists only in parameter position, and a ref argument is a simple lvalue place". No reference return, no projection, no local reference binding | `plans/archive/BORROW_EXCLUSIVITY.md` (v4.1) |
| 2026-09-07 | `inout(name) := place` local bindings and the borrowed `for` return, named as "Hylo's `inout` bindings". The maintainer: "I don't want a borrow checker." Collections were still shared handles, so a run-time flag covered what the static rule could not see | `plans/archive/INOUT_LOCAL_BINDINGS_AUDIT.md` §6, §7 |
| 2026-10-03 | VALUES_BY_DEFAULT approved; first draft is value semantics by copy-on-write | `plans/archive/VALUES_BY_DEFAULT.md` (header), `plans/archive/STRING_VALUE_SEMANTICS.md` |
| 2026-10-05 | The pivot: "unique ownership (Hylo's model, Mojo's spelling) replaced the first draft's copy-on-write design". Decision 18 (local borrows: "This is Hylo's model", second-class, "Live ranges end at the last use, not the scope end (Hylo's rule)"), decision 24 ("Projections (Hylo's subscripts), first cut"), the mode words `imm(x) : T`, `mut(x) : T`, `inout(x)`, `sink(x)` | `plans/archive/VALUES_BY_DEFAULT.md:7`, `:1980`, `:2021`, `:2163` |
| 2026-10-10 | Decision 42: `&T`/`&mut T` is the one spelling; the mode words become E0009 (Generation B, #1310). Decision 43, first form: references are types, still second-class with lifetimes elided. The maintainer: "I want to make `&T` a real type because I also want to support `impl(&T, …)`" | `plans/archive/VALUES_BY_DEFAULT.md:3978`, `:4172` |
| 2026-10-13 | The second-class design grows a `depends` clause and a per-value root-joining tracker | `plans/backlog/REFERENCES_AND_ORIGINS.md` §6 (the superseded row) |
| 2026-10-19 | Decision 43 amended before implementation: references are **first-class**, parameterized by an origin (`&(T, p)`), following Ante's place-based checker. "the second-class caste becomes the structural predicate 'this position accepts no origin parameters'" | `plans/archive/VALUES_BY_DEFAULT.md:4172`–`4190`; `REFERENCES_AND_ORIGINS.md` header |
| 2026-10-20 | The maintainer asks whether this is still mutable value semantics. The answer on record: "**Yo is no longer MVS in Hylo's sense.** It is unique ownership with first-class, exclusivity-checked borrows" | `REFERENCES_AND_ORIGINS.md:1096`–`1118`; `plans/archive/VBD_HANDOVER_2026-10-19.md:280` |
| 2026-11-07 | VERDICTS-31: the caste is deleted from the design (`return_check` plus `Escapable`); first-class closures are P4 | `plans/verdicts/VERDICTS-31.md:64`, `:123`, `:307`–`:310` |
| 2026-12-01 | v0.2.82 makes claim (L): "no mode words" among the legacy spellings gone | `plans/reference/VALUES_AND_OWNERSHIP.md` §10 |

### 0.2 Why Yo reversed

1. **What second-class references could not express.** Before decision 43 "only two kinds of value could hold a borrow: a closure's capture record and a future's capture slots". The recorded consequences: "no stored or returned borrowing iterator and no adapter chain over a borrowed container, no entry API, no guard values, no zero-copy view so every sub-range is a copy, no `Cow`, no sink held in a struct, parsers returning offsets rather than remainders" (`REFERENCES_AND_ORIGINS.md` §0, quoted without its section references; the catalogue is `RUST_REFERENCE_PATTERNS.md`).
2. **`impl(&T, …)`.** The maintainer's stated reason for making `&T` a type (0.1, 2026-10-10). A binding modifier cannot be the subject of an impl or a generic argument.
3. **The second-class design did not stay small.** Each thing that had to hold a borrow got its own rule: decision 38 A's caste for closures, A2's return exception for futures, the `HashMapEntry` question's option 3 (a "second-class record"), then the `depends` grammar and the root-joining tracker, "the one genuinely new analysis that design needed". Origins replaced all of them by parametricity: "the mapping table shows nothing lost" (`REFERENCES_AND_ORIGINS.md` §4, §6, O7).
4. **The compiler's own trees.** The three big trees have holders of unbounded lifetime; a parameter-only reference cannot be their storage (`plans/verdicts/VERDICTS-39.md:14`, `:88`).
5. **Readable C and readable calls.** "A parameter's C representation must be readable from its Yo signature" (decision 30), so Hylo's borrow-by-default convention was "rejected for its hidden lowering" (`plans/archive/VALUES_BY_DEFAULT.md:2429`). Hylo marks only a mutable argument at the call; decision 33 marks both, because `show(s)` and `take(s)` otherwise look the same.
6. **LLM authorship.** `&T` "is the spelling every reader and every model knows" (decision 42), and contracts are explicit (`REFERENCES_AND_ORIGINS.md` header).

### 0.3 What the reversal cost, on the record

- The per-body analysis is as hard as Rust's NLL: "the design's checker is about as hard as NLL; the built checker is harder than it needs to be (per-lowering application, side tables) and is where the unsoundness is" (`plans/verdicts/VERDICTS-30.md` §3.2).
- **Measured today:** 116 open issue docs match `origin|borrow|reference|holder|projection|loan|lend|freeze` (2 S1, 59 S2, 55 S3), and 386 fixed ones do (153 S1, 163 S2, 46 S3; 47 of them filed this month). The word `origin` is on 2,583 lines in 96 files under `src/`.
- The caste is deleted from the design and not yet from the compiler: `second-class` or `second_class` is on 146 lines in 22 files under `src/` (**measured**), P4 is post-VBD, and three open docs are that residue (`issues/2026-11-16-a-sink-closure-with-only-reference-captures-…`, `issues/2026-11-11-a-borrowing-future-bound-with-a-spelled-type-is-rejected-as-second-class.md`, `issues/2026-11-30-a-lend-through-a-static-reference-is-second-class.md`).

### 0.4 What survived from Hylo

Owned values are independent (decision 19), a copy of an owning value is spelled (decisions 16, 17), mutation is in place through an exclusive borrow, the law of exclusivity holds at a call (decision 28), a borrow's live range ends at its last use (decision 18), a value's last use moves it, and moving never invalidates anything, so there is no `Pin` (decision 40, "the same position Hylo takes", `plans/archive/VALUES_BY_DEFAULT.md:3923`). §2 lists them so nobody proposes them again.

## 1. The verdict in brief

- **Hylo has little left to give, and most of it is small.** Fourteen ideas were checked. Five are candidates, four are rejections to keep, four are already Yo's or leave nothing to adopt, and one is a rider on N3. None needs decision 42 or 43 touched.
- **One Hylo word is still in the tree with nothing left to do.** `sink(x) : T` is "one mode to the callee" with `x : T` (`tests/parameter-modes.test.yo:405`). VERDICTS-1 scheduled its deletion for after V5 Generation B; that never ran, and no plan tracks it. 434 parameter sites remain. The freeze makes this now or 0.4 (H3).
- **One Hylo permission is sound in Yo and not in Rust.** Hylo's `inout` may be emptied and refilled before the function returns. Rust cannot allow it because of unwinding. Yo has no unwinding since E-5, and today accepts `s = grow(s)` for a local while refusing the same statement for a field or a `&mut` referent (H5, **measured**).
- **Subscripts are four-fifths covered.** Yo has four ways to write Hylo's accessor (a projection, a closure door, a guard value, a lending `gen`), and the audit's N13 trigger has resolved itself: `HashMap.entry` is a door. What no form covers is a section whose body must suspend and whose release is structural; the one place std needs it is the async `Mutex`, and a guard value answers it without new syntax (H1).
- **No Hylo idea simplifies the origin calculus.** The bug shapes of this cycle come from references being values (a binder solved to `&U`, `&&T`, fat references, a reference in an arm tail). Hylo avoids them by not having reference values, which is the thing Yo decided against. What Hylo can lend is where the check runs: its three ownership passes are 1,802 lines over one IR with explicit `access` instructions (H12).

## 2. Where Yo and Hylo already agree (do not re-propose)

| Hylo | Yo today | Where |
| --- | --- | --- |
| `let` parameter: an immutable borrow for the whole call | `x : &T`, lent with `f(&x)` | decisions 30, 33 |
| `inout` parameter, `&x` at the call, "can only be passed to the function in one parameter position" | `x : &mut T`, `f(&mut x)`, argument overlap is E0910 | decisions 28, 33 |
| `inout x = &point.x`: a local projection, exclusive while live | `y := &mut place`, siblings stay free | decision 18 |
| "The lifetime always ends after the last expression in which the binding occurs" | a borrow's live range ends at its last use | decision 18 |
| a consuming use "must be the last use of the consumed binding" | a non-`Copy` value moves at a move point; a later use is E0901 | `VALUES_AND_OWNERSHIP.md` §2 |
| `subscript` with a `let` and an `inout` variant, chosen by how the result is used | `xs(i)` reads through `Index` and is a place through `IndexMut`; `x.*` through `Deref` and `DerefMut` | decisions 20, 24; VERDICTS-63 |
| `for inout x in &a` | `for(&mut xs, x => …)` | decision 39 |
| capture lists `[let x]`, `[var i = 0]`; a lambda's type carries its environment | `{ y : &y, z : &mut z, n : 0 }`; a closure's type carries its captures' origins | decisions 35, 38 A, O7 |
| `Copyable.copy()` is explicit; `Array.copy()` copies eagerly | `Clone`, `x.clone()`; no copy-on-write | decisions 3, 16, 17 |
| `exchange(with:)` | `swap`, `replace`, `take` in `std/mem.yo` | decision 19 |
| positions instead of borrowing iterators (`Collection.position(after:)`) | `xs.indices()`, beside the borrowing iterators origins unlocked | decision 39 |
| remote parts: a part that projects storage outside the value | a `&` field; elided, it binds one anonymous origin parameter per field | O2, O4 (H6) |
| no pinning | no `Pin` | decision 40 |

Where Yo deliberately differs from Hylo on the same ground: an integer copies implicitly (decision 16; Hylo needs `@implicitcopy`), by value is the default parameter mode (decision 30; Hylo's is `let`), and a shared lend is marked at the call (decision 33).

## 3. The candidates

| Id | Hylo idea | Yo today (checked) | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| H1 | **Subscripts**: a yield-once accessor whose epilogue runs after the caller's last use | Four encodings (§3.1). `HashMap.entry` is a door (`std/collections/hash-map.yo:998`). The async `Mutex`'s await-spanning section is a bare `lock`/`unlock` pair (`std/async/mutex.yo:39`–`45`, `:312`) | Medium, in one place | Step 1 is std only. A new block form is a third head beside `gen` and `coro`, with `Drop`'s limits on the epilogue | **Adopt step 1** (a guard value for the async `Mutex`). **Investigate** the block form only on evidence | step 1: 0.3.x; block: 0.4 or later |
| H2 | `let` and `inout` as parameter conventions | `&T`, `&mut T`, spelled in the type and at the call | — | — | **Nothing to adopt.** As defaults or as binding modifiers: rejected, §8 | — |
| H3 | `sink` as a parameter convention | `sink(x) : T` beside the by-value default. Same function type, same callee (`tests/parameter-modes.test.yo:405`). 434 sites (113 `std`, 153 `src`, 168 `tests`); 0 in `pack/context.md` | High: one mode, one spelling | S to M: a `yo fix` sweep and E0009; one open S2 names the word | **Adopt the deletion** VERDICTS-1 scheduled | v0.2.92 to v0.2.93, else 0.4 |
| H4 | `set`: the callee initializes the caller's uninitialized storage | None. A `&mut` lend of a declared, unassigned local is E0404 (**measured**, `u1`) | Low | A third reference mode in every origin entry, a new verifier state, a new C contract | **Reject** for 0.3 and 0.4 | reopen with goose G1 |
| H5 | An `inout` place may be emptied and refilled: "a callee is entitled to do anything with the value of such parameters, including destroying them" | `s = grow(s)` is accepted for a local; `h.name = grow(h.name)` and `x.* = grow(x.*)` are E0901 (**measured**, `p1`, `p2`, `m2`). The repair is `replace(&mut place, dummy)`: 170 `replace(&mut …)` sites in `std` and `src` | High | M in the move checker; amends decision 19; no surface. Sound only while a panic ends the process (decided 2026-12-17, VERDICTS-121; the rider: H5 must require the emptied place to be full again at every `io.await` and `yield`, since an aborted task's frame is dropped at its suspension point) | **Investigate**: file the question, census, ten probes | 0.3.x (accepts more, adds no spelling) or 0.4 |
| H6 | Remote parts (`remote let T`, `remote inout T`) | `struct(xs : &ArrayList(T), lo : usize)` binds an anonymous origin per `&` field (O2); `View(xs)(…)` fills a declared one | — | — | **Nothing to adopt**: Yo has the superset. The restricted form is in §8 | — |
| H7 | A lifetime ends at the last use | Taken for loans (decision 18). Drops stay at scope end. Decision 27's lint half is void | Medium: `.clone()` written to quiet E0901 | S to M, toolchain; a warning with a `yo fix`, never an elision | **Investigate** the redundant-clone lint; **reject** eager drop (§8) | 0.3.x |
| H8 | Copy-on-write for value types | Rejected 2026-10-05. The explicit door exists: `Rc.make_mut` (decision 46) | — | — | **Reject**, §8 | — |
| H9 | `Deinitializable` as a conformance: a type without it cannot be dropped implicitly | `Drop` is opt-in cleanup; every value may be dropped. N3 proposes the opt-out | — | — | **Rider on N3**: Hylo's experience supports N3's polarity (§3.5) | with N3, 0.4 |
| H10 | `Movable` as a conformance (`take_value(from:)`), so a move can run code or be absent | A move is a `memcpy` the program cannot observe | — | — | **Reject**, §8. `Copyable` is `Clone` | — |
| H11 | Projections across suspension points | `io.async` frames never relocate, so a body-local borrow crosses an `await`; a `gen` or `coro` value moves, so it does not cross a `yield` (E0942) | — | Hylo's answer is a stack per task, which Yo refused | **Nothing to adopt**; the place form stays parked (GENERATORS Q6) | — |
| H12 | The ownership checks run over one IR with explicit `access` … `end_access` instructions | Five functions on the evaluated AST, per lowering, with a totality audit (decision 50) | High if it works | L; a second checker during migration; diagnostics must map back | **Investigate** when a lowered IR exists for another reason | later (with DIRECT_WASM_BACKEND W2) |
| H13 | Method and subscript bundles: one name, the variant picked by use | Twin names (`get`/`get_mut`, `iter`/`iter_mut`/`into_iter`); the two place operators already pick | — | — | **Reject**, §8 | — |
| H14 | A lending loop: `for inout` over an accessor | A `gen` whose item is `&mut T`, walked by `for`; holding an item across the next `next()` is E0911 (**measured**, `y2`, `y3`; `tests/generators/corpus/gen-yielded-mut-*.yo`) | — | — | **Already have** | — |

### 3.1 H1. Subscripts and `yield`-based accessors

**Hylo.** A subscript "temporarily yields control" instead of returning. It "must have exactly one `yield` statement on every possible execution path", and "Control comes back to the subscript once after the last use of the yielded projection at the call site". The caller's code between the yield and that point is ordinary code of the caller.

Condensed from `Array.hylo`:

```text
public subscript(_ position: Int): Element {
  let   { precondition(...); yield pointer_to_element(at: position).unsafe[] }
  inout { precondition(...); yield &(pointer_to_element(at: position).unsafe[]) }
}
```

**Yo has four encodings.**

| Form | The epilogue | The body is the caller's own code (`return`, `try`, `break`, a suspending `io.await`) | May lend its own temporary | Needs a named type with an origin |
| --- | --- | --- | --- | --- |
| a projection, `-> &mut T` (decision 24) | none | yes | no | no |
| a closure door (`RefCell.with_mut`, `Mutex.with_lock`, `HashMap.entry`) | the code after `body(…)` | **no**: `return` leaves the closure, and `io.await` "suspends only when written in the `io.async` body itself; in a function the task calls, it blocks" (`pack/context.md:460`) | yes | no |
| a guard value with `Drop` | `Drop.drop`: no `await`, no failure, no argument; runs at scope end or at `drop(g)` | yes | yes, as a field lent per access | yes |
| a lending `gen` walked by `for` | the code after `yield`; **skipped** when the loop is left early (G9 drops the frame) | yes | no (E0923) | no |
| Hylo's subscript | the code after `yield`, always | yes | yes | no |

**Measured.** The door and the projection are in std. The other two were probed:

```yo
{ ArrayList } :: import("std/collections/array-list");
slot :: (fn(xs : &mut ArrayList(i32), i : usize) -> Impl(Iterator(Item := &mut i32)))(
  gen({ xs, i }() => {
    yield(&mut xs(i));
    xs.push(i32(0));
  })
);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  for(slot(&mut xs, usize(0)), p => {
    p.* = i32(5);
  });
});
export(main);
```

That checks (`y1`). Hylo's computed property, which yields a temporary and writes it back, does not fit a `gen`: `mut(d) := …; yield(&mut d); a.radians = …` is E0923, "the body's places move with the generator" (`g2`). It fits a guard:

```yo
{ assert } :: import("std/assert");
Angle :: struct(radians : f64);
DegreesMut :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(base : &mut(Angle, p), d : f64));
impl(
  generic(p : Origin),
  DegreesMut(p),
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.base.radians = ((self.d * f64(3.141592653589793)) / f64(180.0));
    })
  )
);
impl(
  Angle,
  degrees_mut : (fn(self : &mut Self) -> DegreesMut(self))({
    d := ((self.radians * f64(180.0)) / f64(3.141592653589793));
    DegreesMut(self)(base : self, d : d)
  })
);
main :: (fn() -> unit)({
  mut(a) := Angle(radians : f64(0.0));
  {
    mut(g) := a.degrees_mut();
    g.d = f64(90.0);
  };
  assert(a.radians > f64(1.5), "written back");
});
export(main);
```

That checks too (`g1`): seventeen lines of type and impls for what Hylo's tour writes as a `property` with an `inout` variant in about five. A user guard reaches its payload through a field or a `get_mut` projection, not `g.*`, because a `Deref` impl with a sized `Target` outside the prelude is E0622.

**The gap that is left.** `std/async/mutex.yo` documents "a critical section that may SPAN AWAITS" as `io.await(m.*.lock(io)); … m.*.unlock();` with `get` and `set` by value. `with_lock`'s own doc says "`body` is a synchronous closure and cannot await; for a section that spans awaits call `lock`/`unlock` directly". So the one section that needs an accessor has no structural release: an early `try` or `return` between the two calls leaves the lock held, and an aborted task does too *(verify: not probed)*.

- *Fit.* An agent writes the pair and a `try` between them. The compiler says nothing.
- *Step 1, no new surface.* `lock_guard(self : &Self, io : Io) -> Impl(Future(MutexGuard(T, self)))`: a holder whose `Drop` releases (the private `_AsyncUnlocker` at `std/async/mutex.yo:204` already is that `Drop`) and whose `get`/`get_mut` are projections. Decision 43's catalogue lists this shape as unlocked ("guards", `REFERENCES_AND_ORIGINS.md` §3); the file's comment "Yo has no lifetimes" (`std/sync/mutex.yo:125`) predates it. First probe: a holder with a `Drop`, bound in an `io.async` body, live across an `io.await` *(verify)*. It also exercises the holder bug shapes of §4 on a real type.
- *The block form, if evidence asks for it.* A body that yields one place, whose value derefs to that place and whose drop runs the rest of the body: `gen`'s relation to a hand-written iterator, applied to a hand-written guard. The value form works without pinning because each access derives the target from the frame's current address. What it costs: a third head (VERDICTS-106 keeps `gen` and `coro` as two heads of one body), Hylo's exactly-one-yield rule as a new check, and an epilogue with `Drop`'s limits. The place form (the body's frame fixed in the consumer, as Hylo has it) is GENERATORS §11's rejected row and stays there.
- *Against origins, the verifier, C and suspension.* Step 1 is an ordinary holder. The block form's value carries its captures' origins as a `gen` does (G7). The verifier would have to give a body-with-epilogue a contract; today "a call whose result may keep the borrow of a `&mut` parameter is a `subset-error`" (`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`), so a guard-returning call is outside the verified subset in either form. C: AFA's frame and G9's drop flags, reused. A block-form value live across a `yield` in a `gen` body is a crossing local under C6.
- *What decides it.* Count the guards std grows after step 1. GENERATORS §9.3 gated `gen` on an authorship eval against the hand-written iterator (correctness no worse, at no more than 0.80 of the lines); the same eval, on three guards, is the gate for a block form. Without it, do not build one.
- *N13.* The audit's trigger was "only if the `entry` question finds no library answer". It found one: `entry(key, body)` is a door, built that way although the question's recorded answer is the holder `HashMapEntry(K, V, self)` (`issues/fixed/hashmap-entry-has-no-sound-post-v2b-shape.md`). N13's trigger should become the async section above.

Kotlin §4's rejection of non-local `return` from a lambda stands and is not touched: none of these forms makes a closure leave its caller.

### 3.2 H3. `sink(x) : T` is one mode with `x : T`

**Hylo.** "The `sink` convention indicates a transfer of ownership". It is a convention because Hylo's default is the borrow.

**Yo today.** By value is the default (decision 30), so the word has nothing to add:

- **Read:** "sink and by value are one mode to the callee" (`tests/parameter-modes.test.yo:405`); "the same type as `x : T`" (`.github/instructions/yo-syntax.instructions.md:366`).
- **Read:** VERDICTS-1 (Q on `param_is_sink`): the flag "is deleted with the `sink(x) : T` → `x : T` migration once no implicitly shared kind is left (after V5 Generation B)"; "sink means 'the caller moves instead of sharing a still-implicitly-copyable kind', an instruction to the caller during a transition, not part of the callee's contract". V5 closed at v0.2.82. The migration was in no plan when this was written; it has landed since (`VALUES_AND_OWNERSHIP.30-sink-deleted`).
- **Measured:** a `Copy` argument stays usable after a `sink` parameter, for `i32` (`s1`) and for a `derive(P, Copy, Clone)` struct (`s3`); a by-value `f : Impl(FnOnce() -> usize)` accepts a capturing closure exactly as `sink(f)` does (`s2`). The instruction file's "by value, always a move" is therefore not what `check` does for a `Copy` type.
- **Measured:** 434 `sink(name) :` sites (65 are `sink(self) : Self`, a third spelling of a consuming receiver beside `self` and `self : Self`); 10 in `docs/en-US`; none in the pack, so the agent pack already teaches Yo without the word.

- *Fit.* Decision 42's argument applies unchanged: one spelling per mode. A model that reads `sink(x) : T` and `x : T` in one signature infers a difference that does not exist.
- *Cost and risk.* `yo fix` rewrites the sites and the word becomes E0009, as decision 42's sweep did. The caller-side flag still decides one thing in `src/evaluator/calls/helper.yo:1603` (`param_is_sink || _is_callable_value_type(…)`), and `issues/2026-11-16-a-sink-closure-with-only-reference-captures-is-accepted-but-one-owned-capture-makes-it-e0909.md` (S2) is worded in terms of the `sink` slot. First step: rewrite every site in a scratch worktree and run `check ./src`, `check ./std` and `tests/parameter-modes.test.yo`; a green run is the proof that the word is inert, a red one names what it still does. No origin, verifier, codegen or suspension rule mentions the mode.
- *Slot.* v0.2.92 or v0.2.93, beside UA-A/UA-B's own `yo fix` sweeps. After the freeze a deletion waits for 0.4.

### 3.3 H5. Empty a borrowed place and fill it again

**Hylo.** "Although `inout` parameters are required to be valid at function entry and exit, … a callee is entitled to do anything with the value of such parameters, including destroying them". Its checker tracks the state of each part of an object (`Module+NormalizeObjectStates.swift`: "objects in `f` are initialized before use and deinitialized after last use").

**Yo today (measured).**

```yo ignore
mut(s) := `a`;
s = grow(s);           // p1: accepted. `grow : fn(s : String) -> String`
h.name = grow(h.name); // p2: E0901, "moving it out would leave that value partly moved (Yo has no partial moves)"
x.* = grow(x.*);       // m2: E0901, "it is a `&mut` borrow, which names storage the caller owns"
```

The written repair is `replace(&mut h.name, dummy)` or an `Option` field with `.take()`: 170 `replace(&mut …)` and 31 `.take()` sites in `std` and `src` (**measured** by grep; how many are this shape is the census).

- *Why Yo can and Rust cannot.* Rust refuses because a panic between the move and the refill unwinds past a hole. After E-5 "a function leaves only through its own `return`", and a panic ends the process.
- *The rule, first version.* A place under a `mut` binding or behind a `&mut` reference may be moved out of when the same block assigns the whole place again on every path before any of: an exit of the function (`return`, a failing `try`, the tail); an `io.await` or a `yield` (an aborted task or a dropped generator would drop the moved value and leave the owner a hole); any other use of the place, of a place containing it, or of the reference itself. The refill is an initialization: the old value is not dropped.
- *Fit.* The enum state transition through `&mut self` (`self.state = step(self.state)`) is the case every model writes first and E0901 refuses.
- *Cost and risk.* The move checker already tracks a local declared without a value (E0404, E0903; `(s : String); cond(c => { s = … }, true => { s = … }); s` checks, `u3`), so this extends that state to field paths and `&mut` referents. Origins: a move is already an `access(place, move)` and is refused under a live loan. Verifier: a read then a write of `x.*`; no new encoding. C: the assignment must skip the old value's drop, a static fact under this rule. **Risk:** it rests on "a panic ends the process". BORROW_CHECKER_COMPLETENESS P6 says of scoped threads "Panics in a scoped thread propagate at the join (Rust's rule)"; if a panic can ever be survived, the hole rule is unsound as Rust's would be, and P6's row has to say which.
- *Conflicts.* Amends decision 19's text. Its purpose ("owned values are independent") holds: no other code observes the hole.
- *First steps.* A question doc with this rule; a census of the 201 sites; ten probes (each exit, a loop, a `match` arm, an `await`, a nested field, a `Drop` owner).

### 3.4 H7. The last use, as a diagnostic

Hylo destroys at the last use and picks a `sink` variant there. Yo took the loan half and keeps drops at scope end (the audit's §6: "Eager drop would break guard structs whose `Drop` is the cleanup"). What is left is decision 27's lint: a written `x.clone()` whose source is dead and unborrowed is a move. Decision 27 is void and `VALUES_AND_OWNERSHIP.md` §10 lists "a redundant-clone lint" as absent; the archive shows the lint was scheduled with the clone sweep and never built (`plans/archive/VALUES_BY_DEFAULT.md:9101`), not refused. `src/` has 12,480 `.clone()` calls and `std/` 265 (**measured**); how many are redundant is unknown.

- *Recommendation.* Investigate: a census with the move checker's own verdict ("would a move be accepted here?"), then a warning with a `yo fix`. Never an elision: "the compiler never removes a written `.clone()`" stays true. It needs RUST T2's warning levels.

### 3.5 H9. `Deinitializable`: evidence for N3

**Read:** Hylo's `Deinitializable` is a trait with one member, `fun deinit() sink`, and a type declares the conformance to be dropped implicitly *(inferred from the trait and from std's bounds; the specification's text on implicit deinitialization was past the part read)*. So Hylo's default is the linear type, and its std pays for it in bounds: `public type Array<Element: SemiRegular>: SemiRegular`, where `SemiRegular: Deinitializable, Movable, Equatable`.

N3 proposes the opposite polarity (`MustConsume` as the opt-in, `generic(T : ?Drop)` where a generic must not drop). Hylo is the existence proof that the checker works and the measurement of what the other polarity costs: a bound on nearly every generic. Add that sentence to N3's question doc. Nothing else here is a candidate.

### 3.6 H11. Projections across suspension points

| | Hylo | Yo |
| --- | --- | --- |
| How a borrow survives a suspension | a stack per task ("we can't guarantee an upper bound to the stack consumption", Teodorescu, 2024-10-06) | an `io.async` frame never relocates (decision 40), so a body-local borrow crosses an `await` |
| A borrowing task | "The environment `E` of a computation plan must conform to `Sinkable`", so a plan has no `let` or `inout` capture; open since 2022 | A2: a borrowing future is awaited in place, or started with `io.spawn_scoped` and joined before the block ends (E0938) |
| A detached task | proposed: `Copyable` arguments and captures (Abrahams, 2024-10-21) | `Escapable`, and `Send` across threads |
| A movable suspended value | none: an accessor's frame stays in its caller | `gen` and `coro` values move by `memcpy`, so no borrow of the body's own places crosses a `yield` (E0942, G6) |

Stackful coroutines are in GENERATORS §11's rejected table ("Assembly per target, a stack to size, no portable wasm"). Hylo's own thread leaves borrowed captures unresolved. Yo's rules are ahead here.

## 4. Could a Hylo idea simplify the origins machinery?

**The shapes (measured, by title, over the 116 open docs; a doc can be in two rows).**

| Shape | Open docs | Does Hylo have the problem? |
| --- | --- | --- |
| a generic binder solved to a reference, `&&T`, a blanket impl over `&T` | 23 | No: a convention is not a type, so there is no `T := &U` |
| fat references (`&str`, `&[T]`, `&Dyn`) and the emitted C | 22 | No: no reference values |
| a reference value in a `match` arm, `cond` arm or block tail | 22 | No: a projection is not an expression's value |
| a result rooted in the wrong place, a holder returned | 21 | No: nothing borrowed is returned |
| a closure's captured reference | 12 | Partly: such a closure cannot leave its scope |
| futures, `gen`, `coro` | 10 | Unresolved in Hylo (§3.6) |
| diagnostics wording | 11 | — |

Every row above the last two exists because a reference is a value. That is decision 43, and Hylo's answer to each is not to have the value. So:

1. **No Hylo idea simplifies the origin calculus itself** (O1–O10). Remote parts are a subset of it, and Hylo's maintainers are "currently refraining from surfacing" them "because we're not sure it's a capability/complexity win" (Abrahams, 2026-02-05).
2. **H12: where the check runs.** Hylo emits `access` instructions ("IR generation sometimes cannot determine the capability used to access an object … These instructions are expected to be “reifed” [sic] during IR analysis") and then runs three passes per function: `closeBorrows` (170 lines), `normalizeObjectStates` (1,087) and `ensureExclusivity` (545), 1,802 lines of Swift (**measured**, `main`, 2026-12-16). That is the intraprocedural half only, and VERDICTS-30 located Yo's holes in that half: "Every hole … is a lowering or an expression shape the registry does not see … Rust's checker does not have this failure mode because … borrowck runs over MIR, one lowering." Decision 50 answered with five functions on the AST and a totality audit. If DIRECT_WASM_BACKEND's lowered IR (D3: "One lowered IR, two emitters") is built, running `access` and liveness on it is the Hylo-shaped simplification, and the AST checker becomes its differential oracle. *Judgment:* not worth an IR of its own.
3. **Std can lean on scopes where a holder is not needed** (§5, lesson 1). It changes no rule and keeps new std code off the 21-doc holder row while P4 and N2c–N2f land.

## 5. Lessons that are not features

1. **A scope is cheaper than a holder, for the checker and for the author.** Hylo's own `Array` offers `with_mutable_contiguous_storage(action)`, a closure door, beside its projection. Yo's std keeps the same choice in three places where decision 43 now allows a holder: `RefCell` "never a guard value" (decision 41), `Mutex.with_lock`, and `HashMap.entry`. A std guideline, in `.github/instructions/yo-design.instructions.md`: offer a door or a lending `gen` first, and a holder type where the body must be the caller's own code (H1's guard is that case).
2. **Hylo's maintainers doubt their own escape hatch.** Remote parts exist in the compiler (`RemoteTypeExpr`) and not in the language, and the 2024 thread on the keyword begins "We've forgotten why `remote let` and `remote inout` can't just be spelled `let` and `inout`". A second-class model that needs a stored projection grows the same special cases Yo grew in September and October (§0.2 item 3). Yo's reversal was the cheaper exit.
3. **The polarity of a capability is paid in bounds.** Hylo's `Deinitializable` and `Movable` are positive bounds on its whole std. Yo's `?Sized` and O10's `Escapable` put the bound on the rare case, and N3 should too.
4. **"No lifetimes" and "no borrow object" are stale in the tree.** Comments in `std/sync/mutex.yo:125`, `std/collections/hash-map.yo:979` and `:1114` explain a design by a limit decision 43 removed. They read as rules to a model. A sweep belongs with H1's step 1.

## 6. Order, and the open questions

| Step | Item | Size | Depends on |
| --- | --- | --- | --- |
| 1 | H3: the scratch-worktree rewrite and its three checks | hours | nothing |
| 2 | H3: `yo fix`, E0009, the sweep, the docs | S to M | step 1 green; before v0.2.94 |
| 3 | H5: `issues/questions/` doc, census of 201 sites, ten probes | S | a ruling on what a panic in a scoped thread does |
| 4 | H1 step 1: the probe (a `Drop` holder across an `await`), then `lock_guard` | S to M | nothing |
| 5 | H7: the clone census | S | RUST T2 for the warning |
| 6 | N3's and N13's rows amended with §3.5 and §3.1 | minutes | the audit being committed |

Questions for the maintainer or a verdict:

- **Q1.** Is `sink(x) : T` deleted before the freeze, or frozen into 0.3 as a second spelling of by value? *Recommendation:* deleted, if step 1 is green.
- **Q2.** Does a panic always end the process, scoped threads included? H5 is sound only if yes. *Recommendation:* yes, and P6's row is corrected. **Answered 2026-12-17: yes** (VERDICTS-121, `ERRORS_AS_VALUES.panic-ends-the-process`; P6's row is corrected).
- **Q3.** Does the async `Mutex` get a guard, reversing "never a guard value" for one type? *Recommendation:* yes; decision 41's sentence is about `RefCell`.
- **Q4.** Should the `sink` instruction text ("by value, always a move") or the checker change for a `Copy` argument? Moot if Q1 deletes the word.

## 7. Ranked top 5

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **H3. Delete `sink(x) : T`** | Already decided (VERDICTS-1) and forgotten; measured inert on three probes; the freeze turns "later" into 0.4 | v0.2.92 to v0.2.93 |
| 2 | **H5. Empty and refill a borrowed place** | The one Hylo permission Yo can grant soundly and Rust cannot; removes the dummy-value idiom; no new spelling | question now; 0.3.x or 0.4 |
| 3 | **H1, step 1. A guard for the async `Mutex`** | The only place std lacks an accessor; no surface; decides whether a block form is ever needed | 0.3.x |
| 4 | **H7. The redundant-clone lint** | Decision 27's unbuilt half; aimed at what an agent does to quiet E0901 | 0.3.x, after a census |
| 5 | **H12. The ownership checks on one IR** | The only idea aimed at where this cycle's holes were; large, and only as a rider | with the YIR, later |

H9 is a sentence for N3, not an item.

## 8. Hylo ideas Yo already rejected and should keep rejected

| Hylo idea | Where Yo rejected it | Why it stays rejected |
| --- | --- | --- |
| Mutable value semantics as the whole model: no reference is a value | decision 43 as amended 2026-10-19; `REFERENCES_AND_ORIGINS.md` "Is this still mutable value semantics?" | §0.2's six reasons. The storage shapes it cannot express are in std and the compiler now (`ArrayListIter(T, self)`, `&[T]`, `&str`, the three trees) |
| Borrows as binding modifiers (`let`, `inout`; Yo's `imm(x)`, `inout(x)`, `mut(x) : T`) | decision 42, E0009 | No `impl(&T, …)`, no `Option(&T)`, no borrow in a field. Abrahams, on Swift's direction: "the idea that there would be first class types rather than binding modifiers is extremely worrying". Yo chose them knowingly |
| The borrow as the default parameter convention | decision 30 | "rejected for its hidden lowering": a parameter's C type must be readable from its signature |
| Only a mutable argument is marked at the call | decision 33 | `show(s)` and `take(s)` must read differently |
| No implicit copy, even for `Int` | decision 16 | "Requiring `.clone()` on `i32`, as Hylo does, buys nothing" |
| Projection results that cannot be bound, stored or returned (decision 24's first cut) | decision 24 as amended; VERDICTS-41, VERDICTS-45 | A projection's result is a reference value under the return rule |
| A restricted "second-class record" (a type with remote parts "aren't allowed to escape their local scope") | the `HashMapEntry` question's option 3; decision 39 ("for later, not adopted"); generalized by decision 43 | A third caste beside closures and futures. Hylo itself has not surfaced it |
| Copy-on-write for buffers | the 2026-10-05 pivot; `STRING_VALUE_SEMANTICS.md` §0 (S3b dropped) | COW pays for implicit copies, and Yo has none (decisions 16, 17). The preprint presents it as covering the copies static analysis cannot rule out, at the price of a count per buffer; "The compiler counts nothing" (`VALUES_AND_OWNERSHIP.md` §1). `Rc.make_mut` is the spelled form |
| Destruction at the last use | the audit's §6; decision 45's drop schedule | A guard's `Drop` is its cleanup; a drop that moves with an edit below it is not readable |
| Method and subscript bundles | decision 24 ("Rejected: inferring the projection's mutability from the receiver"); `FUNCTION_OVERLOADING_POLICY.md` | One name with three bodies chosen by how the result is used is overloading by context. The two place operators (`xs(i)`, `x.*`) are the bounded exception |
| A call's mutability as a receiver mode with no trait (`inout` lambdas) | decision 37 | "a slot must be able to state its bound"; hence `Fn`, `FnMut`, `FnOnce` |
| Computed properties (`property`) | KOTLIN §4 ("A field read that runs code hides a cost") | Same reason. A projection method is the spelled form |
| `Movable` as a conformance: a user-written move, or a type that cannot move | decision 40 | A move the program can observe, or a value that cannot move, is `Pin` by another door. "an inline value … is relocated by a move, which no live reference can observe" |
| Every parameter and result passed by pointer | decisions 29, 30 | By value is by value in the C |
| `set` parameters (H4) | new here | A third reference mode for a `memset`'s worth of gain. Reopen only if goose G1's in-place guarantee is re-decided |
| A stack per task, so that any function may suspend | GENERATORS §11; VERDICTS-95 §2.4 | "Assembly per target, a stack to size, no portable wasm" |
| The place form of a suspendable body (the frame lives in the consumer) | GENERATORS §11, Q6 | "A started generator would not be an `Iterator`; every adapter would need a twin". Parked on Q6's evidence, not reopened here |

## 9. Sources

Read 2026-12-16.

- The language tour, <https://docs.hylo-lang.org/language-tour/>: `functions-and-methods`, `subscripts`, `bindings`, `concurrency`.
- The specification, <https://github.com/hylo-lang/specification> (`spec.md`, to character 100,000): binding lifetimes, object lifetime, projections, subscript implementations, yield statements, function calls.
- The compiler and standard library, <https://github.com/hylo-lang/hylo> at `main`: `StandardLibrary/Sources/Core/Deinitializable.hylo`, `Movable.hylo`, `Copyable.hylo`, `Regular.hylo`; `StandardLibrary/Sources/Array.hylo`; `Sources/IR/Operands/Instruction/Access.swift`; `Sources/IR/Analysis/Module+CloseBorrows.swift`, `Module+NormalizeObjectStates.swift`, `Module+Ownership.swift` (line counts by `wc -l`).
- Discussions: [#746, concurrency model](https://github.com/orgs/hylo-lang/discussions/746); [#754, remote parts and closure captures](https://github.com/orgs/hylo-lang/discussions/754); [#1514, the `remote` keyword](https://github.com/orgs/hylo-lang/discussions/1514). [#747](https://github.com/orgs/hylo-lang/discussions/747) was seen only in a search summary.
- Dave Abrahams, Swift Forums, 2026-02-05: <https://forums.swift.org/t/escapable-span-ownership-annotations-etc/84566/4>.
- Racordon, Shabalin, Zheng, Abrahams, Saeta, "Implementation Strategies for Mutable Value Semantics", JOT 21(2), 2022, <https://www.jot.fm/issues/issue_2022_02/article2.pdf> (not readable here); its preprint "Native Implementation of Mutable Value Semantics", arXiv 2106.12678, read through <https://ar5iv.labs.arxiv.org/html/2106.12678>. It reports no benchmarks.
- Not read: Racordon and Abrahams, "Borrow checking Hylo" (IWACO 2023); Racordon, "Who Owns the Contents of a Doubly-Linked List?" (2025).

**Probes** (18, `yo check` only, about 20 to 35 CPU seconds each): `s1`–`s3` (`sink`), `m1`–`m3`, `p1`, `p2` (moves out of a place), `u1`–`u3` (unassigned locals), `y1`–`y3` (lending generators), `g1`, `g2` (the write-back accessor as a guard and as a `gen`). Not done: no build, no compile, no run, no `yo verify`. `y1` and `g1` are accepted by the evaluator; their emitted C and their run-time behaviour are unchecked.

## Maintenance

As for the other catalogues: an adopted candidate moves into the plan that lands it, with a dated pointer here; a rejected one moves to §8 with the reason; the *(verify)* marks are re-checked before a PR acts on them. §0 is a record and is not rewritten.
