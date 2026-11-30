# VERDICTS-27 — `?Sized`: `Sized` as a derived marker, `generic(T : ?Sized)` as the opt-out; the unsized set is `Dyn(…)`, `[T]`, `str` and unsized struct tails; `&str`/`&[T]` are the views; decision 49 revised in full

**Binding, 2026-11-06.** Supersedes VERDICTS-26 Q2 §1 ("no `?Sized`", "one unsized type, closed rule"), Q2 §2's "compiler-provided fat-form operations", and Q5-Q7 where they change; keeps VERDICTS-26 Q1 (no auto-boxing), Q3 (`exn.throw(dyn(Box.new(e)))`), Q4 (closures), the Observation-2 S2 and its issue text, and the counts by reference. Read against develop `935c6ee69` in a throwaway worktree: `src/types/definitions.yo` (`Pointer(pointee)` L394, `Str` L365, `OriginKind`/`is_origin_kind` L824, `Func.forall_types`/`where_types` L412-420), `src/evaluator/exprs/identifer_and_operator.yo:117` (`"Origin"` resolves to the kind value `t_origin_kind()`, so a binder's kind is an evaluated expression), `src/parser.yo:95` (`?` is a prefix operator: `?T` is `Option(T)`, as `std/log.yo:151`'s `?Dyn(Sink)` shows), `src/evaluator/context.yo:1204-1216` (the definition-time trial of a deferred generic body, `hard_swallow_diagnostic_in_generic_trial`), `src/evaluator/calls/helper.yo:2197-2218` and `:3209` (`_type_signature_string` = `<type_to_string>_id_<type_key>` per forall argument; `create_specialized_function_inline`), `src/types/type_key.yo` (the `DynT`/`SomeT` arms), `src/types/utils.yo:826` (`type_is_escapable`, the model for a derived marker), `std/prelude.yo` (`Drop`/`drop`/`drop_in_place` L300-330, `Index`/`IndexMut` L384-400, `str`'s impls L7420-7560 with `slice_copy` L7485, `RawSlice` L7396-7404, `Rc` L9708-9870 incl. `try_unwrap` L9816 and `make_mut` L9848, `Weak` L9919-9960, `Box` L10042-10300, `Arc` L10317, `ArcWeak` L10506, `Deref` L10622-10630, `IntoIterator` L10744, `__yo_rc_cell`/`__yo_arc_cell` L13558/13572), `std/string/string.yo:99` (`String :: newtype(_bytes : ArrayList(u8))`, `from(slice : str)` L148, `push_str(s : str)` L343), `std/collections/array_list.yo:49` (`ArrayList :: struct(_ptr : ?*T, _length, _capacity)`, `slice_copy` L1727/L1933), `plans/archive/SLICE_REWORK.md`, `issues/fixed/slice-invalidation-design.md`, `plans/backlog/RUST_ADOPTION_CANDIDATES.md` L1 (L75-127), `plans/backlog/REFERENCES_AND_ORIGINS.md` (the empty origin L180-188, `View(T, p)` L661, "`[T]` as a builtin or `View(T, p)` in std: std first" L972), `plans/reference/TRAIT_COHERENCE.md` rule 3, `plans/VALUES_BY_DEFAULT.md` decision 36 (`str` is `Copy` on one condition, L6366), decision 43 (`str` never takes `&`, L4077), decision 44 ("No DST", L4386), decision 34's `Dyn(LogicalNot)` note (L5709) and `tests/parameter_modes.test.yo:318-357`, the `plans/decision-49-dyn-unsized` branch (`~/Workspace/Yo-wt/d49`, commit `682760738`: decision 49 at `plans/VALUES_BY_DEFAULT.md:4809-4920`, the ALLOCATOR_PLACEMENT banner, schedule §5f decision 30), VERDICTS-25 Q1/Q2/Q8, VERDICTS-26. Probe `g1` (v0.2.75): a `where(T <: Show)` generic `show(x : &T)` called as `show(&d)` with `d : Dyn(Show)` already dispatches through the vtable (prints 9) — the where-bound dispatch at `T = Dyn` exists; what is missing is the kind.

**Maintainer directives, binding:** "support `?Sized` bound … I would like it to work" (the `show(dyn(&v))` example); "Let's not worry about backward compat and migration cost. We just need to design Yo correct." Every choice below is made on correctness and coherence; migration and placement are stated as consequences only. "check if we should make `str` follow Rust's pattern and support `Slice(T)`, aka `[T]`" is §2b.

**Counts (develop `935c6ee69`).** `generic(` binders: 911 in std+src (139 `comptime(V) : Type` type constructors in the prelude, 6 of them with `where` bounds). `: str` spellings: src 121, std 84, tests 182; `: &String` parameters: src 2,658, std 286, tests 487; `String.from("…")` literal conversions: src 5,324, std 147, tests 4,590; `push_str(`: src 2,355, std 17, tests 115; `Array(`: src 328, std 196, tests 387; `RawSlice` mentions: 21; `View(` in tests: 0 of the L1 kind (the hits are test-local `BsView`/`_View` origin holders and a raw fixture). The VERDICTS-26 `Dyn` counts stand.

---

## Q0 — What the cost directive re-decides

