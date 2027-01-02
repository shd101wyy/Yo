# Values and ownership

**Status: REFERENCE, authoritative.** This is Yo's ownership and borrowing design as the compiler implements it. Each
rule carries its decision id: `decision N` (1–50) or `A1`–`A6` (async). The ids are frozen: an id is never renumbered or
reused, and a superseded id stays in the index (§10) with the id that replaced it. Ids are cited across `src/`, `std/`,
`tests/` and the diagnostics.

- **The user guide** is `docs/en-US/OWNERSHIP_AND_BORROWING.md` (and its `zh-CN` twin). This file is the design record
  behind it.
- **Rationale** for a ruling is in `plans/verdicts/VERDICTS-N*.md`, cited here as `(VERDICTS-N)`. A rule stated here
  needs no verdict to be read.
- **History** (the phases V0–V5, the PR log, the as-built notes, the migration recipes) is in
  [`archive/VALUES_BY_DEFAULT.md`](../archive/VALUES_BY_DEFAULT.md). The numbers and statuses there are frozen at
  their writing dates.
- **The origin calculus** (O1–O10: origin kinds, elision, substitution, the `Escapable` bound) is in
  [`backlog/REFERENCES_AND_ORIGINS.md`](../backlog/REFERENCES_AND_ORIGINS.md). The borrow checker's architecture and
  its parity items are in [`backlog/BORROW_CHECKER_COMPLETENESS.md`](../backlog/BORROW_CHECKER_COMPLETENESS.md).
  Allocator placement is in [`ALLOCATOR_PLACEMENT.md`](ALLOCATOR_PLACEMENT.md), and the `unsafe(...)` gate in
  [`MEMORY_SAFETY.md`](MEMORY_SAFETY.md).

## 1. The model

Every declared type is a value. A value that owns a buffer (`String`, a collection, a `Box`) has exactly one owner. Its
buffer is a plain allocation with no reference count, a copy of it is explicit and eager (`x.clone()`), and the value's
last use moves it. Sharing exists only where `Rc(T)` or `Arc(T)` is spelled, and those two count their handles in their
own `Clone` and `Drop` impls. The compiler counts nothing. (Rationale: VERDICTS-70.)

There are three kinds of type:

| Kind | Which types | A copy is |
| --- | --- | --- |
| **implicitly copyable** | a type that implements `Copy` (decision 36): the integers, floats, `bool`, `char`, `unit`, raw pointers, shared references `&T`, `fn` pointers; a named type that opts in with `derive(T, Copy, Clone)`; a tuple, array, anonymous record or closure whose parts are all `Copy` | a bitwise copy |
| **explicit-copy** | implements `Clone` but not `Copy`: `String`, the collections, `Box(T)` with a `Clone` payload, `Rc(T)`/`Arc(T)` handles (decision 17), and any type containing one | an error unless it is the last use (then a move); a copy is `x.clone()` |
| **move-only** | implements neither `Copy` nor `Clone` (decisions 2, 36) | an error unless it is the last use (then a move) |

- **Names** (decision 1): `Box(T)` is a uniquely owned heap cell, `Rc(T)` a single-thread shared cell, `Arc(T)` an
  atomically counted shared cell.
- **`Copy` is a trait** (decision 36). A named type copies implicitly only if it implements `Copy`, and `Copy` requires
  `Clone`. A generic body states the requirement as `where(T <: Copy)`. Anonymous composites are `Copy` when their parts
  are.
- **A type with drop glue is never `Copy`** (VERDICTS-70): a type that implements `Drop`, or has a field whose type has
  drop glue, cannot implement `Copy`. Copyability is "no drop glue", never a structural guess.
- **Implicit copies exist only for the first kind** (decision 16). An owning value's copy is always spelled.
- **Explicit copies are `Clone`** (decision 3). A type with no meaningful copy (a `Receiver`, a `File`) implements
  neither trait and is move-only; one whose copy means "another handle to the same thing" (a `Sender`) implements
  `Clone`.
- **Copying an `Rc` or `Arc` handle is `.clone()`** (decision 17): a new handle is a new owner, so sharing is visible
  where it is created.

## 2. Moves, copies and drops

### Moves

- **The move points** are `y := x`, passing `x` by value, storing `x` in a field, element or capture, and returning it.
  At each one, a value that is not `Copy` moves.
- **A use after a move is E0901**; a value moved on some paths and used after the join is E0907. The note names
  `x.clone()` for an explicit-copy type, and `Rc`/`Arc`/`&mut` for a move-only one. "Last use" is the move checker's
  verdict, not a liveness analysis: the copy point moves, and a later use is the error.
- **No partial moves** (decision 19). A field of a non-`Copy` type cannot be moved out of a value that stays alive. The
  spellings are `x.field.clone()`, a whole-value destructuring (`{ a, b } := x`, which consumes `x`), and `std/mem`'s
  `take(&mut x.field)` (leaves `Default`) and `replace(&mut x.field, v)`.
- **A `match` takes its scrutinee by value, as a parameter does** (decision 26). An owned scrutinee is consumed, and
  the selected arm's bindings own their parts. `match(&x, …)` and `match(&mut x, …)` borrow `x`, and the bindings are
  `&` or `&mut` places. A scrutinee that is itself a `&`/`&mut` binding is matched through it. A `Copy` scrutinee is
  copied.

### Drops

- **The drop schedule.** A value is dropped once, where its owner's life ends: at the end of its scope, on an early exit
  (`return`, `break`, `continue`, an `unwind`), when a place's old value is overwritten by `=`, and on the paths of a
  branch that did not move it. A moved-out value is not dropped by its old owner.
