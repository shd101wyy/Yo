# Values by default: sharing is visible in the type

> **Archived 2026-12-01 at v0.2.82: VALUES_BY_DEFAULT is closed** (claim (L) made: the language migration is complete; claim (S) not made: fourteen root-level S1 docs were open at the tag, per the v0.2.82 release notes' "The claim"). The decisions are restated with the same ids in [`plans/reference/VALUES_AND_OWNERSHIP.md`](../reference/VALUES_AND_OWNERSHIP.md), which is authoritative. This file is the campaign record (phases V0–V5, PR logs, as-built notes, migration recipes); its numbers and statuses are frozen at their writing dates.

**Status: ACTIVE.**
- **Direction:** approved by the maintainer on 2026-10-03.
- **Pivot:** on 2026-10-05, unique ownership (Hylo's model, Mojo's
  spelling) replaced the first draft's copy-on-write design.
- **Decisions:** all in §4 are confirmed (decision 43 amended 2026-10-19
  to the origin design — references are first-class `&(T, p)` types
  parameterized by an `Origin` kind, superseding the `depends`-clause
  design before implementation; decision 46, `Rc` is Rust's `Rc`, added
  2026-10-14; decision 47, immutable bindings with `mut(...)` and Zig's
  statics, added 2026-10-15, with two points to settle before its
  implementation; decision 43's amendment's one follow-up, the
  `Escapable` bound, decided 2026-10-20 — `REFERENCES_AND_ORIGINS.md` O10;
  decision 48, the cycle collector is removed in stages behind `Weak` and
  the debug-allocator leak oracle, with `Acyclic` and `Trace`, added
  2026-10-21). No other design question is open;
  the sub-decisions parked with the phase that settles them are listed in
  §9.
- **Spelling:** the tree spells borrows `x : &T` / `x : &mut T`
  (decision 42, #1310).
- **Handover:** start with the living release-by-release schedule,
  [`plans/handover/VBD_RELEASE_SCHEDULE.md`](handover/VBD_RELEASE_SCHEDULE.md),
  then the latest handover,
  [`VBD_HANDOVER_2026-10-20.md`](handover/VBD_HANDOVER_2026-10-20.md);
  [`VBD_HANDOVER_2026-10-15.md`](handover/VBD_HANDOVER_2026-10-15.md)
  keeps the process recipes and scripts.

Consolidated 2026-10-05: this document states the current design only. The
copy-on-write design, the superseded decision texts and the analyses of
rejected alternatives are in git history (this file at commit 7e0efc70f, and PRs
#1153–#1212).

Progress:
- **Landed:**
  - V1 Generation A (#1186, #1188, #1191, #1207);
  - V1 step 1 Generation A, the `Rc` names (#1232);
  - V1 step 1 Generation B part 1, the `Box` → `Rc` rename with `Rc`
    canonical (#1267), and part 2, the legacy `Box`/`box` spelling
    deleted;
  - decision 32 Generation B, the wrapper/payload clash is E0616
    (#1268; one gap open, see the decision's "as built");
  - the `Send`/`Sync` split, Generation B: sharing needs `Sync` (`Arc`,
    `RwLock`, `std/imm`; #1268);
  - decision 37's `FnOnce` with decision 38 C, Generation A (#1266;
    capture-list entries only, per the amendment; one S2 open: a macro
    that duplicates an `FnOnce` call calls it twice);
  - decision 37's `FnOnce` Generation B, the `Thread.spawn` and
    `ThreadPool` `spawn` signatures (the `io.async` slot waits for V3's
    async work);
  - decision 36 Generation B part 1, the `Copy` sweep and structural
    `clone()` (#1269), part 2, the flip, and part 3, `MoveOnly` deleted;
  - V2a (#1204);
  - V3's compiler Generation A (#1217);
  - V3b Generation A (#1240);
  - decision 32 Generation A, `Rc.clone(w)` (#1241);
  - decision 36 Generation A, the `Copy` trait (#1253);
  - the `Send`/`Sync` split with decision 38 E and the widened bound of
    the isolated-transfer type (deleted 2026-10-21), Generation A (#1254);
  - local borrows, Generation A: `y := &place`, last-use live ranges,
    place-based exclusivity, rules 3 and 4, and decision 25's re-points
    (#1255; see V3's "Local borrows");
  - decision 35 Generation A, capture lists with decision 38 A/B/D
    (second-class escapes and freezes, call exclusivity, borrow places;
    #1259 — scope-based liveness, Generation B refines it);
  - decision 42 Generation A and Generation B (#1310): the tree spells
    borrows `x : &T` / `x : &mut T`; a source mode word is E0009, rewritten
    by `yo fix --migrate borrow-spelling`;
  - the §6 measurement (#1220). Its call-site pass is deferred.
  - decision 39 Generation A (#1429): the borrowed `for` walks a
    `BorrowedWalk` cursor over a local borrow, `indices()` on `ArrayList`
    and `Deque`, and E0911 across the macro boundary; B7 proper remains;
  - V3b Generation B: `yo fix --migrate params` and the parameter sweep
    (#1285), the flip to by-value plain parameters with static drop flags
    (#1296), and step 3, where `&x` is only a borrow, `addr_of(x)` makes a
    pointer, and `inout`/`own` are deleted (#1302);
  - decision 26, the consuming `match` (#1305);
  - decision 33's call-site markers everywhere, with E0914 always on, and
    effect rows by value (#1309, #1318);
  - decision 34's amendment: `Index` takes its index by value (#1314);
  - the integer helpers take `self` and the operand by value (#1322);
  - `std/imm` deleted, to be revisited (#1289);
  - V3 async A1 (§3.13): futures are move-only, `io.await`/`io.spawn`
    consume them, the `io.async` body slot is a by-value `FnOnce`, and
    `Park` is a move-only value whose `wait` consumes it (A5's `Park` line);
    with A3 Generation A, a value `JoinHandle` and
    `__yo_ptr_read`/`__yo_ptr_write` (#1323);
  - V3 async A2 (§3.13): a future may borrow, and is then second-class; and
    A6's Generation A: a bundle field that is not implicitly copyable is an
    error where the bundle is copied (#1326, after an adversarial review's
    two fix rounds), together with the async-lowering fixes found on the way
    (#1325);
  - V3 async A3 Generation B and A4's handle half (§3.13; #1349, after the
    v0.2.61 seed): `JoinHandle(T)` is a
    move-only value struct whose `await`/`join`/`timeout` consume it, the
    `std/async` combinators take handle lists by value, and
    `ArrayList.pop`/`swap`/`remove`/`reverse` and `Option.take`/`replace`
    move bitwise through `__yo_ptr_read`/`__yo_ptr_write`;
  - V3 async A4's compiler half (§3.13; #1432): a
    generic combinator's by-value future operand accepts a borrowing future, and
    decision 38 B's overlap check for two borrowing operands is E0910;
  - V3 async A5 (§3.13; #1379): `Waker` is a move-only
    value (its `Clone` is Generation A in the runtime), the async
    `Channel`/`Mutex` keep their state behind `Rc` with move-only
    `Sender`/`Receiver`, and `Stream.next` takes `&mut self` over plain
    value adapters;
  - V1 step 2 Generation A, the unique `Box(V)` (#1328; Step 2's "as
    built"), and Generation B, the `src/` sites (feat/vbd-v1-step2-box-genb:
    the verifier's local cells are `Box`; the owner chains and
    `consumed_at_token` drop their cell; `FuncMeta` and `DocModule` stay
    `Rc`, see Step 2's "as built");
  - V2b "Projections first", Generation A: `-> &T` / `-> &mut T`
    projections, and subscript dispatch through `Index` / `IndexMut` (#1324);
    and Generation B, the prelude switch: `Index`/`IndexMut` and
    `IndexUnchecked`/`IndexUncheckedMut` in the projection shapes, every std
    impl split, and `String`'s read-only byte index (#1361); then direct
    projection calls, decision 24's remaining result positions
    (#1368; V2b's "Direct projection calls");
  - decision 45 Generation A: `Drop` beside `Dispose`, E0915 for an
    explicit destructor call, `drop(x)`, and `yo fix --migrate drop-trait`
    (#1343, follow-ups #1358), and Generation B: the tree-wide rename and
    `Dispose` deleted (#1378; decision 45's "as built, Generation B").
  - decision 44's spelled closure erasure: a callable bare in a
    `Dyn(Fn(...))` slot is E0618, and `yo fix --migrate dyn-spelling`
    wraps it (#1339). One PR: the tree had no bare
    site, so there is no Generation B sweep; `dyn(&f)` waits for decision
    43's phase.
  - V4: decision 31's wrapper patterns `Rc(p)` / `Arc(p)`, Generation A
    (#1327), and Generation B: the implicit `Rc` look-through deleted,
    `yo fix --migrate rc-pattern`, witnesses through the wrapper, and
    `Box(p)` (feat/vbd-d31-rc-pattern-genb; decision 31's "as built"); and
    the `TypeValue` prep: key-based memos, the module-type
    rebuild, and the `Acyclic` short-circuit (#1329);
  - V2b's prerequisite: `Clone.clone`, `ToString.to_string` and the other
    read-only trait receivers take `self : &Self` (#1347);
  - two V4 `TypeValue` codegen blockers: value-enum drops are per-type
    functions, and a recursive enum's `Option(E)` is one C type (#1341);
  - an S1 fix: a later argument that moves a place an earlier argument
    lends to the call is E0910 (#1346).
  - V4's `TypeValue` as an `Rc` handle: `TypeValue :: Rc(TypeValueNode)`,
    with #1137's identity memos restored and long specialization names
    hashed (feat/vbd-v4-typevalue-rc-handle; decision 21's "As built"
    note). The value-enum conversion was built and measured first, and
    lost.
  - V4's `Z3Sexpr` as a value enum (#1435) and `Pattern` with `Box`
    children (feat/vbd-v4-pattern-box, Generation B after the v0.2.65 seed
    bump), after the unwind S1 it exposed (#1438); V4's "as built". `VcTerm` as an `Rc` handle,
    `Rc(VcTermNode)` (perf/vcterm-rc-children, decision 21's 2026-10-18
    amendment); `VcSort` takes `Box` after V2b B6.
  - V2b unique buffers, Generation A1: `Trace` on a buffer-owning value,
    the cycle, reach and `Acyclic` walks through its buffer, not a raw view
    in safe code, and value-rooted borrow flags lower to nothing (#1384).
  - Decision 47's globals step, Generation A: `mut(G)` module-level
    bindings, E0917 for a write to an unmarked global, E0916 for lending a
    `mut(G)` global to a call (the global-lend S1), and
    `yo fix --migrate mutable-globals` (#1401); and Generation B: std and
    src mark their written globals, the reassigned handle globals reset in
    place, the E0916 lends rewritten, the std/src exemption dropped, and
    E0909 narrowed to `mut(G)` roots (#1414; decision 47's "As built
    (Generation B)").
  - V2b unique buffers, Generation A2: `yo fix --migrate explicit-copy`,
    with the written-after guard (#1385).
  - decision 46 Generation A: the `YO_AUDIT_RC_WRITE` census,
    `RefCell(T)` with `with`/`with_mut`, and `Rc`/`Arc` `make_mut` and
    `try_unwrap` (#1415; §6 "Decision 46" step 1's "as built", with the
    census counts that size Generation B).
  - decision 46 Generation B: a write through an `Rc` handle is E0919,
    E0909 accepts a `&` through an `Rc` (so `Rc(Mutex(T))` works), and
    every census site moved behind a door (#1421; §6 "Decision 46" step
    2's "as built").
  - V3's async `Mutex` follows Rust: move-only, shared as `Arc(Mutex(T))`;
    a shared borrow lent to a future may cross `Arc` derefs (E0909's
    read-only-handle carve-out), and D3 checks every hop of a written place
    (#1380).
  - V3 async A5's `Waker.clone` Generation B: `impl(Waker, Clone)` over
    `__yo_waker_clone`, and the cross-thread tests back on `Park` and
    `w.clone()` (#1412).
  - Decision 47's locals step, Generation A (ahead of V2b Generation B,
    which its src/std sweep follows): `mut(x)` in every binding position,
    E0917 for a write to an unmarked local, pattern or compile-time binding
    outside src/std, `YO_AUDIT_MUT_BINDINGS` and
    `yo fix --migrate mut-bindings`, with the tests/ sweep (§6
    "Decision 47" step 2's "as built").
  - V2c, decision 17: implicit `Rc`/`Arc` copies are E0901, `yo fix
    --migrate rc-clone`, and the std/src/tests sweep; A6's `Rc`-field half
    with it (V2c's "As built").
  - V2b B8, the flip of `ArrayList` and `String`: both are values that own
    their buffer (`Drop`, `Trace`, `Clone` through the owner; `Send` and
    `Sync` exactly when the element is), an implicit copy of a live one is
    E0901, and std, src and tests read elements through `get_cloned`,
    `clone()` or a borrow. `TypeValue`'s two late-written parts keep their
    pre-flip sharing through one cell each: `SomeTBounds` for a `SomeT`'s
    where-clause bounds, and `TraitTBody` for a trait's members and
    `where(Self <: X)` constraints (consultation #13 §10 and §13; whether
    to delete them is
    `issues/questions/2026-11-02-should-a-somet-carry-its-bounds-immutably-from-construction.md`).
  - decision 43 step 2, Generation A: N1a (#1698), N1b (#1705), N1c-1
    (#1711), N1c-3 (#1712), and N1d — the `Escapable` marker derived from
    a type's structure, a failed `where(T <: Escapable)` and an `Rc`/`Arc`
    payload carrying an origin as E0909, `&h.*.x` and `{ x : &h.*.x }`
    through a read-only handle with the handle frozen (O9, O10);
    `RefCell.get()`/`get_mut()` split out to N3 (#1724); N1e-1 (#1752) — a
    reference binding reads and writes its referent with `.*` outside std
    and src, a bare whole-value use is E0926 (`yo fix --migrate deref`),
    `r.*` lowers to the C a bare read was, a bare `match(r, …)` matches
    through (VERDICTS-13 §11, §14); N1e-2 (reference-typed bindings) is
    v0.2.75. N1f's `FnMut` half (decision 37's call-repeatedly closures; the
    `impl(&T, …)` half follows N1e). Step 3's N2a (#1713) and N2b (#1720).
  - V2's B10: `Deque`, `BTreeMap`, `OrderedMap` and `PriorityQueue` are
    values (`Clone` derived, or for `Deque` placed in the source's
    allocator; `BTreeMap.range` consumes, as `keys`/`values` do; §6 V2,
    item 3's B10). The flip-bound modes `--migrate explicit-copy` and
    `--migrate cloned-accessors` retired with it (§6, "After V5",
    "Flip-bound modes").
  - V2's B11: `StringBuilder`, `HeaderMap` and `HttpHeader` are values
    (`Clone` derived; `StringBuilder.into_string` hands its buffer over,
    `HeaderMap.entries()` borrows the map's list, D24/D26; §6 V2, item 3's
    B11).
- **In progress:**
  - V3's remaining async work (§3.13). A4's std half (`timeout`/`select`
    over futures) landed 2026-10-20, see A4's "As built".
  - V5 Generation A, in three parts (§V5, "Split of 2026-11-02"). The
    `atomic(...)` std types are on `__yo_atomic_cell` and the `ref`/`atomic`
    spellings warn (#1707). Cells Generation A, the compiler half of
    `Rc`/`Arc` over `__yo_cell`, is in v0.2.74 (#1725). Cells Generation B
    (the std retype: `Rc`/`Arc` are `newtype(_cell : __yo_cell(V))` views,
    the constructors pass the allocator to the cell, direct `Rc(T)(v)`
    constructions are E0405) is v0.2.75's first merge. The declaration
    migration (part B) follows W6b in three PRs: `src/`'s R and L
    declarations (87 become values), then the S class with the
    `EvalContext`/`FunctionGenerationContext` restructuring, then std per
    VERDICTS-20 (`plans/handover/V5_PART_B_CLASSIFICATION.md`).
- **Next:** the rest of V2b (direct projection
  calls; unique buffers' Generation B with the explicit-copy kind, on a seed
  carrying A1), decision 47's locals step (Generation B), the allocator interface version 2
  (§6, after V2b), decision 43, then V5, then retiring the `yo fix` migrations
  once the README's example projects are migrated (§6, after V5).
- **Rule for this header:** the PR that lands a phase moves its line from
  "In progress" to "Landed".

- Builds on [`plans/archive/STRING_VALUE_SEMANTICS.md`](archive/STRING_VALUE_SEMANTICS.md):
  S1, S2, S3a (#1190) and S4 (#1175) have landed, and S3b is dropped (§0 below).
- Absorbs `issues/retired/collections-value-or-reference-semantics.md`.
- No backward compatibility is kept (AGENTS.md): every user, `std/` and
  `src/` site migrates.
- **Supersedes:**
  - once V5 lands, `plans/reference/REF_REFERENCE_SEMANTICS.md` (the
    `ref(...)`/`atomic(...)` constructors) and the Rust-`Rc` note in
    `std/prelude.yo`'s `Box` docs;
  - `plans/reference/ARC_TYPE.md` stays true in substance and gets a banner.

---

## 0. The model

### 0.1 Why unique ownership

A value that owns a buffer (`String`, a collection, a `Box`) has exactly one
owner. So its buffer needs no reference count, a copy is explicit and eager
(`x.clone()`), and the last use of a value moves it. Sharing exists only
where `Rc` or `Arc` is spelled, and those are the only counted things in the
language.

The first draft's copy-on-write design put a count on every buffer. Two
problems followed from it:
- **The count had no good answer.** An atomic count made every buffer pay
  an atomic increment. A non-atomic one needed a transfer-isolation walk at
  every thread boundary.
- **It hid costs:** a uniqueness test in every mutator, and an O(n) clone
  inside the first write to a shared buffer.

Unique ownership removes the question instead of answering it.

### 0.2 Three kinds of type

| Kind | Which types | A copy is | Example |
| --- | --- | --- | --- |
| **implicitly copyable** (`Copy`, decision 36) | implements `Copy`: integers, floats, `bool`, `char`, `unit`, raw pointers, `str` views and `fn` pointers (prelude impls); a struct, enum or newtype that opts in with `derive(T, Copy, Clone)` (`std/string/rune.yo`'s `rune` newtype is one) (`Copy` requires `Clone`); and tuples, arrays, anonymous records and closures whose parts are all `Copy`. Exempt, copying implicitly without `Copy`: unions, C opaque types and control-bound records (`Exception`, effect bundles; a `ctl` handler cannot be `Clone`), per `type_lacks_copy_for_flip` | a bitwise copy | `p2 := p` for `p : Point` with `derive(Point, Copy, Clone)` |
| **explicit-copy** | owns a buffer: `String`, the collections, `Box(T)` (move-only instead iff `T` is, §3.4), `Dyn(Trait)`, `Rc(T)`/`Arc(T)` handles (decision 17), and any type containing one (unless it is move-only) | an error unless it is the value's last use (then a move); an independent copy is `x.clone()` | `t := s.clone()` |
| **move-only** (§3.4) | implements neither `Copy` nor `Clone` (decision 36); a `Dispose` type is never `Copy` | an error unless it is the last use; with `Clone` it is explicit-copy instead (`Sender`) | `f2 := f` moves the `File` |

- **Moves are implicit at the last use, and copies are never implicit**
  except for the first kind.
  - The move points: `y := x`, passing `x` by value, storing it in a field,
    element or capture, and returning it. Each moves `x` when `x` is not
    used afterwards.
  - A later use is E0901, with a note naming `x.clone()` for an
    explicit-copy type, or `Rc`/`Arc`/`&mut` for a move-only one.
  - "Last use" is the move checker: a copy point moves, and a later use is
    the error. No forward liveness analysis is involved.
- **Parameters are by value, and borrows are spelled** (decision 30):

  | Yo | Meaning | C |
  | --- | --- | --- |
  | `x : T` | by value: a copy for the first kind, a move otherwise | `T x` |
  | `x : &T` | read-only borrow | `const T* x` |
  | `x : &mut T` | exclusive read-write borrow | `T* x` |
  | an `extern` C parameter | exactly the declared C type | as declared |

  - Receivers are written the same way: `self : &Self`,
    `self : &mut Self`, and a plain `self` that consumes.
  - **At the call site, the borrow is marked too** (decision 33): `f(&x)`
    lends `x` to a `&T` parameter, `f(&mut x)` to a `&mut T` one, and a bare
    `f(x)` passes by value. `&x` at a call site is only the borrow marker;
    a raw pointer is `addr_of(x)`. A mismatch is an error. Method receivers and
    temporaries are exempt (`s.len()`, `show(make_name())`).
  - **An operator's trait spells its operands' mode, with no marker at
    the operator** (decision 34). Comparisons (`Eq`, `Ord`) borrow, so
    `a == b` keeps both operands. Arithmetic, bitwise and unary operators
    take their operands by value, as in Rust (amended 2026-10-11 by
    maintainer directive). A `Copy` operand is copied, and a move-only one
    moves. Every impl writes the trait's modes.
  - The same two sigils spell (decision 42):
    - local borrows: `y := &place` and `y := &mut place`, or
      `(y : &T) = &place` with an annotation;
    - re-pointing a borrow: `cur = &place` and `cur = &mut place`;
    - projection results: `-> &T` and `-> &mut T`;
    - function types: `Fn(s : &String) -> usize`. Parameters of `fn` and
      `Fn` types keep their labels (the maintainer, 2026-10-09): a function
      type reads like the header of a function of that type, and an `Fn`
      parameter needs a label to carry a borrow. A result's label is
      optional, as it already is for `comptime` results: a labeled result
      is `-> (r : &mut T)`, and an unlabeled one `-> &mut T`.
    - The pre-decision-42 mode words are an error, E0009, naming the
      sigil form; `yo fix --migrate borrow-spelling` (v0.2.58) rewrites
      them.
  - Borrows are references carrying origins (decision 43, amended
    2026-10-19): today they are second-class — they cannot be stored,
    returned, captured by an escaping closure or spawned, so every check is
    intraprocedural. From N1 a reference is a first-class `&(T, p)` type
    storable anywhere its origin's places are in scope, and the checks are
    substitution, set intersection and liveness; no Rust-style region
    lifetime appears in the language at any point.
- **No buffer is shared, so no buffer is counted.** The buffers of `String`
  and the collections are plain allocations owned by their value, like
  Rust's `Vec` and `String`. A mutator writes in place with no uniqueness
  test.
- **The wrappers:**

  | Wrapper | Meaning | A copy | Threads |
  | --- | --- | --- | --- |
  | **`Box(T)`** | uniquely owned heap cell, no count (Rust's `Box`); used for recursion and stable addresses | `b.clone()`, deep | as `T` |
  | **`Rc(T)`** | shared, one thread; the payload is read-only through the handle, as Rust's `Rc` (decision 46): mutation goes through `RefCell(T)`, `Rc.get_mut` or `Rc.make_mut` | `r.clone()`: a new handle to the same object | not `Send` |
  | **`Arc(T)`** | shared across threads, atomically counted; mutation through `Mutex`/atomics (D3) | `a.clone()` | `Send` and `Sync` when `T <: (Send, Sync)` (amended 2026-10-07, second audit #1264 finding 2) |

- **`Dyn(Trait)`** is a uniquely owned, type-erased cell (decision 7).
  - It is explicit-copy when the trait or the payload provides `Clone`
    (through a `clone` vtable slot), and move-only otherwise.
  - Sharing a trait object is `Rc(Dyn(Trait))`.
- **Threads** (§3.8).
  - `Send` means "may be moved to another thread". A `String`, a collection
    or a `Box` of `Send` values is `Send`: the move hands over the only
    owner.
  - `Sync` means "copies may be read from several threads". A uniquely
    owned buffer is `Sync` when its elements are, so `Arc(String)` and
    `Arc(ArrayList(T))` are legal read-only sharing.
- **The cycle collector tracks `Rc` cells only.** It is thread-local and
  non-atomic (`docs/en-US/CYCLE_COLLECTION.md`).
  - An `Arc` is never tracked: its payload must be `Acyclic` (`arc`'s bound),
    so an `Arc` cannot close a cycle.
  - `Box`, `String` and collection buffers are part of their owner's value
    and are traversed inline.
  - An `Rc` cell is tracked only if its payload can reach an `Rc`.
- **Allocators** (§3.11). An explicit `clone()` lands where its source
  lives, through the source's owner. The allocator scope places new cells
  and buffers.

Yo differs from Hylo in one deliberate place. Hylo makes every type
non-copyable by default, even `Int`, with `@implicitcopy` regions
(`hylo-lang/Documentation`, `val-for-swift-users.md`). Yo copies the first
kind implicitly (decision 16). The parameter spelling is Rust's
(`x : &T`/`x : &mut T`, decision 42), with by-value as the default, as in
Rust.

---

## 1. The goal

**A copy of any value is independent, unless the value's type contains an
`Rc` or an `Arc`.** Aliasing exists only where a sharing wrapper is spelled
out. `ref(...)` and `atomic(...)` leave the language: every declared type is
a value.

Today the rule is per type, and invisible at the use site:

```yo
Bag :: struct(n : i32, items : ArrayList(i32));
q := p; // p : Bag
q.n = i32(2); // p.n unchanged: the struct is a value
q.items.push(i32(7)); // p.items changed: ArrayList is ref(struct(...))
```

After this plan, `q := p` is a move. A later use of `p` is E0901, with a
note naming `p.clone()`.

## 2. What `ref` does today

Declarations were measured on develop on 2026-10-03, with a multi-line
aware grep (`grep -Pzo 'ref\(\s*(struct|enum)\('`) checked by hand:

| Construct | std | src | tests (language) |
| --- | --- | --- | --- |
| `ref(struct(...))`, non-atomic | 45 | ~195 | ~126 |
| `atomic(ref(struct(...)))` | 22 | 0 | 13 |
| `ref(enum(...))` | 1 (`RegexNode`) | 7 | 10 |
| `atomic(ref(enum(...)))` | 0 | 0 | 1 |
| files touched | 64 | 88 | 68 of 180 (plus 10 cli-case fixtures) |

- **The seven `ref(enum)` types in `src/`:**
  - `TypeValue` (`src/types/definitions.yo`);
  - `AstExpr` (`src/expr.yo`);
  - `EvalValue` (`src/value.yo`);
  - `Pattern` (`src/pattern.yo`);
  - `VcSort` and `VcTerm` (`src/verifier/terms.yo`);
  - `Z3Sexpr` (`src/verifier/z3.yo`).
- **The ~195 `ref(struct)` declarations.** About 60 are context objects
  mutated through shared handles: `Environment`, `Frame`, `Variable`,
  `ExprInfo`, `EvalContext`, `CodeGenContext`, `FunctionGenerationContext`,
  `Emitter`, the specialization and comptime-fn caches, `VcCtx`,
  `BuildRegistry`, …. The rest are result records, options and report rows
  that are never aliased.
- **`Box(`** appears in 56 files in `src/` (plus 33 with `box(`), 8 in
  `std/`, and about 665 occurrences in tests. These are FILE counts; §6
  step 1 quotes the OCCURRENCE counts (about 215 + 16 + 633 `Box(` and
  91 + 8 + 170 `box(` in `src/`/`std/`/`tests/`), which are the numbers
  the rename sizing and decision 17's handle-copy counts read off
  (corrected 2026-10-07, audit #1251 finding 6: the two sections used to
  mix the metrics without saying so).

`ref` does three jobs, and each gets its own replacement:

1. **Data containers:** `ArrayList`, `HashMap`, `HashSet`, `Deque`,
   `BTreeMap`, `LinkedList`, `PriorityQueue`, `HeaderMap`, `StringBuilder`,
   `OrderedMap`, `ImmString`. They become uniquely owned values (V2).
2. **Indirection for recursion:** the seven `ref(enum)` trees in `src/`, and
   mostly `ref(enum)` in tests. They become `Box`/`Rc` children (V4).
3. **Identity and resources:** these become move-only values (§3.4, V3). A
   copy of a mutex must not be a second mutex.
   - `Mutex`, `RawMutex`, `RwLock`, `Cond`, `Barrier`, `Semaphore`,
     `WaitGroup`, `Once`, and `Channel`/`Sender`/`Receiver`, sync and async;
   - `Thread`, `JoinHandle`, `ThreadPool`, `Waker`, `Park` (`Arena` left
     the list when `std/arena` was deleted, 2026-10-24);
   - `File`, `TempDir`/`TempFile`, `Watcher`, `TcpStream`/`TcpListener`/
     `UdpSocket`/`UnixStream`/`UnixListener`, `TlsStream`, `HttpClient`,
     and `Child`/`ChildStdin`/`ChildStdout`/`ChildStderr`;
   - the RAII guards (`__MutexUnlocker`, `__RwLock*Unlocker`,
     `__SemaphoreReleaser`, `__BorrowGuard`, `_ScopeGuard`);
   - the five `std/async` stream adapters.

   Some handles in this family are not resources. `Stdin`/`Stdout`/`Stderr`,
   `Rng`, `Atomic*`, `HeaderMap`, `Path`, `Url`, `Regex` and the
   parser/compiler scratch objects have identity today only because
   `ref(struct)` was the only way to get in-place mutation. They become
   plain values.

## 3. The design

### 3.1 Every declared type is a value

`struct(...)`, `enum(...)` and `newtype(...)` declare values, and nothing
else does. A value's kind follows from what it owns (§0.2).
- **Mutators take `self : &mut Self`.** V2a did this for every collection.
- **A write through a `&T` borrow is E0908.**
- **A by-value parameter is the callee's own value,** so writing it is
  legal and changes nothing in the caller.
- **Element access is by place** (decisions 20 and 24). `xs(i)` borrows in
  read position and writes on the left of `=` or as a `&mut` receiver, with
  no uniqueness step.
- **`String`'s byte index stays read-only:** S3 removes the byte place,
  which closes the UTF-8 hole.

### 3.2 `Box`, `Rc` and `Arc`

**`Box` changes meaning.** Today's `Box` is a shared cell, and V1 step 1
renames every use of it to `Rc`. The new `Box` is the unique, uncounted
indirection:
- A recursive type uses it: `Expr :: enum(Num(n : i32), Add(l : Box(Expr),
  r : Box(Expr)))`.
- So does a resource that needs a stable address: an OS handle that must
  not move lives in a `Box` of a move-only state.
- `Box(T)` is move-only iff `T` is.

**Layout.** `Rc(V)` and `Arc(V)` are each one heap allocation holding `V`
inline behind the count header: the layout a `ref(struct)` has today.
- `Box(V)` is one allocation with no header.
- `Option(Box(T))`, `Option(Rc(T))` and `Option(Arc(T))` keep the
  one-pointer niche.

**Constructors.** `Box`, `Rc` and `Arc` are types, and `box`, `rc` and `arc`
are their only constructors. They are ordinary prelude functions written in
Yo. Each moves its argument into a new cell, with an optional explicit
allocator:

```yo
box :: (fn(generic(T : Type), v : T, (alloc : Option(Allocator)) ?= .None) -> Box(T))(...);
rc :: (fn(generic(T : Type), v : T, (alloc : Option(Allocator)) ?= .None) -> Rc(T))(...);
arc :: (fn(generic(T : Type), v : T, (alloc : Option(Allocator)) ?= .None, where(T <: (Send, Sync, Acyclic))) -> Arc(T))(...);

e := Expr.Add(box(l), box(r)); // T inferred from the argument
c := rc(node, alloc : .Some(a)); // placed in the Allocator `a`
```

- **`T` is inferred** from the argument, which the ~1,300 tree-node
  constructions of V4 rely on.
- **Amended 2026-10-23:** `Box.new`/`Rc.new`/`Arc.new` replace `box`/`rc`/`arc`
  at Generation B of `plans/archive/STATIC_ARGUMENT_INFERENCE.md` (the
  migration at v0.2.73, the builtins deleted at v0.2.74); until then V4's
  constructions use `rc(…)`.
- **`alloc`.** `alloc : .None`, the default, means the current
  `with_allocator` scope, else the global allocator. `.Some(a)` places the
  cell in `a`.
  - There is no `new_in` and no `box_in`.
  - The caller writes `.Some(...)`, because Yo does not wrap a `T` into
    `Option(T)` (E0601).
  - A default must be a compile-time value (E1105), so it cannot be
    `Allocator.global()`.
- **`Allocator` lives in the prelude** (done, #1188 and #1207), so these
  signatures can name it.
- **The types are not callable outside the prelude.** After V5 each
  wrapper's only field is a private `_cell`, so `Box(T)(…)` in user code is
  E0405, and `__yo_cell` needs `pragma(Pragma.AllowUnsafe)` (decision 6).
  - Until then the wrappers are still `ref(struct((*) : V))`, so the rule is
    documentation only: docs, skills and tests teach `box(...)`.
- **The primitive takes the allocator.** `__yo_cell(T)(v, .None)` is today's
  `__yo_rc_alloc_scoped`, and `.Some(a)` gives the same helper an explicit
  scope. So `box(v)` costs one load of `__yo_scopes_ever_entered` in a
  program that never entered a scope, and `box(v, alloc : .Some(a))` pays
  no scope save/restore and no closure.
  - Until V5 the explicit path goes through `with_allocator`. That cost is
    confined to `alloc : .Some(a)` calls, and a construct-with-scope
    intrinsic can land if a benchmark asks for it.
  - Known limitation until V5 (2026-10-21): `arc`'s explicit path sets the
    thread scope to `a` around the construction, so `a`'s own callbacks run
    with `a` current. An allocator whose `alloc` allocates through the scope
    then recurses until the stack overflows, while `box(v, alloc : .Some(a))`
    (which calls `a`'s vtable directly) does not. `rc`'s explicit path
    (2026-10-22) takes the same swap and has the same limitation.
    `__yo_cell`/`__yo_atomic_cell` taking the allocator removes the
    difference
    (`issues/retired/2026-10-21-should-allocator-callbacks-run-outside-the-allocation-scope.md`).

**`ref_count(x)`** reads the count of the cell `x` holds (decision 11, which
renamed the builtin from `rc`, #1186).
- It accepts only `Rc` and `Arc`, the only counted types, and is a compile
  error on anything else.
- It is a debugging read: decision 27's clone elision may make it report
  fewer handles than the source text creates.
- The prelude's `rc` constructor claims the name `rc` in every module (no
  shadowing).

### 3.3 Auto-dereference

Explicit sharing must not mean writing `.*` everywhere.
- **`Deref` marker.** `Deref :: trait(Target : Type)` is a prelude marker,
  implemented by `Box`, `Rc` and `Arc` with `Target := V`.
  - It says "this type forwards members to its payload". Nothing is called
    at run time.
  - User types cannot implement it. The check identifies the trait by the
    prelude `Deref`'s key and accepts an impl only in the prelude and in
    compiler-generated code.
  - Landed in #1191.
  - **Amended 2026-11-15 (VERDICTS-63; Generation A landed in v0.2.79:
    the two traits, the cells' and `Array`'s impls, an owner's `.*`, and
    E0622 for a sized `Target` outside the prelude).** `Deref` carries
    `deref : fn(self : &Self) -> &Self.Target` and `DerefMut` carries
    `deref_mut : fn(self : &mut Self) -> &mut Self.Target`, chosen as
    `Index` and `IndexMut` are. A handle's (`Box`, `Rc`, `Arc`) `.*` is
    read natively; an owner's (`ArrayList`, `String`, `Array`) calls the
    projection. Outside the prelude an impl is accepted when its `Target`
    is an unsized type. Generation A is v0.2.79, Generation B (the
    `ArrayList` and `String` impls) v0.2.80
    (`issues/questions/deref-on-arraylist-and-string-trait-method-or-compiler-projection.md`).
- **`w.*` on a `Deref` type names its payload place** (`w->value` in C). On
  a raw pointer it stays the pointer dereference. In V5 this becomes the
  only reading, and `is_box_type` and the `*`-label tests move to the
  `Deref` check.
  - Through a raw pointer, field reads and calls of function-typed
    pointee fields auto-dereference, and method calls do not (E0610). A
    member name the pointer and its pointee both have is decision 32's
    clash error, which covers raw pointers (decision 36).
- **Resolution.** A member is looked up on the wrapper and on its
  payload, recursively through nested wrappers (`Rc(Box(T))` reaches `T`).
  - A name only one of them has resolves to that one.
  - A name both have is an error (decision 32). The error names
    `Rc.clone(w)` for the wrapper's member and `w.*.clone()` for the
    payload's.
  - **An owner's own member wins** (VERDICTS-63). The step from
    `ArrayList(T)` to `[T]` is R-PROBE's ordinary deref step, taken only
    when no earlier step applies. Decision 32 is the handles' rule.
  - So no order between the wrapper and the payload is ever needed to
    choose.
  - **The commonest clash is `clone`.** Every wrapper has it, and so does
    every cloneable payload. So `w.clone()` on an `Rc(ArrayList(T))` or an
    `Rc(String)` is the error, and the diagnostic and `yo fix` must offer
    both spellings.
  - The same rule holds in callee position: `w.items(i)`,
    `w.items(i) = v`, and `w.f(x)` for a function-typed payload field.
- **Hooks:**
  - fields: the label-miss arm of `evaluate_property_access`
    (`src/evaluator/exprs/property_access.yo`) rewrites `w.field` to
    `w.*.field`;
  - methods: `_try_find_receiver_method` (`src/evaluator/calls/function.yo`)
    retries with the receiver replaced by `w.*`.

  Codegen sees an ordinary chain.
- **Places.** `rc.n = v` and `rc.items.push(x)` write the shared payload.
  D3 carries over: in a file without the pragma, no write goes through an
  `Arc` root (`throw_if_write_through_atomic_root`). "Write" here covers
  every path that hands out an exclusive place, not just assignment: the
  `&mut`-argument binding sites (which the evaluator already routes
  through the same check), decision 20's `with`/`take`/`swap` lends, and —
  once V2b adds them — `&mut` projection yields. So
  `Arc(ArrayList(T)).with(i, ...)` is D3-rejected, not silently admitted
  (amended 2026-10-07, audit #1251 finding 4).
- **Writes through a `Box`** are plain writes, because the owner is unique.

### 3.4 Identity and resources are move-only values

A resource (a lock, a socket, a file, a thread handle) is a value that
cannot be copied.

- **Amended by decision 36 (2026-10-05).** After decision 36's
  Generation B, a type is move-only when it implements neither `Copy` nor
  `Clone`, and the `MoveOnly` marker below is deleted. The text below
  describes the V3 compiler as landed (#1217).
- **What is move-only.** A type is move-only iff it implements `Dispose`,
  or declares `impl(T, MoveOnly())`, or holds a move-only value in a field,
  variant payload, tuple element, array element or closure capture.
  - `Box(T)` is move-only iff `T` is. `Rc(T)` and `Arc(T)` never are:
    sharing a resource is what they are for.
  - `type_is_move_only` (`src/types/utils.yo`) derives it on demand. The
    hook `nominal_declares_move_only` is memoized per type key, generic
    impls match through `try_match_generic_impl`, and unforced pending
    impls are forced on first query. `type_implements_trait` answers
    `MoveOnly` from the same walk, and `_marker_name_of` knows the name.
- **One predicate.** Every move point, use-after-move, flow join, partial
  move and capture move keys on one predicate, `type_requires_explicit_copy`.
  V3 makes it true for move-only types, V2b widens it to the explicit-copy
  kind, and V2c adds `Rc`/`Arc`.
- **A copy is an error unless it is the last use.** The use-after-move
  error is E0901, and its note says why the type is move-only ("`Holder`
  holds a move-only value in its field `fd` (`Fd`): `Fd` implements
  Dispose"). E0907 ("moved on some paths") and the loop rule apply. The
  machinery already existed for owned arguments: `set_expr_as_consumed`
  (`src/evaluator/utils.yo`), the per-variable `consumed_at_token`, and the
  flow joins `merge_and_check_envs` and `check_loop_flow`.
- **Borrowing is free:** `f : &File` and `m : &mut Mutex(T)` need no
  move.
- **Generic code is checked per instantiation.** A generic body is
  re-evaluated with concrete bindings at each call
  (`create_specialized_function_inline`, `src/evaluator/calls/helper.yo`).
  So `ArrayList(File).get(i)`
  errors at the instantiation, with the std note anchored at the user's
  call (`_reported_at_user_call`). Collections give non-copying element
  access (decision 20).
- **To share a resource, spell it out:** `Arc(Mutex(T))`, `Rc(Receiver(T))`.
- **`Dispose` implies move-only.** It runs once, when the single owner's
  drop runs: the drop calls `dispose` first, then drops the fields. Rust
  has the same rule: `Drop` types are not `Copy`.
  Decision 45 (2026-10-13) renames the trait `Drop` and its method `drop`,
  makes an explicit call E0915, and adds the prelude's `drop(x)`.
- **Explicit copies.** A move-only type may implement `Clone`, and then
  `x.clone()` is the copy (`Sender.clone`).
- **OS handles do not move.** A resource that owns a `pthread_mutex_t` or a
  `CRITICAL_SECTION` (`__YO_THREAD_SYNC_TYPE`) is `struct(_cell : Box(State))` with `State`
  move-only. RAII guards hold a raw pointer into that cell, in std code
  under `pragma(Pragma.AllowUnsafe)`.
  - **This is the unique `Box` of V1 step 2.** An `Rc` cell cannot stand in
    for it, because `Rc(T)` is never move-only, so the resource would not
    derive move-only. That is why V3's std half follows V1 step 2 (§6).

### 3.5 The cell primitive is private

- **The primitives.** `Rc` and `Arc` are implemented on one heap-cell
  primitive: one allocation with the count header (`__yo_ref_header_t`,
  `plans/archive/RC_HEADER_SPLIT.md`), which is today's `ref(struct(...))`
  lowering. There are two variants, because codegen must know the count
  discipline statically:
  - `__yo_cell(V)`, with plain `++`/`--`, backs `Rc`;
  - `__yo_atomic_cell(V)` backs `Arc` and `std/imm`.
  - **Decided 2026-10-20 (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 5):** both
    primitives land as one named, compiler-only Generation A PR in the
    v0.2.71 (B12) cut, with no std use; V5 Generation A adopts them.
- **Who may use them.** Both are builtins usable only in a file with
  `pragma(Pragma.AllowUnsafe)` (decision 6). Safe code gets a reference
  type only by writing `Rc`/`Arc`.
- **As built, Generation A (decided 2026-10-23, `feat/yo-cell-primitive-gen-a`).**
  The points this section left open, decided as follows. The test file is
  `tests/yo_cell.test.yo`; the safe-file rejection is pinned in
  `tests/safe_code_structural_gates.test.yo`.
  - **A type builtin.** `__yo_cell(V)` and `__yo_atomic_cell(V)` evaluate to
    a type (`evaluate_cell_type`, `src/evaluator/types/struct.yo`), which is
    exactly `ref(struct((*) : V))` or `atomic(ref(struct((*) : V)))` in
    layout. Every existing lowering therefore applies unchanged: the header,
    `c.*` as the payload place, dup/drop (`++`/`--` against the atomic
    `fetch_add`/`fetch_sub`), `ref_count`, `__yo_rc_forget_payload`, the
    `type_id` dispose dispatch and D3.
  - **One type per `V`.** The builtin stamps its own name as the type's
    `constructor_func_id` and `[V]` as its type arguments, so `type_key`
    gives one C type per `V` wherever it is spelled, including after a
    generic `V` is substituted. The struct id is one per `V` as well: a
    payload the CTFE memo would take for an earlier cell's payload
    (`_ctfe_args_equal`) reuses that cell's id, otherwise the id is the
    builtin's name plus `type_key(V)`. The memo's equality treats a recursive
    declaration's self-shell as its final type, so `__yo_cell(Self)` inside
    `Node`'s declaration and `__yo_cell(Node)` after it are one type, as
    `Rc(Self)` and `Rc(Node)` are (two ids gave them two C types). The per-id
    registries (fields, derived markers) hold one entry per `V`.
    `is_cell_primitive_type` (`src/types/guards.yo`) reads the stamp.
    Diagnostics name it `__yo_cell(V)`.
  - **The payload is a run-time value.** `__yo_cell(Type)` and
    `__yo_atomic_cell(comptime_int)` are rejected at the type ("exists only
    at compile time"); a generic payload is checked at its instantiation.
    The names `__yo_cell` and `__yo_atomic_cell` are reserved for bindings
    (`is_reserved_binding_name`), the only reserved `__yo` names.
  - **The constructor is `__yo_cell(V)(v, alloc)`,** with `v : V` moved in
    and `alloc : Option(Allocator)`, both positional, both required (no
    default: the primitive is spelled explicitly, and its wrappers own the
    default). The evaluator checks `alloc` against the prelude's own
    `Option(Allocator)`. Codegen evaluates the payload, then `alloc`, once
    each, into temps. It then calls the cell's constructor
    `__yo_new_<C>(__yo_alloc_scope_t, V)`; only a cell's constructor takes the
    scope as a parameter, so no other C changes.
  - **The allocator.** `.Some(a)` passes `{a.ctx, a.vtable}` to
    `__yo_rc_alloc_scoped`, which calls `a`'s vtable directly with the
    caller's scope still current, as `box` does. There is no scope switch,
    so the cell adds no recursion of its own: built outside any
    `with_allocator` scope, an allocator whose callback allocates through the
    scope does not recurse. Built inside `with_allocator(a, …)`, the
    callback's allocation goes to `a` again and the stack overflows, exactly
    as `box(v, alloc : .Some(a))` does there; the contract stays option 1 of
    `issues/retired/2026-10-21-should-allocator-callbacks-run-outside-the-allocation-scope.md`
    (a callback must not allocate through the scope).
    `.None` is the current `with_allocator` scope, else the global
    allocator. The block layout is the one `Rc` cells use: the tag bit in
    `ref_count` plus the 16-byte owner prefix, so `__yo_rc_free` releases
    either.
  - **The payload is a mutable place.** A write through `c.*` is legal, as
    through any `ref` object. Decision 46's read-only rule (E0919) belongs to
    the `Rc` wrapper, not to the cell. D3 applies to an atomic cell as it
    applies to every atomic object.
  - **Send, Sync and the collector add nothing new.** They are derived as
    for `ref` objects: a `__yo_cell` is neither `Send` nor `Sync`, and a
    `__yo_atomic_cell` is both iff `V` is `Sync`. The primitive itself has no
    `Send`/`Sync` bound, so `Arc`'s wrapper keeps its `where` clause. A
    non-atomic cell is a collector node iff `can_type_form_rc_cycle`; an
    atomic one never is. Decision 48 removes the collector, so it gets no
    work here.
  - **The gate** is on the type, so a construction and an annotation are
    both rejected outside an unsafe-capable file. The prelude declares
    `pragma(Pragma.AllowUnsafe)`, so V5's prelude wrappers may use the cell.
    The error carries no code, like the other unsafe-capability gates (the
    raw-pointer, union-read and destroying-builtin rejections).
  - **Left to V5, then taught to the seed (v0.2.71, `feat/v5-seed-predicates`).**
    The cell is the storage V5's wrappers hold, not the wrappers' semantics.
    The compiler identified `Rc`, `Arc` and `Box` by their stamped names plus
    their shapes (`is_box_type`, `handle_payload_is_read_only`,
    `unique_box_payload_type`), and a wrapper whose only field is
    `_cell : __yo_cell(V)` is none of those shapes. V5 Generation A
    (v0.2.72) rewrites the wrappers as follows, so the seed it builds on must
    already lower that shape (`Box` does not change; it is not a cell):

    ```yo ignore
    Rc :: (fn(comptime(V) : Type) -> comptime(Type))(newtype(_cell : __yo_cell(V)));
    Arc :: (fn(comptime(V) : Type, where(V <: (Send, Sync))) -> comptime(Type))(newtype(_cell : __yo_atomic_cell(V)));
    ```

    The compiler half is a Generation A of its own in the v0.2.71 cut,
    compiler only: nothing in std or src uses the shape, so every new arm is
    dead in the tree and the emitted C of `src/main.yo` is byte-identical.
    - **The view.** `cell_handle_view(t)` (`src/types/guards.yo`) answers a
      `CellHandleView(cell, payload, is_atomic)` for a newtype (not a `ref`)
      whose one field is labelled `_cell` and is a cell primitive.
      `is_counted_handle_type` (a `ref` object, an atomic object or a view)
      and `is_atomic_counted_handle_type` (an atomic object or an atomic
      view) replace the "is this a handle" idiom.
    - **D1, name-free.** The recognition does not read the name. Only an
      unsafe-capable file can spell the field type, so any newtype over a
      cell is a shared, counted handle and giving it `Rc`/`Arc` semantics is
      sound. A user's `pragma(Pragma.AllowUnsafe)` newtype over a cell is
      therefore a read-only handle too. The wrapper patterns `Rc(p)`/`Arc(p)`
      stay name-gated (`_is_wrapper_ctor_name`).
    - **D2, `Deref` on a view.** A view in an unsafe-capable file may
      implement `Deref` (`_throw_if_deref_impl_outside_prelude`), so
      auto-dereference is testable before std moves. Auto-dereference of a
      view forwards to its cell's payload, the place `h.*` reads, whatever
      `Target` the impl names (`deref_target_type`): the impl's `Target` is
      not compared with the payload, so a misnamed one cannot send
      auto-dereference to a type the handle does not hold. (Superseded
      2026-11-15, VERDICTS-63: with a required `deref`, a misnamed `Target`
      no longer type-checks, so `TMisnamed` becomes a type error at the
      impl.)
    - **D3, the non-handle atomic types are `struct`s.** `Mutex`, `RwLock`,
      the `Atomic*` types and the rest become `struct(_cell :
      __yo_atomic_cell(State))` at V5, not newtypes: a newtype would make
      `m.*` a read-only view of the state.
    - **What each predicate learned.** Each one is "old shape or view":
      - `h.*` has the payload's type, is a run-time place and needs no
        `unsafe` (`evaluate_property_access`), and lowers to the cell's `*`
        field behind the handle's C value, the cell pointer
        (`generate_field_access`);
      - `ref_count(h)` reads the cell's header, atomically for an atomic
        view (it folded to the constant `1`); `is_rc_type` is not widened,
        because its dup/drop users would change the C;
      - the dup/drop pair optimizer cancels a view's pairs as an `Rc`'s
        (`value_type_with_rc` in `src/evaluator/exprs/begin.yo` excludes a
        view as it excludes a `ref` object): a view is one cell pointer in
        C, so an aliasing copy shares the source's count and `ref_count`
        after `g2 := g` agrees with `Rc`'s (`tests/cell_handles.test.yo`
        compares the two);
      - `Option` of a non-atomic view keeps the one-pointer niche and of an
        atomic one the tag (`_is_nullable_payload_type`);
      - the payload is read-only through the handle: E0919 for both kinds
        (`is_box_type` for the non-atomic one, `handle_payload_is_read_only`
        for both), and D3 for the atomic one, rooted
        (`get_atomic_object_root_type`) or through a hop (`place_cell_hops`);
        the handle's own field `h._cell` is a field of a value, not a step
        through the handle; a `&mut` local lend (a borrow binding or a
        `&mut` match scrutinee) of a place behind any handle is E0919 or D3
        as the write itself would be
        (`issues/fixed/2026-10-24-a-mut-match-scrutinee-writes-through-an-rc-or-an-atomic-object.md`,
        which the old shapes had too);
      - a borrow of `h.*` pins the handle (the local-borrow pin), a future
        may hold a `&` place through it, the global-lend and `ref` argument
        checks and the method-entry borrow asserts treat it as a handle,
        the local-borrow place model leaves at it (`_lb_is_cell_type`), and
        decision 47's walks (`place_root_binding`, `_place_root_variable`)
        count `h.*` as a step through the handle, not a write of the
        binding;
      - `dyn(h)` dispatches to the payload and is not boxed a second time; a
        `Dyn(…, Send)` takes only the atomic view, and an atomic view is a
        box unless its payload is a `ref` struct or another view, as an
        `Arc` is (`is_boxed_type`: an `Arc` of an atomic `ref` enum is boxed
        too); the wrappers, the
        vtable's retain/release and `downcast` read the cell behind the
        handle;
      - the pattern helpers look through a view (`box_inner_type`,
        `is_pattern_cell_type`, the witness's `Rc`/`Arc`), and a
        look-through hop reads the cell's `*` field;
      - the explicit-copy audit and the `rc`-write report name a view `Rc`
        or `Arc`.
    - **Tests.** `tests/fixtures/cell_handles.yo` (unsafe) declares test-local
      handles over both cells, `tests/cell_handles.test.yo` (safe) uses them,
      one test per predicate, and `tests/internal/types_guards.test.yo`
      covers the predicates on hand-built types. A test file cannot declare
      its own `Rc` (a prelude name cannot be shadowed), which is why the
      recognition is by shape. A safe file spells a local borrow of the
      payload through auto-dereference (`&h.x`): a written `*` hop there was
      rejected for every handle until decision 43's N1d (O9, 2026-11-02)
      (`issues/fixed/2026-10-24-a-local-borrow-through-a-written-rc-deref-is-rejected-as-a-pointer-dereference.md`).
    - **The private `_cell` shadows a payload field of the same name:**
      `w._cell` names the wrapper's field before auto-dereference runs. This
      is already true for `Box`, and E0405 rejects the access outside the
      declaring module.
    - **Generation B (v0.2.74, with V5's).** Delete the old-shape arms (the
      `*`-label and `Rc(`-name arms of `is_box_type`, `is_boxed_type`, the
      pattern helpers and `handle_payload_is_read_only`, and its `Arc(` arm),
      keeping only `cell_handle_view`.
- **`Box` and buffers are plain allocations, not cells.** `Box`, `String`
  and collection buffers are owned by their value: no header, no count.
- **A cell is a cycle-collector node; a value is not.**
  - Values are traversed inline, buffers and `Box` included.
  - An `Rc` cell is one node with one count and one `traverse_fn`.
  - A cell is tracked only if its payload can reach an `Rc`
    (`can_type_form_rc_cycle`, which walks values inline and stops at
    atomic cells).
- **`Dispose` and `Trace` for a collection** live on its private buffer
  type, which is move-only. The public value drops the buffer, which frees
  the elements.

### 3.6 Traits

- **The `Rc` marker trait is deleted** (#1188), and the name now belongs to
  the `Rc(T)` wrapper. `Dispose` implies move-only. `Trace` is a traversal
  that any type may define.
- **`Acyclic`** keeps its meaning. A type that reaches no `Rc`/`Arc` is
  acyclic by construction.
- **`Send` and `Sync`** (§3.8). `Rc` is neither. `Arc(T)` is both when `T`
  is `Send` and `Sync` (amended 2026-10-07, second audit #1264 finding 2). A value
  is `Send` iff every field is. A move-only value follows the same rules: a
  `File` is `Send`, and a `Mutex(T)` is `Sync` when `T` is `Send`.
- **No isolated transfer** (decided 2026-10-20, deleted 2026-10-21 at
  v0.2.68, `plans/archive/MACRO_AND_ISO_REMOVAL.md` Part A). Data that
  crosses threads must itself be `Send`; an `Rc` graph is thread-local, and
  `Rc.try_unwrap` takes the value out of a uniquely held handle. There is no
  runtime uniqueness walk.
- **Reflection** keeps its names and changes its reading:
  - `Type.contains_rc_type` means "reaches a non-atomic cell";
  - the `Var.*` introspectors were deleted with the isolated transfer
    (2026-10-21).

### 3.7 `Dyn`, closures, async

- **`Dyn(Trait)`** is a uniquely owned erased cell (decision 7).
  **Superseded 2026-11-05/06 by decision 49:** `Dyn(Trait)` is an unsized
  type (beside `[T]`, `str` and unsized struct tails; generics opt in with
  `generic(T : ?Sized)`) that lives only behind a pointer (`Box`, `Rc`,
  `Arc`, `Weak`, `ArcWeak`, `&`, `&mut`); `dyn` erases the pointee of a pointer the program built
  (`dyn(Box.new(v)) : Box(Dyn(Trait))`), and nothing auto-boxes. The
  bullets below describe the model before that decision.
  - `dyn(v)` moves `v` in. It is explicit-copy with a `clone` vtable slot,
    and move-only otherwise. Today's retain/release slots
    (`docs/en-US/DYN_DESIGN.md`) are what makes a copy alias; V2b removes
    them.
  - Sharing a trait object is `Rc(Dyn(Trait))` or
    `Arc(Dyn(Trait, Send))`.
  - A borrowed trait object is `&Dyn(Trait)` / `&mut Dyn(Trait)`, with no
    allocation, from decision 43's phase; `Dyn` is not a DST (decision 44).
  - Each impl method is reached through a wrapper defined with the vtable
    slot's signature: `void* self_ptr` plus the trait's parameter types
    (`_wrapper_params` and `generate_dyn_wrapper_functions` in
    `src/codegen/functions/dyn.yo`). So parameter conventions never change
    a slot's shape.
- **Closures** (decisions 22 and 23).
  - A closure's kind follows its captures.
  - A closure literal passed to an `f : &Impl(Fn(…))` parameter cannot
    escape, so it borrows its captures.
  - An escaping closure (by-value parameter, local, store, return, spawn)
    owns them: a captured explicit-copy variable is moved in at its last
    use, and otherwise needs an explicit `.clone()` first.
  - A closure body may not write or move out of its captures. State that
    changes goes through an `Rc` capture or a `&mut` parameter.
- **Async** (§3.13). Futures and `JoinHandle`s are move-only, and a future
  that borrows is second-class. The runtime stays single-threaded.

### 3.8 Threads: `Send` by move, `Sync` for sharing

Today `Channel(String)` is E0602 ("String does not implement Send"), because
today's `Send` means "may be shared across threads". The plan splits the two
notions, as Rust does:

- **`Send`: the value may be moved to another thread.** A value is `Send`
  iff it reaches no `Rc`, no raw pointer (unless its type opts in under
  `pragma(Pragma.AllowUnsafe)`, decision 38 E) and no type carrying a
  negative `!(Send())` marker (`Io`, `JoinHandle`) — stated in full
  2026-10-07, second audit #1264 finding 5; "reaches no `Rc`" alone contradicted
  38 E. Moving a `String` or a collection hands over its only owner, so
  `Channel(String)` and `Channel(ArrayList(T))` work, with no isolation
  walk and no copy.
- **`Sync`: copies of the value may be read from several threads at once.**
  This covers atomic cells (`Arc`, `Atomic*`, `Mutex`, `std/imm`), plain
  data, uniquely owned buffers whose elements are `Sync`, and values
  composed of them.
  - `Arc(T)` requires `T <: (Send, Sync)` (amended 2026-10-07, second
    audit finding 2; the first text required `Sync` alone). `Sync` covers
    the concurrent reads. `Send` is needed because the LAST handle may be
    dropped on any thread, and `T`'s `Dispose` then runs there: Rust's
    `Arc<T>: Send + Sync` requires `T: Send + Sync` for the same reason.
    Decision 38 E lets a type opt into `Sync` without `Send`, or declare
    `!(Send())` while structurally `Sync`, so the hole is expressible, and
    every `Sync` type in std today is also `Send`, so the wider bound costs
    nothing.
  - `Mutex(T)` requires `T <: Send` and is itself `Sync`.
  - `Arc(String)` and `Arc(ArrayList(T))` are legal read-only sharing.
- **Rust's thread rule.** No wrapper moves a non-`Send` graph to another
  thread: it stays where it is, and `Rc.try_unwrap` takes the value out of a
  uniquely held `Rc`. The isolated-transfer type that was the explicit "fail
  if shared" transfer was deleted on 2026-10-21
  (`plans/archive/MACRO_AND_ISO_REMOVAL.md` Part A).
- **`Arc` reads** need no new mechanism: auto-dereference yields a borrowed
  place, and the `Sync` bound makes copying a field out safe.

This renames today's `Send` to `Sync` at the `Arc`/`Mutex`/`RwLock`
bounds, plus a wider `Send` for the transfer points. D1, D2, D4 and D9 of
`PARALLELISM_RULES.md` keep their shape (decision 8, V3).

### 3.9 `std/imm/` becomes a separate package

> **Superseded 2026-10-09 (maintainer decision):** `std/imm/` was deleted
> outright, with its `tests/imm_*` files, `tests/codegen-bootstrap/imm_map_entries_shell.yo`
> and `docs/*/IMMUTABLE_COLLECTIONS.md`, to be revisited later. V5 no longer
> moves it anywhere; the text below records the earlier plan.

`std/imm/` (`string`, `list`, `vec`, `map`, `set`, `sorted_map`,
`sorted_set`; 4,300 lines) is the atomically counted, immutable,
structurally shared family.
- **Its only remaining role is persistence:** an update yields a new
  version that shares structure with the old one (undo stacks, snapshots).
  Concurrent reads no longer need it, since `Arc(ArrayList(T))` covers
  them.
- **Nothing depends on it.** No `src/` or other `std/` module imports it;
  only its own tests, the docs and a few `src/` comments mention it.
- **So it leaves std at V5** (decision 9, revised 2026-10-05) and becomes a
  standalone package.
  - Its types are rewritten as values over atomic cells at that point
    anyway, so it moves once, already in the final language. A package may
    use the cell primitive in a `pragma(Pragma.AllowUnsafe)` file
    (decision 6).
  - **It stays in CI** as a vendored package, built and tested like
    `vendor/markdown_yo`. It has been a useful compiler stress test:
    generic recursion, cache keys and atomic counts. Several fixed issues
    and `src/` comments trace bugs to `std/imm/map.yo` and `sorted_map.yo`.

### 3.10 Exclusivity: static by default, `RefCell(T)` for the dynamic case

Rust's `RefCell` guards a borrow that is alive while a write happens. Safe
Yo's borrows are all second-class:
- a `&`/`&mut` argument for one call;
- a local `&`/`&mut` binding for its live range;
- a projection for its expression;
- a borrowed `for` for the loop.

Each kind of root gets its own check:

- **Value-rooted places are checked statically and completely.** Under
  unique ownership, a place rooted in a value local is reachable only
  through that local. So decision 18's rules and decision 28's argument
  exclusivity are enough, and these writes need no run-time check.
- **Places reached through an `Rc`/`Arc` keep a run-time flag.**
  - The cell header carries the borrow marks. Decision 28 needs both shared
    and exclusive marks, which a single `borrow_count` cannot express.
  - A write through the cell, or an exclusive acquire whose path crosses
    it, asserts that no conflicting mark is held
    (`__yo_borrow_assert_unborrowed`).
  - On an `Arc` cell the marks are atomic (stated 2026-10-07, second audit #1264
    finding 9): `&` lends through different handles run on different
    threads at once, and a non-atomic shared count would race.
  - That is `RefCell::borrow_mut`'s panic with no annotation, so a plain
    write through `Rc(T)` is sound (decision 4). The assert and the
    mutation mask behind it are the Law of Exclusivity in
    `src/codegen/functions/generation.yo`.
- **The assert moves to the write site.**
  - **Today:** it is emitted at function entry for every cell-typed
    parameter the body may mutate, and skipped for closures and async
    state machines.
  - **V1:** it is emitted at each write through an `Rc` (a field store, a
    `self : &mut Self` call, an index place), which covers closures and async
    uniformly. The entry-time emission (`_maybe_emit_method_entry_borrow_assert`)
    stays for `ref(struct)` parameters until V5.
- **Module-level roots** have no header. They keep the static arm of
  `require_valid_ref_argument_places` (`src/types/flowability.yo`), which
  rejects a `&mut` argument into a module-level container, whatever the
  callee. A local borrow of a module-level root is rejected if its live
  range contains any call or `await` (decision 18, rule 3).
- **The borrowed-`for` guard splits by path.** `__borrow_guard` in
  `std/prelude.yo` calls `__yo_borrow_acquire` unconditionally today, and
  after V2b a value collection has no header. So:
  - a place reached through an `Rc` deref keeps the guard on that cell;
  - a purely value-rooted place needs no guard;
  - a module-level root follows rule 3 above.
- **What V2b removes.** The automatic assert before `realloc`/`free` in an
  object method (`_maybe_emit_auto_borrow_assert`) goes with the
  collections' headers. `pragma(Pragma.StrictBorrow)` is deleted (decision
  41: strict is the only mode).
- **At V5** `require_valid_ref_argument_places` keeps only its `Rc`/`Arc`
  and module-level arms.

- **The static verdict is the only mode; the dynamic check is spelled
  `RefCell(T)`** (maintainer decisions 2026-10-10, decisions 41 and 43).
  At every write through a shared handle and every mutating-method entry
  on a cell, the Stage-1 mutation summaries
  (`src/evaluator/effects/mutation_summary.yo`) decide one of three
  outcomes:
  - **(a) Proved safe** — no conflicting borrow can be live: a plain
    write, no assert, no mark traffic (backlog/CODEGEN_PERFORMANCE.md CP2c).
  - **(b) Proved conflict** — a borrow of the same place is live and a
    callee's summary writes it (the canonical case: a borrowed `for` whose
    body reaches `push` on its own container): a compile error.
  - **(c) Undecidable** — the body passes through a `Dyn`, a function
    value, a callee with no summary, or a second handle the summary cannot
    relate: a compile error naming the two repairs, prove it (restructure
    so the summaries can see the write) or spell it (`RefCell(T)` in the
    type, or `Rc.get_mut` for a uniquely held handle, decision 46).
  - There is no `pragma(Pragma.StrictBorrow)`: strict is the default and
    the only mode.
- **`Rc(T)`'s payload is read-only through the handle** (decision 46,
  amended 2026-10-14; this replaces "`Rc(T)` is writable only in outcome
  (a)"). A write through a plain `Rc` is a compile error whatever the
  summaries prove; the error names the three doors, Rust's:
  - `RefCell(T)` in the payload's type, for shared mutation;
  - `Rc.get_mut(h : &mut Rc(T)) -> Option(&mut T)`, `.None` unless the
    count is 1;
  - `Rc.make_mut(h : &mut Rc(T)) -> &mut T` (`T <: Clone`), which clones
    the payload into a fresh cell when it is shared.

  The outcomes (a)/(b)/(c) above now classify the writes that remain
  possible, those to value places and through `RefCell`'s entries (where
  (a) elides the run-time check); a plain `Rc` handle is no longer one of
  them. The cell
  header carries **no borrow marks** and a lend through a plain `Rc` sets
  none, so `Rc(T)` costs what Rust's `Rc<T>` costs (backlog/CODEGEN_PERFORMANCE.md
  CP2d).
- **`RefCell(T)`** (`std/sync`, beside `Mutex(T)`: `Mutex` blocks,
  `RefCell` panics) holds the shared/exclusive marks and asserts them. Its
  API is closure- and projection-shaped, never a guard value (decision 38
  A): `with(body : Impl(Fn(v : &T) -> R))`,
  `with_mut(body : Impl(FnMut(v : &mut T) -> R))`, and the projections
  `get() -> &T` and `get_mut() -> &mut T`. The two projections are
  **expression-scoped**: the mark is acquired at the projection and
  released when the enclosing expression ends, so `cell.get_mut().field = x`
  is Rust's `cell.borrow_mut().field = x` while binding one
  (`r := cell.get_mut()`) is an error naming `with_mut` — a bound
  projection would hold the mark to its last use, a guard in all but name.
  This is the one exception to decision 43's "a projection result is
  bindable", and it holds whether the cell is reached through an `Rc`
  deref (no pin is taken beyond the expression) or sits inside a plain
  value (`issues/questions/refcell-inside-a-plain-value.md`: the
  expression is rooted at the value's place). A conflict panics at
  `with_mut`/`get_mut` entry as `RefCell::borrow_mut` does. `RefCell(T)` is `Send` iff `T <: Send` and never `Sync`;
  `Arc(RefCell(T))` is rejected; `Arc(Mutex(T))`/`Arc(RwLock(T))` stay the
  cross-thread forms (decision 5, D3). Whether a `RefCell` may sit inside
  a plain value, not only behind `Rc`/`Arc`:
  `issues/questions/refcell-inside-a-plain-value.md` (recommendation: yes,
  anywhere, verifier-excluded).
  **Projection form under review at N3 (2026-11-02, Fable consultation,
  VERDICTS-13 §8):** `get()`/`get_mut()` were split out of decision 43
  step 2's N1d — they have no v0.2.74 consumer (B5 put std and src on
  `with`/`with_mut`) and no seed relevance. Their shape is decided at N3
  (v0.2.75); the recommendation is Rust-style guard values (an
  origin-carrying struct whose `Drop` releases the mark, so the release
  rides the deferred drops and runs on unwind) instead of the
  expression-scoped projection and binding ban above.
- **Why a type and not a per-site marker.** A marker leaves every `Rc`
  cell carrying marks because some site elsewhere might write; the type
  makes the fact modular: it works across static libraries, and a struct
  definition shows which fields are dynamically checked. (It does NOT by
  itself narrow the cycle collector's tracking predicate: an outcome-(a)
  write through a plain `Rc` can complete a cycle with no `RefCell`
  anywhere — §3.12.)
- **A `&T` lend means "unchanged" only for `RefCell`-free types**
  (interior mutability, Rust's `&` over `UnsafeCell`); the verifier
  excludes `RefCell`-reaching values as it excludes `Rc` (§3.12).
- **Decision 21's trees need nothing**: immutable after construction they
  stay `Rc(struct(...))`; the mutable registries among the compiler's
  ~3,000 `ref` trees get `RefCell` at V4/V5, classified once per tree, and
  the written contexts that only one call tree reaches become `&mut`-threaded
  values instead (V5 part B's class L, VERDICTS-18 §C).
- **Rollout** (the VBD implementer, 2026-10-10): the error cannot turn on
  before std, `src/` and tests stop relying on the run-time mark.
  - **Generation A** (with V1's write-site work): `RefCell(T)` lands; the
    compiler classifies every write through an `Rc`/`Arc` handle as
    (a)/(b)/(c) and reports the census (a `YO_AUDIT_*` knob, like the V3b
    marker audit) without rejecting (c); the run-time assert stays for
    (c).
  - **Generation B** (on the seed carrying A): the sweep wraps each (c)
    site's payload in `RefCell(T)` or restructures it so the summaries
    prove it; then (c) is the error everywhere.
  - **`ref(struct)` handles** are outside this rule until V5: they keep
    the entry-time assert (`_maybe_emit_method_entry_borrow_assert`), and
    V4/V5's per-tree classification decides for each: immutable (a plain
    struct, or a read-only `Rc(S)`), linear (an owned value threaded as
    `&mut S` where it is written), or shared (`Rc(RefCell(S))`); V5 part B
    has the procedure. Generation A's census counts them separately.
  - **The V1 determinism tests** (a closure and an async body mutating a
    captured `Rc(ArrayList(T))` under a `for`) flip in Generation B from
    "panics" to "compile error, or a `RefCell` that panics".
- **Tests:** an over-elision canary for (a); compile-error tests for (b)
  and (c), c's naming `RefCell(T)` and `Rc.get_mut`; a `RefCell` conflict
  panics (a closure and an async body calling `with_mut` under a live
  `with`); `RefCell(T)` fails `Sync` and `Arc(RefCell(T))` is rejected.
  **Ratchet:** backlog/CODEGEN_PERFORMANCE.md CP0's "asserts executed" counter,
  which after this rule counts `RefCell` `with_mut`/`get_mut` entries.

**The run-time check has one spelling, `RefCell(T)`; outside it the check is
static.**

### 3.11 Explicit allocators

The landed model (`plans/reference/EXPLICIT_ALLOCATORS.md`) carries over:
an allocator decides where a block lives, ownership decides when it dies,
and every free routes through the owner prefix.

- **The scope places cells and buffers, and only those.** A plain struct,
  enum, tuple or array allocates nothing. The scope applies wherever a block
  is created:
  - `box`/`rc`/`arc`;
  - a collection or `String` buffer (through `current_allocator()`);
  - a `Dyn` cell or an async state machine.
  - **(2026-10-24, reversed by the maintainer)** There is no scope: a
    creation without `alloc :` goes to the global allocator
    (`plans/reference/ALLOCATOR_PLACEMENT.md` B1/B2).
- **An explicit `clone()` lands where its source lives**, not in the
  current scope. This is today's `ArrayList.clone` rule
  (`std/collections/array_list.yo`), as in Rust's `Vec<T, A>: Clone`, and
  growth also reallocates through the owner. It is decision 12.
- **Arenas.** A value built in an arena keeps its blocks there until it
  dies. Moving it out is an explicit `clone_in(alloc)` (Rust's
  `to_vec_in`/`collect` model), added with V2b's `new_in` → `alloc`
  decision. `Arena.deinit` keeps panicking while a block is live.
  - **(2026-10-09, std/arena kept after review)** This bullet said
    `with_allocator(Allocator.global(), () => v.clone())`. That contradicts
    decision 12: `clone()` lands where its source lives
    (`ArrayList.clone` and `HashMap.clone` use `self.allocator()`), so the
    clone stays in the arena and the V2b test below would panic at
    `Arena.deinit`.
  - **(2026-10-09, std/arena kept after review)** Follow-up: `scoped` and
    `with_allocator` should take an `FnOnce` body (decision 37), so a body
    can move a captured value out.
    - **(2026-10-24)** Moot: `scoped` and `with_allocator` are deleted
      (`plans/reference/ALLOCATOR_PLACEMENT.md` B1).
  - **(2026-10-24, std/arena deleted by the maintainer)** std ships no
    arena until `plans/backlog/ZIG_STYLE_ALLOCATORS.md` A1/A3; the rule of
    this bullet (blocks stay where they were placed, `clone_in` moves them
    out) is unchanged, and the V2b test below uses a counting allocator.
- **Placing one cell** uses the constructors' `alloc` parameter (§3.2), an
  ordinary defaulted parameter rather than D2's rejected `alloc_in`
  keyword.
  Containers keep `new_in`/`with_capacity_in` for now; moving them to the
  same `alloc` parameter is a separate decision.
  - **(2026-10-24, decided)** They move: `plans/reference/ALLOCATOR_PLACEMENT.md`
    B2 (v0.2.72) gives the containers the defaulted `alloc` parameter,
    deletes `new_in`/`with_capacity_in`, and adds `clone_in`.
- **`Allocator` and `AllocatorVTable` live in the prelude** (done in two
  generations, #1188 and #1207). `std/allocator.yo` keeps the methods,
  `with_allocator`, `current_allocator` and the global vtable.
- **std internals.** `_ScopeGuard` and `Arena` become move-only values in
  V3. `Allocator` stays a plain two-word value.
  - **(2026-10-09, std/arena kept after review)** `Arena` does not take the
    `struct(_cell : Box(State))` recipe of §3.4 and V3's std half: its state
    is pooled and outlives the handle (a stale `Allocator` copy may still
    reach it), so no handle may own it. It stays a move-only
    `struct(_state : *_ArenaState, _gen : usize)` with `Dispose`; `_gen` is
    the incarnation that tells a dead arena's handle and `Allocator` copies
    from the next arena reusing the state
    (`issues/fixed/a-deinit-arenas-handle-aliases-the-next-arena-that-reuses-its-state.md`).
  - **(2026-10-24)** Moot: `std/arena` is deleted (maintainer decision),
    so the exception is gone; `ZIG_STYLE_ALLOCATORS.md`'s allocators are
    written on V3's terms.
- **Owner bits.** Cell headers keep the `__YO_RC_TAG` bit. When V2b gives
  the collections private buffers, the
  per-container owner bits (the capacity word, `_tombstones`, the
  `std/imm` length words) may move to the buffer. That is a simplification to
  measure then.
- **Interface version 2** (after V2b, §6): an alignment parameter on
  `alloc`/`realloc`, and `free` told the block's size and alignment, so
  Zig-style allocators (aligned, page, pool, slab) fit.

### 3.12 What gets simpler

- **The verifier.** Aliasing exists only through `Rc`/`Arc`, so every other
  value is pure.
  - `requires(distinct(a, b))` (#1107) and the list-alias tracking in
    `src/verifier/vc.yo` (`list_alias_locals`, `distinct_pairs`) go away
    once the collections are values.
  - An `Rc(ArrayList(T))` parameter is outside the verifier subset.
- **The cycle collector.** Only `Rc` cells whose payload reaches an `Rc`
  are tracked; values, `Box` trees and collections are never tracked, and
  a declared `Acyclic` exempts a type (decision 21's trees). A cell can
  only point at values older than itself, so a cycle needs a later write
  through a shared handle — but such a write is NOT confined to `RefCell`/
  `Mutex`/`RwLock`: §3.10's outcome (a) admits a plain write through an
  `Rc` wherever no borrow is live, and two cells whose only handles are
  each other's fields (`a.*.child = b; a.*.child.*.child = a;`, each write
  proved exclusive because the count is 1 through a field) form a cycle no
  `RefCell` ever sees. So the type-level predicate stays "reaches an
  `Rc`"; the refinement is backlog/CODEGEN_PERFORMANCE.md CP2e's whole-program
  scan of write sites (a `RefCell`/`Mutex`/`RwLock` write, or an
  outcome-(a) write, into a field of the payload that reaches an `Rc`).
  **Open:** whether outcome (a) can be strengthened to a cycle-free proof
  (it is exclusivity against borrows, not an absence-of-other-handles
  proof) — until it is, no cell is untracked on (a)'s account.
  **Superseded by decision 46 (2026-10-14):** once a plain `Rc` admits no
  write, a cycle needs a write through `RefCell`/`Mutex`/`RwLock`, because
  `Rc.get_mut` and `Rc.make_mut` write only into a cell whose count is 1,
  which no other handle can reach. So the tracking predicate can narrow to
  "reaches a `RefCell`/`Mutex`/`RwLock` whose payload reaches an `Rc`".
  That narrowing is a follow-up of decision 46's Generation B, measured on
  its own; until it lands, the predicate stays "reaches an `Rc`".
  **Superseded by decision 48 (2026-10-21):** the collector is removed in
  stages behind `Weak` and the debug-allocator leak oracle; the predicate
  is deleted, not narrowed.
  - The compiler's trees have `Rc` children (decision 21), so V4 makes
    `can_type_form_rc_cycle` honour a declared `Acyclic`. Trees with no
    back edges then stay untracked.
  - Its codegen callers have no `Environment`, so the impl is recorded as a
    flag on the type when it is checked.
- **Agent-written code.** Action at a distance needs an `Rc`/`Arc` in a
  type, and every borrow is written in the signature.

### 3.13 Async: futures, handles, and borrowing across an await

Confirmed by the maintainer 2026-10-03 (#1169): decisions 13 and 14.

Today four async shapes are shared:
- **A future** is a heap state machine with a non-atomic count, and may be
  awaited several times ("Multi-Await", `docs/en-US/ASYNC_AWAIT.md`).
- **A `JoinHandle(T)`** is `ref(struct(__future))`, and copies share it.
- **`Waker`** is an `atomic(ref(...))`. **`Park`**, the async `Mutex`,
  `Channel`/`Sender`/`Receiver` and the five stream adapters are
  `ref(struct(...))`.
- **An effect bundle** is copied into a future bitwise
  (`__yo_future_set_bundle`, `src/codegen/types/generation.yo`).

Four std methods return a future whose body mutates the receiver:
`Stream.next`, the async `Mutex.lock`, `JoinHandle.join` and `Park.wait`.
Today that works only because `self` is a reference. A `&mut` binding cannot
be captured, so the design below gives these futures a second-class form
instead.

- **A1. A future is a move-only value.**
  - Every state-machine type and `IoFuture` carry `MoveOnly`.
  - `io.await(f, io)` and `io.spawn(f, io)` consume `f`, and `io.state(f)`
    borrows.
  - `io.await` moves the result out, so a move-only `T` works.
  - This deletes multi-await, the per-await result dup, and the
    second-spawn bundle rule (`plans/archive/ASYNC_IO_API_AUDIT.md`, A3). V3
    re-checks `__yo_started_child`.
  - **As built (2026-10-12, A1).**
    - **Which types.** A value whose type is a `SomeT` requiring the
      `Future` trait (`Impl(Future(T, E))`, and `IoFuture`, which is
      `Impl(Concrete(__yo_io_future_t), Future(i32))`) is move-only
      (`_is_future_value`, `src/types/utils.yo`).
    - **The prelude.** `await`/`spawn` take `fut : Impl(Future(T, E))` by
      value, `state` takes `&Impl(...)`, and `async` takes
      `action : Impl(FnOnce(e : E) -> T)` (decision 37's slot). The by-value
      slot is what fixes
      `issues/fixed/an-io-async-body-disposes-a-captured-move-only-value-twice.md`:
      the body owns its captures instead of borrowing them while the state
      machine copied them.
    - **Codegen.** The await moves the result out of the future and marks
      it `state = -3` (result taken), so the future's dispose no longer
      drops it; then it releases the future. Every await in a state machine
      goes through `__yo_await_slot`, which owns the awaited future, so
      `__yo_started_child` is deleted: the abort hook always aborts the
      slot's future, because nothing else can hold it. `io.spawn` moves the
      caller's reference into the `JoinHandle` (no extra count) and always
      sets the bundle (a spawned future is always cold).
    - **Capture lists on `io.async`.** An `io.async` body that awaits a
      captured future moves it out, which needs a by-value capture list
      (`io.async({ f }(io : Io) => io.await(f, io))`; an implicit capture is
      E0913, decision 37). A by-value list is accepted on an `io.async`
      body, and since A2 a borrow entry is too.
    - **Sharing a task.** Several waiters join one task through its
      `JoinHandle` (`io.await(h.join(io), io)`), which stays a shared `ref`
      struct until A3. The tests that awaited one future from two tasks, or
      spawned and then awaited it, were rewritten that way; the "spawn or
      await an already-aborted future" cases are unreachable and deleted.
    - **Open: a future in a field.** Awaiting a future held in a field
      moves it out of the field, which needs decision 19's
      `take(&mut x.field)`/`replace(&mut x.field, v)`. Neither had landed
      (`Option.take` copied `self`, E0901 for a move-only payload), so a
      future stored in a struct was awaited only by moving the whole value
      (a non-generic struct pattern, `match(p, Park(_future : f) => f)`).
      They landed in `std/mem` (V2b B6-0, 2026-10-24), the first piece of
      V2b's non-copying access (decision 20).
  - A result that several tasks need is joined ONCE and shared as `Rc(T)`,
    or sent through a channel (corrected 2026-10-07, second audit #1264 finding
    3; the first text said `Rc(JoinHandle(T))`). That spelling cannot
    work: `join(self, io)` consumes its handle, and nothing is moved out
    through an `Rc` (decisions 19 and 26), so a handle behind an `Rc` could
    never be joined. Whether std adds a shared-future adapter (one task
    joins, the others wait on the result) is a V3 async sub-decision (§9).
- **A2. A future may borrow, and is then second-class.**
  - **When it borrows.** A function returns a future whose body captures one
    of its `&mut` or `&` parameters of a non-implicitly-copyable type. A
    by-value argument is moved or copied into the frame, which leaves the
    future first-class.
  - **Where a borrowing future may appear:**
    - as the direct operand of `io.await`;
    - as the operand of a future-taking combinator (A4), whose own future
      is then second-class too;
    - returned under the same rule: every place it borrows is rooted at
      the returning function's own `&`/`&mut` parameters (decision 38's
      small rules). At the call site the result then borrows the argument
      places lent to those parameters, and decision 38 A's transitive
      freeze holds them until the future's last use (clarified 2026-10-07,
      second audit #1264 finding 10; the caller-side mapping was unstated).

    It cannot be bound to a local, stored, captured or spawned.
  - **No exclusive borrow through an `Rc`/`Arc`.** A `&mut` argument whose
    place passes through an `Rc`/`Arc` deref is a compile error, because
    the borrow is live across the suspension, and another task writing
    through the same `Rc` would hit §3.10's panic.
    - The fix the error names: own the value in the task, or use
      `Arc(Mutex(S))` (`Rc(Mutex(S))` until 2026-10-14; see the `Arc`
      exception below).
    - A shared (`&`) borrow of a move-only receiver stays allowed.
    - **A shared (`&`) borrow whose place crosses an `Rc`/`Arc` deref is
      rejected too** (amended 2026-10-07, audit #1251 finding 1): decision
      28's shared marks are call-scoped, so nothing holds the cell's mark
      for the suspension, and a concurrent write through the other handle
      would not trip §3.10's assert. The error names the same fix as
      decision 38 D: capture the handle (`f(r : &Rc(S), io)` deriving
      `r.*.items` at each use), or own the value in the task. This is 38
      D's rule, extended from closure captures to future captures.
    - **Except a shared borrow through `Arc` derefs only** (amended
      2026-10-14; the maintainer: "lets match how rust does it?", the async
      `Mutex` following Rust's `Arc<Mutex<T>>` and `lock(&self)`). A `&`
      borrow whose every cell hop is a deref of a handle whose payload is
      read-only through it (`handle_payload_is_read_only`,
      `src/evaluator/utils.yo`) may live across a suspension: an `Arc`'s
      payload is never written through a handle in safe code (D3, which
      checks every hop of a written place since this amendment), so no
      concurrent write can invalidate the borrow, and the task's own handle
      keeps the payload alive. The premise held only once D3 judged every
      callee by its mutation mask instead of trusting every mutator defined
      in a pragma'd file (`a.*.o.take()` wrote an `Arc` payload in safe
      code:
      `issues/fixed/2026-10-15-d3-trusts-every-mutator-defined-in-a-pragma-file-so-std-writes-through-an-arc.md`).
      A `&mut` borrow through an `Arc` stays
      rejected, as does a path that also crosses an `Rc`, a `ref` object, a
      pointer or an index (`rc(arc(m))`). `Rc` joins when `Rc` becomes
      read-only (decision 46): that flips the predicate and nothing else.
      Decision 46 Generation B flipped it (#1421): `rc(arc(m))` is accepted,
      and a `&mut` lend through an `Rc` is E0919.
  - **Precedent.** This is the second-class rule `&mut` already follows,
    extended to the future that carries the borrow. It is Swift's
    `mutating func next() async`.
  - **It enables** `Stream.next(self : &mut Self, io)`, the async
    `Mutex.lock(self : &Self, io)`, and `Receiver.recv(self : &Self, io)`.
  - **As built (2026-10-12, A2).**
    - **The second-class bit.** An `io.async` body's capture-list borrows,
      including those of a captured second-class value, are registered under
      the future's per-call wrapper id (`_register_borrowing_future`,
      `src/evaluator/calls/function.yo`). `collect_type_borrows` reads that
      registry before its reference-type stop and follows a future's
      resolution, so a function's `Impl(Future)` result carries its body's
      borrows. Decision 38 A's machinery then applies unchanged.
    - **Where it may appear.** `io.async`'s body slot and `io.await`'s
      operand accept a second-class argument (`second_class_slot`). Every
      other by-value slot rejects it, `io.spawn` included. Binding one to a
      local was E0909 (`note_second_class_binding`) until decision 43 step 4:
      since N3-1 (2026-11-05, VERDICTS-18 §B) a `:=` binding is bound with
      its places frozen until the future's last use (E0911 on a conflicting
      access); a `match` arm binding and a re-assignment stay E0909. A return, whether
      `return(...)`, a function's tail, a specialized body or a closure's
      tail, goes through `reject_second_class_return`: a borrowing future
      whose every borrow is rooted at a `&`/`&mut` parameter of the
      returning function is accepted.
    - **Forwarding was not accepted until decision 43 step 4** (N3-1
      accepts it: the call's result names the callee's parameters and the
      return rule maps them to what the call lent). A function that returns another
      function's borrowing future (`f(c : &mut C, io) -> …` returning
      `bump(&mut c, io)`) is rejected, because the call's borrows are rooted at
      the callee's parameters and are not re-rooted at the caller's. Await
      it inside an `io.async` body that borrows `c` instead. Re-rooting
      lands with decision 43's reference results.
    - **The `Rc`/`Arc` rule** (decision 38 D, amended) is checked at the
      call that makes the future (`_note_future_producing_call`, run after
      every call in `evaluate_function_call`), so no `cond`/`if`/`match` arm
      or block tail hides it. Each borrow maps to the argument its call lent
      (by parameter label, the receiver as `self`), and a lent place that
      crosses a cell is E0909. That includes an auto-dereferenced receiver
      and an index hop: an `Index`-trait element lives in a buffer behind a
      pointer, and the interior mark `&mut xs(i)` takes is call-scoped; a
      fixed-size array's element is the array's own storage. `io.await`
      keeps a belt (`_check_awaited_future`): every borrowing leaf of its
      operand (through arms and block tails) must be a call the hook checked,
      or an `io.async` written in place.
    - **Calls through a function value** (2026-10-13, review fix). The
      callee's body is not visible, so the future's type carries none of its
      borrows. The conservative rule: a call through a function value whose
      result is a future is assumed to borrow every place it lends with
      `&`/`&mut`; the assumed borrows are registered under a fresh wrapper id
      for the call that resolves to the call's own type, and every rule above
      applies. A function by name, a method resolved to its definition and an
      extern are exact. A parameter without a label is named by position in
      the messages (`argument 1`).
    - **`Dyn` methods** (2026-10-13, second review round). A vtable slot's
      future type is the trait's declared `Impl(Future(...))`, so it cannot
      carry the borrows of the implementation's `io.async`. Assuming the
      function-value rule for it would reject the common
      `self.inner.read(io)` on a `Dyn` field of a `ref` object (std's
      `BufReader(Dyn(Reader))` among them), because the assumed receiver
      borrow crosses the `ref` object. So the rule is exact at the other end:
      `dyn(v)` is E0909 when a method of `v` that fills the vtable returns a
      borrowing future (`_reject_dyn_borrowing_future_methods`,
      `src/evaluator/values/dyn.yo`), and a future made through a `Dyn` is
      first-class (`issues/fixed/a-dyn-method-future-carries-no-borrows.md`).
    - **The bundle** (2026-10-13, review fix). `io.await` evaluates its
      bundle after its future is made, while the future already holds its
      borrow, and no freeze covers that window (it needs the borrows
      re-rooted at the caller's places, decision 43). Until then, with a
      borrowing future the bundle must be a place that runs no code (`io`,
      `self.io`); anything else is E0910.
    - **The argument list** (2026-10-13, second review round). The same
      window opens inside the call: the future's borrow of a place starts
      when the receiver or argument that lends it is evaluated, and the
      later arguments run while it is held. With a borrowing future, a later
      argument that moves the lent place's root, assigns to an overlapping
      place or lends one `&mut` (written out, or as the receiver of a
      `&mut self` method) is E0910
      (`_check_future_call_argument_conflicts`); a read is left to decision
      28's argument exclusivity
      (`issues/fixed/a-later-argument-can-move-the-place-an-earlier-argument-lends-to-the-future.md`).
      A plain call has the same three cases, with the borrow ending at the
      call
      (`issues/fixed/a-later-argument-can-move-the-place-an-earlier-argument-lends-to-a-call.md`,
      `issues/fixed/a-later-argument-can-overwrite-the-place-an-earlier-argument-lends-to-a-call.md`).
    - **Bindings** include a `match` arm's pattern bindings
      (`note_second_class_binding` runs for them), and `_ := f(&mut x, io)`
      is rejected by name: a borrowing future cannot be discarded.
    - **A lent `&T` parameter is copied.** C receives a `&T` parameter by
      value, in the frame that made the future, so a returned future that
      held `&param` would point at a dead slot. The state machine keeps its
      own copy (`__yo_lent_<label>`, `_emit_lent_param_installs`) and the
      capture points at it. The copy cannot go stale, because the caller's
      place stays frozen while the future lives (the bundle rule above closes
      the one window inside the `io.await`), and it owns nothing. An
      `io.async` capture list therefore borrows a `&` parameter whole:
      `{ &p.f }` is an error naming `{ &p }`. For the same reason the copy is
      made only through the body's own entry: a returned future that borrows
      a `&T` parameter through a closure it captures (`f = { &c }() => …`
      captured by the body) is E0909 naming `{ &c }`
      (`CaptureBorrow.through_value`). Awaited inside the function, it is
      accepted.
    - **A borrowing closure lent to a parameter.** A body that captures a
      `&`/`&mut` parameter holding a borrowing closure (`with_lock`'s
      `body : &Impl(Fn(...))`) carries the closure's borrows, whose roots
      are the caller's. `_register_borrowing_future` re-roots those at the
      parameter: the caller lent its argument for the call, so the future
      is returned under the parameter rule. The closure struct is copied into
      the future, so no lent copy is needed.
    - **Codegen.** A state-machine body (one that awaits) builds its
      capture struct from the capture list's entries, so a borrow entry
      stores its place's address, and a renamed by-value entry
      (`{ m : k }`) its initializer, as the sync path already did. Inside a
      state machine, a temporary lent by `&`/`&mut` is addressed in its task
      slot, since a borrowing future made in its statement can hold the
      address across a suspension; and a local a capture list borrows lives
      in the task to the end of its scope, as an `&x` argument's root does.
    - **The combinator operand (2026-10-16, A4's compiler half).** A
      by-value future parameter of a function whose result is a future
      accepts a borrowing future, and decision 38 B's overlap check for two
      borrowing futures passed to one combinator is E0910. See A4's "As
      built, the compiler half".
- **A3. `JoinHandle(T)` is a move-only value struct over a raw future
  pointer:** `struct(__future : *(void))` with a `Dispose` that releases the
  task's count.
  - **Why a pointer field.** `struct(__future : Impl(Future(T)))` was built
    and measured on 2026-10-04. An `Impl` field resolves to one concrete
    state-machine type per instantiation, so two spawn sites with one `T`
    produced C that clang rejects. A handle must erase the type, so its
    field is a pointer, which needs `Dispose`, which needs move-only.
  - A dropped handle detaches its task.
  - **Consuming:** `join(self, io)`, `timeout(handle, …)` and the blocking
    `h.await(self, io)`.
  - **Borrowing:** `state`, `is_finished`, `abort` and `as_ptr`
    (`self : &Self`).
  - **As built, Generation A (2026-10-12).**
    - **Codegen lowers both handle shapes:** today's `ref(struct(__future))`
      and the value `struct(__future : *T)`
      (`join_handle_is_value_struct`, `src/codegen/exprs/await.yo`).
      `io.spawn` builds a value handle as `(JH){ .__future = … }`.
    - **A value handle's await consumes it.** It moves the result out,
      marks the future `-3` (result taken; `state()` reads it as
      `Completed`) and releases the handle's reference
      (`__yo_join_handle_release_raw`).
    - **New builtins.** `__yo_ptr_read(p)` and `__yo_ptr_write(p, v)`, a
      bitwise move out of and into a pointee, lowered inline as `(*(p))`
      and `(*(p) = (v))`. Generation B uses them for the move-outs that
      std's pointer reads cannot do today: `ArrayList.pop`/`swap`/`remove`
      and `Option.take`/`replace` on a move-only payload. They are declared
      in the prelude but unused in std until a seed carries them.
    - **Generation B (needs a seed with the above):** the prelude switches
      `JoinHandle` to the value struct with a releasing `Dispose`;
      `await`/`join`/`timeout` consume it, and the multi-waiter tests that
      share one handle join it once.
    - Branch `async-handle-genb` holds the `Impl(Future(T))` shape that
      "Why a pointer field" rejects. It is a record, not a candidate.
  - **As built, Generation B (built 2026-10-12 on `feat/vbd-v3-genb`; landed
    in #1349 after the v0.2.61 seed).**
    - **The prelude switch.** `JoinHandle(T)` is `struct(__future : *T)`, a
      value struct whose `Dispose` releases the task's reference. It has no
      `Clone`, so it is move-only, and stays `!Send`/`!Sync`.
      `__yo_join_handle_await` takes `self : JoinHandle(T)` by value; `state`,
      `as_ptr`, `is_finished` and `abort` borrow. The field stays `*T`, not
      `*(void)`: the type parameter must appear in a field for generic impl
      matching, and codegen casts it at every use. `io.spawn` builds the
      handle without an allocation, which closes
      `issues/fixed/an-owning-join-handle-costs-an-allocation-per-spawn.md`.
    - **The consumed handle is not disposed again.** The evaluator marks a
      handle moved into `await` (or `join`'s capture list), so its scope-end
      `Dispose` is not emitted; the await releases the reference itself.
    - **Decision 19's moves.** `Option.take`/`replace` and `ArrayList.pop`/
      `swap`/`remove`/`reverse` move through `__yo_ptr_read`/`__yo_ptr_write`,
      so a move-only element or payload works (`ArrayList(JoinHandle(T))`'s
      `pop` is how a handle list is drained). `get` still copies, so it is
      E0901 for a move-only element: borrow in place (`hs(i).abort()`) or own
      with `pop`/`remove`.
    - **Bugs found and fixed:**
      `issues/fixed/a-method-call-on-a-move-only-element-disposes-a-copy-of-it.md`
      (Aliasing Stage 0 "dup"ed a move-only element bitwise and disposed the
      copy), `issues/fixed/a-capture-move-flag-is-read-in-a-state-machine-that-has-none.md`
      and
      `issues/fixed/a-capture-in-a-generic-io-async-body-is-dropped-with-another-instantiations-type.md`.
    - **Tests that shared one handle** were rewritten per A1: two waiters on
      one task wait through the join-wait primitive on `as_ptr()`
      (`tests/async/sm_protocol.test.yo`), and a "re-read the result" test
      became a single await plus an E0901 case.
- **A4. Combinators (`std/async/index.yo`) take handles by value, and two
  also take futures.**
  - **Future operands.** `timeout` and a two-way `select` accept futures, so
    they can wrap a borrowing future. They run the operand as a scoped
    child, then abort it and wait for it on a deadline or a loss. This
    reverses the async audit's Q3 for those two (decision 14).
  - **Handle lists.** `join_all`, `race_first` and `any_first` drain the
    list. `race` and `any` hand it back:
    `Tuple(usize, ArrayList(JoinHandle(T)))` and
    `Tuple(Option(usize), ArrayList(JoinHandle(T)))`.
  - `_wait_any` takes raw pointers (`as_ptr`).
  - **As built, the handle half (2026-10-12, with A3 Generation B).**
    - `join(self : Self, io)` consumes its handle: the future owns it through
      a by-value capture list, `io.async({ self }(io : Io) => …)`.
    - `join_all`, `race_first` and `any_first` take
      `handles : ArrayList(JoinHandle(T))` by value and drain it (`join_all`
      reverses once and pops, so its results stay in list order). `race` and
      `any` take it by value and resolve to
      `Tuple(usize, ArrayList(JoinHandle(T)))` and
      `Tuple(Option(usize), ArrayList(JoinHandle(T)))`; `race_first` and
      `any_first` are `race`/`any` followed by `_settle`, which joins the
      winner and aborts and joins every loser.
    - `_wait_any(tasks : &ArrayList(*void))` takes the raw pointers
      (`_task_ptrs`, `as_ptr()`), and `any` keeps its still-running set as
      pointers instead of handle copies.
    - `timeout(handle : JoinHandle(T), limit, io)` consumes its handle and
      joins it on every path.
    - **An `ArrayList` is still a shared handle** until V2b, so a caller's
      binding of the list a combinator drained sees it empty, and `race`'s
      returned list is the same list. The by-value signatures are already the
      V2b ones.
    - **Not in this step: the future operands.** `timeout` and a two-way
      `select` over FUTURES (to wrap a borrowing future, A2) need the
      compiler to accept a second-class future in a combinator's operand and
      to run it as a scoped child; they wait for that support, with decision
      38 B's overlap check (A2's "Not yet").
  - **As built, the compiler half of the future operands (2026-10-16,
    #1432).**
    - **The operand slot is structural.** A by-value parameter whose type is
      a future, of a GENERIC function whose result is a future, accepts a
      borrowing future (`_param_accepts_second_class`,
      `src/evaluator/calls/helper.yo`, on both call paths). A generic callee
      is checked per call, so inside it the operand is second-class as well: it can be awaited, or captured
      by value by the `io.async` body whose future the function returns. That
      capture re-roots the operand's borrows at the parameter
      (`_register_borrowing_future`, as a borrowing closure lent to a
      `&Impl(Fn)` parameter is), and the return rule accepts a borrow rooted
      at a future operand parameter (`variable_is_future_operand_parameter`).
      The call's result is then a borrowing future, and every A2 rule applies
      to it: awaited where it is made, never bound, stored or spawned, a place
      for its `io.await`'s bundle. A by-value future parameter of a function
      whose result is not a future still rejects a borrowing future (E0909),
      and so does one of a NON-generic function from futures to a future: its
      body is checked once, at its definition, where no operand borrows
      anything, so its future could not carry the operand's borrows and the
      call site would see a future that borrows nothing (an earlier draft of
      the slot accepted it, and two `&mut` operands of one place then passed
      the overlap check). Every std combinator is generic.
    - **Awaiting the operand in the body** (`io.await(op, io)`, directly or
      through the `io.async` capture) is not decision 38 D's unchecked future:
      `_check_awaited_future` ignores a borrow whose root is not in scope.
      Such a root is the caller's place, lent for the call and checked at the
      call site, and the body cannot name it.
    - **A combinator CAN return its operand's value.** A `T` bound only
      through the `Impl(Future(T, E))` parameter resolves at the call's
      specialization (the per-spec future-wrapper rebuild carries the
      argument wrapper's Future carriers; fixed S1,
      `issues/fixed/2026-10-16-awaiting-a-future-parameter-typed-by-a-generic-binder-emits-a-void-pointer-result.md`),
      so `io.async({ op }(io : Io) => io.await(op, io))` hands the operand's
      result back at its own `T` — the `_a4_id` family in
      `tests/async/combinators.test.yo`. The operands' effect type can be
      generic the same way (`generic(E : Type.Struct)` through the
      parameter's `E`).
    - **Decision 38 B's overlap** (`_check_future_operand_lends`,
      `src/evaluator/calls/function.yo`). A call's future carries borrows
      rooted at its callee's parameters, so the places an operand lends are
      mapped back to the caller through the operand's own call, recursively
      (`_future_lends_into`: its `&`/`&mut` arguments, its receiver, a nested
      operand, an `io.async` written in place). Two arguments whose places
      overlap, with a `&mut` side, are E0910, reported before the two-phase
      rule (a later argument may not move, overwrite or lend `&mut` a place an
      operand lends). The general argument-exclusivity check
      (`require_capture_borrow_exclusivity`) now skips a borrow whose root is
      not in the caller's scope, since those roots are the callee's
      parameters, not the caller's places.
    - **The std half (landed 2026-10-20, `feat/vbd-a4-std-half`).** `timeout(fut, d, io)` and a two-way
      `select(a, b, io)` over futures, each operand a scoped child task
      (spawned under `unsafe`, held by a guard whose `Drop` aborts it, aborted
      and joined before the combinator resolves), were built and run
      (borrowing operands under a deadline and a loss, the loser's locals
      dropped). They waited on the compiler: two futures of one
      generic producer at different `T` (`h1.join(io)` and `h2.join(io)`,
      `rx.recv(io)` over two channel item types) give a generic body's
      `io.async` one capture struct and one closure, so the second
      `timeout` in a program fails to compile
      (`issues/fixed/2026-10-16-a-generic-io-async-body-shares-one-capture-struct-across-futures-of-one-generic-producer.md`;
      fixed 2026-10-20: the capture key and the future-wrapper rebuild read
      the end of the resolution chain, which is per producer
      specialization; a type built from the binder in such a body was the
      second blocker, fixed the same day, `issues/fixed/2026-10-20-a-type-built-from-a-binder-bound-to-a-substituted-enum-reuses-another-instantiation.md`).
      `std/async/index.yo` now takes futures in both (`timeout(h.join(io),
      d, io)` times out a task that is already spawned, and on the deadline
      DETACHES it, where `timeout(handle, …)` used to abort it), and
      `std/http/client.yo` keeps a private handle race for its `IoExn`
      exchange: an effect-generic `timeout` is blocked because an effect binder
      `E` bound only through the future parameter resolves to `Io`
      (`issues/retired/2026-10-20-an-effect-binder-bound-only-through-a-future-parameter-resolves-to-io.md`).
- **A5. Wakers, parks, channels, mutexes and streams.**
  - **`Waker`** is move-only with `Clone`. A clone registers one more token
    (the runtime counts live tokens, `std/async/waker.yo`), and its cell
    keeps the atomic count, because a cross-thread wake releases it on the
    worker.
  - **Waiter lists** (`Mutex._waiters`, the channel queues) move wakers in
    and pop them out.
  - **`Park`** is move-only, and `wait(self, io)` consumes it.
  - **The async `Channel(T)`** keeps its state behind `Rc`. `Sender` and
    `Receiver` are move-only, and `Sender` has `Clone`.
  - **The async `Mutex(T)`** is move-only, and tasks share it as
    `Arc(Mutex(T))` (amended 2026-10-14, the maintainer: "lets match how
    rust does it?"; it said `Rc(Mutex(T))`). `lock(self : &Self, io)` and
    `with_lock` return a future that borrows the mutex, which A2's amended
    rule accepts through an `Arc`. `Rc(Mutex(T))`, the single-thread
    sharing, works since `Rc` became read-only (decision 46 Generation B,
    #1421).
  - **The five stream adapters** become plain values with
    `next(self : &mut Self, io)`.
  - **As built (2026-10-14, feat/vbd-v3-async-a5).**
    - **`Waker`** is `struct(_p : *u8)` with a `Drop` that releases its
      token, so it is move-only; it stays `Send`/`Sync` (decision 38 E). A
      waker moves into a `Thread.spawn` closure and is released on the worker
      (the runtime's foreign-release path). `park(register, io)` hands the
      waker to `register` by move (`Fn(w : Waker)`), so `register` can keep
      it; with `&Waker` a kept copy was E0901.
    - **`Waker.clone`, Generation A.** A clone is another handle on the same
      token: the token cell keeps an atomic `handles` count beside `refs`,
      and only the last handle's release drops the park future and the
      loop's live-waker count, so a token stays one live waker however many
      handles it has. `__yo_waker_clone` (`src/codegen/async/runtime_core.yo`)
      touches only the token's atomic counts, so it is safe on a worker
      thread, where the park future's non-atomic count must not be touched.
      That is why a clone shares the token rather than registering a new one.
      `std/sys/externs.yo` declares it; `tests/cross_thread_wake.test.yo`
      exercises it through a test-local handle type (the owner keeps one
      handle while the worker wakes and drops its clone, the queued-wake
      regression's original ordering).
    - **`Waker.clone`, Generation B** (#1412, on the v0.2.64 seed, the
      first carrying `__yo_waker_clone`): `impl(Waker, Clone(clone : …
      Waker(_p : unsafe(__yo_waker_clone(self._p)))))` in
      `std/async/waker.yo`, and the cross-thread tests are back on `Park`
      and `w.clone()`; the test-local `_RawWaker` handle is deleted.
    - **Waiter lists** move wakers in and out with no change: `push` takes
      the waker by value and `remove(usize(0))` moves it out bitwise (A3
      Generation B). `get` copies, so it is E0901 for a `Waker`: a list is
      fired in place (`wakers(j).wake()`). The push goes through a helper on
      the shared state (`_park_sender`, `_park_waiter`), because
      `self._st._waiters.push(p.waker())` hops through the `Rc` and its
      argument carries a raw pointer, which the container-reachability rule
      (`_reject_if_container_reachable`) rejects.
    - **The async `Channel(T)`** is `struct(_st : Rc(_ChannelState(T)))`, a
      copyable handle (the fused MPMC handle). `send`/`recv` futures hold a
      copy, so they borrow nothing. `Sender(T)` and `Receiver(T)` are value
      structs over a `Channel(T)` with a `Drop`, so they are move-only;
      `Sender` has `Clone`. `Receiver.recv` owns a copy of the channel
      handle (`io.async({ ch : self._ch }…)`), so its future is first-class
      too. A producer task takes its sender through its capture list
      (`io.async({ tx }…)`), and `pair`'s tuple is taken apart with a
      consuming `match`.
    - **The async `Mutex(T)`, first cut: a copyable handle.** A5 first
      landed it as `struct(_st : Rc(_MutexState(T)))`, whose futures held a
      copy of the handle, because a move-only `Mutex` shared as
      `Rc(Mutex(T))` whose `lock` future borrows it was E0909 at every
      `lock` under A2's `Rc` rule (measured with v0.2.62). The maintainer
      decided against the handle (2026-10-14:
      `issues/fixed/2026-10-14-the-async-mutex-is-a-copyable-handle-not-move-only.md`).
    - **The async `Mutex(T)`, as built (2026-10-14,
      feat/vbd-async-mutex-rust).** A move-only value
      `struct(_guard : RawMutex, _st : Box(_MutexState(T)))`, shared as
      `Arc(Mutex(T))`, Rust's `Arc<tokio::sync::Mutex<T>>`. Its methods take
      `self : &Self` and change the boxed state under `_guard` (std/sync's
      `RawMutex`, held for a few instructions, never across an await):
      interior mutability, so `Arc`'s D3 holds. `Arc` needs a `Send`,
      `Sync`, `Acyclic` payload, and the guard makes `Sync` true: `Send`
      and `Sync` for `T <: Send`, so tasks on different threads' loops may
      contend for one mutex (a waker crosses threads already).
      `lock`/`with_lock` borrow the mutex (`io.async({ &self }…)`), awaited
      through a task's own handle (`io.await(m.*.lock(io), io)`), which
      A2's `Arc` amendment accepts. Not seed-gated: std itself never calls
      `lock` through an `Arc`, so the seed checks the new `std/async/mutex`
      unchanged, and the tests run on the tree-built compiler.
    - **D3 checked only the root** of a written place: `h.a.* = v`,
      `t.0.*.n = v`, `&mut h.a.*` and `t.0.*.bump()` passed in safe code
      (`issues/fixed/2026-10-14-d3-misses-a-write-through-an-arc-that-is-not-the-place-root.md`).
      Fixed with the A2 amendment, which relies on D3.
    - **Bug found and fixed:**
      `issues/fixed/2026-10-15-a-lent-parameter-copy-in-a-generic-io-async-body-has-another-instantiations-type.md`
      (`with_lock`'s `{ &body }` copy slot was declared with another
      instantiation's closure type; the third twin of A3's capture fixes).
    - **Streams.** The trait's `next` takes `self : &mut Self`, and an
      implementation borrows the stream through its capture list
      (`io.async({ &mut self }…)`), so the future is second-class and a
      source is a plain value (the tests' `Countdown` and `Ticker` are value
      structs now). `Channel`, `Watcher` and `Incoming` implement the new
      signature (the latter two are still `ref` objects until their own
      resource conversion). The five adapters are plain value structs. The
      combinators (`map`, `filter`, `filter_map`, `take`, `skip`) take the
      stream and the closure by value, and so do the consumers
      (`for_each`, `collect`): their future owns the stream, so
      `io.spawn(chain.collect(io), io)` still works.
    - **Bug found and fixed:**
      `issues/fixed/2026-10-14-a-capture-in-a-generic-io-async-body-is-retained-with-another-instantiations-type.md`
      (the construction-side twin of A3's capture-drop fix: the retain temps
      of `collect`'s by-value capture were declared with another chain's
      types).
- **A6. The bundle copy.** `io.spawn` and a cold `io.await` copy the bundle
  into the future, because one bundle starts many futures.
  - An explicit-copy or move-only bundle field is an error at the site. A
    generated deep clone would be a hidden copy.
  - **Decided 2026-10-13 (the maintainer): an effect bundle is a value.**
    Its handlers are capture-free standalone functions
    (`docs/en-US/ALGEBRAIC_EFFECTS.md`, "Handler Functions Are Not
    Closures"), so once V2b and V2c have run, the bundle holds no owned
    value and copies implicitly. Shared state reaches a handler as an argument at the effect call,
    and reaches a task through its `io.async` capture list
    (`io.async({ st : Rc.clone(st) }(e : Io) => …)`). See V2c's design
    notes.
  - **As built (2026-10-12, A6).** With a borrowing future, A2 also requires
    the `io.await` bundle to be a place (see A2's "As built" note).
    `_check_bundle_fields_copy`
    (`src/evaluator/calls/function.yo`) runs at every `io.await` and
    `io.spawn`. It rejects a bundle field that `type_requires_explicit_copy`
    (move-only, or plain data without `Copy`) with E0901, naming the `Rc`
    field fix. A buffer-owning field (`String`, a collection) joins the rule
    when V2b makes those types explicit-copy, and an `Rc` field waits for
    V2c's answer above. No std or test bundle had such a field.
- **Unchanged:** the single-threaded runtime, the bundle model,
  `Future(T, E)`, abort propagation, `IoFuture` as a raw `i32` future, the
  join-wait primitive (`__yo_join_wait_new`/`__yo_join_wait_add`), and
  `JoinHandle`/`Io` staying `!Send`.
  `spawn_blocking`'s result crosses through a `Channel(T)` by move.
- **Captures.** An `io.async` body escapes, so it owns its captures —
  unless it borrows: `io.async(body)` is decision 37's one stated
  exception, a by-value slot that accepts a second-class body, and the
  future it returns is then second-class and follows A2 above (corrected
  2026-10-07, audit #1251 finding 5; the unconditional sentence
  contradicted decision 37 and its own `_execute_batch` example).
  - `_execute_batch` (`src/build_runner.yo`) writes a captured `results`
    map. Its only caller awaits the future directly, so the fix is
    a `&mut results` capture.
  - Async tests that share flags through today's `Box` stay aliasing,
    because V1 step 1 renames them to `Rc`.

### 3.14 What happens to the compile-time RC machinery

Reviewed 2026-10-05 against develop's code.
`docs/en-US/COMPILE_TIME_RC_WITH_OWNERSHIP_ANALYSIS.md` described the
machinery at that date (deleted in v0.2.80; see the last bullet).

- **Gone with the hidden copies:**
  - the rule "every assignment, constructor argument, return and block tail
    inserts `___dup`" (the dup branch of `set_expr_as_needs_to_call_dup`);
  - the dup/drop pair optimizer (`_optimize_dup_drop_pairs`);
  - the alias-binding dup elision;
  - the optimizer's `io.async` rules.

  The owning-temp transfer branch is already a move, and stays. Each kind
  drops out at the phase that makes it explicit-copy: `Box` at V1 step 2;
  `String`, the collections and `Dyn` at V2b; `Rc`/`Arc` at V2c; `ref(...)`
  types at V5.
- **Survives, re-keyed:**
  - **The mechanisms:** scope-end drops, early-return-only drops, the
    reassignment old-value drop, `consumed_at_token`, E0901/E0907 and the
    flow joins.
  - **What they key on:** "not implicitly copyable" instead of
    `type_contains_rc_type`.
  - **What a drop does:** it frees a buffer, disposes a move-only value, or
    decrements an `Rc`/`Arc`.
  - **E0908** survives as "a `&T` borrow is read-only".
- **Shrinks to places reached through an `Rc`/`Arc`:**
  - Stage 0's caller-owned +1 is replaced by decision 28's shared mark.
  - Stage 1's mutation summaries (`src/evaluator/effects/mutation_summary.yo`)
    survive to skip that mark for read-only callees. The design and its
    measurements are in
    `issues/fixed/borrowed-arg-invalidated-by-aliased-container-mutation.md`.
  - The runtime borrow flag, the borrowed-`for` guard and interior-`mut`
    acquires narrow (§3.10).
- **Already gone.** The loop traversal borrow-chain optimization was never
  ported from the retired TypeScript compiler (see the note in
  `src/evaluator/exprs/begin.yo`). Decision 25 replaces it in the language.
- **The RC runtime survives** for `Rc`/`Arc` cells, for the cycle collector
  (`Rc` only), for the compiler's trees, and for the futures' own counts
  until A1.
- **The doc** is replaced, not rescoped (2026-10-13). Amended 2026-11-21
  (VERDICTS-70 Q5): the old page is deleted with the pair optimizer in v0.2.80.
  Its user facts moved to `docs/*/DESIGN.md` ("Shared Cells and Memory
  Management") and `ARC.md`, its implementer facts to the c-codegen
  instruction file; its successor, decoupled from that deletion, was promoted
  in v0.2.80 to
  [`docs/en-US/OWNERSHIP_AND_BORROWING.md`](../docs/en-US/OWNERSHIP_AND_BORROWING.md)
  and `docs/zh-CN/`, without the draft's §15 on compile-time reference
  counting; the draft was deleted.

## 4. Decisions

All 38 are confirmed by the maintainer. A change is a dated amendment here
and in git, not a silent edit.

**V0, 2026-10-03:**

1. **Names: `Box` (unique indirection), `Rc`, `Arc`.**
   - Today's `Box` sites are renamed to `Rc` first, mechanically (V1 step
     1). The unique `Box` arrives only afterwards, so no site keeps
     compiling with a different meaning.
   - Rejected: a new name such as `Indirect(T)`.
2. **Move-only is an auto-derived marker.**
   - `Dispose` implies it, `impl(T, MoveOnly())` opts a type in, and the
     type's structure propagates it.
   - Rejected: a type modifier.
   - **Amended 2026-10-05 by decision 36.** Move-only becomes "neither
     `Copy` nor `Clone`", and the `MoveOnly` marker is deleted in decision
     36's Generation B.
3. **Explicit copies are `Clone`.** `Sender` keeps `clone`, and `Receiver`
   stays uncloneable.
4. **A write through `Rc` compiles only where the summaries prove it
   exclusive** (§3.10 outcome (a)), as a plain write with no assert; the
   dynamic check is spelled `RefCell(T)` (decision 41). D3 forbids writes
   through an `Arc` root in safe code.
   - **Amended 2026-10-14 by decision 46.** No write through a plain `Rc`
     compiles, as D3 already says for `Arc`: `Rc(T)` is Rust's `Rc`, and
     mutation goes through `RefCell(T)`, `Rc.get_mut` or `Rc.make_mut`.
5. **`Arc` reads are a borrowed place, plus the `Sync` bound** (§3.8).
6. **The heap cell is usable in `pragma(Pragma.AllowUnsafe)` files.** Safe
   code cannot name it.
7. **`Dyn(Trait)` is uniquely owned:** explicit-copy with a `clone` slot,
   move-only otherwise. Sharing is `Rc(Dyn(Trait))`.
   - **Amended 2026-11-05 by decision 49.** A `Dyn` has no ownership of
     its own: it is an unsized type, and its pointer's ownership
     applies. `Box(Dyn(Trait))` is the uniquely owned form this decision
     describes; `Rc(Dyn(Trait))` shares one, in one allocation.
8. **`Send` is a move; `Sync` is sharing** (§3.8). There is no isolation
   walk.
9. **`std/imm/` becomes a separate package at V5** (§3.9). Revised
   2026-10-05 by the maintainer: its role is persistence alone, and nothing
   in std or the compiler depends on it. **Superseded 2026-10-09:** the
   maintainer deleted `std/imm/` (to be revisited), so V5 no longer moves it.
10. **Phase order:** V1, V3, V3b, V2, V4, V5. V3 comes before V2 so
    that the move-only machinery is mature before the collections need
    the general predicate.
    - **Amended 2026-10-05:** V1 is split around V3.
      - Generation A and step 1 (the `Rc` rename) come first.
      - Step 2 (the unique `Box`) comes after V3's compiler work and V3b,
        and before V3's std half, which needs that `Box` for its
        resource cells.
      - §6 gives the full order.

**Amendments, 2026-10-03:**

11. **Constructors and the count read.** The prelude constructors are
    `box(v)`, `rc(v)` and `arc(v)`, with an optional `alloc`, and there is
    no `new_in`. The count reader is `ref_count(x)` (§3.2).
12. **Allocators.** The scope places cells and buffers, and an explicit
    clone inherits its source's owner (§3.11).
    - **(2026-10-24, reversed by the maintainer)** There is no scope: a
      creation without `alloc :` goes to the global allocator
      (`plans/reference/ALLOCATOR_PLACEMENT.md` B1/B2). The clone rule
      stands.
13. **A future is move-only** (§3.13 A1).
    - Rejected: Swift's copyable `Task` handle, a type whose copies alias
      without saying so.
14. **A future that borrows is second-class** (§3.13 A2).
    - `timeout` and a two-way `select` take futures (A4), which reverses the
      async audit's Q3.
    - A `&mut` argument reached through an `Rc`/`Arc` is a compile error.
    - Rejected:
      - threading the state (`next` handing `Self` back);
      - a private cell captured by pointer;
      - per-type `*_timeout` methods.

**Unique ownership, 2026-10-05:**

15. *(Superseded by decision 30.)* The consuming parameter mode is
    `sink(x) : T`, introduced on the V3 branch; decision 30 keeps it.
16. **Implicitly copyable types copy implicitly, and every owning value's
    copy is explicit.** Requiring `.clone()` on `i32`, as Hylo does, buys
    nothing.
    - **Amended 2026-10-05 by decision 36.** The first version made the
      rule structural (no heap, no `Dispose`) with no annotation. Now a
      named type copies implicitly only if it implements `Copy`. Anonymous
      composites stay structural.
17. **Copying an `Rc`/`Arc` needs `.clone()`,** as in Rust: a new handle is a
    new owner, and sharing is visible where it is created.
    - Enforced at V2c and sized by the §6 measurement.
    - **No fallback** (the maintainer, 2026-10-05). The first version kept
      implicit `Rc` copies as a fallback in case the count proved
      prohibitive. The measurement found about 3,500 copies in `src/` once
      V5's `ref` objects are `Rc`, and the maintainer chose the explicit rule
      regardless: migration cost does not decide the design.
18. **Local borrows: `y := &place` and `y := &mut place`.** This is
    Hylo's model: its spec's immutable and mutable projections, with
    exclusivity for the projection's lifetime. Yo's local default is owned,
    so the borrow is spelled. The conditions:
    1. **Second-class** (until decision 43's N1–N2 generalize it to the
       origin positions): no store, return, escaping capture or spawn.
       **First-class since decision 43 step 3 (N2b; restated 2026-11-07,
       VERDICTS-31):** a reference binding is a value of type `&(T, p)`
       with `p` its lent place; its loans are registered by `bind` and
       checked by `access` (`plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §3). The rule's first
       text above is kept as history.
    2. **Exclusivity, by place** (amended 2026-10-05 by the maintainer, so
       that it matches decision 28's overlap rule).
       - **What is frozen.** While a `&` borrow `y` is live, the borrowed
         place is neither written nor moved, and neither is any place it
         contains or any place that contains it. While a `&mut` borrow `y`
         is live, none of those places is accessed.
       - **Siblings stay free.** `a := &mut s.left; b := &mut s.right` is
         accepted. Rust accepts it, and so does Swift for the stored
         properties of a local struct.
       - **Below an `Rc`/`Arc` deref, the cell is the unit,** because the
         run-time flag is per cell. Two `&mut` borrows of fields of one `Rc`
         payload trip §3.10's assert.
    3. **Aliases:**
       - A value root has none, so rule 2 is checked statically.
       - A place reached through an `Rc`/`Arc` keeps the run-time flag on
         that cell.
       - A module-level root has no cell. A local borrow of one is
         rejected if its live range contains a call or an `await`.
         Amended by decision 47: an unmarked module-level binding is
         immutable (Zig's container-level `const`, Rust's `static`), so it
         may be lent freely; a `mut(G)` binding may not be lent to a call
         (E0916) or across an `await` (E0909)
         (`issues/fixed/2026-10-15-a-module-level-global-lent-to-a-call-can-be-reassigned-while-the-callee-holds-it.md`).
         A `Drop` that runs inside the live range, whether a scope-end drop,
         the drop of a reassigned value or a temporary's drop, counts as a
         call (audit A44).
    4. **`await`:** a borrow is an error across a suspension if its
       declaration or any re-point passes through an `Rc`/`Arc` deref or a
       module-level place. It is allowed when the whole path stays in
       task-local values.

    - **Live ranges end at the last use, not the scope end** (Hylo's rule).
      The first `&mut` locals were scope-based, and last-use ranges landed
      with the `&` local borrow (#1255).
    - **Mark lifecycle for borrows through an `Rc`/`Arc` deref** (stated
      2026-10-07, audit #1251 finding 3 — rule 3 above said where the flag
      lives but never when it is taken or dropped): the shared mark (for
      `&`) or the exclusive acquire (for `&mut`) happens at the binding,
      and again at each re-point's entry per decision 25; it is released at
      the borrow's last use, and on every unwind path through the live
      range, by the same unwind cleanup that releases decision 28's
      call-scoped marks. A panic must not leave the cell flagged.
    - `e := &mut xs(i)` accepts element places once projections land (V2b).
    - `y := s.items` is a move (an error under decision 19) or an explicit
      clone. The borrow is `items := &s.items`.
    - Precedent: `plans/archive/INOUT_LOCAL_BINDINGS_AUDIT.md` (2026-09-07)
      implemented the first local borrow.
19. **No partial moves.** A field of explicit-copy or move-only type cannot
    be moved out of a value that stays alive. The alternatives:
    - `x.field.clone()`;
    - a whole-value destructuring (`{ a, b } := x`);
    - `take(&mut x.field)`, which leaves `Default`;
    - `replace(&mut x.field, v)`.
20. **Collection element access is by place.**
    - `xs(i)` borrows in read position and writes as a place.
    - `get(i) -> Option(T)` exists only for implicitly copyable `T`.
      Otherwise the per-instantiation error names `xs(i)` or
      `get_cloned(i)`.
    - Non-copying access: `with(i, body : Fn(v : &mut T) -> R)`, `take(i)`,
      `swap(i, j)`, `pop` and `drain`.
21. **The compiler's large trees use `Rc` children.** `TypeValue.clone()` is
    O(1) today and called throughout `src/`. `TypeValue` and `AstExpr` are
    immutable after construction, so `Rc` shares them honestly. The small
    trees (`Pattern`, `VcSort`, `VcTerm`, `Z3Sexpr`) take `Box`. `EvalValue`
    is decided and measured in its own V4 PR.
    - **Amended 2026-10-18 (maintainer, on the advisor's recommendation;
      `issues/retired/2026-10-17-should-the-verifier-terms-take-box-or-rc-children.md`):
      the rule is by sharing, not by size.** A tree whose subtrees are shared
      or substituted takes `Rc` children; a tree built once and consumed
      takes `Box`; a type with no direct `Self` child is a plain value. So
      `VcTerm` takes `Rc` now (the verifier substitutes and shares
      subterms), and `VcSort` takes `Box` after V2b B6.
    - **Amended 2026-10-13 (maintainer verdict: "Rc handle when the
      measurements favor it"): `TypeValue` stays an `Rc` handle.** The value
      enum with `Rc(Self)` children was built and measured, and lost. A
      value `TypeValue` is 88 B, and every copy is a memcpy plus one count
      bump per counted child (its per-type dup function) and the matching
      drop walk. The handle is 8 B, and a copy is one count bump. Measured on
      macOS arm64, both trees built by the same tree compiler (develop
      967cbd441 + #1338 + #1341), stage-2 binaries with a GC-registration
      probe:

      | stage-2 compiler | `check ./src` | self-emit (`src/main.yo`) | emitted C | GC registrations (check / emit) |
      | --- | --- | --- | --- | --- |
      | `TypeValue` a handle (`ref(enum)`, today) | 190.6 s, 1.27 GB | 406.3 s, 3.25 GB | 138.0 MB | 73.2 M / 87.6 M |
      | `TypeValue` a value enum, `Rc(Self)` children | 432.9 s, 1.46 GB | 1044.7 s, 4.22 GB | 143.1 MB | 73.3 M / 87.7 M |

      Check is 2.3× slower and emit 2.6× slower, with 15–30 % more RSS. The
      value form saves no collector work either: the registration counts
      are identical in both forms, and were already about the same before
      #1329 declared `TypeValue` `Acyclic` (72.1 M on an earlier develop),
      so `TypeValue` nodes are not what the collector tracks. The converted tree
      itself is correct: it self-builds, and its stage 2 equals stage 3.
      Branch `feat/vbd-v4-typevalue-2` keeps it as the record. `AstExpr`
      and `EvalValue` are measured the same way before either converts.
    - **As built (maintainer 2026-10-13: "Rc handle").** `TypeValue ::
      Rc(TypeValueNode)`, where `TypeValueNode` is the enum with `Rc(Self)`
      children. The one-name spelling `Rc(enum(... Self ...))` does not
      compile: `Self` names the inner enum, so a by-value `Self` is
      infinite. Constructions are `rc(TypeValueNode.X(...))`, since neither
      `TypeValue.X(...)` nor a contextual `.X(...)` reaches through the alias.
      Arms look through the handle unchanged, and `clone` returns the
      handle. Object identity is valid again, so #1137's address-identity
      memos (`substitute`'s node memo, the universe memo, the representation
      memo and cycle path) replace #1329's structural keys. Measured on macOS
      arm64: each binary was built by one tree compiler and checked the
      handle tree's `src/`, two rounds each:

      | compiler | `check ./src` | RSS |
      | --- | --- | --- |
      | develop (`ref(enum)`, #1329 key memos) | 186.0 / 187.6 s | 1.237 GB |
      | handle, #1329 key memos | 187.0 / 187.7 s | 1.240 GB |
      | handle, identity memos (as built) | 187.0 / 187.1 s | 1.222 GB |

      Check time is unchanged, and the memo restore saves 15 MB. After the
      rebase onto v0.2.62 the handle tree was slower to check (224 s against
      develop's 186 s) and to emit (587 s against 402 s). The cause was
      `resolve_enum_shell` scanning a list of every finalized enum: a
      `TypeValueNode`'s `Rc(Self)` children stay self-shells inside nested
      containers, so every type walk resolved shells (a `ref(enum)` has
      none). The registry is now a `HashMap`. The same PR fixes two
      emitted-C costs:
      - `rc` specialized at `TypeValueNode` was emitted under its raw
        17,783-byte signature at 780 call sites. Three callee-walk
        registrations bypassed `function_c_name`'s hash
        (`issues/fixed/2026-10-14-specialized-function-names-called-through-a-callee-are-not-hashed.md`).
      - A borrow match whose arms all look through one `Rc` cell to plain
        variant shapes (binder or `_` fields, no guard) took the general test
        chain (`if (!(tag == X)) goto`; 7,872 tests against develop's 1,715).
        It now lowers to a `switch` on the payload's tag.

      Measured as built: each tree is checked by its own S1, seed-built by
      v0.2.62, alone on the box (macOS arm64):

      | | `check ./src` | emit (`compile src/main.yo --skip-c-compiler`) | emitted C |
      | --- | --- | --- | --- |
      | develop 93de1de73 | 188.1 s, 1.258 GB | 401.6 s, 3.25 GB | 138.4 MB |
      | this tree | 172.1 s, 1.226 GB | 334.5 s, 3.20 GB | 135.3 MB |

      The v0.2.62 seed itself still builds this tree in 716 s against 520 s
      for develop, because it carries none of the three fixes. That comes
      back once a seed does.
22. **Non-escaping closures borrow, escaping closures own, and a closure's
    kind follows its captures** (the structural rule of §0.2 applied to the
    capture struct).
    - A literal passed to an `f : &Impl(Fn(…))` parameter cannot outlive the call, so
      it borrows its captures with no copy or move: a `for` body
      (`for(&xs, x => println(&s))`), `m.with_lock(v => …)`. This is
      Swift's non-escaping closure. (`ArrayList` has no `for_each`; the
      examples below that use one are illustrative.)
    - An escaping closure moves its captures in at their last use, and
      otherwise needs an explicit copy: `s2 := s.clone(); h := () =>
      log(s2)`, or with a capture list `{ s2 : s.clone() }() => log(s2)`
      (decision 35).
    - Writing through a borrowed capture is E0908. A `&mut` capture exists
      only in a capture list, and only on a non-escaping closure (decision
      35, amended 2026-10-05).
    - **Hooks:** `generate_captured_variable_dup_expressions` and
      `consume_captured_variables`. The latter is a stub today, which V3
      fills for move-only captures.
23. **No new closure types; `Fn` stays the one call trait.**
    - Escaping is the parameter's mode: `f : &Impl(Fn(…))` for non-escaping, a
      by-value `f` for escaping. This is Swift's non-escaping/`@escaping`
      split.
    - **`Impl(Fn(...))`** is static, and its kind is checked per
      instantiation. A generic that copies writes `Impl(Fn(...), Clone)`.
    - **`Dyn(Fn(...))`** is move-only. `Dyn(Fn(...), Clone)` is
      explicit-copy, with a `clone` slot.
    - **`Fn`, `FnMut`, `FnOnce`** (decision 37): the call trait is inferred
      from the body — consumes a capture ⇒ `FnOnce`, writes a `&mut`
      capture or its own state ⇒ `FnMut`, otherwise `Fn`.
    - **`FnOnce` is added by decision 37** (amended 2026-10-05). The first
      version also had no `FnOnce`, so a body could not move a capture out.
24. **Projections (Hylo's subscripts), first cut.**
    - A function whose result is `&mut T` is a mutable projection, and one
      whose result is `&T` a read projection.
    - It yields one place and ends, with no code after the yield, so it
      lowers to today's pointer-returning `index` plus the second-class
      check.
    - The result is a `&T`/`&mut T` value (decision 43): a receiver, an
      argument, an operand, the left of `=`, a `for` source, bindable to a
      local, and returnable under the origin return rule
      (`REFERENCES_AND_ORIGINS.md` O3). Its storage positions are the
      no-origin rule's (O4): cells carry origins from N2.
    - While a `&mut` projection is live, its base is exclusively borrowed.
    - `Index.index` becomes `fn(self : &mut Self, idx : Idx) -> &mut Self.Output`
      (today `-> *(Self.Output)`, `plans/reference/INDEX_TRAIT.md`), with a
      `&Self` form for reads. The index is already by value (decision 34's
      amendment); the projection result and the receiver split wait for V2b.
    - `with(i, body)` and `get_cloned` remain only where a projection cannot
      express the access.
    - Rejected: inferring the projection's mutability from the receiver.
    - Phase: V2b's first PR.
    - **2026-11-10 (VERDICTS-45):** the result position is a reference slot (R1): each result leaf is `&place` or a reference binding read (`x` for `x : &T`); a reference-typed field read and a projection call follow in P8b (`BORROW_CHECKER_COMPLETENESS.md` §7).
    - **2026-11-11 (VERDICTS-41 R-TAIL, P2):** a `:=` binds a projection's result as a reference through a block, `cond` or `match` whose every leaf is reference-typed (a lend `&place`, a projection call, a reference binding read); a mixed chain binds the value.
25. **A local borrow can be re-pointed to a place reached from itself.**
    This is the cursor walk over a linked structure.
    - **Widened 2026-11-07 (VERDICTS-31 P1; lands v0.2.77 after the
      completeness architecture).** `cur = &place` / `cur = &mut place`
      re-points to ANY place of the pointee type; the binding's loan set
      is the join over reaching definitions, so the old target's and the
      new target's roots are both frozen where either may be live.
      "Reached from `cur`" remains the rule only for a path through an
      `Rc`/`Arc` deref (the step pin). The other-variable rejection of the
      first version is deleted; a re-point to an inner-scoped local is
      E0911 at that local's drop, not a re-point error.
    - **Spelling.** `cur = &place` and `cur = &mut place`, the borrow
      sigil on the right of `=` (decision 42). Plain `cur = v` writes
      through (for `&mut`; `cur.* = v` once decision 43 lands) or is
      rejected (for `&`).
    - **"Reached from `cur`"** means through:
      - field steps;
      - a `Box` deref or an `Rc` deref (an `Arc` only for `&`, with an
        atomic pin);
      - a pattern binding of a `match` over `cur`;
      - a projection, if its yielded place is rooted at its `self` and its
        other place arguments are reached from `cur`. The body check
        records whether the path crosses an `Rc`/`Arc`.

      Any other place is rejected: a sibling root, a module-level place, or
      a projection that yields an argument.
    - **Frozen.** The declared place stays frozen for `cur`'s whole live
      range, and only the target moves, so `list.head = .None` mid-walk is
      an error. A pattern binding that a re-point went through is frozen
      while the new target is live.
    - **Through an `Rc`.** The declaration path's cells stay flagged.
      - A step into a further `Rc` cell pins it (+1) and flags it, and
        releases the cell an earlier step entered.
      - The held cell is run-time state that every exit releases: `break`,
        `return`, `unwind`, scope end, and `cur`'s last use.
      - So an `Rc` walk costs one increment and one decrement per step, and
        a `Box` walk nothing.
    - **Example:**
      ```yo
      append :: (fn(list : &mut List, v : i32) -> unit)({
        cur := &mut list.head; // Option(Box(Node))
        while(cur.is_some(), {
          match(
            cur,
            .Some(n) => {
              cur = &mut n.next;
            },
            .None => ()
          );
        });
        cur = .Some(box(Node(value : v, next : .None))); // writes the tail slot (cur.* = … after decision 43)
      });
      ```
    - **Phase.** It lands with `y := &place` and last-use live ranges, before
      the unique `Box`. The projection step lands with V2b.
    - **As built (2026-11-05, VERDICTS-24, `fix/cursor-repoint-through-box`).**
      The walk over `Option(Box(Node))` is accepted in both modes: a binding
      of a bare `match` over `cur` is a place binding, and the `Box`
      auto-deref is a value step (no pin), so `cur = &mut n.next` re-points
      into the payload the declared place owns. `n` is frozen after a `&mut`
      re-point (E0911, Rust's reborrow); after a `&` one it stays readable.
      A by-value `match(cur.*, …)` is rejected ("a by-value `match` copies
      or moves the payload"). `Option(Rc(Node))` is unchanged: the `&` walk
      pins each cell, the `&mut` walk is E0919 (decision 46), so the mutable
      list is the `Box` one. `recur(&mut n.next)` passes the field's address
      through the named call's lowering (`_apply_ref_amp`).
26. **A `match` takes its scrutinee by value, the way a parameter does; a
    borrowed scrutinee is matched through its borrow.** Revised 2026-10-05
    by the maintainer ("we need to do it right"). This replaces a first
    version that borrowed by default and consumed with `match(move(x), …)`.

    | Scrutinee | Bindings |
    | --- | --- |
    | an owned value or a temporary | consumed; the selected arm's bindings own their parts |
    | a `&` binding (a `&T` parameter, a local `y := &place`) | `&` borrows |
    | a `&mut` binding | `&mut` places |
    | `match(&x, …)` / `match(&mut x, …)` on an owned local (decision 33) | borrows, and `x` stays usable |
    | implicitly copyable data | a copy |

    - **Why by value.** A bare `x` means by value in every position
      (decision 30), and a scrutinee is no exception. It also removes two
      special cases: a `move` keyword, and the rule that a temporary is
      consumed without one. `match(make_opt(), .Some(v) => v, …)` and
      `match(x, .Some(v) => v, …)` behave alike.
    - **Why a borrow is matched through.** Nothing can be moved out of a
      borrow, so the match follows the scrutinee's mode. This is Rust's
      default binding modes. Most of the compiler's ~3,500 tree-matching
      arms are on parameters, which V3b makes `&T`, so they need no
      annotation. The explicit `&x`/`&mut x` is needed only to keep using an
      owned local after the match, which is where E0901 points.
    - **Rules for a consuming match:**
      - Guards see the bindings as borrows, and the move happens when an
        arm is selected (Rust's rule). A guard that consumed a binding would
        otherwise leave the next arm a moved payload.
      - Parts the pattern does not bind (`_`, unbound fields) are dropped
        when the arm is entered.
      - Below the first `Rc`/`Arc` deref, bindings borrow, because other
        handles may share the cell. The consumed handle lives until the
        `match` ends.
    - **`&mut` scrutinees** bind `&mut` places, which decision 25's cursor
      walk needs.
    - **Phase.** V3 for move-only payloads, then V3b, which makes plain
      scrutinees by value together with plain parameters, and V2b for the
      explicit-copy kind. Until V3b, a plain scrutinee borrows, as today.
      *As built 2026-10-10* (V3b, feat/vbd-consuming-match): see V3b
      Generation B step 2, "the by-value scrutinee".

27. **The compiler may elide a `.clone()` whose source is dead, as an
    optimization, never as semantics.**
    - **When.** Only where the move checker would accept the move instead:
      `x` is an owner, nothing borrows it (no local borrow, re-pointed
      borrow, borrowing future or non-escaping closure), and this holds on
      every path.
    - **Only for compiler-known `Clone`:** `Rc`/`Arc` count bumps, and `Box`,
      std buffers and derived `Clone` whose parts are compiler-known.
    - **Only when the type reaches no `Dispose`.** Otherwise eliding would
      move or drop a dispose.
    - **Lint.** A redundant-clone lint with a `yo fix` repair removes such
      clones from the source.
    - **Phase:** V2b. The lint lands in the same PR as the first `yo fix`
      sweep that inserts `.clone()`, so that the sweep's output is linted as
      soon as it exists (amended 2026-10-05). §6 estimates that about 73% of
      the sites want a real clone, so the sweep will insert some clones
      where a move or a borrow was meant, and the lint is what catches
      them.
28. **Call arguments are exclusive.**
    - **Overlap.** Two places overlap when one is a prefix of the other.
      Decision 18's local borrows use the same rule.
      Index and projection places on one root overlap conservatively. A
      non-escaping closure argument overlaps everything it captures, which
      refines today's rule that any closure argument reaches the container
      (`_reject_if_container_reachable`, `src/types/flowability.yo`).
      A non-closure sibling reaches the container only through a
      reference-semantic edge: its own `&`/`&mut` mode, a shared handle
      (a `ref` type, `Rc`/`Arc`, a cell handle, `Weak`) or a held
      `Reference`. A value that only owns a list of the container's type is
      a different list (amended 2026-11-02, VERDICTS-12 B8-Q2,
      `issues/fixed/2026-10-31-the-element-borrow-sibling-rule-still-rejects-a-value-collection-that-cannot-alias.md`).
    - **Value roots.** A `&mut` argument, or a by-value argument of a
      non-implicitly-copyable type (a move), that overlaps any other
      argument is a compile error. Two `&` arguments may overlap.
      - This reverses TYPE_SYSTEM_SOUNDNESS Phase 5.2's forced +1
        (`src/types/flowability.yo`, `docs/*/FLOWABILITY.md`), which would
        be a hidden deep copy.
      - **Corrected 2026-11-11 (audit A6):** a `&mut` argument is an
        exclusive access at the call's activation whatever the callee's body
        does; the mutation summary feeds D3 and the runtime asserts only.
    - **Through an `Rc`/`Arc`.** A `&` argument projected through `Rc`
      cells (`f(&node, &node.name)`, where `f` writes `name` through
      the other handle) marks every cell on its path shared-borrowed for the
      call.
      - A write through those cells trips §3.10's assert, and so does an
        exclusive acquire whose path crosses them, such as
        `s := &mut node.name; s.push_str(…)`.
      - This replaces Stage 0's +1.
      - Stage 1's summaries may skip the mark for a read-only callee, but
        only if they also count writes to uncounted buffers reached through
        an `Rc`.
    - **Phase.** The value-root rule lands with V2b. The `Rc` arm is its own
      PR after V1 step 1.
    - **As built (2026-10-13): a move inside a later argument.** The
      arguments are evaluated in order, so a place an argument lends (`&x`,
      `&mut x`, `&mut x.f`, a borrowed receiver) is borrowed while the later
      arguments run. A later argument that moves the place's root binding,
      in a nested call or a block (`f(&mut a, eat(a))`), is E0910
      (`_check_call_lent_place_moves`, `src/evaluator/calls/function.yo`;
      `issues/fixed/a-later-argument-can-move-the-place-an-earlier-argument-lends-to-a-call.md`).
      An overwrite or a `&mut` relend in a later argument stayed accepted for
      a plain call (the callee was said to see the new value); a borrowing
      future rejects all three (§3.13 A2).
    - **Extended 2026-11-07 (VERDICTS-31 P9; v0.2.77):** a `&` LOAN (a
      reference binding) whose last use lies inside a later argument of
      the same call does not conflict with the receiver's or an earlier
      argument's `&mut` activation — the reservation/activation split is
      stated for loans, not only for by-name places. `r := &xs;
      xs.push(i32(r.len()))` is accepted; a use of `r` after the call is
      E0911.
      - **Corrected 2026-11-11 (audit D1):** the loan has ended at the
        activation only if the later argument's VALUE does not carry the
        loan's origin. `r := &xs; xs.push(i32(r.len()))` is accepted because
        `r.len()` is an integer; `f(&mut xs, r)`, `f(&mut xs, first(&xs))`
        and `f(&mut xs, h)` with `h` holding `&xs(0)` are rejected (E0910
        or E0911, by what holds the loan), in either argument order. An argument's value is a loan the call holds until
        it returns (`REFERENCES_AND_ORIGINS.md` O3 step 2).
    - **As built (2026-10-14): the two-phase borrow rule.** A `&x.f`
      argument is read before the later arguments run, so an overwrite or a
      `&mut` relend of `x` in a later argument dropped what the callee read.
      A plain call now rejects all three too (E0910,
      `issues/fixed/a-later-argument-can-overwrite-the-place-an-earlier-argument-lends-to-a-call.md`):
      an argument's borrow starts when it is evaluated and lasts until the
      call returns; a read or a `&` relend in a later argument passes. The
      lent places include an operand an operator's method borrows
      (`a == make(eat(a))`,
      `issues/fixed/2026-10-14-an-operator-operand-lent-to-its-method-can-be-moved-by-the-other-operand.md`)
      and the receiver of a call that omits defaulted parameters
      (`issues/fixed/2026-10-14-a-method-call-omitting-a-defaulted-parameter-skips-the-lent-receiver-check.md`).
29. *(Superseded by decision 30, which needs no lowering rule.)* It
    recorded two facts that still hold:
    - **Hylo passes every parameter and result by pointer**, adding only
      LLVM attributes (`noalias`, `nofree`, `nocapture`, and `readonly` for
      `let`; `hylo-lang/hylo`, `Sources/CodeGen/LLVM/Transpilation.swift`),
      and keeps C calls separate (`CallFFI`).
    - **Rejected lowerings,** each decided by the compiler instead of
      written:
      - a byte threshold, which differs by target ABI;
      - a scalar-pair rule;
      - a per-type marker.
30. **Parameters are by value by default, and `x : &T`/`x : &mut T` spell
    the borrows** (§0.2).
    - **Why.** A parameter's C representation must be readable from its Yo
      signature (the maintainer, 2026-10-05).
    - **Three modes:** by value (`x : T`), the borrows `x : &T` and
      `x : &mut T`, and the consuming `sink(x) : T` that V3b kept.
    - **Receivers are explicit:** `self : &Self`, `self : &mut Self`, and
      `self` for consuming. This was chosen over defaulting `self` to a
      borrow.
    - **The same spelling in every position**, so every position owns by
      default and spells a borrow.
    - **Why the sigils** (decisions 42 and 43). The call site writes
      `f(&x)` / `f(&mut x)` (decision 33), and the slot that receives it
      says the same thing, in the spelling every reader knows. `&(T, p)`
      is a first-class type parameterized by an origin with checked
      elision (decision 43, amended 2026-10-19), so a borrow
      can be named, passed and stored anywhere its origins follow, and
      every check stays readable in one signature.
      - **The C stays readable from the signature.** Codegen lowers
        `x : &T` to `T x` for a small `Copy` `T` and to `const T*`
        otherwise (decision 34), a function of the monomorphized type
        alone.
      - **Operators borrow only where they read:** comparisons take `&`
        operands and arithmetic takes its operands by value, Rust's split
        (decision 34).
    - **Writes.** A by-value parameter is the callee's own value, so writing
      it is legal. A write through `&T` is E0908.
    - **Callbacks.** std's `for_each`, `map`, `filter` and `with_lock` take
      `f : &Impl(Fn(…))`.
    - **Async.** A future capturing `&`/`&mut` arguments of owning types is
      second-class (A2).
    - **The cost:**
      - `&` appears on most `String`, collection, `Rc` and generic
        parameters, and on every reading receiver.
      - A forgotten `&` on an owning type shows up at the caller as E0901,
        and the note names `x : &T` in the callee before `x.clone()` at the
        call.
      - Borrow-by-default (Hylo, Swift, Mojo) was the alternative, rejected
        for its hidden lowering.
    - **Migration is mechanical**, because today's plain parameter already
      means a read-only borrow. See V3b.
31. **A pattern spells the wrapper it looks through, as in Rust.**
    Confirmed 2026-10-05 by the maintainer; it resolves the former §9 Q12.
    - **The rule.** A `Box(Expr)` or `Rc(Expr)` scrutinee does not match
      `Expr` patterns implicitly. The pattern names the wrapper: `Box(p)`
      matches the payload of a `Box` against `p`, and `Rc(p)` and `Arc(p)`
      do the same for their cells.
      - Example: `match(e, .Add(Box(.Num(a)), Box(.Num(b))) => a + b, …)`.
    - **Bindings inside `Rc(p)`/`Arc(p)` borrow** (decision 26), because
      other handles may share the cell. Bindings inside `Box(p)` follow the
      scrutinee's mode.
    - **Why explicit.** It keeps every indirection visible where it is
      crossed, which is the point of this plan. A pattern written against a
      `Box` child is also not silently re-read when a type changes `Rc` to
      `Box` or back.
    - **Rejected: implicit see-through,** which is what `ref(enum)` gives
      today and what the ~3,500 tree arms assume.
    - **Cost.** V4 rewrites the arms that destructure children. The rewrite
      is mechanical: each pattern position whose type is a wrapper gains
      the wrapper's constructor.
    - **As built, Generation A (2026-10-13, `feat/vbd-v4-wrapper-patterns`).**
      `Rc(p)` and `Arc(p)` are one evaluator rule
      (`_wrapper_pattern_ctor` in `src/evaluator/exprs/pattern_compile.yo`:
      a one-argument call whose callee is the `Rc`/`Arc` constructor in
      scope, checked against the position's constructor id) that compiles
      to the existing `Pattern.ThroughBox` node, and one codegen rule (its
      arm in `src/codegen/exprs/match.yo`, which now also dereferences a
      pointer to the cell first). Exhaustiveness and usefulness go through
      the wrapper (`norm_position_type` presents an `Rc`/`Arc` column as
      its payload); bindings inside borrow; `(c := Rc(p))` binds the cell
      and `Rc((x := p))` the payload; the async emitter and the verifier
      (outside the subset) take the node unchanged. Tests:
      `tests/match_nested.test.yo`, `tests/match_async_arms.test.yo`.
      - An `Arc(T)` position takes only the wrapper spelling: it was never
        looked through implicitly, and a structural pattern there is E0609
        naming `Arc(p)`.
      - **Not yet:** the implicit look-through at an `Rc(T)` position stays
        until Generation B, because `src/` and `std/` arms rely on it and
        cannot spell `Rc(p)` before a `SEED_VERSION` carries this rule.
        Generation B deletes it, rewrites those arms, and renders witnesses
        with the wrapper (`.Cons(_, Rc(.Nil))`; today they print the payload
        pattern alone). `Box(p)` joins `_is_wrapper_ctor_name` with V1
        step 2's unique `Box`, which does not exist yet.
      - The E0609 message that named the payload type (`Pattern
        Rc(.Leaf(a)) cannot match a value of type T`) was not a separate
        bug: the implicit look-through ran first and compiled `Rc(…)`
        against the payload as a constant. The wrapper rule runs before it.
    - **As built, Generation B (2026-10-14,
      `feat/vbd-d31-rc-pattern-genb`).**
      - **The look-through is gone.** A structural pattern at an `Rc(T)`
        position takes the `Arc` branch's error, E0609 "a pattern does not
        look through a cell implicitly", whose help spells the pattern
        inside `Rc(…)` and names the migration.
      - **`yo fix <path> --migrate rc-pattern`.** Every file is evaluated
        with a recorder on (`record_rc_pattern_site`, `src/expr_info.yo`):
        the look-through, which is otherwise the error, records the
        pattern's leftmost token and printed form and looks through. The
        driver (`_run_migrate_rc_pattern`, `src/main.yo`) finds each pattern
        in the source by parsing candidate spans until one prints as
        recorded (across lines; a parenthesized pattern starts at its
        grouping `(`), and inserts `Rc(` and `)`, so nested sites compose
        in one pass. A site whose text does not print as recorded is listed
        and left as written.
      - **Measured: 19 patterns, all in `tests/`** (`match_nested`,
        `match_async_arms`, `move_only`, `rc_cell`); none in `std/` or
        `src/`, whose recursive types are `ref` types or reach their
        children through `ArrayList(Self)`, not `Rc`. The ~3,500 arms the
        "Cost" bullet counted are V4's, when `TypeValue`'s children become
        cells. A second pass found nothing.
      - **Witnesses** render through the wrapper: `_useful`
        (`src/pattern.yo`) wraps its column's witness in `Rc(…)` or
        `Arc(…)` when the column is that cell (`.Node(Rc(.Node(_, _)),
        Rc(.Leaf(_)))`); the same-column steps (`At`, `ThroughBox`, `Or`)
        recurse into `_useful_at`, so the wrapper is spelled once.
      - **`Box(p)`, Generation A.** `Box` joined `_is_wrapper_ctor_name`
        for V1 step 2's unique `Box` (its position test is
        `is_unique_box_type`, and its payload has no compile-time value).
        A `Box` position is still looked through implicitly, and its
        witnesses stay bare: `src/` cannot spell `Box(p)` before a
        `SEED_VERSION` carries it. The next seed-gated step deletes that
        look-through the same way (`yo fix --migrate rc-pattern` would
        need a `Box` twin).
      - **Tests:** `tests/match_nested.test.yo` (E0609 at a variant child,
        at an `Rc` scrutinee and at `Rc(i32)`; witnesses through `Rc`),
        `tests/rc.test.yo` (`Box(p)` at any depth, at the scrutinee with
        one drop, and at a position that is not a `Box`), and the cli case
        `tests/cli-cases/fix-migrate-rc-pattern`.

32. **A member name both the wrapper and its payload have is an error;
    the wrapper's is spelled `Rc.clone(w)`.** Confirmed 2026-10-05 by the
    maintainer ("whenever we could be explicit, lets do explicit").
    - **The rule.** If `w : Rc(T)` (or `Box(T)`, `Arc(T)`) and both the
      wrapper and `T` have a member `m`, then `w.m` is an error. It names
      both spellings:
      - `Rc.clone(w)` for the wrapper's member (`Box.clone(b)`,
        `Arc.clone(a)`);
      - `w.*.clone()` for the payload's.

      A name only one of them has forwards (§3.3).
    - **Scope (VERDICTS-63, 2026-11-15).** This is the rule for handles
      (`Box`, `Rc`, `Arc`, raw pointers): a handle and its payload are two
      objects. An owner (`ArrayList`, `String`) and its `.*` are one value at
      two types, so the owner's own member wins and the clash check does
      not fire.
    - **Raw pointers are covered too** (amended 2026-10-06, decision 36).
      If `p : *(T)` and both the pointer and `T` have a member `m`, then
      `p.m` is an error naming `p.*.m()` for the pointee's member and the
      implicit copy `q := p` for the pointer. In practice the only shared
      names are `Clone`/`Copy` members against a function-typed pointee
      field, because method calls through a pointer do not auto-dereference
      today. This part needs no seed and lands in decision 36's Generation A
      (see its "Raw pointers and `clone`" bullet).
    - **This is Rust's convention, made a rule.** Rust's `w.clone()` on an
      `Rc` compiles and means the handle copy. The Rust book recommends
      `Rc::clone(&w)`, and clippy's `clone_on_ref_ptr` lint enforces it, so
      that a cheap handle copy reads differently from a deep clone. Yo
      rejects the ambiguous form outright.
    - **The spelling needs one small feature:** calling a method through an
      unapplied generic type constructor, with its arguments inferred from
      the receiver (`Rc.clone(w)`, as Rust infers `Rc::clone`'s `T`).
      Landed as V1 Generation A (§6 V1); before it, `Rc(T).clone(w)`
      worked and `Rc.clone(w)` was E0610.
    - **Phase.** The unapplied-constructor call is V1 Generation A. The
      clash error and the call-site sweep are Generation B, after a
      `SEED_VERSION` carries Generation A, since the sweep writes
      `Box.clone(w)` into `src/` and `std/`.

33. **A borrow is marked at the call site too: `&x` lends to a `&T`
    parameter, `&mut x` to a `&mut T` one, and a bare `x` passes by value.**
    Confirmed 2026-10-05 by the maintainer.
    - **Why.** Without it, `show(s)` (a borrow) and `take(s)` (a move) look
      the same at the call, although one keeps `s` and the other consumes
      it. Decision 30 made the declaration readable, and this makes the
      call readable too. It is Rust's spelling and reading (`&s`,
      `&mut s`).
      - Swift and Hylo mark only the mutable case (`&x` for an in-out
        parameter);
        marking both follows "explicit whenever possible".
    - **Examples:**
      ```yo
      swap(&mut x, &mut y);
      show(&s); // s stays usable
      take(s); // moved
      match(&opt, .Some(v) => print(v), .None => ()); // decision 26
      ```
    - **A mismatch is an error, never a conversion.** A bare `s` passed to
      a `&T` parameter is an error naming `&s`. A `&s` passed to a
      by-value parameter is an error naming `s` or `s.clone()`. So the
      marker always tells the truth.
    - **Exempt, because nothing is left to keep:**
      - method receivers: `s.len()`, not `(&s).len()`, because the method's
        `self : &Self`/`self : &mut Self` spells it. Rust exempts receivers
        the same way;
      - temporaries, literals and closure literals passed to a `&T`
        parameter: `show(make_name())`, `xs.map(x => x + 1)`. A temporary
        cannot go to a `&mut T` parameter, which needs a place;
      - operator operands, whose mode the operator's trait spells
        (decision 34).
    - **Address-of becomes `addr_of(x)`.** `&x` used to make a raw pointer
      `*(T)` usable only in `pragma(Pragma.AllowUnsafe)` code; since V3b
      step 3 `&x` at a call site is only the borrow marker. A word makes
      unsafe pointer creation searchable and frees the sigil for safe code.
      - `addr` was rejected because it has 558 uses as an identifier
        (socket addresses), and Yo has no shadowing.
      - `addr_of` is Rust's `ptr::addr_of!`, and it is unused in the tree.
    - **`&mut` is one prefix token.** So `&mut s.items`
      borrows `s.items`, and `&&` (logical and) is unaffected.
    - **Vocabulary.** Declarations, arguments and scrutinees use the same
      sigils (decision 42): `s : &String`, `self : &mut Self`,
      `y := &place` in a declaration, `&s` / `&mut s` at a call.
    - **Phase.** V3b, with decision 30: Generation A accepts both forms, and
      Generation B sweeps and turns the mismatch error on.

34. **An operator's trait spells its operands' mode once: comparisons
    borrow, arithmetic, bitwise and unary operators take their operands by
    value.** Confirmed 2026-10-05 by the maintainer; an audit raised it,
    because decision 33 did not cover an operator's operands.
    - **Amended 2026-10-11 by maintainer directive: Rust's split.** The
      arithmetic, bitwise and unary traits take their operands BY VALUE, as
      Rust's `Add::add(self, rhs: Rhs)` does:
      `(+) : (fn(lhs : Self, rhs : Rhs) -> Self.Output)`. Only `Eq`, `Ord`,
      `ComptimeEq` and `ComptimeOrd` keep `&` operands.
      - **Covered:** `Add`, `Sub`, `Mul`, `Div`, `Mod`, `BitAnd`, `BitOr`,
        `BitXor`, `BitLeftShift`, `BitRightShift`, `Negate`, `LogicalNot`
        and `BitNot`, and their `Comptime*` twins
        (`comptime(lhs) : Self`, `comptime(self) : Self`). The range traits
        keep the `&` endpoints they have today. This amendment does not
        touch them.
      - **Why Rust's split.** A comparison only reads its operands, so it
        borrows them, and `a == b` stays the cheapest call on `String`
        (see "Why" below). Arithmetic BUILDS a value. Taking the operands by
        value lets an impl reuse an operand's storage, which is how Rust's
        `String + &str` appends into the left operand's buffer. It also
        makes the operand's type the impl's parameter type, so an impl on
        plain data reads `fn(lhs : Self, rhs : Self)` with no sigils. The
        2026-10-05 objection, that `+` on an owning type "would consume
        silently", is answered by the copy rules rather than by the trait:
        - a `Copy` operand is copied;
        - an implicitly copyable one (`String` today, until V2b) is shared,
          its count incremented, exactly as `t := s` shares it;
        - a move-only operand moves, and a later use is E0901.

        Once V2b makes `String` explicit-copy, `a + b` that must keep `a`
        will be written `a.clone() + b`, as in Rust.
      - **The borrowed form under decision 43 is an impl on a reference**,
        `impl(&T, Add(&T)(...))`, which is Rust's `impl Add<&str> for String`
        and `impl Add for &BigInt`. This reverses the 2026-10-05 rejection of
        "impls on borrows", which rested on borrows not being first-class.
        Decision 43 makes `&T` a type that an impl can name.
        Until decision 43's phase lands, an operator on an owning type takes
        its operands by value.
      - **Dyn.** `LogicalNot`'s `(!)` is still the one operator with a vtable
        slot, and its `self` is now owned by the impl. The wrapper therefore
        hands the impl a COPY of the payload, its counted fields
        incremented, because the Dyn keeps owning the original. A
        move-only payload has no copy, so boxing one into a Dyn with a
        by-value-`self` slot is E0614
        (`issues/fixed/a-by-value-self-called-through-a-dyn-frees-the-payload.md`;
        before this fix, every call freed the payload the Dyn still held).
      - **The check is unchanged.** An impl whose operand mode differs from
        the trait's is the conformance error ("as written"). A `&Self` `Add`
        impl and a by-value `Eq` impl are both rejected
        (`tests/parameter_modes.test.yo`). `yo fix --migrate params`
        rewrites only plain parameters to `&T`, so the conforming sweep back
        to by value was done by hand. It touched `std/prelude.yo`,
        `std/string/string.yo` (`String`'s `(+)`) and
        `std/time/duration.yo` (`Duration`'s `(+)`/`(-)`). Every other impl
        in the tree already wrote by-value operands or a lambda, which
        takes the trait's modes.
      - **`Index` takes its index by value** too:
        `index : (fn(self : &mut Self, idx : Idx) -> *Self.Output)`, as
        Rust's `Index::index(&self, index: Idx)`
        (`issues/retired/index-trait-borrows-its-index-and-takes-self-mutably.md`).
        Every `Idx` in the tree is a `Copy` scalar or a string key, so no
        call site changes; the impls are `std/encoding/json.yo` (`String`,
        `usize`), `std/collections/hash_map.yo` and
        `std/collections/btree_map.yo` (`K`). The dispatch path
        (`try_to_call_with_index_trait`) runs the normal by-value argument
        rule (`consume_argument_for_parameter`) on the index argument: the
        specialized `index` drops its by-value parameter on every exit, so
        an RC-typed index is shared (+1) at the call site. A heavy index
        type borrows by instantiating `Idx` with a reference type once
        decision 43 makes `&T` a type. **The `Index`/`IndexMut` split is
        confirmed** (maintainer, 2026-10-11 — the retired half of
        `issues/retired/index-trait-borrows-its-index-and-takes-self-mutably.md`
        is real work, not a closed record): with decision 24's projections
        (V2b), `Index` relaxes to
        `index : (fn(self : &Self, idx : Idx) -> &Self.Output)` — a
        read-only projection that type-checks through a shared borrow — and
        `IndexMut(Idx)` is added with
        `index_mut : (fn(self : &mut Self, idx : Idx) -> &mut Self.Output)`,
        which element assignment (`xs(i) = v`) and every write-through
        dispatch. The split lands there and only there because it is
        meaningful once the result is a borrow instead of `*Self.Output`:
        a `&Self` receiver handing out a mutable raw pointer would be the
        very hole the split exists to close, and flipping the result type
        alone is impossible before the split exists — reads and writes ride
        the same `index` today (`arr(i) = v` desugars through it), so a
        read-only `&Self.Output` return leaves element assignment with no
        path until `index_mut` takes the writes. `IndexUnchecked`
        (`std/prelude.yo:394`, `index_unchecked : (fn(self : &mut Self,
        idx : usize) -> *Self.Output)`, the bounds-check-free twin) splits
        the same way in the same PR: a read half
        `self : &Self -> &Self.Output` and an unchecked-write twin, both in
        the `pragma(AllowUnsafe)` territory INDEX_TRAIT's goals reserve for
        unchecked access. `plans/reference/INDEX_TRAIT.md`'s
        "No `IndexMut`" position is superseded from the same date.
    - **The rule.** The prelude's comparison traits declare their operands
      `&`, for example `Eq`'s `(==) : fn(lhs : &Self, rhs : &Rhs) -> bool`.
      - It covers `Eq` and `Ord`; every other operator trait takes its
        operands by value (the amendment above).
      - The range traits (`RangeOp`, `RangeInclusiveOp`) are the exception.
        A range stores its endpoints, so like a constructor it takes them by
        value.
      - **The `Comptime*` twins follow the same rule** (amended 2026-10-09
        by the maintainer; they were out of scope). `ComptimeEq` and
        `ComptimeOrd` take `comptime(lhs) : &Self`/`comptime(rhs) : &Rhs`
        (the other twins are by value since the 2026-10-11 amendment): the
        binding time wraps the label and the borrow sits on the type, as
        `ComptimeIndex` writes `comptime(self) : &mut Self`. An explicit
        `comptime(x) : T` parameter is by value like a run-time one,
        `comptime(x) : &T` borrows and `comptime(x) : &mut T` is
        exclusive; the implicit `generic(...)` and
        `using(...)` parameters are erased and a `Type`-valued parameter has
        no mode. The traits are `ComptimeAdd` through `ComptimeBitXor`,
        `ComptimeEq`, `ComptimeOrd`, `ComptimeNegate`, `ComptimeLogicalNot`
        and `ComptimeBitNot`; the two `ComptimeRange*` traits are excepted
        like their run-time twins.
      - **Operand names.** The binary traits name their operands `lhs` and
        `rhs` (`std/prelude.yo`), and the unary traits name theirs `self`.
        An impl may name its first operand `self`, as std's do; the name
        does not change the mode. The rule covers every operand alike, so a
        binary operator has no receiver in decision 30's sense.
    - **Every impl writes the trait's mode, `Copy` or not** (amended
      2026-10-09 by the maintainer; it replaces the 2026-10-05 amendment
      that let an impl on an implicitly copyable type take an operand by
      value). Where the trait declares `x : &T`, the impl writes
      `x : &T` for every `T`:
      ```yo ignore
      impl(Point, Eq(Point)(
        (==) : (fn(lhs : &Self, rhs : &Self) -> bool)(...)
      ));
      ```
      - **A parameter's mode is part of the function type for every
        type.** `fn(x : &T)` and `fn(x : T)` are two types even when
        `T` is `Copy`, and the impl check compares modes without asking
        whether a type is `Copy`. The 2026-10-05 rule made a function
        type's identity depend on that question, whose answer changes with
        impl registration order (the prelude evaluates parameters before
        `Copy` exists) and, for a generic `T`, with the instantiation. Type
        identity also keys the specialization memo and the C type names.
      - **The cheap lowering moves to codegen.** For a `Copy` type, a copy
        keeps every promise a `&` borrow makes, so passing a small
        `Copy` operand by value is an ABI choice, not a language one.
        Codegen lowers `x : &T` to `T x` when `T` is `Copy` and small,
        and to `const T*` otherwise. The choice is a function of the
        monomorphized type alone, so the definition, every call site and
        every `Dyn` slot agree. Today every `&T` parameter lowers to `T x`;
        the rule matters once a large `&T` lowers to `const T*`.
      - **`Dyn` needs no adaptation.** Every impl of a member has the
        trait's modes, so a slot's signature and the impl's agree; the
        `*argN` load the 2026-10-05 rule needed is gone. The receiver is
        `void* self_ptr` in every slot, whatever its mode.
      - **Which operators have a slot** (corrected 2026-10-05; #1229 said
        `Eq(String)`'s `(==)` had one, and it does not): a slot needs a
        first parameter labelled `self` (`dyn_member_is_method`,
        `src/types/utils.yo`), so no binary operator has one, and
        `dyn_member_unsafe_reason` removes `Negate` and `BitNot` (their
        result mentions `Self`). That leaves `LogicalNot`'s `(!)`.
      - **The check.** An impl operand whose mode differs from the trait's
        is the existing conformance error ("does not implement required
        trait … as written"). An operand written `x : &mut T` is an error,
        because no operator writes an operand.
      - **The sweep** is `yo fix --migrate params`: at the conformance
        check it rewrites an impl's plain operand to `x : &T` when that is
        the only difference. An impl whose operands are a lambda
        (`(lhs, rhs) -> …`) takes the trait's modes and needs no edit.
    - **No marker at the operator.** `a == b` never consumes or writes an
      operand, and `a + b` takes its operands by value under the copy rules
      (2026-10-11 amendment); neither is marked.
      - The operator itself is the marker, as `.` is for a receiver
        (decision 33).
      - A `&` on an operand is an error.
    - **Why.** On `String`, `==` is the most frequent call in the compiler:
      the comment on `std/string/string.yo`'s `Eq` measures it at ~38% of a
      stage-2 emit.
      - By-value operands would move the right operand of every comparison.
      - Markers would put two sigils on it (`&a == &b`) to say what every
        operator means.
    - **Arithmetic builds a new value.** `first + last` on `String` leaves
      both operands usable (until V2b; under the 2026-10-11 amendment the
      operands are by value, so V2b's explicit-copy `String` writes
      `first.clone() + last` to keep `first`). A consuming concatenation is a named method
      (`s.append(t)`). Yo has no compound assignment, so `buf = buf + t` is
      an ordinary assignment.
    - **Rejected:**
      - markers on operands;
      - `&` for every impl, which puts small value types behind a
        pointer;
      - a mode parameter on the trait (`Add(Rhs, mode)`), heavy machinery
        for one rule.
    - **Indexing is not covered:** `xs(i)` is a projection (decision 24).
    - **Phase.** V3b.
      - Generation A adds `&` to the traits' operands. It also adds the
        impl check: `&`, or by value for an implicitly copyable type.
        Today's plain parameters already borrow, so no program changes
        behaviour.
      - The Generation B sweep rewrites the operands of operator impls on
        types that are not implicitly copyable to `&`. The impls on plain
        data keep their by-value operands.
      - The 2026-10-11 amendment returned the arithmetic, bitwise and unary
        traits to by-value operands; the `&` operands above now hold for
        `Eq` and `Ord` only.
      - Tests:
        - a by-value `Point` `+` emits `Point op(Point, Point)`;
        - a `String` `==` emits `const String*` operands (before the
          amendment this test used `+`);
        - a `&Self` `Add` operand and a by-value `Eq` operand are the impl
          error;
        - a `&mut` operand is an error;
        - generic `a + b` calls each impl with its own convention.

35. **A closure may carry a capture list: a record literal before its
    parameters.** Proposed and confirmed 2026-10-05 by the maintainer.
    - **The form.**
      ```yo
      h := ({ x, y : &y, z : &mut z }(m : i32) => (x + y + z + m));
      h2 := ({ s2 : s.clone() }() => log(s2));
      xs.for_each({ &mut count }(x : i32) => {
        count = (count + x);
      });
      ```
      - **Desugaring.** The parser already rewrites `{...}` to `_(...)`, so
        `{...}(params) => body` is `_(...)(params) => body`.
      - A record is not callable, so the shape is new and ambiguous with
        nothing.
    - **Vocabulary.** It follows decision 33. The left of an entry names
      the field; the right initializes it, like an argument, so the sigil
      on the right carries the mode (`y : &y`, `z : &mut z`).
    - **Puns, like `{ x }` for `x : x`:**
      - `&y` is `y : &y`, and `&mut z` is `z : &mut z`.
      - The long form renames a capture or captures a projected place:
        `name : &self.name`.
    - **Entries:**
      - **`x` (or `x : e`) is by value.** Plain data copies. An owning value
        moves at its last use; otherwise it is E0901, and the note names
        `x : x.clone()`.
      - **`y : &p` and `z : &mut p` borrow a place.** A borrow of a
        temporary is an error (`t : &make_name()`), because the
        temporary dies before the closure does.
      - Any other initializer is an ordinary by-value field: `n :
        s.len()`, `s2 : s.clone()`.
    - **The list is exhaustive.**
      - With a list, the body may name only the listed captures and
        module-level items.
      - `{}()` captures nothing, which asserts the closure is pure of local
        state.
      - Without a list, decision 22's rules are unchanged: a literal passed
        to an `f : &Impl(Fn(…))` parameter borrows implicitly.
    - **The closure's kind follows its capture record** (decision 22's
      structural rule):
      - A `&` or `&mut` capture makes the closure second-class. It cannot
        be stored, returned, spawned, or passed to a by-value (escaping)
        parameter. In `io.async`, it is a borrowing future (§3.13 A2).
      - A `&mut` capture also makes it move-only, because two copies of one
        exclusive borrow would alias. `&` captures copy freely.
      - The borrows follow decisions 18 and 28. A captured place is frozen
        for the closure's live range, and a closure argument overlaps
        everything it captures, so `g(&f, &mut z)` stays an error.
    - **`&mut` captures on non-escaping closures are new.** This amends
      decision 22, which forbade `&mut` captures, and decision 23.
      - It is sound for the reason Swift's non-escaping closures may
        capture an in-out parameter: the closure cannot outlive the borrow, and nothing
        else reaches the place while the closure is live.
      - A call writes through the captured pointer, so `Fn`'s call stays
        `self : &Self` and no `FnMut` is added (decision 37 explains why;
        amended 2026-10-10, when decision 37 added `FnMut` with decision
        43).
      - It replaces the `Rc` counter that a `for_each` body needs today.
    - **Parsing.** `{ x, y } => …` is a record pattern in a `match` arm.
      `{…}(params) => …` is accepted only where a closure is expected, and
      an arm pattern of that shape is an error. A parser test covers both.
    - **Rejected:**
      - `[&s, t]() => …` (C++/Rust style), which does not fit Yo's
        syntax;
      - leaving the capture mode implicit only, which was deferred until a
        Yo-shaped spelling appeared.
    - **Phase.** V3b. It needs the `&` / `&mut` sigils, so
      Generation A adds the form, and the V3b sweep needs no migration for
      it.
    - **Tests:**
      - each entry kind;
      - the puns;
      - exhaustiveness (naming an unlisted local is an error);
      - an escaping closure with a borrow capture is an error;
      - a `&mut` capture counter through `for_each`;
      - copying a `&mut`-capturing closure is E0901;
      - `g(&f, &mut z)` is an overlap error;
      - the `match`-arm parse.

36. **Implicit copy is a trait: `Copy`.** Confirmed 2026-10-05 by the
    maintainer. A named type copies implicitly only if it implements
    `Copy`, as in Rust. This replaces decision 16's structural rule for
    named types.
    - **Why.**
      - **The author promises the copy as part of the API.** Under the
        structural rule, adding a private `String` field to a public
        struct silently turned every caller's `p2 := p` into E0901.
      - **Some plain-data types should not copy** although they could: an
        `Fd(i32)` without a `Dispose`, a type-state token, an arena index
        that must stay unique, an `Array(u8, 4096)`.
      - **Generic code can state the requirement** (`where(T <: Copy)`),
        so a bound-checked generic body needs no per-instantiation
        check.
      - "Explicit whenever we can" (the maintainer).
    - **The rule.**
      - `Copy :: trait(where(Self <: Clone))` is a prelude marker with
        `Clone` as its supertrait, the same `where(Self <: …)` declaration
        form other traits use (docs/en-US/DESIGN.md). So **`where(T <: Copy)`
        implies `T <: Clone` in a generic body**, as `T: Copy` does in Rust:
        `x.clone()` needs no second bound. If the seed cannot compile the
        supertrait form in `std/prelude.yo`, Generation A expands the bound
        in the compiler, and the declaration follows in Generation B.
      - A struct, enum or newtype opts in with `derive(T, Copy, Clone)`, or
        with `impl(T, Copy())` beside a `Clone` impl. A generic type uses
        `impl(generic(T : Type), where(T <: Copy), Pair(T), Copy())`.
      - **The impl is checked.** Every field, payload and element must be
        `Copy`, and the type must not implement `Dispose`, which is Rust's
        `Copy`/`Drop` exclusion. A failing impl is an error naming the
        first non-`Copy` part.
      - **`Copy` and `Clone`** (amended twice on 2026-10-06 by the maintainer.
        The first text rejected `derive(T, Clone)` on a `Copy` type, which
        made a conditionally `Copy` generic type impossible to write. The
        second amendment makes `Copy` require `Clone`, as in Rust.)
        - **`Copy` requires `Clone`**, Rust's `Copy: Clone` supertrait.
          `impl(T, Copy())` needs a `Clone` impl that covers the same
          instantiations. `derive(T, Copy)` without `Clone` is an error
          naming `derive(T, Copy, Clone)`. The compiler never synthesizes a
          `Clone` impl.
          - **Why.** A synthesized impl is an implicit one:
            `Type.impls(Point, Clone)` would be true, and `where(T <: Clone)`
            would accept `Point`, with no `Clone` in the source.
          - Synthesis also needs coherence rules for impls nobody wrote: an
            inherited conditional bound, and no overlap with a derived or
            hand-written generic `Clone`. A supertrait check is one rule.
          - `derive(T, Copy, Clone)` is what Rust programmers, and agents,
            already write.
          - The cost is one word per `Copy` type, added by the decision 36
            sweep.
        - **`derive(T, Clone)` is allowed.** A derived clone is field-wise,
          and for `Copy` fields that is exactly the bitwise copy, so it
          cannot diverge. It is the spelling for a type that is `Copy` only
          under a bound:
          ```yo
          Pair :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T, b : T));
          derive(Pair(T), Clone); // Pair(String) needs it
          impl(generic(T : Type), where(T <: Copy), Pair(T), Copy()); // Pair(i32) is also Copy
          ```
        - **A hand-written `Clone` is an error only on a type that is `Copy`
          for every instantiation:** a concrete `Copy` type such as
          `Point`, or a generic type whose `Copy` impl has no bound. There
          the impl can only be redundant or divergent (`log("cloning")`),
          and a divergent one would break the rule that cloning a `Copy`
          value is the copy. Generic code calling `x.clone()` on a `Copy`
          `T` relies on that rule. Decision 27's elision does not, because
          it only elides compiler-known clones. The error names
          `derive(T, Clone)`.
        - **A generic hand-written `Clone` that also serves non-`Copy`
          instantiations is allowed.** The prelude `Option(T)`'s
          `.Some(v) => .Some(v.clone())` is one: at a `Copy` `T` its
          structural clone reduces to the copy.
        - **The one difference from Rust.** Rust's documentation says a
          `Copy` type's `Clone` must equal the copy, but leaves divergence
          to a Clippy lint (`expl_impl_clone_on_copy`). Yo enforces it in
          the one case that can be checked without breaking generics.
      - **Prelude impls,** each beside its `Clone`: the integers, floats,
        `bool`, `rune`, `unit`, raw pointers, `fn` pointers and `str` views;
        `Option(T)` and `Result(T, E)` with `where(T <: Copy)` (and
        `E <: Copy`).
      - **Raw pointers and `clone`** (corrected 2026-10-06; the first text
        said `p.clone()` auto-dereferenced to the pointee today, which is
        false).
        - **Today:** a method call through a raw pointer does not
          auto-dereference. `q.clone()` on a `*(Point)` is E0610, because
          receiver resolution skips pointer receivers
          (`src/evaluator/calls/function.yo`, the `!is_pointer_type` guard).
          A field read (`q.x`) and a call of a function-typed pointee field
          (`q.getv()`) do auto-dereference.
        - **So `*(T)`'s new `Clone`, a pointer copy, changes no working
          program's meaning,** except one corner: a pointee field of
          function type named `clone` (or another `Clone`/`Copy` member
          name), called through a pointer.
        - **That corner gets decision 32's clash rule:** a member both the
          pointer and its pointee have is an error at `p.m`, naming
          `p.*.m()` for the pointee and the implicit copy `q := p` for the
          pointer.
        - **Timing.** The pointer `Copy`/`Clone` impls and this pointer clash
          error land together in decision 36's Generation A. Neither needs
          the seed: the suggestions are `p.*.m()` and `q := p`, not
          decision 32's unapplied-constructor call. So `where(T <: Copy)`
          accepts raw pointers from Generation A on.
        - The count of affected call sites (pointer-through calls of a
          pointee fn-field with a clashing name) is expected to be about
          zero. It is measured and reported in the Generation A PR.
      - **Structural for anonymous composites.** Tuples, `Array(T, N)`,
        anonymous records `_(...)` and closures (their capture records)
        have no declaration to annotate. Each is `Copy`, and `Clone`, when
        all its parts are. Rust does the same for tuples, arrays and
        closures.
      - **Never `Copy`:** `Rc`, `Arc`, `Box`, `String`, the collections,
        `Dyn`, and every type with a `Dispose`.
    - **The three kinds become Rust's** (§0.2):
      - **`Copy`:** copies implicitly.
      - **`Clone` without `Copy`:** explicit-copy.
      - **Neither:** move-only.
      - The `MoveOnly` marker (decision 2) and its structural derivation are
        deleted, and `type_requires_explicit_copy` becomes
        `!(T <: Copy)`. Only cloning keys on `Clone`.
    - **First measurement.** Count the named plain-data types in `src/`,
      `std/` and `tests/` that are copied implicitly today, which are the
      types that need `Copy`. Do it with an audit flag like §6's before
      the sweep PR is opened. The flag is decision 36's Generation A
      `YO_AUDIT_COPY_TRAIT=1` (one stderr line per copy site,
      `needs=<types>` naming the types that must implement `Copy`).
      - **Measured 2026-10-06** (branch `feat/vbd-copy-trait`, tree-built
        binary, `YO_AUDIT_COPY_TRAIT=1 yo check <tree> --std-path ./std`):
        `src/` 2,039 copy sites over 71 named types; `std/` 640 sites over
        41 types; `tests/` (excluding `tests/internal` and
        `tests/cli-cases`) 3,106 sites over 97 types. The largest counts
        in `src/`: `TokenKind` 578, `Io` 373, `MemoryOrder` 252, `IoExn`
        200, `Exception` 131, `rune` 73, `VcOp` 51, `TypeTag` 27 — mostly
        enum tag copies. This is the PRE-flip count (the bullet below:
        "today" means after the V3b flip, whose by-value plain-parameter
        copies the audit's `argument` site already counts); the sweep PR
        re-runs it. `tests/` numbers come from the 570 of 640 files that
        plain `check` evaluates — the other 70 are negative fixtures
        (ghost/law verifier cases, duplicate-method bootstrap cases) that
        no plain `check` was ever green on, and they report nothing.
      - **Its blind spots are §6's.** Files that fail `check` report
        nothing, and a generic body counts only where something
        instantiates it. A plain-data type the audit misses flips to move
        semantics at the flip. The result is E0901 at call sites the sweep
        never touched, an error rather than corruption, and the diagnostic
        names `derive(T, Copy, Clone)`. The sweep PR therefore lists its
        uncovered files.
      - **What "today" means.** Count after the V3b flip. By then a plain
        parameter of an implicitly copyable type is a by-value copy, and
        those copies count.
    - **Phase.** Before V2b, which widens the same predicate to `String`
      and the collections.
      - **Generation A:**
        - the prelude `Copy` trait and its impls;
        - the impl check;
        - the `Copy: Clone` supertrait check and its error;
        - the `derive` rule.

        The seed sees `Copy` as an ordinary marker trait, so `std/` and
        `src/` may add their impls at once.
      - **Generation B:**
        - the `yo fix` sweep, which adds `Copy`, plus `Clone` where it is
          missing, to every named type that is copied implicitly today;
        - the flip: a named type without `Copy` is no longer implicitly
          copyable;
        - deleting `MoveOnly`.
    - **Tests:**
      - a `derive(Point, Copy, Clone)` copy;
      - `derive(Point, Copy)` without `Clone` is the error naming
        `derive(Point, Copy, Clone)`;
      - a plain struct without `Copy` moves, and a later use is E0901;
      - `impl(T, Copy())` over a `String` field is an error;
      - `Copy` plus `Dispose` is an error;
      - a hand-written `Clone` on a concrete `Copy` type is an error naming
        `derive(T, Clone)`;
      - `Pair(T)` with `derive(Pair, Clone)` and a conditional `Copy` works at
        both `i32` (implicit copy) and `String` (explicit `.clone()`);
      - the prelude `Option(i32)` stays `Copy` with its generic `Clone`;
      - a generic `where(T <: Copy)` operator impl;
      - a tuple of `Copy` parts copies implicitly;
      - a closure whose captures are all `Copy` copies implicitly — read
        through decision 38 A (cross-referenced 2026-10-07, audit #1251
        finding 7): only closures with NO `&mut` captures qualify. A
        `&mut`-capturing closure is second-class and move-only however
        copyable its capture record's words are, so the anonymous-composite
        rule must not derive `Copy` for it.

37. **`FnOnce` and `FnMut` are added: three call traits, as Rust has
    them.** `FnOnce` confirmed 2026-10-05 by the maintainer (amending
    decision 23); `FnMut` confirmed 2026-10-10 with decision 43, once
    `&mut` captures became values of a reference type.
    - **Background.** Rust's three closure traits differ only in how a call
      uses the closure's own environment:

      | Rust | The call takes | Used for |
      | --- | --- | --- |
      | `Fn` | `&self` | reading captures |
      | `FnMut` | `&mut self` | writing the closure's own state |
      | `FnOnce` | `self` | moving a capture out |

    - **`FnOnce(...)`.**
      - Its call takes `self`, decision 30's consuming receiver.
      - A closure whose body moves a capture out (`{ tx, msg }() =>
        tx.send(msg)`) implements only `FnOnce`. Calling it consumes it,
        and a second call is E0901, pointing at the first.
      - **`Fn` implies `FnOnce`.** A borrowing call also serves for one
        call, so an escaping API that calls its argument once takes
        `Impl(FnOnce(...))` by value and accepts both kinds. A non-escaping
        API cannot take `FnOnce`, because a consuming call cannot go
        through `f : &Impl(Fn(…))` (decision 38, amended 2026-10-06).
      - **Which trait a closure gets follows from its body**, by decision
        22's structural rule: does the body move a capture out? There is
        no annotation. A mismatch (an `FnOnce`-only closure passed where
        `Fn` is required) is an error naming the line that moves.
      - **The order is fixed** (decision 38, audit N5), because the trait
        and the captures' modes inside the body would otherwise be defined
        in terms of each other:
        1. Scan the by-value, non-`Copy` captures for move positions:
           - §0.2's move points (a by-value argument, a store, a binding, a
             tail or `return`);
           - a consuming receiver;
           - a bare `match(x, …)` or `for(x, …)`;
           - `dyn(x)`.
        2. Any hit makes the closure `FnOnce`-only, and its body owns the
           destructured captures. Captures it does not move drop when the
           call ends.
        3. Otherwise the body is typed with the captures as `&` bindings.
           A move out is then E0901, and a `match` is matched through the
           borrow.

        `match(&x, …)` keeps the closure `Fn`.
      - `Dyn(FnOnce(...))` is move-only, and its slot consumes the payload.
    - **Why `FnOnce` is needed.**
      - Moving out of a capture is about ownership, not mutation, and
        nothing else expresses it.
      - Without it, `tx.send(msg)` in a spawned closure is
        `tx.send(msg.clone())` (a wasted copy), or an `Option` plus `take`
        through a `&mut`/`Rc` capture (noise).
      - One-shot callbacks that ESCAPE are where it matters: thread and
        task spawns. The `Option`/`Result` combinators and `with_lock`'s
        body are also called once, but they do not escape and keep
        `f : &Impl(Fn(...))` (decision 38 C), so a body passed to them
        cannot move a capture out (corrected 2026-10-07, second audit #1264
        finding 6; the first text listed them as `FnOnce` motivations).
    - **`FnMut(...)`.** Its call takes `self : &mut Self`. A closure
      whose body writes a `&mut` capture, or its own by-value state
      (`{ n : 0 }() => { n = (n + 1); n }`), implements `FnMut` and not
      `Fn`; it stays move-only and second-class (decision 38 A). `Fn`
      implies `FnMut`, which implies `FnOnce`. A `FnMut` is called through
      `&mut f`, so two live calls of one closure are the ordinary E0911 and
      decision 38 B's re-entry rule is a consequence of exclusivity rather
      than a separate check. The trait is inferred from the body with no
      annotation: consumes a capture ⇒ `FnOnce`; writes a `&mut` capture
      or its own state ⇒ `FnMut`; otherwise `Fn`.
      - **Why it is needed.** A `&mut n` capture is a value of type
        `&mut T` in the capture record (decision 43), and a `&mut T`
        reached through a `&` path is read-only; a `Fn` call takes its
        closure by `&self`, so only a `&mut self` call can write through
        the capture. Exempting capture fields from that rule was rejected:
        it is exactly the aliasing the rule exists to stop (two live calls
        of one `Fn` closure holding `&mut n` would be two writers to one
        place). A Hylo-style receiver mode without a trait name was
        rejected too: a slot must be able to state its bound, and the
        blanket impls decision 43 allows (`impl(&mut F, FnMut)`-shaped)
        need the trait.
      - **Slots.** `Fn` stays the bound for shared and `Sync` slots (the
        parallel `for_each`, `Impl(Fn(...), Sync)`, which rejects a
        `FnMut`). A slot that calls a body repeatedly and privately — the
        borrowed `for`, `for_each`, `sort_by`, `retain`, `update_with`,
        the `with_lock` bodies — takes `Impl(FnMut(...))`, by value or lent
        as `&mut`; a non-escaping literal argument needs no change at the
        call site. `Dyn(FnMut(...))` exists for a stored callback that
        mutates.
      - **A counter, three ways.**
        ```yo
        // 1. Non-escaping: a &mut capture. No allocation. A FnMut.
        n := 0;
        tick := ({ n : &mut n }() => {
          n.* = (n.* + 1);
          n.*
        });
        tick();
        tick(); // n == 2

        // 2. Escaping, as a closure: the state lives in a RefCell the closure holds (decision 41).
        make_counter :: (fn() -> Impl(Fn() -> i32))({
          n := rc(RefCell(i32)(0));
          { n }() => n.with_mut(v => {
            v.* = (v.* + 1);
            v.*
          })
        });

        // 3. Escaping, with no allocation: a named struct — what Rust compiles an FnMut closure to.
        Counter :: struct(n : i32);
        impl(
          Counter,
          next : (fn(self : &mut Self) -> i32)({
            self.n = (self.n + 1);
            self.n
          })
        );
        c := Counter(n : 0);
        c.next();
        c.next();
        ```
      - **Phase.** With decision 43, not before: until `&mut` is a type, a
        `&mut` capture writes through its pointer and the `Fn` call is
        honest.
      - **Tests.** Inference of each trait from a body; a `&mut`-capturing
        closure passed to an `Impl(Fn)` slot is rejected naming `FnMut`;
        two live calls of one `FnMut` are E0911; `Dyn(FnMut)` stored and
        called; the `Sync` slot rejects a `FnMut`.
      - **As built (2026-11-03, decision 43 N1f, Generation A;
        VERDICTS-15).** `FnMut(...)` is a builtin head beside `Fn`/`FnOnce`
        (`FnTraitT` base `"FnMut"`), and the order is one rank,
        `fn_trait_base_serves` (`src/types/definitions.yo`), read by type
        compatibility, the argument check and `dyn` boxing. "Writes a `&mut`
        capture" is read structurally as "holds one" (VERDICTS-15 Q4′,
        `capture_struct_is_fnmut`): Yo's capture list spells the `&mut`, so
        an unwritten one is an over-asked `&`. A closure literal still adopts
        its slot's trait, so "inferred" means relative to that slot:
        - Under an `FnMut` slot a capture list's by-value entries are writable
          (decision 47's "an entry takes no `mut`" assumed a per-call copy; the
          `FnMut` call borrows the persistent record), and the closure derives
          neither `Copy` nor `Clone` (`capture_struct_is_fnmut`). Under `Fn`
          or `FnOnce` an entry write stays E0917, whose help now names
          `FnMut`.
        - An `FnMut` call is a `&mut self` receiver call: E0917 through an
          unmarked binding or a by-value parameter, E0908 through `&` (a
          parameter, a `&Dyn`, a local `&` borrow), E0911 against a live
          borrow, and the callee is lent exclusively in decision 38 B's
          overlap check. Two live calls are therefore the ordinary E0911
          (corpus rows `fnmut-two-live-calls`/`fnmut-sequential-calls`).
        - E0913 is widened to the whole order (constant
          `E_CLOSURE_TRAIT_TOO_WEAK`): a value typed `FnMut` at an `Fn` slot
          or boxed as `Dyn(Fn)`, an `FnOnce` at an `FnMut` slot or
          `Dyn(FnMut)`. `Dyn(FnMut(...))` is move-only.
        - VERDICTS-1 Q10's exemption was the one predicate
          `fn_slot_admits_capture_fnmut` (`src/evaluator/utils.yo`): a closure
          holding a `&mut` capture whose trait came from an `Fn(...)` slot (a
          literal, an unannotated closure value, a `Dyn(Fn(...))` boxing) was
          admitted, `YO_AUDIT_FNMUT=1` printing each site. A `Sync` slot was
          never exempt: it rejects such a closure naming `FnMut`.
        - **As built (2026-11-06, decision 43 N3, `vbd/g1-fnmut-slots`;
          VERDICTS-28 Q1).** The exemption is deleted and every non-escaping
          std callback slot — call-repeatedly and call-once alike — takes
          `&mut Impl(FnMut(...))` (the rewritten call-once bullet below). The
          switch surfaced one rule worth writing down: an `FnMut` closure's
          IMPLICIT captures are owning moves of the captured places, so a
          closure at an `FnMut` slot that reads an outer borrowed place (a
          `&T` parameter) or an owned local it uses again must spell the
          capture (`{ &p }` in std/src, `{ k : &p.* }` in user code under the
          deref rule) or own a copy (`{ v : p.clone() }`); under `Fn` those
          implicit captures were shared borrows, which is why ~230 `RefCell`
          memo-probe sites in `src/` gained capture lists with the switch.
    - **Calling a closure is a receiver call, so it is never marked**
      (amended 2026-10-05 by the maintainer).
      - `f(x)` is `f`'s call method with `f` as the receiver, so decision
        33's receiver exemption applies in every mode:
        - an `Fn` call borrows `f`, like `s.len()`;
        - an `FnOnce` call consumes it, like `h.join()`, and a later use is
          E0901 pointing at the call;
        - an `FnMut` call borrows it exclusively, like `xs.push(1)`.
      - The mode is part of the closure's type, as a method's receiver mode
        is part of its signature.
      - Marking only closure calls (`&mut counter()`), or `&` calls as
        well (`&f()`), would be inconsistent with `s.len()` and
        `xs.push(1)`. Both were rejected.
      - **Passing a closure is an ordinary argument** and takes decision
        33's markers:
        ```yo
        add := ({ k }(x : i32) => (x + k));
        add(1);
        add(2); // an Fn call: unmarked, add stays usable
        apply :: (fn(f : &Impl(Fn(i32) -> i32), x : i32) -> i32)(f(x));
        apply(&add, 5); // lending the closure: marked (after V3b Generation B;
        // until then &add to an Impl(...) parameter is the address-of)
        apply((x : i32) => (x * 2), 5); // a literal is a temporary: exempt
        keep(add); // a by-value (escaping) parameter: moves add

        send := ({ tx, msg }() => tx.send(msg));
        send(); // an FnOnce call: consumes send
        send(); // E0901: send was moved by the call above
        run_once(send2); // a by-value Impl(FnOnce(...)) parameter: moves send2 in
        ```
      - **An `FnMut` closure is passed with `&mut`:** `step(&mut counter)`
        to an `f : &mut Impl(FnMut(...))` parameter. It cannot be called
        through a `&` borrow, as `xs.push` cannot be called on `xs : &ArrayList`.
    - **std switches to `Impl(FnOnce(...))` only where the closure escapes**
      (amended 2026-10-06 by the maintainer, after the closure audit,
      decision 38):
      - `Thread.spawn` and `ThreadPool.spawn` (`std/thread.yo`), as
        `Impl(FnOnce(...), Send)` by value;
      - the body passed to `io.async`, which runs once as a state machine.
        This is the one stated exception: `io.async(body)` is a by-value
        slot that accepts a second-class body. The future it returns is
        then second-class and follows §3.13 A2. Otherwise the body escapes
        and owns its captures.
    - **Non-escaping callback parameters take `f : &mut Impl(FnMut(...))`,
      call-once included** (rewritten 2026-11-06 by VERDICTS-28 Q1, which
      supersedes the earlier "call-once keeps `Fn`" list):
      - `Option`: `map`, `and_then`, `filter`, `or_else`, `map_or`,
        `map_or_else`, `unwrap_or_else`, `is_some_and`, `ok_or_else`,
        `inspect`;
      - `Result`: `map`, `map_err`, `and_then`, `or_else`, `map_or`,
        `map_or_else`, `unwrap_or_else`, `inspect`, `inspect_err`;
      - `Once.call_once`, `OnceLock.get_or_init`, the `*_lazy` loggers,
        `RefCell.with`/`replace_with`, `HashMap.get_or_insert_with`,
        `HashMapEntry.or_insert_with`, the `with_lock`/`try_with_lock`
        bodies, the Iterator and stream adapters.

      One exception to the by-reference slot's default result origin
      (2026-11-07; decided 2026-11-08 by VERDICTS-35, landed 2026-11-11 by
      VERDICTS-53): `OnceLock.get_or_init` returns `&T` into the cell, and
      its signature is Q1's slot with the result origin spelled,
      `(fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))`.
      Until v0.2.77 it took `f : Impl(FnMut() -> T)` by value, because the
      v0.2.75 seed rejected the spelled body (E0912 on the `&`-match binding:
      it predates #1801); v0.2.76 carries #1801, so the seed gate is gone.
      The elided result origin (O2's union) stands everywhere else.

      The callee calls the closure zero or more times before returning and
      never stores it, so mutable access through a reference is exactly the
      callee's obligation, and `FnMut` — never `Fn` — is what a body that
      writes a capture needs; a call-once slot is a special case of
      call-repeatedly (a slot that admits `FnMut` admits every call-once
      use; the converse is false). A named closure passed to such a slot is
      bound `mut(g)` and passed `&mut g`; an inline literal infers the
      bound. A slot on a method that returns a reference spells the result
      origin (`-> &(T, self)`) so the callback is released at the call
      (VERDICTS-35). `&Impl(Fn(...))` stays only where the callback is shared,
      stored beyond the call, or called from another thread
      (`thread.spawn_blocking`'s `sink(cb) : Impl(Fn() -> T, Send)` until
      `sink`'s deletion, the http `handler`). A closure that must move a
      capture out still has no slot (second-class closures cannot be passed
      by value, E0909); `io.async` is the spelled consuming exception, and
      the by-value `FnOnce` slot question rides with `sink`'s deletion
      (decision 30's schedule) — a *non-escaping consuming* fourth
      parameter mode beside `&`, `&mut` and by-value remains rejected.
    - Callbacks that run per element take `Impl(FnMut(...))` from decision
      43's phase (`for_each`, the iterator `map`/`filter`, comparators);
      hashers stay `Fn`.
    - **Phase.**
      - **Generation A:** the compiler. That means the prelude `FnOnce`
        trait, the "moves a capture out" rule that decides a closure's
        trait, the consuming call, `Fn` implies `FnOnce`, and the
        `Dyn(FnOnce)` slot.
      - **Generation B:** std's signatures switch, once the seed carries
        Generation A. It lands with V3's move-only work, which already
        tracks moves out of captures (`consume_captured_variables`).
    - **Tests:**
      - a spawned closure sends a captured `String` with no clone;
      - a second call of an `FnOnce`-only closure is E0901;
      - passing it where `Fn` is required is the error naming the moving
        line;
      - an `Fn` closure is accepted by an `FnOnce` parameter;
      - `Dyn(FnOnce(...))` is called once;
      - `Thread.spawn` moves a captured value out with no clone;
      - `unwrap_or_else(f : &Impl(…))` with an `FnOnce`-only closure is the
        error that names the moving line;
      - one test for each N5 shape: a move out, a bare `match` on a
        capture, a tail return of a capture, and `match(&x, …)`.
    - **Generation A as built (amended 2026-10-07 by the maintainer).**
      - **A body owns only a capture list's by-value entries.** A closure
        typed `FnOnce(...)` with a capture list (`{ tx, msg }() =>
        tx.send(msg)`) binds those entries as owning: a move consumes one,
        and the body drops the rest when the call ends. Moving an IMPLICIT
        capture out is E0913, whose help names the capture-list spelling. An
        implicit capture is discovered while the body is evaluated and shares
        the outer binding, so owning it would need a second body evaluation;
        this can be widened later without changing any accepted program.
      - **The trait comes from the slot, which the body is checked against.**
        A closure literal always has an expected type, so its kind is the
        slot's: against `Fn(...)` a move out of a capture is E0913 at the
        moving line; against `FnOnce(...)` it is accepted. The scan of
        step 1 is that check.
      - **The consuming call.** `f()` on a value typed `FnOnce(...)` (an
        `Impl` or `Dyn`) consumes `f`: a second call is E0901 pointing at the
        first. Calling through a borrowed parameter is E0901 ("take it
        `sink(f)`"). A `sink(f) : Impl(FnOnce(...))` parameter that the body
        never calls is dropped by the callee. A move on some paths only is
        E0907, as for every move-only value.
      - **`Fn` implies `FnOnce`** in type compatibility; an `FnOnce` value
        passed to an `Fn(...)` parameter is E0913.
      - **N5's `match` shapes wait for V3b.** In Generation A every `match`
        binding borrows (a plain scrutinee is by-value only after V3b's
        flip), and `&x` is still the address-of, so a bare `match` on a
        capture cannot move out and `match(&x, …)` has no marker meaning yet.
        Their tests land with V3b Generation B. The move out, the tail
        return and the binding are tested (`tests/fn_once.test.yo`).
    - **Generation B as built (2026-10-08).**
      - **`Thread(T).spawn` and the pool's `spawn` take
        `sink(cb) : Impl(FnOnce(io : Io) -> ..., Send)`** (`std/thread.yo`).
        Their relays are capture-list `FnOnce` closures (`{ cb, tx }`), so
        the user's body moves into the relay and is consumed by one call.
      - **The spawn wrapper frees only the struct of a closure that owns its
        captures** (`_generate_spawn_wrapper`,
        `src/codegen/exprs/parallelism.yo`): an `FnOnce` capture-list body
        already dropped what it did not move, so releasing the captures again
        would be a double release. A borrowing (`Fn`) body's captures are
        still released by the wrapper.
      - **An `Fn` closure consumed through an `FnOnce` slot is released after
        the call.** Generation A leaked its captures, since the consuming call
        took away the binding's scope-end drop and the borrowing body drops
        nothing (S2,
        `issues/fixed/an-fn-closure-called-through-an-fnonce-parameter-leaks-its-captures.md`).
        The call now carries a post-call `___drop(callee)` unless the callee
        releases itself: a `Dyn`, a closure that owns its captures, or a value
        of such a closure's capture struct.
      - **Deferred:**
        - the `io.async` body slot, which needs the async state machine to own
          the body (V3's async work, §3.13);
        - the test "a spawned closure sends a captured `String` with no
          clone": `String` is not `Send` until it stops being reference
          counted. The same move is tested with a `Send` struct
          (`tests/thread.test.yo`).

38. **Closure soundness rules: the 2026-10-06 audit.** Confirmed
    2026-10-06 by the maintainer. An adversarial audit of decisions 22, 23,
    35 and 37 found that the closure design was not sound as written. It is
    sound with five fixes, A to E, each of which extends a mechanism the
    plan already has. The maintainer chose between alternatives in B, C and
    D.

    **A. Second-class is a structural property of types.**
    - **Superseded in part 2026-11-07 (VERDICTS-31 P4, with N2d/N2e;
      v0.2.77).** "Second-class" is no longer a caste: a closure is an
      origin-carrying value (its captures' origins, O7) and stands
      wherever they can follow — returned under the return rule, stored in
      composites and cells, placed in `Dyn(Fn(...), p)`, passed by value.
      The rules below that say "may not be returned/stored" are the pre-N2
      wall; what survives is the structural `Escapable` bound at the
      no-origin positions (O4, O10) and B's exclusivity of a
      `&mut`-carrying value at a call.
    - **Which types are second-class.** A closure is second-class when its
      capture record holds a borrow (`&`/`&mut`), or holds a second-class
      value, transitively. The same goes for a tuple, a record, an `Option`
      payload and a generic instantiation: anything that contains a
      second-class value is second-class.
    - **`Copy` never implies first-class** (reworded 2026-10-07, second
      audit finding 8; the first text said "`Copy` is never first-class").
      A second-class closure with only `&` captures is `Copy` (decision
      36). Its copies are second-class
      too, and a copy carries the same borrows. So:
      - "`Copy`" never implies "may be stored";
      - codegen's by-value lowering of a small `Copy` `&` operand
        (decision 34) applies to a second-class `Copy` value too, since it
        is an ABI choice that stores nothing;
      - the second-class check runs per instantiation even in
        bound-checked generics.
    - **As built (2026-10-14):** a `&` capture is a pointer field, `Copy`;
      a `&mut` capture makes the closure neither `Copy` nor `Clone`
      (`type_first_mut_borrow` in `type_implements_trait`'s structural
      branch); every by-value capture counts with its own type, so a closure
      owning a `String` is `Clone` but not `Copy` and moves at `d := c`
      (decision 36's "Closures as built" note in the Generation A record).
    - **Where it may not go.** A second-class value may not be:
      - returned;
      - stored in a field, element or `Dyn` (an owned `Dyn` cell; `dyn(&v)`
        builds no cell and yields a second-class borrowed object, decision
        44);
      - captured by an escaping closure, implicitly or by value;
      - spawned;
      - passed to a by-value parameter (except `io.async`, decision 37) —
        for closures and borrowing futures; a parameter whose type IS a
        reference (`x : &T`, or a generic `T` instantiated with `&U`)
        receives it by value, a `&T` copied and a `&mut T` moved, with
        the callee checked per instantiation and its result inheriting the
        roots (decision 43).
    - **Escape-route audit (2026-10-10, under the maintainer's 2026-10-09
      delegation).** Every route above was probed with the V3b stack
      compiler, and each is pinned by a test in
      `tests/closure_capture_list.test.yo` ("escape: …"): `return(f)`, a
      tuple, array, listed or implicit capturing closure, or `Dyn` as the
      result; a named type over `type_of(f)` (a field, `Option`, `Rc`, an
      outer value's field); a plain, `sink` or generic by-value parameter,
      including a tuple or array holding `f`; an implicit capture by an
      escaping closure; every coercion to `Dyn` (argument, binding then
      argument, `=` into an outer `Dyn`); a callee passing on, returning or
      capturing its `f : &Impl(…)` argument (checked per instantiation); an
      `io.async` body; a thread body (rejected by `Send`, since a borrow is
      a raw pointer); moving a captured place while the closure lives. Two
      findings:
      - **A hole:** a function whose `Impl(Fn)` result is a `cond` or
        `match` tail adopted the abstract `Impl` type, which hid the arms'
        borrows (and miscompiled to `void*` for any closure). Filed and
        fixed separately
        (`issues/fixed/cond-match-tail-adopts-the-abstract-impl-result-type.md`,
        #1293).
      - **A requirement for decision 22's implicit borrows:** today a
        closure literal WITHOUT a capture list copies or shares its
        captures even when it is passed to an `f : &Impl(…)` parameter, so a
        callee may return or store it (measured: the emitted closure holds
        the values, not their addresses). When decision 22 makes such a
        literal borrow, it must carry the second-class bit like a listed
        `&` capture, and the callee-returns and callee-stores-into-a-`&mut`
        -slot shapes become E0909.
    - **Results and assignments.** A block, arm or `cond` result, or an `=`
      target, may not outlive any place its value borrows. Re-assigning a
      second-class local follows decision 25's rule.
    - **Type positions (the inline rule, decision 43).** A
      reference-holding type may be a component of anything laid out
      **inline** — a struct
      field, an enum payload, a tuple or array component, an inline
      instantiation such as `Option(&T)` — and the element of an
      **origin-parameterized buffer container**
      (`ArrayList(&(T, p))`, `HashMap(&(K, p), V)`); the containing type is
      then origin-carrying too. A **cell** payload follows the amended
      rule (O4): `Box` and `RefCell` may carry origins (the pointer points
      outward; N2), `Rc` and `Arc` never (E0909, the `Escapable` bound,
      O10), and a `Dyn(Trait, p)` payload carries origins within `p` —
      `Dyn(Trait)` is `Dyn(Trait, ∅)` (O4; corrected 2026-10-21).
      `type_of(f)` names closure types, so `Rc(type_of(f))` is checked
      too. The check runs at the declaration and at every instantiation.
    - **Transitive freezes.** A borrow, or any second-class value built
      from one, keeps its source live, and so frozen (decision 18), until
      its own last use. This applies transitively through captures, `Copy`
      copies and re-borrows. If `g` captures `f` and `f` captures
      `&mut z`, then `z` stays frozen until `g`'s last use.
    - **Borrow sets join.** The borrow set of a second-class local is the
      union over all its reaching definitions, and a scope-end drop of a
      borrowed place is an access.
    - **Re-points.** A re-point of `cur` (decision 25) is an error while
      any borrow derived from `cur`'s current target is live: a capture, a
      local re-borrow, or a borrowing future.
    - **Corrects decision 30's rationale.** Closure types are nameable
      (`type_of`), and since decision 43 references are types; what keeps
      both second-class is the type-position rule above, not namelessness.

    **B. Exclusivity counts the receiver, and a value carrying a `&mut`
    borrow is lent exclusively.** The maintainer chose this over giving
    `&mut`-capturing closures a `self : &mut Self` call. That would break every
    `xs.for_each({ &mut count }(x) => …)` literal, because a temporary
    cannot go to a `&mut` parameter.
    - **The receiver is an argument** for decision 28's overlap check and
      for its `Rc`-path shared mark. That includes the callee of a closure
      call (`f(x)`) and a method receiver (`xs.for_each(…)` versus a `&mut`
      capture of `xs`).
    - **A value that carries a `&mut` borrow counts as a `&mut` argument,**
      even when it is passed to an `f : &Impl(…)` parameter. Such values are a
      `&mut`-capturing closure and a borrowing future. The overlap set is the
      transitive closure of the places it captures.
      - So `f(false, &g)`, where `g` reaches `f`, is an overlap error.
      - So is `select(s.next(io), s.next(io))` over two futures that hold
        `&mut` on one place.
      - The `for_each` literal still works, because the literal overlaps
        nothing else at the call.
    - **This closes re-entry.** A closure holding a `&mut` borrow cannot be
      reached by anything it is called with. Swift has the same restriction
      for non-escaping closures (SE-0176).
    - **Module-level places** that a callee may write are in the overlap set
      of a lend of a module-level root. They are approximated by Stage 1's
      write summaries, until §3.10's module-level rule covers them.
    - **Decision 37's claim is corrected.** Move-only plus non-`Sync`
      prevents copies and threads, but `&` lends could still overlap
      before this fix. `self : &Self` stays the `Fn` call's mode; the exclusivity
      comes from the lend.
    - **Stage 1 shortcut.** Stage 1 may not skip the shared mark for a
      `Dyn(Fn)` callee, or for a closure whose body writes through an `Rc`
      capture. A closure stored in an `Rc` that replaces itself mid-call
      then trips the assert.

    **C. Call-once APIs: `FnOnce` by value only where the closure escapes.**
    This is recorded in decision 37's std list and its trait-inference
    order. The maintainer chose this over adding a non-escaping consuming
    parameter mode now.

    **D. A borrow capture may not cross an `Rc`/`Arc` deref.** The
    maintainer chose this over making such a closure non-`Copy` with a
    synthesized release.
    - **Why.** `{ items : &r.*.items }` cannot hold the cell's
      run-time mark. The closure is `Copy`, its copies are untracked, and a
      per-call mark leaves the pointer dangling between calls.
    - **The error names the explicit spelling:** `{ &r }() =>
      r.*.items.len()`. This captures the handle, re-derives the place, and
      takes the marks on every call. It mirrors A2's "no exclusive borrow
      through an `Rc`".
    - **No module-level places.** A module-level place cannot be a borrow
      capture either (decision 18, rule 3).
    - **The place must be writable.** A `&mut` capture's place must be
      writable: not through a `&` binding, and not through an `Arc`
      (D3).
    - **Amended 2026-10-07 (audit #1251 finding 1): the rule covers
      borrowing future captures too.** A future's `&T` parameter whose
      place crosses an `Rc`/`Arc` deref is rejected exactly like a closure
      borrow capture: decision 28's marks are call-scoped, so no mark is
      held for the suspension, and a concurrent write through the other
      handle would miss §3.10's assert. The error names the same fix: pass
      the handle (`f(&r, io)`, deriving `r.*.field` at each use) or
      own the value in the task. §3.13 A2 carries the normative sentence.
      The maintainer chose this over await-scoped marks, which would be
      the model's only non-call mark scope.
    - **Narrowed for futures 2026-10-14 (the maintainer: "lets match how
      rust does it?").** A future's shared (`&`) borrow whose cell hops are
      all `Arc` derefs is accepted (§3.13 A2): no handle writes an `Arc`'s
      payload (D3), so there is no write for a mark to catch. `&mut` through
      an `Arc`, and any path that also crosses an `Rc`, a `ref` object, a
      pointer or an index, keep the rule. Closure borrow captures keep it
      whole until decision 43's N1: a `&` capture through a read-only
      handle's deref then carries the handle's place (O9), as A2's future
      captures do since #1421 (noted 2026-10-21).

    **E. Threads.**
    - **Borrows.** A borrow capture is never `Send`.
    - **Closure `Sync`** is structural over the capture record. A `&mut`
      capture is never `Sync`, and a `&` capture of `T` is `Sync` iff
      `T <: Sync`.
    - **Raw pointers** are neither `Send` nor `Sync` unless a type opts in
      under `pragma(Pragma.AllowUnsafe)`. So `JoinHandle` (A3, a struct over
      `*(void)`) and the RAII guards stay `!Send` by construction. `Io` and
      `JoinHandle` also declare a negative marker.
    - **`Dyn(Trait)`** is `Send`/`Sync` only through an explicit bound,
      `Dyn(Trait, Send)`. `dyn(v)` into such a `Dyn` checks `v`.
    - **Coverage.** D1's reach walk applies to every `Sync`-bounded closure
      slot, as well as `Send` ones. This is a prerequisite of any scoped
      parallel API.

    **Related rules the audit requires before their phases land:**
    - **Decision 27 (V2b).** Clone elision inside a closure body runs
      under the closure's already-decided trait (C's order). It never
      elides a clone of a capture in an `Fn` body, or of a place that is
      transitively borrowed (A).
    - **§3.12, the verifier (before its subset widens past
      `vc.yo:6047`'s closure-callee bailout).** A call of a closure value,
      or a call that receives a closure with `&mut` captures (transitively),
      havocs every place that closure `&mut`-captures. Those places join the
      loop havoc set.
      - Decision 33's "the marker always tells the truth" is qualified: a
        `&mut` capture is spelled at the closure literal, not at the call.
    - **The cycle collector (V3's `Dispose` work).** After the dispose
      pass, it re-checks each white cell's count. A resurrected cell, and
      everything reachable from it, is leaked and turned black instead of
      freed (as in CPython's PEP 442). **Confirmed in today's collector**
      and fixed as
      `issues/fixed/a-dispose-that-resurrects-a-cycle-member-leaves-a-dangling-handle.md`
      (S1, a reproducer is in `issues/repros/`). It is fixed on its own,
      not deferred to V3's std half.
    - **Unwind and abort (decision 28's `Rc` arm).** Per-call shared marks
      and the borrowed-`for` guard are released by the unwind cleanup, not
      by code after the call. A by-value or `FnOnce` argument counts as
      consumed at call entry.
    - **`Dispose`** may not move out of `self` (decision 19). A scope guard
      holds `Option(Dyn(FnOnce()))` and uses `take`.
    - **Small rules:**
      - A started state machine never moves (A1).
      - A2's return rule reads: "returned only if every place it borrows is
        rooted at the returning function's own `&`/`&mut` parameters".
      - A write to a by-value capture gets its own error, distinct from
        E0908.
      - A borrow entry's place is rooted at a named binding and crosses no
        temporary.
      - A `FnMut` closure (one holding a `&mut` capture) is never `Copy`.

    **Sound as stated.** The audit also confirmed these:
    - sibling `&mut` captures;
    - prefix overlap;
    - `Copy` and `FnOnce`-only never coinciding;
    - a captured `FnOnce` called inside a closure making it `FnOnce`;
    - effect handlers, whose bodies are regular functions that name no
      runtime local (the evaluator rejects the capture; restated
      2026-11-07, VERDICTS-30);
    - read-only `Rc` re-entry;
    - a consuming call through a borrow being an error;
    - specialization catching an `Impl` that stores a borrowing literal.

    **Tests.** Each fix lands with its negative tests:
    - A: escape through a by-value capture, a block tail, `=`, `type_of`,
      and a `Copy` copy;
    - B: re-entry, `select`, and a receiver versus a `&mut` capture;
    - C: the order shapes;
    - D: the `Rc` crossing error;
    - E: `Thread.spawn` of a borrow capture, a raw-pointer struct, and a
      `Dyn` without `Send`.

    **Phase.** Each rule lands with the feature it constrains:
    - A and B with V3b's closure work (decision 35);
    - C with decision 37's Generation A;
    - D with decision 35;
    - E with the `Send`/`Sync` split (§3.8, V3).

**Considered and kept implicit** (2026-10-05, the maintainer):
- **Moves at a last use.** `f(s)` moves `s` with no marker, and a later use
  is E0901, which points at the move. A marker such as Mojo's `s^` on every
  by-value pass was rejected.
- **Copies of plain data** (decision 16). The copy is free and has no
  observable effect.
- **Allocator placement.** The `alloc` parameter is the explicit form, and
  `with_allocator` places everything a call tree creates (§3.11). Both
  stay.
  - **(2026-10-24, reversed by the maintainer)** `with_allocator` goes: it is
    dynamic scoping. Placement is only the `alloc` argument at the creation
    site (`plans/reference/ALLOCATOR_PLACEMENT.md`; B1 at v0.2.71, B2 at
    v0.2.72).
- **A closure's capture mode, when no capture list is written,** follows
  the parameter the closure is passed to (`f : &Impl(…)` or a by-value `f`,
  decision 22), which the callee's signature spells. The explicit form is
  the capture list (decision 35).

39. **Iteration: the borrowed `for` and index cursors at V2b; borrowing
    iterators from decision 43's phase; pointer iterators unsafe-gated.**
    Confirmed 2026-10-07 by the maintainer (audit #1251 finding 2, amended
    by audit #1264 finding 4) and completed by decision 43 (2026-10-10).
    - **The gap.** Today `ArrayList.iter()` takes `self` by value, stores
      the receiver in the iterator, and yields `*(T)` into the list's own
      buffer (`std/collections/array_list.yo`); it is sound only because
      the stored handle is an RC dup keeping the buffer alive, and growth
      mid-walk is UB by discipline. After V2b the buffer is uniquely owned
      and uncounted, so that iterator cannot exist.
    - **At V2b (before references are types):**
      - **Read-only walks over a value container** are the borrowed `for`
        over the container place (§3.10): the body is a non-escaping
        closure, each element is re-derived per step through the place,
        and no iterator value exists.
      - **Index cursors.** `xs.indices()` returns a `Range(usize)`, `Copy`
        and first-class, and `xs(i)` is re-derived by the user or by a
        non-escaping closure: `xs.indices().map(i => xs(i).len())` —
        Swift's index model. Growth mid-walk is an out-of-bounds error, not
        UB (the test `issues/fixed/collection-iterators-have-no-sound-post-v2b-shape.md`
        requires).
      - **`into_iter()` consumes**, and `iter()` on an `Rc(C)` iterates a
        shared container through a first-class handle with decision 38 D's
        per-call marks. A chain that must own its source writes
        `xs.clone().into_iter()`, an explicit copy.
      - **The V3b sweep** leaves iterator-returning methods out of the
        mechanical conversion (§7's table); their signatures come from this
        decision.
    - **From decision 43's phase (`REFERENCES_AND_ORIGINS.md` N2):** a struct
      may hold `xs : &(ArrayList(T), p)` (O1), so
      `iter(self : &Self) -> Cursor(T, self)` returns a borrowing iterator
      under the return rule (O3),
      `next(self : &mut(Cursor(T, p))) -> Option(&(T, p))` is an ordinary
      method, lazy
      adapter chains over a borrowed container are inline structs holding
      the cursor, and the borrowed `for(&xs, …)` dispatches through
      `impl(&C, IntoIterator(…))`. Growth mid-walk is then E0911 for a
      value root (the cursor holds `&xs`) and the pin panic for an `Rc`
      root (decision 39). `indices()` remains for a cursor that must survive a
      mutation of its container.
    - **Pointer-yielding iterators** stay only beside `ptr()` inside
      `pragma(Pragma.AllowUnsafe)` std files (the `HashMapRawIter` shape);
      they are not part of the ordinary iteration story.
    - **Perf note.** Index re-derivation and `next` cost one bounds check
      per step where the verifier cannot elide it (CODEGEN_PERFORMANCE
      CP2b); hot loops that need the raw pointer keep `ptr()` under the
      pragma. V2b's PR measures the iterator-heavy std tests before and
      after.
    - **Rejected outright:** `rc(xs.clone()).iter()` as the read-only walk,
      a clone per walk being the hidden copy this plan removes.
    - **The shape, settled 2026-10-17 (V2b B7, before decision 43's
      reference types exist).** The open S2
      `issues/fixed/collection-iterators-have-no-sound-post-v2b-shape.md` asked
      which iterator survives a uniquely owned buffer when no borrow can sit
      in a struct. The position:
      - **Three forms, one per need, and no iterator value holds the
        container:**

        | Need | Form | What holds what |
        | --- | --- | --- |
        | walk and write the elements in place | `for(&mut xs, x => …)` | the loop holds a local borrow `c := &mut xs` (decision 18); the cursor is a position |
        | a cursor that survives a mutation of its container | `for(xs.indices(), i => …)` with `xs(i)` | a `Range(usize)`, `Copy`, holds nothing |
        | a lazy chain, or a walk that must own its source | `xs.into_iter().map(…)` | the chain owns `xs` (moved; `xs.clone().into_iter()` when `xs` lives on) |

      - **The borrowed `for` is a cursor walk over a local borrow.** The
        prelude's `for` lowers `for(&mut xs, x => body)` to

        ```yo ignore
        {
          c := &mut xs;           // a source that is not a place is bound to a hidden owning local first
          g := __borrow_guard(c); // the run-time flag, needed only while collections are `ref`
          cur := c.walk_start();
          while(c.walk_valid(&cur), cur = c.walk_next(&cur), {
            x := c.walk_elem(&cur); // a projection: `x` is a `&mut` local borrow of the element
            body
          });
        }
        ```

        through the prelude trait `BorrowedWalk` (`WalkCursor`, `WalkElem`,
        `walk_start`, `walk_valid`, `walk_elem`, `walk_next`). The cursor is
        a `usize` for `ArrayList`, `Deque`, `HashMap` (the next occupied
        bucket), `BTreeMap` (its entry array) and `OrderedMap` (its order
        list), and the current node for `LinkedList` (a `ref` graph until
        B11 gives it raw-pointer nodes). A map's element is its
        `Tuple(K, V)`: the map form copies the key and borrows the value.
        No copy of the container is made, and every step re-derives the
        element from the container, so a step past a shrink is the bounds
        panic, never a read of a freed buffer.
      - **What the body may do follows decision 18, not the old run-time
        flag.** `c` is live for the whole loop, so the body naming `xs` at
        all is E0911: `xs.push(x)`, but also `xs.len()`, `xs.clone()` or a
        nested loop over `xs`. This is Rust's rule for `iter_mut`. The
        element binding is a local borrow, so it cannot be returned (E0912;
        write `v := x; return(v)`) or captured by an escaping closure. A
        container reached through another handle (a `ref` alias, a global)
        is invisible to the static rule. While collections are `ref`, the
        guard's flag still panics on growth through such a handle; after B8
        a value container has no other handle. A body that must read or
        grow its container walks `indices()` instead.
      - **E0911 across the macro boundary needs one compiler rule.** A
        local borrow that a macro expansion declares in its own template
        code (its name token is in the macro's module, not the caller's) is
        live across the whole macro call, in the caller's coordinates
        (`local_borrow_push_macro_site`, `src/evaluator/utils.yo`). Without
        it every token of the body lies in another module than `c`'s, and no
        access is ever in `c`'s live range
        (`issues/fixed/2026-10-17-a-local-borrow-a-macro-expansion-declares-is-never-live-in-the-callers-code.md`).
        It is the only protection a value-rooted `for` has once B8 drops the
        flag. A macro defined in the module that calls it is not covered,
        because its template tokens share the caller's module.
      - **Element spelling.** The B7 sketch's `x := &mut c(i)` is still
        rejected: decision 18's "once projections land" so far covers named
        projection calls only (#1368). The lowering spells the element as the
        named projection `c.walk_elem(&cur)`, which needs #1368's direct
        projection calls. The v0.2.63 seed lacks them, but neither `src/`
        nor `std/` writes a borrowed `for`, so stage 1 never expands one.
      - **Rejected, with reasons:**
        - *A borrowing iterator struct* (`Cursor { xs : &ArrayList(T), i }`):
          decision 38 A forbids a borrow in a field until decision 43's N2.
          It is decision 39's later form, not this one.
        - *`iter(self : &Self)` storing a copy of the receiver* (today's
          shape): after B8 that copy is E0901, or a hidden clone per walk.
        - *A per-type fallback to `iter()` in the macro* for types without
          `BorrowedWalk`: compatibility scaffolding, kept alive by a pointer
          iterator that B7 moves under `pragma(Pragma.AllowUnsafe)`.
        - *A closure-based walk* (`xs.walk_mut(x => …)`): `break`,
          `continue` and `return` in the body would have to cross a closure
          boundary. The macro keeps them plain loop control.
        - *A read borrow `c := &xs` with `&mut` elements*: each element
          write would be a write through a read borrow.
        - *Keeping "read-only methods on the iterated collection are fine"*
          (the `plans/archive/INOUT_LOCAL_BINDINGS_AUDIT.md` feature):
          reading `xs(i)` while `x` is a live `&mut` to it aliases the
          `&mut`. Decision 18 has no read-only carve-out, and `indices()`
          covers the need.
      - **Generation A** lands before the flip and is valid on today's `ref`
        collections:
        - `BorrowedWalk` and its six std impls, and `indices()` on
          `ArrayList` and `Deque`;
        - the cursor lowering of both `&mut` forms (element and map);
        - the macro-site rule;
        - the tests and goldens that move. A same-variable push, pop or
          insert in the body is now E0911 at compile time (the cli-case
          `inout-for-push-same-variable-panics` became
          `borrowed-for-push-same-variable-is-e0911`). The run-time cases
          keep their panic by reaching the collection through a second
          handle (`inout-for-pop-under-borrow-panics`,
          `inout-for-nested-storage-insert-panics`, the two `Bag` cases),
          and the alias and global cases are unchanged.
      - **Generation B** is B7 proper, after B6:
        - `for(&xs, x => …)` becomes the read walk over `c := &xs` with a
          `walk_ref` projection (`x : &T`). Before B7a `src/expr.yo`
          rewrote it to the value form, which copies through `into_iter`.
          **As built (B7a, 2026-10-23, split out by the lookahead's D7):**
          `BorrowedWalk` is the read trait (`walk_ref`) and
          `BorrowedWalkMut` holds `walk_elem` with
          `where(Self <: BorrowedWalk)`; every std collection has the
          read walk (`HashSet` and `PriorityQueue` only that); both map
          forms borrow the key; a borrowed `for` over a `mut(G)` global is
          E0916. A Generation A: `src/`/`std/` write `for(&xs, …)` only once
          `SEED_VERSION` carries it. Open gap until Generation B's value
          collections: a walk forwarded into an inner `ref` collection
          guards the wrapper, not the inner list
          (`issues/fixed/2026-10-24-a-forwarded-walk-leaves-the-inner-collection-unguarded.md`);
        - `into_iter(self : Self)` consumes, with decision 42's sweep of the
          `for(xs, …)` sources used afterwards;
        - `iter()` and the `*Ptr` iterators move under
          `pragma(Pragma.AllowUnsafe)`;
          **As built (B7b, 2026-10-25):** `IntoIterator.into_iter` and its
          nine std impls (and `src/`'s seven `SharedList` impls) take
          `self : Self`, and so do `chars`, `bytes`, `char_indices`,
          `lines`, `keys`, `values`, `chunks` and `windows` (lookahead D20).
          While a collection is `ref`, the by-value receiver is a share, and
          the iterators still copy each element out (lookahead D21): each
          flip (B8–B11) switches its own iterator to move-out. The seven
          `*Ptr` iterators hold the buffer pointer and the length `iter()`
          saw, not the container, so they keep nothing alive (raw views for
          unsafe code; a safe file cannot hold the pointers they yield).
          `yo fix --migrate explicit-copy` spells a `for` value form whose
          collection source is used again as the read walk `for(&xs, …)`
          (`_is_for_value_source`), and a `String` or aggregate source as
          `.clone()`. `src/`'s four value loops and three `iter()` users
          became read walks by hand (the v0.2.70 seed carries B7a). A move-only
          source is now iterable by value (it moves into its iterator); an
          `Array(T, N)` of move-only elements is not yet, because `_ArrayIter`
          still copies each element out (`issues/fixed/2026-10-25-the-value-form-over-an-array-of-move-only-elements-is-e0901.md`);
        - `HashMapEntry` stops holding the map (decision 20's `with` shape).

        The S2 closes there.
      - **User collections.** `BorrowedWalk` is option 2 of
        `issues/retired/borrowed-for-over-user-defined-collections.md`,
        generalized from an index to a cursor, so std and user types share
        one lowering. A user type can implement it today only under
        `pragma(Pragma.AllowUnsafe)`: `walk_elem` must yield a pointer, and
        a projection body may not yet return another projection rooted at
        `self` (`self.items.walk_elem(cur)` is a type error). That question
        doc carries the open point.
      - **`HashSet` and `PriorityQueue` have no `BorrowedWalk`.** Writing a
        hashed or heap-ordered element in place breaks the container, so
        `for(&mut set, …)` is now an error. Before, it compiled through
        their pointer `iter()`.

40. **No `Pin`: live values never relocate, and borrows stay
    second-class.** Confirmed 2026-10-07 by the maintainer, from the
    design question "does mutable value semantics need Rust's `Pin`?"
    - **The invariant** (corrected 2026-10-07, second audit #1264 finding 1; the
      first text said a live non-`Copy` value never relocates and that
      codegen must never lower a move of an inline value as a byte copy,
      which §0.2's `T x` lowering, §3.11's "a plain struct allocates
      nothing" and §3.2's stable-address `Box` all contradict). HEAP
      STORAGE never relocates: a `Box`/`Rc`/`Arc` cell, a `String` or
      collection buffer, a `Dyn` cell and a started state machine keep
      their address from allocation to free, and a move of their owner
      transfers the pointer. An INLINE value (a plain struct, enum, tuple
      or array held in a local, a field or an element) IS relocated by a
      move: after V2b `y := x` on an `ArrayList` is a C copy of its three
      words, and the buffer those words point at stays put. That is why a
      resource whose address must be stable lives in a `Box` of a
      move-only state (§3.2, §3.4). Copying an inline value's words is a
      move, not a hazard, because safe code cannot point into an inline
      value; what codegen must never do is byte-copy a cell or a buffer.
      Structural `Copy` values — scalars and aggregates that cannot contain
      interior references in safe code — may be copied freely.
    - **Why not `Pin`.** `Pin` exists to police exactly one hazard:
      bitwise-moving a value that contains pointers into itself. In safe
      Yo that value is unexpressible — borrows are modes and places
      (decisions 18, 24, 30, 35, 38 A), never storable fields, so no
      value can reference itself or a sibling. Rust's one safe-language
      forcing function, the self-referential async generator, does not
      arise either: a suspended task is a stable heap state machine whose
      capture slots are tied to declaration sites (decision 38 A; #1234
      fixed the slot-identity bug this design was already avoiding), and
      moving a future moves the cell, not the frame's bytes. With no
      relocation there is nothing to pin — the same position Hylo takes.
    - **The raw-pointer contract.** `addr_of(x)` and raw pointers may rely
      on the invariant as corrected: a cell's or a buffer's address is good
      until its free, and an inline value's address is good until that
      value is moved or dropped (a move is an access the pointer's holder
      must not outlive). This universal invariant replaces a per-type
      pinning protocol; what such a pointer may still not do is cross a
      thread (§3.8's `Send` rules) or outlive its object, as ever.
    - **Revisit triggers.** Each of these would reintroduce the
      relocation hazard by the back door and reopen the question — at
      that point the choice is "extend the stability guarantee or add a
      `Pin`-like marker":
      - the decision-18-vs-24 item, binding a projection result as a
        local borrow (§9), must preserve second-classness when decided;
      - any V2b escape of a yielded place out of its owner's storage;
      - any future first-class or storable reference type.
    - **The third trigger fired and was discharged** (amended 2026-10-19):
      decision 43's amendment makes references first-class and storable,
      and the relocation hazard does not return, because a type may never
      name its own fields and a binding's type never its own place — a
      self-referential value is unrepresentable, so moving a value never
      dangles what it contains; an async state machine is heap storage
      that never relocates (this decision's invariant), so its own locals
      and the borrows among them are stable and what its type names is
      only its captures (`REFERENCES_AND_ORIGINS.md` O5). No `Pin`-like
      marker is needed.

41. **`RefCell(T)` is the one spelling of the dynamic exclusivity check;
    outside it the check is static.** Confirmed 2026-10-10 by the maintainer
    ("what if we bring `RefCell` to Yo?", after deciding the same day that
    the static verdict is the default). Amends decision 4 and §3.10 (the
    full rule is §3.10's second 2026-10-10 amendment), and reopens
    backlog/CODEGEN_PERFORMANCE.md CP2d on a soundness ground, not the measured one
    it asked for.
    - §3.10's outcome (c), the undecidable write through a shared handle,
      is a compile error like (b); `pragma(Pragma.StrictBorrow)` is deleted.
    - `Rc(T)`/`Arc(T)` payloads are writable only in outcome (a), with no
      assert; the cell header carries no borrow marks.
    - `RefCell(T)` lives in `std/sync` beside `Mutex(T)`, holds the marks,
      and exposes `with`/`with_mut` closures and `get`/`get_mut`
      projections — never a guard value. `Send` iff `T <: Send`, never
      `Sync`; `Arc(RefCell(T))` is rejected.
    - The collector tracks only payloads that reach a
      `RefCell`/`Mutex`/`RwLock` reaching an `Rc` (§3.12); the verifier
      excludes `RefCell`-reaching values; a `&T` is "unchanged" only for
      `RefCell`-free types.
    - Open: `issues/questions/refcell-inside-a-plain-value.md`.
    - Phase: with V1's write-site work; the header word with V2b.
    - Rejected: a per-site or per-module opt-in to the run-time mark (a
      pragma or a call-site marker), because it leaves every `Rc` cell
      paying for marks some other site might need and the fact stays
      whole-program; and "strict with no escape at all", because `Dyn`
      dispatch and unrelated-handle aliasing are real and Rust needs
      `RefCell` for exactly them.

42. **`&T` / `&mut T` is the one spelling of a borrow in every slot.**
    Confirmed 2026-10-10 by the maintainer ("it makes more sense to just
    have `x : &T`"). The semantics of what is spelled are decision 43's
    (references are types); this decision is the surface and the sweep.
    - **The spelling:**
      | Positions | Spelling |
      | --- | --- |
      | parameters, closure parameters, receivers | `x : &T`, `x : &mut T`, `self : &Self`, `self : &mut Self` |
      | projection results (decision 24) | `-> &T`, `-> &mut T` |
      | fields, enum payloads, tuple components, inline instantiations | `f : &T`, `f : &mut T`, `Borrowed(&String)`, `(&ArrayList(T), usize)`, `Option(&T)` |
      | local borrows (decision 18), re-points (decision 25) | `y := &place`, `y := &mut place`, `cur = &mut place`; `(y : &T) = &place` with an annotation |
      | capture lists (decision 35) | `{ y : &y, z : &mut z }` — the sigil carries the mode |
      | the borrowed `for` | `for(&mut xs, x => …)`, `for(&xs, x => …)` — the sigil on the source, the element mode follows |
      - **Not borrow modes:** `sink(x) : T` (consume, decision 30),
        `comptime(…)` and `generic(…)`. `&x` / `&mut x` at call sites
        (decision 33) are the same spelling.
      - **`mut` is a reserved word**, as in Rust: it may not name a
        binding and appears only after `&` (a binding named `mut` is an
        error naming `&mut`). Raw pointers stay `*T` / `*(T)`.
      - The pre-decision-42 mode words are an error, E0009, naming the
        sigil form; `yo fix --migrate borrow-spelling` (v0.2.58) rewrites
        them.
    - **Why.** The call site writes `f(&x)` / `f(&mut x)` (decision 33); the
      slot that receives it says the same thing, and it is the spelling
      every reader and every model knows.
    - **Three consequences** (the VBD implementer, 2026-10-10):
      - **A plain `for(xs, x => …)` consumes `xs`.** With the borrowed form
        `for(&xs, …)` / `for(&mut xs, …)`, a bare source is by value, as a
        bare argument is (decision 33) and as Rust's `for x in xs` is: the
        loop takes `xs`, each element moves into `x`, a use of `xs` after
        the loop is E0901 naming `for(&xs, …)`, a `Copy` element still
        copies. This is a semantic change and rides decision 26's
        consuming-`match` work and its scrutinee sweep: Generation A
        rewrites every `for(xs, …)` whose source is used afterwards (or is
        a module-level or projection place) to `for(&xs, …)` before the
        bare form starts consuming.
      - **Ordering.** Generation A needs V3b step 3 first: until it lands,
        `y := &place` in a binding is the raw-pointer address-of.
      - **Writes versus re-points.** `cur = &mut place` (or `y = &place`)
        re-points a local borrow (decision 25); a whole-value write goes
        through `.*`: `cur.* = v`. The same holds for a `&mut` parameter
        and a `&mut` capture field (`n.* = (n.* + x)`). A bare `cur = v`
        with `v : T` is a type error once references are types (decision
        43): a reference is a value, and an operator or a bare assignment
        never auto-derefs it — only `.field` and `.method()` do. (In the
        window between this decision's Generation B and decision 43's
        phase, where a borrow is still a mode, `cur = v` writes through;
        decision 43's sweep inserts the `.*` at every whole-value read and
        write through a reference — the V3b tooling knows every borrow
        site.)
        **Sizing the sweep (2026-10-10, the VBD implementer):** decision
        43's Generation A ships the prelude's blanket operator impls over
        references, Rust's shape (`impl(generic(T), &T, Eq)` delegating to
        `T`'s, likewise `Ord`, `Hash`, `Display`, and the arithmetic traits
        for `Copy` `T`), so `a == b`, `a < b` and `n + 1` on references
        compile by dispatch — no auto-deref, no `.*` — and a census knob
        counts what is left. The `.*` sweep then touches only bare
        whole-value writes (`cur.* = v`, the bulk: every assignment to a
        `&mut` parameter today) and whole-value copies out of a reference
        (`y := r.*`), both of which the evaluator reports exactly.
    - **Rollout, two generations (the seed gate, nothing else).**
      Generation A: parser, formatter, LSP and diagnostics accept and emit
      `&T` / `&mut T`; tests, docs and cheatsheets use it, while `std/` and
      `src/` keep building under the seed. Generation B, on the seed that
      carries A: the V3b sweep tooling rewrites `std/`, `src/` and `tests/`,
      the earlier spelling becomes E0009 in the same PR, and `yo fix`
      carries the rewrite for any user tree — no compatibility window.
    - **Tests.** fmt round-trip on every slot kind; a binding named `mut`
      rejected; the borrowed `for` with the sigil on the source and the
      consuming bare form; a capture list in the sigil form; `yo fix`'s
      rewrite on each row of the table.
    - **As built, Generation A (2026-10-10, branch
      feat/vbd-decision42-gen-a, stacked on V3b step 3).**
      - **The mechanism is a parse-time rewrite.** `desugar_if_calls`
        (`src/expr.yo`, beside the `if` → `cond` and `match(&x, …)` peels)
        rewrites each slot written with a sigil into the internal mode form
        every later pass already reads, so one AST, one evaluator path and
        one codegen path serve it and nothing downstream changed. It covers
        the arguments of `fn`/`ctl`/`Fn`/`FnOnce` heads (receivers, trait
        members, `Impl(Fn(…))`/`Dyn(Fn(…))` slots, `comptime(x) : &T`), a
        closure's parameter list (one parameter, a tuple of them, or a
        capture list's parameters), `-> &T` / `-> &mut T` (and the labeled
        `-> (name : &mut T)`), `y := &place` / `y := &mut place`, the
        re-points `y = &place` / `cur = &mut place`, the capture entries
        `y : &p` / `z : &mut p` and the puns `&y` / `&mut z`, and the
        borrowed `for(&xs, h)` / `for(&mut xs, x => …)` (and the map form's
        `(k, v)`). The formatter renders the token stream, so a file keeps
        the spelling it is written in. A plain `for(xs, …)` keeps its
        meaning.
      - **The annotated local borrow** `(y : &T) = &place` carries its
        annotation as a second argument of the internal local-borrow form;
        every reader of the bound name keeps reading argument 0
        (`ast_expr_is_local_borrow_mode_call` accepts the second argument
        when asked for one), and the binding checks it against the place's
        type exactly (a borrow converts nothing). A sigil mismatch between
        the annotation and the initializer is not rewritten, and the `&T`
        in the annotation is then the "not a type" error.
      - **Not a type.** A `&T` outside the slots is rejected as a borrow
        mode: `T :: &i32` and a field `f : &i32` (the `&`/`&mut` evaluation
        arms trial-evaluate the operand and name the slots), `ArrayList(&T)`
        and `Option(&mut T)` (a marker lent to a `Type` parameter, which the
        step 3 marker path used to peel silently,
        `issues/fixed/a-borrow-marker-on-a-type-argument-is-silently-peeled.md`),
        and `&&T` (a parse error: `&&` is logical and, and a borrow of a borrow
        does not exist). `-> &T` / `-> &mut T` are the ban on returning a
        borrow until projections (decision 24) land. An unlabeled `Fn(&T)`
        is not a slot: an `Fn` parameter needs a label to carry a mode
        (`Expected a label for function parameter`).
      - **`mut` is reserved** for bindings and parameters, with a message
        naming `&mut`.
      - **Everything printed uses the sigil spelling:** the type printer
        (`fn(s : &String, n : &mut i32) -> unit`, shared with LSP signature
        help through `format_param_with_mode`), the mode-mismatch note, the
        local-borrow, capture-list, re-point, marker, E0901/E0908 notes and
        the registry texts and examples, and `yo doc` / the context index.
        The context pack, `docs/` (en + zh), the instruction files and the
        skills switched.
      - **`yo fix <path> --migrate borrow-spelling`** (`src/main.yo`) is
        syntactic: it walks the RAW parse (no desugar, so a `quote(...)`
        template and a macro argument are reached), rewrites each row of
        the table with text edits checked against the source, formats the
        file, and lists, with its position, every site no row covers (an
        `unquote(...)` name it cannot see, a mode on a `generic(...)`
        parameter). Counts on the tree at this branch (`--dry-run` with the
        branch-built compiler, 2026-10-10): `std/` 3,010 (1,440 parameters,
        1,496 receivers, 72 `Fn` slots, 2 local borrows), `src/` 10,062
        (9,901 parameters, 142 receivers, 19 `Fn` slots), `tests/` 2,664
        (1,771 parameters, 609 receivers, 35 `Fn` slots, 1 closure
        parameter, 3 results, 120 local borrows, 11 re-points, 64 captures,
        50 borrowed `for` loops). Nothing is skipped in `std/` or `src/`.
        In `tests/` 9 sites are left for hand edits: `ref_return_ban` 4 (a
        borrowed result in a rejected position), `closure_capture_list`,
        `comptime_ref`, `dyn` 2, and `ref_local_binding` 1 each. 4 CLI-case
        fixtures do not parse by design.
      - **Measured gates:** `yo build --std-path ./std`, `check ./src` and `check ./std` green (seed v0.2.57); fmt gate clean; CLI corpus 385 PASS, 0 golden diffs; `gates_fast.sh` 0 failures; `fixpoint_only.sh` FIXPOINT_HOLDS (stage 3 rc 0); the language suite 5,076/5,076; `yo test ./std` 7/7; `move_only` 38 and `parameter_modes` 28 after the rebase onto develop (2026-10-10, Mac Mini M4)
    - **As built, Generation B (#1310, 2026-10-10, branch
      feat/vbd-decision42-gen-b).**
      - **The sweep.** `yo fix ./std ./src ./tests --migrate borrow-spelling`
        rewrote `std/` 3,010, `src/` 10,062 and `tests/` 2,664 borrows (the
        Generation A counts exactly), then 548 more in `src/` and 44 in
        `tests/` after the restack onto decision 26's consuming `match`.
        By hand: the 9 sites the tool lists in `tests/` (a `dyn(…)` closure
        became a typed closure parameter, a borrowed `generic` parameter
        became `generic(T : &mut Type)`, and of `ref_return_ban`'s two
        borrowed-result cases, a duplicate went and the other became a
        field `p : &mut i32`), the synthesized `___dispose` signatures in
        `src/codegen/functions/collection.yo`, 131 comment lines in `src/`
        and `std/`, `tests/internal` (parser, formatter, types_compound,
        doc_command, context_index, module_invalidation), `docs/` (en +
        zh), the instruction file and the cheatsheet. The tests and
        fixtures that pin E0009 were restored after the sweep rewrote them.
      - **The rejection.** The internal form stays the desugar target with
        its heads renamed `__yo_imm` / `__yo_mut` (`src/expr.yo`), so no
        source can spell it; `mutation_summary.yo` and the prelude `for`
        macro read the constants. The pre-decision-42 mode words are
        **E0009** ("deleted spelling", a syntax-band code with a registry
        entry, example and `yo explain` text), naming the sigil form:
        `reject_old_mode_spelling` (`src/expr.yo`) is called by every slot
        that holds a mode — a parameter label at every wrapper level (`fn`,
        `ctl`, `Fn`, receivers, `comptime(…)`, `generic(…)`), a result
        slot, a local borrow and its `::` form, a re-point, an evaluated
        call of a mode word, a closure literal's parameters (typed or not)
        and capture entries (checked before the expected type is asked
        for), and the `for` macro's handle (a `comptime_assert`, so that one
        message carries no code). The doc builder's mode rendering is gone;
        the formatter renders tokens and needed no change. `mut` stays
        reserved (`tests/parameter_modes.test.yo`).
      - **The tools.** `yo fix --migrate borrow-spelling` stays: it walks the
        raw parse and matches the words as text, which E0009 does not
        touch (`fix-migrate-borrow-spelling` still passes on its fixture).
        `--migrate params` writes `x : &T` (the edit spans `x : ` and checks
        it). `--migrate modes` rewrites the consuming mode to `sink`.
      - **markdown_yo.** The `yo.toml` dependency v0.0.14 still used the
        earlier spelling in 26 parameters; the branch points at a locally
        migrated copy through a TEMP path override until markdown_yo
        v0.0.15 is released.
      - **Filed:**
        `issues/fixed/a-closure-parameter-written-as-a-call-is-accepted-under-the-expected-label.md`
        (S3): `foo(n) => …` is bound under the expected label; the mode words
        are E0009 now, any other head still falls back.
        `issues/fixed/a-by-value-self-called-through-a-dyn-frees-the-payload.md`
        (S1, fixed here): the vtable wrapper handed an owning `self` the
        payload the `Dyn` still owned; surfaced by the decision 34
        amendment's by-value `(!)`.
      - **Measured gates** (2026-10-11, macOS arm64, tree-built binary):
        `check ./std` 171/171 and `check ./src` 278/278; `fmt --check` over
        std/tests/src/docs/.github/README rc 0; CLI corpus green after
        re-recording 8 goldens (cheatsheet hash, prelude operator
        signatures); `gates_fast.sh` failures=0; `fixpoint_only.sh` holds
        (stage 2 hollow=0); `yo test ./tests` 5081/5081; `yo test ./std`
        7/7; the touched `tests/internal` files (diagnostics_registry_examples,
        diagnostics_registry, parser, formatter, types_compound, doc_command,
        context_index, module_invalidation) pass one at a time.

43. **`&T` and `&mut T` are types: first-class, parameterized by origins
    (`Origin` kind, explicit with checked elision).**
    Confirmed 2026-10-10 by the maintainer ("I want to make `&T` a real
    type because I also want to support `impl(&T, …)`"); **amended
    2026-10-19 by the maintainer**, before implementation. A reference
    carries an **origin** — a named set of places — spelled as a new
    comptime kind beside `Type` (`generic(p : Origin)`) and a trailing
    argument of the reference types (`&(T, p)`, `&mut(T, p)`), explicit in
    signatures and type declarations (Yo is written by LLMs; contracts are
    explicit), elided only to defaults the checker verifies. Yo keeps
    mutable value semantics for owned values and keeps the freeze model
    (`&` means unchanged, `&mut` exclusive); what changes is that a
    reference, and any type containing one, may stand anywhere its origins
    can follow, **storage included** — the second-class caste becomes the
    structural predicate "this position accepts no origin parameters"
    (`Send`/spawn, `extern`, module-level, self-referential; E0909
    restated). The design is `plans/backlog/REFERENCES_AND_ORIGINS.md`
    (O1–O10), which supersedes the 2026-10-13 `depends`-clause and
    root-joining-tracker design of the same file (in git history): the
    clause grammar and the per-value flow tracker are not built —
    parametricity and declared origin unions do their work (the mapping is
    that file's §2 O7). The place-based model follows Ante's borrow-checker
    redesign (antelang.org/blog/safe_cyclic_mutability/, read 2026-10-19);
    the adopted and rejected pieces are recorded there (§6).
    - **Types.** `&T` and `&mut T` are bindable (`r := &x`), nameable
      (`IntRef :: &i32`), passable, returnable under the origin return
      rule (O3), usable as generic arguments (so `&&T` exists and is accepted;
      from VERDICTS-31 P3, v0.2.77, `&r` on a reference binding IS `&&T`,
      and there is no deref coercion — `&r` into a `&T` slot is a type
      error naming `r`, the reborrow is `&r.*`; approved 2026-11-07),
      and the subject of impls: `impl(&T, Trait(…))` and the blanket
      `impl(generic(T), &T, Trait(…))`, distinct from `impl(T, …)` under
      `TRAIT_COHERENCE.md`. `&T` is `Copy`. `&mut T` is not: passed to a
      slot declared `&mut T` it is **reborrowed** (the source frozen for
      the call, usable after; `&mut *r` is spelled `&mut r.*`); passed to
      a generic `T` slot it moves, at its last use.
    - **`str` is first-class and never takes `&`.** *Retired 2026-11-06 by
      decision 49: `str` is unsized and `&str` is an ordinary reference; a
      literal is `&(str, static)`.* `str` is the `Copy`
      view of static bytes (decision 36): `(x : str) = "Hi";` is the whole
      spelling and `ArrayList(str)` an ordinary list. A view into an owned
      `String`'s interior is the borrowed view of
      `RUST_ADOPTION_CANDIDATES.md` L1 (`View(u8)` in the examples; whether
      `str` becomes that view in borrow position is L1's open question).
      A `&` is written only where a lend of an owned value happens.
    - **Access.** `.*` reads or writes the whole value (`x.* = y.*`,
      `tmp := a.*`, `n.* + x`); operators and bare assignment never
      auto-deref; `.field` and `.method()` auto-deref through any number
      of `&`; a
      method whose receiver is `&Self`/`&mut Self` auto-borrows an owned
      receiver (`xs.len()` and `s.left` are unchanged); a method declared
      `self : Self` still consumes its receiver and resolution never
      auto-moves; receivers stay exempt from call-site markers (decision
      33). Nothing else coerces: no `&String → &str` — the one lend that
      changes shape is decision 44's typed-slot unsizing into
      `&Dyn(Trait)`. Resolution probes receiver slot types: the exact
      type, then `&`/`&mut` of it, then each deref; an impl whose
      method's slot is the exact type wins (R-PROBE, VERDICTS-25 Q2:
      `impl(&C, Tr(m : fn(self : Self)))` and `impl(C, Tr(m : fn(self :
      &Self)))` share the slot `&C`, two traits at one step are E0616,
      `(&c).m()` is the explicit borrow; landed by N1f-2). A `&mut T`
      reached through a `&` path (an element of `&ArrayList(&mut T)`, a
      `&mut` field through `&S`) is read-only, a `&T` whose origin unions
      the path's place (O3's reborrow rule, 2026-10-21).
    - **First-class, structurally** (amended 2026-10-19 from decision 38
      A's second-class wall). Any type containing a `&` carries origin
      parameters and may stand anywhere they can follow: inline
      composites and buffer containers, and **cells** — `Box(&(T, p))`
      and `RefCell(&(T, p))` are legal, because the pointer points
      outward and moving the cell moves the pointer, never its target.
      E0909 is restated as "this position accepts no origin parameters":
      `Send` values and thread boundaries, spawned tasks, a `Dyn` payload
      written without an origin argument (`Dyn(Trait, p)` carries one;
      N2; an escaping closure's captures carry origins like fields and
      stand wherever they follow, a `Dyn(Fn(...), p)` included — dropped
      from this list 2026-10-21, it contradicted O4), module-level
      bindings (initially), `extern`
      signatures, `Rc`/`Arc` payloads — spelled as the bound
      `where(T <: Escapable)` on those positions' type parameters,
      `Escapable` a structurally derived prelude marker like `Send`
      (Rust's `T : 'static`), with NO implicit bound on generic
      parameters (an unbounded `T` reaching such a position fails inside
      the specialization with the instantiation trace, as any missing
      bound does; the bound moves the error to the caller's call; decided
      2026-10-20, O10) — and a
      self-referential value is unrepresentable (a
      type may never name its own fields, a binding's type never its own
      place), which is what keeps `Pin` out of Yo: every reference inside
      a value points outward, so moving a value never dangles what it
      contains, and an async state machine is a heap cell that never
      relocates (decision 40), so a body-local borrow across an `await`
      stays an ordinary local borrow while the future's type names only
      its captures (§3.13 A2 stated in the type as `Future(T, p)`).
    - **Origins replace the `depends` clause and the R7 tracker**
      (amended 2026-10-19). An origin is a set of places: an origin
      parameter, a reference-holding parameter's place (`self`), or a
      declared union `(p, q)`. Checking is set algebra over declared
      things — conflict is a loan against an access, by origin
      intersection (E0911 restated; E0910 stays decision 28's by-name
      argument overlap, corrected 2026-10-21),
      coercion is subset into a union in covariant positions and exact
      through a `&mut` pointee, a `RefCell` payload or a `&mut` capture
      (O3-3, the one invariance rule; added 2026-10-20 by the review of
      #1483, which found the widening hole), application substitutes
      origin arguments as it substitutes `Type` arguments, and liveness
      is decision 18's. Origins are erased from every identity but the
      checker's — specialization and `type_key` memos, C types, trait
      coherence, reflection equality (O1). The result rule: an origin in a result type names
      only origin parameters or reference-typed parameters' places — a
      by-value parameter contributes its type's origin parameters, never
      its own place, which is the callee's frame slot (E0912's rule); a
      local's origin names itself in the error. Containers declare their
      unions up front
      (`ArrayList(&(T, (x, y)))`; a push outside the set is a local error
      naming both sets, which a `yo fix` widening repairs — LLM
      authorship prefers a declaration to fix over an inference to
      understand), so the superseded design's join triggers, callee
      checks and closure summaries are not built: the type is the
      contract. `push`'s old `depends(self : value)` is
      `self : &mut(ArrayList(&(T, r)))` with `value : &(T, r)` — one
      shared variable, the caller's subset coercion is the join;
      `next`'s `depends(item : self.*)` is
      `self : &mut(Cursor(T, p)) -> Option(&(T, p))` (the item shares the
      origin the cursor carries, not the cursor's place); and the
      `depends(self : ())` obligation on lookups disappears — distinct
      elided origins never unify, so `map.remove(&k)` keeps `k` usable
      with nothing spelled. Elision is a default the checker verifies,
      never inference it trusts; std's load-bearing signatures
      (`Iterator.next`) spell. Conflict compares a loan to an ACCESS,
      never two reference values (so `ArrayList(&mut(T, xs))` fills from
      a `&mut` cursor and `get2_mut`'s pair needs no exception; the
      callee owns disjointness, as in Rust — O3 step 2, restated
      2026-10-20). `Rc` stays read-only (decision 46); a `&` borrow
      through a handle's deref carries the HANDLE's place as its origin
      (O9, Rust's `&*rc`, relaxed 2026-10-20 from R5's "re-derive at each
      use"), a `&mut` through one stays E0919, and an `Rc`/`Arc` payload
      stays `Escapable` (the bound is kept until origin propagation through
      counted cells lands; the collector that was its first reason is
      deleted, decision 48 W6b; O9). No region variables, no outlives, no
      variance lattice beyond O3-3's invariance under a `&mut` pointee or
      an interior-mutable cell, no HRTB — after substitution an origin is a ground set of
      places, so the Polonius class of accept problems does not arise
      (`REFERENCES_AND_ORIGINS.md` §4 has the cost table; §2 O7 the clause
      mapping; §8 the phases N0–N3).
    - **Verifier.** A `&T` parameter stays a lent, unchanged place and a
      `&mut T` a modifiable one; a bound `&T` local is modelled as an alias
      of its root; containers of references are outside the subset until
      modelled.
    - **Reflection.** `TypeInfo` gains a `Reference(T, mutable : bool,
      origin)` kind beside the `Origin` kind; derive rules see both;
      `type_of(&x)` is `&(T, x)`.
    - **Diagnostics.** The escape errors say "this position accepts no
      origin parameters" and name the origin's places; every borrow error
      names the two origin sets, the places in their intersection, the
      value holding the borrow and its last use
      (`REFERENCES_AND_ORIGINS.md` §4).
    - **Rejected.** Rust's abstract regions (outlives, variance, HRTB —
      origins are ground place sets, not region variables; the
      names-in-types half is adopted, the solving half is not); Ante's
      unstable-place invalidation (`!`) and shared-mutable `ref`/`mut`
      kinds (both contradict "`&` means unchanged"); a body-inferred mutation
      effect; `&String → &str` and every other deref coercion; Austral's
      linear types; Swift's `~Escapable` split (an implicit `Escapable`
      bound suppressed by opt-in — O10 takes the positive bound,
      2026-10-20).
      - **The "bites" gate is discharged** (2026-10-19): the maintainer
        adopted origins ahead of any counted trigger, on the
        design-it-right-for-LLM-authors argument — explicit contracts a
        checker verifies beat inference at semantic distance. The
        smallest-construct-first ladder and the one-signature-readability
        rule survive as design constraints on the implementation.
      - **`Rc(T, p)` — statically checked shared mutation through
        origin-tracked handles — considered and rejected** (maintainer,
        2026-10-20: Rust's design makes sense; the runtime exclusivity
        check happens on `RefCell` only and `Rc` stays read-only like
        Rust's). It would put a second mutation mechanism beside
        `RefCell` for the narrow statically-provable case `Rc.get_mut`'s
        count check already covers, while the genuinely shared cases
        (the async channel and mutex states) are not statically provable
        and use `RefCell` anyway. Mutable cycles keep the runtime check
        (`Rc(RefCell(Node))`), as in Rust.
    - **Cost and phase.** A `TypeValue.Reference(T, mutable, origin)`
      variant and the `TypeValue.Origin` kind replace the slot flags
      (`param_is_ref`, `call_param_is_ref`/`is_owning` in `FnTraitT`,
      `FuncParam` modes) through the evaluator, the specializer, the
      verifier encoding and codegen: still the largest refactor in this
      plan, unchanged in size by the amendment. Its own phase after
      decision 42's Generation B and after V2b (containers over
      references are meaningful only once collections are uniquely owned
      values), timed by the VBD session. N1 lands the kind, the
      `&(T, p)` parse, the elision defaults and the checking rules in
      user code (Generation A) with the storage wall as it is today, so
      no build accepts an escape it cannot see; N2 relaxes storage (cells
      and containers carry origins, E0909 becomes the no-origin rule);
      N3 is std's Generation B (`iter`, `slice`, `entry`, the borrowed
      `for` by `impl(&C, IntoIterator)`, the `FnMut` slots, the
      `Future(T, p)` spelling replacing A2's registry); the `depends`
      zone is never built — a net deletion
      against the superseded design.
    - **Tests.** `impl(&T, M)` versus `impl(T, M)` dispatch; `&&T` reached
      through a generic; reborrow versus move of a `&mut T`; the `.*`
      swap; auto-deref on a field and a method; `&mut T` through a `&`
      path is read-only; origins: a result naming a local's origin
      (error), a push outside a declared union (error naming both sets),
      `words` returning a list of views rooted at `self`, a probe key
      usable after `map.remove(&k)` (elided origins never unify), an
      elided `push` signature whose body stores an unrelated origin
      (rejected in the callee), a binding whose type names its own place,
      a widening through a `&mut` pointee (rejected, O3-3), a body-local
      borrow live across an `await` (accepted, as today), origins crossing a
      no-origin position (E0909), `rc(v)` with a reference-holding `v`
      (the `Escapable` bound, O10), `out.push(&h.*.x)` accepted with
      origin `h` and `h` dropped while it lives rejected (O9), two items
      of one `&mut` cursor held at once (accepted, O3 step 2),
      `Dyn(Fn(Event), p)` holding a borrowing closure (N2); the borrowed
      `for` by `impl(&C, IntoIterator)`. Added by the 2026-10-21 audit:
      `f(&mut xs, &xs)` E0910 by name beside `swap(a, b)` on `get2_mut`'s
      pair accepted; a `&` reborrow of a `&mut` component returned through
      `&Holder` keeps the holder frozen (E0911 on a `&mut` lend of it); a
      generic body valid only under its first caller's origins rejected
      with origins rigid; a task holding `&(Rc(X), ∅)` is not `Send` while
      `Rc(&(T, ∅))` is accepted; `a.y = &a.x` rejected; `{ x : &h.*.x }`
      captured with `h` frozen.

44. **`Dyn(Trait)` stays the owned, boxed trait object; the borrowed form
    is `&Dyn(Trait)`; there is no DST.** Confirmed 2026-10-10 by the
    maintainer (asked whether `Dyn` should become a dynamically sized type
    like Rust's `dyn Trait`; the VBD implementer's recommendation accepted).
    - **Amended 2026-11-05/06 by decision 49.** "No DST" is REPLACED:
      `Sized` is a derived marker, a binder opts out with
      `generic(T : ?Sized)`, and `Dyn(Trait)`, `[T]`, `str` and unsized
      struct tails are the unsized types. The owned trait object is
      `Box(Dyn(Trait))`, not a bare `Dyn(Trait)`; `&d` over a `Box(Dyn)` is
      `&Box(Dyn(Trait))` like every other `&T` (the object is `&d.*`), so
      the "`&Dyn(Trait)` is the borrowed object, not a pointer to the
      handle" and "`&dyn(v)` over a temporary" bullets are superseded;
      `Rc(Dyn(Trait))` in one allocation is the type's layout, not a later
      optimization; the slice sentence of "No DST" is reversed (`[T]` and
      `str` are unsized, reached by `unsize` and the range projections).
      The borrowed object, the spelled erasure and the absence of any
      implicit route to an unsized value stand.
    - **Today.** `dyn(v)` moves `v` into a heap cell, and a `Dyn(Trait)`
      value is the fat pair (data pointer, vtable pointer). The cell carries
      a count, so copies share the payload (`__yo_dyn_retain` /
      `__yo_dyn_release`). Yo's `Dyn(Trait)` is therefore Rust's
      `Box<dyn Trait>` already, sharing aside.
    - **Owned form, unchanged in shape.** `Dyn(Trait)` remains the owned,
      boxed form and becomes uniquely owned at V2b (decision 7): no count,
      explicit-copy through a `clone` vtable slot (`Dyn(Trait, Clone)`),
      move-only otherwise; sharing is `Rc(Dyn(Trait))` /
      `Arc(Dyn(Trait, Send))`.
    - **Borrowed form, with decision 43.** `&Dyn(Trait)` / `&mut Dyn(Trait)`
      are borrowed trait objects, Rust's `&dyn Trait`: a fat reference
      (data pointer, vtable), with no allocation — first-class and
      origin-carrying under amended decision 43 (the "second-class"
      wording below is the pre-amendment reasoning; noted 2026-10-21). It is made by
      `dyn(&v)` / `dyn(&mut v)` over a borrow of a concrete value, or by
      lending an owned `Dyn` (`&d`, `&mut d`), which lends its payload.
      It follows every rule decision 43 gives a reference (origin-carrying,
      the return and exclusivity rules, the no-origin positions).
      - **The erasure is spelled, never coerced** (amended 2026-10-12,
        re-asked by the maintainer; the first draft made `&v → &Dyn(Trait)`
        an implicit conversion at a typed slot). The owned form is already
        explicit: `use_id(dyn(point))`, never `use_id(point)`. The borrowed
        form matches it with the same keyword over a borrow: `dyn(&v)` is
        `&Dyn(Trait)`, `dyn(&mut v)` is `&mut Dyn(Trait)`, each the
        second-class value the borrow was. Decision 38's "a second-class
        value may not be stored in a `Dyn`" means an owned `Dyn` cell;
        `dyn(&v)` builds no cell and yields a second-class object, so it
        is the carve-out, not a violation. No implicit route to a `Dyn`
        exists: not for a trait object over a nominal type, and not for a
        closure.
      - **`&dyn(v)` is also `&Dyn(Trait)`, over a temporary.** `dyn(v)`
        is an owned `Dyn(Trait)` (`v` moved into a heap cell) and `&`
        over an owned `Dyn` lends its payload, so `&dyn(v)` has the same
        type as `dyn(&v)` but points at a throwaway box. It follows the
        temporary rules already in this plan: as a call argument
        (`use(&dyn(v))`, `use : fn(x : &Dyn(Trait))`) it is legal, the
        cell lives for the call and is freed after, and the `&` is
        redundant because a temporary passed to a `&T` parameter is
        exempt from the marker (decision 33), so the plain spelling is
        `use(dyn(v))`; it allocates and consumes `v`, which `use(dyn(&v))`
        does not. In a binding (`r := &dyn(v)`) or a capture list
        (`{ r : &dyn(v) }`) it is the error a borrow of a temporary already
        is (`t : &make_name()`): the cell dies at the end of the statement
        and there is no lifetime extension. The one way to a borrowed
        trait object over a value the caller keeps is `dyn(&v)`.
      - **A closure into a `Dyn(Fn(...))` slot is `dyn(f)` too**
        (maintainer, 2026-10-12: "make everything explicit when
        possible"). A closure literal in a `Dyn(Fn)` slot is already
        rejected (`Anonymous function: expected a Func or Impl(Fn(...))
        type`) and `docs/en-US/DESIGN.md` ("Closure types") documents
        `dyn(...)` as the spelling, but a named `Impl(Fn(...))` value or a
        named `fn` flows bare into a `Dyn(Fn)` binding, field, argument or
        result today, and three of those four sites emit invalid C
        (`issues/fixed/a-named-closure-flowing-bare-into-a-dyn-fn-slot-passes-check-and-emits-invalid-c.md`).
        The rule: every site that erases a callable spells `dyn(f)`
        (owned, `Dyn(Fn(...))`) or `dyn(&f)` (borrowed, `&Dyn(Fn(...))`);
        a bare `f` in a `Dyn(Fn)` slot is a type error whose note names
        `dyn(f)`. `Impl(Fn(...))` is untouched: it is the closure's own
        static type, not an erasure, so a literal or a named closure still
        flows into it bare. Decision 38's audit route "every coercion to
        `Dyn`" becomes that type error, raised before the escape check;
        its pinned tests keep expecting an error and only the message
        changes. The rejection is the fix of the issue above and needs no
        codegen, so it lands first, with `yo fix --migrate dyn-spelling`
        wrapping each bare site in the tree; `dyn(&f)` lands with `&Dyn`
        in decision 43's phase.
        - **As built (2026-10-13, #1339).**
          E0618 ("a callable flows bare into a `Dyn(Fn(...))` slot", en and
          zh-CN in `yo explain`) is raised by one helper,
          `reject_bare_callable_into_dyn_fn` (src/evaluator/utils.yo), at
          every flow site: a typed binding and a reassignment
          (exprs/assignment.yo), a field write, a constructor field and a
          variant payload (calls/type.yo), an argument
          (`check_argument_for_parameter`), a function, specialized or
          closure body tail and `return(f)`. A closure literal checked
          against a `Dyn(Fn(...))` expected type raises it too, replacing
          `Anonymous function: expected a Func or Impl(Fn(...)) type`. The
          predicate (`is_bare_callable_into_dyn_fn`, src/types/utils.yo):
          the slot is a `Dyn` carrying a closure trait, the value is not a
          `Dyn` and is a `Func`, a capture struct, or a SomeT whose traits
          or resolution reach one. The compatibility relation is untouched
          (`SomeT` vs `DynT` still unify, which receivers need); the error
          runs before it and before decision 38's escape check. A bare atom
          carries a `yo fix` repair (`f` → `dyn(f)`); `yo fix <path>
          --migrate dyn-spelling` records every site instead of rejecting
          it and wraps it. No codegen change. The one gap it left,
          `dyn(named_fn)` emitting invalid C, closed on 2026-10-13: the box
          holds the function's code pointer and the `call` slot calls it
          through the function's own prototype, so `dyn(f)` is the spelling
          for a named `fn` too
          (`issues/fixed/dyn-of-a-named-function-value-emits-invalid-c.md`).
          Seed gate: the sweep
          (`yo fix ./std ./src ./tests --exclude tests/cli-cases --migrate
          dyn-spelling`) found no bare site in std/ or src/ and none in
          tests/ outside the new tests' own `comptime_expect_error`
          arguments, and the store's `markdown_yo` names no `Dyn(Fn(...))`,
          so the rule landed whole (an error at once, no warning-level
          Generation A): the released seed v0.2.60 builds the tree, and it
          already accepts `dyn(f)` over a closure.
      - **`&Dyn(Trait)` is the borrowed object, not a pointer to the
        handle.** For every other `T`, `&T` points at the `T` value. For
        `Dyn`, `&d` over an owned `d : Dyn(Trait)` is the fat pair over the
        payload, Rust's `&dyn Trait`, not Rust's `&Box<dyn Trait>`; there
        is no spelling of the latter. The one consequence is a whole-value
        write: `r.* = dyn(other)` through `r : &mut Dyn(Trait)` has no
        owning slot to write into and is an error, and a generic
        `swap(a : &mut T, b : &mut T)` fails at the instantiation with
        `T = Dyn(...)` (the per-instantiation check of decision 38). Writes
        go through the owning slot (`d = dyn(other)`, `s.field = ...`,
        `Option(Dyn(...))` with `take`). Reads through `.*` are already
        E0901 for every explicit-copy type; `r.clone()` through the
        vtable's `clone` slot is the owned copy. This is the only place
        `Dyn` behaves like an unsized type, and Rust's `&mut dyn Trait`
        has the identical hole (`*r = ...` does not compile).
      - **Trait-set narrowing of a borrowed object is `upcast`.**
        `&Dyn(A, B) → &Dyn(A)` changes the vtable layout exactly as the
        owned case does (`docs/en-US/DYN_DESIGN.md`, "No implicit
        upcasting"), so it is written `upcast(r, Dyn(A))` over the
        reference and is never a coercion; the result is second-class like
        its operand.
    - **No DST.** No unsized types and no `?Sized` bound: a `Dyn` only ever
      appears inside its own fat forms (`Dyn(...)`, `&Dyn(...)`,
      `&mut Dyn(...)`, and through `Rc`/`Arc`), so generics need no new
      bound kind. The slice side is the same rule: `str` stays the
      first-class `Copy` fat value of static bytes (decision 36) and
      `View(u8)` / `[T]` (L1) the second-class fat view — a view is a
      sized value, never an unsized pointee, so no unsizing coercion
      exists for slices either (`&String → &str` stays refused, decision
      43). Rust's DSTs buy two things; Yo gets both without them:
      the non-allocating borrowed object above, and the single allocation
      below.
    - **`Rc(Dyn(Trait))` / `Arc(Dyn(...))` in one allocation** (a later
      codegen optimization, backlog/CODEGEN_PERFORMANCE.md): today the `Rc` cell
      holds the `Dyn`'s fat value and the payload is a second heap box;
      `rc(...)` over a `Dyn` builds the payload in place in the `Rc` cell
      and keeps the vtable in the handle, as Rust's `Rc<dyn T>` does. No
      semantic change.
    - **Phase.** The owned-form change with V2b; `&Dyn(Trait)` with decision
      43's phase; the single allocation whenever its CP lever lands.
    - **Tests.** `&Dyn(Trait)` over a stack value calls through the vtable
      with no allocation (an allocation counter); `&Dyn(Trait)` from an
      owned `Dyn`; a `&Dyn` that escapes is E0909; `&mut Dyn(Trait)` is
      exclusive (E0911); `Dyn(Trait)` without `Clone` is move-only
      (E0901 on a second use); `Rc(Dyn(Trait))` counts one allocation once
      the optimization lands; a bare `&point` into a `&Dyn(Trait)` slot is
      a type error and `dyn(&point)` is accepted; `r.* = dyn(other)`
      through a `&mut Dyn(Trait)` is an error, and the same write through
      the owning slot is accepted; a generic `swap` instantiated at
      `Dyn(...)` is rejected at that instantiation; `upcast(r, Dyn(A))`
      over a `&Dyn(A, B)` calls `A`'s methods, and a bare `&Dyn(A, B)` into
      a `&Dyn(A)` slot is a type error; a named `Impl(Fn(...))` value bare
      in a `Dyn(Fn(...))` binding, field, argument and result is a type
      error naming `dyn(f)` at each site, and `dyn(f)` at each of the four
      compiles and runs (the issue's reproducer); a named `fn` the same
      way; `dyn(&f)` into a `&Dyn(Fn(...))` parameter calls with no
      allocation; `use(&dyn(v))` and `use(dyn(v))` both call and count one
      allocation, `r := &dyn(v)` is an error naming the temporary, and `v`
      is still usable after `use(dyn(&v))` and consumed after
      `use(dyn(v))`.

45. **`Dispose` is renamed `Drop`, with Rust's semantics, not just its
    name.** Decided 2026-10-13 by the maintainer.
    - **The trait.** `Drop` replaces `Dispose`; its method `drop`
      replaces `dispose`. The semantics are unchanged: it runs
      automatically, exactly once, when the owner drops the value (a value
      type) or the last `Rc`/`Arc` reference goes away (a reference type),
      and a `Drop` value type is move-only (decision 36). Only those
      types may implement it (the impl-site gate of §3.4).
    - **An explicit call is an error, as in Rust (its E0040).**
      `x.drop()`, `T.drop(&x)`, `(T <: Drop).drop(&x)` and today's
      `x.dispose()` are E0915: the destructor would run a second time, on a
      value that is still live. A destructor never calls a field's
      destructor either; the fields drop after it returns. The compiler's
      own synthesized `___dispose` is the one caller (its code is
      `auto-generated://`).
    - **`drop(x)` in the prelude**, Rust's `mem::drop`: `drop :: (fn(
      generic(T : Type), sink(x) : T) -> unit)(())` moves its argument in,
      and the value drops when the call returns. It is the explicit way to
      end a value early; a later use of `x` is E0901. A prelude name cannot be
      shadowed, so a local named `drop` is now an error ("variable
      shadowing is not allowed"); the one in `src/`
      (`src/evaluator/builtins/contracts.yo`) was renamed.
    - **A resource released while other references live gets an inherent
      method,** not a destructor call: `TcpStream.close_sync()` and
      `TlsStream.close_sync()` (Generation A) close the socket from plain
      code, and their `Drop`/`Dispose` impls delegate to them, as Rust's
      `TcpStream::shutdown` stands beside its `Drop`.
    - **The receiver is `self : &mut Self`, as Rust's `drop(&mut self)`
      (maintainer, 2026-10-13).** A destructor may take a field out or
      reset it (`self.inner = .None`), and the field drops that follow it
      read what it left. An impl whose `drop` says `self : &Self` does not
      conform to the trait (the mode is part of the fn type). `Dispose.dispose`
      keeps `self : &Self` in Generation A, because the seed builds std with
      it. The synthesized `___dispose` over a `Drop` impl takes
      `self : &mut Self` too, so it is a pointer in C
      (`fn_abi_param_is_ptr`), and every C caller passes the dropped
      storage's address (`dispose_function_takes_pointer`,
      `dispose_call_on_value` in `src/codegen/exprs/drop_dup.yo`; the
      reference types' header thunk, `dispose_fn_thunk`, passes the address
      of a local holding the handle). A `Dispose` one keeps today's by-value
      ABI.
    - **Why.** VBD already took Rust's `Rc`/`Arc`/`Box`/`Clone`/`Copy`/
      `Send`/`Sync`/`FnOnce`/`Index`, and the compiler and the docs already
      say "drop" (`___drop`, "dropped at the end of its scope"). `Dispose`
      reads like C#'s `IDisposable`, which a program calls explicitly; the
      maintainer's principle is to prefer the explicit spelling, and the
      migration cost does not decide the design.
    - **The seed forces two generations.** The compiler finds the trait by
      its name string, and develop CI builds `src/` with the released seed
      against the tree's `std/`: a std spelling `Drop` before the seed
      knows it would make the seed-built stage 1 blind to destructors
      (resource types copyable, drops silently gone).
      - **Generation A (v0.2.62):** the compiler treats a trait with id
        `"Drop"` exactly as `"Dispose"` (`is_drop_trait_name`,
        `src/types/utils.yo`): move-only status, the impl gate, the
        synthesized `___dispose` (`(Self <: Drop).drop(self)` for a `Drop`
        impl), `Rc`/`Box` payload drops, the Dyn vtable's reserved labels.
        The prelude defines `Drop` beside `Dispose`, and `drop(x)`. E0915
        covers both spellings. `yo fix <path> --migrate drop-trait`
        rewrites `Dispose` → `Drop`, `dispose` → `drop` (impl entries,
        bounds, witnesses, members, and the trait definition), a written
        `dispose : (fn(self : &Self)` receiver → `drop : (fn(self : &mut
        Self)`, and `x.dispose()` /
        `(T <: Dispose).dispose(&x)` → `drop(x)`, listing every other
        explicit call for a hand edit. std, src, tests and docs keep
        spelling `Dispose`. The std's three explicit calls (`std/crypto/
        tls.yo`, `std/http/client.yo`) became `close_sync()` calls.
      - **As built, Generation A follow-ups (v0.2.63, from the v0.2.62
        review).** "Exactly as" now holds everywhere the two traits meet:
        - *One destructor slot.* Coherence (E0612) treats `Drop` and
          `Dispose` as one trait: an impl of one spelling on a type that has
          the other, concretely or through a generic impl in either order
          (std's `Dispose` on `ArrayList(T)` included), is rejected, where it
          used to replace the first destructor silently
          (`issues/fixed/a-drop-impl-beside-a-dispose-impl-is-accepted-and-one-destructor-never-runs.md`).
        - *Bounds and reflection.* `type_implements_trait` answers either
          spelling for the other, so `where(T <: Drop)`, a witness and
          `Type.impls(T, Drop)` accept std's `Dispose` types and the other
          way around
          (`issues/fixed/drop-and-dispose-are-not-one-trait-for-bounds-and-type-impls.md`).
        - *The Dyn vtable* leaves out only the destructor trait's own
          `drop`/`dispose`; another trait's method of that name keeps its
          slot (`issues/fixed/a-trait-method-named-drop-is-left-out-of-every-dyn-vtable.md`).
        - *E0915 also covers the destructor read as a value*
          (`f := Fd.drop`, `(T <: Drop).drop` not called), as Rust's E0040
          does, and its repair names the value (`drop(a)` for
          `Fd.drop(&mut a)`), not the type or the witness
          (`issues/fixed/a-destructor-read-as-a-method-value-gets-past-e0915.md`,
          `issues/fixed/e0915-repair-hint-names-the-type-instead-of-the-value.md`).
        - *The repair evaluates.* A `.dispose` member may be an inherent
          method, another trait's or a field, so `--migrate drop-trait`
          evaluates each file with E0915 recording the members that resolve
          to the destructor, rewrites only those (and the witness form), and
          lists every other `.dispose` member as left as written
          (`issues/fixed/migrate-drop-trait-rewrites-a-non-destructor-dispose-call.md`).
      - **Generation B (once `SEED_VERSION` carries Generation A):** the
        tree-wide rename through the repair, then delete the prelude
        `Dispose`, the second name in `is_drop_trait_name` /
        `is_drop_method_name`, the `dispose` branch of the synthesized
        call, the two-spelling unification (`_destructor_twin_trait`,
        `_destructor_twin_of`), and rename the docs, skills and instruction files
        (`plans/backlog/SEED_VERSION_AUTOMATION.md`).
      - **As built, Generation B (vbd-d45-genb, for v0.2.64; seed v0.2.62).**
        `yo fix ./std <the tests naming it> --migrate drop-trait`, run with
        the tree-built Generation A compiler, renamed std and the tests; the
        hand edits after it deleted the migrated copy of the prelude's own
        trait definition, renamed the trait's name in strings and comments,
        and deleted the tests of the two-spelling behaviour (E0915 for
        `dispose`, the E0612 twin, the cross-spelling bounds). The compiler
        recognizes only `Drop`: `is_drop_trait_name` / `is_drop_method_name`
        lost their second name; `_destructor_twin_trait`,
        `_destructor_twin_of` and their E0612 coherence checks are deleted;
        the synthesized `___dispose` always calls `(Self <: Drop).drop(self)`;
        `dispose` is no longer a decrement head of the mutation summary. The
        C-level names (`___dispose`, `dispose_fn`, the runtime's dispose
        functions) stay: they name the runtime's slot, not the trait.
        - *The repair keeps working on user code,* a deviation from the
          deletion list above: it decides which `.dispose` members are the
          destructor by evaluating the file, which needs the old trait. Under
          `--migrate drop-trait` alone, `mm_load_file` appends
          `Dispose :: trait(id := "Dispose", dispose : (fn(self : &Self) ->
          unit))` to the prelude (an ordinary trait, no destructor), and the
          E0915 check records `x.dispose()` of it
          (`_reject_explicit_destructor_call`). The bound unification is
          not kept: under the migration a std `Drop` type passed to a user's
          `where(T <: Dispose)` stops that file's evaluation, and its later
          `.dispose` members are listed as left as written. Both go when the
          migration modes retire after V5.
        - *An inherent `dispose` method is listed.* Generation A's codegen
          found a destructor by the method name `dispose` alone, so an
          inherent `impl(T, dispose : ...)` on a reference type ran as one;
          Generation B runs only `Drop`'s `drop`. The repair lists each such
          entry for a hand edit
          (`issues/fixed/2026-10-14-migrate-drop-trait-misses-an-inherent-dispose-method.md`).
    - **Tests (Generation A).** `tests/move_only.test.yo`: a `Drop` impl
      runs once at the owner's drop, through a field and through a generic
      impl; a `Drop` impl that takes a field out runs once, and releases the
      field once, through the scope end, `drop(x)`, an `Rc` payload, a `Box`
      payload, a `Dyn` object, `ArrayList` elements and a reference type's
      last handle; a `drop` declared `self : &Self` does not conform; a `Drop` type and its holders are move-only; `drop(x)` runs
      the destructor at once and moves `x` (a `Dispose` value too); each
      explicit-call form is E0915 in both spellings; the follow-ups: a
      trait method named `drop`/`dispose` keeps its Dyn slot, the destructor
      read as a value is E0915 and the repair names the value, one
      destructor slot under either spelling (E0612), and the two spellings
      satisfy each other's bounds and `Type.impls`. `tests/rc.test.yo`:
      an `Rc(T)` with a `Drop` payload drops it once, with the last handle.
      `tests/cli-cases/fix-migrate-drop-trait`: the repair, including an
      inherent `dispose` method and a `dispose` field it leaves alone.

46. **`Rc(T)` is Rust's `Rc`: the payload is read-only through the handle**
    (maintainer, 2026-10-14: "Rc in Yo shouldnt be mutable shared cell.
    Thats why we introduced the RefCell. I think Rc in Yo should be like in
    Rust"). It amends decision 4 and §3.10's outcome (a).
    - **The rule.** A write through a plain `Rc` handle (an assignment to
      `h.*` or to a place under it, a `&mut` argument or receiver whose
      place crosses the deref, a `&mut` capture of such a place) is a
      compile error, whatever the summaries prove. `Arc` already follows it
      (D3); the two handles now differ only in counting and `Send`/`Sync`.
    - **The doors, Rust's, with `Arc` mirrors.** This answers the
      2026-10-10 design question on `Rc.get_mut`, `Rc.try_unwrap` and
      `Rc.make_mut` (deleted with this decision; its text is in git
      history) with its option 3, "the Rust trio":
      - `RefCell(T)` (decision 41) for shared mutation, and `Mutex`/`RwLock`
        or atomics across threads;
      - `Rc.get_mut(h : &mut Rc(T)) -> Option(&mut T)`: `.None` unless the
        count is 1. It needs decision 43 step 2 (`Option(&mut T)` in user
        code), so it lands with or after that step;
      - `Rc.make_mut(h : &mut Rc(T)) -> &mut T`, `where(T <: Clone)`:
        clones the payload into a fresh cell when the count is above 1. The
        clone is spelled in the name, as §0.1 requires;
      - `Rc.try_unwrap(h : Rc(T)) -> Result(T, Rc(T))`: the payload by
        value when the count is 1, else the handle back.
      - ~~No `Weak`: the cycle collector stays (§3.12).~~ **Reopened
        2026-10-21 by the maintainer** ("I also want to introduce Weak"):
        `Weak(T)` and `ArcWeak(T)`, a per-program `--cycle-collector off`
        build, and `Arc` without its `Acyclic` bound are
        `plans/archive/WEAK_AND_UNCOLLECTED_RC.md`; `Rc`/`Arc` stay the
        only handle types, and the collector is deleted at that plan's W6
        (with `Trace` and `Acyclic`) once `Weak` and the `--allocator
        debug` leak oracle have shipped and one release has run with it
        off (maintainer, 2026-10-21).
    - **What it buys.**
      - A `&` borrow whose place crosses an `Rc` deref can no longer be
        invalidated by a write through another handle. So E0909's rule for
        borrowing futures (§3.13 A2, decision 38 D) is stated as a
        predicate, "the handle's payload is read-only through the handle":
        true for `Arc` now, and for `Rc` once this decision's Generation B
        makes the write an error. Then `Rc(Mutex(T))` and `Arc(Mutex(T))`
        share an async `Mutex` exactly as Rust does (the maintainer's
        2026-10-14 verdict on V3 A5's async `Mutex` design question: "lets
        match how rust does it?").
      - The cycle collector's tracking predicate can narrow (§3.12).
      - The verifier's exclusion of `Rc`-reaching values (§3.12) can
        narrow to `RefCell`-reaching ones, as a follow-up.
    - **Unchanged.** Decision 21's trees, immutable after construction,
      stay `Rc(struct(...))`. The `ref(struct)` handles keep their
      entry-time assert until V4/V5 classify each tree as immutable or
      `RefCell`, and the classification now has no third answer.
    - **Rollout:** the phase "Decision 46: `Rc` is read-only" in §6.
47. **Every binding is immutable unless its name is wrapped in `mut(...)`;
    lifetime comes from where a binding is declared, as in Zig**
    (maintainer, 2026-10-15). It amends decision 18 rule 3 and replaces
    Yo's mutable-by-default bindings. The maintainer's words, in order:
    - "Should we change our mutable by default behavior, and introduce mut
      as modifier to variables, like how rust does?"
    - "we also need to support mut for comptime … mut(x) :: 12; and
      comptime(mut(x)) := 12;"
    - on statics, "follow zigs way".
    - **The rule.** As Rust's `mut`, the marker gates four things on the
      binding and every place under it:
      - reassignment (`x = v`);
      - `&mut` lends (`&mut x`, `&mut x.f`, `&mut x(i)`);
      - `&mut self` method calls (`xs.push(v)`);
      - field and element writes (`p.x = v`, `xs(i) = v`).

      A `ref`-handle binding (until V5) is a pointer, so a field or element
      write, or a `&mut self` call, through it does not write the binding
      and needs no marker; its reassignment does.
    - **Spellings.** `mut` wraps the name, like `comptime(…)`,
      `thread_local(…)` and `sink(…)`:

      ```yo ignore
      x := 0;                            // immutable
      mut(x) := 0;                       // mutable local or module-level binding
      (mut(x) : i32) = 0;
      x :: 12;                           // a true constant
      mut(x) :: 12;                      // mutable at compile time
      comptime(mut(x)) := 12;            // a mutable comptime variable
      (thread_local(mut(st)) : State) = State.seed();
      match(opt, .Some(mut(v)) => { v = (v + 1); v; }, .None => 0);
      { a, mut(b) } := pair;             // per name in a destructuring
      ```

    - **Statics follow Zig: no `static` keyword or wrapper.** Where a
      binding is declared decides its lifetime:

      | Zig | Yo |
      | --- | --- |
      | container-level `const x = v` | module-level `x := v`, or `x :: v` for a constant |
      | container-level `var x = v` | module-level `mut(x) := v` |
      | `threadlocal var x` | `thread_local(mut(x)) := v` |
      | local `const` / `var` | `x := v` / `mut(x) := v` in a block |
      | `comptime var` | `comptime(mut(x)) := v` |

      A function that needs state across calls uses a module-level
      `mut(_f_state)` beside it; there is no function-local static syntax.
    - **Globals and lending.** An unmarked module-level binding is never
      written after its initializer, so it may be lent freely, to a call or
      across an `await`. Lending a `mut(G)` binding, or a place under it, to
      a call is E0916, and to a borrowing future E0909 (#1389). Two rules
      from the 2026-10-15 review:
      - A heap projection of a handle global (`&G(i)`, `&G(i).f`) may not
        be lent to a call while `G` has `&mut self` calls anywhere: a
        nested `G.push` would reallocate the buffer under the borrow. Today
        codegen copies the element out around the call, so this guards the
        ABI that direct projection calls bring, not today's behaviour.
      - A handle global is path-sensitive: a write to `G.f` rejects lends
        of `G.f` and anything below it, not lends of `&G`.

      The 57 handle globals that `src/` reassigns are reset in place
      (`G.clear()`) so they stay unmarked. Whether a global is mutable is
      DECLARED, never inferred over the whole program: an inferred verdict
      would depend on module load order, the class #1382 fixed.
    - **Parameters take no `mut`.** Parameters, closure parameters, `for`
      element bindings and capture-list entries stay immutable. A body
      that mutates a by-value argument rebinds it: `mut(y) := x;` (a move,
      not a copy, for an owning value). Three reasons:
      - the marker is invisible to the caller (Rust's `fn f(mut x: T)` is
        sugar for `let mut x = x;`), so it adds nothing to the contract;
      - parameters are already immutable (E0902);
      - `mut(x) : T` meant `&mut T` until decision 42's Generation B.
        Reviving the spelling with another meaning would let old code
        compile with its writes going to a callee-local copy; E0009 keeps
        that a compile error.
    - **Errors.** A write of any of the four kinds to an unmarked binding is
      E0917, generalized from the globals step (renamed
      `E_IMMUTABLE_BINDING_WRITE` when the locals step lands, unless the
      implementer records a reason for a separate code). Its message names
      the binding, its definition and the `mut(...)` form (for a parameter,
      the rebind). E0902's "You can mutate fields" hint
      goes away. A runtime write to a `::` binding is an error, E0918
      `E_COMPTIME_BINDING_RUNTIME_WRITE` (before this, it was accepted and
      diverged from the folded value;
      `issues/fixed/2026-10-15-a-module-level-comptime-constant-can-be-assigned-at-runtime.md`).
    - **Open, to settle before the implementation:**
      - Module-level `mut(x) :: v`. Module-level `::` bindings are lazy and
        order-independent (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`),
        so a mutable one would read whatever value it had when some other
        definition first forced it. The recommendation is to allow
        `mut(x) :: v` in block scope only.
      - Zig makes container-level initializers comptime. Yo's module-level
        `:=` accepts runtime initializers today; tightening that is not
        decided.
    - **What it buys.**
      - Every write is visible at the declaration ("whenever we could be
        explicit, do explicit").
      - An unmarked binding needs no write analysis in E0910/E0911.
      - A closure captures an unmarked binding by `&` safely.
      - The verifier gets no frame condition for an unmarked binding.
      - Decision 43's `&mut` rules can assume `mut`.
    - **Rollout:** the phase "Decision 47: immutable bindings" in §6.
      Globals go first, as the fix for
      `issues/fixed/2026-10-15-a-module-level-global-lent-to-a-call-can-be-reassigned-while-the-callee-holds-it.md`
      (S1, branch `feat/global-lend-to-call-is-an-error`).
48. **The cycle collector is removed, in stages; `Weak(T)`/`ArcWeak(T)`
    replace it; `Arc` loses its `Acyclic` bound; `Trace` and the declared
    `impl(T, Acyclic())` are deleted with the collector, and `Acyclic`
    stays as a derived-only marker** (maintainer, 2026-10-21, agreeing
    with the staged recommendation; the design is
    `plans/archive/WEAK_AND_UNCOLLECTED_RC.md`; the user text is written
    with W3, as a `Weak` page, and `docs/en-US/CYCLE_COLLECTION.md` serves
    unchanged until W6 deletes it — a transitional draft was written and
    withdrawn the same day, 2026-10-21). It amends decision 46's
    "No `Weak`" and retires its step 3 (the predicate narrowing), and it
    settles the `UnsafeRc`/`UnsafeArc` question: no second handle type.
    - **The rule.** Rust's model exactly: an `Rc`/`Arc` cell is freed by
      its last strong handle and its payload's `Drop` runs there and
      nowhere else; a cycle leaks; a back edge is a `Weak`/`ArcWeak`
      read through `upgrade`; `yo test --allocator debug` fails a test
      that leaks. Arenas do not replace the collector (they cover
      phase-structured data, the collector long-lived mutable graphs);
      `Weak` does, by making the author name the back edge.
    - **Why.** Under decision 46 a cycle needs a write through
      `RefCell`/`Mutex`/`RwLock`, so the collector covers one shape, and
      it was not even covering that shape when the decision was made
      (`issues/retired/2026-10-21-an-rc-refcell-cycle-is-never-tracked-by-the-collector.md`,
      S1). Its cost is the 56-byte header, `traverse_fn` per tracked
      type, the possible-roots buffer on every decrement, the
      resurrection rule, `Trace` on every buffer-owning collection, the
      `Acyclic` marker and its derivation, and the design consequence that
      an `Rc` payload may not carry a reference (O9/O10: drops at an
      unbounded later time). Removing it gives deterministic `Drop`,
      one 16-byte header everywhere, and `Rc(&(T, p))` as in Rust.
    - **Staged, three preconditions before the deletion:** `Weak` and
      `ArcWeak` shipped in a seed; the `--allocator debug` leak oracle
      under every allocator (`ZIG_ADOPTION_CANDIDATES.md` Z11); one
      release with `--cycle-collector off` as the default, with the
      tracked-type count and the oracle's report recorded. Then the
      runtime, `std/gc`, the env knobs, the large header,
      `compute_needs_cycle_gc`/`can_type_form_rc_cycle`, `Trace` and its
      impls, the declared `Acyclic` form (registry, pragma rule, decision
      21's declarations) and the knob itself are deleted; the derived
      `Acyclic` marker stays, with `Weak` edges excluded from its walk,
      so `where(T <: Acyclic)` means "no strong cycle is reachable from
      `T`" — the one static way to say a type cannot leak by cycle
      (maintainer, 2026-10-21: "in some cases we might want to define a
      type that disallows forming a reference cycle"); nothing in std
      requires it after W2;
      `CYCLE_COLLECTION.md`, `ARC.md` and `MEMORY_SAFETY.md` follow in
      both languages, and `REFERENCES_AND_ORIGINS.md` O9/O10 and §3.1's
      "`Rc<&'a T>` stays closed" row are amended to Rust's rule.
    - **Consequences inside this plan.** §3.12's collector paragraph and
      decision 46 step 3 are superseded (the predicate is deleted, not
      narrowed); decision 21's `impl(TypeValue, Acyclic())` and the 48
      declarations on the compiler's containers (`VBD_RELEASE_SCHEDULE.md`
      §5 decision 10) become dead code the deletion removes, so they are
      worth landing only if #1486 needs them before W6; the verifier's
      exclusion of `Rc`-reaching values keeps its aliasing reason;
      `Escapable` keeps its other positions (spawn, `extern`, globals).
    - **Rollout:** the phase "Decision 48: `Weak` and the collector's
      removal" in §6; the release placement is the VBD session's
      (`plans/handover/VBD_RELEASE_SCHEDULE.md`, to be re-evaluated).

49. **`Sized` is a derived marker; a generic binder is `Sized` unless
    declared `?Sized`; `Dyn(Trait)`, `[T]`, `str` and a struct whose last
    field is unsized are the unsized types, which live only behind a
    pointer; the pointer owns, shares or borrows the value; `dyn(p)` and
    `unsize(p)` are the spelled unsizings** (maintainer, 2026-11-05/06:
    "`dyn(Box.new(v))` gives `Box(Dyn(T))`, for uniformity … `Dyn(T)` is
    just like the DST in Rust"; "support `?Sized` bound … I would like
    [`show(dyn(&v))`] to work"; "make `str` follow Rust's pattern and
    support `Slice(T)`, aka `[T]`"; "design Yo correct", not for
    migration cost; the advisor's VERDICTS-26 and VERDICTS-27). It amends
    decisions 7, 36, 43 and 44, closes `dyn(v)`'s auto-boxing, and
    reverses `plans/archive/SLICE_REWORK.md`'s deletion of views now that
    decision 43 rejects the invalidations it deleted them for.
    - **`Slice(T)` is `[T]`** (maintainer, 2026-11-06). The slice type has
      two spellings, as the fixed-size array has `Array(T, N)` and
      `[T; N]` and the tuple `Tuple(T1, T2)` and `(T1; T2)`: `Slice(T)` is
      the builtin type constructor (a builtin keyword beside `Array`, not a
      prelude alias), and `[T]` in a type position is parse-time sugar
      for it, so `&Slice(u8)` and `&[u8]`, `Box(Slice(T))` and `Box([T])`
      are one type and compare equal. Diagnostics, `yo context` and LSP
      hovers print the named form, as they print `Array(i32, 3)` for
      `[i32; 3]`. `Slice(T)` is unsized like `[T]`: a by-value use is
      E0619, and it lives behind a pointer. The name is free again: the
      sized `Slice(T)` value that `plans/archive/SLICE_REWORK.md` deleted
      in 2026-06 was a different type (a copied pointer and length), so no
      program changes meaning.
    - **`Sized` and `?Sized`.** `Sized` is a prelude marker trait derived
      structurally (never implemented by hand): every type except
      `Dyn(…)`, `[T]`, `str`, a struct or newtype whose LAST field is
      unsized, and an open `?Sized` variable. `generic(T : Type)` and
      `comptime(V) : Type` carry the implicit bound `where(T <: Sized)`;
      the kind spelling `?Sized` — `generic(T : ?Sized)`,
      `comptime(V) : ?Sized`, `derive(generic(T : ?Sized), …)` — drops it
      and is written, never inferred (a binder's kind is part of the
      function's type). `where(T <: Sized)` re-tightens one method of a
      `?Sized` impl. A trait's `Self` is `?Sized`; a method whose `self`
      or result is `Self` by value is callable only where `Self <: Sized`,
      so it is no vtable slot (E0614 through a `Dyn`, for every payload).
    - **What a `?Sized` `T` allows:** `&T`, `&mut T`, `*T`, `?*T`,
      `Box(T)`, `Rc(T)`, `Arc(T)`, `Weak(T)`, any constructor whose own
      binder is `?Sized`, the last field of a struct, calls through its
      bounds on a reference receiver, `size_of_val`/`align_of_val`,
      `drop_in_place`. Everything by value — a local, a parameter, a
      result, a non-tail field, an element or payload, `size_of(T)`,
      `r.*` moved or copied whole, `r.* = v`, a `Type` binder at the
      instantiation — is E0619, raised at the DEFINITION for a `?Sized`
      binder (the definition-time trial, with E0619 in its hard class)
      and at the use for a concrete unsized type.
    - **The unsized types and their metadata.** A pointer to an unsized
      type is fat, `{ptr, meta}`: a vtable pointer for `Dyn(…)`
      (`{type_id, size, align, drop_in_place, clone_into, methods…}`), a
      length for `[T]` and `str`, the tail's metadata for a tail struct.
      So `Box(Dyn(T))`, `Box([T])`, `Box(str)`, `Rc(Dyn(T))`, `Rc([T])`,
      `&Dyn(T)`, `&[T]`, `&str` are each two words and one allocation
      where they allocate, by the one rule; `__yo_cell(V)` and
      `__yo_atomic_cell(V)` are tail structs.
    - **The spelled unsizings (decision 44: never a coercion).** `dyn(p)`
      over `p : P(V)`, `P` one of `Box`/`Rc`/`Arc`/`&`/`&mut`, yields
      `P(Dyn(…))` with the trait set from the expected type or `V`'s
      bounds; `V` must implement every listed trait; `dyn(Box.new(v)) :
      Box(Dyn(T))`, `dyn(Rc.new(v)) : Rc(Dyn(T))`, `dyn(Arc.new(v)) :
      Arc(Dyn(T, Send, Sync))`, `dyn(&v) : &Dyn(T)`, `dyn(&mut v)`.
      `unsize(p)` over `P(Array(T, N))` yields `P([T])`, and over a
      struct whose tail is an array the tail-unsized struct. A bare value
      in either is E0620 (`dyn(Box.new(v))`, `dyn(&v)`). Placement is the
      pointer's own `alloc :`; nothing allocates that the program did not
      spell. `[T]` and `str` are also reached as PLACES: `Index(Range)`,
      `Index(RangeInclusive)` and `Index(RangeFull)` with `Output : ?Sized`
      give `xs(a..b)`, `xs(..)`, `s(a..b)` as unsized places, so
      `&xs(a..b)` and `&mut xs(a..b)` are zero-copy views with origin
      `xs`; `ArrayList(T)` and `Array(T, N)` implement `Deref(Target :
      [T])`, `String` implements `Deref(Target : str)` (`Deref.Target :
      ?Sized`, which waits on
      `issues/fixed/2026-11-15-an-associated-type-declared-sized-opt-out-breaks-self-target.md`;
      VERDICTS-63: `Deref` on `Array` is v0.2.79, on `ArrayList`/`String`
      v0.2.80), and R-PROBE's deref step reaches the slice's and `str`'s
      methods and impls from them.
    - **`str` and literals.** `str` is `[u8]` under the UTF-8 invariant.
      The empty origin is spelled `static`: a literal is `&(str, static)`,
      `Escapable`, `Copy` as every reference is, storable anywhere, and it
      widens into every origin position (`∅ ⊆ p`). `s.*` is a `String`'s
      `str` place, `s.as_str() -> &(str, self)`, `String.from(s : &str)`,
      `push_str(s : &str)`, `s == "lit"` through `Eq(str)` (`rhs : &str`),
      `s(a..b).to_string()` the copy; `&String → &str` stays refused as a
      coercion, `&s.*` is the spelling. `str.from_utf8(b : &[u8]) ->
      Result(&(str, b), Utf8Error)`, `s.as_bytes() -> &([u8], self)`.
      Decision 36's "`str` is `Copy` on one condition" and decision 43's
      "`str` is first-class and never takes `&`" are retired: there is no
      sized `str`. `View(T, p)` (REFERENCES_AND_ORIGINS §3, VERDICTS-25
      G2) is `&([T], p)` and is not built; `RawSlice(T)` is `*[T]` and is
      deleted.
    - **Ownership follows the pointer** (decision 7 restated). `Box`
      unique and move-only, `Clone` where the pointee is `CloneInto`;
      `Rc`/`Arc` shared and read-only through the handle (decision 46: a
      `&mut Self` slot or `&mut xs(a..b)` through them is E0919);
      `&`/`&mut` borrowed under decision 43, frozen roots and all (a view
      of `s` makes `s.push_str` E0911 for its live range, which is what
      makes `as_str` sound). `b.*`/`h.*`/`xs(a..b)` are unsized places:
      borrowable, never bound, moved, assigned or `size_of`'d — one rule
      replacing decision 44's `r.* = dyn(other)` and `swap` carve-outs.
      `&d` on `d : Box(Dyn)` is `&Box(Dyn)`; the object is `&d.*`.
    - **`CloneInto`** (Rust's `CloneToUninit`): `clone_into : fn(self :
      &Self, dst : *Self)`. Implemented by the prelude for every sized
      `Clone` type (a bare blanket), for `[T]` where `T <: Clone`, for
      `str`, and by a `Dyn` whose list names `Clone` through its vtable
      slot. `impl(generic(T : ?Sized), where(T <: CloneInto), Box(T),
      Clone)` and `Rc.make_mut` are ordinary prelude code; the fresh block
      lands in the source's allocator (decision 12). Coherence rule 3 is
      refined: a bare-variable blanket over a `Type` binder covers the
      sized types only and does not overlap an impl on an unsized type.
    - **The prelude over `?Sized`.** `Box`, `Rc`, `Arc`, `Weak`, `ArcWeak`
      declare `comptime(V) : ?Sized`; `Box.new`, `into_inner`, `Rc.new`,
      `Arc.new`, `try_unwrap`, `Default` stay `Sized`; `Drop` (through
      `drop_in_place`, `size_of_val`, `align_of_val`), `Deref`,
      `allocator`, `Clone`/`Eq`/`Ord`/`Hash`/`Send`/`Sync`, `get_mut`,
      `make_mut`, `downgrade`/`upgrade`, `ref_count` are `?Sized`. The
      blanket `&T` impls of `Eq`/`Ord`/`Hash`/`Display`, `&T : Send ⇔ T
      <: Sync`, `&mut T : Send ⇔ T <: Send` are `?Sized`.
      `drop_in_place :: fn(generic(T : ?Sized), p : *T)`. New builtins:
      `size_of_val`, `align_of_val`, `unsize`. `[T]`'s impls (`len`,
      `first`/`last`, `iter -> Cursor(T, self)`, `split_at`/`split_at_mut`,
      `sort*`, `contains`, `to_list`, `Eq`/`Ord`/`Hash`, `impl(&[T],
      IntoIterator(Item : &(T, p)))`, `impl(&mut [T], IntoIterator)`);
      `ArrayList.into_boxed_slice -> Box([T])`, `Rc.from_slice(v : &[T])`.
      `Box`'s `Drop` reads the placed bit from the handle's pointer word and
      the extent from `size_of_val`/`align_of_val`; a global cell is the
      payload alone, and a `size_of_val` of 0 frees nothing (VERDICTS-29,
      `plans/reference/ALLOCATOR_PLACEMENT.md` "Related: `Box`'s layout").
    - **`downcast`/`upcast`.** `downcast(r : &Dyn(T), V) -> Option(&V)`,
      `&mut` → `Option(&mut V)`; `downcast(b : Box(Dyn(T)), V) ->
      Result(Box(V), Box(Dyn(T)))`, `Rc`/`Arc` likewise — the same block
      retyped, handed back on failure, no copy and no `Clone`.
      `upcast(p, Dyn(A))` keeps the pointer kind and narrows the vtable.
    - **`Send`/`Sync`.** A `Dyn`'s markers are its list's (decision 38 E);
      `[T]` and `str` follow their element. `Box(T)` is `Send`/`Sync` iff
      `T`; `Rc(T)` neither; `Arc` only over a `Send, Sync` pointee. The
      `Sync` demand on a `Dyn(T, Send)` payload and the atomic-payload
      check are deleted: under `Box` ownership `Send` of `V` suffices.
    - **Origins.** `Dyn(T, p)` and `&([T], p)` carry origins as pointee
      and reference attributes; `Dyn(T)` without one is `Escapable`.
    - **Codegen.** Monomorphized per instantiation as every generic is: a
      `?Sized` body emits once per `T`, its pointers thin or fat by that
      `T`; `type_key` gains the slice and `str` arms beside `DynT`; the
      vtable prefix replaces `{retain, release, clone}` and the `_A` keys.
    - **Rollout.** S1, the compiler (v0.2.77 target; seed-safe): the kind,
      the derivation, the four unsized shapes, fat pointers, the builtins,
      the projections, `static`, `dyn`/`unsize`, `downcast`'s forms,
      E0619/E0620/E0614, coherence rule 3, `yo fix --migrate unsized`, and
      the legacy aliases behind `unsized_legacy_spellings` (a value
      `Dyn(…)` is `Box(Dyn(…))`, a plain `dyn(v)` is `dyn(Box.new(v))`, a
      value `str` is `&(str, static)`, `&d` into a `&Dyn` slot lends) so
      the seed's tree and swept tests name one type each; tests, docs,
      skills and fixtures swept at once. S2, the prelude and std (v0.2.78,
      on the v0.2.77 seed): the handles over `?Sized`, `CloneInto`, `[T]`
      and `str`, `Deref`, `as_str`, `into_boxed_slice`, `AnyError ::
      Box(Dyn(Error))`, `RawSlice` deleted, the blanket impls; then the
      std/src sweep, regenerated on the tip. S3, Generation B: the aliases
      and the dead arms deleted (`__yo_dyn_self_copy`,
      `_create_box_type_via`, `_synthesized_cell_call`,
      `_dyn_target_requires_send`, `is_boxed_type`'s dyn arms, the
      `__yo_rc_alloc` dyn box, `slice_copy`); the mode retires one release
      after its last in-tree use. `__yo_rc_cell`/`__yo_arc_cell`/
      `__yo_box_cell` stay until the S3 on return adoption is fixed. This decision is part
      of the VBD campaign (maintainer, 2026-11-05: "include it in our VBD
      campaign"): the campaign completes with S3, not with v0.2.77's
      retirement PR, which retires every other mode; G2 loses its
      `slice`/`View(T, p)` holder.
    - **As built.** S1a (2026-11-08, `vbd/d49-s1-kinds`): the `?Sized`
      kind (`TypeValueNode.MaybeSizedKind`) in the binder slot of
      `generic(...)`, `comptime(V) :` and impl/derive binders; `Sized` a
      prelude marker answered by `type_is_sized` (a hand impl is
      rejected); `[T]` parses to the builtin `Slice(T)` (`SliceT`); E0619
      at every by-value position the decision lists, at the instantiation
      of a `Type` binder (generic, type constructor, `comptime(V) : Type`)
      and, through the definition-time trial's hard class, at a `?Sized`
      body's definition; `yo explain E0619`. `Type.impls` takes a `Type`, so
      it answers for sized types only until S2 gives it `?Sized`.
      S1b+S1c (2026-11-09, `vbd/d49-s1-places`): every pointer to `[T]` or
      to a tail struct is the erased fat `__yo_slice_t { ptr, len }`
      (`pointer_c_type_string`); a `?Sized` slot stays thin until it is
      specialized. Builtins: `size_of_val` and `align_of_val` (a sized
      pointee folds to `size_of`/`align_of`); `unsize` over `&`, `&mut` and
      `*` to an `Array(T, N)` or to a struct whose tail is one, re-applying
      the struct's type constructor to `[T]`; `___drop` of an unsized place;
      and the unsafe primitives `__yo_slice_len`, `__yo_slice_ptr` and
      `__yo_slice_from_raw_parts` that S2's `[T]` impls are written with.
      `s := unsize(&a)` binds a local borrow of `a`, as a projection's
      result does. `Index(Range(usize))` with `Output : [T]` makes
      `&xs(a..b)` a zero-copy view, and `v := &xs(a..b)` binds it with
      root `xs` (the `&mut` view waits for `IndexMut`'s unsized `Output`,
      S2). A tail struct's `[T]` is a C flexible
      array member. `static` is the empty origin, and `Escapable` holds when
      the pointee is. An assignment to an unsized place is E0619, and
      `unsize` of a value is E0620 (`yo explain E0620`). S1f, first half
      (2026-11-11, `vbd/d49-s1-migrate`; VERDICTS-55): `yo fix <path>
      --migrate unsized` rewrites every bare `Dyn(...)` type spelling to
      `Box(Dyn(...))`, `*Dyn`/`?*Dyn`, alias bodies and `Type.impls`/
      `Type.eq`/`size_of` arguments included, and skips a `Dyn` that is the
      immediate argument of `Box`/`Rc`/`Arc`/`Weak`/`ArcWeak`/`&`/`&mut` or
      `upcast`'s target; it reads the parse only, and lists
      `Rc(Dyn(T)).new(...)`, `impl(Dyn(...), ...)` and multi-line spellings.
      Second half (#1900's follow-up, `vbd/d49-s1-migrate-rec`): the mode
      evaluates each file with a recorder (`record_unsized_site`,
      `src/expr_info.yo`) and rewrites `dyn(v)` to `dyn(Box.new(v))` (a
      closure too) and a `dyn(Rc.new(e))`/`dyn(Arc.new(e))` into an owning
      `Dyn` to `dyn(Box.new(e))`. It lists `dyn(p)` over a raw pointer, a
      `dyn(h)` over a named handle, an owned `downcast` and every file whose
      platform-gated `cond` left an arm unevaluated. The evaluation for every
      target is S2-prep, and so is `&d` → `&d.*` at a slot written
      `&Dyn(...)`: the call-site check sees the parameter's type, not how it
      was written. The `str`/`RawSlice`/range-copy rewrites of VERDICTS-27
      Q2b(d) move to S2, and S3's `str`/`slice_copy` deletions ship one
      release after them. (S1d and S1e merged as #1890 and #1886; their
      as-built notes, S1g and S3: to come.)
      S2, first part (2026-11-13, `vbd/d49-s2`, built at stage 1 by the
      v0.2.77 seed): `Box`/`Rc`/`Arc`/`Weak`/`ArcWeak` declare
      `comptime(V) : ?Sized`, with `new`, `into_inner`, `try_unwrap`,
      `make_mut`, `Default` and the `Weak` constructors sized and the rest
      `?Sized`; `Box`'s layout L2; `CloneInto` (a bare blanket over every
      sized `Clone`, and `[T]`); `drop_in_place` and `Eq`/`Ord`'s `Rhs` are
      `?Sized`; `[T]`'s `len`, `is_empty`, `contains`, `Eq`, `Hash`; a slice
      registers its impls under its element's id, so `s.m()` on a `&[T]`
      finds them; `RawSlice` deleted (`random_bytes` takes `&mut [u8]`);
      `AnyError :: Box(Dyn(Error, Clone))`. Two spellings the v0.2.77 seed
      cannot read wait one release (plans/backlog/SEED_VERSION_AUTOMATION.md):
      a `where` on the handles' `?Sized` binder (the bounds sit on `Rc.new`
      and `Arc.new` until then; the compiler half is in this part) and
      `Deref` on `ArrayList`/`String`. The flip (`Box(Dyn)` real, `Dyn` and
      `str` unsized, `__yo_box_cell`) is S2's second part.
    - **Tests** (`tests/sized.test.yo`, `tests/dyn.test.yo`,
      `tests/slice.test.yo`, `tests/str_view.test.yo`,
      `tests/explicit_allocators.test.yo`, the cli case
      `fix-migrate-unsized`): `show :: fn(generic(T : ?Sized), x : &T,
      where(T <: Show))` called at `&p`, `dyn(&p)`, `&d.*`, `&"lit".*`…
      and at `&xs(..)` with `impl([i32], Show)`; the same with `generic(T
      : Type)` is E0619 at the call naming `?Sized`; a `?Sized` body that
      binds `x.*`, returns `T`, puts `T` in `Option(T)` or takes `size_of(T)`
      is E0619 at the definition; `where(T <: Sized)` on one method of a
      `?Sized` impl; a struct with an unsized tail built by `unsize`,
      `size_of_val` of it, its tail offset at an over-aligned tail;
      `dyn(Box.new(v, alloc : .Some(a)))` one block in `a`, the `Rc`/`Arc`
      forms one each, `Box(Dyn(T, Clone)).clone()` of a placed box in `a`,
      `dyn(&v)` none; a plain `dyn(v)` is E0620 with its help and repair;
      `dyn(h)` over an `Rc(V)` with a second handle is `Rc(Dyn(T))` and a
      `&mut Self` slot through it is E0919 (the Observation-2 row);
      `Dyn(LogicalNot)` is E0614 for a `Copy` payload too; `downcast` by
      the three kinds; `upcast` on a `Box`, an `Rc`, a `&`; `&s.*`,
      `s.as_str()`, `&s(2..5)` frozen roots (`s.push_str` inside the range
      E0911; the view returned E0912); a literal stored in a field as
      `&(str, static)` and returned from a function; `&xs(a..b)` of an
      `ArrayList`, an `Array` and a view, `&mut xs(a..b)` written in place,
      `split_at_mut`; `for(&xs, …)` and `for(&xs(1..), …)` through
      `impl(&[T], IntoIterator)`; `Box([T])` from `into_boxed_slice` and
      from `unsize(Box.new(arr))`, `Rc([T])`, `Box(str)`; `&xs.*` through
      an `Rc(ArrayList(T))` with origin `h`; `RawSlice`'s former users on
      `*[T]`; `Rc(Box(Dyn(T)))` accepted and two blocks; the four `?Sized`
      blanket impls on `&str`, `&[T]`, `&Dyn`; the migration's rewrites and
      its hand list on a fixture.

50. **The borrow checker is complete by construction: one origin per
    expression, five functions, five gates, and Rust-parity
    expressiveness** (maintainer goals 2026-11-07, "the same
    expressiveness as Rust" and a borrow checker "complete without
    holes"; VERDICTS-30/31). `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` is the plan:
    - `ExprInfo.origin` on every expression of an origin-carrying type,
      and `origin_of`, `bind`, `access`, `lend_through`, `return_check` as
      the only registrar, checker, substitution and return points;
    - the gates: the corpus `target` set and an ASan must-reject directory
      as Tier 1 and CI, a totality audit, a rustc differential corpus and
      a generator;
    - the fixes O-1…O-6 for the eight S1 holes VERDICTS-30 found, with
      O-1/O-2 holding v0.2.76's cut (schedule §5f decision 33);
    - the parity items P1–P16 in v0.2.77–v0.2.79 (decision 34).

    Deliberate differences from Rust: Polonius-only cases are recorded
    divergences. **Approved 2026-11-07** (the maintainer: "for design questions
    let's do what Fable recommends"): no deref coercion (`&&T → &T` is
    written `&r.*`; P3) and scoped threads (P6).

## 5. Prerequisites, gates and the seed

- **`STRING_VALUE_SEMANTICS`.** S1 (E0908 on `&mut` writes through a
  borrowed value), S2 (count accuracy), S3a (the model-independent part,
  #1190) and S4 (docs, #1175) have landed. S3b (the
  uniqueness step) is dropped (`plans/archive/STRING_VALUE_SEMANTICS.md` §0).
- **Each phase is one PR, or a stack with one battery** (AGENTS.md).
- **Gates for every phase:**
  - `yo check ./src` and `yo check ./std --std-path ./std`;
  - `yo compile src/main.yo --skip-c-compiler` and `yo build --std-path
    ./std`;
  - the fixpoint and `gates_fast`;
  - the fast language suite, `yo test ./std` and the hollow sweep;
  - `fmt --check` with the tree's stage-1.

  A phase that changes a hot type also records `check ./src` time and
  stage-2 RSS before and after, and re-baselines the memory ratchet past
  ±10%.
- **The seed gate.** The seed compiles `src/` against the tree's `std/`, so
  `std/` may rely on a new compiler behaviour only once `SEED_VERSION`
  carries it.
  - Generation A is the compiler change plus its tests. Generation B is the
    std use, one release later (`plans/backlog/SEED_VERSION_AUTOMATION.md`).
  - Until V5 the wrappers and buffers are defined over `ref(struct(...))`,
    which every seed lowers, so most std work is Generation A.

## 6. Phases

**Order.** Each item notes its status.

1. **First gate: measure the migration** (measured 2026-10-05, on develop
   `d342d58bb` plus the audit). `YO_AUDIT_IMPLICIT_COPY=1 yo check <path>`
   prints one line per dup the evaluator inserts for a value of the
   explicit-copy kind whose source is used again: the copies the new rule
   turns into errors.
   - **Counted.** A source that cannot be moved from is listed at once: a
     plain (borrowed) parameter, a field or index read (no partial moves,
     decision 19), a `match` binding of a parameter or field, a `for`
     element, a module-level value. An owning local is listed only if it is
     read again after the site, judged at its block's end (another arm of
     the same branch does not count, an arm that returns ends the path, a
     loop counts unless it reassigns the local).
   - **Run as** `check ./src`, `check ./std --std-path ./std`, and
     `check ./tests --exclude tests/internal --exclude tests/cli-cases --std-path ./std`
     with a tree-built compiler. Each set keeps its own directory's lines,
     one per site and instantiated type.

   | Category (with aggregates holding it) | `src/` | `std/` | `tests/` |
   | --- | ---: | ---: | ---: |
   | `String` | 1,614 | 210 | 101 |
   | `ArrayList` | 1,303 | 80 | 105 |
   | other collections | 76 | 21 | 6 |
   | `Dyn` | 9 | 6 | 8 |
   | `Box` (today's: V1 step 1's `Rc`) | 63 | 3 | 187 |
   | `Arc` | 0 | 133 | 453 |
   | `ref` objects with owning fields (V5's `Rc`) | 3,049 | 219 | 113 |
   | `ref` objects of plain fields | 436 | 65 | 129 |
   | other | 1 | 1 | 8 |
   | **Copies** | **6,551** | **738** | **1,110** |
   | Not counted: call sites of a parameter the callee stores (estimate) | ~1,000 | | |
   | Not counted: a `match` binding of an owned temporary | 3,314 | 183 | 52 |

   - **By path, in `src/`:** 2,461 returns or block tails, 2,441 field
     stores, 1,064 `y := x` bindings, 432 assignments, 143 captures. The
     remaining 10 (of 6,551) take the audit's smaller paths: element
     stores, `Dyn` coercions and owning-parameter copies.
   - **By source, in `src/`:** 2,689 field reads, 1,710 plain parameters,
     1,229 `match` bindings of a parameter or field, 839 locals used again.
     The remaining 84 are the smaller sources: `for` elements, module-level
     values, `&mut` bindings, closure state, and sites the audit could not
     attribute.
   - **What the sites want.** In a sample of 30 counted `src/` lines, 22
     want a real `.clone()`, 16 of them of an `Rc`-to-be handle (`TypeValue`,
     `AstExpr`, `Environment`, `EvalValue`, `Token`). 4 want a borrow
     (`y := &x`, or a read-only `match` binding), 2 a move by
     `take`/`replace`, 1 a by-value parameter (decision 30), and 1 an
     explicit `Rc` (`ComptimeRef.ArrayRef` in `evaluator/calls/index_trait.yo`
     shares a list on purpose). So about 73% clones, 13% borrows, 10% moves.
   - **The parameters.** A plain parameter that the callee stores
     (`ArrayList.push(value : T)`, `HashMap.insert`) copies inside the callee
     today, once per element type. Once it is by value (decision 30), the
     copy moves to each call site whose argument lives on. `src/` has 4,103
     `.push(`/`.insert(` calls; 7 of a sample of 28 pass a live value, hence
     the ~1,000 estimate. Counting them needs a pass from a callee's stored
     parameter to its call sites (deferred). The 1,710 plain-parameter sites
     above are each a `.clone()` in the callee or a by-value parameter.
   - **The `match` binding of an owned temporary**
     (`match(xs.get(i), .Some(x) => x, …)`) owns its payload, so it is not a
     copy there. 7 of a sample of 11 unwrap an accessor that copies (`get`,
     `last`, a map lookup): decision 20's migration, at the accessor.
   - **`Rc`/`Arc` handles, sizing V2c (decision 17).** Today's `Box` and
     `Arc` copies: 63 in `src/`, 136 in `std/`, 640 in `tests/` (most of
     `tests/`' are handles captured by a spawned closure and used again).
     V5 makes the `ref` objects `Rc` and adds 3,049 in `src/`, 219 in
     `std/`, 113 in `tests/`. Of the 3,485 `ref` copies in `src/`, 1,910 are
     `TypeValue` or `AstExpr` (decision 21's trees) and 791 return a plain
     `ref` parameter unchanged (`return(expr)` across the evaluator).
   - **Field writes through a plain parameter of plain data**, measured
     before decision 30 made them legal: 0 in `src/`, 0 in `std/`, 1 in
     `tests/`.
   - **Precision.** Over: a read after a reassignment still counts (except in
     a loop), a `break` arm is treated as staying in the function, every
     capture counts (decision 22's non-escaping literals borrow; 143 in
     `src/`, 154 in `std/`, 744 in `tests/`). Under: the call sites above;
     destructuring, `Dyn` downcasts and spawn handles, whose dups are
     emitted by codegen, which `check` never reaches; an owning parameter
     stored in a single-expression body (no block end to judge it at). The
     aliasing guard on a field passed to a borrowing parameter is not
     listed, because that argument stays a borrow.
2. **V1 step 1:** rename every `Box` to `Rc`, mechanically. Decision 28's
   `Rc` arm follows as its own PR.
3. **V3, compiler:** move-only values and the general predicate.
   - Generation A landed in #1217. It also brings decision 26 for move-only
     payloads.
   - `Send`/`Sync` with decision 38 E, and the isolated-transfer bound
     (deleted 2026-10-21), landed in Generation A (feat/vbd-send-sync).
   - Local borrows (`y := &place`, last-use live ranges, decision 25's
     re-pointing without the projection step): Generation A on
     feat/vbd-local-borrows (V3, "Local borrows").
   - Still to come: the async rules (§3.13).
4. **V3b:** the parameter conventions (decisions 30, 33 and 34) and the
   capture list (decision 35).
5. **V1 step 2:** the unique `Box`, explicit-copy from its first commit.
   - **V3, std:** the resources become move-only values. Their cells are
     the unique `Box` (§3.4), so this half follows step 2. It is Generation
     B in any case, because it needs a seed that enforces move-only.
6. **Decision 36:** the `Copy` trait (Generation A, then the sweep and
   the flip), so that V2b widens a predicate that is already
   `!(T <: Copy)`.
7. **V2b:** projections, unique buffers, and the explicit-copy kind for
   `String`, the collections and `Dyn`. **V2c:** decision 17 for `Rc`/`Arc`.
   - **The isolated-transfer type is deleted at v0.2.68** (decided
     2026-10-20 for between B11 and B12; pulled forward on 2026-10-21 by the
     maintainer): Part A of `plans/archive/MACRO_AND_ISO_REMOVAL.md`, before
     V2c, decision 46 step 3, decision 43 step 2 and V5. B8 carries its
     replacement probe. That plan's B1 (`for` as a parse-time
     desugar; B2's `for_await` was deleted outright on 2026-10-24, no
     desugar) follows decision 43 step 3, its release is decision
     43's step-2→4 release, and its Part C rides with step 4's Generation B.
8. **V4** (the compiler's trees), then **V5** (remove `ref`/`atomic`).

### V0: decisions — DONE 2026-10-03

### V1: `Rc`, `Box`, `Arc`, auto-dereference, no `Rc` marker trait

**Done (Generation A and its follow-ups):**
- step 0, the `rc` → `ref_count` rename and the prelude `rc` constructor
  (#1186);
- the `Rc` marker trait's deletion, with `Dispose`/`Trace` gated on
  reference types at the impl site until V3 (#1188);
- the `build.AllocatorKind` rename (#1188);
- `Deref` and auto-dereference (#1191);
- `Allocator` in the prelude (#1188, #1207);
- decision 32, Generation A: a method called through an unapplied generic
  type constructor (`Box.clone(b)`, `Pair.first(p)`), its arguments inferred
  from the receiver (#1241).
  - **The rule.** `G.m(x, ...)`, where `G` evaluates to a comptime function
    returning a `Type`, is `G(A, ...).m(x, ...)` when the type of `x`, the
    first argument, is an instantiation `G(A, ...)`. The match is by
    constructor identity (a struct's `constructor_func_id`, an enum's
    registered cfid), so it is never ambiguous: an `Rc(Box(T))` argument is
    an `Rc` instance, not a `Box` one. Generic and trait impls are found as
    for the written form, because the call then proceeds as that form.
    The AST is not rewritten: the receiver node's ExprInfo is overwritten
    with the inferred `G(A, ...)`, so a generic body infers again per
    specialization. A first rewrite of the receiver into a fresh atom
    broke a module-qualified constructor (`m.Pair.first(p)`) in a generic
    body, because the definition-time trial left an atom named `.` behind.
  - **Aliases and partial applications** are constructors of their own
    (identity, not inversion of a comptime function): `IntPair.first(q)`
    for `q : Pair(i32, u8)` is E0613 telling the user that another
    constructor built the argument; `Pair.first(q)` and
    `IntPair(u8).first(q)` work. A labeled receiver
    (`Pair.first(self : p)`) is the first argument too, since labels are
    positional.
  - **Static methods.** (Amended 2026-10-27: A1 of
    `plans/archive/STATIC_ARGUMENT_INFERENCE.md` landed, so this bullet's
    original rule — a method with no `self` has nothing to infer from, and
    `Pair.make(a, b)` is E0613 — is replaced.) A method whose first
    parameter is not `Self` infers the constructor's arguments from every
    argument whose declared parameter type mentions the impl's binders:
    `Pair.make(a, b)` is `Pair(A, B).make(a, b)`, `Rc.new(some_rc)` is
    `Rc(Rc(X))`. A method that takes `Self` first keeps the receiver rule
    above. The type a binding expects of the result still never supplies
    them: "whenever we could be explicit, do explicit", so `ArrayList.new()`
    and `Rc.new(.None)` stay E0613.
    A first argument of another type (`Box.clone(a)` for an `Arc`) is
    E0613 naming its type; a missing method stays E0610, which now names
    the instance (`No method "m" on Box(i32)`, not `on Type`).
  - **`Arc.clone(a)`** is the same E0610 as `Arc(i32).clone(a)` until V2c
    gives `Arc` a `clone` (decision 17). `Rc.clone(w)` is tested on #1232's
    prelude `Rc`.
  - Hook: `_infer_unapplied_ctor_receiver`
    (`src/evaluator/calls/function.yo`), before `_try_find_receiver_method`.
  - Test: `tests/unapplied_constructor_method.test.yo`.
- `arc` gains the `alloc` parameter (2026-10-21,
  `feat/arc-alloc-parameter`). It is std-only, with no codegen and no seed
  gate: the atomic cell constructor already allocates from the thread's
  current scope (`__yo_rc_alloc_scoped`), so `.Some(a)` sets the scope to
  `a` around `Arc(V)(value)` and restores it, through `__yo_scope_set`,
  which moved from `std/allocator.yo` into the prelude's extern block. The
  default path is unchanged. Tests: `tests/arc.test.yo` (placed and
  released into an arena, the scope restored, an explicit allocator winning
  inside another scope, the last handle dropped after a thread read it).
- `rc` gains the `alloc` parameter (2026-10-22,
  `feat/rc-alloc-parameter`), by the same swap: the non-atomic cell
  constructor allocates from the thread's current scope too, so `.Some(a)`
  sets the scope to `a` around `Rc(V)(value)` and restores it. Std-only, no
  codegen, no seed gate; the default path is unchanged. Tests:
  `tests/rc.test.yo` (placed and released into an arena, the scope
  restored, an explicit allocator winning inside another scope, several
  handles released once, `Rc.try_unwrap` freeing a placed cell) and
  `tests/explicit_allocators.test.yo` (a cycle closed through a placed `Rc`
  is collected into the arena).
  - `rc` and `arc` bind their `match` and return the binding instead of
    ending in it. A tail `match` was typed by the declared `Rc(V)`, which is
    unbound for the `rc` that `dyn(...)` synthesizes around a closure
    capturing a generic function's `Impl(Fn)` parameter. The v0.2.68 seed
    could not build the compiler (`analyze_await_points` has that closure),
    and `arc` had failed the same way for user code since #1519
    (`issues/fixed/2026-10-22-a-dyn-closure-in-a-generic-fn-boxes-through-a-cell-typed-by-the-unbound-return.md`;
    tests in `tests/rc.test.yo` and `tests/arc.test.yo`). The evaluator gap
    behind it is open as
    `issues/2026-10-23-a-generic-constructors-specialization-keeps-its-declared-return-for-a-capture-struct-argument.md`.

**Remaining, Generation A:**
- **The exclusivity assert moves to the write-through-`Rc` site** (§3.10).
  Tests: a closure and an async fn that mutate a captured
  `Rc(ArrayList(T))` while a `for` borrows it panic deterministically.
  Today they do not.
- **Diagnostics:** E0406/E0610 learn "`w` is a `Box(P)`; its payload `P`
  has no field `x` either" when auto-deref also misses.

**Decision 32, Generation B: the wrapper/payload name clash is an error,**
in `evaluate_property_access` and `_try_find_receiver_method`. It waits for
a `SEED_VERSION` carrying Generation A, because the sweep rewrites `src/`,
`std/` and tests to `Box.clone(w)`, which the seed compiles
(`plans/backlog/SEED_VERSION_AUTOMATION.md`).
- Tests: the clash error with both suggested spellings, and forwarding of
  unclashed names unchanged.
- **Sites, measured 2026-10-05:** two source sites.
  - Measured with a temporary probe in `_try_find_receiver_method`
    (`YO_AUDIT_D32`, not committed): an instance call whose receiver
    (pointer-stripped) has the method AND whose `deref_target_type`
    payload has it too, printed per call and deduplicated on
    `module:row:col`. Run with the tree-built compiler over
    `check ./src` (278/278 files), `check ./std` (178/178) and
    `check ./tests --exclude tests/internal --exclude tests/cli-cases`
    (563/633 files pass `check` standalone; the rest are negative
    fixtures). It sees only bodies `check` evaluates: a generic body only
    at the instantiations something reaches.
  - **`clone`:** `src/` 0, `std/` 0, tests 2:
    `tests/deref_auto.test.yo:63` (the test that pins "the wrapper's own
    members win") and `tests/rc_cell.test.yo:129`. The probe ran on the
    tree just before #1232 landed; #1232's diff adds that one `.clone()`
    on a wrapper (read from the diff, not probed). Six more evaluations
    are `derive(T, Clone)` bodies cloning a `Box` field
    (`auto-generated://`): the derive rule, not a call site, has to spell
    `Box.clone(self.f)`.
  - **Other names:** `id` at `tests/impl.test.yo:19` (`value.id()` with
    `T := Box(i32)`) and `hash` at `std/collections/hash_map.yo:233`
    (`key.hash(h)` with `K := Box(i32)`, reached from a test). Both are
    trait-bound calls on a type parameter: the error must fire only where
    the receiver's type is written as a wrapper, never at an instantiation
    of a `T <: Trait` call.
  - Box handles copy implicitly until V2c, so `.clone()` on one is rare
    today; V2c's `Rc.clone(w)` sites (decision 17) are the sweep's bulk.
- **Generation B as built (2026-10-08, #1268).**
  - **The code is E0616**, the existing "a method name has two readings"
    code (two traits' `get`), widened in the registry. Its message names
    both spellings, `Rc.clone(w)` and `w.*.clone(...)`.
  - **`yo fix` applies `Rc.clone(w)`.** That is the meaning the call had
    when the wrapper's member won, so the repair changes no behavior. It is
    offered when the receiver is a plain identifier and the source reads
    `w.m(` on one row; otherwise the message alone names both spellings.
  - **Both hooks.** A method on both sides is caught in
    `_reject_wrapper_payload_clash` (`calls/function.yo`), on the resolved
    hit. A wrapper method against a payload FIELD is caught in callee
    position in `evaluate_property_access`. The payload side searches its
    own auto-dereference chain (`Rc(Arc(T))` reaches `T`).
  - **Trait-bound calls are exempt.** The check is off while a generic
    function or impl is specialized, the same gate as `match`'s GADT
    exactness. **Gap:** this also exempts a generic body that writes
    `w : Rc(T)`. The specialized body cannot tell a written wrapper from a
    substituted one
    (`issues/retired/the-wrapper-payload-clash-is-not-reported-inside-a-generic-body.md`, S3).
  - **`derive(T, Clone)`** spells a `Deref` field's clone
    `(typeof(self.f) <: Clone).clone(&self.f)` (struct fields and enum
    variant fields), so the six derive-generated sites need no user edit.
  - **Sites rewritten:** `tests/deref_auto.test.yo` (the "own members win"
    test became the clash test) and `tests/rc_cell.test.yo`; `src/` and
    `std/` had none.

**Step 1: rename every `Box(` to `Rc(` and `box(` to `rc(`** in `src/`,
`std/`, `tests/`, docs and skills.
- It is mechanical; the gates stay green because nothing changes
  semantically.
- `Rc(V)` is today's `Box` definition and impls, renamed.
- **It is seed-gated** (found 2026-10-05). The compiler recognises the
  shared cell by NAME, and the seed (v0.2.52) has the same hard-coding. The
  seed compiles `src/` against the tree's `std/`, so if std renamed `Box` to
  `Rc` first, a seed-built stage-1 would misread every `Rc` cell at these
  sites:

  | Site | What keyed off the name |
  | --- | --- |
  | `src/evaluator/calls/comptime_fn.yo` (the instance-name stamp) | only a call of `Box` (or `Arc`) names its result `Box(T)`; every other check below reads that name |
  | `src/types/guards.yo` `is_box_type` | `name.starts_with("Box(")`: patterns through the payload (`pattern.yo`, `pattern_compile.yo`), RC and downcast codegen |
  | `src/types/guards.yo` `is_boxed_type` | the same prefix: the boxed-`dyn` vtable path and `downcast` |
  | `src/evaluator/values/dyn.yo` | `dyn(box(<closure>))` recognised by the callee `box`; the auto-box of a non-object payload synthesizes `Box`/`box` |
  | `src/verifier/vc.yo` | the "Box payload pattern" outside-the-subset message |
  | `src/evaluator/values/impl.yo`, `src/diagnostics_registry.yo` (E0406, E0610) | diagnostics naming the `Deref` types |

  Not name-keyed, so already correct for `Rc`: `Deref` and auto-deref (the
  trait's key, #1191), `ref_count`, the pattern shapes (`box_inner_type`,
  `_box_shaped`: a single `*` field), and the type-identity rule
  (`compatibility.yo`: different constructor ids are different types).
- **Generation A — done** (#1232). The compiler knows both
  names: every check above reads one list, `shared_cell_names_at`
  (`src/types/guards.yo`), with the canonical spelling first
  (`shared_cell_canonical_names`, what `dyn(v)` synthesizes). The canonical
  spelling stays `Box`/`box`, because the std a seed-built compiler reads
  defines `Box` under every seed. The prelude gained `Rc(V)`, a second
  definition with `Box`'s impls (`Hash`, `Eq`, `Clone`, `Default`, `Deref`,
  and the isolation trait deleted on 2026-10-21), and `rc(v)` now returns `Rc(V)`. The seed lowers that
  much, because nothing in `std/` or `src/` constructs or matches an `Rc`.
  So in Generation A, `Rc` and `Box` are two types, and assigning one to the
  other is a type error. `tests/rc_cell.test.yo` covers `Rc` everywhere
  `Box` works: patterns through the payload, `dyn(rc(v))` and its
  `downcast`, a cell type built by a comptime function, auto-deref, and
  `ref_count`/`Clone`/`Eq`/`Hash`/`Default`. On the v0.2.52 seed it fails
  to compile (E0609 on the first pattern through an `Rc`).
- **Generation B** comes after a release whose seed carries Generation A.
  It is the mechanical rename: about 215 + 16 + 633 `Box(` and 91 + 8 + 170
  `box(` sites in `src/`/`std/`/`tests/`, plus about 85 + 101 in `docs/` and
  9 + 8 in skills, and the diagnostics and help texts that suggest "`Box`"
  as a reference type (`evaluator/utils.yo`, `calls/iso.yo`,
  `types/enum.yo`, `types/struct.yo`). **Amended 2026-10-07: two parts,
  one seed apart.** The seed compiles `src/` against the tree's `std/`, and
  the v0.2.54 seed's canonical cell is still `box`: every
  `dyn(<non-object>)` it lowers synthesizes a `box(...)` that must resolve
  in the tree's prelude.
  - **Part 1 (#1267):** the rename (1,173 sites in 141 `.yo`
    files, plus docs and skills); `Rc`/`rc` canonical in
    `shared_cell_canonical_names`, with `Box` as the list's second row; the
    prelude `Box`/`box` kept as the legacy spelling for the seed.
  - **Part 2 (once `SEED_VERSION` carries part 1):** delete `Box` and `box`
    from the prelude and the list's second row, so the list holds `Rc` alone.

  V1 step 2 then reintroduces `Box` as the unique cell, a separate type
  that is not on the list.

**Step 2: the unique `Box`** (after V3 and decision 25).
- **The type.** `Box(V)` is a uniquely owned cell with no count, a deep
  `Clone`, `Eq`/`Hash`/`Default` by payload, and `box(v, alloc)`. It is
  explicit-copy from its first commit, and decision 26's consuming match
  applies to its payloads.
- **Open requirement (2026-10-09, std/arena kept after review): the free
  route.** Every free routes through the owner prefix (§3.11), which today
  lives in the RC header or a container's capacity word. A headerless unique
  `Box` built with `box(v, alloc : .Some(a))` has neither, so this step must
  say how its drop finds `a`: a prefix on every `Box` cell, or one only on
  explicitly placed ones with a bit that says so.
- **Sites that move back to `Box`** (recursion and size only):
  - `Option(Box(Self))`: `is_owning_the_same_rc_value_as` on `Variable`,
    `CapturedVariable`, `SuspensionCapturedVariable` and
    `EffectCapturedVariable`;
  - `Option(Box(Token))`: `consumed_at_token`;
  - `Box(FuncMeta)`;
  - `ArrayList(Box(Self))` in `src/doc/model.yo`;
  - the verifier's local cells (`src/verifier/vc.yo`).

  `Box(FuncValData)` stays `Rc`, because `strip_proved_ensures_asserts`
  (`src/evaluator/builtins/contracts.yo`) writes the body through it.
- **Non-last-use copies.** These copy the fields above where the source is
  used again: `src/env.yo`, `evaluator/exprs/assignment.yo`,
  `evaluator/builtins/va_start.yo`, `codegen/exprs/async.yo`, and
  `evaluator/types/synthesizer.yo`. Each gets a `.clone()` or a move. The
  hop loop in `evaluator/exprs/runtime.yo` gets a re-pointed borrow.
- **Tests.** Today's `Box` tests that assert sharing stay on `Rc`.
  `tests/rc.test.yo` gains the unique-`Box` cases: an independent copy by
  `.clone()`, a tree copied and edited on one side, and E0901 on an
  implicit copy.
- **Exit:** auto-deref tests (field, method, nested wrapper, wrapper-member
  precedence, place write through `Rc`, D3 through `Arc`). `alloc :
  .Some(a)` places the cell in `a`, read back with `Allocator.owner_of`.
  An explicit `clone()` of an arena `Box` stays in the arena.
- **As built, Generation A (2026-10-12, `feat/vbd-v1-step2-box`).**
  - **The type is plain std Yo.** `Box :: (fn(comptime(V) : Type) ->
    comptime(Type))(newtype(_cell : *V))` in the prelude, so a `Box` is one
    pointer in C. Its impls: `Dispose` (drop the payload, free the cell),
    `Clone` where `T <: Clone` (a new cell placed where the source lives,
    decision 12), `Eq`/`Hash`/`Default` by payload, `Deref(Target : T)`,
    `Send`/`Sync` bounded on `T` (a raw field derives neither; `Acyclic`
    derives from the pointee), and `Box.allocator(b)`. Being a `Dispose`
    value, it is move-only to the move checker, so every copy point moves it
    and a non-last-use copy is E0901; with a `Clone` payload it is
    explicit-copy, and the E0901 note names `Box.clone(b)`. `Box(T)` lacks
    `Clone` exactly when `T` does, which is "move-only iff `T` is" under
    decision 36. `b.clone()` is decision 32's E0616 (the payload may have a
    `clone`), so the copy is spelled `Box.clone(b)`.
  - **The free route: a prefix on every `Box` cell.** Each cell is a 16-byte
    owner prefix `{ctx, vtable}` followed by the payload. `box(v, alloc :
    .Some(a))` stamps `a`; the default stamps the current `with_allocator`
    scope, which is `{_, .None}` with no scope (codegen's convention for the
    global allocator). The drop disposes the payload and frees the block
    through the prefix: `vtable.free(ctx, block)`, or `__yo_free(block)` for a
    `.None` vtable. A placed cell's prefix is byte-for-byte an
    `Allocator.alloc` block's, so `Allocator.owner_of(addr_of(b.*))` reads `a`
    back.
    - **Why.** A headerless one-pointer `Box` has two places for "this cell
      was placed": the pointer's low bits or the block. A pointer tag puts a
      mask on every dereference in every emitter (CTFE, codegen field access,
      patterns, the GC walk, `addr_of`), which is neither strict nor cheap. A
      prefix only on placed cells still needs a bit somewhere, and there is
      none. A prefix on every cell needs no bit, reuses the existing layout
      and `Allocator.owner_of`, and costs 16 bytes per cell, no more than the
      RC header the sites that move back to `Box` carry today as `Rc`.
      Rejected: pointer tagging, and a prefix only on placed cells.
  - **One compiler predicate**, `unique_box_payload_type`
    (`src/types/guards.yo`): a newtype with one pointer field `_cell` whose
    name the comptime-fn call stamps `Box(V)` (`comptime_fn.yo`; a prelude
    name cannot be shadowed). It is not on `shared_cell_names_at`. Its
    readers:
    - `b.*` is the payload place, in safe code (`property_access.yo`;
      codegen emits `(*b)`); auto-dereference needed nothing more;
    - patterns look through it (`Pattern.ThroughBox`). A consuming match keeps
      the box to the arm's end and binds the payload's parts as borrows, as
      through an `Rc`. Moving a part out of a box is not offered;
    - the cycle collector and `^`'s uniqueness walk trace the payload in place
      (`__yo_traverse_box_<C>`, a function because `Option(Box(Self))`
      recurses), and `_type_refs_back_to_cyclic` and
      `type_reaches_non_atomic_cell` see through it, so an `Rc` cycle closed
      through `Box` payloads is collected and `^` rejects an `Rc` aliased
      from inside a `Box`;
    - `Option(Box(T))` keeps the NULL niche (its drop tests NULL around the
      box's dispose);
    - a `Box` in a safe file's parameter type is not a raw view (it carries
      what its payload carries);
    - `ref_count(b)` is an error.
  - **Fixed on the way.** A value type's generated `___dispose` called
    `self.dispose()`, which is decision 32's E0616 for a `Deref` wrapper whose
    payload has a `dispose`; it now calls `(Self <: Dispose).dispose(self)`.
    Aliasing Stage 0 gave a projection of a move-only value lent to a callee
    with no summary (a recursive call) a "+1" that was a bit copy, disposed
    after the call (S1, also through `Rc`;
    `issues/fixed/a-borrowed-projection-of-a-move-only-value-is-disposed-twice.md`;
    the doc records what the fix trades and the §3.10 residual).
    `derive(T, Hash)` on a type with an `Rc` or `Box` field was E0616. It now
    hashes a `Deref` field through `(type_of(self.f) <: Hash).hash(...)`, as
    `derive(T, Clone)` already did (S2,
    `issues/fixed/derive-hash-on-a-type-with-an-rc-field-is-e0616.md`).
    `Rc`'s `Clone` took the trait's `&mut Self` while `Box`'s takes `&Self`.
    Both now take `&Self`, so a hand-written `Clone` on `&Self` can clone its
    `Box`/`Rc` fields, and the derive lends `&self.f`.
  - **Filed, open:** a `HashMap` of a move-only key or value does not compile
    (`issues/fixed/a-hashmap-of-a-move-only-key-or-value-does-not-compile.md`;
    fixed 2026-10-16: the collections' probes compare in place and move slots
    bitwise, so `HashMap(Box(K), V)` works); a plain-data field
    write through any `&T` was accepted and lost, now E0908 (2026-10-17,
    `issues/fixed/a-field-write-through-a-shared-borrow-parameter-is-accepted-and-lost.md`).
  - **Tests:** `tests/rc.test.yo` (the unique-`Box` section: payload place,
    deep clone, a tree cloned and edited on one side, E0901 on an implicit
    copy, one drop, the `Clone`/`Copy`/`Send` derivations, `Eq`/`Hash`/
    `Default`, the niche, `alloc` and an arena clone, a by-value consuming
    match through a `Box` scrutinee and through a `Box` field with exact
    dispose counts, `derive(T, Clone, Eq, Hash)` over a `Box` field),
    `tests/deref_auto.test.yo`
    (field, method, place write through `Box`, `&Box`/`&mut Box` parameters,
    nested `Rc(Box(T))`/`Box(Rc(T))`/`Box(Box(T))`, the E0616 clash, the
    miss message, `derive(T, Hash)` through an `Rc` field),
    `tests/cycle_collector.test.yo`, `tests/iso.test.yo` (deleted 2026-10-21
    with the type it tested).
- **Generation B, seed-gated: the site moves and the non-last-use copies.**
  The v0.2.59 seed compiles `src/` against the tree's `std/`, and it rejects
  `b.*` on the new `Box` (E0406, measured 2026-10-12: `yo check --std-path
  ./std` on a file reading `c.*.n` for `c := box(P(n : 1))`). Every listed
  site reads its cell through `.*`, auto-dereference or a pattern, so the
  moves back to `Box` and their `.clone()`/move fixes wait for a
  `SEED_VERSION` carrying Generation A
  (`plans/backlog/SEED_VERSION_AUTOMATION.md`).
- **As built, Generation B (2026-10-14, `feat/vbd-v1-step2-box-genb`,
  on the v0.2.61 seed).** Each listed site was re-read against "one owner,
  and the cell exists for recursion or size":
  - **The verifier's local cells are the unique `Box`** (`chain`,
    `guard_cell`, `phi_cell`, `acc_cell` in `src/verifier/vc.yo`): one
    owner each, no closure captures them, and the `VcTerm` payload is a
    handle (`Rc(VcTermNode)` since decision 21's 2026-10-18 amendment), so
    `cell.*` reads stay implicit copies.
  - **The owner chains and `consumed_at_token` drop the cell.**
    `Variable`, `CapturedVariable`, `SuspensionCapturedVariable`,
    `EffectCapturedVariable` and `Token` are `ref(struct(...))` types, so
    their values are already shared handles: `Option(Self)` and
    `Option(Token)` are one pointer and need neither recursion help nor a
    size cell. The site list was written when they were value structs.
    A `Box` around a handle would allocate a 16-byte-prefixed cell per
    link, and with no `Clone` on a `ref` type it would make the copy points
    (`env.yo`, `assignment.yo`, `va_start.yo`, `codegen/exprs/async.yo`,
    `synthesizer.yo`) E0901 with no fix. So the "non-last-use copies" stay
    plain copies, and the hop loop in `evaluator/exprs/runtime.yo` walks
    handles. The change is 68 type spellings and 65 `.*` reads in 28 files.
  - **`Rc(FuncMeta)` stays `Rc`.** `TypeValue.Func` shares one meta across
    every type rebuilt from it: `substitute` (`src/types/substitution.yo`)
    reuses `__fm1` for each substituted function type, and about ten
    construction sites copy a `meta` from another `Func`. A unique `Box`
    would deep-copy six `ArrayList`s at each of them. Reasoned from the
    sharing, not measured.
  - **`ArrayList(Rc(Self))` in `src/doc/model.yo` stays `Rc` for now.**
    `ArrayList(Box(T)).get` copies a move-only element out of the buffer,
    E0901 inside `std/collections/array_list.yo` (measured with the v0.2.61
    seed on a two-level `Box` tree); `for(&xs, …)` copies the same way. It
    moves with V2b's non-copying access, as `HashMap(Box(K), V)` does.
  - **Measured** (Mac Mini M4, the tree-built compilers, min of 3 runs
    under the shared lock): `check ./src` 185.8 s / 1,203 MB max RSS at
    a89b8356c, 184.8 s / 1,189 MB with this change (−0.5 % time, noise;
    −14 MB RSS). Self-emit C (`compile src/main.yo --optimize 2
    --emit-c`): 138,521,141 → 138,309,119 bytes (−0.15 %), 1,752,977 →
    1,751,840 lines. The fixpoint holds, and `yo verify ./tests/spec`
    prints the same outcomes as the base compiler.

### V3: move-only, `Dispose`, resources

**Compiler, Generation A, landed in #1217:**
- **The marker, derived on demand.** `type_is_move_only`
  (`src/types/utils.yo`) holds for a value `struct`/`enum`/`newtype` covered
  by a `Dispose` or `MoveOnly` impl. It also holds for a value aggregate with
  a move-only component (field, payload, tuple or array element, closure
  capture). A reference type is never move-only and is not looked into.
  - Impls are matched per instantiation (`nominal_declares_move_only`,
    `src/evaluator/values/impl.yo`, memoized per `type_key`).
  - A pending impl naming either trait is forced the first time its type is
    asked about (`force_pending_move_only_impls`), so it may follow the
    type's first use.
  - `Type.impls(T, MoveOnly)` answers from the same walk.
  - `impl(T, !(MoveOnly))` is rejected.
  - `type_contains_rc_type` is true for a move-only type, which gives it
    owning temps, drops and joins. std containers drop and dispose their
    elements through `Type.contains_rc_type`.
- **One predicate, `type_requires_explicit_copy`.** The move points,
  use-after-move, flow joins, no partial moves and capture moves key on
  it, and only cloning and the `Dispose` rule key on `MoveOnly`. Today it
  equals `type_is_move_only`, and decision 16's explicit-copy kind widens
  that one function.
- **Move points.** `set_expr_as_needs_to_call_dup` routes such an operand
  through `transfer_explicit_copy_value` (`src/evaluator/utils.yo`): `:=`,
  `=`, a `sink` argument, field and element stores, constructor and literal
  arguments, returns, escaping captures.
  - An owning temp transfers, and an owning local is consumed.
  - A copy out of a borrow, a `&mut` or module-level binding, a field
    (no partial moves), an element or a dereference is E0901. The note names
    why the type is move-only.
  - E0907 applies unchanged.
  - A generic body that copies is E0901 at the user's instantiation, e.g.
    `ArrayList(Fd).get`, and `push`, which still borrows `value`.
- **Reads.** A read of a consumed user-named variable is E0901 for every
  type, raised through the flow-violation channel so a closure or `io.async`
  body re-raises it. A move the dup/drop pair optimizer makes is not a read
  after a move. This fixes
  `issues/fixed/a-reference-value-read-after-a-sink-move-reads-freed-memory.md`
  (S1: a `ref` value read after a `sink` move read freed memory). Measured:
  `check ./src` 0 errors, 308 of 309 test files, the 309th changed.
- **`Dispose`.**
  - On a value type, `Dispose` implies `MoveOnly`, so the old "error naming
    the copyable field" has no referent.
  - `MoveOnly` is accepted on value nominal types only, and `Trace` stays
    reference-only (`receiver_kind_trait_violation_msg`,
    `src/evaluator/trait_checking.yo`).
  - Staged: `Dispose` on a reference type stays allowed. In the PR that
    converts std's and the tests' last reference-type `Dispose`, delete
    that arm.
  - std may add a value-type `Dispose`/`MoveOnly` only once `SEED_VERSION`
    carries this compiler (Generation B).
- **Codegen.**
  - A move-only value's drop calls its `___dispose` first (a synthesized
    `self.dispose()`, `_synthesize_and_register_value_dispose`), then drops
    its fields.
  - No dup is ever built for one, so a move into a field is a real
    consumption.
- **Decision 22, partly.**
  - An escaping closure moves a move-only capture in.
  - A closure literal passed straight to a borrowing parameter borrows its
    captures when one requires an explicit copy: no dup, no move
    (`note_borrowing_argument`, `closure_literal_is_borrowed`).
  - Borrowing for closures with only copyable captures is its own measured
    step.
- **`sink(x)`** (decision 15; decision 30 keeps it). Printing, messages,
  the registry and DESIGN say `sink`.
- **Known limits.**
  - The old value of `x = y` was disposed at block end; since V3b's storing
    step an explicit-copy old value is dropped at the assignment
    (`issues/fixed/the-old-value-of-an-assignment-to-a-move-only-variable-is-disposed-at-the-end-of-the-block.md`).
  - The `Box(_MoFd)` assertion in `tests/move_only.test.yo` flips with the
    value `Box`.
**Compiler, remaining** (none of it is in #1217):
- **Async (§3.13):**
  - `MoveOnly` on state machines and `IoFuture`, and consuming
    `io.await`/`io.spawn` that move the result out (A1) — landed, see A1's
    "As built";
  - second-class borrowing futures (A2);
  - scoped children for `timeout`/`select` (A4);
  - the bundle rule (A6);
  - a re-check of `__yo_started_child` — done with A1: deleted.
- **`Send`/`Sync` (§3.8) and decision 38 E, Generation A — landed
  (feat/vbd-send-sync).**
  - **The derivation.** `Sync` is today's `Send` derivation: plain data,
    atomic cells and values composed of them (`_all_fields_implement_sync`,
    `src/evaluator/types/utils.yo`, and the step-4b re-derivation in
    `trait_checking.yo`). `Send` needs every component `Send` and no
    non-atomic cell. An atomic object is `Send` and `Sync` iff its fields are
    `Sync`, and `enforce_atomic_object_send` now asks `Sync`.
  - **Raw pointers** are neither. The prelude's blanket
    `impl(generic(T), where(T <: Send), *(T), Send())` is deleted. A type
    holding one opts in under the pragma with `impl(T, Send())` /
    `impl(T, Sync())`, which the manual-impl gate now requires for `Sync`
    too. std opts in `Channel`, `Mutex` (`Sync` for `T <: Send`), `Waker`,
    `ImmString`, `std/imm`'s `Vec`, `MapBranch`, `MapCollision` and `thread`'s
    `_BlockingOwner` (the blocking-bracket loop pointer `spawn_blocking`'s
    worker carries,
    `issues/fixed/spawn-blockings-worker-closure-captures-a-raw-loop-pointer-and-is-never-send.md`).
    The atomic-object
    field check is skipped in a pragma'd file, because the opt-in registers
    after the type; skipping it makes nothing `Sync`.
  - **`Io` and `JoinHandle`** add `!(Sync())` beside `!(Send())`.
  - **`Dyn(Trait)`** is either only through an explicit bound
    (`_thread_marker_named_in`, `values/dyn.yo`). `dyn(v)` into
    `Dyn(Trait, Send)` checks `v` for `Send`, and for `Sync` as well until
    V2b, because a `Dyn`'s copies share its payload today. A `Sync` Dyn is
    boxed atomically and its vtable methods get D1's walk.
  - **Closures.** `Sync` is structural over the captures
    (`record_closure_capture_verdicts`, `function_value_marker`). A closure
    literal that borrows its captures (`closure_literal_is_borrowed`) is never
    `Send`. That closed an S1 bug: a `Dispose` capture sent through
    `Thread.spawn` or `spawn(pool, …)` was disposed twice
    (`issues/fixed/a-move-only-capture-sent-to-another-thread-is-disposed-twice.md`).
    A move-only value now MOVES into the thread: the spawn externs take the
    closure `sink(cb)` (so each relaying literal
    escapes and moves its `cb` capture in — a `sink` closure parameter shadowed by a specialized body's
    non-owning re-bind gives its reference up to the capture,
    `move_captured_explicit_copy_variable`), and the parallelism lowering's
    heap copy INHERITS the call-site struct's references — no dup — with the
    spawn wrapper the single releaser, disposing the move-only content it
    owns (`issues/fixed/a-move-only-value-cannot-be-moved-into-thread-spawn.md`).
    `&mut` captures arrive with decision 35's capture list; that work must
    make a `&mut` capture never `Sync`, and a `&` capture `Sync` iff its
    type is.
  - **D1 covers `Sync` slots.** The reach walk runs for an
    `Impl(Fn, Sync)` slot and a `Dyn(Trait, Sync)` too, and D1's global must
    be `Sync` (`_GrCtx`, `mutation_summary.yo`).
  - **Tests:** `tests/send_sync.test.yo` and the pragma'd
    `tests/send_sync_raw_pointer.test.yo`: `Channel(Rc(i32))` is E0602, a
    raw-pointer struct is `!Send` and cannot cross `Thread.spawn` unless it
    opts in, a `Dyn` without `Send` cannot cross `Thread.spawn`, a closure
    with a `&` capture of an `Rc` is `!Sync`, and a value struct moves
    through a `Channel` between threads. `send_sync` joined the TSan thread
    corpus.
  - **Deviation from this section's first test list.** `Channel(String)` and
    `Channel(ArrayList(T))` cannot move yet. Until V2b their buffer is a
    shared, non-atomically counted cell, so a copy left on the sending
    thread races on its count. The tests assert they are not `Send`, and V2b
    flips them with no compiler change. The TSan move test runs on a value
    struct instead.
  - **Generation B** (`plans/backlog/SEED_VERSION_AUTOMATION.md`): `Arc`
    and `arc` take `T <: (Send, Sync)` (§3.8, as amended 2026-10-07),
    `RwLock` takes `T <: (Send, Sync)`, the
    `std/imm` element bounds become `Sync`, and the explicit `Arc(T)` `Send`
    impl goes. `Mutex`, `Channel` and `Thread.spawn` keep `Send`. The seed
    does not derive `Sync`, so no std bound may name it before then.
  - **Generation B as built (2026-10-08, #1268).**
    - `Arc` and `arc` take `T <: (Send, Sync, Acyclic)`. `Sync` because
      every handle reads the payload from its own thread; `Send` because the
      last handle may be dropped on any thread and the payload's `Dispose`
      runs there; `Acyclic` because an `Arc` cycle is never collected.
    - `Arc(T)`'s own `Send` and `Sync` stay EXPLICIT impls under the same
      bound. The plan said derivation would answer them, but the
      atomic-object derivation asks the payload TYPE for `Sync`, and an
      `Impl(Fn(...))` payload is `Sync` only by value (its captures). With
      the impl deleted, `Arc(Impl(Fn() -> unit))` stopped being `Send`
      (`tests/parallelism_soundness.test.yo`).
    - `RwLock(T)` takes `T <: (Send, Sync, Acyclic)` (concurrent read
      guards). Every `std/imm` element, key and value bound (`List`, `Vec`,
      `Map`, `Set`, `SortedMap`, `SortedSet`) gained `Sync`: their nodes are
      shared by every version and released on any thread.
    - Unchanged: `Mutex(T)` and `Channel`/`Sender`/`Receiver` keep
      `T <: (Send, Acyclic)`; `Thread`/`Thread.spawn`/`ThreadPool`/`spawn`
      keep `Impl(Fn, Send)` and a `T <: Send` result.
    - `String` and `ArrayList` stay neither `Send` nor `Sync` until V2b, so
      `Channel(String)` still waits for V2b.
    - **Tests** (`tests/send_sync.test.yo`): a `Send`-but-not-`Sync` type
      (plain data with `impl(T, !(Sync()))`) is rejected by `arc`, `RwLock`
      and `std/imm`'s `Vec`, and accepted by `Mutex` and `Channel`.
- **The isolated-transfer bound widened to "reaches a non-atomic cell" —
  landed (feat/vbd-send-sync); deleted with the type on 2026-10-21
  (`plans/archive/MACRO_AND_ISO_REMOVAL.md` Part A).** That bound was
  `type_reaches_non_atomic_cell` (`src/types/utils.yo`), which stays: it is
  `Send`'s field-level refusal, and `Box` tracing and the `Acyclic` derivation
  read it.
- **Local borrows:** `y := &place`, last-use live ranges, decision 18's
  place-based exclusivity, and decision 25's re-pointing (without the
  projection step).
  - **Generation A, as landed** (feat/vbd-local-borrows). The compiler
    enforces it for every local borrow, `&` and `&mut` alike; no
    `src/` or `std/` code uses a local borrow (the prelude's borrowed `for`
    binds a pointer-dereference place, which the model leaves out).
    - **Where it lives.** `src/evaluator/utils.yo`, "Local borrows": a
      `LocalBorrowInfo` per binding in scope (`g_local_borrows`, truncated
      when its block ends), places as (root, field steps), and the hooks:
      the identifier and `.` evaluators (reads; a `.` chain reports its
      outermost place), assignment targets, the `&mut` arguments and
      receivers the callee's mutation mask says it writes (`d3_check_pending`),
      moves (`set_expr_as_consumed`), and a `&mut` binding (an exclusive
      access). A conflict is E0911 (`E_LOCAL_BORROW_CONFLICT`); a write
      through a `&` borrow is E0908.
    - **The function boundary (decision 18 rule 1, decision 38 A).** A
      local borrow never crosses the function boundary:
      `return(<a place rooted at the borrow>)` and a body whose result
      expression is one (a block tail that yields it, including a nested
      block the body's result ends in) are **E0912**
      (`E_LOCAL_BORROW_ESCAPES`); reading the value out into an owned local
      first (`v := y;` … `v`) is the way out. A call or index on the place
      (`y.len()`, `xs(i)`) and an operation on the borrow are fine: their
      result is the callee's, not the place. The rejection covers
      `&` and `&mut` local borrows alike; `&mut` **parameters** are a
      different mechanism and still return the pointee copy until V3b's
      plain parameters become borrows. A `cond`/`match` arm whose block
      yields a borrow as the body's result is not yet caught (it is the
      same escape shape; the arms flow through the cond/match evaluators,
      which do not carry the chain identity) — it joins the rule with
      decision 38 A's closure work, the closure analogue being E0909 there
      (`feat/vbd-capture-lists`' `E_BORROW_ESCAPES`).
      `issues/fixed/a-local-borrow-crossed-the-function-boundary-in-a-return-or-a-body-tail.md`
      records the bug (both shapes were accepted, returning the pointee
      copy) and the fix.
    - **Error codes.** The local-borrow rules take **E0911/E0912**; the
      closure branch (`feat/vbd-capture-lists`) keeps **E0909/E0910** for
      `E_BORROW_ESCAPES`/`E_BORROW_CONFLICT`, so both branches merge without
      a collision.
    - **Live ranges.** A binding's block hands it the statements after it
      (`local_borrow_set_lookahead`). The range ends at the innermost
      statement holding the last mention that is not a block or a branch arm:
      a whole loop (so the back edge keeps it live), a whole call (so an
      argument stays borrowed for the call). An access in a later arm of the
      same `cond`/`match` is after the range. This is syntactic and
      conservative: a use that only an earlier arm reaches still extends the
      range over a later arm's access.
    - **Places.** The steps stop at the first step into a reference cell
      (`ref` objects, `Rc`, `Arc`, `Dyn`: the cell is the unit), at an
      index, a dereference, or a member that is not a value-aggregate field.
      A unique `Box`'s deref is a value step, not a stop: one slot owns its
      payload (VERDICTS-24).
      Two places overlap when one is a prefix of the other; roots are
      identified by name and declaration token (a branch reassignment mints a
      new variable id).
    - **Rule 3** fires at a runtime call in a module-level borrow's range
      (not at a compile-time-evaluated call or a scalar operator); **rule 4**
      at an `io.await`/`.await` in the range of a borrow whose declaration or
      a re-point crossed a cell or a module-level root.
    - **Decision 38 A** as it applies to local borrows: a borrow of a borrow
      extends its parents' ranges to its own (transitive freeze), and a
      re-point is E0911 while a borrow derived from the re-pointed one is
      live. Closures cannot capture a local borrow today (the existing
      rejection), and borrowing futures are A2's, so the capture and future
      halves of 38 A have nothing to act on yet; they land with decision 35's
      capture lists and A2.
    - **Re-points** (`cur = &place`, `cur = &mut place`, keeping the
      declared mode):
      the place is a field chain rooted at `cur` or at a
      `match` binding over `cur` (`local_borrow_note_pattern_binding`). A
      borrowed-scrutinee binding is a place binding (VERDICTS-13 §14), so a
      re-point through it may cross a unique `Box` (a value step) or a cell;
      a by-value scrutinee's binding is a copy, so a re-point through one
      must step into a cell (VERDICTS-24). The declared place stays in
      the frozen set, and so does the binding a re-point went through.
    - **The step pin.** When the block re-points the borrow, the binding gets
      a hidden owning local (`record_local_borrow_step_pin`), declared null
      beside it. Each step through a cell takes the new cell (+1) before it
      releases the old one, and the ordinary scope-end drop releases the last
      one on every exit (`break`, `return`, `unwind`, the async abort path).
      The step pin is released at the borrow's scope end, not at its last use.
  - **Deferred.**
    - **The run-time flag** (decision 18 rule 3's "keeps the run-time flag
      on that cell", and decision 25's "flags it"): the cell header has one
      `borrow_count`, which cannot express decision 28's shared and exclusive
      marks, and a flag released at scope end would make a statically legal
      access after the last use panic. Both land with decision 28's `Rc` arm,
      which brings the marks, the write-site assert and last-use release.
      Until then a conflict through two handles of one cell is not caught.
    - **The projection step** of "reached from `cur`", with V2b.
  - **Generation B** has nothing to flip: `std/` and `src/` may use
    `y := &place` and re-points once `SEED_VERSION` carries this
    (`plans/backlog/SEED_VERSION_AUTOMATION.md`).

**std** (over `ref(struct)` still; Generation A for the type shapes,
Generation B for methods that need the seed to enforce move-only). This half
lands after V1 step 2, because its resource cells are the unique `Box`
(§3.4, §6):
- **Decided 2026-10-20 (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 4): this half splits.**
  The cell-free `ref(...)` resources (`File`, `TempDir`, `TempFile`,
  `Watcher`, the sockets, `TlsStream`, `HttpClient`, `Child*`, `Thread`)
  are their own step at v0.2.70, after V2b's flips. Every `atomic(...)`
  type (`Mutex`, `RawMutex`, `RwLock`, `Cond`, `Barrier`, `Semaphore`,
  `WaitGroup`, `Once`, `OnceLock`, `ThreadPool`, the `std/sync`
  `Channel`/`Sender`/`Receiver`, the `Atomic*` types) rides V5 Generation A
  onto `__yo_atomic_cell`, so it is rewritten once.
  - **As built (2026-10-23, branch `feat/v3-std-cell-free-resources`):**
    each resource is `struct(_cell : Box(_XState))`, the state carrying the
    `Drop` and marked `!Sync()` (writes go through `addr_of(self._cell.*)`,
    the async `Mutex` precedent). Methods take `&Self`; a future that needs
    the state across a suspension borrows the handle through a capture list
    (A2). Riding along: `Stdin`/`Stdout`/`Stderr` are `Copy`
    value structs; `BufReader`/`BufWriter` own their inner value (`sink`) with
    a `Box`ed buffer; the `Stream` combinators and `TcpListener.incoming` take
    `sink(self)`; `HttpServer` (still a `ref`) holds an `Rc(TcpListener)`;
    `UnixStream`/`UnixListener` gained the close-on-drop they lacked.
    `Box`'s `Drop` is a no-op on a zeroed box, which an aborted state machine
    relies on (`issues/fixed/2026-10-23-an-aborted-task-drops-a-box-local-it-never-stored.md`).
    Open: a user `Drop` on a never-stored task slot
    (`issues/fixed/2026-10-23-an-aborted-task-runs-a-user-drop-on-a-local-it-never-stored.md`),
    `Option.unwrap` of a move-only payload
    (`issues/questions/2026-10-23-option-unwrap-cannot-move-a-move-only-payload.md`)
    and the loss of `Dyn(Reader)`/`Dyn(Writer)`
    (`issues/questions/2026-10-23-a-move-only-file-cannot-be-a-dyn-reader.md`).
    Completed 2026-10-24 on the same branch: a borrowing method future on a
    `ref` receiver is accepted (it was E0909, so a user `ref` reader could not
    call the now-borrowing `Reader` defaults;
    `issues/fixed/2026-10-24-a-borrowing-method-future-on-a-ref-receiver-is-rejected-as-a-cell-lend.md`).
    `Thread(V).join()` on a move-only `V` works through the boxed state since
    P1 (#1584). Also open then: an aborted task's by-value captures, which now
    include resources moved into a task
    (`issues/fixed/2026-10-24-an-aborted-task-never-drops-its-by-value-captures.md`, found fixed 2026-12-06).
    Review round (2026-10-25): every I/O future borrows its handle (a future
    that copied the descriptor ran on a closed, possibly reused one once the
    handle moved and dropped), so `read`/`write` live in the `Reader`/`Writer`
    impls (a function cannot yet return another call's borrowing future,
    `issues/fixed/2026-10-25-a-borrowing-future-returned-through-a-delegating-call-is-rejected.md`);
    the HTTP deadline's exchange is a scoped child; `Child` closes its pipe
    ends on drop; close paths mark the state closed before the close is
    submitted; `BufReader.into_inner` and `BufWriter.into_parts` give the
    inner value back. `File`, the temporaries, `UnixListener`, `Watcher`,
    `TlsStream` and `HttpClient` are not `Send` (a `String`/`Path`, raw
    session pointers or the pool); `File`, the temporaries and
    `UnixListener` hold `String` paths and follow `String` to `Send` with
    V2b.
- **Resources become move-only values.** Each resource of §2's third job
  becomes a value `struct` whose state lives in a move-only cell:
  `Mutex(T) :: struct(_cell : Box(_MutexState(T)))`, where `_MutexState`
  implements `Dispose`.
  - The same goes for `RawMutex`, `RwLock`, `Cond`, `Barrier`, `Semaphore`,
    `WaitGroup`, `Once`, `File`, `TempDir`, `TempFile` and `Watcher`;
  - **except `Arena` (2026-10-09, std/arena kept after review):** its state
    is pooled and outlives the handle, so it stays a move-only
    `struct(_state : *_ArenaState, _gen : usize)` with `Dispose` (§3.11);
    **(2026-10-24)** moot, `std/arena` is deleted;
  - and for the sockets, `TlsStream`, `HttpClient`, `Child*`, `Thread`,
    `ThreadPool`, and the RAII guards (which hold `*(_State)` into the
    cell).
- **Channels.** `_ChannelState(T)` sits behind `Arc`.
  - `Sender(T)` is move-only with `Clone`; its `Dispose` decrements
    `_senders`.
  - `Receiver(T)` is move-only without `Clone`.
  - `Channel(T)`, the fused MPMC handle, stays copyable through its `Arc`.
- **`std/async`** follows §3.13 (Generation B: it needs A1 and A2 enforced
  by the seed):
  - `JoinHandle` (A3);
  - the combinators (A4);
  - `Waker`, `Park`, the async `Channel`, the async `Mutex` and the streams
    (A5);
  - `ASYNC_AWAIT.md`'s "Multi-Await" and handle sections, rewritten in both
    languages.
- **Plain values.** `Stdin`/`Stdout`/`Stderr`, `Rng`, `HeaderMap`, `Path`,
  `Url`, `Regex` and the parsers become plain value structs, with
  `self : &mut Self` mutators.
- **`with_lock`.** `Mutex.with_lock(self : &Self, body : &Fn(v : &mut T)
  -> R)` keeps its shape.
- **Moving an element out.** std adds `push` by value, `take` and the
  consuming `match`, so an `Option(Fd)` payload or an `ArrayList(Fd)`
  element can be moved out.

**Migration.** Every call site that copied a resource handle (`m2 := m;`, a
`Mutex` stored twice, a `Sender` captured by two closures) is E0901. The fix
is `Arc(Mutex(T))`, `clone()` or `&mut`, and the error says which.

**Tests:**
- **Existing suites:** `tests/sync*`, `tests/thread*`,
  `tests/parallelism_soundness`, `tests/async*`, `tests/fs*`,
  `tests/process*` and `tests/http/*`.
- **`tests/move_only.test.yo`:** every move point, every rejected copy
  (`comptime_expect_error`),
  flow joins, closures, generic instantiation text, and `Dispose` exactly
  once.
- **Async:**
  - a second `io.await` and a copied `JoinHandle` are E0901;
  - a bound, spawned or captured borrowing future is an error;
  - `Stream.next(self : &mut Self, io)` advances the caller's stream;
  - `race` hands back the losers.

### V3b: parameter conventions (decision 30)

- **Generation A.** The compiler accepts the borrow modes in parameters
  and receivers, in local bindings, in re-points, in projection results and
  in function types, and plain parameters still borrow.
  - It also adds decision 33's call-site forms, `&x` and the `&mut` token,
    and the `addr_of(x)` builtin for raw pointers.
  - While `&x` still means address-of, the new meaning is selected by the
    parameter's mode: a `&T`/`&mut T` parameter receives a borrow, and a
    raw-pointer parameter keeps receiving a pointer.
  - The mismatch error waits for Generation B.
  - It adds the closure capture list, `{ x, &y, z : &mut w }(params)
    => body` (decision 35), in a follow-up PR stacked on the parameter-mode
    PR (feat/vbd-v3b-gen-a), which does not carry it.
  - Decision 34's operator-trait `&` operands, its impl check and its
    `Dyn` wrapper adaptation are **not** in Generation A; they are
    Generation B's first item (below). The traits live in `std/prelude.yo`,
    which the seed compiles, and the v0.2.52 seed cannot parse a borrowed
    operand. The impl check has nothing to check until then: in Generation A
    a plain operand already borrows, so every existing impl (`String`'s
    `(==) : fn(lhs : Self, rhs : Self)`) is a borrowing one, and only the
    flip makes a plain operand by value. The wrapper's `*argN` load is
    needed only once `&T` lowers to `const T*`. The `Comptime*` twins stay
    out of scope (decision 34). What Generation A does carry is the
    `Dyn(LogicalNot)` test over a by-value impl, and the fix it exposed:
    every `Dyn` over an operator member emitted its vtable wrapper under the
    raw label (`__yo_wrap_<impl>_!`), which is not C
    (`issues/fixed/a-dyn-over-an-operator-trait-emits-an-invalid-c-wrapper-name.md`).
    A binary operator through a `Dyn` still has no slot, and calling one is
    an internal compiler error instead of a diagnostic
    (`issues/a-binary-operator-called-through-a-dyn-is-an-internal-compiler-error.md`).
  - **Sizing the marker sweep.** Generation A also counts the borrowed
    arguments that are named places, the sites Generation B rewrites to
    `&x`/`&mut x`. It uses an audit flag like §6's, and the count goes in
    this section before the sweep PR is opened. The edit changes no
    behaviour, but its size sets how the review is split.
    - **Measured 2026-10-05** with `YO_AUDIT_BORROW_MARKERS=1 yo check`
      (`audit_borrow_marker_site`, `src/evaluator/calls/helper.yo`), on the
      tree compiler at the Generation A head, counting distinct source
      positions. A site is a named place (`x`, `s.items`) passed to a
      `&mut T` parameter (`&mut`), or to a plain parameter whose
      argument type is not implicitly copyable (`&`); receivers,
      temporaries, `sink` and compile-time parameters are exempt.

      | Tree | `&` | `&mut` | Total |
      | --- | ---: | ---: | ---: |
      | `src/` | 35,054 | 1,623 | 36,677 |
      | `std/` | 2,438 | 321 | 2,759 |
      | `tests/` (no `internal/`, `cli-cases/`) | 2,710 | 211 | 2,921 |

      - `src/`'s `&` sites are dominated by the compiler's reference
        handles: `AstExpr` 8,344, `TypeValue` 6,398, `String` 5,454,
        `ArrayList` 2,768, `Environment` 2,493, `EvalContext` 1,319.
        Most of them are `ref(...)` types today, so V4's tree rewrite
        decides how many stay borrows.
      - `tests/` is a lower bound: `check` fails 70 of its 636 files, which
        need the test runner, and a failed file reports nothing.
      - `check` evaluates a generic body only per instantiation it sees, so
        a body no call instantiates reports nothing either.
- **Generation A, as landed** (feat/vbd-v3b-gen-a). What each form maps
  to, so Generation B knows what to replace:
  - **Parameters and receivers.** `evaluate_function_parameter` gives a
    `&T` parameter no flag, so `fn(x : &T)` *is* `fn(x : T)` until the
    flip, and reads `x : &mut T` as the exclusive borrow (`param_is_ref`).
    Function types and `Fn(...)` types go through the same parser, so
    `Fn(s : &String) -> usize` works. Function-type parameters still need
    labels: `Fn(&String)` is not accepted, because `Fn(String)` is not.
    `-> &mut T` is rejected until projections land.
  - **Types and diagnostics keep their printed spellings** (`x : T`,
    `sizeof`), so no golden moved. Generation B switches the printer to
    the borrow modes and the snake_case names.
  - **Local bindings.** `y := &mut place` is recognized at every site that
    recognizes a local borrow (`ast_expr_is_inout_mode_call`).
    `y := &place` was rejected with "not supported yet" here; V3's
    local-borrow work (feat/vbd-local-borrows) added it with last-use live
    ranges (decision 18).
  - **`&mut`** is one operator token. The lexer emits it for a lone `&` that
    ends an operator run and is directly followed by the word `mut`, so
    `&&mut` is still `&&` followed by `mut`.
  - **How `&x` is disambiguated today** (`apply_call_site_borrow_markers` in
    `src/evaluator/calls/helper.yo`). Both call paths run it before any
    argument rule reads the arguments. For argument `i` it looks at the
    callee's declared parameter `i`:
    - `&mut x` to a `&mut T` parameter → the place `x`, exactly
      today's `f(x)`;
    - `&mut x` to any other parameter → an error;
    - `&x` to a `&mut T` parameter → an error naming `&mut x`;
    - `&x` to a `sink` parameter, or to a parameter whose declared type is a
      raw pointer `*(T)` or a `SomeT` (generic or `Impl(...)`) → today's
      address-of, unchanged;
    - `&x` to any other parameter → the place `x`, exactly today's `f(x)`.
      Today such a call never type-checked, because there is no implicit
      `*(T)` → `T` or `*(T)` → `Option(*(T))` conversion.

    Variadic positions keep the address-of. A `&x` anywhere else (a
    binding, a field store, a method-call receiver) is the address-of. A `&mut x`
    anywhere else is an error. Generation B rewrites every address-of `&x`
    to `addr_of(x)`, deletes the address-of reading, and turns the mismatch
    error on for bare arguments.
  - **Scrutinees.** The parser's desugar pass rewrites `match(&x, …)` and
    `match(&mut x, …)` to `match(x, …)`. Today a plain scrutinee borrows
    and its arm bindings are read-only copies, so both markers mean exactly
    that. No match arm binds a `&mut` place yet. A `match` inside `quote(...)`
    is not desugared, as with `if`.
  - **`addr_of(x)`** is dispatched to the address-of evaluator and emitter,
    with the same unsafe-file gate.
  - **`size_of`/`align_of`/`type_of`/`type_id`** match beside the old
    names at every site: the evaluator dispatch, each builtin's shape
    check, codegen, the mutation summary's pure-builtin list, and the
    reserved-binding list. The LSP, `yo context`, the pack and the
    diagnostics registry never named the old builtins, so nothing changed
    there. The LSP keyword list gained `mut`.
  - **Collisions.** `std/term.yo`'s `size_of` became `term_size`. Six
    `type_id` locals in `src/` became `tid`. Parameters and fields named
    `type_id` are not binding sites and stay.
  - **Not in Generation A:** projection results (`y := &place` and
    re-points landed with V3's local borrows), lambda parameters that
    spell a mode (a lambda takes its modes from the expected `Fn` type),
    and the borrowed `for(&mut xs, x => …)`.
- **Generation B,** once `SEED_VERSION` carries Generation A:
  0. **Decision 34 first** (as amended 2026-10-09): the prelude's operator
     traits and their `Comptime*` twins declare their operands `&`
     (`RangeOp`/`RangeInclusiveOp` and the `ComptimeRange*` pair excepted),
     and every impl writes the same mode, which the ordinary conformance
     check enforces once modes are part of the type for every `T`. It lands
     with the flip: before it, `&T` and plain are one type. (The 2026-10-11
     amendment keeps `&` operands for `Eq` and `Ord` only.)
  1. **The `yo fix` sweep** over `src/`, `std/`, `tests/`, docs and skills:
     - every plain parameter and receiver of a type that is not implicitly
       copyable becomes `x : &T`;
     - the exclusive borrow becomes `x : &mut T`;
     - `sink(x)` becomes plain `x`.

     Plain parameters of implicitly copyable types stay plain: their
     meaning (a copy) and their C (`T x`) are unchanged. So the sweep
     changes no program's behaviour.

     **As built (2026-10-09, branch feat/vbd-v3b-migrate).** The sweep is
     `yo fix <path> --migrate params`. It is not a diagnostic repair: the
     recorder (`_record_param_mode_migration`,
     `src/evaluator/types/function.yo`) runs inside
     `evaluate_function_parameter` during a clean evaluation and records two
     edits. A plain runtime parameter whose type does not implement `Copy`
     becomes `x : &T`, with a generic parameter asked through its bounds (an
     unbounded `T` is `&T`, a `where(T <: Copy)` one stays plain). The
     exclusive borrow becomes `x : &mut T`. Each edit carries the text its
     span must still hold, so one recorded through a synthetic token is
     skipped. A parameter evaluated in several instantiations is `&T` when
     any of them is not `Copy`. Applied:

     | Tree | `x : &T` | `x : &mut T` |
     | --- | ---: | ---: |
     | `std/` | 2,280 | 398 |
     | `src/` | 9,459 | 440 |
     | `tests/` (no `internal/`, `cli-cases/`) | 1,273 | 157 |

     - Each tree checks afterwards (`std` 178/178 under the tree binary and
       the stand-in seed, `src` 278/278), the stand-in seed builds the
       migrated compiler, and a second pass records nothing.
     - **Not swept yet:** `sink` → plain waits for the flip (before
       it, plain still borrows). Local `y := &mut place` bindings and function
       types inside generic bodies no instantiation reaches are not
       parameters the recorder sees; the flip PR handles them with the
       markers. The 50 `tests/` files that `check` cannot evaluate (they
       need the test runner) keep their unreached parameters, as do
       `tests/internal/`, the `tests/cli-cases/` fixtures, and the code
       blocks in `docs/` and the skills.
  2. **The flip:** a plain parameter is by value, and so is a plain `match`
     scrutinee (decision 26). The sweep first rewrites each `match` on an
     owned local that is used after the match to `match(&x, …)`, and marks
     every borrowed argument that is a named place `&x` or `&mut x`
     (decision 33).
     **As built, the flip (2026-10-09, branch feat/vbd-v3b-flip-2).** The
     markers and the by-value scrutinee are not in it; they are the next PR.
     - **The rule.** `evaluate_function_parameter` sets the owning flag on
       every runtime parameter that is neither `&T`, `&mut T`, quoted nor
       `Type`-valued, explicit `comptime(x)` included. A `Copy` argument
       binds as a copy no move rule tracks (`type_is_bitwise_copy`: not a
       `SomeT` at the top level, no counted payload, not explicit-copy). The
       same predicate gates `bind_parameter`, the consume and consumed
       marks, exclusivity and the closure binder.
     - **Modes are part of the type for every `T`.** `FnTraitT` carries the
       by-value flags (`call_param_is_owning`) beside `call_param_is_ref`, in
       substitution, interning and conformance, and the printer writes
       `x : T` / `x : &T` / `x : &mut T`. Callbacks are strict: a named `fn`
       passed where `Fn(x : &T)` is expected must declare `x : &T`, `Copy` or
       not. Parameters of `fn` and `Fn` types keep their labels; a result
       keeps an optional label slot (`-> (r : &mut T)` or `-> &mut T`).
     - **Decision 34** landed with it: the operator traits and their
       `Comptime*` twins take `&` operands (`comptime(lhs) : &Self` for the
       twins), and `yo fix --migrate params` gained a conformance hook that
       rewrites an impl's member to the trait's modes.
     - **Swept:** the prelude (390 `&T` and 132 `&mut T` parameters, its
       operator impls included), 97 operator impls elsewhere in std,
       `markdown_yo` v0.0.13, `tests/internal/` (349 `&T`), the CLI-case
       fixtures and the diagnostics registry's examples. The synthesized
       `Dispose` glue takes `self : &Self`, and `GcTracer` derives `Copy`.
     - **Closures.** A closure parameter typed by value owns its argument,
       is a parameter for the function-body drop pass, and is not an
       implicit capture
       (`issues/fixed/a-closures-by-value-parameter-is-never-dropped.md`,
       `issues/fixed/moving-a-closure-parameter-is-reported-as-moving-a-capture.md`).
     - **std callbacks stay `&`** (`for_each`, `map`, `filter` items) until
       decision 26's by-value scrutinee; the iterator adapters then take
       Rust's modes.
     - **The storing APIs, as built (2026-10-09, branch
       feat/vbd-v3b-storing-by-value, stacked on the flip).** The step-1 sweep
       had preserved each parameter's meaning, so `ArrayList.push` read
       `value : &T` and still copied inside the callee. The parameters a
       callee STORES now take their value by value: `ArrayList.push`,
       `try_push`, `insert`; `HashMap`/`OrderedMap` `insert`/`try_insert`;
       `HashSet` `insert`/`try_insert`; `Deque` and `LinkedList` `push_*` and
       `insert`; `BTreeMap.insert`; `PriorityQueue.push`; both channels'
       `send`/`try_send`; `Mutex`/`RwLock` `new` and the async `Mutex`
       `new`/`set`; `Option.replace`; the JSON/TOML `insert`/`push`; and the
       `std/imm` persistent `insert`/`prepend`/`push`/`set`. Three rules came
       with it, each decided by the maintainer:
       - **A still implicitly copyable kind is shared, as `t := s` shares
         it.** Until V2b (`String`, the collections), V2c (`Rc`/`Arc`) and V5
         (`ref`), a by-value parameter receives a share (+1) of such an
         argument and the caller keeps its value; only an explicit-copy value
         moves. The protocol is one for every by-value parameter (the callee
         owns and drops it), so only the caller decides: a `sink(x)`
         parameter (`FuncParam.is_sink`, `FuncMeta.param_is_sink`, caller-side
         and not part of the type) and a closure or function value always
         move. The share's dup is never a dup/drop pair candidate
         (`mark_by_value_param_share_dup`): the callee frees its share at its
         return, before the caller's later reads.
       - **A value moved in some arms of a `cond`/`match` is dropped at the
         end of the others** (the static form of Rust's drop flag;
         `_drop_in_arms_that_keep`, `src/evaluator/utils.yo`). The join marks
         it moved at the branch's end, so the early-return pass drops it at a
         returning arm's `return`; a keeping arm's own window
         (`UndoneMove.arm_drop`) stops that pass from doubling the arm's drop
         at a `return` nested in it. A `match` pattern binding the same name
         keeps E0907, and so do the ways out of a loop.
       - **An assignment statement drops an explicit-copy old value at the
         assignment** (Rust's timing), and `old := (x = y)` still keeps it.
         The implicitly copyable kinds keep the end-of-block release until
         their phase.
     - **Found by the adversarial review and filed:** the early-return leak
       beside arms that all move a value (pre-existing, fixed here),
       an inner closure moving an enclosing `FnOnce` closure's capture
       (pre-existing, fixed here), and an `io.async` body disposing a captured
       move-only value twice
       (`issues/fixed/an-io-async-body-disposes-a-captured-move-only-value-twice.md`,
       pre-existing; fixed by V3 async A1).
     **Decided 2026-10-09 by the maintainer, for steps 2 and 3:**
     - **`sink` stays until the phase that makes plain move its kind** (V2b
       for `String` and the collections, V2c for `Rc`/`Arc`, V5 for `ref`).
       After the flip a plain parameter SHARES a still implicitly copyable
       argument while `sink` moves it, and std relies on that move:
       `std/imm`'s `Vec`/`String` update in place only at `ref_count == 1`
       (a share would make `v = v.push(x)` copy every time), and
       `String.into_bytes` would always clone. Step 3 deletes the
       pre-decision-42 mode words only (the consuming one swept to `sink`,
       the exclusive one to `&mut T`).
     - **Markers apply to every type, like Rust.** A bare `x` passed to a
       `&T` parameter is the mismatch error naming `&x` even when `x` is
       `Copy` (`fn f(x: &i32)` needs `&n`): the marker always tells the truth.
     - **Projections are places for the markers.** `&xs(i)`, `&mut xs(i)`
       and `&p.*` are marked exactly like names and field chains (decision
       20 makes element access a place); one rule serves the sweep and the
       error.
     - **`match(x.f, …)` on an owned local** with an explicit-copy field is
       E0901 with the repair `match(&x.f, …)` (no partial moves, decision
       19). A still implicitly copyable field keeps sharing or copying, as a
       by-value parameter does.
     - **Decided by the implementer under the maintainer's 2026-10-09
       delegation** ("strict, explicit and sound; match Rust where we can"):
       - **A module-level scrutinee** of an explicit-copy type is E0901
         naming `match(&g, …)` (Rust cannot move out of a `static`); a still
         implicitly copyable kind shares, as at a parameter.
       - **A projection scrutinee** (`match(xs(i), …)`, `match(p.*, …)`) of
         an explicit-copy type is E0901 naming `&xs(i)` (Rust: "cannot move
         out of index").
       - **`&temp` is allowed** (`match(&make(), …)`, `show(&make())`): it
         borrows the temporary, which lives to the end of the enclosing
         statement or `match` (Rust's temporary lifetime).
       - **A `&`/`&mut` binding is passed bare** to a `&T`/`&mut T`
         parameter or scrutinee: it already holds a borrow (Rust passes a
         `&T` binding bare). `&p` / `&mut p` are accepted as reborrows, as
         Rust's deref coercion accepts them.
       - **`(name := p)` with sub-bindings** in a consuming `match` is
         allowed only when the sub-bindings are `Copy` (Rust's bindings after
         `@` in a by-move pattern); otherwise E0901.
     - **As built, the by-value scrutinee (2026-10-10, branch
       feat/vbd-consuming-match, stacked on feat/vbd-v3b-markers-a).**
       Decision 26's table, with the delegated rules above:
       - **The marker survives the desugar.** `match(&x, …)` /
         `match(&mut x, …)` is still peeled to `match(x, …)`, so every
         consumer of the tree reads a plain scrutinee, but the marker is
         recorded in `g_borrowed_match_sites` (`src/expr.yo`), keyed by the
         `match` call's token position, which `clone_expr_fresh_ids` keeps
         (an id key would lose it in every generic specialization).
         `borrowed_match_scrutinee_kind` reads it, and `ast_expr_to_string`
         prints it back (the test runner rebuilds test bodies from the tree).
       - **The decision** (`_decide_match_mode`, `src/evaluator/exprs/match.yo`):
         `&mut x` → `MATCH_MODE_MUT`; `&x` → `MATCH_MODE_BORROW`; a bare
         `&mut` binding → MUT, a bare `&` binding → BORROW; a value that is
         `Copy` or still implicitly copyable → BORROW (the old lowering,
         observably the copy or share a by-value parameter makes); anything
         else → `MATCH_MODE_CONSUME`, which moves the scrutinee before any arm
         is evaluated: an owned local or by-value parameter through
         `set_expr_as_consumed` (the flow log sees the move), an owned
         temporary by consuming its temp. The mode is registered for codegen
         beside the arms (`register_match_mode`, `src/pattern.yo`).
       - **Consuming arms.** The guard sees the bindings as borrows; after
         it, the bindings take ownership. For a type with drops
         (`type_contains_rc_cell_or_move_only`), `_augment_arm_pattern` gives
         every part the pattern leaves unbound (`_`, an unlisted field, a
         string constant) a hidden binding whose `___drop` runs when the arm
         is entered (`register_arm_entry_drops`), and every reference cell
         the pattern looks through (`ThroughBox`, a `ref` struct or enum
         position) a hidden binding that keeps the handle to the arm's end;
         the user's bindings below a cell are borrows. A binding still owned
         after the body is dropped at the arm's end and at its exits
         (`_drop_in_arms_that_keep`'s mechanism); one the body moved is
         dropped at the exits before the move (`attach_consumed_binding_exit_drops`,
         the M3 driver's rule for a block's own locals). Such a match takes
         the general lowering, whose per-arm binding blocks express it; the
         checks keep reading the user's patterns, codegen reads the
         augmented ones.
       - **`&mut` places.** A binding not below a cell is an `is_ref`
         variable, declared `T* v = &(path)` (`_emit_place_binding_decl`,
         `src/codegen/exprs/match.yo`) and read through `(*v)`; it is
         registered as an exclusive local borrow of the scrutinee's place
         live to its last mention in the arm (E0911), linked to its root as
         a `&mut` borrower. A `&mut` match that binds no place is lowered as a
         borrow. A `match(&x, …)` binding is registered as a `&` local
         borrow of `x` (a write or a move of `x` while it is live is E0911).
       - **E0901 after a consuming match** names `match(&x, …)`
         (`moved_value_help`, from the scrutinee tokens
         `note_consuming_match_scrutinee` records); a module-level binding, a
         closure capture or a projection of a non-implicitly-copyable type
         is E0901 at the scrutinee (`_throw_unmovable_scrutinee`).
       - **The sweep** is `yo fix <path> --migrate match-scrutinee`
         (`src/main.yo`): the evaluator runs with the new semantics, and each
         use after a consuming match (the read, re-move, loop back-edge and
         loop-exit sites), and each unmovable scrutinee, records `&` before
         the scrutinee instead of raising — except inside
         `comptime_expect_error`, whose error is the program's point. A second
         pass records nothing. Applied: `std/` 7 (`std/cli/arg_parser.yo` 6
         on `ArgKind` fields, `std/regex/compiler.yo` 1 on a `NodeKind`
         field), `src/` 0, `tests/` (no `internal/`, `cli-cases/`) 1 (`tests/match_async_arms.test.yo`, a plain struct captured by an `io.async` body; 52 files do not evaluate under `fix`, and the suite run covered them),
         `tests/internal/` 0, CLI fixtures 0 (every case passes unchanged but the skill-tree goldens, whose cheatsheet hash moved), docs and
         skills 0 (their blocks match `Copy` or implicitly copyable values).
         The seed reads `match(&x, …)` as today's borrowing match, so the
         swept tree still builds with it.
       - **Decided by the implementer, 2026-10-10** (the maintainer's
         delegation: strict, explicit, sound, Rust's default binding modes):
         - **Only a non-implicitly-copyable scrutinee is consumed.** A
           `String`, a collection, an `Rc` or a `ref` handle is shared, as a
           by-value parameter shares it (the old borrowing lowering is
           observably that share), until V2b/V2c/V5 makes its kind
           explicit-copy; V2b already lists "decision 26 for this kind", so
           its sweep adds the `&` those kinds need. A `Copy` value is copied.
         - **A projection never takes its root's mode.** `match(p.f, …)`
           with `p` a `&` or `&mut` binding is E0901 naming `&p.f` /
           `&mut p.f` for a non-implicitly-copyable field (Rust: "cannot
           move out of `p.f`, which is behind a reference"); only a bare
           binding is matched through its borrow.
         - **The scrutinee is consumed before the arms,** so neither a guard
           nor an arm may name it (E0901); a guard cannot move a binding (it
           borrows).
         - **Unbound parts are dropped on arm entry** (the plan's rule, not
           Rust's drop at the owner's scope end).
         - **An or-pattern of a consuming match may not leave a part with a
           drop unbound**: its alternatives would drop different parts. The
           error asks to split the arm or bind the part. Alternatives that
           bind every such part are fine.
         - **In a `&mut` match,** bindings below a cell or a raw pointer are
           copies, `(name := p)` with sub-bindings is an error (two places
           would alias), `&mut` of a module-level binding is allowed (it is
           a writable place), and an arm that binds a place and awaits was
           rejected until a place could live in a task slot. **Lifted
           2026-10-16:** the place's slot holds its pointer, the scrutinee's
           root keeps its own slot, and rule 4 of decision 18 rejects a place
           through a cell or a module-level place live across the await
           (`issues/fixed/a-mut-match-place-binding-cannot-live-across-an-await.md`;
           on the way, a field or dereference scrutinee had been copied, so
           the arm wrote the copy:
           `issues/fixed/2026-10-16-a-mut-match-on-a-field-or-a-dereference-writes-a-copy.md`).
       - **Found and fixed on the way:** a value moved before a `continue` or
         `break` inside an `if` was dropped again at the loop exit
         (pre-existing, S1;
         `issues/fixed/a-value-moved-before-a-continue-or-break-is-dropped-again-at-the-exit.md`),
         and a `match` arm block's value was read after the arm's drops
         (`generate_case_body` now takes it first; inside an `io.async` body
         the emptied slot read 0).
     - **Order, by the seed.** The marker semantics (`&x` to a `&T`/`&mut T`
       parameter is always a borrow, a generic one included; operator
       operands exempt; closure callees through the same path) and the
       syntactic mode-word sweep land first and ship in a
       release; the marker sweep with its mismatch error, the consuming
       `match` with its scrutinee sweep, and `&x`→`addr_of(x)` with the
       address-of deletion follow on that seed, because the seed compiles
       `src/` and `std/`.
  3. **Deleting** the old mode words, `sink`, and `&x` as address-of: the
     sweep rewrites every raw-pointer `&x` in std, `src/` and tests to
     `addr_of(x)`, then `&x` means only a borrow. Decision 33's mismatch
     error turns on.

     **As built, step 3 minus `sink` (2026-10-10, branch
     feat/vbd-v3b-addr-of-delete-inout, stacked on feat/vbd-v3b-markers-a).**
     - **`yo fix <path> --migrate addr-of`** is semantic: a syntactic rewrite
       is wrong, because a `&x` to a `&T` parameter is a borrow. With the
       recorder on (`record_addr_of_site`, `src/expr_info.yo`),
       `evaluate_address_call` records every `&x` it evaluates (each one is
       the address-of: a lending marker is peeled before evaluation) and
       `apply_call_site_borrow_markers` records every `&x` it lends. The
       sites under `<path>` are rewritten to `addr_of(x)`; `&(e)` drops its
       group (`addr_of(e)`). The span is found without a grammar: every end
       on the line where the brackets balance is parsed, and the first whose
       AST prints as the evaluated expression wins. A site recorded both
       lent and address-of (two evaluations disagreeing), one whose text no
       longer prints as the evaluated expression (a synthetic token), and the
       outer one of two nested sites are listed with their position and left
       as written; a second run picks up a nested one.
     - **Swept:** std 228 (including one Windows-only branch by hand),
       `src/` 8, `tests/` 109 by the tool plus 14 by hand (Index impls no
       instantiation reaches, the safe-code gate tests, a
       `tests/codegen-bootstrap` file), 5 CLI-case fixtures by hand
       (`tests/internal/` had none), the docs' and skills' code blocks by hand
       (en + zh), and `markdown_yo` 181 (a v0.0.14 release; below). Every
       rewrite is a pointer site: a raw-pointer, by-value or variadic
       argument, a binding, a field store, a constructor field, a receiver
       `(&x).m()` of a `*(Self)` method, or a comptime `p :: addr_of(v)`.
       The 5 sites the tool kept were lent (`_ao_id(&n)` to a generic `&T`
       parameter and its kin).
     - **The deletion.** `&x` in argument position lends to a `&T`
       parameter, a generic one included. Anywhere else it is an error:
       - to a raw-pointer parameter: `Parameter "p" is a raw pointer
         (`*(i32)`): take the address with `addr_of(n)`. `&n` lends a
         borrow to a `&T` parameter and never makes a pointer.`;
       - to a by-value parameter, plain or `sink` (decision 33's mismatch
         rule for `&x`): ``&s` lends a borrow, but parameter "s" takes its
         argument by value: pass `s` (it moves, or is copied when it is
         `Copy`), or `s.clone()` to keep `s`. A raw pointer is
         `addr_of(s)`.``;
       - outside an argument (a binding, a field store, a receiver, a
         variadic C argument): ``&n` lends a borrow: it is written as a call
         argument to a `&T` parameter or as a `match` scrutinee, and is not
         an expression of its own. Take a raw pointer with `addr_of(n)`; a
         method receiver is written bare (`n.m()`).``
       - `&mut x` to a parameter that is not `&mut` now names the marker that
         parameter takes (`addr_of(x)`, `x` / `x.clone()`, or `&x`).
       The places in these messages print as written (`ast_place_text`:
       `b.n`, `self.*.buf`), not as the AST printer's `((self.(*)).buf)`.
       The BARE-argument half of the mismatch error (E0914 for `show(s)` to
       a `&T` parameter) is a later step and is not on.
     - **The compiler's own synthesized address-of** (a `*(Self)` method
       called on a value receiver, `_build_receiver_call_args` and the
       property-access dispatch) builds `addr_of(...)`, not `&(...)`, so it
       never reaches the `&x` error.
     - **The old mode words are deleted.** Each pre-decision-42 mode word
       is an error naming its replacement and `yo fix <path> --migrate
       modes`, at every site that recognized it: a parameter label at every
       wrapper level, a local binding, a re-point, any other evaluated use,
       and the `for` macro's forms (a `comptime_assert` in the prelude). An
       `asm(...)` operand's two-argument read-write form is untouched.
       `--migrate params` lost its exclusive half (`--migrate modes` runs
       first), and every message, the LSP keyword list, the type printer's
       result, the registry text and the std doc comments use the current
       spelling (decision 42 Generation B, #1310, made the words E0009,
       rewritten by `--migrate borrow-spelling`).
     - **Decided by the implementer** (the maintainer's 2026-10-09
       delegation, "strict, explicit and sound; match Rust"):
       - **The migration still works after the deletion.** Under
         `--migrate addr-of` the evaluator keeps the old address-of reading
         for a `&x` that does not lend (Rust keeps `cargo fix --edition`
         able to read the old edition), so old code can be migrated with a
         current compiler. `--migrate modes` is syntactic and needs nothing.
       - **A raw-pointer parameter given `&x` is an error, not a silent
         address-of.** Rust's `&x` to a `*const T` parameter coerces; Yo has
         no implicit reference-to-pointer coercion, and the marker must tell
         the truth (decision 33), so the pointer is always spelled
         `addr_of(x)`.
       - **`&x` to a by-value parameter names `addr_of(x)` too**, after `x`
         and `x.clone()`: a generic by-value parameter used to infer `*(T)`
         from `&x`, so a caller that meant the pointer is told its spelling.
       - **Only `mut` is reserved** (decision 42); an old mode word that
         reaches the evaluator as a one-argument call is the old-spelling
         error, and the consuming word is rejected only on a parameter
         label (the one place it was recognized), so a user function of
         that name keeps working.
       - **`yo unsafe-report`'s addr-of class** counts `addr_of(` (at an
         identifier boundary) instead of `&(`, which is a borrow marker now.
     - **`markdown_yo` needs a release.** The compiler depends on it
       (`yo.toml`), and it used `&x` as the address-of in 181 places, so the
       tree compiler rejects it. The sweep ran on a local clone
       (`~/Workspace/Yo-wt/markdown_yo-addrof`, branch `migrate-addr-of`,
       one commit on v0.0.13; it checks under v0.2.55, the stand-in seed and
       the tree compiler). It has to be pushed and released as v0.0.14, and
       `yo.toml` bumped to `^0.0.14`, before this branch builds anywhere but
       a machine with that clone: the local gates ran with `yo.toml`
       pointing at the clone by path, which is not committed.
     - **`sink` stays** (decided 2026-10-09) until V2b/V2c/V5.
  4. **The markers: decision 33's bare-argument error and its sweep.**

     **As built, part 1: the tool and the prerequisites (2026-10-10, branch
     feat/vbd-v3b-marker-sweep, stacked on step 3).** The sweep itself cannot
     land on the stand-in seed: the seed compiles `src/` and `std/`, and three
     compiler bugs that only markers reach (below) made the swept trees fail
     under it. They are fixed here, so the next release is the seed the
     sweep needs; the sweep and the error follow on it (part 2).
     - **`yo fix <path> --migrate markers`** is semantic, like `addr-of`: only
       the evaluator knows a parameter's mode and whether an argument is a
       place. With the recorder on (`record_marker_site`, `src/expr_info.yo`),
       `check_call_site_borrow_marker` (`src/evaluator/calls/helper.yo`, on
       both call paths beside the peel) records every bare named place passed
       to a `&T` parameter (`&` goes before it) or a `&mut T` parameter
       (`&mut `). The marker is inserted at the place's leftmost token, only
       when the text from there parses on one line to the evaluated place AND,
       with the marker, to a borrow of exactly that place (so `&` cannot bind a
       prefix of `(a).b`); a site recorded with both markers, or one failing
       the check, is listed and left as written. The tool reports `inserted N
       & and M &mut call-site marker(s)`.
     - **A named place** is a runtime variable (local, parameter,
       module-level `(g : T) = v`), a field or dereference step on a place
       (`p.name`, `p.*`), or an element of one (`xs(i)`, recognised by the
       `Index` dispatch's record on the call node). `::` constants and
       function names are not places: like Rust's `const` and fn items they
       are values, so they pass bare (and `&C` is the allowed `&temp`).
     - **Exempt**, exactly decision 33's list: method receivers, temporaries,
       literals and closures, operator operands (an infix or prefix operator
       call, decision 34), a borrow binding passed whole, by-value (plain and
       `sink`) and compile-time parameters, a `Type`-valued parameter, a
       raw-pointer parameter (its argument is a pointer value, and `&x` there is
       the `addr_of(x)` error), and variadic positions.
     - **A borrow binding** is a `&T`/`&mut T` parameter (a `fn`'s, a
       receiver's, a closure's, a trait default body's) or a local borrow
       (`y := &place`, `y := &mut place`). `Variable.is_imm_borrow` (new, beside `is_ref`) marks the
       `&T` parameters at every binder (`bind_parameter`, the closure binder,
       the closure re-evaluation, trait default bodies). Only the WHOLE name is
       exempt: `p.items` through `p : &T` is a place that takes `&`
       (Rust: `&p.items`).
     - **E0914** (`E_BORROW_MARKER_MISMATCH`) is decision 33's one code for a
       marker that does not match the parameter's mode: the bare-argument
       error (``Parameter "s" is a `&` borrow (`s : &T`): lend `s` with `&s`. The call-site marker
       says what the call does to its argument: a bare `s` would pass it by
       value; `&s` lends it read-only and the caller keeps it. `yo fix <path>
       --migrate markers` inserts the markers.``, and for a `&mut T` parameter
       (``is a `&mut` borrow (`xs : &mut T`)``) `&mut xs` ... "lends it exclusively and the callee may write it"), and
       step 3's four `&x`/`&mut x` mismatches, which now carry the code too.
       Registry entry with the `show(s)` → `show(&s)` pair. **Until part 2
       the bare-argument half is on only under `YO_STRICT_MARKERS=1`, for
       code outside std** (std is swept in the release that turns it on for
       everyone); `diagnostics_registry_examples` exempts its `bad` half until
       then, and the `bare-argument-to-a-borrowing-parameter-is-e0914`
       cli-case runs it.
     - **Decided by the implementer** (the 2026-10-09 delegation, "strict,
       explicit and sound; match Rust"):
       - **Markers apply to `Copy` arguments of `&T` parameters too**
         (`u64(0).wrapping_sub(&x)`, `m.get(&k)` with `K = i32`), as decided
         for every type: the std methods whose `&T` operand is a `Copy`
         scalar keep their mode; changing them to by-value is a separate API
         decision, not the sweep's.
       - **`::` constants and function names pass bare** (Rust value
         expressions); module-level runtime variables are places (Rust
         statics).
       - **Dependencies are checked too**: the strict knob covers every
         non-std module, so a dependency (`markdown_yo`) is swept like the
         project.
       - **One code for every marker mismatch** (E0914), the peel-time ones
         included, so `yo explain` covers the rule once.
     - **Found by the sweep and fixed here** (each with a red-first test):
       - `ast_place_text` appended to the callee token's shared `value`
         buffer, renaming `xs` to `xs(i)` for a body's next evaluation
         (`issues/fixed/ast-place-text-renames-the-callee-of-an-element-place.md`);
       - the parameter mutation summary read `&x`/`&mut x` as a call to an
         unknown function, so a callee lending through a marker "may write
         everything" and a `&T` binding handed to its never-written `&mut T`
         parameter was E0908 (`HashMap.get` after `_hash`'s
         `key.hash(&mut h)`;
         `issues/fixed/the-mutation-summary-reads-a-call-site-marker-as-an-unknown-call.md`);
       - codegen and the await analysis lowered `io.await`/`io.spawn` from the
         raw call and hit the un-annotated `&f` node, an internal compiler
         error (`ast_call_args_unmarked`;
         `issues/fixed/io-await-of-a-marked-future-is-an-internal-compiler-error.md`).
     - **Measured (dry runs with the tree compiler):**

       | Tree | `&` | `&mut` | not evaluated |
       | --- | ---: | ---: | ---: |
       | `std/` | 727 | 147 | 0 |
       | `src/` | 20,670 | 588 | 0 |
       | `tests/` (no `internal/`, `cli-cases/`) | 3,047 | 178 | 50 files |
       | `tests/internal/` | 2,468 | 12 | 0 |
       | `markdown_yo` `src/` | 25 | 0 | 0 |

       Far below the 2026-10-05 audit (36,677 in `src/`), which counted
       arguments that are `&T` parameters themselves; those pass bare now.
       A trial sweep of std, `src/` and `markdown_yo` checks clean under
       `YO_STRICT_MARKERS=1` (278/278, 171/171, 54/54), and `check ./src`
       stays flat: 175.4 s / 1,019 MB footprint unswept, 172.1 s / 990 MB
       swept, the same binary. The swept compiler, built by the tree
       compiler, reaches the fixpoint (`fixpoint_only.sh`: stage 2 hollow 0,
       `FIXPOINT_HOLDS`). That trial is pushed as
       `feat/vbd-v3b-marker-sweep-trial` (not for merging: it needs the seed);
       `markdown_yo`'s 25 sites are a local commit on v0.0.14 that has to be
       released before part 2.

     **Part 2, after a release carries part 1:** re-run the tool over std,
     `src/`, `tests/` (the 50 files `check` cannot evaluate by hand or through
     `yo test`), `tests/internal/`, `tests/codegen-bootstrap/`, the CLI
     fixtures, `markdown_yo` (a release), docs and skills; delete
     `YO_STRICT_MARKERS` so E0914's bare half is on everywhere; drop the
     registry-examples exemption.
- **Callbacks:** std's `for_each`, `map`, `filter` and `with_lock` take
  `f : &Impl(Fn(…))`.
- **Diagnostics:** E0901 at a caller names `x : &T` in the callee before
  `x.clone()` at the call.
- **Stale compiler comments.** Three comments say "Yo has no `&mut`; the
  body is the signature", which is false once a `&mut` parameter exists.
  They are
  `src/codegen/functions/generation.yo` (`_maybe_emit_method_entry_borrow_assert`)
  and `src/evaluator/effects/mutation_summary.yo` (twice, at the file's
  mask overview and at `function_param_mutation_mask`). Generation A
  rewrites them to "a `&mut T` parameter spells the write, and the mask still
  covers the writes reached through a `ref` object until V5".
- **Docs, instruction files, skills and the context pack** are rewritten.
  The seven skill-tree goldens move.
- **Measured:** `check ./src` time and stage-2 RSS.
- **The C-style builtins become snake_case, in the same release** (the
  maintainer, 2026-10-05). Every other builtin is snake_case already
  (`ref_count`, `comptime_eval`, `thread_local`, `va_start`, `macro_expand`,
  `c_include`, `str_bytes`), and decision 33 adds `addr_of`. Rust spells
  these the same way.

  | Today | After | `.yo` uses | Collision to resolve first |
  | --- | --- | ---: | --- |
  | `sizeof` | `size_of` | 653 | `std/term.yo`'s function `size_of` (the terminal size) is renamed, e.g. `term_size`, because Yo has no shadowing |
  | `alignof` | `align_of` | 39 | none |
  | `typeof` | `type_of` | 62 | none |
  | `typeid` | `type_id` | 37 | about 119 lines in `src/` use `type_id` as a local or a field. Locals are renamed (e.g. `tid`); fields are checked in the PR |

  - **Generation A:** the compiler accepts both spellings
    (`src/expr.yo`'s builtin constants and every place that matches them,
    the diagnostics registry, the LSP and `yo context`).
  - **Generation B:** the sweep over `src/`, `std/`, `tests/`, docs and
    skills, then the old names are deleted, with no alias.
  - **Generation B as built (2026-10-09).** A token-aware rewrite renamed
    every call in code position (not in `//` comments, `"..."` strings or the
    text of backtick templates, so the C sources embedded in
    `src/codegen` keep C's `sizeof`): 181 sites in `src/`, `std/` and
    `tests/`, 3 CLI fixtures, the derive rules' generated `type_of(...)`
    strings, and the docs and instruction files (the C lines kept). The
    compiler matches only the new names: `src/expr.yo`'s `BF_TYPEOF`,
    `BF_SIZEOF`, `BF_ALIGNOF` and `BF_TYPEID`, their `_expr.yo` dispatch
    arms, and the old names in the reserved-binding and pure-builtin lists
    are gone, and the arity errors name the new spelling.
    `tests/snake_case_builtins.test.yo` checks the old names are unknown.

### Decision 36: the `Copy` trait

**Generation A (#1253, branch `feat/vbd-copy-trait`), with
`Copy: Clone` (#1245, #1246) and the raw-pointer clash (#1247):**
- **The trait.** `Copy :: trait(id := "Copy", where(Self <: Clone))` in
  `std/prelude.yo`: `Clone` is its supertrait in the ordinary
  `where(Self <: …)` form, which the v0.2.52 seed compiles (measured: a
  `yo compile` against the tree's std of a `where(T <: Copy)` function
  calling `x.clone()`). So the bound expansion needs no compiler code: a
  type parameter's required traits already contribute their
  `self_constraints` (`type_implements_trait`, the required-trait walk), and
  the concrete impl path already checks them.
- **Prelude impls, each directly after its `Clone` impl:** `i8`…`u64`,
  `isize`, `usize`, `f32`, `f64`, `bool`, `char`, the C number types
  (`short`…`ulonglong`, `longdouble`), `unit`; `str` and
  `impl(generic(T : Type), *(T), …)`, whose `Clone` impls are new
  (`__yo_return_self`, a copy of the view or the address); `Option(T)` under
  `where(T <: Copy)` and `Result(T, E)` under `where(T <: Copy, E <: Copy)`,
  after their `where(T <: Clone)` `Clone` impls.
  - **`fn` pointers** are structural, like tuples: no prelude impl can range
    over every signature, so `type_implements_trait` answers a `.Func` type
    `Copy` and `Clone` directly.
  - **`rune`** is not a prelude type: it is the `newtype` in
    `std/string/rune.yo` (corrected 2026-10-07, second audit #1264 finding 7; the
    first text said no such type exists), so it opts in there with
    `derive(rune, Copy, Clone)` in decision 36's Generation B sweep, and
    the audit's `rune 73` line in §4 counts its copies. `char` is the byte
    type and gets the prelude impl.
  - *Retired 2026-11-06 by decision 49 (there is no sized `str`; `&str` is
    `Copy` as every `&T` is).* **`str` is `Copy` on one condition:** a `str` is a view, and its copy
    is sound only because the safe surface derives one from a literal or
    from another `str` alone (`from_raw_parts` is the unsafe constructor,
    `std/prelude.yo`), so a view never outlives its bytes. A safe method
    returning a `str` into an owned buffer (`String.as_str`, being removed;
    `std/imm`'s `as_str`, which leaves with the package at V5) would be a
    storable borrow, which decision 40 rules out (stated 2026-10-07, second
    audit finding 11).
- **Tuple `Clone`.** The prelude writes element-wise
  `impl(generic(A…), where(A <: Clone, …), Tuple(A, …), Clone(...))` for
  arities 1 to 12, as Rust does, so `t.clone()` dispatches.
- **The derive rule.** `derive_rule(Copy, __derive_copy)` generates
  `impl(T, Copy())`, with the derive's `generic`/`where` for a generic type.
  `evaluate_derive` processes a `Copy` argument after the others, so
  `derive(T, Copy, Clone)` registers the `Clone` impl first, in either
  order.
- **Structural `Copy` and `Clone`** (`copy_structural_parts`,
  `src/evaluator/trait_checking.yo`): a tuple, an `Array(T, N)`, a closure's
  capture record, an anonymous record and a `fn` pointer are `Copy`
  (`Clone`) exactly when every part is. A closure is judged on its capture
  record, which in Generation A holds values only; decision 38 A's rule for
  `&`/`&mut` captures lands with decision 35's capture list.
  - **Dispatch gap** (closed 2026-10-14, below): `.clone()` on an anonymous
    record, a closure or a `fn` pointer had no method, although
    `Type.impls(_, Clone)` held
    (`issues/fixed/structural-clone-has-no-clone-method-on-records-closures-and-fn-pointers.md`).
  - **Closures as built (2026-10-14, the maintainer: "the closure behavior
    should match rust. If it captures String then it shouldn't auto derive
    Copy").** The capture record decides, field by field as built: a
    by-value capture (a listed `x`, or an implicit capture of a closure
    bound to a name, which owns what it captures under decision 22) counts
    with its own type; a `&` capture is a pointer, `Copy`; a `&mut` capture
    makes the closure neither `Copy` nor `Clone` (`type_first_mut_borrow` in
    the structural branch,
    `issues/fixed/2026-10-14-a-mut-capturing-closure-answers-copy-and-clone.md`).
    - **The copy rule follows it now, ahead of V2b.** A closure that is not
      `Copy` is explicit-copy (`_plain_data_lacks_copy`,
      `src/types/utils.yo`, asks the flip's question of a closure identity
      before the owned-buffer carve-out): `d := c` moves, a later `c` is
      E0901 naming `c.clone()`. This holds although `String` itself still
      copies implicitly until V2b: the closure is the stricter of the two
      (`issues/fixed/2026-10-14-a-closure-owning-a-string-copies-implicitly.md`).
      Anonymous records and tuples keep the V2b carve-out with `String`.
    - **Where-clause bounds.** `where(T <: Copy)`/`where(T <: Clone)` judge
      a closure type through `function_value_marker`
      (`src/evaluator/utils/closure.yo`), which every where-clause path
      consults for a function type; a closure type is an `Impl(Fn(...))`
      SomeT, which the concrete-only gates skipped
      (`issues/fixed/2026-10-14-a-where-copy-bound-accepts-a-closure-that-owns-a-string.md`).
    - **The field-wise clone.** `x.clone()` on a closure or an anonymous
      record that is `Clone` but not `Copy` copies each `Copy` part and
      clones the rest (`structural_clone_expansion`,
      `src/evaluator/utils/closure.yo`): a record becomes its literal, a
      closure a rebuild of its own capture record (same type, same code)
      whose fields read the receiver's in place through the compiler-only
      `__yo_capture_field(c, i)`.
- **The impl check** (`_copy_impl_violation_msg`, on both the concrete and
  the generic impl paths through the receiver-kind gate):
  - **a `Clone` impl must cover the type** (`_copy_without_clone_msg`): for
    a generic receiver pattern, `Pair(T)` under the `Copy` impl's own
    `where(T <: Copy)` must be `Clone`, which `T <: Copy` giving
    `T <: Clone` decides. The ordinary predicate cannot answer that — it
    rejects a match that binds a forall to another impl's `SomeT` — so an
    open pattern (a type over `SomeT`s) is asked through
    `generic_pattern_implements_trait` (`src/evaluator/values/impl.yo`):
    the candidate match runs with abstract bindings allowed, and each of
    the candidate's `where` bounds, substituted by the match, must hold of
    the pattern through the pattern's OWN bounds and their supertraits
    (the prelude's `impl(generic(T : Type), *(T), Copy())` is covered by
    the blanket `*(T)` `Clone`; `Option(T)` under `where(T <: Copy)` by the
    `where(T <: Clone)` `Clone` impl). A `Clone` impl pending later in the
    module is forced first (by the pattern's head name; an unnamed pattern
    — `*(T)`, a tuple — has none, so its `Clone` impl must precede it, as
    the prelude writes). The error names `derive(T, Copy, Clone)` and
    `derive(T, Clone)` beside `impl(T, Copy())`; the compiler never writes
    the impl. The prelude's own scalar, `str` and pointer impls take the
    same check;
  - every field and variant payload must be `Copy`; the error names the
    first that is not ("its field `name` has type `String`, which does not
    implement required trait "Copy"", E0602). A part whose own `Copy` impl
    is pending later in its module is forced first;
  - a move-only type (`Dispose`, `MoveOnly`, or a move-only part) cannot be
    `Copy`, and a `Dispose`/`MoveOnly` impl on a `Copy` type is rejected
    too, so either order errors;
  - a reference type cannot be `Copy`; a tuple, array, closure, anonymous
    record or `fn` pointer cannot declare it; anything else that is not a
    value nominal type (a blanket `T`, `Dyn`, a C opaque type) cannot
    either.
  - A `derive` is an ordered statement, so `derive(T, Clone)` must come
    before an `impl(T, Copy())` that needs it; `impl(T, Copy())` is
    order-independent for its fields' `Copy` impls.
- **The hand-written-`Clone` rule** (#1244, kept by #1245):
  - `derive(T, Clone)` is always accepted. A derive is told from a
    hand-written impl by its `Clone(...)` token: a derive's comes from the
    prelude template, and the prelude's own impls are exempt.
  - **A hand-written `Clone` is an error only where every instantiation it
    serves is `Copy`** (`_check_copy_clone_exclusion`,
    `_check_generic_copy_clone_exclusion`, `src/evaluator/values/impl.yo`):
    a concrete `Copy` type, or a generic `Clone` impl whose receiver
    pattern is `Copy` under the `Clone` impl's own bounds. Either order is
    caught: a later `Copy` impl re-tests the hand-written `Clone` impls
    recorded so far. The error names `derive(T, Clone)`.
  - A generic hand-written `Clone` that also serves non-`Copy`
    instantiations (`where(T <: Clone)`, the prelude `Option(T)`'s) is
    allowed.
- **The raw-pointer clash** (#1247, its rule completed by #1248): a member
  name the pointer and its pointee both have is an error, whatever the
  name — `p.m(...)` through a raw pointer, where the pointee has a FIELD
  `m` (field reads and calls of function-typed fields auto-dereference)
  and the pointer has a METHOD `m` (`clone` from the `Clone` impl `Copy`
  requires, or `add`/`sub`/`offset_from`), is an error naming `p.*.m(...)`
  for the pointee's field and, for the pointer's `clone`, the copy
  `q := p` (`src/evaluator/exprs/property_access.yo`,
  `get_pointer_own_methods_by_name_from_env`; no trait names are
  hard-coded — the check asks which members the pointer itself has). A
  pointee METHOD named like a pointer method has no second reading to
  clash with: method calls through a pointer do not reach the pointee's
  methods (E0610). Before this, the field won silently. **Measured count
  of affected call sites: 0 in `check ./src` and `check ./std`** with the
  tree-built binary (both green; run 2026-10-06 on this branch). The
  language suite and `tests/internal` did not run on this branch — the PR
  battery owns them.
- **The audit** (`YO_AUDIT_COPY_TRAIT=1`, `src/evaluator/utils.yo`; the
  sizing this decision's `First measurement` bullet in §4 asks for) and
  **`tests/copy_trait.test.yo`**: the prelude
  impls and their `Clone`s, a `derive(Point, Copy, Clone)` copy,
  `derive(T, Clone, Copy)` in the other order, `derive(T, Copy)` alone and
  `impl(T, Copy())` without `Clone` (concrete and generic) rejected,
  `impl(T, Copy())` over a `String` field, `Copy` plus `Dispose` and plus
  `MoveOnly` in both orders, `Pair(T)` with
  `derive(generic(T : Type), where(T <: Clone), Pair(T), Clone)` — the
  derive's clone calls `.clone()` on its fields, so the bound is part of
  the spelling — and a conditional `Copy` at `i32` (implicit copy) and
  `String` (explicit `.clone()`), `Option(i32)` staying `Copy` with its
  generic `Clone`, a hand-written `Clone` on a concrete `Copy` type (both
  orders) and under an unbounded generic `Copy` impl, a `where(T <: Copy)`
  body calling `x.clone()` at a struct, a scalar and a tuple, tuple
  `.clone()` at arities 1 and 2, `str` and raw-pointer `.clone()`, and the
  pointer clash at `clone` and at `add` (any shared member name).

**Generation B** (once `SEED_VERSION` carries Generation A;
`plans/backlog/SEED_VERSION_AUTOMATION.md`):
1. **The sweep:** `yo fix` adds `derive(T, Copy, Clone)` (or `Copy` beside
   an existing `Clone`) to every named type the audit lists (`needs=`), in
   `src/`, `std/`, `tests/`, docs and skills.
2. **Structural `clone()` dispatch** for anonymous records, closures and
   `fn` pointers (the issue above), if it has not landed earlier.
3. **The flip:** `type_requires_explicit_copy(T)` becomes `!(T <: Copy)`
   for named types; compile-time-only types stay outside the predicate.
   - **Ordering with V3b's flip:** V3b's sweep keeps a plain parameter
     plain when its type is implicitly copyable. Run it after this flip,
     or the sweep must key on `Copy` instead of "no owned buffer".
4. **Delete `MoveOnly`** and its structural derivation: move-only is
   "neither `Copy` nor `Clone`". `impl(T, MoveOnly())` sites become a
   plain declaration with no `Clone`.
5. **Tests that need the flip:** a plain struct without `Copy` moves at
   `q := p`, and a later use of `p` is E0901 with a note naming
   `derive(T, Copy, Clone)` and `p.clone()`; a by-value argument of one is
   a move; a closure with only `&` captures is `Copy` and second-class (decision 38 A).

**Generation B as built, part 1: the sweep (2026-10-08, #1269).**
- **Measured again before the sweep** (`YO_AUDIT_COPY_TRAIT=1`, tree
  binary): `src/` 2,067 sites, `std/` 637, `tests/` 3,188, over about 180
  named types. The 2026-10-06 numbers were 2,039 / 640 / 3,106.
- **Step 2 first: structural `clone()`** for the `Copy` kinds. `x.clone()` on
  a `fn` pointer, a closure of `Copy` captures or an anonymous record of
  `Copy` fields expands to its receiver, the copy
  (`_try_structural_copy_clone`, `src/evaluator/calls/function.yo`, through
  `ExprInfo.macro_expansion`). A first version dispatched to a synthesized
  `__yo_return_self` method entry; its call bodies failed to transpile. A
  record or closure that is `Clone` but not `Copy` had no `clone()` until
  2026-10-14, when the field-wise clone landed (Generation A's "Structural
  `Copy` and `Clone`" bullet above;
  `issues/fixed/structural-clone-has-no-clone-method-on-records-closures-and-fn-pointers.md`).
- **The sweep:** `derive(T, Copy, Clone)` on about 165 named types in `src/`,
  `std/` and `tests/`, driven by the audit's `needs=` list. Generic types get
  a conditional pair, `derive(generic(T : Type), where(T <: Clone), G(T),
  Clone)` and the same under `T <: Copy` (`Range`, `Reverse`, the iterator
  adapters, and test types). A derive is an ordered statement, so the
  prelude types declared above the derive rules (`Pragma`, `Allocator`,
  `Ordering`, `Range`, `Reverse`) take theirs after `Result`'s `Copy` impl;
  `Allocator.ctx` is a `?*void`, whose clone needs `Option`'s `Clone` impl
  registered first. `IpAddr`'s and `SocketAddr`'s hand-written `Clone`
  impls were deleted, because a `Copy` type's `Clone` is derived.
- **Left for the flip, measured after the sweep** (`src/` 355 sites,
  `std/` 51, `tests/` 996, nearly all of them the first group):
  - **Control-bound records are never `Clone`.** `Exception` (1,359 sites)
    and `IoExn` (775) hold a `ctl` handler, and no function may return a
    control-bound type, so `clone()` cannot exist for them; the same holds
    for effect records like `tests/algebraic_effects.test.yo`'s `Eff`. The
    flip must leave them outside the predicate, with compile-time-only
    types, so they keep copying implicitly (they are only ever passed
    downward). A C opaque type (`__yo_thread_t`) needs the same exemption.
  - **`Io` waits for a seed carrying this PR.** Its fields are `fn`
    pointers, and its derived `Clone` calls `.clone()` on them, which the
    v0.2.54 seed (compiling `src/` against this std) cannot dispatch. Making
    the derive rule copy such fields instead was tried and backed out: asking
    a field type for `Copy` during a derive answers before a later
    `impl(T, Copy())` registers, and the answer sticks
    (`tests/copy_trait.test.yo`'s `_CtSeg`), while `Type.get_info(T)` on an
    abstract `T` cannot fold.
  - **Function-local types could not opt in.** A `derive` inside a
    function body was a silent no-op
    (`issues/fixed/a-derive-inside-a-function-body-is-silently-ignored.md`,
    S2; fixed 2026-10-08 in #1270), so `Point1`, `Color`,
    `EvenNumber`, `Cell` and `Inner` in the language tests take their local
    `derive(T, Copy, Clone)` with the flip.
  - **The `markdown_yo` dependency** has its own plain-data types
    (`ParentType`, `InlineType`, `InlineToken`, `AbbrEntry`, `Delimiter`,
    `LinkMarker`, `_SQEntry`). They need `derive(T, Copy, Clone)` upstream
    before the flip, or `yo build` of the compiler breaks.

**Generation B as built, part 2: the flip (2026-10-09).**
- **The predicate.** `type_requires_explicit_copy(T)` is
  `type_is_move_only(T) || _plain_data_lacks_copy(T)`
  (`src/types/utils.yo`). The second asks `Copy` of a plain-data type through
  a hook, `type_lacks_copy_for_flip` (`src/evaluator/trait_checking.yo`),
  memoized by `type_key` under a trait-impl epoch that every impl registration
  bumps. These types answer "not lacking", so they keep copying implicitly:
  - compile-time-only types;
  - control-bound records (`Exception`, `IoExn`, effect records);
  - C opaque types;
  - unions (they copy their bits, and `derive` cannot give them `Copy`);
  - refinements, which copy as their base;
  - a type that still mentions a type variable, resolved or not. It is judged
    per instantiation. Asking `Copy` of `Option(U)` with `U` resolved binds the
    impl's `T` to the variable, not its resolution, so a resolved variable is
    skipped too.
- **Ownership, not drops.** A plain-data type lacking `Copy` is owner-tracked
  like a move-only value: `type_contains_rc_type` answers true for it, so a
  call or constructor result transfers and a named local is consumed by a
  move. Its compile-time value is kept: only a value holding a cell is
  runtime-only (`attach_temp_variable_to_expr`). Codegen keeps the pre-flip
  predicates (`type_contains_rc_cell_or_move_only`, `type_is_move_only`),
  because a flip-only value has nothing to drop or dup. The first version
  shared the predicate, and a fieldless enum (a C int) got a `.tag` switch.
- **Inside a derive.** While a `derive` that includes `Copy` is evaluated, its
  target counts as `Copy` (`push_copy_pending`), because its `Clone` impl is
  registered first, and a derived newtype `clone()` (`Self(self.n.clone())`)
  copies the target.
- **The sweep, part 2.** `YO_FLIP_REPORT=1` turns the flip off and prints each
  type it would make explicit-copy, so one pass over a tree lists every type a
  sweep still needs. It found what part 1's audit could not see: copies in
  compile-time function results (`layout_of`'s `Layout`), returned `match`
  bindings (`Decoded`), and copies inside generic std bodies. Derives were
  added in std (about 40, plus conditional pairs on `MaybeUninit`,
  `RangeInclusive` and the iterator adapters), the compiler (15) and the tests
  (about 230, many function-local, which #1270 made possible).
  - `_ArrayIter` takes hand-written conditional impls, and `IterPeekable` none:
    a generic derive could not find a field's conditional impl under its own
    `where`
    (`issues/fixed/a-generic-derive-cannot-clone-a-field-whose-type-is-a-generic-container-of-its-parameter.md`,
    fixed 2026-10-17; `IterPeekable`'s `Clone` waits for a seed that carries
    the fix, `plans/backlog/SEED_VERSION_AUTOMATION.md`, and its `Copy` on
    `issues/fixed/2026-10-17-a-generic-copy-impl-rejects-a-field-that-is-a-conditional-copy-container-of-its-parameter.md`).
  - `markdown_yo` took its 11 derives upstream (v0.0.11).
- **std that moved instead of copying.** The iterator consumers and adapters
  take `sink(self)`, and adapters `sink` the iterator or closure they store.
  Before, `iter := self` copied a borrowed receiver, so no non-`Copy` iterator
  could be folded. The arena's locked state holds an `atomic_bool`, so it is not
  `Copy`: its fields are read through the pointer, under the lock.
- **Diagnostics.** The E0901 note for a flip-only type names
  `derive(T, Copy, Clone)` and `.clone()`.
- **The gap until V3b: a collection of a non-`Copy` plain type.** std's
  storing APIs take their value by-value (`push(value : T)`,
  `insert(key : K, value : V)`, `Mutex.new(value : T)`), and a by-value
  parameter borrows, so storing it copies. For a plain type without `Copy`
  that copy is E0901 at the instantiation (with the std note at the user's
  call), as `push` of a `Dispose` type already was. `sink` cannot fix it here:
  a `sink` argument always moves, so `xs.push(s)` would consume an `Rc` or
  `String` the caller keeps using today. V3b's flip makes plain parameters
  owning, which closes it. Until then a plain element type takes
  `derive(T, Copy, Clone)`.
- **Step 5.** Its tests are in `tests/copy_trait.test.yo`.

**Generation B as built, part 3: `MoveOnly` deleted (2026-10-09).**
- The prelude marker is gone, along with every compiler arm that read it
  (the marker list, the structural `MoveOnly` rule in `type_implements_trait`,
  the receiver-kind gate, the `!(MoveOnly)` rejection, the declaration
  registry's second trait name).
- Move-only is now a `Dispose` value type, or a value aggregate holding one
  (the existing derivation, `type_is_move_only`), or a plain value type that
  is neither `Copy` nor `Clone`. A token that must stay unique declares
  neither. The E0901 note calls the second kind move-only ("neither `Copy`
  nor `Clone`") and offers no `.clone()` (`type_lacks_clone`, a hook the trait
  checker installs).
- Tests assert `Copy`/`Clone` facts in place of `Type.impls(T, MoveOnly)`.
  The rewrite found that a conditional `Clone` impl answers yes for a type
  argument without `Clone`
  (`issues/fixed/a-conditional-clone-impl-answers-yes-for-a-type-argument-without-clone.md`,
  S2, predates decision 36): the trait predicate enforced a failed `where`
  bound only for a marker trait. A bound whose trait names none of the impl's
  own type parameters (`T <: Clone`) is now enforced too, so
  `Type.impls(Option(X), Clone)` is false for an `X` without `Clone`.

### V2: the collections become values

**V2a — DONE 2026-10-05 (#1204).**
- **Mutators.** Every mutator of `ArrayList`, `HashMap`, `HashSet`,
  `Deque`, `BTreeMap`, `LinkedList`, `PriorityQueue`, `HeaderMap`,
  `StringBuilder` and `OrderedMap` takes `self : &mut Self`.
  - `StringBuilder.to_string` is one of them: it detaches the buffer.
  - `spare_capacity`, `assume_init`, `extend_from_ptr` and `get_entry_ptr`
    take `self : &mut Self`.
  - `ptr()` and `iter()` stay read pointers for now; V2b needs an
    `iter_mut(self : &mut Self)` split — and `iter()`'s own post-V2b shape is
    decided by decision 39 (index-based; the pointer form moves under
    `pragma(Pragma.AllowUnsafe)` beside `ptr()`).
  - `Dispose.dispose` receivers are exempt.
- **The audit** (`YO_AUDIT_INOUT_BORROW=1`, `src/evaluator/exprs/assignment.yo`)
  lists collection writes through borrowed places, with
  `[inout-borrow-unresolved]` and `[inout-borrow-capture]` tags. The
  `audit-inout-borrow-lists-collection-writes` cli-case pins it.
  - An unresolved mask (`all`) counts as a write (`d3_check_pending`).
  - Raw-pointer stores through `unsafe(...)` are followed.
  - In `src/` and `std/` the sites went from 957 to 20. The 20 write the
    payload lists of the compiler's `ref(enum)` trees, which belong to V4.
- **Shared on purpose.** Lists held twice on purpose became explicit
  handles: `ExprInfoTable`'s data, the `CodeGenContext`/`Emitter`
  declared-name sets, the http carry, and the await and effect-analysis
  side maps.

**V2b: unique buffers and the explicit-copy kind** (Generation A for the
compiler; the std shapes are plain structs the seed lowers):
- **Projections first** (decision 24), with decision 25's projection step
  and `Index` re-expressed: `index` returns `&Self.Output` from
  `self : &Self`, and `IndexMut(Idx)` is added —
  `index_mut : (fn(self : &mut Self, idx : Idx) -> &mut Self.Output)` —
  dispatching element assignment and write-through (decision 34, confirmed
  2026-10-11). `IndexUnchecked` splits identically in the same PR
  (read half `self : &Self -> &Self.Output`, an unchecked-write twin,
  both under `pragma(AllowUnsafe)`).
  - `String`'s byte index stays read-only (`Index` only).
  - `plans/reference/INDEX_TRAIT.md` gets the amendment, dropping its
    "No `IndexMut`" position.
  - **As built, Generation A (feat/vbd-v2b-index-mut, the compiler):**
    - **Projections.** A function type may end `-> &T` or `-> &mut T`
      (`FuncMeta.result_is_ref`, with `result_is_mut_ref` telling the
      modes apart), labeled or not. Nesting one in `comptime(...)` or in
      another borrow is an error. The body yields its place with the sigil
      of the result's mode (`&self.a`, `&mut self.rows(i)`). Each result
      position becomes a marked `addr_of(place)` before evaluation
      (`rewrite_projection_tails`, `src/expr.yo`): the block tail, every
      `cond`/`match` arm and every `return(...)`. The function then
      returns `T*` through the pre-existing ref-return lowering.
    - **The root rule (R3, first cut).** At the marker,
      `evaluate_address_call` checks that the place is rooted at one of the
      projection's own borrow parameters, through field steps, element
      accesses and raw-pointer derefs. A `&mut` result needs a `&mut`
      parameter, and a sigil whose mode differs from the result's is an
      error. A raw `*T` result passes the type check, and only an
      `AllowUnsafe` file can produce one; that is std's buffer form.
      Re-pointing (decision 25's projection step) and pattern bindings of a
      parameter are not roots yet.
    - **ABI.** A projection's `&T` parameters are passed by pointer
      (decision 34's `const T*` choice, `fn_param_is_ptr_borrow` /
      `fn_abi_param_is_ptr` in `src/types/utils.yo`). They bind as
      non-reassignable references, the shape of a `&` capture, so every
      write through one is E0908. Without this, a `&Self` receiver holding
      its element inline (`Array(T, N)`, a struct's fields) returned a
      pointer into the callee's copy.
    - **The split.** The subscript dispatch accepts both `index` shapes
      (`_index_shape_of`). Every write position re-dispatches an element
      access that resolved to a read projection to the receiver's
      `index_mut` (`promote_index_places_for_write`). The write positions
      are the `=` target and its field and nested-element steps, a `&mut`
      argument or receiver, `addr_of`, a `&mut` local borrow, and a `&mut`
      projection's result. The errors are a missing `index_mut`, a
      read-only receiver (E0908), and an `Output` mismatch. The pre-V2b
      `-> *Self.Output` method serves reads and writes as before. Yo has no
      compound assignment: `x(i) = (x(i) + 1)` is a read dispatch and then
      a write dispatch. A nested element receiver (`g(i)(j)`) is no longer
      spilled to a temporary in codegen, so the outer write reaches the
      container.
    - **Generic projections.** A specialized projection body, its
      `return(&place)` and an all-arms-return `cond`/`match` are typed
      against `*(T)`, and so is a `return(...)` argument. The unwind,
      escape-check and scope-result (`__yo_scope_ret`) paths in codegen
      emit the `T*` result type. Three bugs surfaced on the way, each fixed
      with a test in `tests/index.test.yo`:
      `issues/fixed/a-swallowed-index-specialization-leaks-its-function-context.md`,
      `issues/fixed/a-projections-scope-result-temporary-is-typed-as-its-element.md`
      and `issues/fixed/an-abandoned-impl-leaks-its-working-trait-bindings.md`.
    - **Safe code.** A projection's own `*(T)` result is not a raw-pointer
      value for the safe-code gate, so a safe file may declare
      projections.
    - **`IndexUnchecked`.** The twin recorder accepts both result shapes.
      A promoted write drops the read twin and looks for
      `IndexUncheckedMut.index_unchecked_mut`.
    - **Direct projection calls (#1368).** A
      projection called by name (`t.index(i)`, `Trio.index(&t, i)`,
      `first(&t)`) yields its place; a call through a function value is
      still an error. The subscript dispatch still looks `index` /
      `index_mut` up by name; keying it on the prelude traits (declared by
      Generation B, #1361) is not part of this step. `index_unchecked`
      stays out of safe code's reach: its result is a raw `*T` (#1377), not
      a projection, so a direct call yields the raw-pointer value the
      safe-code gate rejects.
      - **Recognition.** A call whose evaluated callee's type is a
        projection, and which is not a subscript, is a projection call of
        that mode (`projection_call_mode_of` in the evaluator,
        `call_projection_mode` in codegen). `evaluate_function_call`
        re-attaches its temp as non-owning (`_stamp_projection_call`), so a
        by-value use dups the element (as a read of `xs(i)` does) and
        nothing drops the place. Codegen emits the call as the place,
        `(*f(args))`, never a `T` temp; `&`-folding (`_apply_ref_amp`,
        `addr_of`, the subscript's receiver, a local borrow) takes its
        pointer back. A method the receiver-method dispatch resolves (every
        generic impl's, `xs.index(i)` on `ArrayList(T)`) leaves its `.`
        callee untyped and records its type under the call's id
        (`record_method_callee_type`): recognition falls back to that record
        (`projection_call_callee_type`), and the method-dispatch emitter
        yields the place too
        (`issues/fixed/2026-10-15-a-direct-projection-method-call-bound-to-a-local-reaches-the-c-compiler.md`).
      - **Positions.** An operand reads through it. A receiver and a
        `&T`/`&mut T` argument lend it bare (a call result is not a named
        place, so E0914 does not apply); a bare `&mut` argument is
        write-promoted on both argument paths (the known-function arm of
        `_evaluate_function_call_unanchored` and
        `check_if_function_parameter_matches_argument`), so a read
        projection's place there is E0908. `r := call` binds a local borrow of
        the result's mode (`_bind_projection_result`), declared
        `T* r = f(...)`; the block look-ahead is armed for every
        `name := call(...)` statement, since only the evaluated callee
        tells. `(v : T) = call` copies the value out. A `&mut`
        projection's call is the left of `=` (`t.index_mut(i) = v`): with
        `&T` not yet a type (decision 43), a place is written without `.*`,
        as `y = v` writes through a `&mut` local today; decision 43 step 2
        moves both to `.*`.
      - **The root rule (R3, first cut).** The callee's signature does not
        say which borrowed argument the place comes from, so the result is
        rooted at all of them (`projection_call_root_args`), the receiver
        included; a `&mut` projection's at its `&mut` arguments, which its
        body's root rule guarantees. A binding freezes each root place
        (`&`: no write or move; `&mut`: no access except through the
        binding; E0911) for its live range, never leaves the function
        (E0912), and is rejected when a root is a temporary. A `&`
        projection's place is read-only at every write position
        (`promote_index_places_for_write`: the `=` target, a `&mut`
        receiver or argument, `addr_of`; E0908). A projection may yield
        another projection's place when that call's borrowed arguments are
        rooted at its own parameters (`_projection_call_root_error`), a
        `&mut` result only a `&mut` projection's.
      - **Not covered yet.** Conflicts inside one statement through a
        projection call's argument (`f(t.index_mut(0), &t)`: the
        call-site lend check reads named places, not call results); a
        binding whose root crosses a reference cell is frozen statically
        but takes no runtime pin of the cell; per-parameter roots wait for
        decision 43's `depends` clause.
    - **Tests.** `tests/index.test.yo`, with local `VIndex`/`VIndexMut`
      traits in the V2b shapes, and its "V2b: a projection call is …"
      tests for each direct-call position, the root freezes and the
      rejections. `tests/ref_return_ban.test.yo` and
      `tests/borrow_spelling.test.yo` now accept a projection and reject a
      borrow result whose body yields a value.
  - **Generation B (waits for a seed carrying Generation A; v0.2.59 bans
    `-> &T`, so the prelude cannot declare it).** The prelude's `Index`
    switches to `self : &Self -> &Self.Output`. `IndexMut` and
    `IndexUncheckedMut` are added, and `IndexUnchecked` becomes the read
    half. Every impl splits: `Array`, `ArrayList`, `Deque`, `LinkedList`,
    `HashMap`, `BTreeMap` and `JsonValue`. `String` gains a read-only
    `Index(usize)` with `Output : u8`, and the "String — no `Index(usize)`"
    section of `docs/*/INDEX_TRAIT.md` and `tests/string/string.test.yo`'s
    byte-place test move with it. Dispatch then keys on the prelude traits.
    The draft is branch feat/vbd-v2b-index-mut-genb. Checking it with the
    Generation A compiler found one prerequisite: `Clone.clone` and
    `ToString.to_string` took `self : &mut Self`, so `xs(i).clone()` through
    a `&` container became a write and E0908. Both now take `self : &Self`,
    as in Rust (`issues/fixed/clone-and-to-string-take-their-receiver-mutably.md`,
    landed 2026-10-13 ahead of the switch; the sweep was not seed-gated).
    The audit of every other std trait receiver followed: `Hash.hash`,
    `Hasher.finish`, `Debug.debug_string`, `Format.format`,
    `ToJson.to_json` and `Error.source` only read their receiver and now
    take `self : &Self`, and `hash_one`/`HashMap._hash` borrow their value
    with `&`; `Hasher.write*`, `Iterator.next`/`next_back` and
    `log.Sink.write_line` write and keep `&mut Self`, and `Index`,
    `IndexUnchecked` and `ComptimeIndex` are this switch's own change
    (`issues/fixed/hash-debug-format-to-json-and-source-take-their-receiver-mutably.md`,
    2026-10-13; not seed-gated either).
  - **As built, Generation B (2026-10-14, #1361, after the v0.2.61 seed).**
    - **The prelude.** `Index(Idx)` is
      `index : (fn(self : &Self, idx : Idx) -> &Self.Output)`, `IndexMut(Idx)`
      is `index_mut : (fn(self : &mut Self, idx : Idx) -> &mut Self.Output)`,
      and `IndexUnchecked` / `IndexUncheckedMut` are the read and write twins
      of `Index(usize)` / `IndexMut(usize)`. `Array(T, N)` implements both.
    - **std.** `ArrayList`, `Deque`, `LinkedList`, `HashMap`, `BTreeMap` and
      `JsonValue` (by `String` key and by `usize`) implement `Index` and
      `IndexMut`; `ArrayList` also the two unchecked twins. The bodies stay
      std's buffer form (a raw `*T` result under `AllowUnsafe`). `HashMap`'s
      two halves hash with `_hash(&idx)`, the `&Self` hasher.
    - **`String`** implements `Index(usize)` with `Output : u8` and no
      `IndexMut`: `s(i)` reads a byte and panics past the end, and
      `s(i) = b` is an error naming `IndexMut`. `String`'s and `JsonValue`'s
      read halves reach the buffer through its pointer, because a `match`
      binding is not yet a projection root.
    - **Users.** A user `Index` impl in the pre-V2b shape
      (`self : &mut Self -> *Self.Output`) no longer conforms (E0602). The
      tests' impls moved to the split (`tests/index.test.yo`,
      `tests/unsafe_cast_rc_borrow.test.yo`,
      `tests/deferred_dup_return_single_eval.test.yo`): a type that is
      written through the subscript needs an `IndexMut` impl.
    - **`src/`.** A subscript write through a read-only binding is E0908
      now, though a writing method through the same binding of a `ref`
      collection still passes until unique buffers. Ten sites moved: two `&`
      parameters became `&mut` (`src/doc/builder.yo`), one `Option` match
      became `match(&mut got, …)` (`src/types/substitution.yo`), and seven
      pattern bindings below an `EvalValue`/`AstExpr` cell, which stay
      read-only copies, write through an owned local handle to the same list
      (`src/evaluator/module_loader.yo`, `src/evaluator/exprs/assignment.yo`,
      `src/evaluator/exprs/initialization_assignment.yo`). Unique buffers
      turn those handle copies into explicit moves or copies, so they will
      surface again there rather than silently write a copy. V2a's
      `YO_AUDIT_INOUT_BORROW` fixture drops its two subscript-write cases,
      which are E0908 now (`audit-inout-borrow-lists-collection-writes`).
    - **Not in this step.** The dispatch still looks `index` / `index_mut`
      up by name; keying it on the prelude traits waits for the direct
      projection calls (decision 24's remaining result positions). Once a
      projection can be called directly, `index_unchecked` must stay out of
      safe code's reach (today the subscript is its only path).
- **Unique buffers.**
  - `ArrayList(T)` owns a plain buffer, with `Dispose` (free) and `Trace`
    (visit each slot) on its private buffer type. The same goes for every
    collection and `String`. V3's landed gate makes `Trace` reference-only
    (`receiver_kind_trait_violation_msg`, `src/evaluator/trait_checking.yo`:
    "only a reference type may implement it"), so the same PR widens it to
    admit the private buffer types, which their owner traverses inline
    (stated 2026-10-07, second audit #1264 finding 12; §3.5 and this bullet
    assumed a value-type `Trace` the gate rejects).
  - `clone()` is deep and goes through the source's owner (§3.11).
  - Tests: a list built in an arena, relocated out with
    `clone_in(Allocator.global())`, after which `Arena.deinit` succeeds
    (2026-10-09, std/arena kept after review: a `clone()` under a global
    scope stays in the arena, §3.11). **(2026-10-24)** `std/arena` is
    deleted: the list is built in a counting allocator defined in the test,
    whose count is zero once the source is dropped.
  - **As-built plan (2026-10-14, branch feat/vbd-v2b-unique-buffers).**
    - **Unique buffers and the explicit-copy kind are one step.** Measured
      with the v0.2.62 seed on a value
      `struct(_ptr : ?*u8, _length : usize)` with `Dispose` and `Clone`:
      `t := s; s.len()` is already E0901 ("`s` is move-only … `Buf.clone(s)`
      copies it"), and `x := h.b` through `h : &Holder` is E0901 (no partial
      moves). V3's move checker and decision 36's flip classify any value
      that owns a buffer, so the moment `ArrayList` stops being
      `ref(struct(...))` every implicit copy of a list or a `String` is an
      error. No intermediate kind exists in which `t := s` silently deep
      copies, and none is added: it would hide an O(n) copy at every site
      that is a count bump today.
    - **The representation (Generation B).** `ArrayList(T)` is the plain
      value `struct(_ptr : ?*T, _length : usize, _capacity : usize)`, Rust's
      `Vec` layout. The fields and the `_CAP_TAG` owner bit stay as they are,
      and only the `ref(...)` wrapper goes. `Dispose` (drop the elements,
      free the block) and `Trace` (visit each slot) sit on `ArrayList`
      itself: the list is the buffer, so a separate private buffer type
      would only double every field path. A collection with several blocks
      may still keep a private buffer type, decided per collection.
      `String` becomes `newtype(_bytes : ArrayList(u8))`: an empty list
      owns no block, so the `Option` adds nothing. The other collections
      take the same recipe.
      - **Sizes.** `ArrayList` and `String` grow from one pointer to three
        words, and `Option(ArrayList(T))` to four. `_ptr` is nullable, so
        no niche is left, and the "Codegen" bullet's one-pointer niche below
        does not apply. `src/` has 359 `Option(String)`/`Option(ArrayList(...))`
        fields. In exchange, each non-empty list or string drops its 40-byte
        counted cell (malloc's 48-byte class), one allocation and one
        pointer hop per element access.
    - **What changes for `t := s`.** Today it is +1 on a shared cell. After
      Generation B it moves the three words when `s` is dead, and is E0901
      naming `s.clone()` or the borrow `t := &s` when `s` is used again. A
      `ref` handle (`TypeValue`, `AstExpr`, `Environment`, …) holding a list
      is unaffected: copying the handle copies no list.
    - **The migration surface.** §6's 2026-10-05 audit counted `String`
      1,614 / 210 / 101, `ArrayList` 1,303 / 80 / 105 and the other
      collections 76 / 21 / 6 copies in `src/` / `std/` / `tests/`. Three
      std shapes change with them:
      - decision 20's accessors: `get(i) -> Option(T)` copies the element
        out, so it is E0901 at a non-`Copy` instantiation. Callers read
        `xs(i)` in place, or call `get_cloned(i)`;
      - decision 39's iterators: `iter()` stores its receiver, which is a
        count bump today and a move after. The borrowed `for` becomes an
        index walk over a `&mut` local borrow of the container, so a write to
        the container inside the body is decision 18's static exclusivity
        error, not a runtime flag. `for(xs, …)` consumes `xs`, and
        `for(&xs, …)` reads it;
      - entry and iterator types that hold a map handle (`HashMapEntry`,
        `HashMapIter`) borrow instead, with decision 20's `with` shapes.
    - **The Generation A/B split.**
      - **Generation A** (std's collections unchanged), in two PRs:
        - **A1, the seed-gated compiler support** (this branch). The seed
          must carry it before std can use it.
          - The `Trace` gate admits a value struct that owns a heap buffer
            (`value_type_owns_buffer`: a `?*E` field). The holder's inline
            walk calls that value's `trace` (`_traverse_value`,
            `src/codegen/functions/constructors.yo`), and the trace
            monomorphization pass covers such values.
          - The cycle walk (`_type_refs_back_to_cyclic`) and the reach walk
            (`type_reaches_non_atomic_cell`) see through a value's `?*E`
            field to `E`, as they already did for a `ref` container. A value
            whose buffer holds itself again is cut by the instantiation's
            key. A value struct is `Acyclic` only if every buffer element
            that reaches a cell is. The definition-time derive and the trait
            checker's on-demand re-derivation check one list
            (`value_acyclic_obligations`); the field alone cannot decide it,
            because `*T` is unconditionally `Acyclic`.
          - The safe-code raw-view gate (`type_representation_contains_raw_ptr`)
            treats a buffer-owning value that declares its own destructor
            (`value_type_owns_buffer_outright`) as it treats `Box`: it carries
            what its elements carry. Without this, every safe signature naming
            a flipped `ArrayList` or `String` is rejected, which the first
            seed probe of the flipped std showed (`std/encoding/utf8.yo`'s
            `bytes : &ArrayList(u8)`).
          - The borrow-flag builtins lower to nothing on a value-rooted
            operand (§3.10's split by path), read through a call-site `&`
            marker. They used to emit
            `(void*)<struct>`, which is invalid C
            (`issues/fixed/2026-10-14-a-borrow-flag-builtin-on-a-value-rooted-place-emits-invalid-c.md`).
          - Tests: `tests/cycle_collector.test.yo` (a cycle closed through
            a buffer-owning value's slots is collected; `Acyclic` follows the
            elements; a value without a buffer still cannot implement
            `Trace`), `tests/move_only.test.yo` (a safe signature names a
            buffer owner) and `tests/for_macro_borrow.test.yo`, over the
            fixture `tests/fixtures/owned_buffer.yo`.
        - **A2, the migration** (stacked branch
          feat/vbd-v2b-explicit-copy-migration; run with the tree compiler,
          so not seed-gated). `yo fix --migrate explicit-copy` inserts
          `.clone()` at the copies `YO_AUDIT_IMPLICIT_COPY` lists for
          `String`, the collections and the value aggregates that hold them.
          It runs on the tree before the flip, where those copies are still
          legal. The copy then becomes independent. Where the program relied
          on the two aliases seeing each other's writes (`l := m(k);
          l.push(x)`, or an accessor returning a list that the caller then
          mutates), that is a behavior change. So a site whose source or
          destination is written after the copy is listed, not rewritten.
          The writes that escape the function (a stored, passed or returned
          copy) remain invisible to it.
          `--dry-run` on the tree (2026-10-15, A2 on develop fceb684a1):

          | tree | inserted | `return` | `field-store` | `param` | `binding` | `assign` | left as written (written after) |
          | --- | --- | --- | --- | --- | --- | --- | --- |
          | `src/` | 3,761 | 1,931 | 1,120 | 330 | 282 | 98 | 644 (629) |
          | `std/` | 205 | 94 | 47 | 18 | 37 | 9 | 97 (88) |

          A run of `src/` takes 3 min 25 s. The 717 written-after sites are
          Generation B's hand edits, with the flip's E0901 naming any the
          migration could not see.
      - **Generation B** (on a seed carrying Generation A, after v0.2.63;
        the seed compiles `src/` against the tree's std, so the sweep lands
        with the flip): first `ArrayList` and `String` together, since
        `String` wraps `ArrayList(u8)` and the two carry about 95% of the
        sites. The other collections follow, and `Dyn`'s unique cell
        (decision 7) last, because codegen owns its layout. The order
        within the PR: run the migration with the old std, flip std, fix the
        remaining errors by hand, then add decision 27's lint.
      - **It closes an S1.** A write through a `String` copy reaches the
        original only when the original was non-empty
        (`issues/fixed/a-write-through-a-string-copy-is-lost-when-the-string-was-empty.md`,
        re-triaged 2026-10-14: the local, by-value-parameter and field-copy
        shapes all still split). It closes with the flip. Each of those
        copies then moves or is E0901, and Generation B carries its test.
        No earlier fix exists: copy-on-write and allocate-on-empty are
        rejected (`plans/archive/STRING_VALUE_SEMANTICS.md` §0). A predicate clause
        that makes buffer owners explicit-copy before the representation
        changes is the same flip, with the same sweep.
      - **Dependency.** Generation B needs V2b's `Index` split, landed in
        #1361: with `index(self : &mut Self, …)` every read of a value list
        through a `&` binding was E0908. Direct projection calls
        (feat/vbd-v2b-projection-calls) are independent of this work.
    - **Expected RC and allocation effect (measured at Generation B).** No
      count is touched on a `String` or collection, so their share of the
      evaluator's RC inc/dec profile (20 s at v0.2.50, 34 s at v0.2.61 in
      `check ./src`) goes to zero. The share left belongs to the `ref`
      trees until V4/V5. Each non-empty list or string makes one allocation
      instead of two, and a copy that stays after the sweep becomes an
      O(n) clone that was a count bump before. Decision 27 elides clones
      whose source is dead, and the lint flags the rest. Generation A alone
      changes no timing.
- **The explicit-copy kind is switched on** for `String`, the collections
  and `Dyn` (decision 7), with the migration that the §6 measurement sized:
  - `yo fix` inserts `.clone()` where a copy is wanted, and the diagnostics
    name a move or a borrow where one fits;
  - decision 26 for this kind;
  - decision 27's elision and lint;
  - decision 28's value-root rule;
  - the borrowed-`for` guard split by path (§3.10).
- **Codegen.** `Option(struct(one buffer field))` keeps the one-pointer
  niche, or `Option(ArrayList(T))` fields in `src/` grow by a word.
- **E0908** covers the collections as value aggregates.
- **The verifier** drops `distinct` and the list-alias tracking, and
  `Rc(ArrayList)` parameters are outside-subset.
- **Blockers found by V2a that its audit cannot reach:**
  - **Tree payload lists written in place.** `TypeValue.SomeT`/`TraitT`
    constraint lists, `AstExpr` call arguments, the comptime-place model
    (`ComptimeRef`/`PtrVal`/`Variable.value`) and `module_loader`'s cached
    `StructVal`/`Struct` arrays. Each becomes `Rc(ArrayList(...))` or is
    rebuilt, with V4.
  - **`EvalContext`'s eight collection fields** copied by
    `copy_eval_context`/`create_function_body_evaluation_context`
    (`captured_variables`, `own_consumed_captures`,
    `function_return_impl_concrete_type`,
    `currently_specializing_function_stack`, `doc_comment_lookup`,
    `comptime_fn_caches`, `current_impl_trait_field_labels/_types`). Each
    becomes an `Rc`, or is decided to be a snapshot.
  - **`__yo_ptr_eq(hit.cap_vals, cap_vals)`** (`src/env.yo`) compares handle
    identity.
  - **A write through a local copied out of a map** (`l := m(k);
    l.push(x)`) is E0901 under the kind unless it is a borrow
    (`l := &mut m(k)`), so it needs no separate audit.
- **Tests:**
  - the `Bag` program of §1;
  - every collection's copy, move and clone;
  - the collector with `Rc` nodes in a list;
  - `tests/collections*`, `tests/cycle_collector` and `tests/iso`.
- **Measured:** `check ./src` time and stage-2 RSS.

**V2b unique buffers — Generation B: PR sequence (planned 2026-10-16).**
The as-built plan above stays the design. This section turns its one
Generation B paragraph into PRs that later agents can take one at a time. It
was written from counts (grep, reading std and the #1385 branch); no
migration, `check`, `build` or `test` was run for it. Where a number needs a
heavy run, the command is given in item 2.

1. **When it starts, and what must already be true.**
   - v0.2.64 is the seed (`SEED_VERSION`). It carries A1 (#1384, already in
     v0.2.63), decision 47's `mut(` parser and A5's `__yo_waker_clone`.
   - Decision 47 globals Generation B has landed (handover §2.3, "Generation
     B"): `is_global_mut_rule_exempt` no longer covers globals (it stays
     for decision 47's locals step until its Generation B), so std and src
     are judged by E0916/E0917 on globals like user code. Every count below assumes it.
   - #1385 (A2, `yo fix --migrate explicit-copy`) has landed (handover §4
     step 8). The tree-built compiler runs the migration; the seed does not
     need it, because `.clone()` is valid in every seed.
   - **The rule that orders everything.** CI's stage 1 is the seed compiling
     the tree's `src/` against the tree's `std/`. A source edit that is valid
     both before and after the flip (an inserted `.clone()`, `get_cloned`, a
     `RefCell` global) can land early, on its own Tier 1. Only what needs the
     flipped representation lands with a flip. So each flip PR is small, and
     the bulk of the work lands before it while the collections are still
     `ref`.
   - **A compiler feature that std or src uses must be in the seed first.**
     Every PR below is either std/src-only (no seed gate) or a compiler
     Generation A whose use waits for the next release. B0 and B12 are the
     only seed-gated ones.

2. **Measured and counted inputs.**

   | Input | `src/` | `std/` | `tests/` | Source |
   | --- | ---: | ---: | ---: | --- |
   | A2 insertions (dry run, 2026-10-15) | 3,761 | 205 | not run | #1385's plan commit `d583b595c` |
   | of which `return` / `field-store` / `param` / `binding` / `assign` | 1,931 / 1,120 / 330 / 282 / 98 | 94 / 47 / 18 / 37 / 9 | | same |
   | A2 left as written (written after) | 644 (629) | 97 (88) | not run | same |
   | §6 audit, `String` / `ArrayList` / other collections / `Dyn` copies | 1,614 / 1,303 / 76 / 9 | 210 / 80 / 21 / 6 | 101 / 105 / 6 / 8 | §6 item 1 (2026-10-05) |
   | `match` bindings of an owned temporary (7 of 11 sampled unwrap a copying accessor) | 3,314 | 183 | 52 | §6 item 1 |
   | `.get(` calls, all element types | 6,974 | 217 | 939 | grep |
   | `get`/`first`/`last`/`front`/`back`/`peek`/`get_key_value` calls | | 246 | | grep; `string.yo` 44, `json.yo` 38, `array_list.yo` 18, `ordered_map.yo` 12 |
   | `for(` all / `for(&mut` / `for(&` | 27 / 13 / 3 | 31 / 10 / 1 | 177 / 57 / 6 | grep, approximate |
   | `.into_iter()` / `.iter()` / `.entry(` | 27 / 5 / 0 | 10 / 15 / 5 | 63 / 28 / 17 | grep |
   | module-level `ArrayList`/`HashMap`/`HashSet` globals (handle globals today) | 353 (126 / 191 / 36), ~1,570 uses in 66 files | 0 | 24 | grep at column 0; `src/expr_info.yo` alone has 64 |
   | `Option(String)`/`Option(ArrayList(...))` field lines | 359 | 14 | 167 | grep (`^\s+name : Option(String\|ArrayList(`) |
   | plain `String` / `ArrayList` / `HashMap`+`HashSet` field lines | 377 / 604 / 125 | | | grep, upper bound (multi-line parameter lists match too) |
   | mentions of `HashMap` / `HashSet` / `BTreeMap` / `Deque` / `LinkedList` / `OrderedMap` / `PriorityQueue` / `HeaderMap` / `StringBuilder` | 978 / 444 / 3 / 4 / 3 / 2 / 2 / 1 / 73 | 111 / 39 / 28 / 28 / 21 / 23 / 14 / 19 / 32 | 298 / 167 / 86 / 113 / 153 / 47 / 48 / 12 / 89 | grep `-w` |
   | `markdown_yo` (v0.0.16 checkout): `ArrayList` / `String` mentions, `.get(` | | | | 255 / 142 / 9; no module-level collection global |

   Facts read from the tree that shape the PRs:
   - `String :: newtype(_bytes : Option(ArrayList(u8)))`
     (`std/string/string.yo:99`); `string.yo` names `_bytes` 223 times. The
     codegen and the C runtime know neither layout (no `_length`/`_ptr`
     access in `src/codegen`), so the flip is a std change the v0.2.64 seed
     can compile.
   - `ArrayList`, `Deque`, `HashMap`, `HashSet`, `BTreeMap`, `OrderedMap`,
     `PriorityQueue`, `LinkedList` (and its `Node`), `StringBuilder` and
     `HeaderMap` are `ref(struct(...))`. `BTreeMap`, `PriorityQueue`,
     `StringBuilder` and `HeaderMap` wrap one `ArrayList`; `HashSet` wraps
     one `HashMap`; `OrderedMap` wraps a `HashMap` and an `ArrayList`.
     `JsonValue` is a value enum whose `Array` and `Object` payloads are
     `ArrayList`s (`std/encoding/json.yo:126`), so it flips with `ArrayList`
     (596 `src/` mentions, mostly the LSP).
   - Flipping `ArrayList` alone flips `String`: a `newtype` holding a `Drop`
     value is move-only (`type_requires_explicit_copy`,
     `src/types/utils.yo:965`). So the two cannot be split, as the as-built
     plan says.
   - `ArrayList.get` copies the element out of `&Self`
     (`std/collections/array_list.yo:440`), and `ArrayList.clone` calls it.
     That is already E0901 for a move-only element
     (`issues/fixed/arraylist-clone-copies-elements-out-through-get.md`, S2), and
     after the flip it is E0901 for `ArrayList(String).clone()`. It must be
     fixed before the flip.
   - The value iterators hold a copy of their container
     (`ArrayListIter._list`, `HashMapIter._map`, `HashMapEntry._map`), and
     `into_iter(self : &Self)` stores `self`. The prelude's borrowed `for`
     binds `for_coll := coll` and `__borrow_guard(&for_coll)` stores another
     copy (`std/prelude.yo`, `for`). Each is a copy of the container after
     the flip.
   - `tests/global_lend.test.yo` shows that on a `mut(G)` global even
     `.len()` is E0916 (lines 122–125, the `thread_local(mut(...))` form
     too). So a collection global that is written cannot become `mut(G)`
     (open question 1).
   - Reference types cannot implement `Copy`
     (`src/evaluator/trait_checking.yo:779`), so decision 20's "`get` only
     for implicitly copyable `T`" cannot be a `where(T <: Copy)` bound while
     `ref` objects exist (open question 4).
   - The migration formats each rewritten file with the running binary's
     own formatter (`run_fmt`, in process), so it must be the tree-built
     binary: the seed lacks A2, and its formatter differs (GATE 6).

   Numbers that need a heavy run (each under `scripts/heavy-lock.sh`, with
   `B=yo-out/<target>/bin/yo` built from the tip, and output kept outside
   `/tmp` or removed after):
   - **N1, the A2 worklist by directory** (3 min 25 s for `src/`):

     ```bash
     $B fix ./src --migrate explicit-copy --dry-run --std-path ./std > xc-src.txt 2>&1
     $B fix ./std --migrate explicit-copy --dry-run --std-path ./std > xc-std.txt 2>&1
     grep -E 'written afterwards|left as written' xc-src.txt | sed -E 's#^fix: ([^:]+):.*#\1#' | xargs -n1 dirname | sort | uniq -c
     grep -E ': return: ' xc-src.txt | wc -l   # the return sites open question 2 re-routes
     ```

   - **N2, `tests/`**, one file per run. That was the workaround while a
     multi-file run mixed same-named generic impls
     (`issues/fixed/2026-10-15-yo-fix-over-several-files-applies-one-files-generic-impls-to-anothers-same-named-type.md`,
     fixed by #1430); one directory run works since:

     ```bash
     for f in $(git ls-files 'tests/*.yo' | grep -v '^tests/cli-cases/'); do
       $B fix "$f" --migrate explicit-copy --dry-run --std-path ./std >> xc-tests.txt 2>&1
     done
     grep -c 'would become' xc-tests.txt; grep -cE 'written afterwards|left as written' xc-tests.txt
     ```

   - **N3, `markdown_yo`:** clone `https://github.com/shd101wyy/markdown_yo`
     at the `yo.lock` pin, then
     `$B fix <scratch>/markdown_yo/src --migrate explicit-copy --dry-run --std-path ./std`.
   - **N4, the flip probe** (item 3, B8): the residual E0901 list.
   - **N5, the ratchets** (CI's method, the 2026-10-16 entry of
     `scripts/bootstrap/memory-ratchet.tsv`), taken `exclusive`:

     ```bash
     YO_MAIN_STACK_MB=4096 $B compile src/main.yo --optimize 2 --emit-c --skip-c-compiler --std-path ./std -o $T/stage2
     clang -std=c11 -fno-strict-aliasing -fwrapv -w -O2 $T/stage2.c $(pkg-config --cflags --libs openssl) -o $T/yo-stage2-libc
     cc -O2 -shared -fPIC -o $T/alloc_count.so scripts/bootstrap/alloc_count.c
     REPEAT=2 bash scripts/bootstrap/eval_work_ratchet.sh $T/yo-stage2-libc $T/alloc_count.so
     ```

     RSS: `bash scripts/bootstrap/memory_ratchet.sh <stage-2 binary>` on a
     mimalloc-linked stage 2.
   - **N6, the collection-global census:**
     `YO_AUDIT_GLOBAL_LEND=1 $B check ./src --std-path ./std 2> gl-src.err`,
     then count the `[global-lend]` and `[global-write]` lines per global
     for the 353 names of item 2's table.
   - **N7, the copying-accessor census:** the knob B6 adds.

3. **The PRs, in order.** Each names its scope, what it needs, what it
   flips, the E0901 surface it clears, its Tier 1 and what it moves. Tier 1
   follows `testing.instructions.md`, "Choosing a Tier 1 gate"; "in-process
   internal" means one
   `YO_TEST_IN_PROCESS=1 YO_TEST_MAX_RSS_MB=12000 yo test ./tests/internal --parallel 1`
   under an `exclusive` slot. Every PR also runs `check ./src`, `check ./std`
   (both `--std-path ./std`), the tree-built `fmt --check` on its changed
   files and `scripts/check-issue-refs.sh`, which are not repeated below.
   - **B0. `RefCell(T)`, Generation A** (§3.10, decision 41, decision 46
     step 1's `RefCell` bullet, pulled forward; open question 1).
     - **Status 2026-10-17: the cell landed as #1415** (decision 46
       Generation A, in v0.2.64): `std/sync/refcell` with `with` and
       `with_mut`. The expression-scoped `get()`/`get_mut()` projections
       and the binding ban are still pending. B5 does not wait for them
       (open question 1's verdict); they are a later ergonomic pass.
     - Scope: `std/sync` gains `RefCell(T)` with `with`, `with_mut` and the
       expression-scoped `get()`/`get_mut()` projections; the compiler
       learns the expression-scoped mark and the binding ban.
     - Needs: nothing. It can start now, in parallel with B1–B4.
     - Flips nothing. Seed-gated: src may use the projections only once a
       release carries B0 (v0.2.65 if B0 lands before that cut).
     - Tier 1: build; the new `tests/ref_cell.test.yo` (or the name §3.10
       gives); internal files importing the changed evaluator modules;
       cli-diff (a new diagnostic).
   - **B1 (a). The A2 sweep over `std/` and `src/`.**
     - Scope: `yo fix ./std --migrate explicit-copy` and
       `yo fix ./src --migrate explicit-copy` on the tip, with the
       tree-built binary (it formats each rewritten file itself).
     - First commit: open question 2's `return` split in
       `_ic_migrate_site` (`src/evaluator/utils.yo`), with a fixture line
       in `tests/cli-cases/fix-migrate-explicit-copy`.
     - Needs: #1385. Not seed-gated.
     - Flips nothing. Semantics are unchanged by construction (the
       written-after guard), but each insertion turns a count bump into an
       O(n) deep copy while the collections are still `ref`.
     - E0901 surface cleared in advance: about 3,761 `src/` and 205 `std/`
       future errors, fewer the `return` sites question 2 re-routes (N1).
     - Not one PR with B3/B4: B1 is regenerable and B3/B4 are judgment
       edits. Held together, a ~4,000-site diff would stay open for the
       days the hand edits take, and #1397, #1380, #1399 and decision 47's
       Generation B all touch `src/`. Land B1 in a short window instead:
       re-run the migration on the tip, gate, merge. On a conflict, take the
       tip's file and re-run the migration on it; never hand-merge an
       insertion.
     - Tier 1: build; `tests/collections/*.test.yo` and
       `tests/string/*.test.yo` one per call; `std/collections/hash_map.test.yo`,
       `std/collections/hash_set.test.yo`; in-process internal; cli-diff
       (line-pinned LSP goldens move when `fmt` rewraps a std line). Also
       run `scripts/bootstrap/fixpoint_only.sh`: it is not Tier 1, but a
       ~4,000-site src change is cheaper to verify than to fix forward.
     - Ratchet: measure N5. The allocation count is expected to RISE here
       (deep copies). Move `check_src_main_alloc_calls` if it leaves ±5%,
       with a dated comment naming this PR.
     - **PARKED 2026-10-19: the sweeps are measured ~80–100x too slow to
       land; the copies are genuine, so representation work precedes any
       re-sweep.** The B1 branch (`feat/v2b-genb-b1-migration`, parked at
       `e556161b0`, restacked on the post-#1414 develop; std 165 insertions /
       38 files, src 3,106 insertions / 1,338 listed / 201 files) built and
       passed `check ./src` 278/278 and `check ./std` 172/172 under the
       seed, but the TREE-built (swept) compiler is catastrophically slow at
       evaluation and MEMORY-BOUND. The `b1diag` experiment (2026-10-19,
       artifacts `~/Workspace/Yo-wt/vbd-logs/b1diag-v66/`, machine-local;
       verdict in
       `issues/retired/2026-10-19-did-the-explicit-copy-migration-misread-moves-as-copies-on-env-carrying-sites.md`):
       - Measurements (`check std/string/string.yo --std-path ./std`):

         | binary | wall | max RSS |
         | --- | --- | --- |
         | seed v0.2.65 | 3.7 s | 136 MB |
         | swept tree | 430+ s (7:10 idle, 15:02 loaded) | 45.0 GB |
         | 838 insertions reverted (27%) | 414 s (6:54, loaded) | 46.7 GB |

         Also `yo test tests/global_lend.test.yo`: 12/12 fail at the 600 s
         compile timeout, twice. `perf`: ~89% of the hot mass is std
         HashMap `hash`/probe/get plus `mi_malloc` — deep copies of
         hash-keyed structures re-hash every key. 1,268 of the 3,271 `src/`
         insertions are in `src/evaluator/`.
       - Mechanism (corrected): the copies are GENUINE, and the regression
         is a POPULATION effect — reverting 27% of the insertions (every
         whole-module-source `input_string`/`module_path` clone plus 658
         hot names) recovered at most half the time excess and ZERO memory.
         Per-site classes: A, env-adopted whole-module strings (no move
         spelling exists under decision 19); C, `TypeValue` label/type-list
         clones (the dominant mass); D, mut-global caches cloned per lookup
         (genuine under decision 47). The old "count bump becomes an O(n)
         deep copy, ±5% ratchet" note overlooked that `String.clone` was
         always a real byte copy — the cost is copy × per-operation
         frequency × retention across ~3,100 sites on the evaluator's hot
         paths.
       - Tool gaps (real but secondary; fixes are guards, not recovery):
         dying temporaries get cloned (the explicit-copy audit's liveness
         judgment is local/own-param-only, while the copy-trait audit
         treats a temporary as a move), and the migration has no
         cost/frequency model (`_copy_written_after` consults writes only).
         Fixing both and regenerating still reproduces the regression.
       - Measurement note: the ">50 GB / 45 min per single file" cost seen
         re-running the tool was an artifact of the SWEPT binary running it
         (the tool evaluates with the compiler it is); the original sweep
         did all 201 `src/` files in 384 s clean.
       Nobody had seen this before: the previous B1 session's Tier 1 "had
       only reached the build", and `yo build`/`yo check` have no timeout;
       the fixpoint and the self-hosted test gates cannot run on a swept
       tree. What landed instead (2026-10-19): the branch's NON-sweep
       commits — the two migration S2 fixes and the recursive E0916
       structural-clone exemption with its `tests/global_lend.test.yo`
       cases — as the partial B1 PR.
     - Path to a landable B1 (v0.2.67 scope; the sweeps stay out of
       v0.2.66): pull the borrow/share conversions AHEAD of any re-sweep —
       intern or `Rc`-share `module_path` and `input_string` in
       `Environment`, share envs and `TypeValue` label/type lists instead
       of copying them, redesign the mut-global read-by-clone caches
       (decision 47) so a read does not clone per lookup; land the two tool
       gaps as guards (list dying temporaries; a cost model that lists hot
       sites for hand edits instead of cloning them); then regenerate as a
       LISTING-HEAVY sweep over an already-sharing tree, most remaining
       sites becoming borrows or shares by hand (B4-style), few becoming
       clones.
     - The two tool guards (2026-10-20, branch `feat/explicit-copy-guards`,
       Tier 1 run 2026-10-20, results in the fixed issue doc): a copy out of a temporary that dies
       right after it (a `match` binding of a call's result such as
       `m.get(k)`'s, a field of `make()` not read through a dereference)
       is listed, not cloned
       (`ExplicitCopySite.src_dying`;
       `issues/fixed/2026-10-20-explicit-copy-migration-clones-a-copy-out-of-a-dying-temporary.md`),
       and `--hot-path <path>` (repeatable) lists every copy in a file under
       that path for a hand edit. The regeneration runs
       `yo fix ./src --migrate explicit-copy --hot-path src/evaluator` (add
       any other measured hot directory), from a clean-tree binary. The hot
       path is an explicit flag, not a default: the tool cannot know which
       directories are hot, and the measurement that named `src/evaluator/`
       (1,268 of the 3,271 `src/` insertions) is this plan's, not the tool's.
     - The regeneration's tool prerequisites (2026-10-22, branch
       `fix/explicit-copy-migration-defects`): the four defects B2's sweep
       and the guards' review filed are fixed, each with a
       `tests/cli-cases/fix-migrate-explicit-copy-*` case.
       - A capture list's shorthand entry `x` is rewritten to
         `x : x.clone()`, and a capture the closure body writes is listed
         as written afterwards.
       - A copy whose source or destination has a raw pointer derived from
         it (`.ptr()`, `addr_of(x(i))`, a helper taking `&x` that returns a
         pointer) is listed, not cloned: the clone would leave the pointer
         dangling (markdown_yo's `BlockState`, 12 sites).
       - A `match` binding of a temporary is judged with liveness at the end
         of its arm, not listed wholesale: a copy read again is cloned, the
         last use is a move and is not listed. A copy in the arm's guard is
         always cloned, since a failing guard hands the payload on.
       - A place rooted in a call's owned result is no longer called "a
         borrowed binding", and an element of a dying temporary
         (`make().tags(i)`) is listed as one.
       - A `test(...)` body whose trial evaluation fails is listed and
         counted, instead of its copies passing unmigrated in silence.
     - Step 1 done (2026-10-21, `perf/share-module-path-input-string`):
       - `Environment.module_path` is an `Rc(String)`. Each root env
         (module, evaluator, `main`) gets one cell, and every env derived
         from it shares that cell (`clone_env`, `snapshot_env`, the adopt
         sites, `capture_env_for`). Readers spell `env.module_path.*`, and a
         `&String` position takes `&env.module_path.*` rather than a clone.
       - Why `Rc` and not an interned id: an id is a global-table read on
         every access, the decision-47 read-by-clone class D this campaign
         removes. It would also keep `auto-generated://` paths alive for
         the process lifetime (`backlog/EVALUATOR_MEMORY_REDUCTION.md` §0.24). An
         `Rc` copy is a count bump today and stays one after B8.
       - `Environment.input_string` was dead: every write was `""` or a
         copy of another env's field, and its only reader compared two
         empty strings. The branch deletes it. This explains the b1diag
         result above: reverting the "whole-module-source `input_string`"
         clones recovered no memory because those clones copied empty
         strings.
       - Memory is unchanged on today's tree (`String` is still a ref type
         until B8). The numbers are in the branch's commit messages.
       - Still open: `Token.module_path` / `Token.input` (shared per lexing
         today, a byte copy per owned read after B8).
     - **As-built 2026-10-22: the regeneration is NO-GO; it is not
       landable as generated.** Branch `feat/v2b-b1-regeneration` (on
       `fix/explicit-copy-migration-defects` 3cb59050d, which is develop
       e285f11ad plus the four tool fixes) holds the regenerated `src/` as
       its first commit. Logs: `~/Workspace/Yo-wt/vbd-logs/b1-regen/`
       (machine-local).
       - The run: `yo fix ./src --migrate explicit-copy --hot-path
         src/evaluator --std-path ./std`, by the base's tree binary. The dry
         run took 6:25 at 1.3 GB, and the apply took 4:52. Result: 646
         insertions in 83 files, 1,956 sites listed, 0 files that failed to
         evaluate. The parked 2026-10-19 sweep had 3,106 insertions and
         1,338 listed sites.
         - Insertions by directory: `src/` root 254, `src/doc/` 143,
           `src/codegen/` 121, `src/types/` 73, `src/lsp/` 33,
           `src/verifier/` 22, `src/evaluator/` 0 (hot path).
         - Insertions by kind: field-store 332, binding 113, return 89,
           param 83, assign 29.
         - Listed sites by reason: source written afterwards 552;
           returned from a borrowed binding 463; hot path 442
           (field-store 238, return 100, binding 46, param 41, assign 17);
           raw pointer taken 243; field of a dying temporary 119; returned
           from a `&`/`&mut` parameter 118; returned from a module-level
           binding 11; source text does not print back 5; copy written
           afterwards 3.
         - By directory: `src/evaluator/` 1,082, `src/` root 425,
           `src/codegen/` 286, `src/types/` 74, `src/verifier/` 50,
           `src/doc/` 29, `src/lsp/` 10.
         - The listing, B3/B4's input, is
           `plans/handover/VBD_B1_EXPLICIT_COPY_LISTING_2026-10-22.md`
           (the tool's output; positions are the pre-rewrite tree's). The
           inserted sites are the branch's first commit.
       - The regenerated tree is `fmt`-clean (tree binary), and
         `check ./src --std-path ./std` passes 275/275 with the base's tree
         binary. `yo build --std-path ./std` with the v0.2.67 seed builds a
         stage 1.
       - Measured: `check src/main.yo --std-path ./std` of develop
         `6cd3495c5`, extracted with its `yo.lock`, one run each. Every run
         is in a `systemd-run --user --scope -p MemoryMax=12G
         -p MemorySwapMax=0` scope with `timeout 1800`.

         | binary | wall | user | max RSS | result |
         | --- | --- | --- | --- | --- |
         | (a) base tree binary (develop + the tool fixes) | 3:50 | 229 s | 1,055,000 kB | passes |
         | (b) regenerated stage 1 | 2:26, stopped by the error | 138 s | 11,535,832 kB | **rejects valid std**: `std/rand.yo:242` "`thread_local` takes the variable NAME" |
         | (c) (b) without the `src/expr.yo:440` insertion | 3:59, OOM-killed | 239 s | 12 GB cap | **cap hit** |
         | (d) (c) without the 11 `Token.input` clones | 7:13 | 431 s | 1,161,876 kB | passes |
         | (a), re-run back to back with (d) | 6:57 | 413 s | 1,051,760 kB | passes |
         | (d), re-run back to back | 7:38 | 457 s | 1,163,260 kB | passes |

         (c) and (d) are diagnostic builds made only to attribute the
         regression, and neither is on the branch. The machine was loaded
         (load average 6–8 on 32 threads), so compare only rows measured
         back to back. (d)/(a) back to back: 1.10x wall, 1.11x user,
         1.106x RSS. The regenerated tree is (b), and (b) misses both
         bars: it fails on valid input, and with that failure removed it
         still hits the cap. No allocation count was taken: the
         `eval_work_ratchet.sh` count needs a glibc-linked stage 2, and
         (b) cannot produce one.
       - Where the regression goes:
         1. **`Token.input` clones (the memory, 12 GB+ → 1.16 GB).** These
            are 11 field-store insertions:
            - `src/parser.yo`: 8 sites, at 854 and 945
              (`parse_paren_expr`), 1041 (`parse_array_expr`), 1155,
              1232, 1255 and 1272 (`parse_curly_bracket_expr`), and 1881
              (`do_parse`);
            - `src/expr.yo:2095` (`wrap_body_in_begin`);
            - `src/formatter.yo`: 2 sites, at 1780 and 1803.

            Each synthesized token (every `{ … }` begin block, `()`,
            anonymous struct or array) copies its module's WHOLE source
            text. The copies live as long as the AST. For example,
            `src/main.yo` has about 4,200 blocks of 551 KB, and
            `src/evaluator/calls/function.yo` about 3,000 blocks of 567 KB.
            Summed over the files `check` loads, that is about 12 GB.
            These are b1diag's class A again: step 1 shared
            `Environment.module_path` but left `Token.input`/`module_path`
            open (above). Sampling 150 s: RSS was 2.9 GB at 10 s against
            0.16 GB for (a), and 6.8 GB at 140 s against 0.48 GB.
         2. **Two migration defects that change semantics (S1).** Both
            were filed with reproducers and are fixed (2026-10-22, "Next,
            in order" item 2 below):
            - `issues/fixed/2026-10-22-explicit-copy-migration-deepens-a-sharing-clone-impl.md`:
              `fargs.clone()` inside `AstExpr`'s share-on-recursion
              `Clone` (`src/expr.yo:440`). Every AST clone becomes a deep
              copy, and `strip_mut_marker` rewrites a copy, which is (b)'s
              error.
            - `issues/fixed/2026-10-22-explicit-copy-migration-clones-a-conditional-arm-whose-binding-is-written-afterwards.md`:
              `target_list := if(c, entry.negative_traits.clone(), …)`
              at `src/env.yo:3359` and `:3578`, followed by
              `target_list.push`. The where-clause constraints are lost.
              (d) still has this defect and passes `check src/main.yo`, so
              `check` alone does not catch it.
         3. **The CPU profile is of (c), not (d).** A 150 s `perf` sample
            of (c) against (a), on glibc `-O2 -g` rebuilds of their C,
            shows the time in libc (memcpy and malloc: self 36% against
            25%), the parser's `String.clone`, and
            `_frame_index_for`/`_frame_positions` (`src/env.yo`, +3.8
            points inclusive). Explicit `.clone()` callers outside the
            parser stay under 0.3% each. Three limits on that reading: (c)
            is dominated by the `Token.input` memcpy, so the sample says
            little about (d)'s residual, which was not profiled; a clone
            the C compiler inlined at `-O2` is charged to its caller and
            is not counted as a clone caller; and the machine-local
            symbolizer mislabels some function names, so only its
            file:line values are cited here.
         4. **(d)'s residual is a fixed cost, mostly 10 more sites outside
            the hot path** (review follow-up, same day). On a small input
            (d) is 1.71x (a)'s RSS, not 1.106x: the extra ~100 MB is paid
            once, on the std and prelude modules every `check` loads.
            Diagnostic (e) is (d) without 10 more insertions: the 8
            punctuation tokens in `src/lexer.yo`'s `tokenize_span`
            (`value : g_tv_lparen.clone()` and its siblings, 372–392 and
            770–774), which give every `(`, `)`, `[`, `]`, `{`, `}`, `,`
            and `;` token its own `String` instead of the shared global,
            and `entry.last.insert(v.name.clone(), k)` at
            `src/env.yo:749/753` in `_frame_index_refresh`, whose source
            comment already records sharing that key as worth 61 MB on
            `check src/main.yo` (`backlog/EVALUATOR_MEMORY_REDUCTION.md` §0.10).
            (d68) and (e68) were both built with the v0.2.68 seed; (d67)
            is the (d) above, so (d67) against (d68) shows the seed does
            not move the numbers. One run each, back to back, same caps,
            load average about 5:

            | input | binary | wall | user | max RSS | vs (a) |
            | --- | --- | --- | --- | --- | --- |
            | `std/rand.yo` | (a) | 0:09.07 | 9.0 s | 139,676 kB | 1 |
            | `std/rand.yo` | (d67) | 0:10.46 | 10.3 s | 240,160 kB | 1.72x RSS |
            | `std/rand.yo` | (d68) | 0:09.54 | 9.4 s | 240,580 kB | 1.72x RSS |
            | `std/rand.yo` | (e68) | 0:10.31 | 10.2 s | 165,176 kB | 1.18x RSS |
            | `src/main.yo` | (a) | 5:12 | 311 s | 1,053,816 kB | 1 |
            | `src/main.yo` | (d68) | 6:19 | 378 s | 1,164,628 kB | 1.22x user, 1.105x RSS |
            | `src/main.yo` | (e68) | 5:57 | 355 s | 1,072,768 kB | 1.14x user, 1.018x RSS |

            So the 10 sites carry about 75 of (d)'s 100 MB on
            `std/rand.yo` and 92 of its 111 MB on `src/main.yo`, plus
            about 23 s of user time. (e) was built as one variant, so the
            split between the lexer and the `env.yo` sites is not
            measured. The remaining ~25 MB on `std/rand.yo` and the 1.14x
            user time are not attributed; (d)'s user ratio moved from 1.11x
            to 1.22x between two back-to-back pairs, so wall and user
            ratios on this box carry about ±0.1x of noise.
       - Next, in order:
         1. Share `Token.input` and `Token.module_path` (an `Rc(String)`
            like `Environment.module_path`). This is a prerequisite: it
            removes the population cost, and the fix is not a hand edit
            of the 11 sites.
            - **As built 2026-10-22** (branch `perf/share-token-input`):
              both fields are `Rc(String)`. The lexer makes one cell per
              lexing (`tokenize_shared`; `tokenize(&String, &String)`
              wraps its arguments once), and `Parser` holds the two cells.
              A token synthesized by the parser, desugaring, gensym, match
              lowering, the formatter or the evaluator copies its origin
              token's cells. A token with no source shares one module-level
              cell (`empty_token_text()`, `placeholder_token`,
              `raii_token`). A template interpolation's sub-parser shares
              the enclosing module's path cell, and lexes in place over the
              token's `input` cell. The synthetic-token cache keeps one path
              cell per module, sharing the caller's buffer. An env built
              from a token (`impl.yo`'s def-time env) now shares that
              token's cell instead of wrapping a new one. Readers spell
              `tok.input.*` / `&tok.module_path.*`. A plain copy of the
              `Rc` is a count bump, and `Rc` Eq compares payloads, so token
              equality keeps its meaning. Two `tests/internal` tests pin the
              sharing by cell identity: in `parser.test.yo`, every token of
              a parse that carries source text (lexed, synthesized by the
              parser for a template's literal parts, or lexed from its
              interpolation body) holds the module's two cells,
              and in `macro_helpers.test.yo` a gensym'd token holds its
              source token's cells.
            - Purpose check, `yo fix ./src/<f>.yo --migrate explicit-copy
              --dry-run --hot-path src/evaluator --hot-path src/lexer.yo
              --hot-path src/env.yo --std-path ./std`, develop `e30c0d8ed`
              against the branch, each with its own stage 1. On develop,
              the tool inserts `.clone()` at the 11 `input` field stores
              (parser 8, `expr.yo` 1, formatter 2) and at their 11
              `module_path` siblings. It also lists about 20 more token
              copies as "source written afterwards". On the branch it
              neither inserts nor lists any token-cell copy: a cell copy is
              exempt from the explicit-copy rule. The only token site left is
              a payload copy, `Span(path : close_tok.module_path.*)` in a
              parse error, which both trees clone. The insertion counts are
              parser 21 → 7, `expr.yo` 7 → 5 and formatter 8 → 4. Three
              sites are new, all small text: `Parser.new`'s two
              `rc(input_string)`/`rc(module_path)` (listed, once per parse),
              `rc(sp.expr_text)` for an interpolation body (one clone of
              that body's text), and `rc(mark.value)` for a projection
              marker (one clone of the marker name).
            - Measured with stage-1 binaries built by the v0.2.68 seed with
              clang, both checking the develop `e30c0d8ed` tree, so the
              input is the same. Two runs each, back to back
              (develop/branch/develop/branch), under one normal heavy-lock
              ticket, each capped at 12 GB. The load average was 7–9.

              | input | binary | user s | max RSS kB |
              | --- | --- | --- | --- |
              | `std/rand.yo` | develop | 12.80, 11.50 | 141,336, 141,424 |
              | `std/rand.yo` | branch | 11.57, 11.81 | 139,932, 140,032 |
              | `src/main.yo` | develop | 498.1, 555.1 | 1,057,116, 1,053,832 |
              | `src/main.yo` | branch | 533.6, 506.2 | 1,054,860, 1,058,604 |

              `std/rand.yo` uses 1.4 MB less (−1.0 %). `src/main.yo` is
              within the noise: the means are +1.3 MB (+0.12 %), and two
              runs of the same binary differ by 3–4 MB. User time is also
              within the noise. As expected, the change recovers little
              today, because `String` stays a ref type until B8. Its effect
              is that the B1 sites become count bumps.
            - A first build of the branch measured +7.8 MB on
              `src/main.yo` in both runs (1,062,696 and 1,061,528 kB against
              1,053,792 and 1,054,848). The cause was the synthetic-token
              cache. It wrapped the path in `rc(module_path.clone())`, and
              an `auto-generated://` path carries the whole generated
              snippet, so every generated module's text was copied once
              more. The cell now shares the caller's buffer, and the second
              build's numbers are the ones in the table.
            - Re-measured 2026-10-23 after rebasing onto develop `4b96ec5e9`
              (B5, #1551), same method: develop's and the branch's stage 1
              both check the develop tree, three runs each, interleaved, at
              a load average of 10–13.

              | input | binary | max RSS kB |
              | --- | --- | --- |
              | `std/rand.yo` | develop | 139,644, 139,980, 140,532 |
              | `std/rand.yo` | branch | 138,160, 138,220, 137,768 |
              | `src/main.yo` | develop | 1,161,264, 1,162,136, 1,160,824 |
              | `src/main.yo` | branch | 1,162,400, 1,162,024, 1,163,528 |

              `std/rand.yo` uses 2.0 MB less (−1.4 %), and `src/main.yo`
              1.2 MB more (+0.11 %). User time is not comparable: two of
              the six `src/main.yo` runs took 14–15 minutes on the
              overloaded box, against 6 for the others.
            - The `src/main.yo` gap depends on the input and on the base.
              On develop `265faa941`'s tree, four runs each gave +5.7 MB
              (develop 1,055,652–1,057,244 kB, branch 1,061,308–1,063,608
              kB). The `4b96ec5e9` pair, one run each, gave +7.6 MB on
              that same tree (1,059,412 against 1,067,064 kB). The older
              binaries on that tree did not split this way. Develop's
              `e30c0d8ed` binary measured 1,063,644 kB and the branch's
              build on it 1,063,712 kB. A develop build at `95162303d`
              (another agent's, build flags not recorded) measured 1,060,600
              and 1,061,276 kB. So on that input the
              branch binaries stay near the older develop level, while
              develop's binaries from `265faa941` on use about 6 MB less.
              No per-token or per-parse cost explains a gap that comes and
              goes with the input and the base. The branch adds two `Rc`
              cells per lexing and one per synthetic-token module. It
              removes the `String.from("")` pairs of `make_err_expr` and of
              the parser's separator tokens. The gap was not attributed
              further. The emitted C confirms what the change does: with
              the same input, the two stage-1 binaries emit identical C
              (`yo compile src/main.yo --emit-c --skip-c-compiler
              --optimize 2`, develop `265faa941`'s tree). Each tree's own
              stage-2 C differs in 693 of about 18,660 functions, with hashed
              names normalized. Across those functions the branch's C has
              356 more reads of an `Rc` cell's payload field, 121 more count
              decrements, 48 more increments, and 316 fewer `NULL` tests.
         2. Fix the two tool defects, each with its cli-case. Done
            2026-10-22 (branch `fix/explicit-copy-s1-tool-defects`; the
            issue docs carry the mechanism), with a third defect from the
            branch's review fixed 2026-10-23 (below):
            - A copy inside a member of a `Clone` impl is listed: the impl
              defines its type's copy depth. The trait is told by identity,
              and the member's span is matched by position.
            - A copy at a result position of a bound or assigned block,
              `if`/`cond` or `match` is judged against that destination's
              writes.
            - Cases: `fix-migrate-explicit-copy-clone-impl` and
              `-conditional-arm`. Each ends in `build run` of the migrated
              program.
            - Dry run of this branch's `src/` (on develop d0e65d0fa) with
              `--hot-path src/evaluator`, pre-fix tool (3cb59050d) against
              the fixed one, same tree: 646 insertions and 1,960 listed
              become 638
              and 1,968. No site appears or disappears. Exactly 8 move from
              inserted to listed: `src/expr.yo:440` (`fargs`) and
              `src/pattern.yo:102/111/112` (`Pattern`'s deep `Clone`, now
              a hand edit) as Clone-impl copies, and `src/env.yo:3359` and
              `:3578` (two arms each) as written afterwards.
            - With item 3's flags (`--hot-path src/evaluator --hot-path
              src/lexer.yo --hot-path src/env.yo`): 620 inserted and 1,986
              listed (#1539's run: 646 and 1,956). The widened paths add
              18 hot sites, 458 against 440. Rebased onto develop
              95162303d, the same run gives 620 and 1,987: one more
              site listed as returned from a borrowed binding.
            - Insertions by kind: field-store 316, binding 113, return 84,
              param 78, assign 29.
            - Wall time per dry run, all at 1.30–1.32 GB max RSS: the
              pre-fix A/B run took 10:59, the fixed `src/evaluator`-only run
              5:49, the fixed three-hot-path run 6:23, and the rebased one
              6:56.
            - A third defect turned up in review, 2026-10-23
              (`issues/fixed/2026-10-23-explicit-copy-migration-misses-a-write-through-a-local-the-copy-was-moved-into.md`).
              The written-after guard did not follow a copy into a local it
              was later stored or moved in (`x := e.no; t := x;
              t.push(v)`, or an arm `{ x := e.no; x }`). Each store now
              records a flow from the root of the stored place into the
              destination, and the guard follows the flows recorded after
              the site, transitively. Case:
              `fix-migrate-explicit-copy-moved-into-local`.
              `-clone-impl` gained a generic `impl(generic(T), Bag(T),
              Clone(...))`.
            - Dry run with item 3's flags on develop d09011d8b: 618
              inserted and 1,991 listed. Develop's parser change adds two
              sites, both listed (2,609 against 2,607). The flow guard
              moves exactly two from inserted to listed:
              `src/codegen/exprs/downcast.yo:273` and
              `src/codegen/functions/constructors.yo:325`. Both are copies out of a
              `&String` parameter that nothing writes. They are listed
              only because every parameter of a module shares one
              declaration key
              (`issues/fixed/2026-10-23-explicit-copy-migration-keys-every-parameter-of-a-module-alike.md`,
              S3, fixed by B4-0a). The run took 11:19 wall at 1.38 GB max RSS, on a
              loaded box: several other agents' heavy jobs ran beside it.
         3. Regenerate on the tip with the hot path widened to the files
            item 4 measured, `--hot-path src/evaluator --hot-path
            src/lexer.yo --hot-path src/env.yo` (a file path works:
            `yo fix ./src/lexer.yo --migrate explicit-copy --hot-path
            src/lexer.yo --dry-run` inserts nothing and lists the 8
            punctuation sites as hot), and re-measure against
            (a) back to back on BOTH a small input (`check std/rand.yo`,
            where a fixed cost shows) and `check src/main.yo`. This run's
            bar was 1.5x time and 1.2x RSS (the plan names none). (e) is
            inside it on both inputs, but (e) is a hand-edited diagnostic,
            it still carries the `env.yo` defect, and no fixpoint or test
            ran on it, so it does not stand in for that measurement.
            Profile whatever residual the regenerated binary shows before
            widening the hot path further.
         4. Run Tier 1 and the fixpoint.

         Tier 1, the fixpoint and the in-process `tests/internal` run were
         NOT run on this regeneration: they apply only after a GO.
     - **As-built, re-run 2026-10-23: GO.** Branch
       `feat/v2b-b1-regeneration-2`. Its base is develop `265faa941` with
       `perf/share-token-input` (`0445fcffb`) and
       `feat/v2b-b5-refcell-globals` (`220f86e06`, pre-rebase) merged in
       (`412258a2a`). The regeneration is one commit on top (`f08b97e7e`).
       Logs and scripts: `~/Workspace/Yo-wt/vbd-logs/b1-regen2/`
       (machine-local).
       - The run is scripted. `regen.sh <worktree> <outdir> [<tool>]` runs
         the dry run, the apply, `fmt ./src` and `check ./src` with the
         base's tree binary, each capped at 12 GB, and leaves the commit to
         the caller. The command is `yo fix ./src --migrate explicit-copy
         --hot-path src/evaluator --hot-path src/lexer.yo --hot-path
         src/env.yo --std-path ./std`. The dry run took 6:37 at 1.51 GB.
         Result: 632 insertions in 80 files, 1,959 sites listed, 0 files
         that failed to evaluate. The output is committed as generated, with
         no hand edits. Its listing was committed as
         `plans/handover/VBD_B1_EXPLICIT_COPY_LISTING_2026-10-23.md`; the
         final regeneration (below) replaced it at that path.

         | | #1539 (2026-10-22) | #1549's dry run (d09011d8b) | this run |
         | --- | --- | --- | --- |
         | insertions | 646 | 618 | 632 |
         | field-store / binding / return / param / assign | 332 / 113 / 89 / 83 / 29 | 316 / 112 / 84 / 78 / 28 | 298 / 112 / 85 / 109 / 28 |
         | by dir: root / doc / codegen / types / lsp / verifier | 254 / 143 / 121 / 73 / 33 / 22 | 228 / 143 / 119 / 73 / 33 / 22 | 227 / 143 / 122 / 83 / 33 / 24 |
         | listed | 1,956 | 1,991 | 1,959 |
         | source written afterwards | 552 | 559 | 521 |
         | returned from a borrowed binding | 463 | 465 | 465 |
         | hot path | 442 | 458 | 490 |
         | raw pointer taken | 243 | 243 | 216 |
         | returned from a `&`/`&mut` parameter | 118 | 118 | 127 |
         | field of a dying temporary | 119 | 119 | 115 |
         | other (module-level, copy written after, no print-back, `Clone` impl) | 19 | 29 | 25 |
         | listed by dir: evaluator / root / codegen / types / verifier / doc / lsp | 1,082 / 425 / 286 / 74 / 50 / 29 / 10 | 1,087 / 453 / 288 / 74 / 50 / 29 / 10 | 1,111 / 399 / 286 / 74 / 50 / 29 / 10 |

         - The three checks the re-run was for: no `.clone()` lands at the
           11 `Token.input` field stores (or their `module_path` siblings),
           because a token-cell copy is a count bump and exempt. The only
           token insertion left is the parse-error payload
           `Span(path : close_tok.module_path.*.clone())`
           (`src/parser.yo:1253`). `fargs` at `src/expr.yo:441`
           (`AstExpr`'s `Clone`) and `Pattern`'s three are listed as
           `Clone`-impl copies. `src/env.yo:3369` and `:3588` (two arms
           each) are listed as written afterwards.
         - Against #1549's last dry run (618 on d09011d8b), 22 insertions
           leave, all token-cell copies: the 11 `input` stores and their
           11 `module_path` siblings (parser 16, formatter 4, `expr.yo` 2).
           36 arrive, and 5 more are the same sites spelled through the
           cell. 33 of the 36 are B5's. A value moved into a `with_mut(m =>
           m.insert(k, v))` closure is a capture, and a capture used by
           value in the body is a copy, so the old last-use move becomes
           `k.clone()`. Of these, 28 are `param` sites (`src/expr_info.yo`
           16, `src/types/` 5, `src/input_record.yo` 3, `src/verifier/vc.yo`
           2, `src/codegen/` 2) and 5 are field stores (`src/types/`).
           Together with the token branch's `rc(sp.expr_text)` ×2 and
           `rc(mark.value)`, that is param 78 → 109. A few of them
           deep-copy a list per call, for example `list.clone()` into
           `g_extern_c_globals` and `lst.clone()` into
           `g_branch_init_by_var` (`src/expr_info.yo`). The same pattern
           adds 35 listed `param` hot-path sites in `src/evaluator/` (46 →
           81). The tool is right: the closure may run more than once, so it
           cannot move out of a capture. The cost belongs to B5's
           spelling and is B4's to remove, for example by a `take` out of
           the cell or a `with_mut` that consumes its argument. The
           remaining 3 come from the token branch: the two `sp.expr_text`
           copies and the module-path text returned at
           `src/codegen/utils/index.yo:576`.
       - Measured: `check std/rand.yo` and `check src/main.yo --std-path
         ./std` of the base tree (`412258a2a`, extracted with its
         `yo.lock`). (a) is the base's tree binary and (b) the regenerated
         stage 1, both built by the v0.2.68 seed. Runs were back to back in
         ABBA order under one heavy-lock ticket, each in a `systemd-run
         --user --scope -p MemoryMax=12G -p MemorySwapMax=0` scope with
         `timeout 1800`. Every run passed with identical output.

         | input | binary | load at start | wall | user | max RSS |
         | --- | --- | --- | --- | --- | --- |
         | `std/rand.yo` | (a) | 7.5 | 0:07.24 | 7.12 s | 139,812 kB |
         | `std/rand.yo` | (b) | 7.6 | 0:07.63 | 7.58 s | 141,848 kB |
         | `std/rand.yo` | (b) | 7.8 | 0:07.07 | 7.01 s | 142,268 kB |
         | `std/rand.yo` | (a) | 7.8 | 0:07.14 | 7.04 s | 140,396 kB |
         | `src/main.yo` | (a) | 8.0 | 5:11.76 | 310.8 s | 1,166,036 kB |
         | `src/main.yo` | (b) | 9.5 | 5:22.92 | 322.1 s | 1,164,068 kB |
         | `src/main.yo` | (b) | 10.3 | 5:38.57 | 337.6 s | 1,164,108 kB |
         | `src/main.yo` | (a) | 8.0 | 5:38.30 | 337.5 s | 1,166,176 kB |

         (b)/(a), means of two: `src/main.yo` 1.02x user and 0.998x RSS;
         `std/rand.yo` 1.03x user and 1.014x RSS. The bar was ≤ 1.10x RSS
         and ≤ 1.25x user on `src/main.yo` and no failure on
         `std/rand.yo`. Both are inside it with room, and the time ratios
         are inside the box's ±0.1x noise. #1539's fixed cost on the small
         input (diagnostic (d), 1.72x RSS on `std/rand.yo`) is gone: the
         token cells removed the population cost, and the widened hot path
         keeps the lexer's punctuation tokens and `_frame_index_refresh`'s
         keys shared. (a)'s numbers are not comparable with #1539's (a):
         both the input tree and the binary now carry B5 and the token
         sharing. No profile was taken, since there is no residual to
         attribute.
       - Tier 1 on the regenerated tree, with (b):
         - `check ./src` (by (a)): 275/275.
         - `check ./std`: 172/172.
         - `fmt --check ./src ./std ./tests`: rc 0.
         - The fixpoint (`fixpoint_only.sh`): FIXPOINT_HOLDS, stage 2
           hollow 0.
         - A language sample, one file per call, all rc 0: `rc`,
           `rc_binding_gives_way`, `rc_cell`, `tests/string/*` (8),
           `string_multibyte_literal`, `collections/array_list`,
           `array_list_convenience`, `hash_map`, `closure*` (7),
           `async_await` and `type_soundness`.
         - cli-diff: 428 pass, 1 network skip. The 7 skills/`init`
           goldens differ only when the binary sits outside a checkout,
           because it then finds no bundled skills. They pass with the same
           binary (same sha256) run from the worktree's `yo-out/`.
         - `tests/internal` in-process (`YO_TEST_IN_PROCESS=1`, capped
           at 16 GB): 74 of the 108 files ran, 1,048 tests passed, and none
           failed. The first run stopped at its 4 h timeout after 62 files
           (920 tests). A resume over the other files was stopped by the
           maintainer's no-full-`tests/internal` directive after 12 more
           (128 tests). The 34 files that did not run, from
           `type_trait_methods` on in that order, are left to develop's
           battery.
       - The regeneration is redone on the final develop, not rebased. B5
         merged as #1551 after this run, with four more recorder globals
         converted. `perf/share-token-input` was being rebased. Once both
         are on develop, check out a clean develop tip in the worktree and
         run `regen.sh` there without a tool argument, so that it builds the
         tool from that tip. Commit the result as the one regeneration
         commit. Then build stage 1, run `check ./src` and `./std` and
         `fmt --check`, and gate fast. The fast gate is the copy-sensitive
         language sample above, at most 8 targeted `tests/internal` files,
         and the `fix-migrate-explicit-copy-*` cli cases plus any failing
         case. Run the fixpoint if time allows. Develop's battery does the
         full check.
       - **Final regeneration, 2026-10-23.** Done as above, except that
         the base was a merge rather than the develop tip:
         `perf/share-token-input` (`b8463d4d5`) merged into develop
         `617cfc052` as `e094cc8bc`, so the run could start before #1561
         landed. #1561 then squash-merged as `54e94f11e`, whose tree is
         identical to `e094cc8bc`, and the regeneration commit was rebased
         onto develop `c45d099b4`. That rebase also brought in #1562 (the
         compile-time-collapsed `cond` fix), which edits
         `src/codegen/exprs/cond.yo` (4 of the regeneration's insertions)
         and `src/evaluator/exprs/cond.yo`. It applied cleanly. The
         idempotence dry run below covers it.
         - `regen.sh` built the tool from `e094cc8bc` with the v0.2.68
           seed. Every step returned 0. The dry run took 17:20 at 1.52 GB
           and the apply 15:00 at 1.54 GB. Both ran on a box at load 12 to
           17, against 6:37 for the re-run.
         - Result: 632 insertions in 80 files, 1,963 sites listed, 0 files
           that failed to evaluate. The `+`/`-` lines of the diff are
           identical to the re-run's commit `f08b97e7e`: 590 lines changed
           in 80 files, with the same insertions by kind and by directory
           as in the table above. The 4 new listed sites are hot-path sites
           in `src/evaluator/utils.yo` (3 `field-store`, 1 `param`):
           `src` and `at_module` stored into `g_copy_flows` and
           `g_clone_impl_bodies` entries, and `key` inserted into
           `g_clone_impl_body_keys`, from the recorder globals #1551
           converted after the re-run (hot path 490 → 494). The listing is
           `plans/handover/VBD_B1_EXPLICIT_COPY_LISTING_2026-10-23.md`.
         - `check ./src` with the tool: 275/275, 13:07 at 1.25 GB.
         - Gate with stage 1, built by the seed from the rebased tree
           (`ef601ba2a`, develop `c45d099b4` plus the three commits), with
           `YO_TEST_LEAK_VERDICT=0`. Every step returned 0 unless noted.
           - `check ./src` 275/275 (15:00 at 1.24 GB), `check ./std`
             172/172, `fmt --check ./src ./std ./tests`.
           - Idempotence: the same `fix ./src --migrate explicit-copy`
             dry run on the regenerated tree inserts 0 `.clone()` calls
             and lists the same 1,963 sites (equal as a set, positions
             aside). That covers #1562's new code in
             `src/codegen/exprs/cond.yo`, which the tool never rewrote: it
             needs no insertion and adds no listed site.
           - The copy-sensitive language sample, one file per call:
             `rc` 126, `rc_binding_gives_way` 5, `rc_cell` 9,
             `string/string` 302, `string/string_builder` 23,
             `string_multibyte_literal` 2, `collections/array_list` 130,
             `collections/array_list_convenience` 30,
             `collections/hash_map` 88, `closure` 46,
             `closure_capture_list` 41, `closure_capture_rc_leak` 7,
             `closure_capture_cond_arm` 5, `async_await` 284 and
             `type_soundness` 74, all passing.
           - `tests/internal`, one file per call: `parser` 87, `lexer` 68,
             `binding` 7, `env` 14,
             `evaluator_utils_is_valid_variable_name` 6,
             `type_trait_methods` 18 and `module_invalidation` 12, all
             passing. `compile` failed at first: its batch hit the runner's
             default 600 s comptime deadline on a box at load 12 to 19,
             so none of its 6 tests ran. It was re-run with
             `--compile-timeout-ms 2400000` as an A/B, run concurrently:
             the tool binary on the pre-regeneration tree `e094cc8bc` took
             45:04 at 3.24 GB, and stage 1 on the regenerated tree took
             46:16 at 3.33 GB. Both passed 6/6, so the regeneration costs
             1.03x in both time and memory. The deadline miss came from the
             load, not from the regeneration.
           - cli-diff, run with the in-tree binary: the 13
             `fix-migrate-explicit-copy*` cases and the 8 `init*`/`skills*`
             cases, PASS 21, GOLDEN-DIFF 0. `check-issue-refs.sh` was
             clean.
           - Not run: the fixpoint, the full language suite, `yo test
             ./std` and the other `tests/internal` files. Develop's battery
             runs them.
         - Restacked afterwards onto develop `54586f022`, which adds #1564
           (a ratchet file) and #1565. #1565 edits
           `src/codegen/exprs/other_fn_call.yo`, one of the regenerated
           files. The rebase applied cleanly. Re-gated with the same stage
           1: `fmt --check ./src` passed, `check ./src` 275/275, and the
           idempotence dry run again inserts 0 and lists the same 1,963
           sites.
   - **B2 (a). The A2 sweep over `tests/`, the build scripts and
     `markdown_yo`.**
     - Scope: `tests/**/*.yo` one file per run (N2), including
       `tests/internal/` and the non-copy-semantics `tests/cli-cases/*/fixture`
       files; `build.yo` and `scripts/*.yo`; `markdown_yo` as a companion
       release (pre-authorized, handover §1.1), then `yo.toml`'s range.
     - Needs: B1 (the same migration build). It can overlap B3/B4.
     - Tier 1: no `src/` change, so reuse a develop-built `B`; every changed
       test file one per call, in one slot; in-process internal if any
       `tests/internal` file changed; cli-diff, re-recording only fixtures
       whose diff is the inserted `.clone()`.
   - **B3 (b). Hand edits in `std/`.**
     - Scope: N1's `std/` list after B1 (97 left as written today, 88 of
       them written after), the `return` sites question 2 re-routes, and
       the generic std bodies the migration skips (a position copied at two
       types).
     - Each site gets one of: a borrow (`y := &mut x.items`), a projection
       (`-> &T` / `-> &mut T`, decision 24), a `.clone()` where the two were
       meant to be independent, or `take`/`replace` (decision 19).
     - Needs: B1. Flips nothing. Not seed-gated.
     - Tier 1: the test files of each touched std module, one per call;
       cli-diff; `compile.test.yo`.
     - **As-built 2026-10-22** (branch `feat/v2b-b3-std-explicit-copies`,
       on develop `e30c0d8ed`).
       - The std half of B1 is applied here. `yo fix ./std --migrate
         explicit-copy --std-path ./std`, run by develop's tree binary
         (which carries #1537), took 0:34 at 279 MB. Its listing is identical
         to `plans/handover/VBD_B3_STD_EXPLICIT_COPY_LISTING_2026-10-22.md`.
         None of the 52 insertions is one of B1's two S1 shapes: none is
         inside a `Clone` impl, and none clones a conditional arm whose
         binding is written later.
       - The rule for a tool insertion: it is kept when the copy reaches an
         owned use (a field or list store, a return, a write, a by-value
         argument). A copy that is only read is not kept. 36 are kept and
         16 are replaced:
         - 6 read-only aliases became borrows: `percent.yo` ×2,
           `regex/flags.yo`, `toml.yo`'s `_write_f64`, `path.yo`'s
           `to_string` (which had copied the segment list on every call),
           and `fs/dir.yo`'s `create_dir_all` (`bytes := &path_s`).
         - 10 element copies are read in place instead. `key := &xs(i)` is
           rejected ("A local borrow needs a place"), so these read
           `xs(i)` where it lives rather than binding a borrow:
           `fs/dir.yo`'s `read_dir` (2 insertions: the entry and its name,
           now one copy of the name per entry), the key in `_json_eq` and
           `_toml_eq` (a copy per outer key inside an O(n²) loop), the JSON
           pointer token, `http/client.yo`'s `_value_has_token`,
           `url/index.yo`'s `query_pairs`, the two header-line loops of
           `http/http.yo` (the request parser copies the line only for its
           `InvalidHeaderLine` error), and `fs/walker.yo`'s popped path.
         - Kept on purpose: `regex/vm.yo:798`, the `Match` step's
           `thread.slots.clone()`. It runs once per generation that finds a
           match, and its size is the number of capture slots. That is
           unlike `vm.yo:343` (deferred to B8 below), which would copy on
           every `Save` step of every thread.
       - The 162 listed sites were decided by hand:

         | decision | sites |
         | --- | --- |
         | `.clone()`: the copy must be independent after B8 | 68 |
         | borrow: a read-only alias becomes `y := &x` | 38 |
         | projection (`-> &T`) | 11 |
         | move | 8 |
         | restructure | 7 |
         | deferred, with a reason | 30 |

         - **Clones.** Most are a `&String`/`&ArrayList` parameter stored
           in a field or pushed into a list (constructors, builders,
           setters), or an owned result built from a parameter
           (`return(input)` in `html.decode`, `Regex.replace` and the
           like). `JsonValue`'s `ToJson`/`FromJson` and
           `RegexMatch.group` also return a clone now.
         - **Borrows.** 36 are `bytes := s`-style aliases of a `&`
           parameter, now `bytes := &s`, three of them inside an
           `io.async` body (`fs/file.yo`, `io/bufio.yo`,
           `process/command.yo`). The other two are
           `&self._program.literal_prefix` and
           `&self._program.instructions` in the regex engine.
         - **Projections.** These field getters now return a place, not a
           copy: `Url.scheme`/`path` (`-> &String`) and
           `host`/`query`/`fragment`/`userinfo` (`-> &Option(String)`),
           `Regex.source`, `RegexMatch.value`/`input`,
           `ParsedArgs.get_subcommand`, and `UnixListener.local_path`. A
           caller that rewrites the result copies it, as
           `std/http/client.yo` now does with
           `req_path := url.path().clone()`. Without the copy,
           `req_path` binds a `&` borrow and the rewrite is E0908.
         - **This breaks one user-visible pattern**: binding a getter
           called on a temporary. `s := Regex.new(p).unwrap().source();`
           and `p := Url.parse(x).unwrap().path();` used to bind an owned
           copy; now they fail to compile ("the projection's result is a
           place inside …, which is a temporary that ends with this
           statement"). Bind the receiver first
           (`re := Regex.new(p).unwrap(); s := re.source();`), or copy the
           result (`(s : String) = Regex.new(p).unwrap().source().clone();`).
           Nothing in the tree uses the pattern. The release notes must say
           so. `yo check` does not report it on a `.test.yo` file; the
           test batch's compile does.
         - **Moves.** Six parameters became by-value, because every caller
           passes a temporary or a dead local: `_format_int`'s `decimal`,
           `_apply_width`'s `text`, `RegexMatch.new`'s `value`, `groups`
           and `group_spans`, and `RegexNode.char_class`'s `ranges`. Two
           sites (`csv.yo:181`, `string.yo:743`) are already a last use
           followed by a reassignment, so they need no edit.
         - **Restructures.** `JsonValue.insert`/`remove` and
           `TomlValue.insert` match the `&mut` receiver and write its
           payload lists in place (decision 26). They used to copy the
           lists out and store them back. `csv.write_with` reads
           `records(r)` in place. `FormatSpec.pad` builds its owned text as
           either the cut prefix or one copy of the body.
           `RegexMatchIter.next` reads `self._input` in place: a `&` borrow
           of it is E0911, because `next` writes `self._byte_pos` in the
           same `ref` cell. `NfaVm._input` was never read, so the field and
           its copy are deleted.
       - Deferred, by the phase that reshapes each site:
         - **B6 (decision 20's accessors), 9 sites:** `ArrayList.get`,
           `HashMap.get`, `ArrayList.extend` (an element copy in a generic
           body that needs the `T <: Clone` bound B6 decides),
           `Option.unwrap`/`unwrap_or` (3 sites), and
           `Result.unwrap`/`unwrap_or` (3 sites).
         - **B7 (decision 39's iteration), 10 sites:** the iterators that
           hold their source. These are `ArrayList.chunks`/`windows`, the
           `HashMap` key iterator, `PriorityQueue.into_iter`/`iter`, and
           `String.chars`/`bytes`/`into_iter`/`char_indices`/`lines`.
         - **B8, 11 sites.** These must keep sharing until the flip:
           - `fmt/to_string.yo:349`, `String.to_string`. String
             interpolation lowers every part, literal or `String`, to
             `part.to_string()` and joins the parts with `+`
             (`src/parser.yo`), so a clone here allocates one throwaway
             copy per part of every template while `String` is a `ref`
             type. It was a clone in the first round of this branch; review
             found that the cost lands on every interpolation in every
             program and in the compiler, unmeasured. At B8 this becomes the
             `.clone()` an owned result needs, so B8 must also stop routing
             a `String` part through `to_string` (append it by borrow).
             As built (D10, landed ahead of B8 on 2026-10-30): a template of
             two or more parts builds one `String`, a literal part through
             `push_str` and an interpolated one through
             `Display.append_to(self, out : &mut String)`, which `String`
             and `str` override to append by borrow; only a one-part
             template still calls `to_string`.
           - `json.yo:561` and `toml.yo:463`: the parsers hold their input
             bytes by sharing so that they never copy the input. B8
             chooses between a by-value input and one copy per parse.
           - `fs/watch.yo:118` and `string_builder.yo:187`: both already
             have the take shape (copy the field, then reset it). They
             need decision 19's `replace(&mut …)`, which `std/mem` has
             since B6-0 (2026-10-24); `string_builder.yo` uses it there.
           - `regex/match.yo:56`: every match of one search shares the
             haystack, and a copy per match would cost O(input) each time.
             B8 decides on an `Rc(String)` instead.
           - `regex/vm.yo:343`: the Save step hands the slot list to the
             thread that follows it, because the thread before it is dead.
             A clone would copy the slots in the matcher's hot loop.
           - `regex/vm.yo:542`/`543`: the VM's preallocated scratch
             buffers. `&mut self._seen` is E0911, because `NfaVm` is a
             `ref` cell and `self` is in use while the borrow is live.
           - `string.yo:279`/`290`: `String`'s copy-on-write byte-list
             helpers, which B8's newtype rewrites.
       - **The listing undercounts.** A copy of a collection whose element
         type has no `Clone` is neither rewritten nor listed
         (`issues/fixed/2026-10-22-explicit-copy-migration-omits-copies-of-a-type-without-clone-from-its-listing.md`,
         S3; fixed by P8, which lists them). Two such sites were found next to listed ones:
         - `fs/walker.yo`'s `return(results)`. `_filter_by_pattern` now
           takes `results` by value, and its one caller passes a dead
           local.
         - `NfaCompiler.compile`'s `group_names` field store. It is left
           as it is, for B8's probe.
       - **The dry run after B3** (the tree binary built at `cdc55602d`,
         develop `b14840077` plus this branch) inserts nothing and lists 33
         sites:
         - 30 are the deferred sites above, and 2 are the no-edit moves.
         - The 33rd is new: `ArrayList.push`'s `value`, "copied in a generic
           body". It appeared with develop's compiler changes (#1542/#1543),
           not with a std edit. Its only later mention is the proof-only
           `ensures` clause, so at run time the copy is a move. B8's probe
           shows whether E0901 agrees.
         - The first round's dry run also proposed 2 insertions that came
           from the projections: `match(url.host(), …)` and
           `match(url.query(), …)` in `std/http/client.yo` copy the
           borrowed `Option` they match. The tool's `.clone()` is applied
           there.
       - Seed constraint: every form used here (projections, local
         borrows, borrows inside `io.async` bodies, in-place element reads)
         is accepted by the v0.2.68 seed. `yo check ./std` and
         `yo check ./src` with the seed and `--std-path ./std` pass.
       - Cost today: `String` and `ArrayList` are still `ref` types, so
         every `.clone()` above is a real copy now.
         - `String.to_string` is deferred (above), so string interpolation
           copies nothing new. The two cli goldens that the first round
           re-recorded (`compile-profile`, 91 → 94 std functions;
           `test-debug-heap-sees-an-arc-mutex-cycle`, 400 → 384 live bytes)
           both came from that one clone. They are back to develop's
           values, unchanged by this branch.
         - Measured: `tests/internal/compile.test.yo`, which compiles the
           compiler with the given std, run with one binary (built at
           `cdc55602d`) on develop `b14840077`'s tree and on this branch's
           tree, back to back, under `YO_TEST_LEAK_VERDICT=0` at a load
           average of about 10. Develop: 1720 s wall, 1689 s user,
           3.00 GB peak. Branch: 1728 s wall, 1696 s user, 3.01 GB. The
           difference (+0.4% user time) is inside run-to-run noise. Both
           runs need far more than the default 600 s compile deadline on
           this loaded box, so the first round's two deadline failures were
           not caused by B3.
         - Not measured: the compiler's own `check`/`compile` time and RSS
           with this std against develop's. `yo check ./src` with the tree
           binary built from this std peaked at 1.12 GB (9:09 wall, under
           load); no develop baseline was taken in the same conditions.
       - Tier 1, at `cdc55602d` (develop `b14840077` plus this branch; the
         later rebase onto develop `56dd8253f` touched no file this branch
         changes: #1541 is `src/parser.yo` with its tests and docs, and
         #1548 is plans and issue repros):
         - `yo build --std-path ./std` with the v0.2.68 seed passes.
         - `check ./std` passes under both the seed and the tree binary.
           `check ./src --std-path ./std` passes under both, run under a
           12 GB cap.
         - The 72 test files that exercise the touched APIs were run one per
           call: `tests/collections/*`, `tests/string/*`,
           `tests/encoding/*`, `tests/io/*`, `tests/http/*`, `fs`, `net`,
           `url`, `regex`, `cli`, `process`, `fmt`/`format_specs`, `path`,
           `log`, `glob`, the `error*` files, and the files that name a
           changed API. 69 pass. The 3 failures are LeakSanitizer verdicts,
           which CI does not enforce, and each fails the same way with
           develop's own std:
           - `tests/net/tcp.test.yo`:
             `issues/fixed/2026-10-17-the-non-routable-connect-test-leaks-its-pending-task-at-exit-where-test-net-stays-pending.md`.
           - `tests/net/unix.test.yo`:
             `issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md`.
           - `tests/http/http_limits.test.yo`, which fails only some of the
             time:
             `issues/2026-10-23-a-fetch-cut-off-by-a-1ms-timeout-sometimes-leaks-16-bytes.md`.
         - `tests/internal/compile.test.yo` passes 4/4 (the timing runs
           above), and `tests/internal/lsp_protocol.test.yo` and
           `error.test.yo`, which import `std/encoding/json`, pass, all
           under CI's `YO_TEST_LEAK_VERDICT=0`.
         - cli-diff with the in-tree binary: 425 pass, 1 skip (network),
           0 golden diffs. A copy of the binary staged outside the checkout
           fails `init*`, `skills-install*` and `build-stamp-dotted-dir`,
           because it cannot walk up to `.github/skills`; that is the
           staging, not the branch.
         - The explicit-copy dry run is the one above.
       - Tier 1 again after the rebase onto develop `265faa941` (#1549,
         the explicit-copy migration's S1 fixes in `src/`), at `11ee5cb9e`:
         - `yo build --std-path ./std` with the v0.2.68 seed passes;
           `check ./std` passes under the seed and the tree binary, and
           `check ./src --std-path ./std` under the tree binary.
         - The 133 language test files that import a touched std module
           (the earlier 72 plus every file importing `std/fmt` or
           `std/error`) were run one per call. 131 pass. The two failures
           are the LeakSanitizer verdicts already listed above
           (`tests/net/tcp.test.yo`, `tests/net/unix.test.yo`).
           `tests/http/http_limits.test.yo` passed this time.
         - `tests/internal` in-process under `YO_TEST_LEAK_VERDICT=0`: the
           first 49 files alphabetically (through `lsp_protocol`, which
           covers `compile`, `error`, `build_runner`, `check_watch`,
           `concurrent_test_runs` and the other importers of the touched
           `fs`/`path`/`json`/`process` modules) pass, and the run hit its
           two-hour cap inside `macro_expansion`. The remaining importers
           of those modules ran one per call and pass:
           `memory_safety_paths`, `module_invalidation`, `parser`,
           `resolver`, `type_trait_methods` and `version`.
         - Full cli-diff: 421 pass, 1 skip (network), 7 golden diffs. All 7
           are the staging diffs above (the binary was copied out of the
           checkout). The 7 re-run with the in-tree binary pass, and so
           do the 23 `context-*` cases after the `STRINGS.md` edit.
         - `docs/en-US/STRINGS.md` and `docs/zh-CN/STRINGS.md` now name the
           eleven getters, the `.clone()` a caller writes to own the
           result, and the temporary-receiver error.
         - Rebased once more onto develop `6dee22187` (#1550, #1551's B5
           `src/` globals; only this plan overlaps), and re-gated at
           `74e0d2e48`: the build, `check ./std`, `check ./src`,
           `tests/internal/compile.test.yo` and the cli-cases
           `compile-splices-only-its-own-code-spill`, `compile-profile` and
           `test-debug-heap-sees-an-arc-mutex-cycle` all pass.
   - **B4 (b). Hand edits in `src/`, by directory.** Split by N1's counts
     into PRs of at most ~250 sites (likely `src/evaluator/`, then
     `src/codegen/`, then the rest).
     - Scope: the 644 `src/` sites, the re-routed `return` sites, and the
       V2a blockers (the bullet above): `EvalContext`'s eight collection
       fields that `copy_eval_context` shares (`src/evaluator/context.yo:1796`),
       the `__yo_ptr_eq(&hit.cap_vals, cap_vals)` identity test
       (`src/env.yo:2941`), the tree payload lists written in place
       (`TypeValue.SomeT`/`TraitT` constraint lists, `AstExpr` call
       arguments, the comptime-place model, `module_loader`'s cached
       arrays), and `Environment`'s shared frame list
       (`tests/internal/env.test.yo`'s "snapshot_env shares the frame list until the source pushes or pops" asserts `ref_count(env.frames) == 2`).
       (2026-10-20, branch `perf/share-envs-at-adopt-sites`: the frame list
       is now `Rc(ArrayList(Frame))`, copy-on-write through
       `env_frames_for_write` + `Rc.make_mut`, and the 62 four-field adopt
       blocks are one `env_adopt(&env, &info.env)` that shares every field;
       no `RefCell` is needed, since no two owners write one list on purpose.)
       A list two owners write on purpose becomes `Rc(RefCell(...))`
       (decision 46) once B0 is in a seed; until then `Rc(...)`, which
       decision 46's census (`YO_AUDIT_RC_WRITE`, not built yet) will
       list.
     - Needs: B1; B0 in the seed for the `RefCell` sites.
     - Tier 1: build; the internal files importing each changed module
       (more than ~8 → in-process); fixpoint recommended for the evaluator
       PR.
   - **B5. The collection globals become `RefCell` globals** (open
     question 1).
     - **Status 2026-10-22 (as built, `feat/v2b-b5-refcell-globals`): the
       `src/` sweep is done; `tests/` is not.**
       - `src/` holds 379 unmarked module-level `ArrayList`/`HashMap`/
         `HashSet` globals: 374 declared `(g : T) = T.new();` (26 of them
         wrapped onto two lines by `yo fmt`), `g_token_intern := ...`
         (`token.yo`), `g_empty_path_collection`, typed through its alias
         `PathCollection`, and three sets built once by a function
         (`BuiltinYoInlineFunctions` and `PrimitiveTypeTags` in
         `codegen/constants.yo`, `_c_reserved_words` in
         `codegen/utils/index.yo`). 373 are now unmarked `RefCell` globals
         used through `with` and `with_mut`; six stay plain bindings
         (below). The first pass missed the 26 two-line declarations,
         because its candidate list came from a one-line text grep; review
         caught them. The authoritative check is the compiler's own audit:
         on the finished tree, `YO_AUDIT_GLOBAL_LEND=1 yo check ./src`
         lends five plain collection globals, all immutably (`.contains`,
         `.get`, `.len`, and `g_empty_path_collection` as the `arg-imm`
         operand of `__yo_ptr_eq`), and writes none.
       - N6 on the original tip saw a `recv-mut` lend or a write for all but
         two of the converted globals. Those two, `g_range_ty_cache` and
         `g_range_incl_ty_cache` (`evaluator/calls/index_trait.yo`), are
         written through a local alias. `g_skipped_test_bodies`
         (`evaluator/exprs/test.yo`) and `g_copy_pointers`
         (`evaluator/utils.yo`), which #1537 added during the sweep, are
         converted too.
       - Six stay plain bindings because nothing writes them after the
         initializer: `g_empty_value_cell` (`env.yo`) and
         `g_empty_path_collection` (`expr_info.yo`), the shared empty
         sentinels; `g_scope_names` (`expr_info.yo`), which is only read;
         and the three built-once sets above.
       - Four `mut(...)` globals hold a collection and are outside B5:
         `g_lb_lookahead_stmts : ArrayList(AstExpr)` (`evaluator/utils.yo`)
         and the `Option(ArrayList(...))` globals `g_last_error_diagnostics`,
         `g_swallowed_diagnostics` (`error.yo`) and `g_module_begin_exprs`
         (`evaluator/context.yo`). Each is written only by reassignment and
         read by value (copied out or matched on), never lent (a lend of a `mut` global is
         already E0916), so decision 47 covers them as they are.
       - A runtime global cannot be exported, so every use was in the
         declaring file. The rewrite was mechanical: `G.m(args)` became
         `G.with_mut(x => x.m(args))` for a writing method (`insert`,
         `remove`, `push`, `pop`, `clear`, `split_off`, ...), and
         `G.with(x => x.m(args))` otherwise.
       - The hand edits:
         - the indexed stores (`G(i) = v`) became `with_mut` blocks, and
           the take-out/store-back of `values/impl.yo`'s bucket lists reads
           the slot with `with(xs => xs(i))` and writes it with `with_mut`;
         - `type_identity_slot(&G, ty)` became
           `G.with(xs => type_identity_slot(xs, ty))`;
         - `_note_fid_in(&mut G, …)` moved inside `with_mut`;
         - the three `G.drain((G.len() - n) .. G.len())` read the bound
           from the closure's binding, since a nested access to the same
           cell panics;
         - arguments that run analysis code (the fusion verdict, the SMT
           sort encoder, the env snapshot, the intern key) are evaluated
           before the access.
       - No `src/` global is reached from a spawned thread: the compiler
         spawns none, and `build_runner`'s `io.spawn` tasks share one event
         loop.
       - Left as they are, for B7–B9:
         - sixteen `keys()`/`values()`/`into_iter()` iterators still leave
           the closure holding the map's handle;
         - three accessors (`env_reads`, `codegen_read_keys`,
           `get_module_level_init_exprs`) return the global's handle through
           `with(xs => xs)`, which keeps today's sharing; the flip turns
           those reads into E0901, and they become `.clone()`.
       - The 24 `tests/` globals were not converted. They are the scenarios
         that pin today's handle-global rules (`global_lend`,
         `ref_field_borrow`, `send_sync`, `parallelism_soundness`, the D1
         cli fixtures) or ownership traces (`rc`, `move_only`,
         `algebraic_effects`, `async/sm_ownership`). B8, which changes those
         rules, rewrites them with their expectations.
       - Not run: N5 (below). The v0.2.69 release window forbids RSS and
         timing measurements, so the "a mark is a flag check" claim is
         unmeasured. Each `RefCell` global also allocates one `Box` slot
         at module initialization (`std/sync/refcell.yo`).
     - Scope: the 353 `src/` globals (~1,570 uses, 66 files; N6 gives the
       written ones) and the 24 in `tests/`. A global nothing writes after
       its initializer stays as it is.

       ```yo ignore
       // today: a ref handle, mutated through its methods without `mut`
       g_seen := HashSet(String).new();
       g_seen.insert(name.clone());
       // after B5 (constructor spelled as B0 lands it):
       g_seen := RefCell(HashSet(String)).new(HashSet(String).new());
       g_seen.get_mut().insert(name.clone());
       ```

     - Needs: B0 in `SEED_VERSION` (the projections), decision 47 globals
       Generation B. Valid before the flip. **Decided 2026-10-20
       (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 3): B5 uses `with`/`with_mut` only and
       does not wait for the projections; `get()`/`get_mut()` wait for
       decision 43 step 2 with `Rc.get_mut`. The `get_mut()` example above
       is superseded.**
     - Tier 1: build; `tests/global_lend.test.yo`; in-process internal; N5
       (a `RefCell` mark is a flag check, not an allocation).
   - **B6 (c). Decision 20's accessors.**
     - Scope, std: `get_cloned` beside every copying accessor (`get`,
       `first`, `last`, `front`, `back`, `peek`, `get_key_value`,
       `get_index`, `first_entry`, `last_entry`); std's own 246 calls read
       in place (`xs(i)`) or clone; `ArrayList.clone`/`Array.clone` clone
       through the slot, closing `issues/fixed/arraylist-clone-copies-elements-out-through-get.md`
       and `issues/fixed/array-clone-copies-self-out-of-the-borrow.md`.
     - Scope, compiler: E0901 raised inside a specialized std accessor body
       is reported at the caller outside std, with decision 20's text
       (`xs(i)`, `get_cloned(i)`, `with`); the census knob N7; and
       `yo fix --migrate cloned-accessors`, which rewrites `.get(` to
       `.get_cloned(` where the instantiated element is a unique-buffer
       category (`_ic_category_is_unique_buffer`) and lists the call when
       the bound result is written afterwards (`match(m.get(k), .Some(l) =>
       l.push(x))` writes the shared list today). Run it over std, src and
       tests in the same PR.
     - As retired (2026-11-03, consultation #17, `VERDICTS-17.md`):
       `--migrate cloned-accessors`, N7 (`YO_AUDIT_COPYING_ACCESSOR`) and
       `--hot-path` were deleted with the `BTreeMap` flip (B10, v0.2.74),
       together with `--migrate explicit-copy` and the written-after, flow,
       loop and raw-pointer tables both read. After the flip the copy inside
       the specialized accessor is E0901, re-anchored at the caller with the
       same `_copying_accessor_info` help, so the recorder has nothing left
       to see. They last shipped in v0.2.73; the caller re-anchoring and
       `check-accessor-copy-names-get-cloned` stay.
     - E0901 surface: roughly 2,100 accessor unwraps in `src/` of all
       element kinds (§6: 3,314 owned-temporary bindings, 7 of 11 from an
       accessor); the buffer-owning share is N7's number.
     - Needs: B1. The std half is not seed-gated; the migration and the
       diagnostic are tree-compiler only.
     - Tier 1: build; `tests/collections/*`, `tests/string/*`,
       `tests/copy_trait.test.yo`, `tests/move_only.test.yo`,
       `tests/index.test.yo`, `tests/derive_clone_complex.test.yo`; a new
       cli-case `fix-migrate-cloned-accessors`; in-process internal.
   - **B7 (c). Decision 39's iteration and decision 20's entries.**
     - **Generation A landed first (2026-10-17, #1429; decision 39's "the shape, settled
       2026-10-17" is the design).**
       - The borrowed `for` already walks a `BorrowedWalk` cursor over a
         local borrow, for every std collection including the maps and
         `LinkedList` (open question 5 is answered there).
       - `indices()` exists on `ArrayList` and `Deque`.
       - A body naming its collection is E0911, through the macro-site
         liveness rule. So the same-variable runtime-panic cases became
         compile errors already, and the panic goldens reach the
         collection through a second handle.
       - The element is the named projection `c.walk_elem(&cur)`, not the
         sketch's `&mut c(i)`, which is still rejected.
       - What B7 keeps:
         - the read walk for `for(&xs, …)` (a `walk_ref` projection and
           the `src/expr.yo` rewrite; landed as B7a, 2026-10-23);
         - `into_iter(self : Self)`;
         - the `*Ptr` iterators under the pragma;
         - `HashMapEntry`;
         - the guard keeping only an `Rc` root's flag (B8).
     - Scope (as planned on 2026-10-16):
       - The borrowed `for` becomes a walk over a local borrow of the
         container, so a write to it inside the body is E0911, not a
         runtime flag. No copy of the container is made; the guard keeps
         only an `Rc` root's flag.

         ```yo ignore
         // for(&mut xs, x => body) on an index-addressed container
         c := &mut xs;
         (i : usize) = usize(0);
         while(i < c.len(), i = (i + usize(1)), {
           x := &mut c(i);
           body
         });
         ```

       - Maps and `LinkedList` walk a cursor (open question 5).
       - `into_iter(self : Self)` consumes, and its iterator moves elements
         out (`__yo_ptr_read`) and drops the rest; `indices()` returns
         `Range(usize)`; `iter()` and the `*Ptr` iterators move under
         `pragma(Pragma.AllowUnsafe)` beside `ptr()`.
       - `HashMapEntry` stops holding the map: `.entry(` (5 std, 17 tests)
         becomes decision 20's `with` shape.
       - The call sites: about 27/10/63 `.into_iter()`, 5/15/28 `.iter()`
         and the value-form `for` loops (about 11/20/114) in
         src/std/tests. A chain over a live container writes
         `xs.clone().into_iter()`.
     - Needs: B6 (the iterators read through the accessors). Valid before
       the flip: a `ref` container moved into `into_iter` still copies.
       Closes `issues/fixed/collection-iterators-have-no-sound-post-v2b-shape.md`.
     - Tier 1: build if src changed; `tests/for_macro_borrow.test.yo`,
       `tests/for_macro_borrow_strict.test.yo`,
       `tests/iterator_combinators.test.yo`,
       `tests/iter_filter_closure.test.yo`, `tests/collections/*`,
       `tests/async_await.test.yo`; `compile.test.yo` (a prelude change);
       cli-diff (the seven runtime-panic cases, `inout-for-*-panics`,
       `inout-interior-borrow-growth-panics` and
       `inout-self-method-under-borrow-panics`, keep their panic until B8,
       since their containers are still `ref`); docs (en and
       zh-CN) for `for`.
   - **B8 (d). The flip: `ArrayList` and `String`.**
     - Before opening it, run the probe (N4) until it is clean: a
       never-merged branch `wip/v2b-flip-probe` that holds only the std
       change below, rebased on each tip, checked with the SEED binary
       (CI's stage 1): `yo check ./std --std-path ./std` and
       `yo check ./src --std-path ./std`, then the language tests that
       name `String` or a collection. Each remaining E0901 goes back into
       B3–B7-style fixes on develop. Treat each count as a lower bound: an
       error can hide the rest of its function.
     - Scope: `ArrayList(T)` drops `ref(...)` and implements `Drop`,
       `Trace` (A1) and `Clone` (through the owner, §3.11);
       `String :: newtype(_bytes : ArrayList(u8))` with `string.yo`'s 223
       `_bytes` sites rewritten; whatever the probe left; the tests that
       assert sharing (`ref_count` of a list or string, e.g.
       `tests/collections/array_list_convenience.test.yo`); the S1's test
       (`issues/fixed/a-write-through-a-string-copy-is-lost-when-the-string-was-empty.md`
       moves to `fixed/`); docs in both languages, the instructions and
       the skills cheatsheets; `plans/archive/STRING_VALUE_SEMANTICS.md`'s status.
     - Flips: every implicit copy of a `String`, an `ArrayList` or a value
       aggregate holding one, whose source lives on, is E0901.
     - Needs: B1–B7 landed. The std change itself needs no newer seed than
       B5 did.
     - Tier 1: `yo build --std-path ./std` with the seed (the stage-1
       check); `tests/collections/*`, `tests/string/*`,
       `tests/move_only.test.yo`, `tests/copy_trait.test.yo`,
       `tests/cycle_collector.test.yo`,
       `tests/for_macro_borrow*.test.yo`, `tests/index.test.yo`,
       `tests/rc.test.yo`, `tests/async_await.test.yo`,
       `tests/comptime.test.yo` (CTFE now runs a value list),
       `tests/encoding/*` (`JsonValue`); in-process internal (the LSP files
       read `JsonValue`); cli-diff; fixpoint.
     - **The isolated-transfer replacement probe gates B8** (moved here
       from `plans/archive/MACRO_AND_ISO_REMOVAL.md` A6 when Part A was
       pulled forward to v0.2.68, maintainer 2026-10-21). B8 adds it as a
       test: a `String` and an `ArrayList(String)` moved into a spawned
       thread and back by value. It must pass on B8's tree. It cannot pass
       earlier: from v0.2.68 until B8, no `String` or collection crosses a
       thread.
     - Goldens: `audit-implicit-copy-lists-copies-of-live-values`,
       `fix-migrate-explicit-copy` (its left-as-written sites are E0901
       now), the seven runtime-panic `inout-*-panics` cases (on a value
       root a static error replaces the panic; read each diff), and the
       seven cheatsheet-hash cases (`init*`, `skills-install*`,
       `build-stamp-dotted-dir`).
     - Ratchets: `check_src_main_alloc_calls` DROPS (one allocation per
       non-empty list instead of two, no count traffic). Lower it in this
       PR with a dated comment in `scripts/bootstrap/memory-ratchet.tsv`
       naming B8 and the before/after counts. Re-measure
       `check_src_main_max_rss_kb` and `compile_src_main_peak_kb` (±10%):
       the 359 `Option(...)` fields grow (open question 3) while every
       40-byte cell goes.
   - **B9 (e). `HashMap` and `HashSet`.** The second-largest surface (978
     and 444 `src/` mentions). `HashSet` becomes a value wrapper of
     `HashMap(T, unit)`. Its move-only key and value prerequisite landed
     in #1420
     (`issues/fixed/a-hashmap-of-a-move-only-key-or-value-does-not-compile.md`).
     Probe first, as for B8; same Tier 1 shape with
     `tests/collections/hash_*` and `std/collections/hash_*.test.yo`;
     ratchet: lower the
     allocation baseline again if it leaves ±5%.
   - **B10 (e). `Deque`, `BTreeMap`, `OrderedMap`, `PriorityQueue`.** Few
     `src/` uses (4, 3, 2, 2); the surface is std and tests (113, 86, 47,
     48 mentions). One PR, or two if the probe is large.
   - **B11 (e). `StringBuilder`, `HeaderMap`.** (`LinkedList` left this
     step: it was removed on 2026-10-24 instead of migrated; see open
     question 5's amendment.) `StringBuilder`'s docs
     promise sharing (`std/string/string_builder.yo`); it becomes a value
     like Rust's `String`, and a shared builder is `Rc(RefCell(StringBuilder))`.
   - **B12 (f). `Dyn`, Generation A** (decision 7, §3.7). Codegen owns the
     layout (`src/codegen/functions/dyn.yo`), so this is compiler work: a
     `clone` vtable slot replaces the retain/release slots, and a `Dyn` copy
     whose source lives on is E0901 outside std/src. Small surface: §6
     counted 9/6/8 copies. Tier 1: build; `tests/dyn.test.yo` and the
     test files that name `Dyn(`; internal files importing `dyn.yo`; cli-diff;
     `docs/*/DYN_DESIGN.md`.
   - **B13 (f). `Dyn`, Generation B,** on the seed after B12: the std/src
     copies take `.clone()` or move, then the error applies everywhere.
     As built (2026-10-28, branch `vbd/b13-dyn-gen-b`):
     - `dyn_copy_rule_applies` is `type_holds_dyn_by_value(ty)` alone. It
       consults no exemption list, so the store, scripts, `build.yo` and
       macro expansions are judged too
       (`issues/fixed/2026-10-25-dyn-copy-rule-inherits-stds-exemption-removal-from-the-locals-list.md`).
     - Nearly every std/src copy was an error being kept. A handler borrows
       the error it catches (`throw(error : &AnyError)`), so a trap that
       returns it, a stored first error and `Error.source` all copy a
       borrowed `Dyn`. As a **v0.2.73 INTERIM only**, `AnyError` lists
       `Clone` (`Dyn(Error, Clone)`): `Error.source` returns
       `Option(Dyn(SelfTrait, Clone))`, a clone of the cause; `Context`
       derives `Clone` and `Context.new` takes its cause by value; the std
       error types derive `Clone` (nine of them), and so do `YoError` and
       `ExitWith`. The `Clone` bound is NOT decided. It exists because
       `Option(&T)` is a comptime error until step 3.
     - **The end state (B13 consultation verdict, 2026-10-29).** `AnyError`
       is a move-only `Dyn(Error)` with no `Clone` bound, Rust's
       `Box<dyn Error>`. `Exception.throw` and `ResumableException(T).throw`
       take `error : AnyError` BY VALUE: the handler owns what it catches
       and keeps it by moving. Sharing an error is opt-in (`Rc(AnyError)`,
       `Arc(Dyn(Error, Send, Sync))`). Rejected for good: an `Rc`/`Arc`-
       backed `AnyError`, `Rc` links in the chain, and an interim
       callback/`has_source` API.
       - **B13-b, errors by value**, is its own PR stacked on B13, aimed at
         the v0.2.73 cut and time-boxed to its freeze (otherwise it is the
         first PR of the v0.2.74 window, before step 2). It flips both
         `throw` signatures, rewrites the 36 `src/` `exn.throw(&x)` sites,
         and turns the handler keep sites into moves. It keeps the `Clone`
         bound. As built (2026-10-29, branch `vbd/b13b-errors-by-value`):
         the handler parameter is owned, so a handler-local helper taking
         the error (`_reported_at_user_call`, `_with_instantiation_note`,
         `_record_codegen_error`, `codegen_report_error`, `_flag_walk_abort`)
         takes `err : AnyError` and returns or stores it by move; a read-only
         use lends it (`render_any_error(&err)`, 8 sites by `yo fix
         --migrate markers`, the rest by hand); `downcast(err, T)` takes the
         owned error. Flipping the parameter surfaced a new S1: a handler
         whose body is a bare `unwind(...)` released its parameter before
         the operand read it (`e -> unwind(e.to_string())`,
         `issues/fixed/2026-10-29-a-handler-whose-body-is-a-bare-unwind-releases-its-parameter-before-the-operand-reads-it.md`).
         B13-b fixes it together with the open S1
         `issues/fixed/2026-10-23-an-effect-handler-unwind-releases-a-local-before-its-operand-reads-it.md`.
         `generate_unwind` now evaluates the operand into a temp, then emits
         the tail's parameter drops with its drop preamble. The compiler's
         three traps are block bodies until the seed carries the fix.
       - **v0.2.74, with decision 43 step 3 (N2).** `AnyError ::
         Dyn(Error)`, and `Error.source` returns `Option(&Dyn(SelfTrait))`.
         `root_cause` returns `&AnyError`, `error_chain` lends, `Context`
         drops `derive(Clone)` and `downcast`/`is` borrow a link. The
         `compile-io-async-body-swallowed-error` golden reverts to
         `dyn(Display + Error)`. The std error types' `derive(Clone)` stays.
     - A `mut` global holding a `Dyn` can be neither lent (E0916) nor copied
       (E0901), so std/log's sink and two src globals (`g_codegen_error`,
       `g_walk_abort`) became unmarked `RefCell` cells. `std/log.set_sink`
       takes the sink by value. The guarded-evaluation error lists `pop`
       their error instead of copying `last()`.
     - The kind is still off the type predicates. The lookahead's "B13
       moves the kind into the predicates and deletes these checks" is
       deferred, because it changes the C emitted at every `Dyn` copy.
   - **B14. Follow-ups the flips make possible.**
     - The verifier drops its list-alias model (`list_alias_locals` and the
       `distinct(...)` hints, `src/verifier/vc.yo` around L773, L5320 and
       L6987), and `Rc(ArrayList)` parameters become outside-subset. Tier 1:
       `yo verify ./tests/spec --format json`, `tests/spec/*`.
     - Decision 27's elision and lint (open question 6).
     - Re-time `check ./src` and record the RC share, as the as-built
       "Expected RC and allocation effect" bullet asks.

4. **Open questions, with recommendations.**
   1. **Value globals after the flip.** A collection global written through
      `push`/`insert`/`clear` becomes a value global: E0917 when unmarked,
      and E0916 on every lend when marked, including `.len()`
      (`tests/global_lend.test.yo:122-125`). `thread_local(mut(...))` is the
      same rule.
      - **Recommendation: an unmarked `RefCell(T)` global**, Rust's
        `thread_local! { static G: RefCell<T> }`. The binding is immutable,
        so it is lent freely; the cell checks re-entry at run time (an
        `insert` whose `Hash` impl reaches `G` panics instead of corrupting
        the table); one-line uses keep one line (`G.get_mut().push(x)`). This
        pulls `RefCell` (decision 46 step 1) ahead of V2b's flip as B0, and
        B4 needs it too for the payload lists written in place.
      - Rejected: `mut(G)` (about 1,570 uses become copy-out/write-back);
        `thread_local(mut(...))` (the same E0916); a `ref` box
        (`Shared(T) :: ref(struct(v : T))`), which keeps today's semantics
        but re-creates the hidden sharing V2b removes and is deleted again
        at V5. Keep the box only as a fallback if B0 misses the release
        before B8.
      - **Decided 2026-10-17: an unmarked module-level `RefCell(T)` global,
        `G := RefCell(T).new(...)`, used through `with`/`with_mut`.**
        - B5's spelling is `G.with_mut(g => g.push(x))` and
          `G.with(g => g.len())`; `RefCell` has no `get_mut()` yet (see B0's
          status). B5 does not wait for the projections.
        - Probe on develop `5425cd7bf` (`yo check`, then an ASan run):
          - an unmarked `G := RefCell(ArrayList(i32)).new(...)` global
            written through `with_mut` and read through `with` checks and
            runs clean;
          - the same global reached from a `Thread.spawn` closure is a
            compile error ("references the module-level global 'G' …
            which is not Sync"), so a module-level cell cannot be shared
            across threads by accident;
          - `thread_local(G) := RefCell(...)` is rejected ("A thread-local
            cannot hold a reference-counted type"), so the
            `thread_local!` form is not available today.
        - A global that several threads write is a `Mutex(T)` global, as
          that diagnostic says. Whether any of the 353 counted in B5 is
          reached from a spawned thread is not measured. N6's census
          answers it, and the compiler rejects such a use regardless.
        - The reordering this needed already happened: `RefCell` landed
          with decision 46 Generation A (#1415) ahead of step 8.
        - A reassigned explicit-copy global is a different shape: a
          `mut(G) : String` set once per command and read by copy (nine
          in src after decision 47 globals Generation B, #1414). Its read
          `v := G.clone()` stays legal: a structural `clone()` receiver is
          exempt from E0916. The exemption is recursive: every `Clone`
          impl the clone reaches must be derived or std-structural, so no
          user code can reach `G` during the borrow, and a user
          `impl(T, Clone)` anywhere inside stays E0916. The rule is
          decided with #1414's question doc. It is a compiler change that
          is not seed-gated, and it lands before or with B1, whose sweep
          writes those clones.
   2. **Escaping copies**
      (`issues/retired/2026-10-14-explicit-copy-migration-cannot-see-writes-through-an-escaped-copy.md`).
      - **Recommendation: the doc's own** (option 1, with option 3's split
        for `return`). Build the split as B1's first commit: a `return`
        whose source is rooted at a `&`/`&mut` parameter is listed, not
        rewritten. B3/B4 turn those into projections where the caller reads
        or writes through, and into `.clone()` where it stores. Field stores
        and arguments keep the automatic `.clone()`; the V2a list of lists
        shared on purpose (the blockers above) is reviewed by hand in B4.
      - The safety net is behavioral, not E0901: the language suite, the
        fixpoint and the self-hosted tests on the B1, B4 and B8 heads.
      - **Decided 2026-10-17: as recommended.** B1 is not ready without the
        `return` split as its first commit.
   3. **`Option(String)`/`Option(ArrayList)` fields grow from one word to
      four** (359 field lines in `src/`, 14 in `std/`, 167 in `tests/`;
      every plain `String`/`ArrayList` field grows from one word to three).
      - **Recommendation: accept it in B8 and measure** (N5). Each
        non-empty list loses a 40-byte cell, so the net RSS change is not
        known in advance.
      - If `check_src_main_max_rss_kb` or `compile_src_main_peak_kb` leaves
        its ±10% band upward, restore a niche the way Rust does (`Vec`'s
        `NonNull::dangling()`): `_ptr` non-null, pointing at a static
        sentinel when empty, so `Option(ArrayList(T))` is three words again.
        That needs a codegen niche for a struct whose field is a non-null
        pointer (a compiler Generation A, then std on the next seed), so it
        is a follow-up pair, not part of B8.
      - **Decided 2026-10-17: as recommended.**
   4. **`get`'s gate (decision 20).** `where(T <: Copy)` would reject
      `ArrayList(AstExpr).get` and every other `ref` element, which no
      `ref` type can satisfy; those are most of `src/`'s 6,974 `.get(`
      calls.
      - **Recommendation: no bound.** The copy in the specialized body is
        the check (the same predicate as E0901), and B6 reports it at the
        caller with decision 20's text. Decision 43 later reshapes `get` to
        `-> Option(&T)`, as Rust's, and `get_cloned` becomes a convenience.
      - **Decided 2026-10-17: as recommended.**
   5. **Cursors for maps and `LinkedList` in the borrowed `for`.** An index
      walk needs an index.
      - **Recommendation:** a std-internal cursor (`usize` bucket or slot
        index, with `&`/`&mut` projections to the key and value) that the
        prelude's `for` calls, as decision 39's `indices()` does for lists;
        `LinkedList` moves its nodes to raw pointers under
        `pragma(Pragma.AllowUnsafe)` (Rust's `LinkedList` uses `NonNull`),
        which gives it a cursor and removes its `ref` nodes before V5.
        Record each as an "as built" note in B7/B11.
      - **Decided 2026-10-17: as recommended.**
      - **As built (decision 39's Generation A, 2026-10-17).** The cursor
        is the prelude trait `BorrowedWalk`, public rather than
        std-internal, so that a user collection can be a source too
        (`issues/retired/borrowed-for-over-user-defined-collections.md`,
        option 2). The maps' element is the entry: one `walk_elem`
        projection to the `Tuple(K, V)`, not separate key and value
        projections. `LinkedList`'s cursor is its current `ref` node until
        B11 moves the nodes to raw pointers.
      - **Amendment (2026-10-24): `LinkedList` removed rather than
        migrated.** Grounds: no consumer in src/std/deps; a surface `Deque`
        and `ArrayList` already provide; it was std's only intrinsic `Rc`
        cycle, so removal is P6's goal at zero cost and leaves nothing for
        W6b to leak. A future list, if a use case appears (O(1) unlink with
        stable handles, LRU), is a value type over raw `?*_Node(T)` with a
        cursor API or an arena list, designed after VBD; `Weak` back-edges
        remain rejected. Its `cycle_collector.test.yo` cases are deleted
        without replacement, since W6b deletes the collector
        (`plans/handover/VBD_LOOKAHEAD_2026-10-23.md` D23).
   6. **Decision 27's lint timing.** Decision 27 puts the lint in "the
      first `yo fix` sweep". A2 inserts `.clone()` only where the source is
      used again, so the lint has nothing to find in B1's output; the clones
      it should catch come from hand edits.
      - **Recommendation:** land it in B14 with the elision, and amend
        decision 27's phase line to say so when B14 lands.
      - **Decided 2026-10-17: as recommended.**

5. **Agent briefs, one per PR.** Read AGENTS.md, the current handover and
   this section first. Work in a worktree under `~/Workspace/Yo-wt/`, take
   every heavy step through `scripts/heavy-lock.sh`, never edit a worktree
   while a build or migration reads it, and run `yo test` with one path per
   call.
   - **B0 — `RefCell(T)` Generation A.** Purpose: the cell B4 and B5 need.
     The type, `with` and `with_mut` landed as #1415; what remains is the
     projections, which B5 does not wait for. Spec: §3.10's `RefCell`
     bullet, decision 41, decision 46 step 1. Steps: `get`, `get_mut`; the compiler's expression-scoped mark and
     the binding ban; `Send` iff `T <: Send`, never `Sync`; tests for
     re-entry panics and the binding error. Tier 1: B0's. Pitfall: the
     projections are seed-gated for src; land before the next release cut.
   - **B1 — the A2 sweep (std, src).** Purpose: spell every copy the flip
     will reject while it is still legal. Spec: "A2, the migration";
     open question 2. Steps: the `return` split commit; N1 on the tip;
     `yo fix ./std` and `./src --migrate explicit-copy` with the
     tree-built binary; `fmt --check` with the same binary; gate; N5;
     merge in one window. Pitfalls: re-run, do not hand-merge, on a
     conflict; a generic std body is skipped by design; the allocation
     count rises.
   - **B2 — the A2 sweep (tests, scripts, `markdown_yo`).** Purpose: the
     same for everything else the tree compiles. Steps: N2/N3 per file;
     apply; release `markdown_yo` and raise `yo.toml`'s range. Pitfalls:
     one file per `yo fix` run; check that `test(...)` bodies were reached
     (a test file whose dry run lists nothing but copies strings is
     suspect); re-record only goldens whose diff is the insertion.
   - **B3 — std hand edits.** Purpose: the 97 left sites plus the re-routed
     returns and generic bodies. Steps: N1's std list; decide borrow,
     projection, clone or `take` per site, writing the reason in the
     commit; tests per module. Pitfall: an accessor that returns a field
     usually wants a projection, not a clone.
   - **B4 — src hand edits (one PR per directory).** Purpose: the 644 left
     sites, the re-routed returns and the V2a blockers. Steps: N1's list
     for the directory; the blockers' `Rc(RefCell(...))` decisions recorded
     as "as built" notes; internal tests for touched modules. Pitfalls: a
     snapshot that must stay a snapshot (`copy_eval_context`) takes
     `.clone()`, a list two owners write takes a cell; never leave a site
     silently writing a copy.
   - **B5 — collection globals to `RefCell`.** Purpose: keep the 353 handle
     globals legal after the flip. Steps: N6; rewrite each written global
     and its uses; leave read-only ones. Pitfall: a global a spawned thread
     touches needs `thread_local` or a `Mutex`, not a `RefCell`.
   - **B6 — decision 20's accessors.** Purpose: no accessor copies a buffer
     owner out of `&Self`. Steps: `get_cloned` and siblings; std's 246
     internal calls; the clone S2s; the caller-attributed E0901; N7;
     `yo fix --migrate cloned-accessors` over std, src and tests. Pitfall:
     a bound result written afterwards relied on sharing; list it, do not
     rewrite it.
   - **B7 — iteration and entries.** Purpose: decision 39 at V2b. Steps:
     the `for` macro's borrowed form, cursors, consuming `into_iter`,
     `indices()`, `iter()` under `AllowUnsafe`, the entry `with` shape,
     call sites, docs. Pitfall: the prelude is in every test; select by
     the names it changes and add `compile.test.yo`.
   - **B8 — the flip of `ArrayList` and `String`.** Purpose: unique buffers
     and the explicit-copy kind. Steps: N4 until clean; the std change;
     tests, docs, goldens; N5; lower the ratchet. Pitfalls: check with the
     seed, since it is CI's stage 1; CTFE now runs value lists; move the
     S1 doc to `fixed/` with its test.
   - **B9–B11 — the other collections.** Purpose: the same flip per
     collection. Steps: a probe per PR; representation notes for
     `StringBuilder` (`LinkedList` was removed, open question 5's
     amendment); ratchet each. Pitfall: `HashSet` and
     `OrderedMap` hold a `HashMap`, so they flip with or after it.
   - **B12–B13 — `Dyn`.** Purpose: decision 7's unique `Dyn`. Steps:
     Generation A in codegen and the evaluator; Generation B after the next
     seed. Pitfall: the vtable layout is a contract between the seed's
     codegen and the tree; nothing in std/src may rely on the new slot
     before Generation B.
   - **B14 — the follow-ups.** Purpose: delete what the flips made
     unnecessary and add decision 27. Steps: the verifier's alias model;
     the elision and lint with a `yo fix` repair; the re-timing. Pitfall:
     the lint flags only clones of dead sources; a clone the program needs
     is never its target.

**V2c: decision 17.**
- **The rule.** Implicit `Rc`/`Arc` handle copies become E0901, with
  `.clone()` inserted by `yo fix`.
- **Sizing** (§6 measurement). Today's handle copies are 63 in `src/`, 136
  in `std/` and 640 in `tests/`: today's `Box`, which V1 step 1 renames
  `Rc`, plus `Arc`. Most of the `tests/` copies are handles captured by a
  spawned closure.
- **V5 inherits the rule.** V2c lands before V5, so V5's `ref` objects
  become `Rc` with explicit clones from the start. That is the larger half:
  3,049 copies in `src/`, 1,910 of them `TypeValue`/`AstExpr` (decision
  21's trees) and 791 a `return(expr)` of a plain `ref` parameter. `yo fix`
  inserts the clones, and many become borrows or moves under decision 30.
- **Bundles.** It also decides A6's `Rc` bundle fields.
- **No fallback** (decision 17). Once V5 lands, the dup/drop pair optimizer
  has no implicit copy left to cancel.
- **Design notes** (written and decided 2026-10-13):
  - **The spelling the repair inserts is `Rc.clone(x)` / `Arc.clone(x)`.**
    Decision 32 makes `x.clone()` on a wrapper E0616 when the payload has
    `Clone`, and the unapplied-constructor form needs no payload type.
    Inside a closure the copy becomes a capture-list entry,
    `{ h : Rc.clone(h) }` (decision 35's form), so `yo fix` rewrites the
    capture list and not the body. That covers most of the 640 `tests/`
    sites, which are handles captured by a spawned closure.
  - **What counts as a copy** is decision 30's rule, unchanged: a non-last
    use of a named `Rc`/`Arc` that flows into an owning slot (a by-value
    argument, a binding, a field, a capture, a return). The last use moves.
    A `&`-lent handle is not a copy.
  - **A struct with an `Rc`/`Arc` field becomes explicit-copy too**, by the
    kind rule V2b gives `String` (a composite is implicitly copyable only
    when every field is). `derive(T, Clone)` then clones each handle through
    `Rc.clone`.
  - **One PR, not two generations.** `Rc.clone(w)` has been in every seed
    since #1241, so the rule in the compiler, `yo fix <path> --migrate
    rc-clone` and the sweep of `std/`, `src/` and `tests/` can land together,
    as decision 42 did. The seed builds a swept `src/` unchanged.
    **Decided 2026-10-20 (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 1): one PR, no release
    boundary, scheduled in the v0.2.71 cut after Part A.**
  - **Measure** the dup/drop pair optimizer's emit diff on `src/` before and
    after. Each explicit clone replaces an implicit dup that the optimizer
    used to cancel, so a rise in `___dup` calls in the self-build is the
    cost to report. It is not a reason to keep a fallback.
  - **A6, the bundle. Decided 2026-10-13 (the maintainer): an effect
    bundle is a value.** `io.await` and `io.spawn` keep taking `e : E` by
    value (#1312, #1318), and a bundle is never lent.
    - **A bundle holds no owned value, and it copies implicitly.**
      - Its handlers are capture-free standalone functions. A handler body
        cannot read a local of the scope that installed it: the compiler
        rejects it, saying "handlers are capture-free by design"
        (`docs/en-US/ALGEBRAIC_EFFECTS.md`, "Handler Functions Are Not
        Closures").
      - A bundle is not `Copy` in the trait sense. A `ctl` handler cannot
        be `Clone`, so `Exception` and every record containing it cannot
        derive `Copy` (`Io` does: `derive(Io, Copy, Clone)`).
      - Decision 36's flip exempts control-bound records
        (`type_lacks_copy_for_flip`, `src/evaluator/trait_checking.yo`),
        as it does unions and C opaque types, so such a record still copies
        implicitly everywhere, not only in the effect slot. A probe on
        2026-10-13 copied one `IoExn` and one `Exception` several times
        through bindings and by-value parameters.
      - The copy duplicates handler references and `Copy` data: no owner,
        no count. A6 keeps it that way.
    - **The A6 check is unchanged.** `_check_bundle_fields_copy` rejects a
      field that `type_requires_explicit_copy` reports. Today a `String`,
      collection or `Rc` field still passes, because those kinds are still
      implicitly shared. V2b makes `String` and the collections
      explicit-copy, and V2c does the same for `Rc`/`Arc`. After both, the
      check rejects every field that owns something, so a bundle copy can
      never hide an owner. No std or test bundle has such a field.
    - **Shared state:**
      - It reaches a handler as an argument at the effect call, or as an
        `Rc` the caller passes in (ALGEBRAIC_EFFECTS.md).
      - It reaches a task through its `io.async` capture list:
        `io.async({ st : Rc.clone(st) }(e : Io) => …)`. The clone is
        spelled where the second owner appears. A probe on 2026-10-13 ran
        this with one future awaited and one spawned, sharing one cell.
      - V2c rewrites the A6 check's E0901 help text: it says "keep shared
        state in an `Rc` field of the bundle" today, which is wrong once
        an `Rc` field is rejected.
    - **Rejected:**
      - cloning a bundle's `Rc` fields implicitly at each copy, which makes
        a hidden owner;
      - an explicit-copy bundle (`io.await(f, b.clone())`), which is moot
        because a bundle cannot hold owned state;
      - lending the bundle (`e : &E`), because there is no borrowed state
        to lend, and `&` would mark every effect parameter again.
- **As built (one PR, v0.2.73 window; the numbers are this PR's sweep, on
  the tree that carries B6-c's `src/` half and the B4 follow-ups).**
  - **The rule** is E0901 for an implicit copy of a value holding a counted
    handle whose source is used again (`type_holds_counted_handle`,
    `src/types/utils.yo`), with the moves, borrows and capture lists of
    decisions 26, 30, 33 and 35 unchanged. The repair the diagnostic names
    is `Rc.clone(h)` / `Arc.clone(h)`, `.clone()` for an aggregate, or a
    capture-list entry.
  - **`yo fix <path> --migrate rc-clone`** suspends the rule and records
    every copy it would reject. It spells `Rc.clone`/`Arc.clone`/`.clone()`,
    capture-list entries, decision 33's call-site markers a capture list
    makes necessary, and `&`/`&mut` before a `match` scrutinee the rule
    would consume. A module-level scrutinee, or one an arm writes, is cloned
    instead (a borrow of it cannot be live across the arm's calls or
    writes). The migration is two-phase: a `&x` scrutinee is decided at the
    block epilogue, after its arm bindings' copies were judged as moves, so
    a second pass spells the copies of the now-borrowing bindings. The sweep
    runs passes until one inserts nothing (three).
  - **The sweep** is the tool's output, regenerated on the merge base, never
    hand-merged:
    - `std/`: 3 clones (`std/http`).
    - `src/`: 2,420 clones, 2 capture lists, 663 `&` scrutinees and 2
      call-site markers in 177 files (passes 3,083 / 4 / 0), 0 sites listed.
    - `tests/` (outside `tests/cli-cases`): 190 clones, 149 capture lists,
      24 `&` scrutinees and 2 call-site markers in 65 files (passes 345 / 20
      / 0). `tests/internal` is swept as its own batch
      (`issues/fixed/2026-10-28-a-yo-fix-batch-over-tests-poisons-later-files-after-copy-trait-test.md`).
  - **Hand edits**, each for a shape the tool does not reach:
    - Five `mut` globals the sweep clones are `RefCell` cells
      (`src/env.yo`, `src/expr_info.yo`, `src/module_manager.yo`), and they
      stay cells (decided 2026-10-29): a handle-holding reassigned global is
      a cell, Rust's `thread_local!` `RefCell` idiom, which needs no E0916
      exemption; B5's `mut(G) : String` carve-out stays for strings. These
      five plus `g_cached_prelude_module_value` were the only handle-holding
      `mut(G)` globals in `src/`. The seeds v0.2.71 and v0.2.72 also reject
      their `G.clone()` (E0916), a user-facing S2 the PR fixes
      (`issues/fixed/2026-10-25-a-clone-through-an-rc-payloads-user-clone-is-e0916-on-a-mut-global.md`).
    - Test sites in seven files: a thread capture whose implicit copy is
      now a move (`arc`), an element copy in a generic reader
      (`async/combinators`), a nested closure's capture (`async_await`,
      `issues/retired/2026-10-28-rc-clone-misses-a-nested-closures-capture-of-an-enclosing-closures-capture.md`),
      a last-use move an earlier argument lends (`internal/env_lookup`,
      `issues/retired/2026-10-28-rc-clone-moves-a-handle-an-earlier-argument-of-the-same-call-lends.md`),
      `Rc` instantiations of a generic `id` that copies `&T` (`fn`), a
      handle holder that is not `Clone` (`sync/refcell`), an `Rc(T)` copy in
      a generic method, and `ref_count` expectations that encoded the dup/drop
      cancellation of an implicit copy (`rc`).
  - **std's generic bodies stay exempt** (`set_counted_handle_std_generic`,
    the knob `YO_DEBUG_V2C_JUDGE_STD_GENERIC=1` judges them). The exemption
    is diagnostic-only: an exempt body's handle copy still lowers to a
    retain. User generic bodies are judged at each instantiation.
    - Measured with B6-c's `src/` half in the tree: `std/` is clean, and
      `check ./src` passes 38 of 276 files. The first errors of the other
      238 name four `src/` call sites, each a std reader copying a handle
      element through `T`: `src/utils.yo:447` (`HashMap.get`),
      `src/types/definitions.yo:83` (`SharedList.get`),
      `src/verifier/terms.yo:313` and `src/doc/render_json.yo:423`.
    - **Its removal is one follow-up PR in the v0.2.74 window, and it must
      merge before V5 Generation A** (decided 2026-10-29). While exempt std
      bodies still emit implicit dups, "once V5 lands, the dup/drop pair
      optimizer has no implicit copy left to cancel" does not hold. The
      follow-up moves those sites to B6's accessors (`get_cloned`, `with`,
      `xs(i)` in place) and re-runs the knob's `check ./src` until 276/276.
      It then deletes the exemption and the knob, and decides the diagnostic
      shape for std readers that copy `T`: a bound on the reader, or the
      blame at the instantiation site. V2b's Generation B for `String`
      elements reuses that answer. Until then, no std code or test may
      depend on the exemption, and the knob's `check ./std` is a ratchet.
  - **Bugs the sweep found,** all pre-existing and fixed in the PR:
    - a value reassigned in every arm after a move stayed moved where the
      arms meet
      (`issues/fixed/2026-10-27-a-value-reassigned-in-every-arm-after-a-move-is-still-moved.md`);
    - a move inside a unary operator's operand was a use after move
      (`!match(o, …)`;
      `issues/fixed/2026-10-27-a-move-inside-a-unary-operators-operand-is-a-use-after-move.md`);
    - a nested `io.async` whose implicit capture moves an enclosing
      capture left the enclosing machine dropping it too, a use-after-free
      (`issues/fixed/2026-10-28-a-nested-io-async-implicitly-capturing-a-moved-capture-is-dropped-twice.md`);
    - a structural `clone()` of a record or closure holding an `Rc` was
      E0616 in its own generated code
      (`issues/fixed/2026-10-28-a-structural-clone-of-a-record-with-an-rc-field-is-e0616.md`).

**After V2b: the allocator interface, version 2** (queued by the maintainer
2026-10-13). Today's `AllocatorVTable(alloc, realloc, free)` is Zig's
`std.mem.Allocator` shape, a context pointer plus a vtable, so any allocator
plugs in. Two of its signatures stop Zig-style allocators from fitting.
- **Alignment.** `alloc(ctx, size)` always returns 16-aligned memory. Zig
  passes an alignment to every call. Without one, no allocator can serve
  over-aligned data: 64-byte cache-line structs, page-aligned buffers,
  SIMD types. The change: `alloc(ctx, size, align)` and
  `realloc(ctx, ptr, old_size, new_size, align)`. The owner prefix then
  occupies the `max(16, align)` bytes before the returned pointer, with
  `{ctx, vtable}` in its last 16, so the raw block is recoverable from the
  pointer and `align` alone.
- **`free` knows the size.** `free(ctx, ptr, size, align)`, as Zig's `free`
  receives its slice. A size-class allocator (pool, slab) then needs no
  header of its own. The collections already know both values
  (`capacity * size_of(T)`, `align_of(T)`), and after V2b each passes them
  from one place, its private buffer type. That is why this item follows
  V2b.
- **What stays.** The per-block owner prefix: it is what lets a block
  always go back to its allocator and keeps `ArrayList(T)` one type, with
  no allocator parameter (Rust's `Vec<T, A>` puts it in the type; Zig's
  unmanaged lists make every caller pass it, and a wrong one is undefined
  behavior). Its cost is 16 bytes per explicitly allocated block; the global
  heap's own blocks carry none.
- **Documented, not changed:** a block can be freed on another thread (an
  `Arc` dropped elsewhere), so an allocator shared across threads must make
  its `free` thread-safe.
- **Seed gate.** Codegen emits the same prefix (`__yo_alloc_prefix_t`) for
  `Rc`/`Box` cells placed by an allocator, so the layout is a frozen
  contract between the compiler and `std/allocator.yo`. Generation A
  teaches the compiler the new layout and vtable behind a switch;
  Generation B moves std once a seed carries it.
- **Tests:** an over-aligned element type in an `ArrayList` through an
  aligned allocator; a header-free pool allocator that frees by the size it
  is given; and every existing counting-allocator test (`std/arena` and
  its tests were deleted 2026-10-24).
- **Then:** the allocators Zig ships become ordinary std additions, such as
  a fixed-buffer allocator, a pool, a page allocator, and a debug allocator
  that reports leaks and double frees.
- **As built, Generation A (2026-10-24, branch `vbd/alloc-v2-gen-a`).**
  The switch is `CodeGenContext.alloc_abi_v2`, set by `compile_module` from
  the shape (field order and arities) of the `AllocatorVTable` that std's
  prelude declares (`std_allocator_abi_is_v2`, `src/codegen/utils/index.yo`;
  lookahead D30). std's struct is recognized by the module that minted its
  id (under the std path), so a move inside std or a `--std-path` directory
  not called `std` does not hide it. A shape that is neither version, two
  std copies that disagree, or a version-2-shaped vtable std did not declare
  is an internal compiler error rather than a silent version 1. While std keeps version 1 the emitted C is byte-identical.
  Under version 2 the runtime declares the new vtable, an allocator-placed
  RC block (a `ref` constructor, a `dyn` box, a task, a cell primitive)
  is allocated with `__yo_rc_alloc_scoped(s, sizeof(T), _Alignof(T))`, and
  its prefix is `max(32, align)` bytes: the owner `{ctx, vtable}` in the
  last 16, where version 1 keeps it (so `__yo_scope_of_object` and std's
  `Allocator.owner_of` read one place), and the extent `{size, align}` in
  the 16 before that (lookahead D14). `__yo_rc_free` reads the extent and
  calls `free(ctx, raw, span + size, max(16, align))`, exactly the size and
  alignment `alloc` was asked for. The mutation summary's allocator-slot
  rule reads the block at argument 1 in both shapes. Generation B (v0.2.72)
  moves `AllocatorVTable`, `std/allocator.yo`, `std/arena.yo`, `box` and
  the three owned-buffer containers; a draft is on `vbd/alloc-v2-gen-b`.
  No Yo type is aligned above 16 today, so "an over-aligned element in an
  `ArrayList`" is tested through `Allocator.alloc(size, align)` directly;
  the element-type form waits for a way to declare an over-aligned type.
- **As built, Generation B (2026-10-28, branch `vbd/alloc-v2-gen-b-r2`,
  v0.2.73 window, on the v0.2.71 seed).** std's `AllocatorVTable` takes the
  version 2 shape, so codegen emits the version 2 runtime for every program.
  `Allocator.alloc(size, align)`, `realloc(ptr, old_size, new_size, align)`
  and `free(ptr, size, align)` place the owner record in the last 16 bytes of
  a `max(16, align)` prefix and refuse an alignment that is not a power of
  two; the global vtable serves alignments above 16 from the aligned family.
  `ArrayList`, `Deque` and `HashMap` tell every release the buffer's byte
  size and the element alignment. Allocator placement B2a rides the same
  PR (`plans/reference/ALLOCATOR_PLACEMENT.md` §6 B2). Tests: a ledger
  allocator that checks every `realloc`/`free` against the size and
  alignment it handed out, over `rc`, `arc`, `box`, `dyn` and the four
  containers; a 256-aligned block through `Allocator.alloc`/`realloc`; a
  header-free pool that frees by the size it is told
  (`tests/explicit_allocators.test.yo`). **Departures:** `box` still asks
  for alignment 16, because `align_of(T)` of a type holding an `extern`
  type had no emitter
  (`issues/fixed/2026-10-28-align-of-a-type-holding-an-extern-type-never-transpiles.md`,
  fixed in the same PR) and the seed that compiles std does not carry the
  fix. `Box`'s layout PR (stacked on it) asks for the payload's alignment,
  read through a `size_of` probe instead of `align_of`.
- **As built, the version 1 retirement (v0.2.80, branch
  `v0280/alloc-v1-retire`).** The seed v0.2.79 carries version 2, so the
  switch and its version 1 arms are deleted: `CodeGenContext.alloc_abi_v2`,
  `std_allocator_abi_is_v2` and `allocator_vtable_abi_version` are gone, and
  `_emit_type_runtime_preamble` and `rc_alloc_in_call` emit the version 2
  runtime unconditionally. The shape detector went with the switch: its only
  consumer was the switch, and std and the compiler ship in one tree, so no
  other `AllocatorVTable` shape exists to meet. The emitted
  `__yo_alloc_vtable_t` mirrors std's struct through `void*`, and a change to
  one is a change to the other. `src/main.yo --emit-c` is byte-identical
  before and after.

### V4: the compiler's trees

Per type, in this order, each its own measured PR (`check ./src` time,
stage-2 RSS):

- **`TypeValue`: stays an `Rc` handle** (decision 21 as amended
  2026-10-13: the value enum with `Rc(Self)` children was measured 2.3×
  slower in `check ./src` and 2.6× slower in the self-emit). The four
  representation-independent items below landed in #1329 and stay. The
  conversion found two codegen bugs that any large recursive value enum
  hits, and they are fixed (#1338, #1341). As built (2026-10-13), the
  `ref(enum)` is `Rc(TypeValueNode)` (decision 21's "As built" note).
  - ~~Replace the three `__yo_ptr_eq` memo and cycle-path checks
    (`src/types/hierarchy.yo`, `src/types/utils.yo`) with key-based ones~~:
    landed in #1329, then reverted by the handle conversion, since a
    handle has object identity.
  - Rebuild the module type in `update_module_cache_slot`
    (`src/evaluator/module_loader.yo`) instead of patching it.
  - `clone` stays O(1), as an `Rc` count bump.
  - Add `can_type_form_rc_cycle`'s `Acyclic` short-circuit (§3.12).
- **`AstExpr`:** `Rc(Self)` children.
  - The `ExprInfo` table is keyed by `id`.
  - In-place rewrites of a node's `args` (`_expr.yo`, `values/dyn.yo`,
    `initialization_assignment.yo`, `assignment.yo`) go through
    `ExprInfo.macro_expansion`, or `args` becomes `Rc(ArrayList(Self))`.
  - `FuncValData` stays behind `Rc`.
  - **As built (2026-10-31, B8's prerequisite):** a call's list is
    `args : Rc(ArrayList(Self))`. The node itself stays a `ref(enum)` until V5.
    - **Clone.** `AstExpr`'s `Clone` shares the list with `Rc.clone(fargs)`, so
      it stays O(1) once `ArrayList` is a value. This was the 173-file root of
      the B8 flip probe.
    - **Arms.** The 937 arms that bind the list (935 in `src/`) spell the
      wrapper pattern, `.FnCall(_, _, Rc(args), _, _)`. The binder is the
      payload, so no arm body changed.
    - **Constructions.** The 119 other constructions (92 in `src/`, 27 in
      `tests/internal`) wrap the list in `Rc.new(list)`. Both rewrites were
      made by a script; the hand edits are the type, `Clone` and the two
      in-place writes below.
    - **In-place writes.** An audit of writes through a list bound by
      `Rc(args)`, directly, through a local alias or through a helper that
      returns the list, found two.
      - The verifier's `strip_proved_ensures_asserts` no longer rewrites the
        body. It records the proved `ensures` asserts in a side table
        (`note_stripped_statement`, `src/expr_info.yo`), and the statement
        emitters read a block through `emitted_block_statements`: the
        function body, `{ … }` blocks, the async state machine's body and the
        fused-await wrapper.
      - `strip_mut_marker` (decision 47) wrote through the `ref` list it
        copies, which B8 breaks
        (`issues/retired/2026-10-30-how-should-the-mut-marker-strip-stop-writing-the-ast.md`).
        Fixed 2026-10-31 (`fix/ast-immutable-before-b8`), together with four
        more writes of the same kind the consultation on it found: the
        marker and `thread_local(name)` are stripped at desugar, and the
        three type-directed evaluator rewrites codegen reads (a field read's
        auto-dereference `w.f` → `w.*.f`, the payload-method retry
        `w.m(…)` → `w.*.m(…)` and the `dyn(v)` auto-box) record the
        rewritten node under its own id (`note_rewritten_node`,
        `src/expr.yo`); its readers go through `ast_rewritten_node` /
        `ast_rewritten_view`.
    - **Measured** (base `908ef0295` against this tree, each stage 1 built by
      the v0.2.73 seed):
      - The C that the two stage 1 binaries emit for this tree's
        `src/main.yo` is byte-identical (156,152,190 B), so the compiler's
        output is unchanged.
      - The self-emit grows from 155,950,156 B to 156,152,190 B (+0.13%).
      - `check src/main.yo` on a glibc-malloc rebuild of each tree's
        self-emit makes 2,965,538,225 allocation calls, against the base's
        2,956,353,278 (+0.31%: one `Rc` cell per call node). The ratchet
        baseline is 2,928,830,929.
      - `check src/main.yo` over this tree, stage 1 binaries, three
        interleaved rounds each (A B B A A B), medians: max RSS 1,292,328 KB
        → 1,315,768 KB (+1.8%); `instructions:u` 3,079,201,833,573 →
        3,079,397,889,190 (+0.006%); `cycles:u` ×0.9998. The RSS is the
        extra cell per call node. With B8 the list moves inside that cell and
        the separate `ArrayList` allocation goes away.
- **`Pattern`, `VcSort`, `VcTerm`, `Z3Sexpr`:** `Box` children. As built:
  - **`Z3Sexpr`** (2026-10-17): a value enum,
    `enum(Atom(text : String), List(items : ArrayList(Self)))`. It has no
    direct `Self` child, so it needs no `Box`; a `List` owns its items
    through the `ArrayList`. Measured against develop's binary, both built
    from `5425cd7bf` with seed v0.2.63: the C that `src/main.yo` compiles
    to is byte-identical, and `check src/main.yo` makes 1,822,496,689
    allocation calls against 1,823,309,567 (−0.045%; the ratchet baseline
    is 1,799,052,684). The timing A/B (`check ./src` time and stage-2 RSS,
    exclusive) is measured after merge, because the heavy queue was 35 deep.
  - **`Pattern`** (2026-10-18; Generation B, merging after the v0.2.65
    seed bump): a value enum with `Box(Self)` children (`At`'s and
    `ThroughBox`'s `sub`) and `ArrayList(Self)` lists.
    - **Why it waits for the seed.** A stage 1 that a seed without #1438
      compiles loses the E0901 thrown inside a `Box(sub)` arm (the arm's
      `new_sub` drop clears the escape) and crashes on
      `tests/move_only.test.yo`. CI builds its stage 1 with the seed, so the
      conversion merges once `SEED_VERSION` carries #1438.
    - **Clone.** `derive(Clone)` refuses an enum that mixes `Box(Self)` with
      `ArrayList(Self)`, so `Pattern` has a manual `Clone`: `Box.clone` for
      the boxes, an index loop for the lists, and shared handles for the
      `field_idx` / `elem_tys` lists.
    - **Element access.** Elements are read through `&subs(i)` arguments and
      `subs(i).clone()`. `get`, `clone()` of the list and `for(&xs, …)` are
      E0901 for a move-only element, and so is
      `match(&xs(i), …)` (`issues/fixed/2026-10-17-a-match-through-a-borrowed-element-copies-the-element.md`).
      The usefulness walk's row specialization therefore moved into per-row
      helpers (`_specialize_variant_row`, `_specialize_aggregate_row`,
      `_expand_row_head`).
    - **Arms.** Arms spell `Box(sub)`; the v0.2.63 seed carries the
      pattern.
    - **The S1 it exposed.** The conversion found an S1 codegen bug, fixed
      first in #1438: an unwind through a frame whose destructor makes a
      call was lost.
    - **Measured** against develop's binary, both built from `5425cd7bf`
      with seed v0.2.63:
      - the C that `src/main.yo` compiles to is byte-identical;
      - `check src/main.yo` makes 1,828,286,478 allocation calls against
        1,823,309,567 (+0.27%; the clones of rows and arm patterns).
    - **Timing.** The timing A/B is measured after merge, like `Z3Sexpr`'s.
  - **`VcTerm`** (2026-10-20, decision 21's 2026-10-18 amendment): an `Rc`
    handle, `VcTerm :: Rc(VcTermNode)`, the `TypeValue` shape (#1369).
    `VcTermNode` is the enum with `Rc(Self)` children and
    `ArrayList(Rc(Self))` lists. Constructions are
    `rc(VcTermNode.X(...))` (144 sites), and the 88 arms spell the handle,
    `Rc(.X(...))` (`yo fix --migrate rc-pattern`). A copy of a term is one
    count bump, as the `ref(enum)` was; the `yo verify` row below is what
    the walk's snapshots and `ite` merges measured. The map fields and the
    49 `HashMap.get` sites in `vc.yo` are unchanged; after V2c each copy of the handle is
    an explicit `.clone()`. Measured on Linux x86_64 (exclusive heavy lock,
    two runs each; develop 7def2203b against this tree, each stage 1 built
    by the v0.2.66 seed with clang, each checking its own tree; stage 2 is
    the CI ratchet's mimalloc build):

    | | develop | `VcTerm` an `Rc` handle |
    | --- | --- | --- |
    | `check ./src` (stage 1) | 198.6 / 198.9 s, 1,143,368 / 1,143,476 KB | 192.7 / 194.3 s, 1,146,084 / 1,145,964 KB |
    | `check src/main.yo` (stage 2) | 184.3 / 184.5 s, 1,104,264 / 1,103,900 KB | 187.2 / 183.8 s, 1,106,196 / 1,106,328 KB |
    | emitted C (`src/main.yo`) | 143,072,744 B | 143,190,745 B |
    | `yo verify` over `tests/spec` (stage 1, round 2) | 605.9 s, max 140,756 KB | 609.5 s, max 141,408 KB |

    Check RSS is +0.2% and check time is flat; what the extra RSS is was
    not measured. The `yo verify` row runs `yo verify --format json
    --no-cache` once per path, 65 paths (every `tests/spec/*.test.yo`,
    `fixtures/valid`, `fixtures/elision` with and without `--elision`, and
    each `fixtures/negative` and `fixtures/invalid` file), two rounds per
    binary, summing wall time and taking the largest max RSS. Both rounds
    print the same JSON and stderr with both binaries, apart from
    `elapsed_ms`, and the same exit codes (53 JSON documents: 252 ok,
    53 refuted, 39 outside-subset, 14 subset-error, 5 unproven, 3 assumed);
    the whole-directory `yo verify ./tests/spec --format json` prints the
    same output with both. Round 1 ran the develop binary first and it took
    393.7 s against 594.9 s; round 2, in the other order, is 605.9 against
    609.5 s. The round-1 gap does not reproduce, so the table shows round 2.
  - **`VcSort`:** not converted. It lives in `HashMap(String, VcSort)`,
    which cannot hold a move-only value and whose `get` copies. It takes
    `Box` children after V2b B6
    (`issues/retired/2026-10-17-should-the-verifier-terms-take-box-or-rc-children.md`);
    it stays `ref(enum)` until then.
- **`EvalValue`:** last. Decided 2026-10-30 (Fable consultation #10): two
  PRs, both before V5 Generation A.
  - **PR 1, the places (v0.2.74, a B8 prerequisite).** The comptime-place
    model aliases on purpose: a variable's value cell (`Variable.value`),
    `PtrVal.target_value`, the element and field lists of `ArrayVal`,
    `ComptimeListVal`, `TupleVal` and `StructVal.field_values`, and
    `ComptimeRef`'s four lists are one named type,
    `ValueCell :: Rc(RefCell(ArrayList(EvalValue)))` (`src/value.yo`). The
    earlier spelling, `Rc(ArrayList(Self))`, cannot hold a place: decision
    46 makes an `Rc`'s payload read-only (E0919), and the copy-then-write
    that compiles today (`slots := list; slots(i) = v`) is a deep copy once
    B8 makes `ArrayList` a value, so the write would be lost. Reads keep
    their spelling (`cell.len()`, `cell.get(i)`); a write is
    `cell.set(i, v)`, a `with_mut` body. `value_cell_of` (env.yo) stays the
    one constructor of a variable's cell, and every runtime binding shares
    one empty cell (`empty_value_cell()`). The read-only payload lists
    (`EnumVal.fields`, `FuncVal.cap_vals`, `StructVal`/`TraitVal.field_names`,
    `TraitVal.field_values`) are `SharedList`s, as `TypeValue`'s are.
    `EvalValue` itself stays a `ref(enum)` (option A1).
  - **PR 2, the handle (A2):** `EvalValue :: Rc(EvalValueNode)`, the
    `TypeValue`/`VcTerm` shape, after B8's `src/` sweep merges, or folded
    into V5 Generation A, which makes the same edit. The value enum with
    `Box`/`Rc` children (A3) is not built: decision 21's 2026-10-13 table
    measured that shape for `TypeValue` at 2.3× the check time and 2.6× the
    self-emit time.
  - **Fallback** if PR 1's A/B fails its bar (3% wall, 3% max RSS on a
    stage-2 `check ./src`): decision 41's expression-scoped
    `RefCell.get`/`get_mut`, which reads a cell without a closure.
- **Tests.** `tests/internal/*` as the differential, the fixpoint, and the
  memory ratchet.
  - **Wrapper patterns** (decision 31). `Box(p)`, `Rc(p)` and `Arc(p)`
    patterns are one evaluator rule and one codegen rule, in
    `pattern_compile.yo` and `codegen/exprs/match.yo`. Landed: Generation A
    (#1327) and Generation B (the `Rc` look-through deleted,
    `yo fix --migrate rc-pattern`; decision 31's "as built"). Seeds from
    v0.2.63 on carry `Box(p)`, and `Pattern`'s arms spell it.
  - **Constructions and arms.** About 750 `TypeValue.`, 430 `EvalValue.` and
    90 `AstExpr.` constructions are rewritten. So is each of the ~3,500
    destructuring arms that reaches through a child, which a `yo fix`
    repair inserts mechanically from the pattern position's type.

### Evaluator performance: the migration's copy and allocation cost

**Status: measured 2026-10-14; steps 1–2 deferred until after VBD (maintainer, 2026-10-15: "I am thinking about investigating the evaluator performance after we finish VBD"); step 3 done (#1359).** The VBD-introduced type-key memo cost is handled separately, on `perf/type-key-memo-identity` (−40.5% allocations of `check src/main.yo`).

**Measured.** Each release's own binary, checking its own tag's tree (`check ./src --std-path ./std`, Mac Mini M4, nothing else running):

| Release | `check ./src` | Max RSS | `src/` lines |
| --- | ---: | ---: | ---: |
| v0.2.50 | 113.3 s | 1,165 MB | 261,544 |
| v0.2.53 | 130.9 s | 1,089 MB | 266,343 |
| v0.2.55 | 141.2 s | 1,125 MB | 272,367 |
| v0.2.57 | 161.7 s | 1,175 MB | 274,375 |
| v0.2.59 | 166.2 s | 1,189 MB | 277,907 |
| v0.2.60 | 172.8 s | 1,188 MB | 278,100 |
| v0.2.61 | 177.2 s | 1,201 MB | 280,844 |

- Develop after the v0.2.62 batch measures about 187 s.
- The source grew 7% while the time grew 56%. The growth is spread across the VBD releases; no one release jumps.
- It is not #1329's key memos. Develop, the `Rc`-handle `TypeValue` with key memos, and the handle with #1137's identity memos all check in 186–188 s.

**Where the time goes.** `sample` on the checking thread, v0.2.50 → v0.2.61:

| Category | v0.2.50 | v0.2.61 | Change |
| --- | ---: | ---: | ---: |
| Yo code | 45.6 s | 66.7 s | +46% |
| RC increments/decrements | 20.1 s | 33.9 s | +69% |
| `malloc`/`free` | 15.4 s | 27.6 s | +79% |
| `memmove`/`memcpy`/`memcmp` | 5.9 s | 9.5 s | +60% |

RC and allocation traffic grew faster than the code. That points at copies the migration made explicit (clones, by-value `String`/`ArrayList` parameters) on the evaluator's hot paths.

**Why the existing ratchet missed it.** CI's evaluator memory ratchet (`scripts/bootstrap/memory_ratchet.sh`) gates `check src/main.yo` on max RSS only, and RSS grew about 3%. Its printed wall time is not usable as a gate: identical trees measure 3:47 to 8:53 on `ubuntu-latest`.

**Plan:**
1. **Attribute (after VBD).** Map the profile's `yo_id_*` symbols to `.yo` functions by emitting each release's compiler C with `--line-directives`, rank the functions by inclusive time and by the RC/allocation time under them, and fix the clear regressions: a clone inside a hot loop, a by-value copy that should be a `&` lend.
2. **Structural tuning after V2b's unique buffers and V4's `TypeValue`.** Both change exactly the RC and allocation profile, so tuning before them would be partly wasted.
3. **A deterministic guard. Done (#1359).** CI's `memory-ratchet` job now also gates the number of heap allocation calls `check src/main.yo` makes (`scripts/bootstrap/eval_work_ratchet.sh`, key `check_src_main_alloc_calls` in `memory-ratchet.tsv`), ±5% both ways. Report the `check ./src` time per release in the release notes' "Compiler performance and memory" section.
   - **Metric: allocation calls, from an `LD_PRELOAD` counter** (`scripts/bootstrap/alloc_count.c`: `malloc` + `calloc` + `realloc` + `aligned_alloc`, relaxed atomic counters, appended to a file at exit). Baseline at develop 229772321: 2,769,331,795 calls, 225,431,200 of them `realloc`, 166.4 GB requested.
   - **Why not `perf stat -e instructions:u`.** The `ubuntu-latest` VMs boot with "PMU not available due to virtualization"; `perf` reads `<not supported>` for every hardware event, with `perf_event_paranoid` lowered and under `sudo`.
   - **Determinism.** Three runs under `setarch -R` (ASLR off) agreed to the call. CI runs the count twice and fails if the runs disagree, because a ratchet on a noisy count would be the wall-time problem again.
   - **The binary.** The stage-2 artifact links the vendored mimalloc statically, so a preloaded counter sees none of its calls. The job recompiles the artifact's C (~5 min) with `-I scripts/bootstrap/libc_mimalloc`, a stand-in `<mimalloc.h>` that makes `__yo_malloc` glibc's `malloc` (until 2026-10-24 it dropped the include path and relied on the emitted C's `__has_include` fallback, which is now an `#error`). The RSS gate still measures the artifact.
   - **Why ±5%, not ±10% like RSS.** The count has no noise, so the tolerance is pure policy, and the creep it has to catch ran about 5% per release.
   - **Found on the way.** The vendored mimalloc is built in debug mode everywhere it is linked: no compile line defines `NDEBUG` or `MI_BUILD_RELEASE`, so it runs with `MI_DEBUG=2` and `MI_STAT=2` (`issues/fixed/2026-10-14-the-vendored-mimalloc-is-compiled-in-debug-mode.md`).

### Decision 43: references as types

Decision 43 (§4) is the design, and `plans/backlog/REFERENCES_AND_ORIGINS.md`
(O1–O10) the full statement — **amended 2026-10-19 to the origin design**
(references are first-class `&(T, p)` types parameterized by an `Origin`
kind; the `depends` clause and the R7 root-joining tracker of the previous
design are superseded and never built). This section is the PR sequence
(rewritten with the amendment). It follows V2b, because containers over
references only mean something once collections are uniquely owned values,
and V4's `TypeValue` conversion, because step 1 adds `TypeValue` variants
and must not be written twice. Each step is its own PR, with its own
measured `check ./src` time and stage-2 RSS. The isolated-transfer type is
gone before step 2 (`plans/archive/MACRO_AND_ISO_REMOVAL.md` Part A, at
v0.2.68), ahead of step 3 (N2), the step that lets references sit in fields,
so no reference stored in a field can ride a uniquely owned graph to another
thread; that plan's `for` desugar follows step 3
and its macro deletion rides with step 4.

0. **N0, no prerequisite (added 2026-10-20):** the negative-test corpus
   and the reference checker (REFERENCES_AND_ORIGINS §8 N0) — an executable
   model of O1–O10 over a toy language that the corpus runs through. It
   can start now, before V2b finishes; the expected-hole list in §8 is
   its first input.
1. **`TypeValue` variants, no language change.**
   `TypeValue.Reference(T, mutable : bool, origin)` — the origin a
   `TypeValue` value of the new `Origin` kind — replaces the slot flags
   `param_is_ref`, `call_param_is_ref` / `is_owning` in `FnTraitT` and the
   `FuncParam` modes, through the evaluator, the specializer, the verifier
   encoding and codegen.
   - The gate is behavioral identity: every test, the fixpoint and an
     emit-diff of the self-build with no C change.
   - It is the largest refactor in the plan, which is why it ships alone.
   - `TypeInfo` gains the `Reference` and `Origin` kinds here too, because
     reflection reads `TypeValue`.
   - Origins are not part of `type_key`, the memo keys or any
     specialization identity (REFERENCES_AND_ORIGINS O1): the variant
     carries the origin, the keys ignore it, and the gate's emit-diff is
     what proves it (added 2026-10-20).
   - Status (2026-10-27, branch `vbd/d43-step1-reference-type`): done for
     the regular parameter slots (`Func.param_types`,
     `FnTraitT.call_param_types`).
     - A by-value slot is the bare `T`, a `&T` slot is
       `Reference(T, false, elided)` and a `&mut T` slot is
       `Reference(T, true, elided)`.
     - A regular parameter with no mode (a `Type`-valued or a `quote` one)
       keeps today's borrow, so its slot is `&T`.
     - The `generic(...)` and `using(...)` lists (`forall_types`,
       `implicit_types`) and the variadic list never carried a mode and stay
       plain types.
     - `sink(x) : T` is a by-value slot. `FuncMeta.param_is_sink` stays a
       caller-side flag beside it, as the `sink` rule above says, and is not
       a mode of the type.
     - The emit-diff of `src/main.yo` and the language corpus is
       byte-identical.
     - The only origin step 1 builds is the shared elided one, so "origins
       are not in any key" holds by construction until step 2 produces a
       second origin.
2. **Generation A: the kind and the rules in user code (N1).**
   - `generic(p : Origin)`; the `&(T, p)` / `&mut(T, p)` parse with its
     kind-directed disambiguation; `&(T, p)` bound (`r := &x` elides to
     `x`), named, and as generic arguments; unions `(p, q)` in origin
     position.
   - The elision defaults (fresh per reference parameter; result = union
     of the reference-holding parameters; per-field fresh in type
     definitions; flow-inferred in bodies), each checked against the body.
   - The result reference joins the type: `FuncMeta.result_is_ref` /
     `result_is_mut_ref` (left as flags by step 1) become a
     `Reference(T, mutable, origin)` result, whose origin is the elided
     union above.
   - The checking rules (REFERENCES_AND_ORIGINS O3): freeze/exclusivity by
     origin intersection, the covariant/invariant coercion rule (exact
     through a `&mut` pointee, a `RefCell` payload, a `&mut` capture),
     the return rule (result origins name parameters only), place writes,
     reborrows, sibling sub-loans; the `Escapable` prelude marker and
     `where(T <: Escapable)` on the no-origin positions (O10); `.*` for
     whole-value reads and writes, auto-deref, auto-borrow;
     `impl(&T, Trait(…))`; `FnMut` (decision 37).
   - The storage wall stays as today: E0909 keeps the second-class
     positions until step 3, so no build accepts an escape it cannot see.
   - The gate includes one corpus row per lowering — macros, closure
     capture structs, async state machines, effect handlers, `match`/`cond`
     arms, specialized bodies — because a rule the evaluator adds without
     its closure-side and macro-side checks is swallowed there
     (REFERENCES_AND_ORIGINS §4).
   - The tests are decision 43's list, minus the storage and `Rc` rows.
   - The compiler needs no seed for any of this: it is Generation A by
     construction.
3. **First-class storage (N2).**
   - E0909 becomes the no-origin rule: cells (`Box`, `RefCell`,
     `Dyn(Trait, p)`) and buffer containers carry origin parameters;
     `Send`/spawn, `extern`, module-level bindings, `Rc`/`Arc` payloads
     and a `Dyn(Trait)` written without an origin reject them.
   - Declared origin unions (`ArrayList(&(T, (x, y)))`), the
     subset-coercion join, and the `yo fix` widening.
   - The tests are the storage rows of decision 43's list.
4. **Generation B: std and `src/` adopt it (N3)** (once a seed carries
   steps 2 and 3).
   - `iter`, `slice` and `entry`, and the borrowed `for` by
     `impl(&C, IntoIterator)`; the `FnMut` slots; `Future(T, p)` replaces
     A2's wrapper-id registry (forwarding works — ordinary substitution).
   - Every whole-value read or write through a reference in `std/` and
     `src/` is rewritten to `.*`, by `yo fix <path> --migrate deref`, which
     reuses V3b's borrow-site tooling.

Decision 46's `Rc` rules are unchanged by all of this: `Rc(T)` read-only,
the three doors, `RefCell` the one spelling of dynamic exclusivity (the
`Rc(T, p)` extension was rejected — decision 43's "Rejected" list). What
the origin design adds on top is O9's handle-origin rule: a `&` borrow
through a handle's deref is an ordinary reference whose origin is the
handle (2026-10-20); it lands in step 2 with the other checking rules.

**Decided 2026-10-20** (the maintainer delegated the point the review of
#1483 raised): a `generic(...)` parameter admits origin-carrying arguments
by default; the no-origin positions carry `where(T <: Escapable)`, a
structurally derived prelude marker like `Send` and Rust's `T : 'static`
(`REFERENCES_AND_ORIGINS.md` O10). The same day's second round filled three
gaps against Rust (O3 step 2 loan-vs-access, O9 handle-origin borrows,
`Dyn(Trait, p)`; the design doc's §3.1 is the audit). Step 2 lands the
rules, step 3 the `Dyn` storage.

**Open, not decided (noted 2026-10-13):**
- **Handler (`ctl`) types could become structurally origin-carrying.**
  Decision 43 makes any type that contains a `&` origin-carrying (it
  stands only where its origins can follow). Treating a `ctl` handler type
  the same way would retire the special escape rules a handler needs
  today, because its `unwind` targets the frame that installed it:
  - `type_is_control_bound` and the definition-time check from
    `issues/fixed/ctl-handler-escaping-its-defining-fn-is-untypeable.md`;
  - the `ref`-field fix from
    `issues/fixed/ctl-handler-stored-in-a-ref-struct-field-escapes-its-frame.md`;
  - the module-level binding check from
    `issues/fixed/module-level-control-bound-binding-not-rejected.md`.
  - Each of these is one more escape route patched by hand. The
    structural rule would cover every route, including ones not yet
    found.
  - This is independent of how a bundle is passed. A bundle holding an
    origin-carrying handler is itself origin-carrying, and two paths put
    one where its origins cannot follow:
    - **`io.await`:** a cold await injects the bundle into the future's
      heap-allocated state machine. That needs the carve-out A2 already
      gives borrowing futures, where the future is consumed where the bundle
      goes in.
    - **`io.spawn`:** a task outlives the call, so it needs its own rule
      (a task's `unwind` aborts the task, §3.13 A2).
  - **It also lets effect records opt in to `Copy`** (the maintainer,
    2026-10-13: `derive(Exception, Copy, Clone)`, and the same for `IoExn`
    and every effect record).
    - Today that derive fails: "A function's result type cannot be
      control-bound", because `Clone.clone` returns `Self` (probed
      2026-10-13).
    - Under the return rule, a result whose origins name parameters is
      legal, and `clone`'s result is rooted at `self`. So once `ctl` types
      are origin-carrying,
      the derive is accepted, std derives `Copy` on its effect records
      (Generation B, after a seed carries the rule), and
      `type_lacks_copy_for_flip`'s control-bound exemption is deleted.
    - Decision 43 checks a call from the callee's signature alone, so the
      `clone` that `derive(Exception, Copy, Clone)` generates must state where its result's
      origins come from: a spelled `&(Self, self)` result type, or the
      elided default for a by-value return that carries a reference.
      Without it, the derive is still rejected after `ctl` becomes
      origin-carrying.
    - An effect bundle then copies because it is `Copy`, not by exemption.
  - It is decided in step 2.

**Decided 2026-10-13 (the maintainer):**
- **`.*` on a whole-value read.** Decision 43 makes `n + 1` with
  `n : &i32` an error (operators never auto-deref). This is the step that
  breaks existing code; nothing else in Generation A does. The error lands
  with `yo fix <path> --migrate deref` in step 2's PR, the way decision 42
  landed E0009 with its migration. No release accepts both spellings.
- **`str` in borrow position** stays parked with
  `RUST_ADOPTION_CANDIDATES.md` L1. Nothing in steps 1–4 depends on it.

**Decided 2026-11-06 (VERDICTS-28 Q2), the match-binding rule of step 2:**

> **A `mut(name)` binding of a `&` match is a by-value binding of type `T`**
> — a copy of its part, as Rust 2021's `mut` resets the default binding
> mode: it is read and written without `.*`, it is reassignable, and a write
> changes only the copy. The deref rule does not apply to it. The rule is
> the same under both spellings of a borrowed scrutinee (`match(&x, …)` and
> a reference binding matched bare). A `Copy` `T` is a plain copy; a
> move-only `T` is E0901 (cannot copy a move-only value out of a borrow) —
> bind the reference instead. The non-`mut` bindings of a `&` match remain
> references into the scrutinee's place.

No `yo fix` migration: under `match(&x, …)` both whole-value spellings were
errors before the rule (E0926 on the bare write, E0908 on the `.*` write),
so only error pins change, to pins of the new behavior.

### Decision 46: `Rc` is read-only

Decision 46 (§4) is the design. Each step is its own PR. Every write
through an `Rc` that the compiler admits today has to move behind a door
before the error can turn on, so the size of the sweep comes from a census,
not an estimate.

1. **Generation A: the census and the doors.**
   - A `YO_AUDIT_RC_WRITE` knob, like V3b's marker audit: the compiler
     reports each write through a plain `Rc` handle (file, line, and
     whether the summaries proved it today's outcome (a)) and rejects
     nothing.
   - `RefCell(T)` lands in `std/sync` with decision 41's API (`with`,
     `with_mut`, the expression-scoped `get`/`get_mut`), if §3.10's own
     Generation A has not landed it first.
   - `Rc.make_mut`, `Rc.try_unwrap` and their `Arc` mirrors. `Rc.get_mut`
     follows decision 43 step 2.
   - Tests: each door works and is rejected where Rust rejects it
     (`make_mut` without `Clone`, `try_unwrap` on a shared handle returns
     the handle).
   - **As built (2026-10-16, #1415).**
     - `YO_AUDIT_RC_WRITE=1` runs at codegen (`audit_rc_writes` in
       `src/evaluator/effects/mutation_summary.yo`, called from
       `generate_function`), so it sees every specialized body, closures
       included, and prints one line per site:
       `file:line:col [rc-write] kind=assign|mut-arg|mut-recv handle=rc|ref root=… proved=yes|no type=… place`.
       - `handle=rc` is a write through an `Rc(T)`: this decision's sweep.
         `handle=ref` is a write through a `ref(struct(...))` handle
         (today's `ArrayList`, decision 21's trees), which V2b and V4/V5
         retire; it is counted apart.
       - `proved=yes` approximates outcome (a) with the PARAM-STORAGE
         roots: the cell the write lands in was allocated in this function
         (`fresh` or `shell`) and has not flowed where a parameter, a
         callee that writes its argument or a closure can reach it, so no
         other handle can hold a borrow of it. A parameter, a capture or a
         cell reached through another handle is `proved=no`.
       - `tests/cli-cases/audit-rc-write-census` pins the format.
     - `RefCell(T)` is in `std/sync/refcell.yo` with `with` and `with_mut`;
       a `with_mut` under a live `with` or `with_mut` panics, naming the
       API.
       - The value lives in its own `Box` with the marks, because a
         `&Self` receiver is lowered by value today; decision 43 moves it
         inline.
       - The expression-scoped `get`/`get_mut` are not built. Their mark
         must be released at the end of the enclosing expression and a
         binding of their result rejected; neither exists yet, and without
         them the doors would be unsound. They wait for decision 43 step
         2, with `Rc.get_mut`.
     - `Rc.try_unwrap(h)` and `Arc.try_unwrap(h)` take the handle by value
       (`sink(self)`). On the only handle they move the payload out
       bitwise, and `__yo_rc_forget_payload` clears the cell's payload
       destructor, so the handle's release frees the cell alone.
       `Rc.make_mut(&mut h)` and `Arc.make_mut(&mut h)`
       (`where(T <: Clone)`) are `-> &mut T` projections, called directly
       (#1368).
     - Two bugs found on the way are fixed here:
       - an aliased `Rc` handle lent `&mut` to a call was freed under its
         alias (S1,
         `issues/fixed/2026-10-15-an-aliased-rc-handle-lent-mut-to-a-call-is-freed-under-its-alias.md`);
       - an unapplied-constructor call rejected its receiver's borrow
         marker, so `Rc.make_mut(&mut h)` did not compile (S3,
         `issues/fixed/2026-10-16-an-unapplied-constructor-call-rejects-its-receivers-borrow-marker.md`).
     - **The census** sizes Generation B. It ran with the tree-built
       compiler over `compile src/main.yo`, `test ./std`, and `test
       ./tests` without `tests/internal` and `tests/cli-cases`, and counts
       unique sites:
       - **Writes through `Rc(T)` (`handle=rc`): 379 sites, 22 proved.**
         Generation B sweeps these.
         - src: 12, none proved (`src/emitter.yo` 5, `src/expr_info.yo` 3,
           `src/codegen/utils/index.yo` 2, `await_analysis.yo` 1,
           `contracts.yo` 1). The compiler's mutable registries are mostly
           `ref(struct)` handles, counted below.
         - std: 27, none proved (`std/async/channel.yo` 15,
           `std/async/mutex.yo` 6, `std/http/wire.yo` 6): A5's shared
           channel and mutex states, as expected.
         - tests: 340, 22 proved.
         - By kind: 327 assignments, 12 `&mut` arguments, 40 `&mut self`
           receivers.
       - **Writes through `ref(struct)` handles (`handle=ref`): 2,902
         sites, 60 proved** (src 2,394, std 401, tests 107). They are
         V2b's (the collections' own field stores) and V4/V5's (the
         compiler's registries), not this decision's.
       - The test files ran in two `YO_TEST_IN_PROCESS=1` shards with a
         no-op C compiler (the census is a codegen-time report, so no
         binary has to build). One shard died with SIGSEGV between its last
         two files (after `tests/url/url.test.yo`); the file it missed,
         `tests/where_clause_fn_inference.test.yo`, ran on its own.
2. **Generation B: the sweep, then the error** (once a seed carries 1).
   - Each census site moves its payload into `RefCell(T)` or uses a door.
     The known ones include the async runtime's shared states (A5's
     `Channel`, `Rc(_ChannelState(T))`) and the compiler's mutable
     registries, which V4/V5's per-tree classification already sends to
     `RefCell`; the threaded contexts are `&mut` values, not cells (V5
     part B).
   - Then the write is the error everywhere, with the three doors in its
     text. E0909's read-only-handle predicate becomes true for `Rc`, and
     the async `Mutex` tests gain the `Rc(Mutex(T))` shape.
   - Tests: a write through `Rc` is an error naming the doors; a `&` borrow
     through an `Rc` across an `await` compiles; `Rc.get_mut` on that root
     while the borrow lives is E0911; through a second handle `get_mut`
     returns `.None`; `RefCell.get()` stays unbindable, so it cannot cross
     an `await`.
   - **As built (2026-10-17, #1421).**
     - E0919 `E_RC_PAYLOAD_WRITE` (`reject_write_through_rc`,
       `src/evaluator/utils.yo`) rejects four writes when the place reaches
       an `Rc(T)` handle's payload (`place_rc_handle`: `.` steps, labels and
       index steps, down to the first `Rc`-typed base):
       - an assignment (`assignment.yo`);
       - a `&mut` argument or a `&mut self` receiver, an auto-deref receiver
         included (both argument binders: `calls/helper.yo` and
         `calls/function.yo`);
       - a local `&mut` borrow;
       - a `&mut` re-point (`initialization_assignment.yo`).
       It is whatever the summaries prove, in every tree, std included. The
       help names the doors: `RefCell` `with_mut`, `Rc.make_mut`,
       `Rc.try_unwrap`, unique ownership, and `Arc(Mutex(T))`/atomics. It is
       registered in `yo explain` and documented in both
       `ERROR_DIAGNOSTICS.md`.
     - E0909: `handle_payload_is_read_only` (#1380) is true for `Rc`, so a
       `&` lend through `Rc` and `Arc` hops (`rc(arc(m))` included) crosses
       a suspension, and `tests/async/mutex.test.yo` shares a mutex as
       `Rc(Mutex(T))`. A `&mut` lend through an `Rc` is E0919, and a `ref`
       object reached from the payload is still a shared mutable cell.
     - The sweep:
       - src: `CodeGenContext`'s declared-name set and scope stack, and
         `ExprInfoTable`'s map, are `Rc(RefCell(...))`; so are
         `await_analysis`'s and `effect_analysis`'s side channels.
         `strip_proved_ensures_asserts` rewrites the body list in place.
       - std: `Channel(T)`'s state is `Rc(RefCell(_ChannelState(T)))`, and
         `std/http`'s carry buffer is `Rc(RefCell(ArrayList(u8)))`.
       - tests and cli-case fixtures: written state moved into `RefCell` or
         `make_mut`.
       - The census excludes `tests/internal`, so the tree-binary
         in-process run there was the scan for that directory. It found one
         more site (`suspension_analysis.test.yo`).
     - The census with the tree-built compiler: `handle=rc` sites went from
       379 to 0 (src 12 → 0, std 27 → 0, tests 340 → 0). The audit still
       prints 29 test lines, none of them a site:
       - 22 are inside `comptime_expect_error` expectations, which it walks
         but which are never emitted;
       - 7 are on a user `ref(struct((*) : i32))` type whose shape it
         matches as an `Rc`.
       A write through an `Rc` no longer compiles, so "after" also means
       every census file compiles. The alloc-count ratchet measured 1,836,697,738 calls,
       +2.1% on the 1,799,052,684 baseline.
     - Two pre-existing generic codegen bugs surfaced once `Channel(T)`'s
       state moved into a `RefCell`. Both are filed S2, and the channel
       works around both:
       - `issues/fixed/2026-10-17-a-generic-impl-wrapping-arraylist-of-its-same-named-parameter-emits-an-uncompilable-instance.md`:
         the binder is spelled `Msg`;
       - `issues/fixed/2026-10-17-a-closure-in-a-generic-method-first-reached-from-another-generic-impl-is-emitted-at-the-trial-type.md` (fixed 2026-10-20; the split is reverted):
         the sender count sits in its own `Rc(RefCell(usize))`, so its
         closures do not mention the binder.
     - Not built: `Rc.get_mut` and `RefCell.get()` (decision 43 step 2, as
       step 1 recorded), so their two tests wait with them. `Rc.get_mut` and
       `Arc.get_mut` landed with G2's holders (VERDICTS-36 Q3; v0.2.77);
       `RefCell`'s guard values replace `get()` (VERDICTS-36 Q2).
3. ~~**Follow-up: the cycle collector's predicate** narrows to
   `RefCell`/`Mutex`/`RwLock`-reaching cells (§3.12), measured on the
   collector's own benchmarks.~~ Superseded by decision 48 (2026-10-21):
   the predicate is deleted with the collector, not narrowed.

### Decision 48: `Weak` and the collector's removal

Decision 48 (§4) is the design; `plans/archive/WEAK_AND_UNCOLLECTED_RC.md`
§6–§7 are the full statement. Each phase is one PR; W3 is Generation A
(the prelude gains the types, std uses them on the next seed). The
release placement is the VBD session's call in
`plans/handover/VBD_RELEASE_SCHEDULE.md`; the ordering constraints are:

1. **W1 — `--cycle-collector off`** and `build.cycle_collector`
   (compiler-only; the lightweight runtime forced, `Gc` no-ops, docs).
   Any time; it is the measurement instrument. Built 2026-10-22
   (`WEAK_AND_UNCOLLECTED_RC.md` §1, "As built").
2. **W2 — `Arc`, `Mutex`, `RwLock`, `Channel` and the thread APIs
   without `Acyclic`** (std and docs; the S2 issue retired). Any time
   after Part A (landed 2026-10-21; the isolated-transfer type is gone),
   so no `Acyclic` user is left behind it.
3. **W3 — `Weak(T)`** (the weak count in decision 46's freed header bits,
   the dead flag, the two free paths, `traverse_fn`/`Trace` skip `Weak`),
   **W4 — `ArcWeak(T)`.** Generation A; W3 needs V2c's explicit handle
   copies to be the rule so `Weak`'s own copy is `.clone()` from its
   first commit.
4. **Z11 — `--allocator debug` and `yo test --allocator debug`**, the
   leak oracle under every allocator (the precondition that replaces the
   safety net; `ZIG_ADOPTION_CANDIDATES.md`).
5. **W6a — `Off` becomes the default** for one release, with the
   tracked-type count over std and `src/` and the oracle's leak report
   over the corpus recorded in the plan.
6. **W6b — the deletion**: runtime, `std/gc`, knobs, the large header,
   the two predicates, `Trace`, the declared `Acyclic` form (registry,
   pragma rule, decision 21's declarations), the `--cycle-collector`
   knob; docs in both languages; O9/O10 amended. The derived `Acyclic`
   marker stays (W5 makes its walk ignore `Weak` edges and fixes the
   cell-recursion answer). It
   needs a seed carrying W3/W4 and Z11, and it is best placed with V5
   Generation B or later, when `ref(...)` is gone and the header is
   rewritten once. **Built 2026-11-03** (`vbd/w6b-delete-collector`, for
   v0.2.75; one PR, no seed split): the declared form became an error
   rather than a no-op (`WEAK_AND_UNCOLLECTED_RC.md` §4 and §6 "As built
   (W6b)").

### Decision 47: immutable bindings

Decision 47 (§4) is the design. Each step is a Generation A PR, then its
Generation B on the next seed. Today's seed rejects `mut(` in binding
position ("Invalid binding to "mut""), so std and src adopt a form only
once `SEED_VERSION` parses it.

1. **Globals (the S1 fix).**
   - Generation A:
     - the parser accepts `mut(G) := v`, `(mut(G) : T) = v` and
       `thread_local(mut(x))`;
     - a write to an unmarked global is an error;
     - lending a `mut(G)` is E0916, with the two review rules;
     - both errors are enforced outside src/std;
     - `yo fix --migrate mutable-globals` inserts the markers, and
       `YO_AUDIT_GLOBAL_LEND=1` is the census.
   - The census on 2026-10-15 found 332 written globals: src 236, std 12,
     tests 81, `markdown_yo` 3. Lending the marked ones gives 259 E0916
     sites, or about 87 once the 57 reassigned handle globals are reset in
     place.
   - **As built (Generation A, `feat/global-lend-to-call-is-an-error`):**
     - `register_mut_global` carries the marker, the way
       `thread_local(name)` is carried; `mut(x)` in a function body and in
       parameter position stays E0009.
     - E0917 `E_IMMUTABLE_GLOBAL_WRITE` for a write to an unmarked global,
       E0916 for a lend of a `mut(G)` global or a place under it, and rules
       A and B for handle globals (each side records into a registry keyed
       by the global's declaration and checks the other, so the verdict
       does not depend on evaluation order).
     - Enforced outside the trees a seed without `mut(` builds: std, the
       compiler source beside it (`<std>/../src/`), fetched dependencies in
       the store and macro expansions (`is_global_mut_rule_exempt`).
       `tests/` is marked (`yo fix tests --migrate mutable-globals`).
     - `YO_AUDIT_GLOBAL_LEND=1` prints every lend (`[global-lend]`, with
       `marked=`/`write=`/`reach=`), every write (`[global-write]`, with
       `marked=`) and every rule A/B conflict (`[global-conflict]`), in the
       exempt trees too, and rejects nothing: the census for Generation B.
   - Generation B: `yo fix ./std ./src --migrate mutable-globals` (file by
     file where a directory run mixes generic impls), reset the reassigned
     handle globals in place, rewrite the remaining E0916 lends (copy out,
     write back), a `markdown_yo` companion release, then drop
     `is_global_mut_rule_exempt` and narrow #1389's E0909 to `mut(G)` and
     `thread_local(mut(...))` roots.
   - **As built (Generation B, `feat/d47-globals-genb`, #1414; it needs a
     seed that parses `mut(`, v0.2.64):**
     - The census (`YO_AUDIT_GLOBAL_LEND` over `check ./src` and
       `check ./std`), before the migration on develop `36c41e62b`
       (2026-10-16): 264 written globals (src 249, std 12, `markdown_yo` 3
       plus `wasm_api.yo`'s one, which src does not import); 62 of the src
       ones are `ref` handles that are only ever reassigned; lending the
       written globals gives 261 lends before the resets. After the resets
       and the migration, re-measured on develop `ed733408c` (2026-10-17):
       88 E0916 sites (src 82, std 6) plus 4 rule A conflicts at 3 sites
       that the exemption had hidden.
     - The 62 handle globals are reset in place: `G = T.new()` becomes
       `G.clear()`, the take-and-reset helpers (`out := G; G = T.new(); out`)
       become `G.split_off(usize(0))`, and an assignment from a fresh local
       becomes `G.clear(); G.append(&mut local)` (`G.extend(p)` from a
       borrowed parameter). Two stay `mut(G)`: `g_lb_lookahead_stmts`
       (aliases the caller's statement list) and
       `g_synthetic_token_last_inner` (aliases an entry of the token cache).
     - `yo fix --migrate mutable-globals` then marks 189 src and 12 std
       globals, and the 88 lends are rewritten by hand: a counter is read
       into a local before it is bumped, a `String`/`Option` global is copied
       into a local (or read through its existing getter, which returns the
       global by value), `std/rand.yo` steps a local copy of the
       thread-local state and writes it back.
     - `is_global_mut_rule_exempt` and `global_mut_rule_applies` no longer
       guard the globals rules (the locals step, #1440, keeps them for its
       Generation A): E0916 and E0917 on a global apply everywhere, macro
       expansions and fetched dependencies included. `markdown_yo` marks its four globals in the
       companion (shd101wyy/markdown_yo#19, released as 0.0.18, which
       `yo.toml` now requires).
     - E0909 for a place lent to a borrowing future fires only when its root
       is a `mut(G)` or `thread_local(mut(x))` binding; an unmarked global is
       immutable and is lent freely (`tests/async_await.test.yo`). Rules A
       and B still judge a handle global's storage at the call that makes the
       future.
2. **Locals, patterns and comptime.**
   - Generation A:
     - `mut(x)` in every binding position, patterns and destructuring
       included, plus `mut(x) ::` and `comptime(mut(x)) :=`;
     - the four-kind write error, enforced outside src/std;
     - `yo fix --migrate mut-bindings` inserts the markers. A local's
       writes are function-scoped, so the migration's inference is sound.
   - Run a census first: add a `YO_AUDIT_MUT_BINDINGS=1` knob (not built
     yet; model it on `YO_AUDIT_GLOBAL_LEND`) that lists each binding written
     after its definition, by kind.
   - A runtime write to a `::` binding is E0918 once
     `fix/runtime-write-to-comptime-constant` lands (before this step); this
     step generalizes it to `mut(x) ::` and `comptime(mut(x)) :=`.
   - Generation B: sweep the tree, the docs and `markdown_yo`, then enforce
     everywhere.
     - **`markdown_yo` went first (2026-10-22, V2b B2, its v0.0.20).** The
       exemption covers the store copy the compiler imports, not the
       package's own checkout, where E0917 has applied since v0.2.65; the
       checkout built only because its `.yo-version` pinned 0.2.64. B2's
       explicit-copy migration evaluates it from that checkout with the
       tree compiler, so 51 of its 54 `src` files failed until
       `yo fix --migrate mut-bindings` marked 577 bindings. That pass
       marks only what is written by assignment today: its handle writes
       (`b_marks.push(...)` on an unmarked local) become value writes after
       B8–B11, so the Generation B pass below still covers `markdown_yo`.
     - **The std half went next (v0.2.71, VBD P5; schedule §5c decision
       18).** `is_global_mut_rule_exempt` no longer lists std, so a written
       std local, pattern or compile-time binding must be `mut` like any
       other; `src/`, `scripts/`, the root `build.yo`, the store and macro
       expansions stay exempt until the src half (v0.2.72).
       - `yo fix ./std --migrate mut-bindings` with the tree binary marked
         1,050 bindings and listed one parameter write
         (`String`'s `from_iter_add`, rebound by hand).
       - That count is a floor: the migration marks only bodies its run
         evaluates (`issues/fixed/2026-10-25-migrate-mut-bindings-marks-only-the-bodies-its-run-evaluates.md`; fixed for v0.2.74: the migration now judges the writes no evaluation reached as parsed).
         A hunt marked 71 more: re-runs with the test trees in the file
         list (8 + 34 + 25), with `--target wasm32-wasip1` (2), and by hand
         (2), plus the 2 captured-`self` rebinds in `std/async/stream.yo`.
         The other targets and `src/main.yo` found nothing new. A compile of
         the language suite against the result was also part of the hunt.
       - The `for` macro now declares the two gensyms it writes,
         `mut(for_iter_var)` and `mut(for_src)`. They were exempt as prelude
         tokens; without the marker every `for` over an iterator, and every
         `for(&mut …)` over a non-place source, would be E0917 in user code.
       - B8–B11 re-run the std migration for their own types' handle writes,
         as before.
   - Order: after V2b Generation B and before decision 43, so that
     decision 43's `&mut` rules can assume `mut`. **Decided 2026-10-20
     (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 2): Generation B at v0.2.72, after B8–B11
     and before decision 43 step 2.**
   - **Census (2026-10-18, `YO_AUDIT_MUT_BINDINGS=1` with the Generation A
     binary on `feat/vbd-d47-locals-gena`, `check ./src` and `check ./std`;
     the tests row is the migration's own count).** Unique write sites of a
     binding below module level. Today's `ref`-handle collections are written
     through and not counted; a `(x : T);` declaration's first assignment is
     not a write:

     | Tree | Write sites | Bindings to mark | Reassign | `&mut` lend / `&mut self` | Field / element | Parameter writes | Handle writes (not counted; 2026-10-16 census branch) |
     | --- | --- | --- | --- | --- | --- | --- | --- |
     | src | 15,229 | 9,547 | 11,216 | 3,875 | 138 | 1 | 5,773 |
     | std | 1,484 | 1,068 | 1,281 | 138 | 65 | 1 | 480 |
     | tests | — | 2,370 marked by `yo fix --migrate mut-bindings` (2,117 language tests, 243 `tests/internal`, 10 fixtures) | — | — | — | 9, rebound by hand | 2,136 |

     The handle column is what V2b Generation B adds once the collections
     are values (5,773 more sites in src alone), which is why the src/std
     sweep follows V2b Generation B. The 2026-10-16 census-branch run counted
     12,797 src and 1,517 std sites with an earlier rule (no capture-list or
     `for`-element classification, std/time's read-only receivers still
     `&mut Self`).
   - **As built (Generation A, `feat/vbd-d47-locals-gena`).**
     - `mut(name)` is stripped at desugar (`desugar_if_calls`,
       `_strip_mut_binders`, `src/expr.yo`; until 2026-10-31 it was stripped
       in place where the binding was evaluated, a write B8 would break) and
       recorded by the declared name's token (`register_mut_binding`), which
       every copy of the `Variable` keeps: `mut(x) :=`, `mut(x) ::`,
       `comptime(mut(x)) :=`, `(mut(x) : T) = v`, `(mut(x) : T);`,
       `.Some(mut(v))`, `(mut(w) := p)`, `{ a, mut(b) }`,
       `{ x : mut(b) }`, `(a, mut(b))`. A marked pattern or destructuring
       binding becomes reassignable. `thread_local(name)` is lowered in the
       same branch (`register_thread_local_binding`). A parameter, a closure
       parameter, a named argument, a guard and a `quote` body keep the
       marker; a malformed one (`mut(x.f)`) stays in the tree and the
       evaluator rejects it where the binding is evaluated
       (`reject_malformed_mut_marker`), with the message it always had.
     - The write error reuses E0917, renamed `E_IMMUTABLE_BINDING_WRITE`
       (`binding_require_mut`, `place_require_mut`): reassignment (a
       `(x : T);` declaration's first assignment on each branch is its
       initialization), a field or `Array` element write of the binding's
       own storage, a `&mut` argument or `&mut self` receiver, `y := &mut x`,
       `match(&mut x, …)` and a `&mut x` capture. A borrow is written through,
       not written. A parameter's write names the rebind; reassigning one
       stays E0902 (its "You can mutate fields" hint is gone).
     - Exempt in src/std (`is_global_mut_rule_exempt`), like the globals
       step's Generation A; the globals step's Generation B (#1414) took the
       globals rules off the exemption and left it to this step.
     - E0918 is unchanged and checked first, so a runtime write of a
       `mut(x) ::` is still E0918.
     - A parameter is an immutable binding, so a `&mut` capture of a
       by-value parameter reports E0917 before the older "a `&mut` capture
       needs a writable place" message. Accepted on 2026-10-18.
     - Module-level `mut(x) ::` is ACCEPTED, against the open point's
       recommendation: tests/comptime.test.yo already reassigns a
       module-level `::` binding at module level (`_RW_M = i32(2);`), so
       rejecting it would delete a working feature, which is beyond a
       Generation A. Generation A only asks for the marker. Accepted by the
       maintainer on 2026-10-18.
     - A capture-list entry and a pattern binding a macro expansion
       introduces around a caller's name (the element of
       `for(coll, x => ...)`) are treated as parameters: no `mut`, and a
       write names the rebind (`mark_capture_list_value_binding`,
       `mark_macro_pattern_binding`).
     - Not yet checked: re-pointing a local borrow (`cur = &mut n.next`)
       without `mut(cur)`; the desugar of `mut(cur) := &mut place` comes with
       decision 43.
     - `yo fix --migrate mut-bindings` marks the declarations and lists each
       parameter write; the tests/ sweep is its output, kept in its own
       commit and regenerated rather than merged by hand. A write inside a
       `comptime_expect_error` argument is held until the case's outcome is
       known: if the argument still raises an error, the case expects a
       different one, and the binding is marked so that error stays the one
       raised; if it no longer raises, the case expected the write error
       itself, and the binding stays unmarked.
3. **Tests.**
   - Each of the four write kinds is rejected on an unmarked local and on
     a global, and accepted with `mut`.
   - `mut(x) : T` in parameter position stays E0009.
   - The rebind `mut(y) := x` moves.
   - A `mut(G)` gets E0916 and E0909, and `&G` of an unmarked global is
     lent freely.
   - The two review rules for handle globals.
   - Comptime `mut(x) :: v` and `comptime(mut(x)) := v` can be reassigned,
     and the plain forms cannot.

### Decision 49: `?Sized`, unsized types, and views

**Status: decided 2026-11-05/06, not started.** The design was settled in two advisor consults, VERDICTS-26 and VERDICTS-27, prompted by these maintainer requests:

- "should we remove the auto-boxing for `dyn(...)`?";
- the uniform `Box(Dyn(T))` model;
- "support `?Sized` bound";
- "make `str` follow Rust's pattern and support `Slice(T)`";
- "design Yo correct", not for migration cost.

The rule, layout, prelude and tests are in decision 49 (§4).

**Why** (measured on develop `58ec8be03`/`935c6ee69` with v0.2.75):

- **`dyn(x)` had two meanings, chosen by `x`'s type.** It boxed a plain value into a fresh global `Rc` cell (an `Arc` cell for `Send`). It adopted the cell of an `Rc`/`Arc` argument instead.
  - The adoption is an S2: `issues/fixed/2026-11-05-a-dyn-over-a-shared-rc-cell-writes-its-payload-through-a-mut-self-method.md`.
  - A uniquely owned `Dyn` paid for a count and atomics that nothing read.
  - `dyn(v)` was the one allocating spelling with no `alloc` argument.
- **A closed "no `?Sized`" rule would have meant two implementations of `Box`**: the generic one, and a compiler-owned one for `Box(Dyn)`. User generics could not name what the prelude could. `?Sized` makes `Box(Dyn(...))` the one generic `Box` at an unsized argument.
- **The reason slices were deleted no longer holds.** `plans/archive/SLICE_REWORK.md` (2026-06) deleted `Slice(T)` and `as_str` because a view into heap storage had no static answer to reassignment, growth or `Rc`-alias mutation. Decision 43 is that answer: a view freezes its root (E0911), cannot outlive it (E0912), and is read-only through an `Rc` (decision 46). `str`'s static-only rule was a stand-in for origins; with origins it is the one origin `static`. `View(T, p)` would be `&([T], p)` spelled a second way.
- **Counts.**
  - `dyn(`: src 1,797 (1,625 of them throw arguments), std 132, tests 605.
  - Bare `Dyn(` value spellings: 760.
  - `: str`: 387.
  - `RawSlice`: 21.

**Rejected:**

- `Dyn` as the only unsized type, behind a closed rule. `str` and `View` would then be a second mechanism for "a pointer with a length".
- `where(T <: ?Sized)`. `?X` is `Option(X)` in a type position, and `where` adds obligations, never removes them.
- An inferred opt-out. A binder's kind is part of the function's type.
- Uniform auto-boxing with `dyn(v, alloc : …)`.
- `AnyError.new(e)`, and `throw` boxing for its caller.
- Building `View(T, p)` in std beside `&[T]`.

**Steps:**

1. **S1, the compiler** (seed-safe; one PR series).
   - The kinds and types: the `Sized` derivation and the `?Sized` binder kind; `[T]`, `str` and tail structs as unsized types; `Slice(T)` as the builtin keyword `[T]` parses to (as `[T; N]` parses to `Array(T, N)`); fat `*T`/`&T`/`?*T`.
   - The builtins: `size_of_val`, `align_of_val`, `unsize`, and `___drop` of an unsized place.
   - The places and origins: the `Index(Range…)` projections, and the `static` origin.
   - `dyn(P(V)) : P(Dyn)`, with the vtable prefix `{type_id, size, align, drop_in_place, clone_into, payload_of, retain, release, clone}` (the five final slots, then the legacy suffix S3 deletes without moving an offset) and `downcast` by pointer kind (VERDICTS-40, 2026-11-09). `Box(Dyn(…))` is the legacy value `Dyn(…)`, aliased (option (a)): in S1 the reference kinds (`dyn(&v)`, `dyn(&mut v)`, `size_of_val`/`align_of_val`, `downcast(r : &Dyn, V) -> Option(&V)`, `upcast` on a reference) are final in type and semantics and interim in lowering (VERDICTS-43, 2026-11-10): a `dyn(&v)` reference is a temporary of its statement, legal as a direct call argument only (E0912 on a return, E0911 on a bind or store, E0910 against another lend of `v`), and the fat `*Dyn`/`&mut Dyn` lowering, raw `dyn(p : *V)`, `drop_in_place` of a `Dyn` place through the vtable and the test-local `?Sized` handles over `Dyn` land in S2's flip PR; `dyn(Box.new(v))` is the legacy box of `v`, and `dyn(h)` over a named `Rc`/`Arc` handle is rejected until the prelude is `?Sized`.
   - The errors: E0619 at the definition, E0620, the E0614 extension to every by-value `self` through a `Dyn`, and coherence rule 3's sized-only blanket.
   - `yo fix <path> --migrate unsized`.
   - Legacy aliases behind the temporary predicate `unsized_legacy_spellings`: a value `Dyn(…)` means `Box(Dyn(…))`, a plain `dyn(v)` means `dyn(Box.new(v))`, a value `str` means `&(str, static)`, and `&d` into a `&Dyn` slot lends. With these, the seed's tree and the swept tests each name one type.
   - Tests, docs, skills and cli fixtures are swept when S1 merges.
2. **S2, the prelude and std** (on the seed that carries S1). Order (VERDICTS-40, reversing VERDICTS-27 Q7): the std/src sweep first (`yo fix ./std ./src --migrate unsized`; seed-safe, because the alias makes `Box(Dyn(X))`, `dyn(Box.new(e))` and `&e.*` the legacy type under the seed), then the prelude flip. The flip PR makes `Box`/`Rc`/`Arc`/`Weak`/`ArcWeak` `?Sized`, deletes the `Box(Dyn)` intercept and `type_is_sized`'s `DynT` exemption, and replaces the two `dyn` desugars with the real unsizing through `*V` and `__yo_cell(V)`, all in one PR, since a bare `Dyn(…)` cannot survive it.
   - `Box`/`Rc`/`Arc`/`Weak`/`ArcWeak` over `comptime(V) : ?Sized`, with the sized-only methods split out.
   - `CloneInto`.
   - `[T]` and `str` impls; `Deref` on `ArrayList`/`Array`/`String`; `as_str`, `into_boxed_slice`, `Rc.from_slice`, `str.from_utf8`.
   - `AnyError :: Box(Dyn(Error))`; `RawSlice` deleted; the four `?Sized` blanket `&T` impls; `__yo_box_cell`.
   - Then `yo fix ./std ./src --migrate unsized`, regenerated on the tip.
3. **S3, Generation B.**
   - `unsized_legacy_spellings` deleted, so E0619/E0620 apply everywhere.
   - The dead arms deleted, beyond the list below: the vtable's legacy suffix `{payload_of, retain, release, clone}`, the `_P`/`_A` instance keys (one convention remains), the `Box(Dyn)` intercept (if S2 has not removed it), the two `dyn(Box.new)`/`dyn(Rc.new)` desugars, the recognizer's cell arms (`_dyn_cell_constructor_of`, `_dyn_cell_args_recognized`, `_mark_preset_receiver`; S2 replaces them with contextual typing of the literal inside a real constructor call), the named-handle rejection message, and the type printer's `Box(Dyn(…))` arm. Also: `__yo_dyn_self_copy`, `_create_box_type_via`, `_synthesized_cell_call`, `_dyn_target_requires_send`, `is_boxed_type`'s dyn arms, the `__yo_rc_alloc` dyn box, the `Sync` demand, the atomic-payload check, `slice_copy`.
   - `unsized` retires one release after its last in-tree use.

**Placement** (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5f decision 30):

- S1 targets v0.2.77, behind G2, and never ahead of v0.2.76's hard gates.
- S2 and its sweep come in v0.2.78. S3 comes in v0.2.78 or v0.2.79.
- **Amended 2026-11-14 (VERDICTS-60/-61/-62, recorded in the schedule's §5h):** S2 is built in two releases — the `Dyn` half (the first half plus the flip A) in v0.2.78, the `str` flip in v0.2.79 day 1–2 — and S3 in three parts: S3a in v0.2.78 (minus the cell arms), S3b-`Dyn` the first PR of v0.2.79 behind the `deref` flip, S3b-`str` in v0.2.80 (seed-forced). The campaign completes with S3b-`str`, and claim (L) is made in v0.2.80's notes.
- It is part of the VBD campaign (maintainer, 2026-11-05). The campaign completes with S3. v0.2.77's retirement PR retires every other mode.
- G2 drops its `slice`/`View(T, p)` holder.

**Temporary names:**

| Name | Lives from | Until |
| --- | --- | --- |
| `unsized_legacy_spellings` | S1 | S3 |
| `--migrate unsized` | S1 | one release after the S2 sweep |
| `__yo_box_cell` | S2 | the S3 issue on return adoption is fixed (`issues/2026-10-23-a-generic-constructors-specialization-keeps-its-declared-return-for-a-capture-struct-argument.md`) |

### V5: remove `ref(...)` and `atomic(...)`

- **Decided 2026-10-20 (`plans/handover/VBD_RELEASE_SCHEDULE.md` §5 decision 6):** Generation A
  targets v0.2.72, serialized after decision 43 step 1 merges; v0.2.73 is
  the hard ceiling (later, Generation B needs a release of its own).
- **Generation A.** The parser accepts both, and the evaluator warns on each
  use. `std/` and `src/` stop using them:
  - ~~the ~60 context objects become `Rc(struct(...))`, and the ~135 result
    records become plain structs~~ — superseded 2026-11-04 (Fable
    consultations #13 Task 4 and #18 §C): decision 46 (E0919) makes an
    `Rc` payload read-only, so a written context cannot be `Rc(S)`. Each
    `ref` declaration is classified instead, by "Part B: the three classes"
    below;
  - the wrappers and buffer cells move onto `__yo_cell`/`__yo_atomic_cell`
    (each wrapper's only field becomes the private `_cell`, so
    `Box(T)(…)` outside the prelude is E0405);
  - ~~`std/imm` moves onto atomic cells and out of std, into its own
    repository (§3.9), vendored under `vendor/` and built and tested in CI
    like `vendor/markdown_yo`. Its `tests/imm_*` files and
    `docs/*/IMMUTABLE_COLLECTIONS.md` go with it, and DESIGN, STRINGS,
    ARC, CYCLE_COLLECTION, MEMORY_SAFETY and the syntax cheatsheet point to
    the package~~ — dropped 2026-10-09: the maintainer deleted `std/imm`
    and its tests and docs outright (to be revisited), so there is nothing
    left to move;
  - the tests migrate (~150 declarations in 68 files):
    `tests/ref_struct.test.yo`, `tests/ref_enum.test.yo` and
    `tests/atomic_object.test.yo` become the `Rc`/`Box`/`Arc` test files.
- **Split of 2026-11-02** (maintainer-approved; Fable consultation #13 Task 6/d):
  - **v0.2.74.** #1707 moved every `atomic(...)` std type onto
    `__yo_atomic_cell` and made the `ref`/`atomic` spellings warn.
    **Cells Generation A** closes the four view gaps that kept the
    v0.2.73 seed from lowering a prelude whose `Rc`/`Arc` are
    `newtype(_cell : __yo_cell(V))`: the `dyn` auto-box, the `dyn`
    clone, borrow marks on the weak count, and a struct ordered before
    the typedef its `*Option(Rc(T))` field names
    (`issues/fixed/2026-11-02-a-retyped-rc-surfaces-cell-handle-view-gaps.md`).
  - **v0.2.75.** **Cells Generation B** retypes `Rc`/`Arc` in std. The
    four constructors pass the allocator to the cell, and the scope swap
    and its three externs go
    (`plans/backlog/SEED_VERSION_AUTOMATION.md`, "V5 cells"). B2b follows
    it, then the declaration migration after W6b: src's 203 `ref(struct)`
    and 3 `ref(enum)` declarations, std's non-collection `ref` types, and
    tests' 267 core declarations plus 151 cli-case fixtures.
  - **v0.2.76.** Generation B below.
  - **Amended 2026-11-09 (schedule §5f decision 37):** Generation B moves
    to v0.2.79, behind the retype of the three shared trees (`Token`,
    `AstExpr`, `EvalValue`); src's last 74 declarations land in batches
    across v0.2.77–v0.2.79. The parser drop is tree-gated, not seed-gated.
  - **Amended 2026-11-16 (schedule §5i decision 54):** the three trees are
    gated by compiler-swap identity; their emitted C differs from the base's
    by construction (new type keys, payload reads, `clone` calls).
  - **Amended 2026-11-04 (schedule §5f decisions 27–29):** v0.2.75 became a
    cadence cut. The declaration migration ("part B") is v0.2.76's only
    must-have, and Generation B moves to v0.2.77 with the retirement.
- **Part B: the three classes** (Fable consultations #13 Task 4 and #18 §C,
  binding; the per-declaration table is
  [`handover/V5_PART_B_CLASSIFICATION.md`](handover/V5_PART_B_CLASSIFICATION.md)). Decision 46
  (E0919) makes an `Rc` payload read-only, so `Rc(S)` is not an option for a
  written context: it is either a `&mut`-threaded value or
  `Rc(RefCell(S))`. Each `ref` declaration is one of three classes:
  - **R, never written** after construction: a plain `struct`, passed by
    `&` and returned by value; `Rc(S)` (read-only, so E0919 never bites)
    only when it is large and copied in a loop. `derive(Clone)` only where
    a measured site needs it.
  - **L, written and threaded:** an owned value at the root that creates
    it, `&mut S` where it is written, `&S` where it is only read. It adds
    no allocation. Dynamically scoped flags stay plain fields with the
    save/restore pattern; where the saved field holds a counted handle or a
    move-only value, the save is `take`/`replace`
    (`saved := replace(&mut ctx.expected_type, .None)`), never a copy.
  - **S, semantically shared:** a stored handle that is read or written
    while no caller holds the context. `Rc(RefCell(S))`, or `Rc(S)` with at
    most two `RefCell` fields when the rest is read-only (V4 PR 1's
    `ValueCell` shape).
  - A tie goes to L.
- **The procedure, per declaration** (`src_census.py` runs steps 1 and 2):
  1. **Written?** Any `v.field = …` or `&mut v.field` on a value of the
     type. If not, it is R.
  2. **Stored?** The type in a struct field, an enum payload, a module
     `::`/`=` binding or a stored closure, directly or under
     `Rc`/`Option`/`ArrayList`. If not, it is L.
  3. **Reachability, by hand** (25 cases or fewer): if every stored use has
     the context on its path as a parameter, it is L with restructuring
     (`ImplInFlight.ctx` passes the context at use time; a result that
     returns the handle, `ModuleLoadOutcome.ctx`, returns the value).
     Otherwise it is S.
- **Order:** this text first; then the census; then the migration per file,
  every L declaration before any S. Each S type on the evaluator's path has
  V4's perf gate: an ABBA `check ./src --std-path ./std`, three rounds,
  within 3 % wall time and 3 % max RSS, plus the fixpoint. The memory
  ratchet is re-baselined afterwards.
- **Residual risk.** L threading can surface E0910 at a call that lends the
  context twice (0 such calls measured): fix the call, not the type. The
  `replace` residue adds about 126 save/restore pairs. The S choices for
  `Environment` and `ExprInfo` carry the RSS risk.
- **User form** (the docs and #1707's `yo explain` text for the `ref`
  warning). Two questions decide a `ref` declaration's replacement: is it
  written after construction, and is it needed by two owners that outlive
  each other's calls? No and no: a plain struct. Yes and no: an owned value
  lent as `&mut`. Yes and yes: `Rc(RefCell(S))`. The README projects
  migrate by hand the same way.
- **Generation B** (once `SEED_VERSION` carries a std without `ref`).
  - The parser drops the constructors.
  - `is_reference_semantics`/`is_atomic_rc` become "is a cell payload"
    flags, set only by the primitive.
  - The sites that test them (527 in 73 files when written; 160 on
    2026-11-09) are read against the new
    meaning (`src/types/guards.yo` 35, `src/evaluator/utils.yo` 30,
    `src/env.yo` 23, `src/types/utils.yo` 22,
    `src/codegen/functions/constructors.yo` 22,
    `src/codegen/exprs/drop_dup.yo` 22, …).
- **Docs, en-US and zh-CN:**
  - DESIGN (§Types, §Type inference, §Reference-Semantics Types and Memory
    Management, §Closures with Reference-Semantics Types, §Testing with
    Reference-Semantics Types);
  - MEMORY_SAFETY, COMPILE_TIME_RC_WITH_OWNERSHIP_ANALYSIS (replaced,
    §3.14), CYCLE_COLLECTION, ARC, THREAD_SAFETY, PARALLELISM,
    DYN_DESIGN, STRINGS, TYPE_REFLECTION and
    DERIVE_TRAITS;
  - the instruction files, the three skills (re-record the seven skill-tree
    goldens) and the pack (`yo context`);
  - a banner on `REF_REFERENCE_SEMANTICS.md`, and amendments to
    `ARC_TYPE.md`, `PARALLELISM_RULES.md` D2/D3 and `MEMORY_SAFETY.md`'s
    "RC-managed types" list.

### After V5: retire the `yo fix` migrations

**Status (2026-11-09, v0.2.77):** landed for every mode except `deref`
(`vbd/retire-migrations`), which stays until its Generation B (§5f decision
36). The table of last releases is in `docs/*/ERROR_DIAGNOSTICS.md`
("Retired migrations"): v0.2.76 for each mode, v0.2.73 for the copy
migrations and `handle-ctors`.

Queued by the maintainer, 2026-10-13. Each `yo fix --migrate <name>` exists
to carry code across one seed gate. Once every Yo codebase we own is across,
the migrations are the backward-compatibility scaffolding AGENTS.md rules
out ("no backward-compatibility scaffolding; the only gate is the seed").
Each costs a record-instead-of-reject mode inside the evaluator's checks,
state in `src/expr_info.yo`, CLI handling in `src/main.yo`, cli-cases and
bilingual docs. The campaign's are `markers`, `borrow-spelling`, `params`,
`addr-of`, `modes`, `match-scrutinee` and `dyn-spelling` (#1339), plus any
that later phases add.

- **Gate: the README's example projects are migrated first** (maintainer).
  Each of the six projects in `README.md` "Example Projects" builds and
  passes its own tests on the last release that ships every migration, with
  its `.yo-version` pinned there and no `--migrate` rewrite left to apply:
  - [raylib_yo](https://github.com/shd101wyy/raylib_yo)
  - [tetris_yo](https://github.com/shd101wyy/tetris_yo), including its
    online demo build
  - [http_server_demo_yo](https://github.com/shd101wyy/http_server_demo_yo)
  - [markdown_it_yo](https://github.com/shd101wyy/markdown_it_yo)
  - [markdown_yo](https://github.com/shd101wyy/markdown_yo), the store
    dependency this tree builds and tests, including its online demo build
  - [yo_http_benchmark](https://github.com/shd101wyy/yo_http_benchmark)

  The way to migrate them is the migrations themselves: in each project, run
  `yo fix <path> --migrate <name>` for every migration, in phase order, and
  fix what is left by hand. Whatever a migration misses in these projects is
  a bug in that migration, fixed before it is deleted.
- **The other gates.** V5 and every Generation B half have landed, so no
  migration is still carrying this tree across a seed. The post-VBD docs sweep
  (`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` K7) and the skills removal (K4) run
  before this step. The docs keep naming `--migrate` modes until this step's PR
  removes them. This tree (`std/`,
  `src/`, `tests/`, the docs' Yo blocks, the cli-case fixtures) has no
  `--migrate` rewrite left to apply. A release containing every migration is
  published, so `yo version install` can always fetch one.
- **The change, one PR.**
  - Delete every `--migrate` mode: the CLI flag values, the record-instead-of-
    reject hooks, their `ExprInfo` state, the migration cli-cases.
  - The errors stay hard errors (E0009, E0618, E0914 and the rest).
  - The **per-diagnostic repairs** stay too. That is the one-step
    `yo fix <path>` attached to a single diagnostic, such as E0618's `f` →
    `dyn(f)`: it helps anyone writing new code, agents especially, and adds no
    mode to the checker.
  - `docs/{en-US,zh-CN}/ERROR_DIAGNOSTICS.md` gains a table naming each
    retired migration and the last release that ships it. Each affected
    error's `yo explain` text says how to upgrade older code:
    `yo version install X.Y.Z && yo fix <path> --migrate <name>`, then step to
    the next release.
  - GRAMMAR and DESIGN (en-US and zh-CN) stop naming `--migrate` modes, and
    §7's "Found by" column keeps them only as history.
- **Flip-bound modes** (2026-11-03, consultation #17, `VERDICTS-17.md`). A
  mode whose subject a flip turns into E0901 retires with that flip, not
  with this step: once the copy it rewrites is an error, evaluation stops
  there and the recorder sees nothing, while the error's help names the same
  rewrite. `--migrate explicit-copy` and `--migrate cloned-accessors`, with
  the `YO_AUDIT_IMPLICIT_COPY` and `YO_AUDIT_COPYING_ACCESSOR` listings,
  retired with the `BTreeMap` flip (B10, v0.2.74); their last working
  release is v0.2.73, and they open the retired-migrations table in
  `docs/*/ERROR_DIAGNOSTICS.md`. The README gate for them is stage 0: on
  v0.2.73, before pinning v0.2.74 or later, each of the six projects runs
  `--migrate explicit-copy`, `--migrate cloned-accessors`, `--migrate
  rc-clone` in that order, then every other mode v0.2.73 ships, and commits
  the reviewed result. Stage 1, on v0.2.75, is the gate above for the
  remaining modes. A copy stage 0 misses is fixed by hand under E0901's help
  between the stages; it is a bug only if the help is wrong.
- **Exception.** If `yo fix --migrate` becomes how users outside this
  repository upgrade their packages after a breaking change, keep the newest
  one or two (Rust keeps edition migrations for that reason). Under the
  single-user policy that is not the case today.

## 7. Migration recipes

| Today | After | Found by |
| --- | --- | --- |
| a plain parameter of an owning type that only reads | `x : &T` | V3b `yo fix` sweep (`--migrate params`) |
| an iterator-returning method's `self` | NOT converted by the sweep — re-derived from decision 39 (index-based) when V2b lands | decision 39 exemption |
| the pre-decision-42 mode words (E0009) | `x : &T`, `x : &mut T`, `self : &mut Self` | `yo fix --migrate borrow-spelling` (decision 42) |
| `sink(x) : T` | `x : T` | V3b sweep |
| `T :: ref(struct(...))` mutated through one handle only | `T :: struct(...)`, mutators `self : &mut Self` | E0908 audit |
| `T :: ref(struct(...))` held in two places on purpose | `struct(...)` plus `Rc(T)` at the sharing site | E0908 audit, `__yo_ptr_eq` sites |
| `T :: atomic(ref(struct(...)))` shared across threads | `Arc(T)` over a value `T` (requires `T <: (Send, Sync)`) | E0602 at the `Arc` |
| `T :: ref(enum(... Self ...))` | `enum(... Box(Self) ...)`, or `Rc(Self)` children for the large compiler trees; `TypeValue` is `Rc(TypeValueNode)` (decision 21, as built 2026-10-13) | V4 list |
| `Box(T)` whose copies must alias | `Rc(T)` | V1 step 1 renames all; step 2 moves recursion back |
| an implicit copy of a `String`, collection, `Box` or `Dyn` whose source lives on | `x.clone()`, a move, or `y := &x` | E0901 + note (V2b); `--migrate explicit-copy`/`cloned-accessors`: retired with the `BTreeMap` flip, v0.2.74; last shipped v0.2.73 |
| an implicit `Rc`/`Arc` copy | `r.clone()` | E0901 (V2c) |
| `Dispose where(Self <: Rc)` | `Dispose` on a move-only value | V3 impl check |
| a resource copied (`m2 := m`) | `Arc(Mutex(T))`, `clone()`, or `&mut` | E0901 + note |
| a `match` on an owned local that is used afterwards | `match(&x, …)` | E0901 at the later use (V3b) |
| a named place passed to a `&T`/`&mut T` parameter | `f(&x)` / `f(&mut x)` | the decision 33 mismatch error (V3b `yo fix`) |
| `&x` making a raw pointer (unsafe code) | `addr_of(x)` | V3b Generation A rename |
| a payload extracted from a dying value | `match(x, .Some(v) => v, …)`, the by-value default | — |
| `Box(T)(v)` / `Arc(T)(v)` in user code | `box(v)` / `arc(v)`; `box(v, alloc : .Some(a))` | docs and skills; E0405 after V5 |
| `with_allocator(a, () => box(v))` for one cell | `box(v, alloc : .Some(a))` | review |
| `rc(x)` (the count) | `ref_count(x)` on an `Rc`/`Arc` | done (#1186) |
| a future awaited twice, or by two tasks | await once in one task; share the result as `Rc(T)` or through a channel (A1) | E0901 at the second use |
| a `JoinHandle` copied, or joined twice | one owner; `join(h, io)` consumes it | E0901 |
| `race(handles, io)` then reusing `handles` | `match(io.await(race(handles, io), io), (w, rest) => …)` | E0901 at the reuse |
| a method whose returned future mutates `self` | `self : &mut Self`, awaited at the call (A2) | the capture audit |
| an `io.async` body writing a captured collection | `&mut` if the future is awaited directly; otherwise return it, or `Rc(...)` | the capture audit |
| a borrowing future through an `Rc` (`shared.s.next(io)`) | own the value in the task, or `Arc(Mutex(S))` (a shared borrow through an `Arc` is accepted) | the A2 compile error |
| a deadline on a borrowing future | `timeout(rx.recv(io), d, io)`, awaited directly | — |
| a cursor loop cloning each node | `cur := &mut …; cur = &mut n.next` | review; the clone lint |

The `--migrate` modes in the "Found by" column are retired after V5, once the
README's example projects are migrated (§6, "After V5: retire the `yo fix`
migrations").

## 8. Risks

- **Migration size.** Every implicit copy of an owning value whose source
  lives on becomes an error. The §6 measurement sizes it before the phases
  do. Diagnostics and `yo fix` insert `.clone()` where a copy is wanted, but
  many sites want a move or a borrow, which is the point of looking.
- **A forgotten `&` (decision 30).** It surfaces at the caller as E0901,
  and the easy fix is a silent `.clone()`. The note must name `x : &T` in
  the callee first, and decision 27's lint catches clones that elision
  would remove.
- **`yo fix` inserting `.clone()`.** This is the same failure mode at
  scale: a tool that inserts a clone wherever one compiles. About 73% of
  the measured sites want a clone, and the rest want a move or a borrow.
  Decision 27's lint therefore lands in the sweep's own PR, and the sweep's
  output is reviewed by category, not by site count.
- **Local and re-pointed borrows** (decisions 18 and 25).
  - The exclusivity diagnostics must read well.
  - The "reached from `cur`" rule must see through pattern bindings and
    projections. If it is too narrow, cursor loops fall back to clones; if
    too wide, it is unsound.
  - The PR carries negative tests: re-pointing to a sibling root, and to a
    place a callee could reach.
- **The compiler's trees (decision 21).** With `Rc` children, `check ./src`
  time and RSS should stay flat. V4 measures each tree. `TypeValue` did not
  stay flat as a value enum (2.3× the check time), so it stays a handle
  (decision 21's 2026-10-13 amendment).
- **Auto-dereference precedence.** Decision 32 makes a wrapper/payload name
  clash an error. So the risk is the error's text: it must name both
  spellings, and `yo fix` must offer them.
- **Move-only in generic std code.** Errors raised at instantiation inside
  std must read well. `_reported_at_user_call` anchors them at the user's
  call.
- **Performance.** Every phase records `check ./src` time and stage-2 RSS,
  and stops if they regress past the ratchet.

## 9. Open questions

No design question is open. The latest decisions were 31 (the child wrapper in patterns), 34 (operator
operands), 35 (the closure capture list), 36 (the `Copy` trait) and 37
(`FnOnce`, and no `FnMut`). Decision 38 records the closure soundness rules
from the 2026-10-06 audit; its D rule was extended to borrowing future
captures on 2026-10-07 (audit #1251). Decision 39 (2026-10-07, same audit)
makes post-V2b iterators index-based; it was amended the same day (second
audit, finding 4) so that the iterator holds no handle: index cursors and
the borrowed `for`. Decision 40 (2026-10-07) rules out
`Pin`; its invariant was corrected the same day (second audit #1264, finding 1).
Decision 18 was also amended to place-based exclusivity.

**Decided 2026-10-18** (maintainer, taking the advisor's recommendations):
- `VcTerm`/`VcSort` children: decision 21's 2026-10-18 amendment.
- How a named function value carries `Send`: function-item types after
  decision 43, the structural-compat fix first; until then
  `plans/reference/PARALLELISM_RULES.md` D9 recommends a capture-free
  closure (`issues/retired/2026-10-17-how-a-named-function-value-carries-send.md`).
- The borrowed `for` over user collections: `BorrowedWalk` stands until
  decision 43 step 3 (`issues/retired/borrowed-for-over-user-defined-collections.md`).
- Decision 47 step 2's two as-built departures are accepted (below).

**Decided 2026-10-20** (review of #1483, the maintainer delegating): the
`Escapable` bound — no implicit bound on generic parameters, the no-origin
positions require `where(T <: Escapable)`, a structural marker like `Send`
and Rust's `T : 'static` (`plans/backlog/REFERENCES_AND_ORIGINS.md` O10);
and three fills against Rust the same day (loan-vs-access conflicts,
handle-origin borrows through an `Rc`/`Arc` deref, `Dyn(Trait, p)` —
§3.1 there). The review's other findings
were folded into the design (O3-3's invariance rule, O5/O8's async
correction, O6's freeze set, O1's identity erasure).

**Parked with the phase that decides them.** These are smaller choices
inside a settled design:
- **§3.13 A1:** whether std adds a shared-future adapter (one task joins,
  the others wait on the result), now that `Rc(JoinHandle(T))` is known
  not to work. Decided in V3's async work.
- **§3.11:** whether the containers' `new_in`/`with_capacity_in` move to
  the constructors' `alloc` parameter. Decided after V2b. *(Decided
  2026-10-24: they move, `plans/reference/ALLOCATOR_PLACEMENT.md` B2.)*
- *(Decided as decision 35, 2026-10-05: the capture list.)*