VERDICTS-26 chose a closed rule over `?Sized` on two cost grounds: "a kind system serving one type" and "the prelude's handle impls would have to be rewritten over fat raw pointers". Without those arguments the comparison is: a closed rule makes `Box(Dyn(…))` a type that merely spells like the generic `Box` while its `Drop`, `Clone`, `Send`, `allocator` and deref are a second, compiler-owned implementation — two implementations of one type constructor, and user generics that cannot name what the prelude can. `?Sized` makes `Box(Dyn(…))` the one generic `Box` at an unsized argument, with its impls written once in the prelude over `?Sized`, and user code able to write the same generics. That is the exact model; the closed rule was the patch. **Re-decided: `?Sized`, Rust's model, in full** — and with it the unsized set is no longer "one type" (§2).

---

## Q1 — The spelling: `Sized` is a derived marker trait; `generic(T : Type)` carries the implicit bound `where(T <: Sized)`; `generic(T : ?Sized)` / `comptime(V) : ?Sized` drop it; the opt-out is written, never inferred

### 1. The rule

- **`Sized`** is a prelude marker trait derived structurally, never implemented by hand (as `Escapable`, `src/types/utils.yo:826`): every type is `Sized` except `Dyn(…)`, `[T]`, `str`, a struct or newtype whose last field is unsized (§2), and a type variable declared `?Sized` while it is open. Nameable in bounds: `where(T <: Sized)` re-tightens (Rust's `where T: Sized` on a method of a `?Sized` impl).
- **The default.** `generic(T : Type)` and `comptime(V) : Type` mean "a sized type": the binder carries `where(T <: Sized)` implicitly. Nothing among the 911 existing binders changes meaning — each is used by value somewhere or is sized by construction — and that default is the correct one: a binder that can be used by value must be sized, and most are.
- **The opt-out** is written in the kind slot: `generic(T : ?Sized)`, `comptime(V) : ?Sized`, `derive(generic(T : ?Sized), …)`. The kind grammar becomes `Type | Origin | ?Sized`, where `?Sized` is one lexeme the parser accepts in a binder's kind position only (`parser.yo`'s binder reader; elsewhere `?X` stays `Option(X)`). It is read as "a type, sized or not": `?Sized` is `Type` minus its implicit bound.
- **Trait `Self`** is implicitly `?Sized` (Rust's rule): `impl(Dyn(Error), …)`, `impl(str, …)`, `impl([T], …)` are legal, and a trait method whose `self` or result is `Self` by value is callable only where `Self <: Sized` (§3, §4.3).

### 2. Why this spelling

- **Not `where(T <: ?Sized)`.** Two reasons, both about correctness. `?Sized` inside `where(...)` is a type expression position, where `?X` is `Option(X)`: the clause would literally say `T <: Option(Sized)` and the evaluator would have to pun on it. And `where` ADDS obligations (`where(T <: Clone)`); a clause that removes one is a different kind of thing and belongs on the binder, which is where Yo already says what a parameter IS (`Type`, `Origin`).
- **Not a new kind name** (`Pointee`, `AnyType`, `Unsized`): the relaxation is "maybe unsized", which no positive kind word says without a gloss, and the maintainer named `?Sized`. Rust's word is also the one every LLM-written Yo program will reach for.
- **Not a `Sized`-free model** (sizedness as a kind alone, no trait): `where(T <: Sized)` on a single method of a `?Sized` impl is needed (Rust's `Rc::new`-beside-`Rc::get_mut` shape), and a trait bound is the only thing a method's `where` can hold.

### 3. The user's example, and inference

`show :: (fn(generic(T : ?Sized), x : &T, where(T <: Show)) -> i32)(x.show()); show(dyn(&v))` — it works by writing `?Sized`; `generic(T : Type)` at that call is E0619 at the instantiation ("`Dyn(Show)` is not `Sized`; `show` declares `generic(T : Type)` — declare it `generic(T : ?Sized)` if its body only uses `T` behind a pointer"). **The opt-out is not inferred.** A binder's kind is part of the function's type and of every caller's contract; inferring it from the body ("`T` is used only behind pointers") would make adding `t := x.*` to a body a silent change of the function's type — the class of implicit rule the campaign removes. I read "I would like it to work" as "it can be made to work by writing the bound", which is Rust's rule exactly. Confidence 0.9.

---

## Q2 — The unsized set: `Dyn(…)`, `[T]`, `str`, and a struct or newtype whose last field is unsized; pointer metadata is a vtable, a length, or the tail's

### 1. The rule

| Unsized type | Metadata of a pointer to it | Sized form it comes from | Spelled unsizing |
| --- | --- | --- | --- |
| `Dyn(T1, …, Tn[, p])` | vtable pointer (`{type_id, size, align, drop_in_place, clone_into, methods…}`) | any `V` implementing the traits | `dyn(p)` (VERDICTS-26 Q2) |
| `[T]` | length (`usize`) | `Array(T, N)`; the buffer of `ArrayList(T)` | the range or whole-range place `xs(a..b)`, `xs(..)` (an `Index` projection, §2b); `unsize(p)` for an owning `Box`/`Rc`/`Arc` over an array |
| `str` | length | the bytes of a literal; the buffer of `String` | a literal is `&(str, static)`; `s.*` through `Deref`; `s(a..b)`; `unsize(p)` |
| `S(…, tail : U)` with `U` unsized (last field only) | `U`'s metadata | `S(…, tail : V)` with `V` the sized form | `unsize(p)` through the tail |

- A pointer to an unsized type is **fat**: `{ptr, meta}` for `&T`, `&mut T`, `*T`, `?*T` and therefore for `Box(T)` (`newtype(_cell : *V)`), `Rc(T)`/`Arc(T)` (`newtype(_cell : __yo_cell(V))`, whose cell is a struct with an unsized tail), `Weak(T)`/`ArcWeak(T)` (`?*V`). One allocation for every owning form, as VERDICTS-26 §2.2 said for `Dyn` — now as a consequence of the general rule, not a per-type layout decision.
- **An unsized struct tail.** A struct or newtype may declare an unsized type in its LAST field only; it is then unsized, its pointer carries the tail's metadata, the tail's offset is computed from `align_of_val` of the tail at run time, and a value of it is built only by `unsize(p)` from the sized form. Allowed for users because the rule is small and the prelude needs it: `__yo_cell(V)` and `__yo_atomic_cell(V)` (`{header, payload : V}`) are instances. Rust's rule, exactly.
- **`unsize(p)`** is the spelled unsizing for length metadata and tails: `p : P(V)` with `P` a pointer kind and `V` an `Array(T, N)` (→ `P([T])`), or a struct whose tail is one (→ the tail-unsized struct), the target taken from the expected type; `unsize(Box.new(Array(i32, 3).from([1, 2, 3]))) : Box([i32])`. `dyn(p)` stays the trait-object unsizing (it also infers the trait set from `V`'s bounds when nothing is expected, which `unsize` cannot). Neither is ever a coercion (decision 44). A `Dyn` has no sized form to unsize FROM, so the two keywords partition the cases; a bare value in either is E0620.
- **`Sized` consequences everywhere, uniformly.** No local, parameter, field (except a tail), element, payload, return value, `size_of`/`align_of`, generic argument at a `Type` binder, or whole-value read/write/move of an unsized type: E0619, raised at the DEFINITION for a `?Sized` binder (§3) and at the use for a concrete unsized type. `size_of_val(r)`/`align_of_val(r)` over `&T` with `T : ?Sized` are the run-time forms.

### 2. Rejected

- `Dyn` alone (VERDICTS-26): a view of bytes would then stay a SIZED special value (`str` today, `View(T, p)` planned), i.e. a second mechanism for "a pointer with a length" beside the fat reference the unsized model gives for free. Two mechanisms for one thing.
- Slices and `str` as unsized with no struct tails: the cell primitives need the tail rule anyway; refusing it to users would make the prelude a privileged exception without a safety reason.
- "Extern (opaque) types as unsized" (Rust's `extern type`): Yo's C opaque types are already handled by pointer-only use; no change.

Confidence 0.9.

---

## Q2b — `str` and `[T]` (the maintainer's question): YES to both, Rust's model; `View(T, p)` is superseded; `RawSlice(T)` is deleted

### (a) `[T]` becomes the unsized slice; `&[T]` / `&mut [T]` are the borrowed views

- `[T]` is the contiguous unsized sequence; `&([T], p)` is the view with origin `p` (elided in a slot as every reference is). It is reached by **`Index` projections**: `Index(Range(usize))`, `Index(RangeInclusive(usize))`, `Index(RangeFull)` with `Output = [T]` on `ArrayList(T)`, `Array(T, N)` and `[T]` itself, so `xs(a..b)` is an unsized PLACE and `&xs(a..b)` / `&mut xs(a..b)` are the borrowed sub-views, zero-copy, origin `xs` — `Index.index : fn(self : &Self, idx : Idx) -> &Self.Output` is already the projection shape (`std/prelude.yo:384-392`); only `Output : Type` becomes `Output : ?Sized`. `IndexMut(Range)` gives `&mut xs(a..b)`. Element indexing is unchanged.
- **`Deref`.** `ArrayList(T)` and `Array(T, N)` implement `Deref(Target : [T])` (`Deref.Target : ?Sized`): `xs.*` is the `[T]` place, `&xs.*` the whole view, and R-PROBE's deref step (VERDICTS-25 Q2) reaches `[T]`'s methods and impls from an owned list, an array or a reference to either. Rust's `Vec: Deref<[T]>`; for arrays Rust uses the unsizing coercion, which Yo does not have — the explicit `Deref` is its honest substitute.
- **Owning forms.** `Box([T])`, `Rc([T])`, `Arc([T])`: `ArrayList.into_boxed_slice() -> Box([T])` (Rust's), `Rc.from_slice(v : &[T]) -> Rc([T])` where `T <: Clone`, and `unsize(Box.new(arr))` from an array.
- **`[T]`'s impls**, written in the prelude over `self : &Self`/`&mut Self`: `len`, `is_empty`, `first`/`last -> Option(&(T, self))`, `iter -> Cursor(T, self)` (the G2 cursor, over a view instead of a list), `split_at`/`split_at_mut -> (&[T], &[T])` (O3 step 2), `contains`/`starts_with` where `T <: Eq`, `sort`/`sort_by` where `T <: Ord` (on `&mut [T]`), `copy_from_slice` where `T <: Copy`, `to_list() -> ArrayList(T)` where `T <: Clone` (the visible copy), `Eq([T])`/`Ord`/`Hash` where `T` has them, `Send`/`Sync` iff `T`, `impl(&[T], IntoIterator(Item : &(T, p)))` and `impl(&mut [T], IntoIterator)` — so `for(&xs, …)` over a list, an array or a view goes through one impl pair reached by deref (G2's `impl(&ArrayList(T), IntoIterator)` stays beside it, as Rust keeps both; R-PROBE finds the list's at step 0).
- **Does it subsume `View(T, p)`?** Yes, exactly: `View(T, p)` was defined as "`&(xs, p)` plus a range" (REFERENCES_AND_ORIGINS L661), which is `&([T], p)` — the same two words, the same origin, the same rules (O3 return rule, O4 storage, `Escapable` when `p = ∅`). Building `View(T, p)` in std beside a first-class `&[T]` would be two spellings of one view. **`View(T, p)` is struck from G2 and from REFERENCES_AND_ORIGINS §3's table; L972's "std first" position is reversed: `[T]` is the builtin.** `RawSlice(T)` (ptr+len for pragma code, 21 mentions) is deleted: it is `*[T]`.

### (b) `str` becomes Rust's unsized `str`; `&str` is the borrowed form; literals are `&(str, static)`; `String` derefs to `str`; `as_str` returns soundly

- `str` is `[u8]` with the UTF-8 invariant, unsized. Its methods take `self : &Self` (`len`, `bytes(i)`, `chars`, `starts_with(&str)`, `find`, `split`, `trim -> &(str, self)`, `to_string`, `Eq(str)`, `Ord`, `Hash`, `ToString`); `s(a..b)` is a `str` place (byte indices, the UTF-8 boundary check it has today), `&s(a..b)` the sub-view. `str.from_utf8(b : &[u8]) -> Result(&(str, b), Utf8Error)`; `s.as_bytes() -> &([u8], self)`.
- **A literal is `&(str, static)`.** The empty origin `∅` (REFERENCES_AND_ORIGINS L180-188: "a borrow that names no place … `str`'s view of static bytes … Rust's `'static`") gets a spelling, **`static`**, usable wherever an origin is: `name : &(str, static)` in a field, `E :: "E0618"` infers it, `&(T, static)` is `Escapable` and coerces into every widening origin position (`∅ ⊆ p`, O1). A module-level binding's lend is also `static`-originated (decision 47's never-written globals). So everything today's `str` could do (store, return, copy for free) `&(str, static)` still does, by the ordinary reference rules rather than a special sized view — decision 36's "`str` is `Copy` on one condition" and decision 43's "`str` is first-class and never takes `&`" are retired as special cases: a `&str` is `Copy` because every `&T` is.
- **`String`** keeps `newtype(_bytes : ArrayList(u8))` and gains `Deref(Target : str)`: `s.*` is the `str` place, `&s.*` is `&(str, s)`, `s.as_str() -> &(str, self)` is the named projection (a method with a body of `&self.*`), `String.from(s : &str)`, `push_str(s : &str)`, `s == "lit"` through `impl(String, Eq(str))` (`rhs : &str`, the literal passed as the reference it is), `s(a..b)` a `str` place with `&s(a..b)` the borrowed window and `s(a..b).to_string()` the copy. `&String → &str` stays refused as a coercion (decision 44); `&s.*` / `s.as_str()` are the spellings; a `&str` parameter receives a `String` as `f(&s.*)`.
- **Why the 2026-06 deletion no longer holds.** SLICE_REWORK deleted `as_str`/`Slice(T)` because the three invalidation triggers — reassignment of the backing, realloc on growth, mutation through an `Rc` alias — had no static answer under shared-mutable objects (`slice-invalidation-design.md`: "closing (c) statically requires aliasing XOR mutability"). Decision 43 is exactly that: a view `&(str, s)` freezes `s` for its live range (E0911 on `s.push_str`, on `s = …`), a view through an `Rc` is read-only through the handle (decision 46, O9), and a view cannot outlive its root (E0912). The hazard is now rejected at compile time, which the rework said was the only sound alternative to deletion. The static-only guarantee was the stand-in for origins; with origins it is one origin value, `static`.
- **What is lost, honestly:** nothing of the model. The zero-cost copy of a literal stays (a two-word reference); `str` ranges on a literal stay zero-copy; what changes is that a `String`'s interior is now viewable without a copy and that every `str` in a signature says how it is held.

### (c) Interaction with decision 49 and `?Sized`

`Dyn` is one of four unsized shapes under one rule; the metadata word is the only difference. `?Sized` generics serve all of them: `show(x : &T)` at `&str`, `&[u8]`, `&Dyn(Show)`; `Box(T)` at `Box(str)`, `Box([T])`, `Box(Dyn(…))`; the blanket `&T` impls (§5) cover all. Struct tails are admitted (§2). Decision 44's "No DST" is replaced, not amended around.

### (d) The migration, as a consequence

`yo fix --migrate unsized` (one mode for the whole decision; VERDICTS-26's `dyn-box` folds into it) rewrites: `: str` parameters → `: &str`; `str` fields, constants and `ArrayList(str)` elements → `&(str, static)`; `x : str` locals of literals → inferred; bare `Dyn(…)` value spellings → `Box(Dyn(…))`; `dyn(v)` → `dyn(Box.new(v))`; `dyn(Rc.new(e))`/`dyn(Arc.new(e))` into an owning slot → `dyn(Box.new(e))`; `&d` of a `Box(Dyn)` into a `&Dyn` slot → `&d.*`; `RawSlice(T)` → `*[T]`; a copied range `t := s(a..b)` / `xs(a..b)` → `… .to_string()` / `.to_list()` (the copy kept, spelled); it LISTS `downcast` sites, `dyn(h)` over an `Rc` variable, `Rc(Dyn(T)).new(…)`, `String.from(x)` where `x` is now a `&str` of a `String` (unchanged in meaning), and multi-line sites. Literals keep working at `&str` slots by their type. Counts: 387 `: str`, 2,500+ `dyn(`, 760 bare `Dyn(` spellings, 21 `RawSlice`, plus the `slice_copy` sites — all mechanical except the listed ones.

### (e) Placement, as a consequence (details §7)

`[T]`/`str` ride the same compiler piece as `Dyn`'s unsized kind (one metadata mechanism); G2 (v0.2.77) loses its `slice`/`View(T, p)` holder and keeps `iter`/`entry`/guards and the seven `impl(&C, IntoIterator)`; `[T]`'s own `IntoIterator` and `Deref` arrive with the std half.

Confidence 0.85 on (a)/(b); 0.9 on the `View` supersession.

---

## Q3 — What a `?Sized` `T` allows, and the definition-time check

- **Allowed:** `&T`, `&mut T`, `*T`, `?*T`; `Box(T)`, `Rc(T)`, `Arc(T)`, `Weak(T)`, `ArcWeak(T)` and any user constructor whose own binder is `?Sized`; `T` as a struct's LAST field (making that struct unsized); method calls on a `&T`/`&mut T` receiver through `where(T <: Trait)` bounds (vtable dispatch at `Dyn`, static elsewhere); `size_of_val(r)`/`align_of_val(r)`; `drop_in_place(p)`; `T.m(r, …)` type-qualified calls with reference receivers; `type_id(T)`.
- **Rejected (E0619):** a by-value parameter, local, return, field (non-tail), tuple/enum/array element, `Option(T)` or any `Type`-bound constructor argument, `size_of(T)`/`align_of(T)`, `r.*` read as a value (bind, move, pass by value), `r.* = v`, a `match` by value on `r.*`, `swap(&mut a, &mut b)` at `T`.
- **Where it is checked.** At the definition: a deferred generic body is trial-evaluated at definition time (`context.yo:1205-1216`) with `T` an open `SomeT`; the `SomeT` of a `?Sized` binder answers `type_is_sized = false`, every sized position asks it, and E0619 is in the hard class the trial never swallows — so a generic that misuses a `?Sized` parameter fails where it is written, before any call (Rust's rule). Each specialization re-checks the same positions with the concrete type; for a well-formed body it cannot fire, because sizedness is decided by the binder, not the instantiation. A `Type` binder called at an unsized argument fails at the CALL (the bound `where(T <: Sized)` like any other bound, E0619 with the `?Sized` hint).

---

## Q4 — The prelude over `?Sized`

### 4.1 The handle constructors

```yo ignore
Box :: (fn(comptime(V) : ?Sized) -> comptime(Type))(newtype(_cell : *V));
Rc :: (fn(comptime(V) : ?Sized, where(V <: Escapable)) -> comptime(Type))(newtype(_cell : __yo_cell(V)));
Arc :: (fn(comptime(V) : ?Sized, where(V <: (Send, Sync)), where(V <: Escapable)) -> comptime(Type))(newtype(_cell : __yo_atomic_cell(V)));
Weak :: (fn(comptime(V) : ?Sized) -> comptime(Type))(newtype(_cell : ?*V));
ArcWeak :: … ?Sized …;
__yo_cell :: // the compiler's cell primitive: struct(header, payload : V) — an unsized tail at an unsized V
drop_in_place :: (fn(generic(T : ?Sized), p : *T) -> unit)(unsafe(___drop(p.*)));   // ___drop of an unsized place reads the metadata
size_of_val :: (fn(generic(T : ?Sized), v : &T) -> usize);   // builtin: sizeof(T) at a sized T; vtable->size; len * sizeof(E); tail-aware for a struct
align_of_val :: (fn(generic(T : ?Sized), v : &T) -> usize);  // builtin
```

### 4.2 Which methods stay `Sized` (Rust's list), and which go `?Sized`

| | `Sized` only | `?Sized` |
| --- | --- | --- |
| `Box(T)` | `new(value : T, alloc)`, `into_inner -> T`, `Default` | `Drop` (`drop_in_place(cell)`, then `_free_cell` with `size_of_val`/`align_of_val` replacing `size_of(T)`/`_align()`), `allocator`, `Deref`, `Clone` where `T <: CloneInto` (§4.4), `Eq`/`Ord`/`Hash` where `T` has them, `Send`/`Sync` iff `T` |
| `Rc(T)` / `Arc(T)` | `new`, `try_unwrap -> Result(T, Self)` | `Clone` (the handle), `Drop`, `Deref`, `get_mut -> Option(&mut T)`, `make_mut -> &mut T` where `T <: CloneInto` (Rust 1.81's `CloneToUninit` form), `downgrade`, `ref_count`/`weak_count`, `allocator`, `Eq`/`Hash`, `Send`/`Sync` (Arc) |
| `Weak(T)` / `ArcWeak(T)` | `new()` (a null fat pointer still needs no metadata: allowed `?Sized` too — Rust's `Weak::new` is `Sized`-only for an implementation reason Yo does not share; keep it `Sized` to match Rust) | `upgrade`, `Clone`, `Drop`, `strong_count` |

Spelled as Rust does: either a separate `impl(generic(T : Type), Box(T), new : …)` block or `where(T <: Sized)` on the method inside a `?Sized` block — the same type; the prelude's existing per-concern impl blocks make the separate block the natural shape.

### 4.3 Object safety, by-value `self`, and the vtable (a correction to today's rule)

A trait's `Self` is `?Sized`. A method whose `self` or result is `Self` by value is a `Sized`-only method: it is not a vtable slot, so calling it through a `Dyn` is E0614 for EVERY payload — today's E0614 fires only for a move-only payload and `__yo_dyn_self_copy_<impl>` copies a `Copy` payload out of the box (`functions/dyn.yo:410, :715`; `tests/parameter_modes.test.yo:318-357`'s `Dyn(LogicalNot)` rows). That copy was a read of a value out of a box the `Dyn` keeps owning — the exact thing an unsized place forbids (`d.*` cannot be moved or copied as a whole). Rust: `dyn Not` is not callable either. The `Dyn(LogicalNot)` rows become E0614 rows; `__yo_dyn_self_copy` is deleted. Decision 34's by-value operator traits are unaffected on sized receivers.

### 4.4 `CloneInto`, and what VERDICTS-26 called "compiler-provided"

- **`CloneInto`** (Rust's `CloneToUninit`): `CloneInto :: trait(clone_into : (fn(self : &Self, dst : *Self) -> unit))` — clone `self` into uninitialized storage of `size_of_val(self)` bytes. Implemented by the prelude: `impl(generic(T : Type), where(T <: Clone), T, CloneInto(clone_into : (self, dst) -> unsafe(__yo_ptr_write(dst, self.*.clone()))))`, `impl(generic(T : Type), where(T <: Clone), [T], CloneInto)` element-wise, `impl(str, CloneInto)` (a copy of the bytes), and a `Dyn(…)` whose list names `Clone` implements `CloneInto` through its vtable's `clone_into` slot (the list names the PAYLOAD's bound, `Clone`; the object's own trait is `CloneInto`, as `Send` in the list makes the object `Send`). Then `impl(generic(T : ?Sized), where(T <: CloneInto), Box(T), Clone(clone : self -> { out := Box.alloc_uninit(size_of_val(self._cell), align_of_val(self._cell), alloc : Box.allocator(self)); unsafe(self._cell.*.clone_into(out._cell)); out }))` and `Rc.make_mut` are ordinary prelude code. `Box(Dyn(T, Clone))`, `Box([T])` and `Box(str)` are `Clone` by one impl.
- **Coherence refinement forced by it** (`TRAIT_COHERENCE.md` rule 3): a bare-variable blanket over a `Type` binder covers the SIZED types only, so it does not overlap an impl on `[T]`, `str` or `Dyn(…)`; two bare blankets, or a bare blanket and an impl on a sized type, overlap as today. Rust's coherence reasons the same way through the implicit `Sized`.
- **What remains compiler-provided, the honest list:** `dyn`, `unsize`, `downcast` (by pointer kind, VERDICTS-26), `upcast`, `type_id`; the vtable's contents and the `Dyn`'s `CloneInto`/`Send`/`Sync`/`Sized` derivations; the fat lowering of `*T`/`&T`/`?*T`; `size_of_val`/`align_of_val`; `___drop` of an unsized place; the `Index(Range…)` builtins for `[T]`/`str` (the pointer arithmetic); the `str` UTF-8 boundary check. Everything VERDICTS-26 §2.2 listed as "compiler-provided for the fat forms" — `Drop`, `Clone`, `Send`/`Sync`, `allocator`, deref, `downgrade`/`upgrade`/`get_mut`/`make_mut` — is std.

### 4.5 `dyn(P(V)) : P(Dyn(…))` is still the one spelled trait-object unsizing

Unchanged from VERDICTS-26 Q2: `dyn` requires a pointer and yields the same pointer kind over the erased pointee; the vtable describes `V`; `&d` is `&Box(Dyn)` and `&d.*` the object; `Rc(Box(Dyn(T)))` stays a legal two-allocation type; nothing converts between it and `Rc(Dyn(T))`. The private `__yo_rc_cell`/`__yo_arc_cell`/`__yo_box_cell` constructors for the open-payload closure case stay until the S3 on return adoption is fixed (VERDICTS-26 Q4) — unchanged.

---

## Q5 — Blanket impls over `&T`: all four are `?Sized`; `IntoIterator` is per concrete type

- `impl(generic(T : ?Sized), where(T <: Eq(T)), &T, Eq(&T)((==) : (lhs, rhs) -> T.(==)(lhs.*, rhs.*)))`, likewise `Ord`, `Hash`, `ToString` (VERDICTS-25 Q8 A, with the binder relaxed): `&Dyn(ToString)`, `&str`, `&[T]`, `&(str, static)` get them; the bodies pass `lhs.*` into a `&T` slot, which an unsized `T` allows. `impl(generic(T : ?Sized), where(T <: Sync), &T, Send())`, `impl(generic(T : ?Sized), where(T <: Send), &mut T, Send())` (O4's rule, spelled).
- `impl(&C, IntoIterator)` has no binder (a concrete `C`) — nothing to relax; `impl(generic(T : Type), &[T], IntoIterator(Item : &(T, p)))` is the slice's (its binder is the element, sized).
- A user `impl(generic(T : ?Sized), where(T <: Show), &T, Show)` is the VERDICTS-25 test (vii) with the relaxed binder, and it now reaches `&Dyn(Show)`, `&str`.

---

## Q6 — Codegen and layout: monomorphized per instantiation; a `?Sized` body emits once per `T` with thin or fat pointers; composes with the specialization keys

- Every call of a generic specializes on its forall arguments (`create_specialized_function_inline`, keyed by `_type_signature_string` = `<type_to_string>_id_<type_key>` per argument, helper.yo:2197-2218). A `?Sized` body is therefore one C function per `T`, in which `*T`/`&T`/`Box(T)` lower to the C type `get_type_string` gives for THAT `T`: `T*` at a sized `T`; `{void* data; const vtable_t* vtable}` at `Dyn` (today's `&Dyn` struct, `Reference(DynT)`, already fat: `tests/fn_mut.test.yo:268`'s `&mut Dyn(FnMut)` parameter); `{E* ptr; size_t len}` at `[E]`/`str` (today's `RawSlice` layout and `str`'s own); `{S* ptr; meta}` for a tail struct. `type_key` gains `Slice`/`Str` arms beside `DynT` (origins erased as now). `size_of_val(r)` lowers to `sizeof(T)`, `r.vtable->size`, `r.len * sizeof(E)` or the tail formula; `___drop(r.*)` to the concrete drop, `vtable->drop_in_place(data)`, an element loop, or nothing; `__yo_cell(V)` at an unsized `V` lays its payload out after the header at `align_of_val`.
- The `_A` atomic vtable keys and `__yo_dyn_retain/release/clone` go (VERDICTS-26); the vtable prefix is `{type_id, size, align, drop_in_place, clone_into}`.
- Where-bound method calls on a `&T` receiver at `T = Dyn` already route through the vtable (probe `g1`); at `T = str`/`[E]` they are static calls on the slice impls.

---

## Q7 — Generations and placement (consequences)

The seed facts are unchanged: v0.2.75 rejects `dyn(Box.new(v))`, does not parse `?Sized`, and compiles the tree's std/src at stage 1. So the compiler half must publish before the prelude can spell `?Sized`, and the prelude half before std/src can use the new spellings.

- **S1 — the compiler (one PR series, `src/` only, seed-safe, v0.2.77 target; not a v0.2.76 piece — it is two to three weeks of work and v0.2.76 cuts on ~2026-11-09 with N1e-2b/N1f-2 as its hard gates, which this must not endanger).** The `Sized` derivation and `?Sized` binder kind; `[T]`, `str`-unsized and tail structs as types with metadata; fat `*T`/`&T`/`?*T` lowering; `size_of_val`/`align_of_val`; `___drop` on unsized places; `unsize`; `dyn(P(V)) : P(Dyn)` with the vtable prefix and `downcast`'s forms (VERDICTS-26 Gen A); the `Index(Range…)` projections on `[T]`/`str`; the `static` origin; `CloneInto`'s derivation for `Dyn`; E0619 at definition, E0620, the E0614 extension; coherence rule 3's refinement; `yo fix --migrate unsized`'s recorder. **Legacy aliases behind one predicate `unsized_legacy_spellings`** so the seed's tree and swept tests name one type each: a bare value-position `Dyn(…)` is `Box(Dyn(…))`; `dyn(v)` of a non-pointer is `dyn(Box.new(v))`; a value-position `str` is `&(str, static)` (today's `str` IS that type; `String.from(s : str)` keeps accepting a literal); `&d` into a `&Dyn` slot lends. Tests, docs, skills and cli fixtures are swept to the new spellings in the same release once S1 merges (tree binary).
- **S2 — the prelude and std (v0.2.78, on the v0.2.77 seed):** the handle constructors over `?Sized` with the sized-only methods split out; `CloneInto` and its impls; `[T]`'s and `str`'s impls, `Deref` on `ArrayList`/`Array`/`String`, `as_str`, `into_boxed_slice`, `Rc.from_slice`, `str.from_utf8`; `AnyError :: Box(Dyn(Error[, Clone]))`; `RawSlice` deleted; the four `?Sized` blanket impls; `__yo_box_cell`; then `yo fix ./std ./src --migrate unsized` with the hand list, regenerated on the tip.
- **S3 — Gen B (v0.2.78 after the sweep, or v0.2.79 if S2 slips):** `unsized_legacy_spellings` deleted (E0619/E0620 live), `__yo_dyn_self_copy`, `_create_box_type_via`, `_synthesized_cell_call`, `_dyn_target_requires_send`, the `Sync` demand, the atomic-payload check, `is_boxed_type`'s dyn arms, `generate_dyn_box_functions`' `__yo_rc_alloc` box, the `str`-as-value arms and `slice_copy` deleted; `--migrate unsized` retires one release after its last in-tree use (v0.2.79 or v0.2.80), with a README stage for the example projects on the release that publishes it.
- **What moves in the current schedule.** VBD's count (10, v0.2.68-v0.2.77) and the retirement of the campaign's modes in v0.2.77 are unchanged; decision 49 is a track of its own after the campaign's seed gates, not a VBD piece (§5f decision 30 is rewritten to say so; VERDICTS-26 Q6's "v0.2.76 stretch" is withdrawn — S1 has no v0.2.76 slot). G2 (v0.2.77) drops `slice`/`View(T, p)`; everything else in G2 stands. G3 (`BorrowedWalk` deletion, v0.2.78) is unaffected. `AnyError`/`Error.source` (D43-Q2, v0.2.76) is spelled identically under the new model and stays where it is. The `dyn-box` mode of VERDICTS-26 never ships; `unsized` is the one mode.

---

## Q8 — Decision 49, revised in full (replaces the text at `plans/VALUES_BY_DEFAULT.md:4809-4920` on the `d49` branch)

```markdown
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
      ?Sized`), and R-PROBE's deref step reaches the slice's and `str`'s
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
      blanket `&T` impls of `Eq`/`Ord`/`Hash`/`ToString`, `&T : Send ⇔ T
      <: Sync`, `&mut T : Send ⇔ T <: Send` are `?Sized`.
      `drop_in_place :: fn(generic(T : ?Sized), p : *T)`. New builtins:
      `size_of_val`, `align_of_val`, `unsize`. `[T]`'s impls (`len`,
      `first`/`last`, `iter -> Cursor(T, self)`, `split_at`/`split_at_mut`,
      `sort*`, `contains`, `to_list`, `Eq`/`Ord`/`Hash`, `impl(&[T],
      IntoIterator(Item : &(T, p)))`, `impl(&mut [T], IntoIterator)`);
      `ArrayList.into_boxed_slice -> Box([T])`, `Rc.from_slice(v : &[T])`.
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
      `__yo_box_cell` stay until the S3 on return adoption is fixed. The
      campaign's count and its v0.2.77 retirement are unchanged; G2 loses
      its `slice`/`View(T, p)` holder.
    - **As built.** (S1: PRs, dates, the emit-diff and ratchet verdicts.
      S2: PRs. S3: PR.)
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
```

### Amendment delta against VERDICTS-26's list (everything there stands unless named here)

- **New amendments:** decision 36 (`str` `Copy` condition, L6366: retired); decision 43's Access bullet "`str` is first-class and never takes `&`" (L4077-4082: retired; `&str` is a reference); decision 44's "No DST" bullet (L4386: REPLACED by `?Sized`, not reworded around; the slice sentence "`str` stays the first-class `Copy` fat value … no unsizing coercion exists for slices" becomes "`[T]` and `str` are unsized; `unsize` and the range projections are the spelled unsizings"); decision 34's `Dyn(LogicalNot)` note (L5709) and its tests; `plans/archive/SLICE_REWORK.md` gains a superseded banner naming decision 49; `issues/fixed/slice-invalidation-design.md` a note that decision 43 is the "aliasing XOR mutability" it said was required; `plans/backlog/RUST_ADOPTION_CANDIDATES.md` L1: adopted by decision 49 (its open question on `str` answered: yes); `plans/backlog/REFERENCES_AND_ORIGINS.md` L180-188 (`static` as `∅`'s spelling), L661 and the §3 table rows (`View(T, p)` → `&([T], p)`), L972 (position reversed: `[T]` builtin); `plans/reference/TRAIT_COHERENCE.md` rule 3 (the sized-only blanket); `docs/{en-US,zh-CN}/STRINGS.md`, `MEMORY_SAFETY.md`'s view paragraphs, `yo-syntax.instructions.md` L744-760 ("Raw views and the static-str model": rewritten), `c-codegen.instructions.md` L891-892; the `IntoIterator`/`Deref`/`Index` doc comments in the prelude.
- **Changed from VERDICTS-26:** the migration mode is `unsized` (not `dyn-box`); the "compiler-provided fat-form operations" list shrinks to §4.4's honest list; decision 44's "No DST" is replaced rather than reworded; the schedule's §5f decision 30 says "decision 49 is a post-gate track: S1 v0.2.77, S2 v0.2.78, S3 v0.2.78/79; no v0.2.76 stretch; G2 drops its slice holder"; the E0614 extension is new; `View(T, p)` and `RawSlice` deletions are new.
- **Unchanged from VERDICTS-26:** the Observation-2 S2 issue and the fixed 2026-10-24 S2 housekeeping; Q3's error spelling; Q4's closure spellings and `__yo_box_cell`; E0618's text move; the `AnyError` spelling; ALLOCATOR_PLACEMENT's banner (already on the `d49` branch).

Confidence on the whole: 0.85. The one place I expect the implementer to push back is the `static` origin's interaction with N2a's "a field's reference needs an origin parameter" — `static` must be accepted as a concrete origin in a field without making the struct origin-generic, which is new but is exactly what `∅`'s algebra already permits (`∅ ⊆ p`).