- **Drop glue** is derived from a type's fields: `Drop.drop(&mut self)` runs first, if the type implements `Drop`, and
  then each field's glue. A value with no drop glue costs nothing at its drop point.
  `MaybeUninit(T)` has none, whatever `T` holds: its slot may never have been written, and `assume_init` alone gives
  the value an owner.
- **`Drop`** (decision 45) is Rust's `Drop`. Its method takes `self : &mut Self`, so a destructor may take a field out
  or reset it, and the field drops that follow read what it left. A `Drop` value type is move-only.
  - A value of a type with a `Drop` impl is never taken apart: a destructuring or a consuming `match` that would move a
    part out is E0901 (Rust's E0509), at any depth of the pattern. An arm that binds no part drops the value when it is
    entered; one that copies parts out drops it at the arm's end.
  - A destructor runs automatically, exactly once. An explicit call (`x.drop()`, `T.drop(&x)`, `(T <: Drop).drop(&x)`)
    is E0915.
  - `drop(x)` (the prelude's, Rust's `mem::drop`) moves `x` in and ends it early. A later use of `x` is E0901.
  - A resource that must be released while other references live gets an inherent method (`TcpStream.close_sync()`),
    and its `Drop` delegates to it.
- **An `Rc`/`Arc` cell is freed by its last strong handle** (decision 48), and its payload's drop glue runs there and
  nowhere else. A cycle of strong handles leaks. A back edge is `Weak(T)` (or `ArcWeak(T)`), which does not keep the
  payload alive.

- **Destroying a value early.** Safe code writes `drop(x)`. An unsafe-capable file that owns a value through a raw
  pointer destroys it in place with `unsafe(drop_in_place(p))` (Rust's `ptr::drop_in_place`): the value's drop glue
  runs and the slot keeps dead bytes. No source text can spell the compiler's own drop (§9).
- **`Rc` and `Arc` release their count in their `Drop` impls**, and `Rc.from_raw(p)`/`Arc.from_raw(p)` take over one
  strong count of a live cell, as in Rust. A cell handle (`Rc`, `Arc`, or a newtype over a cell with a `Drop` impl) is
  the one exception to "a `Drop` value type is move-only": it stays a counted handle, explicit-copy through `Clone`
  (decision 17).

## 3. Bindings, parameters and calls

### Bindings

- **Every binding is immutable unless its name is wrapped in `mut(...)`** (decision 47). The marker gates reassignment
  (`x = v`), `&mut` lends (`&mut x`, `&mut x.f`, `&mut x(i)`), `&mut self` method calls (`xs.push(v)`), and field and
  element writes. A write to an unmarked binding is E0917.

  ```yo ignore
  x := 0;                            // immutable
  mut(x) := 0;                       // mutable
  x :: 12;                           // a constant
  comptime(mut(x)) := 12;            // a mutable comptime variable
  (thread_local(mut(st)) : State) = State.seed();
  { a, mut(b) } := pair;             // per name in a destructuring
  ```

- **Lifetime comes from where a binding is declared, as in Zig** (decision 47). There is no `static` keyword: a
  module-level `x := v` is a global, `mut(x) := v` a mutable global, `thread_local(mut(x)) := v` a thread-local.
- **Globals and lending.** An unmarked module-level binding is never written after its initializer, so it may be lent
  anywhere. Lending a `mut(G)` binding, or a place under it, to a call is E0916.

### Parameters

- **Parameters are by value by default, and a borrow is spelled in the type** (decision 30). A parameter's C
  representation is readable from its Yo signature:

  | Yo | Meaning | C |
  | --- | --- | --- |
  | `x : T` | by value: a copy for a `Copy` type, a move otherwise | `T x` |
  | `x : &T` | shared borrow | `T x` (a copy of the caller's value); `const T* x` for the exceptions below |
  | `x : &mut T` | exclusive borrow | `T* x` |
  | an `extern` C parameter | exactly the declared C type | as declared |

  A `&T` is passed by copy unless an address must reach the caller's storage. It is passed as the caller's address
  when `T` holds an `UnsafeCell` in its own storage (inline, not behind a `Box`; decision
  `REFERENCES_AND_ORIGINS.unsafe-cell`), when the pointee is unsized (`&[T]`, `&str`, a `Box` of an unsized payload),
  when the function's result may point into its parameters (a projection), when another parameter may store a
  reference, and when the slot spells its origin (`&(T, q)`, `&(T, static)`): a closure's state, or what a `Dyn` hides,
  may keep it, and the signature does not show that. A `&Dyn(Trait)` takes its fat pair by value
  (`fn_param_is_ptr_borrow`, `src/types/utils.yo`). A function value and a `Dyn`'s slot take every other `&T` by pointer,
  since an origin is no part of their type (`fn_value_param_is_ptr`). Both choices give one result because of a rule of the language: while a
  function that was given a `&T` runs, nobody writes that place by another way, except what lies in an `UnsafeCell`.
  Safe code cannot (E0910, E0911, E0916), and `unsafe(...)` promises it (`VALUES_AND_OWNERSHIP.shared-place-not-written`). A generic `x : &T` is decided at the type `T` binds. The checker's
  rules read the Yo slot alone, never this choice.
  Receivers are written the same way: `self : &Self`, `self : &mut Self`, and a plain `self` that consumes. There is
  no separate consuming mode: `x : T` is it, and the deleted `sink(x) : T` is E0009
  (`VALUES_AND_OWNERSHIP.30-sink-deleted`; `yo fix <path> --sink` rewrites it).
- **`&T` and `&mut T` are the one spelling of a borrow, in every slot** (decision 42): parameters, closure parameters,
  receivers, projection results (`-> &T`), fields and payloads (`f : &T`, `Option(&T)`), local borrows (`y := &place`),
  re-points (`cur = &mut place`), capture lists (`{ y : &y }`) and the borrowed loop (`for(&mut xs, x => …)`). The
  older mode words (`imm(x)`, `mut(x) : T` as a mode, `inout(x)`) and the `ref(...)`/`atomic(...)` declaration forms are
  E0009.

### Calls

- **A borrow is marked at the call site too** (decision 33): `f(&x)` lends `x` to a `&T` parameter, `f(&mut x)` to a
  `&mut T` one, and a bare `f(x)` passes by value. A mismatch is E0914. `&x` at a call site is only the borrow marker; a
  raw pointer is `addr_of(x)`. A temporary needs no marker (`show(make_name())`).
- **Receivers are borrowed automatically** (decision 33, kept by VERDICTS-75): `xs.push(v)` lends `&mut xs` and
  `s.len()` lends `&s`, as the method's `self` slot declares. A method of the exact receiver type is chosen before an
  auto-borrowed candidate.
- **`clone` takes one reference off** (VERDICTS-122, beside decision 33): `r.clone()` with `r : &T` is `T`'s `clone`
  and returns a `T`: the reference is the method's `&Self` argument as written, `r.*.clone()` short. A reference itself
  is copied by naming it, `q := r`; a `T` that is not `Clone` is E0610, never the copy of the reference. A `&&T` gives a
  `&T` and a `&mut T` a `T`; an unsized referent (`&str`) gives the view. In a generic body a receiver whose type is a
  type parameter `F` resolves a method at `Self = F` before the probe reads through `F`'s instantiation, so a bound's
  method is `F`'s own at every instantiation, `F = &U` included: `v.clone()` with `v : F` at `F = &U` is the `&U` copy,
  and `v.m()` calls `impl(&U, Tr)`'s `m`, never `impl(U, Tr)`'s (`tests/impl-ref.test.yo`). The receiver is lent as
  written at every instantiation: `x.v.m()`, `t.0.m()`, `xs(i).m()` and `(&x.v).m()` lend that place's own storage at
  `F = &U` as they do at a value type, and a call result lends a hidden statement local (VERDICTS-127).
- **Call arguments are exclusive** (decision 28). Two places overlap when one is a prefix of the other; index and
  projection places on one root overlap conservatively. A `&mut` argument may not overlap any other argument, the
  receiver included, and a value that carries a `&mut` borrow (a `&mut`-capturing closure, a borrowing future) counts as
  a `&mut` argument over every place it captures (decision 38 B). A violation is E0910. The lend is judged by what the
  argument does, not by its spelling: a `&mut` reference handed on bare (`count(x)`, `.Some(x)`), a call's result by its
  signature (`(fn(x : &mut P) -> &mut T)` lends all of `x`) and a block's `y := &mut place` count as a written `&mut`,
  whatever the later argument returns (v0.2.92; until then only the marker and a `&mut self` receiver counted).
- **An operator's trait spells its operands' mode once** (decision 34). Comparisons (`Eq`, `Ord` and their `Comptime*`
  twins) borrow both operands, so `a == b` keeps them. Arithmetic, bitwise and unary operators (`Add`, `Sub`, `Mul`,
  `Div`, `Rem`, `BitAnd`, `BitOr`, `BitXor`, `Shl`, `Shr`, `Neg`, `LogicalNot`, `BitNot`) take their operands by value, as
  Rust's do: a `Copy` operand is copied and any other moves. There is no marker at the operator.
- **Collection element access is by place** (decision 20). `xs(i)` reads through the element in read position and is a
  writable place on the left of `=`. A by-value read of a non-`Copy` element is `xs(i).clone()`, or a consuming
  operation (`take(i)`, `swap(i, j)`, `pop()`, `drain`).

## 4. References and origins

- **`&T` and `&mut T` are types** (decision 43), parameterized by an origin: `&(T, p)` and `&mut(T, p)`, where `p` is a
  named set of places (`generic(p : Origin)`). A reference, and any type containing one, stands where its origin's
  places are in scope: in a local, a parameter, a result, a struct field, a tuple, an `Option` payload, a unique `Box`
  (`Box(&T)` carries exactly `T`'s origins: REFERENCES_AND_ORIGINS decision `N2d-box`, v0.2.91), an `ArrayList`
  element (decision `N2c-arraylist`, v0.2.91), a cell payload (`RefCell(&T)`, `UnsafeCell(&T)`: its origin is
  invariant, decision `N2d-cell`, v0.2.91). A reference as another collection's element or a counted handle's payload
  (`HashMap(K, &V)`, `Deque(&T)`, `Rc(&T)`), and a `&mut` under a cell, is E0909 today; that is open parity work
  (BORROW_CHECKER_COMPLETENESS). Origins are explicit in signatures and type declarations and elided only to
  defaults the checker verifies. There are no region lifetimes. The calculus is REFERENCES_AND_ORIGINS O1–O10.
- **The value of an assignment holds no loan.** `prev := (h = v)` is the old value of `h`; when its type can hold a
  borrow, reading it is E0923, since the store has already replaced `h`'s loans. `replace(&mut h, v)` keeps the old
  value with what it borrows.
- **The freeze model.** While a `&` reference is live, its places are neither written nor moved; while a `&mut` is live,
  they are not accessed except through it. A conflict with a local borrow is E0911; a reference that would outlive its
  places is E0912 (a local) or E0909 (a returned or stored one); an origin that does not cover what flows into it is
  E0923.
- **Local borrows** (decision 18): `y := &place` and `y := &mut place`, or `(y : &T) = &place` with an annotation.
  Exclusivity is by place: `a := &mut s.left; b := &mut s.right` is accepted, because sibling fields do not overlap.
  A borrow of a mutable module-level place may not be live across a call or an `await`. One through an `Rc` or `Arc`
  may (2026-12-26): it freezes its handle, so no handle to that payload is alone, and a payload is written only
  through one that is. The decision first banned it across an `await`, when a payload could be written through any
  handle.
  The loan-facts pass has this rule. Until it decides (step B4) the shipped checker still refuses a borrow through a
  cell across an `await`, and one of any module-level place across a call (E0911); the user docs change with B4.
- **A lend of a place of reference type is a reference to the reference** (BORROW_CHECKER_COMPLETENESS §7 P3,
  extended to every place 2026-12-09). `&r`, `&h.r`, `&t.0` and `&p.*` lend that place itself when its type is
  `&T`, a `&&T` (`&mut` likewise a `&mut &T`); the referent is `&h.r.*`, and nothing coerces `&&T` to `&T`. So a
  generic `&T` result at `T := &U` is a `&&U`: `ArrayList(&str).get(i)` is `Option(&&str)`. This supersedes the
  reading of a lend of a reference field as a lend of its referent (decision 43 step 2, N1e-2).
  Its origin is that place (or the statement's temporary) in the lend's mode, beside what the place holds, and no
  store, join or return reads the place as what it holds: `o = .Some(&r)` freezes `r` and cannot outlive it
  (VERDICTS-127 rule O). `x.*` on a `&&T` is the inner reference, with the inner origin alone.
- **A reference binding is a value** (VERDICTS-76). `a := m` with `m : &mut T` moves `m` into `a`: a later use of `m`
  is E0901, and `a` inherits `m`'s loan. A reborrow is spelled `a := &mut m.*`. A shared reference is `Copy`.
- **Re-pointing** (decision 25): `cur = &place` and `cur = &mut place` re-point a `mut(cur)` reference binding to any
  place of the pointee type. The binding's loans are the join over its reaching definitions, so both the old and the new
  target stay frozen where either may be live. This is the cursor walk over a linked structure. The left side decides
  (R-ASSIGN): `r = e` stores a reference into `r`, and `e` is any reference expression (a lend, a reference binding, a
  call that returns one, a `cond` or `match` of those); `r.* = e` stores a value into what `r` refers to. Neither is
  ever read as the other (VERDICTS-117). A value `e` is E0926, and `r = e` has the verdict and the loans of
  `t := e; r = t;` for a fresh `t`. Admitted: a lend, a reference binding, a call returning a reference, a result
  chain of those (BORROW_CHECKER_COMPLETENESS P1b-1a), and any other expression of reference type: a binding that holds
  a reference value (`t := ident(&y)`), a generic call's result, a reference field's read `h.r` (P1b-1b). A reference
  field read bare in a `:=` initializer copies the reference (`a := h.r`, as `(a : &T) = h.r` does).
- **Projections** (decision 24): a function whose result is `&T` is a read projection and one whose result is `&mut T` a
  mutable projection. The result is a reference value: a receiver, an argument, an operand, the left of `=`, a `for`
  source, bindable to a local, and returnable under the origin return rule. While a `&mut` projection is live, its base
  is exclusively borrowed. As a component of a tuple, array or record literal that no type declares, or as an
  argument for a by-value type parameter that nothing has solved yet, a bare call with a sized referent is E0926: the copy is `f(&x).*` or `f(&x).clone()`, and the reference is bound first or held by a
  declared type (VERDICTS-132). It becomes the reference itself once step B3 of VERDICTS-130 has met its gate.
- **`.` reads through references, and `.*` is the only dereference** (VERDICTS-73, VERDICTS-75):
  - `r.x`, `r.m()` and `r(i)` read through a `&`/`&mut` reference `r`: a reference has no members of its own.
  - `.` never forwards through an owner or a handle: a payload member read with `.` alone is E0623. A payload member
    of `b : Box(P)` is `b.*.x`; of `r : Rc(P)`, `r.*.m()`. A member of the handle itself is the handle's:
    `r.clone()` is `Rc.clone(&r)`, and the payload's is `r.*.clone()`.
  - `x.*` on a type with a `Deref` impl is the place its `deref` projection yields; a write through it uses `DerefMut`.
  - A whole-value read of a reference in value position is spelled `r.*` (E0926 names it).
- **Iteration** (decision 39): `for(&xs, x => …)` walks a container by shared borrow and `for(&mut xs, x => …)` by
  exclusive borrow; the element's mode follows the sigil on the source, and each element is re-derived through the
  place. A borrowing iterator carries its source's origin (`iter : fn(self : &Self) -> ArrayListIter(T, self)`,
  `iter_mut` likewise), so the source is frozen while the iterator lives (E0911). `into_iter(self)` consumes the
  source, and `indices()` yields positions with no borrow.
- **No `Pin`** (decision 40). Heap storage never relocates: a `Box`/`Rc`/`Arc` cell, a `String` or collection buffer
  and a started state machine keep their address from allocation to free, and moving their owner moves the pointer. An
  inline value (a struct, enum, tuple or array in a local, field or element) is relocated by a move, which no live
  reference can observe because a moved-from place has no live loans.
- **The borrow checker's architecture** (decision 50). Every expression of an origin-carrying type has one origin
  (`ExprInfo.origin`), and five functions (`origin_of`, `bind`, `access`, `lend_through`, `return_check`) are the only
  registrar, checker, substitution and return points. Rust-parity expressiveness is the goal, not yet the state: the
  origins corpus's `target` set records the rows still missing, and BORROW_CHECKER_COMPLETENESS lists them.

## 5. Owners and sharing

| Wrapper | Meaning | A copy | Threads |
| --- | --- | --- | --- |
| `Box(T)` | uniquely owned heap cell, no count; recursion and stable addresses | `b.clone()`, deep | as `T` |
| `Rc(T)` | shared, one thread; the payload is read-only through the handle | `r.clone()`: a new handle | neither `Send` nor `Sync` |
| `Arc(T)` | shared across threads, atomically counted; the payload is read-only through the handle | `a.clone()` | `Send` and `Sync` when `T <: (Send, Sync)` |
| `Weak(T)`, `ArcWeak(T)` | a non-owning back edge to an `Rc`/`Arc` cell; `upgrade()` yields an `Option` of a strong handle | `w.clone()` | as the strong handle |

- **`Rc(T)` is Rust's `Rc`** (decision 46), and `Arc(T)` mirrors it (decision 5). A write through a handle (an
  assignment to `h.*` or a place under it, a `&mut` lend whose place crosses the deref, a `&mut` capture of such a place)
  is E0919. Mutation goes through Rust's doors: `RefCell(T)` inside the cell (`Rc(RefCell(T))`), `Mutex(T)` or atomics
  inside an `Arc`, `Rc.get_mut(&mut h)` (`.Some` only while the count is 1), `Rc.make_mut(&mut h)` (clones the payload
  into a fresh cell when shared; `T <: Clone`) and `Rc.try_unwrap(h)`.
- **Reads through an `Arc`** are a borrowed place of the payload (decision 5); sharing it across threads needs
  `T <: Sync`.
- **The counts are read with `Rc.strong_count(&h)` and `Arc.strong_count(&h)`.** A value has no count.
- **No cycle collector** (decision 48). An `Rc`/`Arc` cell is freed by its last strong handle; a cycle of strong handles
  leaks; back edges are `Weak`/`ArcWeak`. `Arc` has no acyclicity bound. `Acyclic` remains as a derived marker (no
  strong cycle is reachable from `T`; a `Weak` edge does not count): it is never implemented by hand, `impl(T, !Acyclic)`
  opts a type out, and an API may bound on it, though nothing in std does.
- **`RefCell(T)` is the one spelling of the dynamic exclusivity check** (decision 41); outside it the check is static.
  It holds the borrow marks and exposes closures (`with`, `with_mut`, `replace_with`), never a guard value. It is `Send` iff `T <: Send` and never `Sync`.
  The marks and the value lie in the cell's own storage (`refcell-inline`), so a cell allocates nothing, and a struct that
  contains itself needs a `Box` or an `Rc` on the way.
- **`std/sync` types are move-only values shared as `Arc(...)`** (VERDICTS-70): a `Mutex(T)`, `RwLock(T)`, a latch or
  an atomic is a value, and tasks or threads share it as `Arc(Mutex(T))`. The channel endpoints are handles over an
  `Arc`: a `Sender` implements `Clone`, a `Receiver` does not.
- **A pattern spells the wrapper it looks through** (decision 31). A `Box(Expr)` scrutinee does not match `Expr`
  patterns implicitly: `Box(p)` matches a `Box`'s payload against `p`, and `Rc(p)` and `Arc(p)` do the same for their
  cells. Bindings inside `Rc(p)`/`Arc(p)` borrow, because other handles may share the cell; bindings inside `Box(p)`
  follow the scrutinee's mode.
- **`Deref` on owners** (VERDICTS-63). `Deref` declares the projection `deref : fn(self : &Self) -> &Self.Target`, and
  `DerefMut` its write half. The cells (`Box`, `Rc`, `Arc`) implement it in the prelude; an owner such as
  `ArrayList(T)` (target `[T]`) or `String` (target `str`) implements it with an unsized `Target`. Outside the prelude,
  a `Deref` impl whose `Target` is sized is E0622.
- **An explicit `clone()` lands where its source lives** (decision 12): a clone allocates through its source's owner.
  A creation without `alloc :` goes to the global allocator (ALLOCATOR_PLACEMENT B1/B2).

## 6. Closures and `Dyn`

- **A closure's kind follows its captures** (decision 22). A closure literal passed to an `f : &Impl(Fn(…))` parameter
  cannot outlive the call, so it borrows what it captures with no copy or move (a `for` body). A closure passed or stored
  by value owns its captures: each moves in at its last use or needs an explicit copy.
- **A capture list** (decision 35) is a record literal before the parameters, and spells each capture's mode:

  ```yo ignore
  h := ({ x, y : &y, z : &mut z }(m : i32) => (x + y + z + m));
  h2 := ({ s2 : s.clone() }() => log(s2));
  ```

- **Three call traits, as Rust has them** (decisions 23, 37): `Fn` (the call reads the captures), `FnMut` (the call
  writes the closure's own state or a `&mut` capture), `FnOnce` (the call moves a capture out). The trait is inferred
  from the body. A closure that is too weak for its slot is E0913. Escaping is the parameter's mode: `f : &Impl(Fn(…))`
  does not escape, a by-value `f` may. `Impl(Fn(...))` is static; a generic that copies one writes
  `Impl(Fn(...), Clone)`.
- **An implicit capture is the entry `{ name }`** (VERDICTS-44, R-CAP-1), in a closure, `io.async`, `gen`, `coro` and
  `Thread.spawn` body alike: a value is copied or moved, and a `&T` reference copies the REFERENCE, never what it refers
  to, so the closure or the future has the reference's origin. A `&mut T` moves only where a list names it.
- **Closure soundness** (decision 38):
  - **A.** A closure is an origin-carrying value: its type carries its captures' origins (O7), and it stands wherever
    they can follow. At the no-origin positions the structural `Escapable` bound (O10) applies.
  - **B.** The receiver counts as an argument for decision 28's overlap check, and a value carrying a `&mut` borrow is
    lent exclusively, so a closure holding a `&mut` borrow cannot be reached by anything it is called with.
  - **C.** A call-once API may take `f : Impl(FnOnce(...))` by value, escaping or not: a closure that holds a reference
    fills the slot unless it carries `Escapable` or `Send` (P4-1, VERDICTS-93 §4). std's `Option` and `Result`
    combinators do, and its `Iterator` consumers take an `FnMut` one by value; its other non-escaping callbacks are lent, `f : &mut Impl(FnMut(...))`. A reference to a closure
    implements no call trait, so `&mut g` at a by-value slot is E0914.
  - **D.** A `&mut` capture's place must be writable: not through a `&` binding, and not across an `Rc`/`Arc` deref.
  - **E.** A borrow capture is never `Send`. A closure's `Sync` is structural over its captures: a `&mut` capture is
    never `Sync`, and a `&` capture of `T` is `Sync` iff `T <: Sync`.
- **`Dyn(Trait)` is an unsized type** (decisions 7, 44 as amended by 49). Its pointer decides the ownership:
  `Box(Dyn(Trait))` is the owned trait object, `Rc(Dyn(Trait))` a shared one, and `&Dyn(Trait)` a
  borrowed one. `dyn(p)` is the spelled unsizing of a pointer (`dyn(Box.new(v))`, `dyn(&v)`). The object a box owns is
  lent as `&b.*` (`&b` is a `&Box(Dyn(Trait))`, E0601 at a `&Dyn` slot), and a bare `Dyn(Trait)` by value is E0619.
  A `Box(Dyn(Trait))` is explicit-copy when the trait provides `Clone` through a `clone` slot, and move-only
  otherwise.

## 7. Threads and async

- **`Send` is a move and `Sync` is sharing** (decision 8). `Send` means a value may be moved to another thread: a
  `String`, a collection or a `Box` of `Send` values is `Send`, because the move hands over the only owner. `Sync` means
  shared references to it may be read from several threads: a uniquely owned buffer is `Sync` when its elements are,
  so `Arc(String)` is legal read-only sharing. There is no isolation walk. Raw pointers are neither `Send` nor `Sync`
  unless a type opts in with `unsafe(impl(T, Send()))`.
- **Async is single-threaded per thread.** A started task never migrates, so a task's captures need no `Send` unless it
  is spawned onto another thread.
- **A1. A future is a move-only value** (decision 13). `io.await(f)` and `io.spawn(f)` consume `f`; a
  future has no state query, since one that has not started is cold (VERDICTS-81 Q4; a spawned task answers through
  `JoinHandle.state()`). `io.await` moves the result out, so a move-only result works. A future is awaited once.
- **A2. A future may borrow, and is then restricted** (decision 14). A future borrows when its body captures a
  `&`/`&mut` parameter of a non-`Copy` type (or a borrow in its capture list). A borrowing future is awaited directly
  or through `timeout` or a two-way `select` (whose own future then borrows too), and is returned only when every place
  it borrows is rooted at the returning function's own reference parameters. Bound to a local, it freezes what it
  borrows until its last use (decision 43). It is never spawned or carried out of its lender's scope, a `match` arm
  cannot bind it, `_ :=` cannot discard it, and its `io.await` bundle is a place. A `&` borrow it holds may cross an
  `Rc`/`Arc` deref; a `&mut` borrow may not.
- **A3. `JoinHandle(T)` is a move-only value** over a type-erased future pointer, with a `Drop` that releases the task.
  A dropped handle detaches its task. `join(self, io)` and `timeout(handle, …)` consume the handle; `state`,
  `is_finished` and `abort` borrow it.
- **A4. Combinators take handles by value, and two also take futures.** `timeout` and a two-way `select` accept futures,
  so they can wrap a borrowing future; they run it as a scoped child and abort it on a deadline or a loss. `join_all`,
  `race_first` and `any_first` drain their handle list; `race` and `any` hand it back with the winner's index.
- **A5. Wakers, channels and mutexes.** A `Waker` is move-only with `Clone` (a clone registers one more wake token).
  A `Park` is move-only and `wait(self, io)` consumes it. The async `Channel(T)`'s `Sender` is `Clone` and its
  `Receiver` is move-only. The async `Mutex(T)` is a move-only value shared as `Arc(Mutex(T))` (or `Rc(Mutex(T))` on
  one thread); `lock(&self, io)` and `with_lock` return a future that borrows the mutex.
- **A6. The bundle copy.** *Retired by ERRORS_AS_VALUES E-6c-2 (v0.2.87): a future has no effect bundle, and the task's `Io` is the receiver of `io.await`/`io.spawn`. The text below is the rule as it stood.* `io.spawn` and a cold `io.await` copy the effect bundle into the future. A bundle is a value
  whose handlers are capture-free functions, so it copies implicitly; a bundle field that is explicit-copy or move-only
  is an error at the site. Shared state reaches a task through its capture list
  (`io.async({ st : Rc.clone(&st) }(e : Io) => …)`).

## 8. `Sized`, unsized types, `str` and `static`

- **`Sized` is a derived marker** (decision 49). A generic binder is `Sized` unless declared `generic(T : ?Sized)`.
  The unsized types are `Dyn(Trait)`, `[T]` (`Slice(T)`), `str`, and a struct whose last field is unsized. An unsized
  value lives only behind a pointer, and the pointer owns (`Box`), shares (`Rc`, `Arc`) or borrows (`&`, `&mut`) it. An
  unsized type in a by-value position is E0619.
- **The unsizings are spelled**: `dyn(p)` turns a pointer to a `Sized` implementor into a pointer to `Dyn(Trait)`, and
  `unsize(p)` turns a pointer to `Array(T, N)` into a pointer to `[T]`. Unsizing a value rather than a pointer is E0620.
- **Views.** A range of a slice or a string is a projection with the receiver's origin: `&xs(a..b)` is a `&[T]`, and a
  range of a `str` is a `&str`.
- **`static` is a checked origin** (VERDICTS-74). `&(T, static)` is a reference whose places live for the whole
  program: string literals, module-level immutable bindings, and a lend of a `::` constant or a `comptime` parameter
  (one static object per value, 2026-12-22). A non-static reference flowing into a `static` slot is E0923.

- **`str` has no value spelling.** A string view is `&str`, or `&(str, static)` for a literal; a parameter, result,
  field, element or type argument spelled `str` is E0619. A range of a `str` (`&s(a..b)`) is a `&str` projection that
  carries `s`'s origin, and copying a `&str` parameter into a `&(str, static)` result or field is E0923. `String`
  owns its bytes and derefs to `str`.
- **A bare `&str` value at a `&str` or `&P` slot is the `str` it refers to** (decision 49 S2, narrowed 2026-12-09):
  `takes_str(s)` with `s : &str` passes the fat reference as it stands, and a literal `"abc"` at a `&P` slot solves
  `P := str`. A WRITTEN lend of a `&str` place is not that value: `&s` lends `s` itself, a `&&str`, as every lend of a
  place of reference type does (§4), so `takes_str(&s)` is E0601 (write `s` or `&s.*`) and `id(&s)` with
  `id : fn(generic(U : Type), a : &U)` solves `U := &str`. This supersedes S2's earlier reading of `&s` as a lend of the
  `str`.
- **A shared reference is `Copy`.** Reading a `&T` binding into another copies the reference and keeps the origin.
  The read rule is complete only for `&str` so far
  (`issues/2026-11-30-the-reference-is-copy-read-rule-is-complete-only-for-str.md`), and `String == "lit"` is still an
  operator arm rather than `Eq(&str)` impls
  (`issues/2026-11-30-the-str-operator-arm-stays-until-the-string-eq-str-twins-select.md`).

## 9. Unsafe files and the compiler side

- **`unsafe(...)` gates raw memory** (decision 6, MEMORY_SAFETY). The heap cell primitive and raw pointer
  reads and writes are usable only inside `unsafe(...)`. Safe code cannot name the cell.
- **`__yo_` is the compiler's namespace** (VERDICTS-72). A name that starts with `__yo_` may not be bound by source text
  outside the std tree (`extern` and `c_include` members, `::`, `:=`, parameters, pattern bindings, import renames):
  E0407. Calling a builtin by name is unaffected.
- **What the compiler knows about ownership** is three things: a move, a destructor call where an owner's life ends, and
  how to derive drop glue from a type's fields. It inserts no reference-count operation anywhere: `Rc`/`Arc` count in
  their `Clone` and `Drop` impls, which are ordinary prelude code over the cell's runtime externs (VERDICTS-70).
- **The compiler's drop is `__yo_drop`**, accepted only in code the compiler synthesizes. It is rejected in
  every source file, the prelude included; the help names `drop(x)` and
  `unsafe(drop_in_place(p))`. `drop_in_place` runs on the intrinsic `__yo_drop_in_place`, and a type's drop glue is
  the emitted C method `__yo_drop_glue`. (A derive rule's code string still launders the unsafe, private-member and
  `__yo_` binder gates: `issues/fixed/2026-11-30-a-derive-rules-code-string-runs-raw-pointer-operations-in-a-safe-file.md`.)
- **The compiler's own trees choose their children by sharing** (decision 21): a tree whose subtrees are shared or
  substituted (`TypeValue`, `AstExpr`, the verifier's `VcTerm`) takes `Rc` children; a tree built once and consumed
  takes `Box`; a type with no direct `Self` child is a plain value.

## 10. What is deliberately absent, and the id index

| Absent | Instead |
| --- | --- |
| implicit copies of owning values | `x.clone()` (decisions 16, 17) |
| compile-time reference counting (an inserted dup or drop of a count) | unique owners; `Rc`/`Arc` count in `Clone`/`Drop` (VERDICTS-70) |
| `ref(...)`/`atomic(...)` declarations, mode words (`imm`, `inout`) | `Rc(T)`/`Arc(T)`, `struct(...)`; `&T`/`&mut T` (E0009) |
| member forwarding through a handle or owner | `w.*.m()` (VERDICTS-73) |
| partial moves | `clone`, destructuring, `take`, `replace` (decision 19) |
| writes through `Rc`/`Arc` | `RefCell`, `Mutex`, `get_mut`, `make_mut` (decision 46) |
| a cycle collector, `Trace` | `Weak`/`ArcWeak` back edges (decision 48) |
| `Pin` | heap storage never relocates (decision 40) |
| region lifetimes | origins: named sets of places (decision 43) |
| a `static` keyword | where a binding is declared (decision 47) |
| an explicit destructor call | `drop(x)` (decision 45) |
| clone elision, a redundant-clone lint | the compiler never removes a written `.clone()` (decision 27 is not in force) |
| a user-spellable destructor builtin | `drop(x)`; `unsafe(drop_in_place(p))`; `__yo_drop` is compiler-only (§9) |
| a value `str` | `&str`, `&(str, static)`, `String` (E0619) |

**Claims.** Two claims summarize the design's state; a release's notes record whether each is made.

- **(L), the language claim:** the values-by-default language migration is complete. Every rule above is the
  language as the compiler accepts it, with no legacy spelling left: no `ref`/`atomic`, no mode words, no value `str`,
  no compile-time counting, no migration tool. Made at v0.2.82.
- **(S), the soundness claim:** safe code that the checker accepts has no memory-safety hole. It is made when test 7
  (`scripts/test7.sh`) passes and a written triage of the open S1 docs finds none that breaks the claim. Test 7's
  legs: (a) the origins corpus
  rejects every unsound program and accepts every sound one, (b) the 2026-11-11 audit's probe corpus accepts nothing
  that leaks or runs dirty under ASan, and (c) the borrow-program generator finds nothing new. Not made at v0.2.82:
  test 7 passed (leg (a): 632 unsound programs rejected, 150 sound accepted; leg (b): 1,734 of 2,038 rejected, 298
  accepted, none dirty under ASan; leg (c): nothing new in 291 programs), and the release G4 was clean, but fourteen
  root-level S1 docs were open at the tag.

### Id index

| Id | Rule | Where |
| --- | --- | --- |
| 1 | `Box` (unique), `Rc`, `Arc` | §1 |
| 2 | move-only = neither `Copy` nor `Clone` (as amended by 36) | §1 |
| 3 | explicit copies are `Clone` | §1 |
| 4 | superseded by 46 | — |
| 5 | `Arc` reads are a borrowed place; sharing needs `Sync` | §5 |
| 6 | the heap cell is usable only inside `unsafe(...)` | §9 |
| 7 | `Dyn(Trait)` ownership is its pointer's (as amended by 49) | §6 |
| 8 | `Send` is a move, `Sync` is sharing | §7 |
| 9 | superseded: `std/imm` was deleted | — |
| 10 | phase order: history only | — |
| 11 | superseded: `Rc.new`, `Rc.strong_count` (VERDICTS-70) | §5 |
| 12 | a clone allocates through its source's owner (the scope half is reversed) | §5 |
| 13 | A1: a future is move-only | §7 |
| 14 | A2: a borrowing future is restricted | §7 |
| 15 | superseded by 30 | — |
| 16 | only `Copy` types copy implicitly | §1 |
| 17 | copying `Rc`/`Arc` is `.clone()` | §1 |
| 18 | local borrows, exclusivity by place | §4 |
| 19 | no partial moves | §2 |
| 20 | element access by place | §3 |
| 21 | compiler trees: `Rc` children when shared, `Box` when consumed | §9 |
| 22 | a closure's kind follows its captures | §6 |
| 23 | escaping is the parameter's mode; `Fn` traits | §6 |
| 24 | projections | §4 |
| 25 | re-pointing a reference binding | §4 |
| 26 | `match` consumes; `match(&x, …)` borrows | §2 |
| 27 | not in force: no clone is elided and there is no redundant-clone lint | §10 |
| 28 | call arguments are exclusive | §3 |
| 29 | superseded by 30 | — |
| 30 | parameters by value; `&T`, `&mut T` (`sink(x)` deleted, E0009) | §3 |
| 31 | a pattern spells the wrapper | §5 |
| 32 | restated by VERDICTS-73: `.` does not forward (E0623), so a handle and its payload cannot clash | §4 |
| 33 | call-site borrow markers; receiver auto-borrow | §3 |
| 34 | operator operand modes | §3 |
| 35 | capture lists | §6 |
| 36 | `Copy` is a trait | §1 |
| 37 | `Fn`, `FnMut`, `FnOnce` | §6 |
| 38 | closure soundness A–E | §6 |
| 39 | the borrowed `for`; iterators carry their source's origin | §4 |
| 40 | no `Pin` | §4 |
| 41 | `RefCell(T)` | §5 |
| 42 | `&T`/`&mut T` in every slot | §3 |
| 43 | references are types with origins | §4 |
| 44 | `Box(Dyn)` owned, `&Dyn` borrowed (as amended by 49) | §6 |
| 45 | `Drop`, `drop(x)`, E0915 | §2 |
| 46 | `Rc` is read-only through the handle | §5 |
| 47 | immutable bindings, `mut(...)`, Zig statics | §3 |
| 48 | no collector; `Weak`/`ArcWeak` | §2, §5 |
| 49 | `Sized`, unsized types, spelled unsizing | §8 |
| 50 | the borrow checker's architecture; parity is open work | §4 |
| A1 | a future is move-only | §7 |
| A2 | a borrowing future is restricted | §7 |
| A3 | `JoinHandle(T)` | §7 |
| A4 | combinators | §7 |
| A5 | wakers, channels, mutexes | §7 |
| A6 | the bundle copy (retired by E-6c-2) | §7 |
