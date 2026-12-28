# SICP in Yo: feasibility, the gap list, and the language work it would need

> **Archived 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`): closed as an audit; its own §8 says not to schedule it as language work.** Both prerequisites are fixed (`recur` in a capturing closure; E0408 for a local `fn` that reads a shadowed name), GENERATORS and COROUTINES landed, and G3 (tail calls) is decided against for 0.3 (VERDICTS-108). Fixed 2026-12-28: `issues/fixed/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.md`. Still open: `issues/2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md`, and G2, G7, G8 and G10, carried in [`LANGUAGE_FEATURE_CANDIDATES`](../backlog/LANGUAGE_FEATURE_CANDIDATES.md) §9.

**Status: BACKLOG — audit, written 2026-12-03 at the maintainer's request. Nothing
here is adopted, and no language change is scheduled.** The brief: estimate the
feasibility of a Yo port of *Structure and Interpretation of Computer Programs*
(Abelson & Sussman; the texts in scheme are Scheme, and SICP's own Python and
JavaScript adaptations exist), **assuming [`GENERATORS`](../reference/GENERATORS.md) and
[`COROUTINES`](../reference/COROUTINES.md) land as designed**, and say which language features
Yo would need in order to write it. The roadmap consulted is
[`../ROADMAP.md`](../ROADMAP.md).

Audited against `origin/develop` `abd1be238` (v0.2.82 was the last release; the
seed `yo 0.2.82` ran the tree's `std` for every reproduction below unless a line
says otherwise). Every "works" claim below is a program that passed
`yo check` **and** compiled and ran; every "fails" claim is a program that fails,
with its verbatim diagnostic in the linked issue. The probes were `/tmp` scratch
files for this audit (not committed); the two reproduced compiler defects carry
`issues/repros/` files and issue docs. Every "ran" in the tables was re-run before
this PR.

## 0. Answer

**Feasible, with one large caveat and a short list of gaps.** SICP's *code* is
writable in Yo today: the audit wrote and ran, end to end, a working
metacircular evaluator (SICP §4.1's `eval`/`apply` over a symbol-keyed
environment of frames, an `if`/`lambda`/application core, and a primitive
procedure table) in 182 lines of Yo (with an `if` form and a name-keyed frame chain; `define`/`set!` are `HashMap` operations, section 6), plus the chapter-1–3 programme —
`good-enough?`/`improve`/`sqrt` as capturing closures, rational arithmetic,
cons cells over a recursive enum, `make-account`'s two closures over one
`Rc(RefCell(T))`, `set!`-able variables as cells, memoized `delay`/`force`
thunks, and §3.5 streams as memoized thunk nodes. Libraries and streams work.

The caveat is **tail calls**. SICP teaches iterative processes as ordinary
recursive functions, and Chapter 5's register machine relies on the
"tail call = jump" reading throughout. Yo documents "no tail-call
optimization is applied" (`docs/en-US/FUNCTIONS.md`, "recur"; reworded
2026-12-11 to "guarantees no tail-call elimination"); a 60,000,000-deep
tail-recursive loop exhausts the stack at `-O0`, and at `-O2` when a drop is
pending after the call (section 5 has the 2026-12-11 re-measurement; the
2026-12-03 figure "rc=138 at both `-O0` and `-O2`" was not reproduced for the
drop-free shape). The Scheme text's `(define (count-up i n) (if (>= i n) i
(count-up (+ i 1) n)))` is therefore **not** writeable in a shape that is
guaranteed to run in constant stack; it is rewritten as a `while` loop. Section 5
says what that costs and the 2026-12-11 ruling on a fix.

Beyond tail calls, three gaps matter in order, and section 4 gives the full
list with a recommendation each:

1. **A procedure that is a value of the interpreted language** needs either a
   host `Dyn(Fn(…))` inside the recursive `Value` enum (works) or a
   representation as data (works). The wording matters: the field
   `Prim(call : Rc(Dyn(Fn(args : &ArrayList(Self)) -> Self)))` accepts
   `dyn(Rc.new(f))` directly (`Value.Prim(call : dyn(Rc.new(f)))`, which the
   audit ran), and it also accepts a bare `Rc(...).new(dyn(Rc.new(f)))` when
   the type is spelled out; what fails is the *unspelled* `Rc.new(...)` in
   that position, which is E0613 ("Cannot infer the type parameter `V` of
   `Rc`"), and a later attempt at a `Proc` alias failed with E0601 naming a
   deref. So this is a **diagnostic/spelling rough edge, not a wall**: the
   enum and its construction both work in a documented spelling. Q1 in
   section 4 asks whether to tighten it.
2. **`Rc` has no `ptr_eq`.** SICP §2.3.1's `eq?` (two pairs are the same
   object iff they are the same cell) has no supported spelling on `Rc`. The
   audit's probe shows `a == b` on two `Rc(i32)` cells holding `300` is
   `true` — `Rc`'s `Eq` is **payload** equality (`std/prelude.yo:10047`), not
   identity — while `Weak.ptr_eq` (and `ArcWeak.ptr_eq`) exist. The workaround
   is `Rc.downgrade` both sides and compare `Weak.ptr_eq`, which the audit ran
   and which works; it costs a weak-count bump per comparison. `Rc::ptr_eq` is
   in Rust and is named in no plan, so this is a missing std method, not a
   language feature (section 4 G2).
3. **Local definitions.** SICP's chapters use internal definitions
   (`(define (sqrt x) (define (good-enough? guess) …) …)`) in nearly every
   section. In Yo a `fn` definition written in a block body is a compile-time
   item with no environment, **by design**: it does not read the enclosing
   function's run-time parameters or locals. `bump :: (fn() -> i32)(k + 1)`
   inside `outer(k)` was E0401 "Variable k not found", and it silently read a
   module-level `k` when there was one; both are E0408 now. The book spells an internal
   definition as a closure (`f := Impl(Fn(…) -> R)(body)`, which captures by
   value) or as an item that takes the frame's values as parameters. The design
   ruling's E0408 covers the rejected and the silent shape; fixed as
   `issues/fixed/2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.md`
   (S2). Two further behaviours of local definitions are consistent with the
   documented "block statements are ordered" rule but are worth knowing:
   **no forward reference** to a later sibling (`even` calling `odd` defined
   below it is E0401), and **no self-reference by name** (`fact` calling `fact`
   is E0401; the spelling is `recur`, and a follow-up bug is filed:
   `issues/fixed/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.md`, S2).
   Mutually recursive local helpers are declared first and assigned after
   (`comptime(f) : (fn(…) -> R);` … `f = _(body);`, the form
   `tests/fn.test.yo:641` tests), or go to module level. Section 4 G1.

Everything else the book needs — mutable pairs, assignment, closures,
higher-order functions, recursion, ADTs, `match`, `Option`/`Result` — is in the
language and ran.

## 1. What SICP is, and what "porting" it means

*Structure and Interpretation of Computer Programs* (Sussman & Abelson, 1985;
2nd ed. 1996) teaches programming with: the substitution model and recursion
(ch. 1), data abstraction and a data-directed dispatch table (ch. 2), assignment
and local state (ch. 3), a metacircular evaluator, a query language and a
register-machine compiler (ch. 4–5). Its exercises are numbered (§1.1.7,
§2.3.1, …); the two well-known non-Scheme adaptations are the Python and
JavaScript ones (the "SICP in Python" book and the `sicp` JS edition).

A **Yo version** has three separable pieces, and only the first two are
language questions:

| Piece | What it is | Language weight |
| --- | --- | --- |
| The text's programs | The ~150 definitions the book writes in Scheme: `sqrt`/`fixed-point`, `compose`, `make-rat`, `make-account`, `make-table`, `delay`/`force`, `stream-map`, `eval`/`apply`, the query language's `match`/`unify` | full weight: every construct the text uses must have a natural Yo spelling |
| The language the text interprets | SICP's `Value` data type and the evaluator's `eval`/`apply` over it (ch. 4) | medium: the interpreter is ordinary Yo over a recursive `Value` enum |
| The register machine (ch. 5) | A machine whose control is a labelled instruction sequence and whose registers are mutable cells | low–medium: an interpreter of instructions, plus the *teaching* point that Scheme's tail calls are jumps |

The third row is the only one that needs something beyond what the audit ran,
and it is an interpreter of a small instruction list, not a language feature —
except for its tail-call lesson, which is the caveat in section 5.

## 2. What the audit ran, chapter by chapter

Each row is a program written for this audit, `yo check`-clean, compiled and run
on the v0.2.82 seed. The chapter numbers are SICP's.

| SICP | Shape | Yo result |
| --- | --- | --- |
| §1.1.7 | `sqrt` as `good-enough?` / `improve` / `sqrt-iter`, internal definitions | **Works in the closure spelling, with `while` for the iteration**: the audit ran it (`sqrt(16) > 3.9`). A local `fn` definition does not capture `x`, by design (E0408 to come; issue filed), so the book spells `good-enough?` and `improve` as closures over `x`, or as items that take `x` as a parameter. Iterating with `recur` inside the capturing closures hits the other filed bug, which is the blocker for this section in the closure spelling. |
| §1.2.1 | `fact` by recursion, `recur` for a self-call | `(fn(n : i32) -> i32)(cond((n <= 1) => 1, true => (n * fact(n - 1))))` works; `recur` works at module level and in a non-capturing closure; **`recur` inside a capturing closure is a C-compile failure** (issue filed). |
| §1.3 | higher-order functions: `sum`, `compose`, `map`, `filter` over procedure arguments | `Impl(Fn(…) -> …)` slots take closures bare, and hand-written `sum`/`compose` over them ran. The std adapters need a manual `next` loop: `ys.iter().map(f)` is an `IterMap` whose `next` steps it (audit ran `map`), while `for(ys.iter().map(f), v => …)` is E0610 "No method `into_iter`" — the open [`blanket-into-iter-is-not-an-intoiterator-impl.md`](../issues/blanket-into-iter-is-not-an-intoiterator-impl.md) (S2) |
| §2.1.1 | rational numbers as a data abstraction with `add-rat`, `make-rat` | works: `Rat :: struct(num : i64, den : i64)` + plain functions |
| §2.2.1 | `cons`/`car`/`cdr` over a heterogeneous recursive `Datum` | works: `Datum :: enum(Nil, Num(f64), Sym(String), Cons(car : Rc(Self), cdr : Rc(Self)))`, `derive(Datum, Clone)` |
| §2.3.1 | `eq?` on pairs — "same object" | **`Rc` has no identity comparison**: `Rc`'s `==` compares payloads; `Weak.ptr_eq` works after `Rc.downgrade` (audit ran it) |
| §2.2.3 | a dispatch table keyed by symbol, `get`/`put` | works: `HashMap(String, Value)`; the §4.1 evaluator's frame is that table |
| §2.4.2 | the differentiation `deriv` as a data-directed program | works once §2.2.1's `Datum` is in place; `match` gives exhaustiveness |
| §2.5 | generic arithmetic via tag dispatch | works: the §4.1 evaluator below is the §2.5 shape with an environment, and its primitive dispatch ran |
| §3.1.1 | `make-account`: two closures over one mutable balance | **works**, run: `Account` holds two `Dyn(Fn(i64) -> i64)`; both share `Rc(RefCell(i64))`; the withdraw/deposit pair returns `100 / 70 / 120`, so the two closures see one cell. (This is the strongest single datapoint for "SICP is writable in Yo".) |
| §3.1.2 | `make-withdraw`'s messages as a dispatch case | works (`match` on an enum instead of `eq?` on symbols) |
| §3.2 | `set!` on a captured variable | **not by capture-and-write**: a local's `set!` is a write to a cell (`Rc(RefCell(T))` with `replace_with`), which the audit ran. A `&mut`-captured local makes the closure hold an exclusive borrow, so the outer binding is frozen until the closure dies (`E0910`) — correct, and it means `set!` is spelled with a cell. |
| §3.3.1 | mutable pairs, `set-car!`, `set-cdr!` | works: `Pair :: struct(car : Rc(RefCell(i32)), cdr : Rc(RefCell(i32)))`, `set_car(&p, 9)` ran |
| §3.3.2 | cyclic structures; `Rc` cycles leak | **documented and accepted** (`docs/en-US/SHARED_OWNERSHIP.md:238`: an `Rc` cycle leaks unless broken; `Weak` is the back edge). A `Node` whose `next` is `RefCell(Option(Rc(Node)))` compiles and builds a cycle; the SICP teaching point "the collector reclaims" is replaced by "use `Weak`" |
| §3.4 | `delay`/`force` memoized thunks | works: `Delay :: struct(cell : Rc(RefCell(Option(i64))), thunk : Box(Dyn(Fn() -> i64)))`; `force` integrates `cell` |
| §3.5.1 | streams as `(cons-stream n (delay (…)))` | **works** with the thunk spelling: `StreamState :: enum(Nil, Cons(head : i64, tail : Box(Dyn(Fn() -> Rc(RefCell(Self))))))`; `integers-from` + `take(5)` printed `5 4`. With `GENERATORS`/`COROUTINES` landed, a `gen`/`coro` body replaces the thunk and the `Box(Dyn(Fn))`: the same programme gets shorter, which is the strongest argument for landing them. |
| §3.5.2–3.5.5 | `stream-map`, `stream-filter`, infinite streams | the audit ran `integers-from` and `take`; the same thunk shape covers map/filter |
| §4.1.1 | the metacircular evaluator: `eval`/`apply` over `Value` | **works, run**: a ~200-line evaluator evaluated `(+ 20 22)` to `42` and `((lambda (x) (+ x 1)) 41)` to `42`. `Value :: enum(Num, Sym, Bool, Nil, Cons, Prim(Rc(Dyn(Fn(…)))), Closure(params, body, frames))`; frames are `ArrayList(Rc(RefCell(HashMap(String, Value))))`, innermost first |
| §4.1.2 | `apply` dispatch on a primitive vs a compound procedure | works: `match` on `Value.Prim` / `Value.Closure` |
| §4.1.3–4.1.7 | data abstraction of the evaluator, `define`/`set!`, analysis | `define` ran through the frame table (`define(&frame, &key, v)`); `set!` on a bound name needs a cell where `define` stored a value, which the §3.1 cell probe covers. The analysis pass is not built |
| §4.2 | a lazy evaluator | **partly**: the language's evaluation order is eager; a lazy evaluator is an interpreter of thunks (the §3.4 shape), writable but verbose |
| §4.3 | `amb` and backtracking | **not writable as the text writes it**: no `amb`-style non-determinism, no continuations. The book's `amb` is a control operator; Yo has no continuations (see section 5), and `Rc`/`Vec` do not make one |
| §4.4 | the query language | **writable as an interpreter** (match/unify over `Value`), which is what §4 itself is; not as a library with the book's syntax |
| §5.1 | the register machine as an instruction list | writable: the machine is an interpreter over `Instruction`/`Register` enums; **the tail-call lesson is the caveat** (section 5). The audit did not build one; the pieces it needs (mutable cells, enums, `match`, arrays) all ran |
| §5.2 | an assembler for the machine | writable: a `String` → `Instruction` parser over `std/string` |
| §5.3–5.5 | the explicit-control evaluator, compilation, GC | §5.3 is §4.1 written as a machine (writable); **§5.5's GC chapter cannot be illustrated as the book does it** — Yo has no scan-able heap, no `cons` cells to collect, and a cycle in `Rc` is documented to leak. The chapter's *lesson* is a discussion, not a program, in Yo |

That table is the honest answer to "is it feasible": **yes for chapters 1–4,
with §1.1.7 and §3's `set!` written in Yo's idiomatic spellings, and with §3.3.2's
cycle and §5.5's collector taught rather than demonstrated**; §4.3's `amb` is the
one construct the language cannot express at all.

## 3. The generator/coroutine assumption

The brief says to assume [`GENERATORS`](../reference/GENERATORS.md) and
[`COROUTINES`](../reference/COROUTINES.md) land as designed. What they change for a SICP port:

- **§3.5 streams get much shorter.** With `gen`, `(define (integers-from n)
  (cons-stream n (integers-from (+ n 1))))` becomes a `gen` body that `yield`s —
  one value per `next()`, no `Rc(RefCell(...))` and no `Box(Dyn(Fn))` per node.
  The audit's worked stream had four type declarations; the `gen` form needs one
  function returning `Impl(Iterator(Item := i64))`.
- **§4.2's lazy evaluator and §4.3's `amb` get *closer* but stop short.** A
  generator is one-shot and one-way (`yield` takes no value back in a `gen`
  body, GENERATORS §0); a `coro` takes a value at each resume (COROUTINES §1),
  but a coroutine is still resumed only by its holder and cannot capture a
  continuation across a call. `amb`'s backtracking needs the last *choice
  point* to be resumed by code that is not the choice point's holder, which is a
  continuation. Neither plan adds one, and GENERATORS §0 is explicit that "no
  continuation is a value" is the position. So §4.3 stays an interpreter
  (`amb` encoded as an explicit search loop), not the book's operators.
- **No change for chapters 1–2 and 3.1–3.4.** They are plain values,
  closures and cells, and they ran before any generator exists.
- **One risk to watch.** GENERATORS G6 rejects a borrow of the body's own local
  across a `yield`, and COROUTINES C6/C16 reject a resume argument's origin
  across one. §3.5's streams *do* hold a local list across items
  (`(define (stream-map proc s) (cons-stream (proc (stream-car s)) (stream-map
  proc (stream-cdr s))))` re-reads the source stream each step). In a `gen` body
  that source is a capture (legal: G6 lets a borrow whose origin is outside the
  generator cross a `yield`) or an owned local walked by index (legal), so the
  book's streams translate; a naive `for(&local, …) { yield(…) }` does not, and
  the plan's help text already says the repair (`for(parts, p => …)` or
  `for(parts.indices(), i => …)`).

## 4. The gap list: what Yo would need, ranked

Each item says what it is, whether it is a **language** feature or **std**, what
the book needs it for, and the recommendation. "Today" means the audit's finding.

| # | Gap | Kind | Needed for | Today | Recommendation |
| --- | --- | --- | --- | --- | --- |
| G1 | A block-level `fn` definition does not capture the enclosing function's parameters/locals, and the miss is a bare E0401 (or a silent read of a shadowed module-level name) | diagnostic | §1.1.7 and every chapter's internal definitions | E0401 or a silent rebinding, issue filed | **By design; E0408 added (fixed).** A `fn` literal is a compile-time item with one C function and no environment; the closure `f := Impl(Fn(…) -> R)(body)` is the capturing twin. Re-parenting the block frame would pass `yo check` and emit a C function naming an undeclared local. |
| G2 | `Rc::ptr_eq` (identity comparison) is missing; `Weak::ptr_eq` exists | std | §2.3.1 `eq?`, §3.3's sharing examples, any "is this the same object" exercise | `Rc` `==` is payload equality; `Weak.ptr_eq` is the workaround | **Add `Rc::ptr_eq` and `Arc::ptr_eq`** (a one-line wrapper over the cell pointer, as `Weak::ptr_eq` is). Rust's name; small, additive, and every SICP-style identity check needs it. |
| G3 | No tail-call elimination | language (codegen) | Ch. 1's iterative processes, Ch. 5's "tail calls are jumps" | re-measured 2026-12-11 (VERDICTS-108): a 60,000,000-deep drop-free tail loop runs at `-O2` (the C compiler makes the sibling call a jump), exits 139 at `-O0`, and exits 139 at `-O2` with a drop pending after the call; docs state no guarantee | **Decided 2026-12-11 (VERDICTS-108): not as proposed, and not in 0.3.** See section 5; a jump chosen by position is implicit, so any later form is explicit (Rust's `become`) and an error where it cannot jump. |
| G4 | No continuations, so `call/cc` and `amb` are not expressible | language | §4.3 (`amb`, backtracking), §5's `call/cc` exercises | absent; GENERATORS §0 rules "no continuation is a value" | **Do not add.** §4.3 is writable as an explicit search loop, which is a legitimate way to teach the same idea; a `call/cc` is a language-wide design commitment (one-shot vs multi-shot, stack copying) the roadmap does not have. Record it as a non-goal for the book. |
| G5 | No `eq?`/`equal?`/`symbol?`-style dynamic predicates over an interpreted `Value` | std/pattern | §2.3.2 `symbol?`, `number?`, `pair?` | `match` on the enum is the spelling; a `symbol?` is `match(v, .Sym(_) => true, _ => false)` | **Nothing to add.** The enum and `match` are the better design; only document the correspondence in the book's text. |
| G6 | `set!` on a captured local is a cell write, not a closure capture write | language (by design) | §3.2 `make-withdraw` | `Rc(RefCell(T))` + `replace_with` ran; `&mut`-capture freezes the outer binding (E0910, correct) | **Nothing to add.** Document the cell idiom as the `set!` spelling. |
| G7 | Numeric tower: `i64`/`f64` only, no exact rationals/bignums, integer division truncates toward zero | std | §2.1.1 rationals (needs exact `gcd`-reduced arithmetic), §1.2's `fast-expt`, the book's exactness assumptions | `Rem` exists (sign of dividend), `div_euclid`/`rem_euclid` exist; no `BigInt`/`Rational`; overflow **traps** (measured: `21!` aborts with "integer multiplication overflow") | **Add a std `Rational` (i64/i64, reduced) and `BigInt` only if the book's exercises need exact large integers.** Rationals are ~100 lines over `i64` and make §2.1.1 exact; overflow trapping is a feature for teaching, not a gap. |
| G8 | No reader/printer for the book's `(…)` syntax | std | §2.2's list syntax, §4.1's `read`/`eval` | absent; `std/encoding` has JSON and TOML, not s-expressions | **Add `std/s-expr` (read + print over `Value`) if §4's `read`/`eval` loop is wanted.** ~200 lines; it is the one library component with no analogue in std today. Optional for chapters 1–3. |
| G9 | Display of an interpreted `Value` | std | every REPL exercise | `impl(Value, Display(fmt : …))` ran (`Val.Num(42)` printed `42`) | **Nothing to add.** |
| G10 | No REPL / no `yo run <file>` | tooling | the SICP "type an expression, see its value" loop | `yo` has `compile`, `check`, `test`, `fmt`, `doc`, `fix`, `build`; no `run` and no REPL (checked: `src/main.yo`'s subcommand table) | **Not a language feature; a read-eval-print loop is ~150 lines in the book's own binary.** A `yo run` would be widely useful, but it is a CLI addition, not a SICP blocker. |
| G11 | `Rc` cycles leak | language (documented) | §3.3.2, §5.5 | documented `SHARED_OWNERSHIP.md:238` | **Nothing to add.** Teach `Weak` as the answer; that is the Rust-aligned lesson the book's Scheme predates. |
| G12 | Deep non-tail recursion is bounded by the C stack | runtime | some exercises (a 1M-deep `deep(n)` ran at `-O2`; a 60,000,000-deep tail loop did not at `-O0`, or at `-O2` with a drop pending) | measured: 1,000,000-deep non-tail recursion succeeded; the tail case is G3 | **Nothing to add.** The bound is the C stack, which matches the documented model; the tail case is G3. |

Two more findings are **bugs found by the audit, not language gaps**, and are
filed:

- `recur` in a capturing closure emits a call with no closure context —
  `issues/fixed/2026-12-03-recur-in-a-capturing-closure-emits-a-call-missing-its-closure-context.md` (S2, fixed in v0.2.84). It blocked §1.2's iterative processes written with `recur` inside a closure.
- A local `fn` definition silently reads a shadowed module-level name, and is a bare E0401 otherwise — the G1 issue above (S2, fixed by E0408). Not a blocker: the book spells internal definitions as closures. The blocker for §1.1.7 in the closure spelling is the `recur` bug above.

Two things the audit could not classify, and asks rather than files:

- **Q1. `Rc(Dyn(Fn(…)))` inside a `Self`-recursive enum is a spelling
  minefield.** The three spellings the audit tried behaved differently:
  `Value.Prim(call : dyn(Rc.new(f)))` (worked), `Value.Prim(call :
  Rc(Dyn(Fn(args : &ArrayList(Value)) -> Value)).new(dyn(Rc.new(f))))` with the
  field written using `Value` rather than `Self` (failed, E0601 naming a deref
  that does not exist), and a `Proc :: Rc(Dyn(Fn(…)))` alias declared *before*
  its `Value` (failed, "cyclic definition" — the alias cannot name `Value`
  before `Value` exists). What is missing is guidance: the working spelling is
  the shortest one, and the failure messages point at a deref instead of at
  the field's `Self`. Recommendation: document "a callable field is
  `Rc(Dyn(Fn(…)))` written with `Self`, constructed with `dyn(Rc.new(f))`"
  in `docs/en-US/TRAIT_OBJECTS.md`, and file the misleading `E0601` as an S3
  diagnostic defect. 
- **Q2. Is `Rc`'s `==` payload equality the intended reading of SICP's `eq?`?**
  `==` on `Rc` compares payloads (`std/prelude.yo:10047`); `Weak`/`ArcWeak`
  have `ptr_eq`. Rust's `Rc<T>: PartialEq` is also payload equality, so Yo
  matches Rust; the plan just records that `eq?` is `Rc::ptr_eq`, not `==`, and
  that adding it is G2.

## 5. Tail calls: the one structural decision

SICP is not a book about loops. It is a book about **processes**, and its
central claim is that a recursive *procedure* can describe an iterative
*process* — a claim it demonstrates by running `(define (count-up i n) (if (>=
i n) i (count-up (+ i 1) n)))` in constant space. That demonstration is the
spine of Chapter 5 (the explicit-control evaluator's `ev-sequence` says "the
last expression is evaluated in tail context, so its value is the value of the
sequence" and jumps) and of the book's contrast between recursion and
iteration.

Yo today does not guarantee that procedure runs in constant space. The
2026-12-03 text of this section said: "a `count_up` written with `recur` to
60,000,000 aborts with rc=138 at both `-O0` and `-O2`". That was not re-run for
the drop-free shape, and **VERDICTS-108 (#2402) re-measured it on develop
2026-12-11** (gcc 14.3, clang 21.1; probes outside the repository):

| Shape | `--optimize 0` | `--optimize 2` |
| --- | --- | --- |
| drop-free tail `recur` (also by name, and inside an anonymous `fn`), 60,000,000 deep | exit 139 (stack exhaustion) | correct under both compilers: the C compiler turns the sibling call into a jump |
| the same with a `String` local and a moved `String` parameter in scope | exit 139 | exit 139 under both: the drop runs after the call, so it is not a tail call in C |

138 is SIGBUS on macOS, so the old figure was likely another platform's. The
same function to 1,000,000 returns correctly in every row, so the limit is the
C stack and not a guard. `docs/en-US/FUNCTIONS.md` states the rule deliberately:
"Yo guarantees no tail-call elimination for `recur` or for any call".

The book is still writable: every iterative process can be written as a
`while` loop, and the audit did so for `take` over an infinite stream. What is
lost is the *pedagogy* — a reader who writes the book's `count-up` verbatim gets
a crash, and the book's argument "recursion can be iteration" becomes "write
`while`".

**Ruling (VERDICTS-108, 2026-12-11): not as proposed below, and not in 0.3.**
Making a tail `recur` silently a jump gives one spelling two behaviours by
position, and with a drop pending it must either fall back silently to a call or
drop before the jump, which changes the observable drop order against an
ordinary call. A guarantee needs an error where it cannot be kept, and an error
needs a form that asks for the guarantee: Rust's explicit `become`
(`KOTLIN_ADOPTION_CANDIDATES.md`'s `tailrec` row already says so). It is
additive, so nothing has to be settled before the freeze. **Reopen** only if the
SICP port is taken up (or a program in `src/`, `std/` or an example repo
overflows on a tail self-call at `--optimize 2`), and then as an explicit form:
an error in non-tail position and where a drop is pending, `io.async` lambdas
excluded in the first cut. A constant-stack loop is `while`. The paragraph below
is the original recommendation, kept as the reopened design's starting point.

**Original recommendation (2026-12-03): a `recur`-only tail jump in codegen, not general TCO.** `recur`
is already the language's marker for "call the enclosing function"; the
evaluator knows the call is a self-call and the callee's frame layout, so a
`recur` in tail position can emit a `goto` to the function's entry label with
the arguments assigned to the parameter slots (Rust's `become`-less shape, which
rustc reaches through MIR's tail-call and which Go and Kotlin do for
self-calls). That keeps the documented rule for ordinary calls, keeps
`FUNCTIONS.md`'s sentence true with one clause added ("a `recur` in tail
position is a jump"), and is a codegen change in
`src/codegen/exprs/recur.yo` plus a liveness check for the parameter
assignment order. It is **not** on the roadmap; the plan recommends it as its
own line item in the generators lantern if the SICP port is taken up, and does
not propose landing it for the book alone.

If the answer is "no tail jumps", the book's Chapter 1 and Chapter 5 text must
be rewritten for Yo, not translated. That is a legitimate choice — it is what
the Python and JavaScript editions of SICP do for `amb` and for tail calls —
but it changes what kind of book it is.

## 6. What a Yo edition of SICP would look like

Not a translation of the Scheme text, for the same reason the Python and JS
editions are not: a text whose every example reads badly in the target language
teaches the target language badly. The audit's proposal:

- **The text's structure is kept**: chapter and section numbers, the exercises,
  the "processes vs. procedures" framing.
- **Every Scheme construct maps to one documented Yo spelling**, and the
  mapping is a table in the book's front matter:

  | SICP (Scheme) | Yo |
  | --- | --- |
  | `(define (f x) …)` at top level | `f :: (fn(x : T) -> R)(…)` |
  | internal `(define (g x) …)` | `g := Impl(Fn(x : T) -> R)(body)` (a closure; it captures), or `g :: (fn(x : T, k : K) -> R)(body)` taking the frame's values as parameters; mutually recursive helpers declare first, assign after |
  | `(lambda (x) …)` | `({ caps }(x : T) => …)` |
  | `(set! x v)` on a captured variable | `cell.*.replace(v)` where `cell : Rc(RefCell(T))`, or `.with_mut` |
  | `(cons a b)` | `Pair(a : Rc.new(a), b : Rc.new(b))` over an enum, or `Rc(RefCell(…))` for mutation |
  | `(eq? a b)` | `Rc.ptr_eq(&a, &b)` (G2) / `Weak.ptr_eq` today |
  | `(delay e)` / `(force p)` | the §3.4 `Delay` struct over `Rc(RefCell(Option(T)))` + `Box(Dyn(Fn))`; a `gen` after GENERATORS lands |
  | `cons-stream` / `stream-cdr` | the §3.5 thunk node; a `gen` after GENERATORS lands |
  | `(define (loop i) (if … (loop (+ i 1))))` | `while`, or `recur` after G3 |
  | `(amb …)` | an explicit search loop (§4.3) — G4 |
  | `call/cc` | not expressible — G4, stated as a non-goal |
  | `(read)` / `(eval e env)` | `std/s-expr` reader + the §4 evaluator — G8 |

- **The chapter-4 evaluator is the book's centrepiece and it runs today.** The
  audit's ~200-line evaluator is the proof: a `Value` enum with
  `Num`/`Sym`/`Bool`/`Nil`/`Cons`/`Prim`/`Closure`, frames as
  `ArrayList(Rc(RefCell(HashMap(String, Value))))`, `eval` and `apply`
  mutually recursive module-level functions. A chapter-4 chapter in Yo would
  present *that*, then add `define`, `set!`, `begin`, `cond`, and the analysis
  pass, exactly as the book does.
- **The book's `Value` should hold procedures as data, not as host closures.**
  The audit's evaluator holds a primitive as `Rc(Dyn(Fn(&ArrayList(Value)) ->
  Value))`, which works and is short; the book's §4.1.4 (data abstraction of
  the evaluator) argues for `Primitive(name)` + a dispatch table, and that
  version has no host closures in `Value` at all (the audit's §2.5 spike ran
  it). The edition should present the host-closure version first (it is
  shorter) and the data version at §4.1.4, which is a better lesson than either
  alone.

## 7. What this would cost

Rough, in the tree's own units. The audit did not build the book; these are
estimates from what the probes needed.

| Work | Estimate | Why |
| --- | --- | --- |
| G1 (E0408, the diagnostic) | 1–2 days + tests, low to moderate risk | a definition-site environment on the function-body context, one check on name resolution and on the assignment path, the explain entry in two languages, a cli-case; no accepted program changes unless it has the shadowing shape |
| G2 (`Rc::ptr_eq`, `Arc::ptr_eq`) | hours | one wrapper each, beside `Weak::ptr_eq` |
| G3 (`recur` tail jump) | 3–5 days | codegen for the jump, the parameter-assignment order, a liveness pass, and a `-O0`/`-O2` differential test; the largest of the three |
| G7 (`Rational`) | 1 day | `i64`/`i64`, reduced, `gcd`; `BigInt` is its own week if required |
| G8 (`std-s-expr`) | 2 days | read + print over `Value`; the only genuinely new library |
| The book itself | months | ~150 programs and ~600 exercises; the audit's evaluator is one chapter's core |

None of G1, G2, G7, G8 is on [`../ROADMAP.md`](../ROADMAP.md), and G3 is not
either. The roadmap's v0.2.83–v0.3.0 lane is errors-as-values, allocation-free
async, generators, coroutines and verification; a SICP port is a
**documentation-plus-teaching project that would consume** those features, not
a roadmap item. Section 8 says what the plan recommends if it is taken up.

## 8. Recommendation

1. **Do not schedule a SICP port as language work.** The audit establishes that
   Yo expresses the book's programs; the port is a writing project.
2. **Land G2 (`Rc::ptr_eq`) and G1's diagnostic (E0408) now if the book is meant
   to be written this cycle**, because both change what the book's examples look
   like, and neither is large. G1 is a real defect regardless of the book: an
   invalid program is accepted and reads the wrong variable. (G1's E0408 has
   landed.)
3. **Treat G3 (tail calls) as its own decision, not as part of the book.** If
   the maintainer wants the book to demonstrate iterative processes the way the
   Scheme text does, a `recur`-only tail jump is the cheapest answer and the
   plan recommends it; if not, the edition says so in its front matter, as the
   Python and JS editions do.
4. **Write the chapter-4 interpreter first.** It is the book's centrepiece, it
   runs today, and it is the best test of whether the book's voice survives
   translation.
5. **Assume GENERATORS and COROUTINES for §3.5 and not for §4.3.** Generators
   shorten streams; they do not add the continuation §4.3's `amb` needs.
6. **File the two bugs and answer the three questions** (G1 and the `recur`
   bug are filed; Q1–Q2 are this doc's own asks).

## 9. What this audit changed in the tree

- Four issue docs with `issues/repros/` files. S2:
  `issues/fixed/2026-12-03-recur-in-a-capturing-closure-emits-a-call-missing-its-closure-context.md`,
  `issues/fixed/2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.md`
  (the G1 issue; its design ruling is E0408) and
  `issues/fixed/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.md`. S3:
  `issues/2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md`.
- This doc, and its line in [`../ROADMAP.md`](../ROADMAP.md)'s backlog table.

Nothing else. No `std/` or `src/` change is in this PR.
