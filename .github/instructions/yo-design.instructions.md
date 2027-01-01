---
applyTo: "**/*.yo, std/**"
description: "Use when making design decisions about the Yo language, writing std library code, or working with Yo types. Covers type conventions, rune, Rc/Arc/Box, str vs String, Pointer, SomeType, safe mode, parallelism, allocators, effects, async, traits, std API conventions and module layout, and compiler-source pitfalls."
---

# Yo Language Design Decisions

Spelling (what parses) lives in `yo-syntax.instructions.md`; this file holds semantics, design decisions and std conventions.

## Type naming conventions

- Lowercase for value types (non-reference-counted): `rune`, `i32`, `u32`, `bool`.
- Use `struct(...)` for value types; `newtype(...)` when the type has a single field (`FilePermission :: newtype(mode : u32)`).
- Shared ownership is `Rc(S)` (`Rc(RefCell(S))` when handles mutate the payload, `Rc(Cell(T))` for a `Copy` one that is only read and replaced; `Cell(T)` is inline over `UnsafeCell(T)`, `T <: Copy`), atomic shared ownership `Arc(S)`. A single-owner record is a plain `struct(...)` with `self : &mut Self` mutators. The `ref(...)` / `atomic(...)` declaration forms are deleted (E0009).
- Imported source-file namespaces are structs. Do not introduce `module(...)`, `Module` or `SelfModule` syntax; use `struct(...)`, `Type` and `Self`.
- Inside a type's own definition and its `impl`s, name it `Self` (the name is not bound yet); see yo-syntax "Functions".

## Struct runtime layout

- `name :: value` and `comptime(name) : Type` fields are compile-time-only static fields/methods: in the type metadata, not in the C layout.
- An ordinary field with a compile-time-only type (`x : comptime_int`) is still a data field and makes the struct comptime-only. So does a field of a function type each call instantiates (a `generic(...)` binder, an `Impl` or a `comptime` parameter, a `comptime(...)` result): no C function exists to hold (`fn_type_has_no_run_time_form`, `src/evaluator/trait-checking.yo`). A function generic only over origins is one C function and stays run-time.
- **`unit` is a true zero-sized type** (`size_of(unit) == 0`, as in Rust):
  - A `unit` struct/tuple field emits no C member (`_emit_runtime_fields` / `generate_tuple_declaration`, `src/codegen/types/generation.yo`); an enum variant's `unit` field is erased from the data union; `Array(unit, N)` has no `data` member; a unit local declares no variable; a unit field read emits no C.
  - So `struct(a : i32, b : unit)` is 4 bytes, `Tuple(i32, unit)` 4, `enum(A(x : i32, u : unit), B)` 8, `Option(unit)` 4 (tag only).
  - An aggregate whose every field is `unit` gets one `_zst_dummy` byte and measures **1**: clang lays an empty struct out as 4 bytes on the MSVC ABI, so an empty C aggregate is never a portable ZST. An enum with no non-unit variant field emits no data union. **Never rely on an empty C aggregate having size 0.**
  - **Every consumer of a layout skips the same fields**: the `__yo_new_` constructor (`functions/constructors.yo`, `functions/declarations.yo`), the ctor call and value-struct literal (`exprs/other-fn-call.yo`, `exprs/comptime-value.yo`), the tuple literal (`exprs/tuple-fn.yo`). `sizeof` folds to a C literal, so a model/emitter disagreement in either direction is a heap bug (`issues/fixed/sizeof-of-aggregate-with-unit-field-disagrees-with-emitted-c-struct.md`).
  - The one place a `unit` occupies a byte is a by-value parameter (`get_storage_type_string`, `src/codegen/utils/index.yo`: a `uint8_t` fed `0`); that is calling convention, not layout.
  - **Containers special-case a zero element size** instead of dividing or `realloc`ing by it (`realloc(p, 0)` frees `p`): `ArrayList` of a ZST uses a one-byte anchor (`_zst_anchor`) and `SIZE_MAX` capacity.
- An `Rc` cell's header is not a payload field: a payload may name its fields `header`, `ref_count`, `gc_flags` or `type_id` (`tests/rc-cell.test.yo`).

## Unicode: `rune` not `Char`

- `char` is the C character type (8-bit); `rune` is a Unicode code point (32-bit, like Go's). File: `std/string/rune.yo`.

## Strings

- A `"..."` literal is `str` (a builtin byte view; never use `str` as a name). A template string is a `String` (UTF-8, owned); `${...}` takes any `Display` value. Literal typing and escapes: yo-syntax "Strings".
- **`String` is a value; copies are explicit `clone()`; copy-on-write is out** (`plans/archive/STRING_VALUE_SEMANTICS.md`).
  - `String` is `newtype(_bytes : ArrayList(u8))`. `t := s` moves (a later use of `s` is E0901 naming `s.clone()`); nothing shares a buffer; `String` is `Send`/`Sync`.
  - Every mutator (`push_str`, `push_byte`, `push`, `reserve`, `clear`, `truncate`, `insert_str`, `insert`, `remove`, `pop`) takes `self : &mut Self` and writes in place.
  - Writing through a borrowed copy (a by-value parameter, a `for`/`match` binding) is E0908: take `x : &mut String`, return the new string, or clone into a local. `for(&mut xs, s => s.push_str("!"))` and `xs(i).push_str("!")` write elements in place.
  - Bytes are copied or moved, never lent: `to_bytes()` (copy), `into_bytes()` (moves out), `from_bytes(bytes)` / `from_utf8(bytes)`; read in place with `len()`, `byte_at(i)`, `get_byte(i) -> Option(u8)`, `bytes()`. `String`'s `Index(usize)` is read-only (`s(i)` reads a byte; `s(i) = b` is an error naming `IndexMut`, since a byte write could break UTF-8).
  - A template string of two or more parts is one `Formatter`: every part writes into it through `Display.fmt` (a `String` part by borrow); a one-part template is `to_string()`.
  - Shared text is `Rc(String)`. User docs: `docs/en-US/STRINGS.md` §Writing through a copy of a `String`, `docs/en-US/STRINGS.md`.
- **String indexing is byte-based everywhere** (`plans/archive/STD_API_AUDIT_D4_PLAN.md`): `len()` is the O(1) byte count; `at`, `substring`, `s(a..b)`, `find`, `rfind`, the positional arguments of `contains`/`starts_with`/`ends_with` and the `Pattern` trait all use byte offsets, at runtime and for `comptime_str`. `substring` clamps out-of-range but panics on an offset inside a rune; `try_substring` does not panic; `floor_char_boundary`/`ceil_char_boundary` snap offsets. Rune work is `chars()` / `char_indices()`; the rune count is `s.chars().count()` (the O(n) cost stays visible).
- **`replace` replaces every occurrence** (Rust's `str::replace`); `replacen(pattern, new, count)` is the bounded form. **`Regex.replace(haystack, rep)` (the method on a `Regex`) replaces the first match**, as in the Rust regex crate; `String.replace(re, rep)` (the `Pattern` dispatch) replaces all.
- Print with `println` / `print` from `std/fmt` (a template string or any `Display` value), not `printf`.

## `Rc`, `Arc` and `Box`

- **`Rc(V)` / `Arc(V)`** are prelude newtypes over the cell primitives (`newtype(_cell : __yo_cell(V))`, `newtype(_cell : __yo_atomic_cell(V))`). The payload is `where(V <: Escapable)` (E0909); `Arc` also needs `V <: (Send, Sync)`.
  - **`TrivialDrop`** is the prelude structural marker for a value an arena reset may forget: `!type_contains_rc_cell_or_move_only(T)` (decision-36 flip NOT read), checked at `Escapable`'s two bound sites as E0950; never written as an `impl`, no negative impl, not derived by `derive`. A generic body's open type variable defers to true (`!type_has_no_open_some`); a closure value's `Impl(Fn...)` wrapper is decided structurally through its capture struct; a bare existential `Impl(...)` with an unresolved witness (`type_has_unresolved_impl`) is false, conservatively. `ArrayList(T)` as a field fails it. `Cell(Option(&T))` fails it while `Cell(T)` is `Box`-backed and flips when `Cell` is the inline `UnsafeCell(T)` newtype (K1-cell).
  - **A `&mut` result through a `&` receiver** (`ZIG_STYLE_ALLOCATORS.A4-lend`): `-> &mut(T, p)` may name a `&` parameter only when its type holds an `UnsafeCell` (`type_holds_unsafe_cell(ty, false)`); otherwise E0951 at the definition. At the call the argument is a root and the binding's `LocalBorrowInfo.shared_loan` keeps the loan shared (`local_borrow_loan_is_exclusive`), so results coexist and `reset`/move/drop are E0911. The body produces the `&mut` from the cell's raw pointer (`s := self._s.get(); &mut s.*.a`; `unsafe(&mut …)` is rejected as a bare lend). Rule U (`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §4.3): `projection_call_root_args` marks every other argument of a cell-lend call (`cell_lend_argument`) `ProjectionRootArg.stored`; `_bind_projection_result` registers each `origin_of(arg)` place as its own entry under the binding's name BEFORE the cell-lent entry (the newest entry must stay the `shared_loan` one); R-CALL reads them as ordinary roots; the return rule judges a stored root's held places in every mode (a local is E0912, a parameter passes). Rule P: `_origin_ground_root` calls `_pin_reference_handle` for a `&mut` reference binding whose entries a join reads in its place: a `LocalBorrowInfo.handle_pin` entry in `g_local_borrow_joins` under a hidden `<pin>` name (no holder lookup matches it), the binding's place in the stored reborrow's mode, from the store to the binding's scope end; A19b judges it as always live when the binding is declared before the loop; the yield check skips it. A `:=` binding of the same value needs no pin (`bind` keeps the reference binding itself as a root). A local borrow's `*` hop is exempt from the borrow rules only over a raw pointer (the hop code outside `unsafe(...)` rejects, `place_has_deref` in `_evaluate_inout_local_binding`); `r := &a.*`, `&mut a.*` and `&a.*.f` through a reference binding register a borrow of `a` (`issues/fixed/2026-12-21-in-an-allow-unsafe-file-a-reborrow-of-a-reference-binding-registers-no-borrow.md`).
  - **`std/heap/bump`'s `Arena`** (`ZIG_STYLE_ALLOCATORS.A4-arena`) is A4-lend's std user: `UnsafeCell(_State)` whose chunk and destructor-record addresses are `usize`. Its per-`T` destructor is a `::` record in the generic body (`dropper :: _DropFn(f : ((q : *void) -> …))`), as `_ops_table` does. `alloc_dropping` takes `T <: Escapable` (rule D: the arena runs the destructor after the call returned). A reference read out of an arena value through a handle (`o := b.next`) borrows the arena (E0911 at `reset` while it is live). Open gaps it meets: binding the result through a `&Arena` parameter is E0951, and a generic clause cannot name `T` (`issues/2026-12-21-*`).
  - `Box(T)`, `Rc(T)` and `Arc(T)` implement `Display`, `Debug`, `Eq`, `Ord` and `Hash` by payload as DECLARED impls over `T : ?Sized` (VERDICTS-78 Q2). The `Display`/`Debug` pair is in `std/fmt/display.yo` (the prelude cannot import `std/fmt`), every method through `self.as_ref()`: never `T.fmt(…)`, E0610 at `T := Dyn(…)`; never `self.*.fmt(f)`, which selects the handle's impl again. `Eq`/`Ord`/`Hash` are in the prelude beside `Rc`'s and `Box`'s, as operators on the payload places (`cmp` is the payload's). A user impl of one of these for a handle is E0612 unless the payload lacks the trait (`impl(VcSort, Display(…))` in `src/verifier/terms.yo` is legal: `VcSortNode` is not `Display`).
  - Construct with `Rc.new(v, (alloc : Option(Allocator)) ?= .None)` / `Arc.new(...)` (or `Rc(T).new(v)`); the allocator goes to the cell. A direct `Rc(T)(v)` is E0405 (private field). The old `rc`/`box`/`arc` functions are deleted: a call is E0401, whose `yo fix` repair rewrites it (`_deleted_handle_ctor`, `exprs/identifer-and-operator.yo`). `rc` is an ordinary name.
  - `Rc.new`/`Arc.new` declare `-> Rc(V)`/`-> Arc(V)`, not `-> Self` (a written return type is re-evaluated per specialization, which types the capture-struct cell `dyn` builds), and bind the handle before returning it (`cell := Rc(V)(…); cell`). Open gap: `issues/2026-10-23-a-generic-constructors-specialization-keeps-its-declared-return-for-a-capture-struct-argument.md`.
  - The count lives in their own impls, as Rust's: `Clone` is `consume(__yo_incr_rc(cell)); Self.from_raw(cell)` (`__yo_incr_rc_atomic` for `Arc`), `Drop` is `__yo_decr_rc((*void)(cell))` (`__yo_decr_rc_atomic`). `Rc.from_raw(p : *T)` / `Arc.from_raw` (Rust's `from_raw`) read the cell's address as a handle that takes over one count; `Weak.upgrade` uses it too. The cell primitive is inert storage with no drop glue: a struct or newtype over a raw cell releases it in its own `Drop` (`tests/fixtures/cell-handles.yo`).
  - A count is read through the type, never by a builtin: `Rc.strong_count(&h)`, `Arc.strong_count(&h)` (an atomic load) and the `weak_count` twins are `&Self` methods in `std/prelude.yo` over `__yo_rc_weak_*` / `__yo_arc_weak_*`; a `Weak` reads both as `w.strong_count()` / `w.weak_count()`. Only `Rc`, `Arc` and a newtype over a cell primitive (`cell_handle_view`) have a count: a value has none, so there is no spelling to try on one.
  - The compiler recognizes the shared cell by name only through `shared_cell_names_at` (`src/types/guards.yo`), never a literal.
- **`Box(V)` is the unique, uncounted cell** (Rust's `Box<T>`): `Box :: (fn(comptime(V) : ?Sized) -> comptime(Type))(newtype(_cell : *V))`, `Box.new(v, (alloc : Option(Allocator)) ?= .None)` (sized `V` only).
  - Plain std Yo: `Drop` (drops the payload through `drop_in_place`, frees by `size_of_val`/`align_of_val`; a placed cell carries the 16-byte owner prefix and bit 0 of the handle says so; a zero-sized global cell is the dangling handle `16`), `Clone` where `T <: CloneInto`, `Eq`/`Ord`/`Hash`/`Default` by payload, `Display`/`Debug` by payload (declared in `std/fmt/display.yo`), `Deref`, `Send`/`Sync` bounded on `T`, `Box.allocator(b)`.
  - Move-only; copy explicitly with `b.clone()` / `Box.clone(b)` (a non-last-use copy is E0901).
  - The compiler knows it through one guard, `unique_box_payload_type` (`src/types/guards.yo`; not in `shared_cell_names_at`): `b.*` is the payload place, a pattern looks through it (`Pattern.ThroughBox`, bindings below it borrow), the `Acyclic` walk sees through it, `Option(Box(T))` keeps the NULL niche.
- **`UnsafeCell(T)` is the one interior-mutability primitive** (Rust's `UnsafeCell<T>`; `plans/backlog/REFERENCES_AND_ORIGINS.md` decision `unsafe-cell`, `plans/reference/VALUES_AND_OWNERSHIP.md`): `newtype(_value : T)` with `new`, `get(&Self) -> *T`, `raw_get(*Self) -> *T`, `get_mut(&mut Self) -> &mut T`, `into_inner(Self) -> T`, and `!Sync`; no other method (`as_ref` is not public). The compiler recognizes it through `unsafe_cell_payload_type` / `is_unsafe_cell_type` (`src/types/guards.yo`: stamped name `UnsafeCell(T)` plus the newtype shape) and `type_holds_unsafe_cell(ty, inline_only)` (`src/types/utils.yo`): fields, variant payloads, tuple/array elements, a unique `Box` payload (not with `inline_only`); never through `Rc`/`Arc`, references, pointers or `is_reference_semantics` handles. Every cell holds one (`Cell` and `RefCell` in their own storage, async `Mutex`, and `std/sync`'s `Mutex`/`RwLock`/`OnceLock`), so no cell is recognized or walled by its own name. An origin under a payload is E0909 until K1 makes it invariant; a `&T` of a type holding one INLINE is pointer-passed (`fn_param_is_ptr_borrow` and `bind_parameter`'s `slot_is_shared_borrow` term).
  - **A guard over a stamped name is dead until `ctfe_box_name` (`src/evaluator/calls/comptime-fn.yo`) lists the constructor.** The stamp is written at instantiation from that name list (`Rc`, `Arc`, `Box`, `UnsafeCell`, `Weak`, `ArcWeak`, `is_shared_cell_type_name`); an omitted name left `unsafe_cell_payload_type` matching nothing on a real `UnsafeCell(i32)`, so the wall, `type_holds_unsafe_cell` and the `&T` ABI rule silently did nothing until the list carried `UnsafeCell` (`tests/internal/types-guards.test.yo` pins the stamp against a real instantiation). Check a new guard over a real instantiation, not only a constructed `TypeValue`.
- **`dyn(...)` needs a spelled owner** (decision 49): `dyn(Box.new(v))`, `dyn(Rc.new(v))`, `dyn(Arc.new(v))`, or a lent place `dyn(&v)`. A plain `dyn(v)` of a non-pointer value is E0620.
  - A cell payload whose type mentions a type variable (`dyn(Rc.new(<closure>))`, `f : Impl(Fn(...))`) is built by the prelude's compiler-internal `__yo_rc_cell` / `__yo_arc_cell` / `__yo_box_cell` function values bound to the callee node (`_prelude_cell_constructor`, `_dyn_cell_args_recognized`, `src/evaluator/values/dyn.yo`), so no name is looked up. `dyn(Rc.new(<closure>))` / `dyn(Arc.new(<closure>))` are recognized with or without `alloc`; `Rc(T).new(<closure>)` is not (a closure's type cannot be written). An `Impl(Fn(...))` parameter's type variable can dispatch `new` (`_is_open_fn_param_slot`, `values/impl.yo`). These helpers go once the open issue above is fixed.
  - The clone of a `Dyn` over a placed cell (`_emit_dyn_clone_function`) passes the source's owner (`__yo_scope_of_object`) as the fresh cell's allocator.
- **Dereference (`Deref`, `plans/archive/VALUES_BY_DEFAULT.md` §3.3).** `x.*` is the only dereference; `Deref`/`DerefMut` define `.*` and nothing else, and `.` has no `Deref` step: `x.name` is a member of `x`'s own type, read through `&`/`&mut` only. Spelling, `Deref` owners and `DerefMut`: yo-syntax "`Rc` / `Arc` handles".
  - `deref_target_type` (`trait-checking.yo`), `is_deref_handle` and `deref_owner_target` type and lower `.*` (a `Box`/`Rc`/`Arc` payload read natively, an owner's `deref`/`deref_mut` projection).
  - A payload member written with `.` alone is E0623 (`E_MEMBER_BEHIND_DEREF`), built by `member_behind_deref_error` (`exprs/property-access.yo`): its help spells the full star chain and its `yo fix` repair inserts it. Raised by `evaluate_property_access`'s label-miss arm (`_deref_chain_has_field` finds the field in the `.*` chain), its raw-pointer arm (any field reached through a raw pointer), and `_try_find_receiver_method`'s miss path (`calls/function.yo`), which probes the `w.*` chain (the outermost probe only, `g_member_probe_depth`) and records the E0623 by the method-name node id in `g_member_behind_deref` for the E0610 site to raise.
  - The reference step stays: a receiver whose value is a reference (`r.*.m()` with `r.* : &C`) is retried with `r.*` and the callee is recorded as rewritten (`note_rewritten_node`).
  - `h.clone()` on a handle is the handle's own `clone`, in a generic body too, and so are `to_string`/`fmt`/`debug_fmt`/`==`/`cmp`/`hash` (the declared value impls above); E0616 covers only two traits at one probe step (or a `Dyn`'s two traits). `derive(T, Clone)` spells a handle field's clone `(type_of(self.f) <: Clone).clone(&self.f)`.
  - Outside the prelude a `Deref`/`DerefMut` impl needs an unsized `Target` (`[T]`, `str`, a `Dyn`), else E0622 (`_throw_if_deref_impl_outside_prelude`, `values/impl.yo`).

## Pointers

- `Pointer` works in compile-time and runtime contexts (`Runtime` and `Comptime` traits in `prelude.yo`).
- Comparison is plain `==`/`!=`/`<`/`<=`/`>`/`>=` (address identity). Arithmetic is `p.add(n)`, `p.sub(n)`, `p.offset_from(q)` (inside `unsafe(...)`), in elements of `size_of(T)` bytes: over a type of size 0 `add` and `sub` do not move and `offset_from` panics; `*void`, an opaque extern pointee and an unsized one are E0639.
- No NULL in Yo. A nullable pointer is `?*T` (two tokens, `?` + `*`) or `Option(*T)`; `Option(*T).None` is emitted as NULL.

## Unsafe operations

- `unsafe.cast(value, TargetType)` (prelude) is a reinterpret cast, an alias for the internal `__yo_as`. Use sparingly. Keep `export(__yo_as);` in the prelude: the evaluator lowers type casts (`u32(x)`) to `__yo_as` calls.
- End a value early with the prelude's `drop(x)` (moves `x` in). Code that owns a slot through a raw pointer destroys it with `drop_in_place(p)` (Rust's `ptr::drop_in_place`; takes a `*(T)`, so a call is written inside `unsafe(...)` by rule P). std's `Box`, `ArrayList`, `HashMap`, `Deque` and `Channel` use it.
- `drop_in_place`'s body is the intrinsic `__yo_drop_in_place(p)`, dispatched by spelling (not a bindable value) and a raw operation outside `unsafe(...)`; the region is lexical, so a caller's wrap never admits it in a generic body (`issues/fixed/2026-10-21-the-drop-builtin-is-callable-outside-unsafe.md`). The compiler's own drop, `__yo_drop(name)`, is built only by `synthesized_drop_code` / `synthesized_drop_expr` (`src/expr.yo`, `src/parser.yo`) and rejected in any code the compiler did not synthesize, `unsafe(...)` and std included (`is_compiler_synthesized_code`). The RC-release builtins (`__yo_decr_rc`, `__yo_decr_rc_atomic`, `__yo_dyn_drop`, `__yo_sometype_drop`, `__yo_drop_array_element`, `__yo_drop_tuple_element`) share the gate, `is_destroying_builtin_call_capable` (`src/evaluator/memory-safety.yo`); a new builtin that destroys its argument in place calls it too.
- A function that returns a reference (`-> (r : &T)`) and has an `ensures` writes its body as the projection of the place it lends: `&c.get().*`. The `unsafe(addr_of(c.get().*))` spelling compiles without a contract; with one the contract wrapper's splice does not transpile, `yo check` passes, and only the C compiler reports the stub, on a generated symbol (`issues/2026-12-19-a-contracted-reference-returning-function-whose-body-is-unsafe-addr-of-a-place-is-emitted-as-a-stub-only-the-c-compiler-reports.md`).
- A contract clause's pattern bindings must not share a name with a local of the function's body. Where the two are in scope together (a return after the local exists) the clause's binding is renamed and passed on without the read of its reference: `yo check` passes, and only the C compiler reports it (`issues/fixed/2026-12-20-a-contract-s-binding-named-like-a-body-local-loses-its-read-the-c-does-not-compile.md`). Name a clause's bindings for the clause (`inv_clause`, `for_clause_out`), and keep a real `compile` in the gates: no check sees it.

## Safe mode: how runtime failure works (`plans/backlog/SAFE_MODE.md`)

Code outside `unsafe(...)` gets these guarantees. When you change one, keep the evaluator, codegen, docs and `pack/context.md` in step.

- **Class-1 extractions take a `requires`.** `unwrap` / `expect` / `unwrap_err` / `expect_err` carry `requires(self.is_some())` (`is_ok()`/`is_err()`), and the two that take a `msg` state it as the clause's message, `requires(self.is_some(), msg)`: the verifier asks every caller in a `Pragma.Verify` module to show it, and at run time the assert spliced into the callee panics at the caller's site (the `caller_location()` parameter, `caller_site_param`, `src/evaluator/types/function.yo`). A std container's index does too: its bound is `has_index`, and `index`/`index_mut` require it (`PROOF_KERNEL.K-D14`). Value-level preconditions (a fixed `Array`'s index, `/`) are class 2: they trap. `yo public-safe-report std` lists every `Option`/`Result` method reaching `__yo_panic` as `requires`/`comptime`/`UNGATED`, and `tests/internal/memory-safety-paths.test.yo` fails on an `UNGATED` prelude one: a new trapping extraction takes a `requires` in the same change.
- **Union member reads are raw operations.** `u.x` or `{ x } := u` reinterprets raw memory (a union does not record its active member), so it goes inside `unsafe(...)`. Construction and member writes stay legal. Gate sites: the union arm of `exprs/property-access.yo` and `exprs/destructuring-assignment.yo`.
- **Comptime.** `unwrap` is not comptime-evaluable; use `comptime_unwrap` / `comptime_unwrap_err` (legal everywhere). A `__yo_panic` reached by a LIVE compile-time execution is `compile-time panic: <msg>` (`evaluate_panic`); a body is live when every argument is known and no untaken arm of an enclosing comptime body contains the call (`FuncOrAsyncBlockCtx.ctfe_live`, `EvalContext.ctfe_untaken_arm_depth`). Do not key a comptime diagnostic on `ctx.is_executing && !ctx.is_validating_function_definition` alone: a comptime call inside a runtime body runs in a validating context.
- **Traps** (rc 134, `file:line:col` in the message, identical at every `-O`; every trap is defined behavior): fixed-`Array` index out of bounds, integer `/`/`%` by zero, `MIN / -1`, `+ - *` overflow and `-MIN` on every width, a shift count ≥ the width. Comptime rejects all of these at compile time.
- **Wrapping and saturation are explicit.** Arithmetic that wraps by design calls `wrapping_add` / `wrapping_sub` / `wrapping_mul`; a hash, PRNG, checksum or atomic helper using plain `+`/`*` traps on its first large input. Float→int casts saturate (NaN → 0); int→int narrowing truncates.
- **A float operator rounds once per operation, on every target.** `(a * b) + c` is two roundings and is never fused;
  `mul_add` is the one-rounding form. The driver passes `-ffp-contract=off`, and so must every script or workflow that
  compiles Yo-emitted C by hand. A lowering may put a temporary anywhere in a float expression.
- **Aborts are silent.** A task ends Aborted (state -2) only through its handle: `JoinHandle.abort()`, or a dropped `ScopedJoinHandle`. Reading the Aborted state observes it silently (`JoinHandle.await` → `.None`, `state()`, `is_finished()`); nothing is printed and nothing is registered.

## Parallelism rules (`plans/reference/PARALLELISM_RULES.md`)

The guarantee is data-race freedom for every program whose `unsafe(...)` regions keep their contracts and that uses std's primitives.

- **`Send` vs `Sync` (D10, decision 38 E).** `Send` = may be MOVED to another thread; `Sync` = copies may be READ from several threads. `Send` needs every component `Send` and no non-atomic cell.
  - An atomic object (`Arc`) is `Send` iff its fields are `Sync`. `ThreadPool` is a move-only value that owns its workers (TP-1), shared as `&pool` or `Arc(ThreadPool)`; dropping it is `shutdown`. The `std/sync` types are NOT atomic objects (VERDICTS-70 Q2): `Mutex(T)`, `RawMutex`, `RwLock(T)`, `Condvar`, `Barrier`, `Semaphore`, `WaitGroup`, `Once`, `OnceLock(T)` and the `Atomic*` types are move-only structs over a private `Box` with explicit `Send`/`Sync` impls and `self : &Self` methods, shared as `Arc(Mutex(T))` (a copy is E0901); `Channel(T)` holds an `Arc` of its queue and implements `Clone`. `Mutex(T)` is `Sync` for `T <: Send` (explicit impl). Raw pointers are neither: a type holding one opts in with `unsafe(impl(T, Send()))`/`unsafe(impl(T, Sync()))` (`Channel`, `Waker`); `enforce_atomic_object_send` (asks `Sync`) skips a type whose fields' representation holds a raw pointer, because its claim registers after the type.
  - `Dyn(Trait)` is `Send`/`Sync` only through an explicit bound (`_thread_marker_named_in`, `values/dyn.yo`); a `Dyn(Trait, Send)` payload need not be `Sync` (a `Box`-owned payload has one owner), but a shared payload must be atomically counted (`Arc.new(v)`, not `Rc.new(v)`). A closure literal that borrows its captures (`closure_literal_is_borrowed`) is never `Send`.
  - Every marker list (`_marker_name_of`, the step-4b re-derivation, `record_closure_capture_verdicts`, `function_value_marker`, the manual-impl pragma gate) names both markers.
  - Bounds: `Arc` and `RwLock` need `T <: (Send, Sync)` (each handle or read guard reads from its own thread; the last release may run on any thread). `Arc(T)`'s own `Send`/`Sync` impls stay explicit under that bound (an `Impl(Fn)` payload is `Sync` only by value). `Mutex`/`Channel`/`Sender`/`Receiver`/`OnceLock`/`Thread(T)` need `T <: Send`. None requires or declares `Acyclic` (an `Arc` cycle leaks, as in Rust; `plans/archive/WEAK_AND_UNCOLLECTED_RC.md`): the marker is derived and a positive impl is rejected (`_throw_if_acyclic_impl`, `values/impl.yo`; `impl(T, !Acyclic)` opts out). `Thread.spawn` / `spawn` / `spawn_on` take `Impl(FnOnce(...), Send)` with a `T <: Send` result.
  - A `Send`-but-not-`Sync` type (`impl(T, !(Sync()))`) is the canary (`tests/send-sync.test.yo`).
- **Rust's thread rule.** Data that crosses threads must itself be `Send`, derived purely structurally; there is no runtime uniqueness walk. An `Rc` graph is thread-local; `Rc.try_unwrap` takes the value out of a uniquely held handle.
- **D1, module globals.** A closure bound to a `Send`/`Sync` closure type (a spawn body, a pool task, a `Dyn(Trait, Send)` method) may not reach a non-`Sync` module-level global, directly or through anything it calls, nor a value global written anywhere (a mutable static). Check: `function_reaches_non_send_global` (`src/evaluator/effects/mutation-summary.yo`). Use `thread_local(name)` for per-thread state, an `Atomic*` or a `std/sync` lock for shared state. The std tree is the audited base (its globals are under a lock: `std/log.yo`, `std/encoding/html.yo`); a global write outside it goes inside `unsafe(...)`.
- **`mut(name)` globals (decision 47).** A module-level or `thread_local` runtime binding is Rust's `static` unless declared `mut(name)` (`static mut`). Writing an unmarked one is E0917 (`global_require_mut`, `src/evaluator/utils.yo`); lending a `mut(...)` one, or a place under it, to a call is E0916 (`_check_call_global_lends` over `_call_lends`, `src/evaluator/calls/function.yo`; E0910 shares `_call_lends`). A door global (`RefCell`, the `std/sync` doors) needs no marker for writes through it. Applies everywhere, `std/` and `src/` included. A borrowing future is E0909 only for a place rooted in a `mut(G)` or `thread_local(mut(x))` binding (`_reject_global_lend_to_future`).
- **Written collection globals are `RefCell` globals** (`plans/archive/VALUES_BY_DEFAULT.md` B5). In `src/`, a module-level `ArrayList`/`HashMap`/`HashSet` written after its initializer is declared `(g_x : RefCell(T)) = RefCell(T).new(T.new());` and used only through `g_x.with(m => m.get(k))` / `g_x.with_mut(m => m.insert(k, v))`. A global nothing writes (`g_empty_value_cell`, `g_empty_path_collection`, `g_scope_names`, `BuiltinYoInlineFunctions`, `PrimitiveTypeTags`, `_c_reserved_words`) stays a plain binding; a `mut(G)` collection global only reassigned and read by value is decision 47's case.
  - Find the written ones with `YO_AUDIT_GLOBAL_LEND=1 yo check ./src` (a `recv-mut` lend or a `[global-write]` line), not a one-line grep (`yo fmt` wraps long declarations).
  - Runtime globals cannot be exported, so every use is in the declaring file.
  - Keep each closure body to the one collection operation: an argument that reaches the same global (a recursive memo fill, `G.len()` inside `G.drain(...)`) is evaluated before the access, or the nested access panics (`RefCell.with_mut: the value is already borrowed`; nested `with` reads are fine). A `return`/`break` inside the closure leaves the closure, not the function.
- **`mut(name)` locals (decision 47 step 2).** Every binding below module level (local, pattern, destructuring, `::`/`comptime(...)`) is immutable unless declared `mut(name)`; parameters take no marker (rebind). The marker is stripped at desugar (`desugar_if_calls`, `_strip_mut_binders`, `src/expr.yo`) and recorded by the declared name's token (`register_mut_binding`, `is_mut_binding`), so env copies and generic re-evaluation keep it; a malformed marker (`mut(x.f)`) is left for `reject_malformed_mut_marker`.
  - No pass writes the tree: a type-directed evaluator rewrite (the reference step of a method receiver, the `dyn(v)` box) records the rewritten node (`note_rewritten_node`); readers go through `ast_rewritten_node` / `ast_rewritten_view`.
  - Writes go through `binding_require_mut` / `place_require_mut` (`src/evaluator/utils.yo`): E0917. Exempt: `src/`, `scripts/`, the root `build.yo`, fetched dependencies (`/store/sha256/`) and `auto-generated://` modules (`is_global_mut_rule_exempt`, `src/evaluator/memory-safety.yo`); `std/` is not. Census: `YO_AUDIT_MUT_BINDINGS`. `yo fix <path>` repairs one write per pass.
- **D3, no writes through an atomic object.** No `=`, index store, `&mut` argument, receiver, borrow or result, whose place lies in an `Arc`'s payload (E0919; a `std/sync` value's state is private, behind its `Box`). The parameter's mode decides, whatever the callee does, with a body or without one (a `Dyn` method, a function pointer); a method that only reads takes `self : &Self`.
- **D8, second-class captures.** A closure may not capture a `&mut` parameter. A rejection that fires inside a definition-time trial must be flagged with `flag_flow_violation` before it throws, or the trial swallows it; the trial's caller re-raises it with `reraise_flow_violation`, which flags it again, so it survives an enclosing trial (a function literal inside an `io.async` body).
- **D4 + D9, function values.** A function value holds `Send` iff its captures are `Send` AND its code reaches no non-`Send` global; `Acyclic` is the captures alone. The VALUE decides wherever it is known: `function_value_marker` (`src/evaluator/utils/closure.yo`, via `call_function_value_marker`) runs at every where-clause path, both `Impl` argument paths, `Impl` results and captures. A bare `fn(...)` type with no value (a struct field, a `Channel(fn() -> unit)` payload) is NOT `Send`, so a std type that crosses threads holds `Impl(Fn(...), Send)`, never a bare `fn` field. A new site judging a function-typed value for a marker passes the value as the witness.
- **D6, runtime externs.** Calling a `__yo_*` runtime extern (any `extern` other than `"c"`) by name or through a module value is a raw operation outside the std tree (inside it, rule P judges the call by its declared signature). Expose a runtime entry point as a Yo wrapper function in std, never a bare alias (`thread_id :: __yo_get_thread_id;` made every caller call the extern).
- **D5 / D7, runtime.** `std/sync` primitives record their owner and trap on misuse. A thread that touches another thread's event loop registers in the loop's `visitors` count while the loop is provably alive, and loop teardown waits for it (`__yo_async_loop_quiesce`). The loop's live-waker count drops only in the owner's drain.

## Explicit allocators: placement, not lifetime (`plans/archive/EXPLICIT_ALLOCATORS.md`)

- An `Allocator` (`std/allocator.yo`) is `{ctx, vtable}`: a two-word `Send` value, never reference counted. Every block it hands out carries a 16-byte owner prefix (`{ctx, vtable}`) before the returned pointer, and every release routes through it, so a block returns to its allocator on any thread. Codegen writes the same layout (`__yo_alloc_prefix_t`) for a placed RC object and marks it with the top bit of `ref_count` (`__YO_RC_TAG`): mask every count TEST with `__YO_RC_COUNT`, never a write.
- **Global by default, placement by argument** (`plans/reference/ALLOCATOR_PLACEMENT.md`). A creation without an allocator argument is global. `Box.new`/`Rc.new`/`Arc.new` and the containers' `new`/`with_capacity` take `(alloc : Option(Allocator)) ?= .None`; `clone_in(a)` on `ArrayList`/`HashMap`/`String`/`StringBuilder` places a copy. There is no allocation scope (`with_allocator`/`current_allocator` are deleted).
  - Global: the containers' default constructors, `dyn`'s cell, interpolated strings, closure environments, `io.async` task state machines (`__yo_rc_alloc`). A cell constructor takes its allocator as its first C parameter (`__yo_rc_alloc_in`).
  - A user function that passes placement on declares `(alloc : Option(Allocator)) ?= .None`; the raw-view parameter gate treats the prelude's `Allocator` as an opaque handle, so a safe file may.
  - std is compiled into the compiler by the seed, so a std change that calls a new runtime hook is seed-gated.
- Containers record their allocator in the top bit of a word they already have (ArrayList/Deque capacity, HashMap's tombstone count), never in a new field. Read such a word through its masked accessor (`_cap()`, `tombstones()`).
- std's stateful allocators live in `std/heap/`, one module each (`fixed-buffer.yo`'s `FixedBufferAllocator`; `plans/backlog/ZIG_STYLE_ALLOCATORS.md` lists the rest). Their state is a slot of `std/heap/registry.yo`'s immortal table and the `Allocator`'s `ctx` word is a ticket (slot index + generation), never the state's address: a stale `Allocator` panics instead of reading freed memory (VERDICTS-79 Q1). A new one opens a slot in `new`, implements `AllocOps` on a fieldless kind type whose `state : *Self` is the ticket (taking `registry.enter`/`leave` around every call), builds its `Allocator` with `Allocator.from_raw` over the ticket (no hand-written table: `scripts/check-allocator-tables.sh`), and closes the slot in `Drop`. A test that needs "some explicit allocator" uses `Allocator.global()`, a `FixedBufferAllocator`, or a counting allocator defined in the test file (`tests/explicit-allocators.test.yo`).
- User guide: `docs/en-US/EXPLICIT_ALLOCATORS.md` (and zh-CN). Keep it, `MEMORY_SAFETY.md`'s section and `pack/context.md` in step when the surface changes.

## SomeType

- `SomeType` implements the `Runtime` trait by default.
- Never write functions to resolve `SomeType`, and **never substitute a SomeType within another type**: struct/enum/union are nominal, so substitution breaks type identity. Re-evaluate the type expression in an env where the type parameter is bound to the concrete type.
- **Every `Impl(Trait)` annotation wrapper is a SomeT with the RESERVED name `"Impl"`** (`src/evaluator/builtins/impl-constraint.yo`). Logic that matches or binds SomeTs BY NAME (param↔return substitution, env markers, where-clause bookkeeping) must exclude that name (and nameless dyn wrappers): two wrappers in one signature are unrelated. Missing it types a call as one of its arguments' types (`issues/fixed/generic-impl-async-method-closure-param-return-type-collapse.md`). Do NOT fix it by renaming the SomeT (breaks every `== "Impl"` check), skipping its env binding (std stops checking) or keying env bindings per id (`io.async`/`io.await` share wrapper bindings by name).
- **A function literal (`=>`/`->`) cannot take an `Impl(Fn(...))` PARAMETER** (`_is_unresolved_impl_fn_type`, `src/evaluator/values/anonymous-function.yo`): a literal has one lowered body, so it cannot monomorphize per call site. Take `Dyn(Fn(...))` or write a named `fn`.

## Platform-specific code

Use `platform` and `Platform` from `std/process`:

```yo
{ platform, Platform } :: import("std/process");

AF_INET6 :: cond(
  (platform == Platform.Macos) => i32(30),
  true => i32(10)
);
```

Targets: Linux, macOS and Windows.

## A bare integer literal converts at argument positions, NOT as a receiver

A literal converts to any runtime integer type at argument positions (`xs.push(1)`, `f(0)`), but as the LEFT operand of a binary operator with a runtime operand of a differing type (`(0..n)`, `(3 == n)`, `(1 + n)` for `n : usize`) it can be rejected with a phantom "runtime argument to compile-time parameter" diagnostic (open: `issues/an-integer-literal-on-the-left-of-a-runtime-operand-is-rejected.md`; do not rely on either direction). Put the runtime operand on the left (`(n == 3)`, `(n + 1)`, `usize(0)..n`) and cast both ends of an all-literal runtime range (`i32(0)..i32(5)`).

## Contracts are run-time checks; `--report` says which are proved

`check`, `compile` and `build` call no external solver, and there is no `yo verify` or solver flag (PROOF_KERNEL K0, K-D2, K-D7). With `--report` the three prove the checks they can, each accepted by Yo's own kernel (`src/verifier/prove.yo`, step KR), and print how many; `check --report` lists each one as `proved`, `runs` or `cannot run`, with the reason. A proved check still runs, unless `compile` or `build` has `--proved-checks erase` (step KE; `src/verifier/erasable.yo` decides which may go), and `runs` is never an error. Every clause that can run is asserted at run time in every build: a `requires` on entry, an `ensures` at every return, a loop's `invariant` at its head (on entry and after every turn), a coroutine's `yields`/`completes` at each of its sites. A clause that cannot run is type-checked and counted, and the run prints one report, `contracts: N clause(s) unchecked — nothing checks them at run time, and no command proves them in this release`, then the first five clause ids: a clause that quantifies (`forall`, `exists`), uses `==>`, a std/spec ghost collection (`seq_*`, `seq_of`, `ms_*`, `set_*`, `str_bytes`) or `distinct`, or calls a `logic` function, and every `law`, `lemma` and `decreases`. So a function is specified only by a clause that runs. Until PROOF_KERNEL K4 the Z3 path is CI's oracle only: `tests/internal/verifier*.test.yo` under `YO_TEST_Z3=1` prove `tests/spec`, `std/spec` and `std/collections` in process.

- There is no verification pragma: `pragma(Pragma.Verify);` / `pragma(Pragma.VerifyOrAssert);` is E0402, and `yo fix` deletes the line.
- A `requires`/`ensures`/`decreases`/`assumed()` on an `extern(...)` or `c_include(...)` member is E0947: put the contract on the Yo function that calls it inside `unsafe(...)`.
- **Laws state claims outside the code:** `name :: law(fn(x : T, requires(p), ensures(q)) -> unit);` (a written-out fn type with clauses, no body). A law evaluates to `unit` and is erased in codegen; it is never run, so it is always `unchecked`. A non-`unit` return, no `ensures`, `assumed()`, `decreases(...)` or a named alias in place of the fn type are compile errors; its callee may be imported. Its clauses are the one specification that may call a contracted function; an optional second argument, a proof block `{ lemma(args); }`, is how a law cites a lemma. `docs/en-US/FORMAL_VERIFICATION.md` §Laws.

## A new build builtin

Any use of it in `std/build.yo` (a `::` value or a wrapper body) fails the whole module under the seed (E0401, in `check ./std` and `yo build`). Land the builtin first (build files call `__yo_build_*` directly; a cli-case covers it), park the std wrapper in `plans/backlog/SEED_VERSION_AUTOMATION.md`, add it once `SEED_VERSION` carries the builtin. The repo's own `build.yo` waits for the seed too. **Without waiting for a seed:** a wrapper may call a builtin the seed knows with more arguments. The body of a wrapper that nobody calls is evaluated without a look at the builtin's arguments, so the seed reads the file, and a call fails there. A `comptime_assert` before the builtin makes that failure a sentence (`c_library`, `framework` and `platform_of` in `std/build.yo`).

## API stability: no backward compatibility, in the language or in `std`

Yo is designed to be correct, not compatible (maintainer, restated 2026-12-09; registry row `AGENTS.no-compat-shims`). This replaces the S2 sweep's "`std` changes additively only" rule (`plans/archive/STD_API_AUDIT.md` §1, §5–§6).

- **A rename or removal lands in one change**, in the language or in `std`: the new spelling and the old one's deletion are in the same PR, with every caller in the tree rewritten. There is no deprecation window, no `# Deprecated` doc section kept working, no alias and no shim.
- **The only gate is the seed** (`plans/backlog/SEED_VERSION_AUTOMATION.md`): `std`, `src/` and `build.yo` are compiled by `SEED_VERSION`, so a change the seed cannot compile is split into a compiler change and, once the seed carries it, the tree's change.
- **The change carries a `yo fix` migration where the rewrite is mechanical**, with a cli-case, so a program outside the tree moves in one command.
- **v0.3.0 does not end this.** There is no v0.4.x to hold a break for (`plans/verdicts/VERDICTS-128-the-0-3-x-series.md`): a change that rejects or changes the meaning of a program v0.3.0 accepts lands in a 0.3.x release with a `decided` row in `plans/DECISIONS.tsv`, the migration above (or, where the rewrite is not mechanical, a coded diagnostic that names the repair), the pack, both manuals and `yo explain` in the same PR, and a bullet under `### Breaking changes` in the release notes. The fix of an S1 needs only the bullet. An addition to the surface answers the three admission questions in `plans/ROADMAP.md` ("Changing the surface in 0.3.x").
- A module's `//! ## Stability` section is a `yo doc` label for how settled the module is (HTML badge, `"stability"` in JSON, a note in Markdown), not a compatibility promise.
- Dead surface is deleted: an export with no consumer and no test goes, and is not kept "for stability" (C34).

## Compile-time only functions must use `comptime` return types

A function that only runs at compile time (build-system functions, a type computed from a type's shape) wraps its return type in `comptime(...)`; otherwise the evaluator treats it as a runtime function. Parameters are `comptime(name) : T`; returns are `-> comptime(Step)`, `-> comptime(unit)`, `-> comptime(str)`.

```yo
// WRONG — unit return without comptime means runtime:
register_module :: (fn(comptime(config) : ModuleConfig) -> unit)({
  __yo_build_module(config.name);
});

// CORRECT — comptime(unit) signals compile-time only:
register_module :: (fn(comptime(config) : ModuleConfig) -> comptime(unit))({
  __yo_build_module(config.name);
});
```

## Capabilities and handlers

A function leaves only through its own `return` (`try` is one), so its `ensures` covers every value a caller receives (`docs/en-US/CAPABILITIES.md`, "One kind of exit"). `ctl` and `unwind` were deleted (ERRORS_AS_VALUES E-5) and are ordinary unbound names. The design record is `plans/backlog/LEXICAL_HANDLERS.md`; the manual is `docs/en-US/CAPABILITIES.md`, "Handlers".

- A capability is an **explicit parameter**: `io : Io`, an `Allocator` argument, a `Result` result for failure. `yo effects` lists them per exported function, method and trait member: `io`, `alloc`, `handler` (a trait-bounded or `Dyn` value whose code the caller supplies) and `duck` for a parameter, wherever in its type; `suspends`, `lazy` and `fallible` for a result.
- **Tier 1, a handler that answers.** A handler is a value of a type that implements a trait, passed as a parameter (`out : &mut H` with `where(H <: Emit)`, `Impl(Emit)` or `Dyn(Emit)`). An operation is a method call that returns to its call site; one that cannot answer returns a `Result` that the caller passes on with `try`. A closure is the one-operation handler (`f : &mut Impl(FnMut(...))`), a record of function values (`Callbacks :: struct(report : (fn(code : i32) -> unit))`) the stateless form. A function literal written with `->` cannot capture runtime locals (E_FN_DEFINITION_CAPTURES); use a closure (`=>`) and an `Impl(Fn(...))` parameter.
- **Tier 2, a handler that suspends.** A function cannot suspend its caller, so a computation that asks and is answered later is a `coro` body: `yield(request)` hands the request out and evaluates to the answer, and the code that holds the coroutine is the handler, answering with `c.resume(answer)`. The continuation is the coroutine value (move-only, so one-shot). Only the body's own text suspends (a helper's `yield` is E0941), and the body does not `io.await` (E0945): the driver awaits between two resumes. A coroutine is not an effect handler: nothing is looked up from a callee, and a resume returns to the statement after the call. `docs/en-US/GENERATORS.md` is the manual; `accepts`, `yields` and `completes` in the `ensures` of the function that returns the coroutine run as asserts and are proved (CV-1b) when the command proves the module.
- **Verification.** A call through a handler is a trait call, proved from the trait's contract (`requires`, `ensures`), once, for a bounded type variable, `Impl(Tr)` and `&Dyn(Tr)` alike; each `impl` is proved against the same contract in its own tasks. A member written as a function literal with no clause inherits the trait's and asserts it at run time; any other function bound to a member that states a promise (`ensures`, or a per-step clause) and states none itself is E0633. A clause on a plain function type (a parameter, a field, an alias, `Fn(...)`) is E0947: nothing would check it. A trait whose contract speaks about the state behind `self` names it through an observer (a `self : &Self` member, no clause, a result, read by a clause of the same trait), whose implementations have a `logic` function's form (E0637). `docs/en-US/FORMAL_VERIFICATION.md`: "Trait contracts", "Observers", "Generic functions".

## Futures, `io.async` and `io.await`

- `Future(T)` or `Future(T, p)`: a future has no effect row (ERRORS_AS_VALUES E-6c); the optional second argument is an origin (a place, a tuple of places or `origin(...)`), and a type there is an error. A function using `io : Io` that runs an async body returns `Impl(Future(T))`, or `Impl(Future(Result(T, E)))` when the body fails. A raw `IoFuture` is a `Future(i32)`.
- `io.async` takes one closure typed `Impl(FnOnce(io : Io) -> T)` and returns `Impl(Future(T))` (`std/prelude.yo`). The closure takes exactly ONE parameter, `(io : Io) =>`; anything else the body needs is captured (`{ n, &mut c }(io : Io) => …`). The body must NOT capture `io` from the enclosing scope. A fallible body returns a `Result` and reads a fallible future with `try(io.await(f))`.
- `io.await(future)` awaits a `Future(T)` and `io.spawn(future)` starts one; either gives the task its receiver, the `Io` the body's parameter receives (the prelude's builtins take it as their last parameter, `__yo_io_await(fut, io)`). `io.await(f, e)` is the ordinary argument-count error (E0603), counting the receiver. Low-level IO futures (`IO_*`, e.g. `IO_dir.mkdir`) take the `Io` last and are awaited where they are made: `io.await(IO_dir.mkdir(fd, path, mode, io))`.
- Return `io.async(...)` directly as the last expression, or through a local that a later statement returns (or that is the body tail); both infer the closure's bare-variant tail from the function's result type (`issues/fixed/io-async-variant-inference-passes-check-but-fails-compile.md`):

```yo
// CORRECT — return io.async directly:
my_fn :: (fn(io : Io) -> Impl(Future(Result(i32, String))))(
  io.async((io : Io) => {
    zero := i32(0);
    .Ok(i32(42) + zero)
  })
);

// CORRECT — through an intermediate local that is returned (or is the tail):
my_fn :: (fn(io : Io) -> Impl(Future(Result(i32, String))))({
  task := io.async((io : Io) => {
    zero := i32(0);
    .Ok(i32(42) + zero)
  });
  return(task);
});

// WRONG — two parameters; WRONG — the body captures the enclosing `io`:
// io.async((io, raise) => { ... });
// io.async((e : Io) => { io.await(future); });

// CORRECT — all effects through the one parameter; `try` passes an IoError on:
my_fn :: (fn(path : Path, io : Io) -> Impl(Future(Result(unit, IoError))))(
  io.async((io : Io) => {
    try(io.await(create_dir_all(path, io)));
    .Ok(())
  })
);
```

## Async iteration: the `Stream` trait (`std/async/stream.yo`)

The async analogue of `Iterator` (`plans/reference/ASYNC_ITERATION_STREAM.md`):

```yo
Stream :: trait(
  Item : Type,
  next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item))))
);
```

- **A stream's future runs under an `Io`.** A fallible stream puts the failure IN the item (`Item = Result(T, E)`, e.g. `TcpListener.incoming`'s `Result(TcpStream, IoError)`), so one bad item does not end the sequence.
- `next`'s future borrows the source, so it is awaited where it is made.
- **`.None` is terminal and stays terminal.** Every combinator preserves it.
- **The associated type is named `Item`.** The assoc-type registry is keyed by (type id, label) with no trait discrimination, so a type implementing both `Stream` and `Iterator` must give them the SAME `Item` (`FromIterator` uses `Elem` to dodge this).
- The loop is written out: `mut(s) := stream;` then `while(true, …)` around `n := io.await(s.next(io));` and `match(n, .Some(x) => body, .None => { break; })`, so `break`/`continue`/`return` work. There is deliberately no named loop form: **a suspension point is an `io.await` written in the `io.async` body; an `io.await` inside a function the task calls blocks instead of suspending.** A name that hides the await hides the suspension point. For the same reason an `Iterator.next` that awaits, driven by a plain `for` inside a task, compiles silently and serialises or deadlocks.

## JoinHandle(T): spawned task handle

`JoinHandle(T)` is the prelude struct `io.spawn` returns; it OWNS one reference to the spawned task's future.

```yo
handle := io.spawn(task); // → JoinHandle(T); the receiver `io` is the task's `Io`
result := handle.await(); // → Option(T), blocking: main / plain fns only; runs on the Io the task was started under
result := io.await(handle.join(io)); // → Option(T), suspending: the form inside a task (std/async)
handle.state();
handle.is_finished();
handle.abort();
```

- **A future is move-only** (`plans/archive/VALUES_BY_DEFAULT.md` §3.13 A1): `io.await(f)` and `io.spawn(f)` consume `f`. A second await, or an await after a spawn, is E0901; a result several tasks need is joined once and shared (`Rc(T)`, a channel). An `io.async` body that awaits a CAPTURED future moves it in with a capture list (`io.async({ f }(io : Io) => io.await(f))`; an implicit capture is E0913), and a function that awaits or captures a future parameter takes it `sink(f) : Impl(Future(T))`.
- `io.spawn(task)` copies the receiver, the task's `Io`, into the cold future, runs the task INLINE up to its first suspension point (spawn is not itself one), and returns the handle.
- **A future may borrow, and is then second-class** (§3.13 A2). An `io.async` body with a borrow in its capture list (`{ &x }`, `{ &mut x }`) makes a future that is awaited where it is made (`io.await(bump(&mut c, io))`).
  - It may be returned only when every borrow is rooted at the returning function's own `&`/`&mut` parameters. Binding it to a local, storing or spawning it is E0909.
  - Also E0909: lending it a place through an `Rc`/`Arc` deref (pass the handle, `h : &Rc(S)`, and read `h.*.f` inside), or a place rooted in a `mut(G)` / `thread_local(mut(x))` binding (another task can reassign it during the await; lend a local copy). Unmarked globals and `::` constants are fine. The `Rc` rule is checked at the call that makes the future, so arms and block tails do not hide it, and it covers index places (`&mut xs(i)`).
  - A function that returns a future takes its `&T` parameters by POINTER, so the future holds the caller's place, however it reaches it (`{ p }`, a name in the body, `Option(&T)`, a holder, another future), and the caller keeps that place while the future lives (E0911, E0912). In any other function a `&T` parameter reaches C by value, and an `io.async` body there keeps its own copy of it (`__yo_lent_<label>`). `{ q : &p.f }` on a `&` parameter is an error in an `io.async` capture list.
  - A call through a function value is assumed to borrow every place it lends; a match-arm binding and `_ := ...` are bindings. With a borrowing future, `io.await`'s receiver must be a place (`io`, `self.io`; E0910), and a later argument of the call that makes it may not move, assign or `&mut`-lend (also as a `&mut self` receiver) a place an earlier argument lends (E0910). `dyn(v)` is E0909 when a vtable method of `v` returns a borrowing future.
- `handle.await()` returns `.Some(result)` on completion, `.None` when the task was aborted (`handle.abort()`): the wait runs on the `Io` the task was started under (the receiver of its `io.spawn`), and a terminal task is read without a call. **A `JoinHandle` is move-only (§3.13 A3): awaiting or `join` CONSUMES it** (a second is E0901); `state()`, `is_finished()`, `abort()` and `as_ptr()` borrow it.
  - `handle.await()` is a BLOCKING wait in every context; inside an `io.async` body it nests the event loop (`YO_ASYNC_STRICT=1` panics there). Inside a task use `io.await(handle.join(io))`; a body that joins a captured handle moves it in (`io.async({ h }(io : Io) => io.await(h.join(io)))`).
  - The `std/async` combinators (`join_all`, `race`, `race_first`, `any`, `any_first`, `timeout`) are futures of the same kind and take their handles BY VALUE: `io.await(join_all(handles, io))` in `main` and in a task alike. `join_all`/`race_first`/`any_first` drain the list and `timeout` consumes its handle; `race`/`any` hand the list back (`(w, rest) := io.await(race(handles, io))`) so the losers can still be aborted. Walk a handle list by borrowing in place (`hs(i).abort()`), own one with `pop()`/`remove(i)`; `get(i)` lends one (`Option(&T)`).
- Dropping the handle without awaiting DETACHES the task (it keeps running and frees itself), which makes a fire-and-forget `io.spawn(task);` correct. Abort-on-drop is deliberately NOT the semantics.
- `JoinHandle(T)` and `Io` are `!Send` and `!Sync` (the task lives on the spawner's loop thread).
- Definition: `JoinHandle :: (fn(comptime(T) : Type) -> comptime(Type))(struct(__future : *T));` the `*T` field makes `T` appear in the fields, so the type synthesizer can extract `T` during generic impl matching.

## Trait impls are visible only through the caller's imports

Method resolution (`get_visible_type_trait_methods_by_name`, `src/evaluator/values/type-trait-methods.yo`; the generic-impl fallback in `values/impl.yo`) sees an `impl` only if its registering module is in the current module's transitive import closure, or is the prelude. A module that calls integer/`str` `to_string` therefore imports `std/fmt`. The closure comes from import edges recorded from each module's SOURCE at load time (`_record_static_import_edges`, `src/module-manager.yo`), so it does not depend on evaluation order. `YO_VISIBILITY_REPORT=1` enumerates would-be misses instead of rejecting them, to find missing imports before they fail a batch.

A trait impl stands in a module that declares the trait, the type, or a type argument of either (E0643, `_throw_if_in_a_third_module`, `src/evaluator/values/impl.yo`; `plans/reference/TRAIT_COHERENCE.md`, "Where an impl stands"), so whoever can ask about it sees it. Only methods without a trait still depend on the caller's imports. In `src/`, when neither module can hold the impl, give it a type of your own (`ContextNames`, `src/codegen/yir/context.yo`).

## Traits with associated types

Traits use `trait(...)` with associated types as labeled `Type` fields:

```yo
Iterator :: trait(
  Item : Type,
  next : (fn(self : &mut Self) -> Option(Self.Item))
);

// impl — provide concrete values for all fields
impl(
  Counter,
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(Self.Item))(
      cond(
        (self._current >= self._max) => .None,
        true => {
          val := self._current;
          self._current = (self._current + i32(1));
          .Some(val)
        }
      )
    )
  )
);

// Where clause — use `:=` to constrain associated types (not `:`)
IntoIterator :: trait(
  Item : Type,
  IntoIter : Type,
  into_iter : (fn(self : Self) -> Self.IntoIter),
  where(Self.IntoIter <: Iterator(Item :: Self.Item))
);
```

- **`:` in an impl** creates a TraitValue (provides all fields); **`:=` in a where clause** creates a specialized TraitType (constrains associated types only).
- Wrap `fn` types in parentheses inside trait fields: `next : (fn(...) -> T)`.

## Trait method disambiguation with where-clause constraints

A method called on a value whose type is a type parameter is one of the methods its bounds supply (Rust's rule): `where(T <: T1)` makes `self.m()` dispatch to `T1`'s, even when the type a call binds `T` to has an inherent `m` or another trait's `m`, and `(T <: T2).m(self)` selects `T2`'s explicitly (syntax and examples: yo-syntax "Trait method dispatch"). A receiver whose type the body names keeps inherent-first. Implementation:

- The generic body is checked with `T` abstract (a SomeType): `get_receiver_methods_by_name_from_env` (`src/env.yo`) finds `m` through the SomeType's bounds and where-clause constraints, and `_find_receiver_method_of` (`src/evaluator/calls/function.yo`) records the traits it came from at the call site (`g_bound_method_sites`, keyed by the method name's `module:row:col`, which every specialization's clone of the body shares).
- A specialization evaluates that clone with `T` bound concrete, so the receiver's type is the concrete type. At a recorded site the lookup is `get_receiver_methods_of_bounds_from_env`: the candidates are the receiver's methods of the recorded traits; its inherent methods are not candidates (`issues/fixed/2026-12-03-a-generic-impl-body-calls-the-specializations-inherent-method-instead-of-the-bound-traits.md`).
- Where-clause constraints are applied BEFORE argument binding, so the SomeType has its trait constraints during method lookup. Between same-signature methods of several traits, the specialization's where-clause trait ids (`active_where_trait_ids`) pick in `_select_matching_overload`.
- Concrete FunctionValues are resolved from trait impls for static dispatch in codegen (no vtable).

## No overloading; comptime variants are named

- Yo does **not** support function overloading (`plans/reference/FUNCTION_OVERLOADING_POLICY.md`): an exported `Call` holding a tuple of two or more candidates is rejected everywhere except `std/prelude.yo`, whose runtime/comptime operator modules (`Call :: (neg, comptime_neg)`) are the only sanctioned overload sets (`is_overload_set_capable_file`, `src/evaluator/memory-safety.yo`; gated at the export choke point in `src/evaluator/values/anonymous-module.yo`). A single-function `Call` (a callable module) is allowed.
- Comptime variants get a `comptime_` prefix (`comptime_unwrap` beside `unwrap`). For comptime methods on generic types (`Option(T)`, `Result(T, E)`) use a separate `impl` with `where(Self <: Comptime)`.
- **Duplicate inherent method names are rejected**: a second same-name INHERENT impl for a type errors with `Method "X" is already defined for this type` (`src/evaluator/values/impl.yo`, keyed on the defining site so loader re-evaluation and per-instantiation re-registration stay legal). Trait-provided methods may share a name. This keeps `Type.method_name` extraction unambiguous; it works on enums too (`Option(i32).unwrap` is a callable function value).

## Operator traits use associated type Output

All operator traits (Add, Sub, Mul, Div, Rem, BitAnd, BitOr, BitXor, Shl, Shr, Exponentiation, Neg, BitNot) declare `Output` as an **associated type**, not a parameter, as `Index` does. Binary traits take `Rhs` as a type parameter. Operands are BY VALUE, as in Rust's `Add::add(self, rhs)`; only `Eq`, `Ord`, `ComptimeEq` and `ComptimeOrd` borrow (`lhs : &Self, rhs : &Rhs`). An impl writes exactly the trait's modes and provides `Output` explicitly. Unary traits (Neg, BitNot) are parameterless; comptime variants add `where(Self <: Comptime), where(Self.Output <: Comptime)`.

```yo
Add :: (fn(comptime(Rhs) : Type) -> comptime(Trait))(
  trait(
    Output : Type,
    (+) : (fn(lhs : Self, rhs : Rhs) -> Self.Output)
  )
);

impl(
  i32,
  Add(i32)(
    Output : i32,
    (+) : ((lhs, rhs) -> __yo_op_add(lhs, rhs))
  )
);

ComptimeAdd :: (fn(comptime(Rhs) : Type, where(Rhs <: Comptime)) -> comptime(Trait))(
  trait(
    Output : Type,
    (+) : (fn(comptime(lhs) : Self, comptime(rhs) : Rhs) -> comptime(Self.Output)),
    where(Self <: Comptime),
    where(Self.Output <: Comptime)
  )
);
```

## Higher-Kinded Types (HKT)

Yo supports HKT with **comptime function types as kinds**: type constructors like `Option` and `Result` are first-class comptime functions. Partial application (`Result(_, i32)` is a `Type → Type`) works on any comptime function: yo-syntax "Partial application with `_`".

```yo
// F is a type constructor (kind: Type → Type)
identity :: (fn(generic(F : (fn(comptime(T) : Type) -> comptime(Type)), A : Type), x : F(A)) -> F(A))(x);

// An HKT trait
Functor :: (fn(comptime(F) : (fn(comptime(T) : Type) -> comptime(Type))) -> comptime(Type))(
  trait(
    map : (fn(generic(A : Type, B : Type), self : F(A), f : Impl(Fn(a : A) -> B)) -> F(B))
  )
);

// Constrain a type-constructor application with where(F(A) <: Trait(F))
do_map :: (
  fn(
    generic(F : (fn(comptime(T) : Type) -> comptime(Type)), A : Type, B : Type),
    container : F(A),
    f : Impl(Fn(a : A) -> B),
    where(F(A) <: Functor(F))
  ) -> F(B)
)(
  container.map(generic(A, B), f)
);
```

`TypeApplication` (`F(A)`) is compile-time only: fully resolved during specialization, it must never reach codegen.

## Option and Result combinators

`Option(T)` and `Result(T, E)` provide Rust's combinators with Rust's item shapes: each consumes its receiver; the callback is taken by value, `f : Impl(FnOnce(...))`, so it may move a capture out and may hold references (a reference-holding closure fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot; only a slot carrying `Escapable` or `Send` rejects it, E0909); a named closure is passed bare (`opt.map(g)`); the generic parameter is inferred, and `a => expr` lambdas infer their parameter types.

- **Option**: `map`, `and_then`, `filter`, `or_else`, `flatten`, `map_or`, `map_or_else`, `ok_or`, `ok_or_else`, `and`, `or`, `unwrap_or_else`, `is_some_and`, `is_none_or`, `xor`, `inspect`, `zip` (a `Tuple`), `as_ref`, `as_mut`, `insert` and `get_or_insert_with` (a `&mut` place into the option)
- **Result**: `map`, `map_err`, `and_then`, `or_else`, `and`, `or`, `ok`, `err`, `map_or`, `map_or_else`, `unwrap_or_else`, `inspect`, `inspect_err`, `is_ok_and`, `is_err_and`
- The closure gets the payload by value (`a : T`); `filter`, `inspect` and `inspect_err` lend it (`a : &T`). The borrowing form is `opt.as_ref().map(a => …)`, where `a : &T`; `Option(&T).cloned()` / `copied()` give back an owned `Option(T)`.
- `Iterator` does the same per item: `map`, `for_each`, `fold` (accumulator and item), `any`, `all`, `position`, `filter_map`, `find_map`, `flat_map` and `reduce` take the item by value; `filter`, `find`, `take_while`, `skip_while`, `min_by_key`, `max_by_key` and `partition` lend it. The consumers take `f : F` by value, so a named closure is passed bare and one used again as `{ &mut g }(v) => g.*(v)`. `step_by`, `flatten` (items are `IntoIterator`s, so collections: the blanket `into_iter` is a method, not an impl, `issues/blanket-into-iter-is-not-an-intoiterator-impl.md`) and `product` (`A <: (Mul(A), One)`, as `sum` seeds from `Default`) are Rust's. Over a borrowed walk (`(&xs).into_iter()`) the item is `&T`, so `map(x => (x.* * 2))` is Rust's `|x| *x * 2`. `enumerate` and `zip` yield `Tuple(A, B)` (`p.0`, `p.1`).
- `From.from(value : Source)`, `Into.into(self : Self, T)`, `TryFrom`/`TryInto` and `FromIterator.from_iter_add(acc, item : Self.Elem)` take their input by value.

```yo
(x : Option(i32)) = .Some(i32(5));
result := x.map(a => (a * i32(2))); // .Some(i32(10))
chained := x.and_then(
  a =>
    cond((a > i32(0)) => Option(i32).Some(a * i32(2)), true => Option(i32).None)
);
```

## Generalized Algebraic Data Types (GADTs)

An enum variant may declare the instantiation it produces with `-> recur(...)` (syntax: yo-syntax "GADT variants"; design: `plans/reference/GADTS.md`, `docs/en-US/ADVANCED_TYPES.md`).

- Without the annotation a variant produces the unconstrained type parameters (regular enum behavior); annotated and unannotated variants mix.
- Match refines the type parameter per arm: in `match(v, .IntVal(i) => i, .BoolVal(b) => b)` each arm sees `T` as the variant's declared type.
- Exhaustiveness excludes variants the scrutinee's type cannot hold (`BoolVal` when matching `Value(i32)`).
- The runtime representation is identical to a regular enum; all GADT logic is erased at compile time.

## std error handling: two styles

When you add or change a fallible std API, pick one of these two; if neither fits, that is a design discussion.

| Situation | Style |
| --- | --- |
| a failure, on any path: I/O (fs, net, http, process), parsing, decoding, conversion | **`Result(T, TypedError)`**; async: `Impl(Future(Result(T, E)))` |
| lookups where absence is not an error | **`Option(T)`**; a collection getter lends, **`Option(&T)`** (`get`, `first`, `last`, `front`, `back`, `peek`; `.copied()`/`.cloned()` own it) |

The error type is a real enum where one covers the function (`IoError` for files, processes, sockets and the `Read`/`Write` traits), `AnyError` where failures come from several sources. `ctl`, `unwind`, `Exception` and `ResumableException` were deleted in ERRORS_AS_VALUES E-5 (`plans/reference/ERRORS_AS_VALUES.md`).

`try(expr)` propagates a `Result`'s `.Err` (through `From` when the error types differ) or an `Option`'s `.None` with an ordinary `return(...)` (`src/evaluator/builtins/try.yo`; E0934, E0935). A function that combines failures returns a declared enum with a `From` for each source; Yo has no `A | B` on types (E0642), and the two codes print the enum to declare (`src/evaluator/error-enum.yo`). In an `io.async` body, `try(io.await(f))`.

Rules that follow from it:

- **`Result(_, String)` is banned.** An error type is a real enum implementing `Error()`: a string error cannot be matched on, downcast or wrapped. The `Error()` marker is enforced: `dyn(Box.new(x))` checks that `x`'s type implements every required trait of the target `Dyn`, so `dyn(Box.new(e))` on an error enum without `impl(E, Error())` is a compile error at the `dyn(...)` token. `AnyError` is `Box(Dyn(Error, Clone))` (`std/error.yo`), so the type must be `Clone` too (`derive(E, Clone)`; the `Clone` bound is an interim, not a decision). An error moves BY VALUE: the arm that matches `.Err(e)` owns it, keeps it by moving it (`return(.Err(e))`, `xs.push(e)`) and lends it with `&e` to a read-only helper.
- **An error enum writes its `Display` impl and `Error()`** (`Error` is not derivable; `derive` covers seven traits). The `Display` body is one `match` over `self` with a message per variant; each arm binds the payload positionally, so the message names the fields it uses. This is how std's error enums are written:

  ```yo
  JsonError :: enum(UnexpectedChar(pos : usize), UnexpectedEnd, Other(msg : String));
  impl(
    JsonError,
    Display(
      fmt : (
        (self, f) -> f.write(
          &match(
            self,
            .UnexpectedChar(pos) => `unexpected character at position ${pos}`,
            .UnexpectedEnd => `unexpected end of input`,
            .Other(msg) => `JSON error: ${msg}`
          )
        )
      )
    ),
    Error()
  );
  ```

  A new variant is a non-exhaustive match (E0607) and a new payload field a wrong-shape pattern (E0626), so the messages cannot drift from the enum. Needs `{ Display } :: import("std/fmt")` and `{ Error } :: import("std/error")`. `Error` carries `where(Self <: Display)`.
- **Never drop the payload on failure.** `Channel.send` returning `Result(unit, unit)` discarded the value the caller still owned; return it.
- A constructor that cannot fail should not be fallible: no `Result` "for symmetry".
- Absence and failure are different: do not model a missing key as an error, or an I/O failure as `None`.

## std naming conventions

Decided in `plans/archive/STD_API_AUDIT.md` D2: one name per concept across the tree. A new module that invents a synonym is a review defect.

| Concept | Blessed name | Do not use |
| --- | --- | --- |
| element count | `len()`, plus `is_empty()` on EVERY container | a public `size` field |
| map insert | `insert(k, v) -> Option(V)` (returns the old value) | `set` |
| set insert | `insert(v) -> bool` | `add` |
| sequence append | `push` / `push_front` / `push_back` | — |
| membership | `contains` (sequence/set), `contains_key` (map) | — |
| substring position | `find` / `rfind` on `String` (`index_of` is a list's element position) | `index_of` on a string |
| joining strings | `items.join(sep)`, `items.concat()` on `ArrayList(String)` and `[String]` | `sep.join(&items)` |
| comparison callback | `sort_by((a, b) => a.cmp(b))`, an `Ordering` | a `less` predicate |
| owning iterator | `into_iter()`, `into_keys()`, `into_values()` (type `XIntoIter`) | — |
| lending iterator | `iter()` / `iter_mut()`, `keys()` / `values()` / `values_mut()` (types `XIter`, `XIterMut`) | `keys_cloned`-style list snapshots (`m.keys().cloned().collect(ArrayList(K))`) |
| raw pointer iterator (unsafe code) | `iter_raw()` (type `XRawIter`) | `iter_ptr` |
| map entry | `Tuple(K, V)` (`.0`, `.1`) | a `MapEntry`-style struct |
| accessors | a bare noun | a `get_` prefix |
| byte codecs | `encode` / `decode` | `to_ascii` / `to_unicode` |
| text formats | `parse` / `stringify` | `decode_html`-style verb-first names |
| conversion | `from_` / `to_` / `into_`, with Rust's discipline (`into_` consumes) | two spellings of one conversion (`to_cstr` vs `to_c_str`) |
| comptime twins | `Comptime` prefix on the trait, `comptime_` prefix on the method | an infix `_comptime_` |

- **Divergences from Rust's std that stay** (`plans/backlog/STD_RUST_ALIGNMENT.md` §4; the pack prints the same list). Do not "fix" one toward Rust; a new module follows the Yo column.

| Rust | Yo | Reason |
| --- | --- | --- |
| `Vec<T>`, `vec![..]` | `ArrayList(T)`, `ArrayList(T).from([..])` | maintainer's decision: in mathematics a vector has a fixed size and this type grows; no std name says `Vec` |
| `VecDeque`, `BinaryHeap` | `Deque`, `PriorityQueue` | the abstract type's name, not one implementation's (`OrderedMap`, `StringBuilder`, `WaitGroup`, `Semaphore` have no Rust std counterpart) |
| `char` | `rune` | `char` is C's 8-bit type and FFI needs it |
| `Path` + `PathBuf`, `AsRef<Path>` | one owned `Path`; a path parameter is `generic(P : ?Sized), path : &P, where(P <: ToPath)` (`to_path() -> Path`), a one-expression facade over a worker taking the owned `Path` | no unsized path view, so the conversion allocates and is named `to_`; the facade keeps the generic body to one expression no std gate leaves unchecked (VERDICTS-102) |
| `PartialEq`/`Eq`, `PartialOrd`/`Ord` | `Eq(T)`, `Ord(T)` | floats carry a total `cmp`; no split. Code that needs a total order calls `cmp`; the operators are partial on floats |
| `Not` | `LogicalNot`/`BitNot` | two operators where Rust has one; `!` is `LogicalNot`, on `bool` only (`x == 0` tests a number), `~` is `BitNot` |
| `collect::<T>()`, `parse::<T>()`, `into()` | `collect(T)`, `parse(T)`, `into(T)` | the type is an argument: Yo does not infer from the result type |
| `lock()`, `borrow()`/`borrow_mut()` | `with_lock(v => ..)`, `with_read`/`with_write`, `with`/`with_mut` | closure-scoped access; a guard cannot have `g.*` outside the prelude (E0622); no poisoning |
| `Cell<T>` | `Cell(T)` (`std/sync/cell`, `T <: Copy`): `get`, `set`, `replace`, `take` | copy in, copy out: nothing is lent, so there is no mark and no panic; `!Sync` |
| `io::Result<T>`, blocking calls, `thread::spawn`, `JoinHandle<T>` | `Result(T, IoError)`, `io : Io`, `-> Impl(Future(Result(T, IoError)))`, `Thread(T).spawn((io : Io) => ..)`, `join() -> T` | effects and the `Io` interface |
| `sync::Weak`, `atomic::Ordering` | `ArcWeak`, `MemoryOrder` | one flat prelude namespace: `Weak` and `Ordering` are taken |
| `Duration` over `u64`/`u128` | `Duration` over `i64`; `as_millis() -> i64` | no 128-bit integers; a negative span is representable |
| serde's `from_str`/`to_string` | `json`/`toml` `parse`/`stringify` | one verb pair for every text format |
| `num_bigint::BigUint` (a crate) | `BigNat` (`std/big-nat`) | the domain's name: no sign, no width; `BigInt` stays free for a signed type |
| `unwrap`/`expect` everywhere | each takes a `requires` the caller keeps | safe mode |

  The compiler keeps the unresolved-name half of this table in `rust_std_name_hint` (`src/diagnostics.yo`: E0401 prints the Yo name and its import) and the float-method import help in `float_method_import_hint` (E0610 on `f32`/`f64`); a divergence added here that a model will write by its Rust name gets a row in that function.
- A rename sweep also rewrites the `test("<Type>.<method> …")` name strings (and comments) that spell the renamed method: `--test-name-pattern` matches them, so a stale name hides the test (`issues/fixed/collection-test-names-still-use-pre-rename-method-spellings.md`).
- **`sys/` is plumbing, `std/*` is the product.** Every user-relevant syscall gets a typed wrapper, and an underscore-private name never appears in an `export(...)` list. For struct fields and impl methods the `_` prefix is the visibility rule the compiler enforces (E0405, `plans/reference/MEMBER_VISIBILITY.md`): private to the declaring module and its same-directory siblings. A `_` member another directory needs is an API gap to close with a public method.
- **Traits are the API.** An inherent method that duplicates a trait method becomes a trait impl, so generic code can dispatch on it. Types that should compose get `Eq` / `Ord` / `Hash` / `Clone` / `Display`.
- **Hashing is Rust-shaped** (`plans/reference/HASHER_REDESIGN.md`). `Hash.hash(self : &Self, hasher : &mut H)` FEEDS bytes; a `Hasher` (`std/hash.yo`: `SipHasher13` = `DefaultHasher`, `Fnv1aHasher`) turns them into the `u64`. Never write a `-> u64` hash method or fold hashes with `* 31`; an impl calls `hasher.write_*` per field (or `derive(T, Hash)`), variable-length data writes a terminator/length, and `hash_one(&v)` is the one-value helper. Maps use FIXED default keys so emitted C and printed maps are reproducible (the fixpoint compares C byte for byte); `HashMap.with_keys` is the per-instance opt-in.

## UTF-8 lives in exactly one module

`std/encoding/utf8.yo` is the only place in the tree that knows how UTF-8 is laid out. Do not add another copy of the bit twiddling.

| you need | call |
| --- | --- |
| decode a rune at a byte offset, strictly | `decode(bytes, i) -> Result(Decoded, Utf8Error)` |
| decode without ever failing (a scanner over untrusted bytes) | `decode_lossy(bytes, i) -> Decoded` — U+FFFD, width ≥ 1 |
| decode from a buffer that is not an `ArrayList(u8)` | `decode_parts(b0, b1, b2, b3, available, index)` — fetch the bytes yourself, no allocation |
| encode a `rune` | `encode_into(r, out)` / `encode(r)` |
| encode a raw `u32` from a decoder (`\uXXXX`, a UTF-16 unit, `towlower`) | `encode_lossy_into(code, out)` — substitutes U+FFFD, so you cannot emit CESU-8 |
| advance a rune-walking loop | `step_len(b)` — never `cond((b < 0x80) => 1, (b < 0xE0) => 2, …)` |
| test a rune boundary | `is_boundary(b)` / `is_continuation(b)` |
| check a whole buffer or a sub-range | `validate(bytes)` / `validate_range(bytes, from, to)` |

- **It stays below `std/error` and `std/fmt`**: it imports only `std/string/rune` and `std/collections/array-list`, because `std/string/string.yo` consumes it and `std/error`/`std/fmt` import `std/string`. So `Utf8Error` has inherent `message()`/`index()` instead of `Display`/`Error()` impls (as `AllocError` has none); a module that wants a throwable UTF-8 error wraps it (`StringError.InvalidUtf8(cause : Utf8Error)`).
- **`String.from_bytes` does not validate**: it is the unchecked constructor. Use `String.from_utf8` for bytes of unknown provenance (a file, a socket, a subprocess, a decoded payload); `from_bytes` only when the bytes demonstrably are UTF-8. `String.from_cstr` does not validate either, deliberately.

## Standard library module organization (`std/`)

- **A module on `std/assert`'s own import path cannot import it.** `std/assert` imports `std/string`, so
  `std/string/string.yo` (and anything else `std/assert` reaches) panics with the `__yo_panic` builtin.
- **`dir/index.yo`** only when a directory holds a single public module whose name would duplicate the directory's (`dir/dir.yo`): users write `import("std/url")`, not `import("std/url/url")`. Examples: `std/url`, `std/regex`.
- **A flat `.yo` file** for a module with one file and no planned submodules (`std/env.yo`, `std/log.yo`, `std/glob.yo`), not a directory holding only an `index.yo`. Use a directory once the module has companion files (helpers, platform splits, sub-APIs).
- **A directory of distinct submodules** (`std/net`, `std/fs`, `std/sync`, `std/time`, `std/collections`) gets a **re-export-only `index.yo`**, so a model's first line `{ HashMap } :: import("std/collections")` resolves, and `import("std/collections/hash-map")` stays the same name. The barrel defines nothing: each module is imported under a `_`-prefixed name and spread into one `export(...(_hash_map), …)` (the shape of `std/string/index.yo` and `std/process/index.yo`); a new module of the directory is added to it, and its `tests/std-barrels.test.yo` row pins the names. A directory that is not in that list (`std/crypto`, `std/encoding`, `std/cli`, `std/testing`) has none: users import each module (`import("std/crypto/random")`). A barrel is never a place for new code.
- **A primary file plus companions** gets an `index.yo` that re-exports them all:

```yo
// std/http/index.yo: http.yo (types) + client.yo + server.yo + proxy.yo's one public type
_http :: import("./http.yo");
_client :: import("./client.yo");
_server :: import("./server.yo");
{ ProxyConfig } :: import("./proxy.yo");
export(...(_http), ...(_client), ...(_server), ProxyConfig);

// Users write:
{ HttpRequest, fetch } :: import("std/http");
```

## Index trait (unified indexing)

All container indexing goes through traits with an associated `Output`:

- `Index(Idx)`: `index(self : &Self, idx : Idx) -> &Self.Output`. `IndexMut(Idx)` is the write half (`index_mut(self : &mut Self, idx : Idx) -> &mut Self.Output`), used by `c(i) = v`, a `&mut` lend or receiver, and `addr_of`; a type with `Index` and no `IndexMut` has read-only elements (`String`).
- `ComptimeIndex(Idx)`: `index(comptime(self) : &mut Self, comptime(idx) : Idx) -> comptime(*Self.Output)`. The comptime binding is erased at runtime, but mutations through it propagate to the caller through the evaluator's binding-update path.
- `Array`'s impls call the compiler builtin `__yo_array_index` (emitted inline as `&((&recv)->data[idx])`) so they do not recurse into `Index`; the comptime impls call `__yo_comptime_array_index`, `__yo_comptime_list_index[_range][_inclusive]` and `__yo_comptime_string_index[_range][_inclusive]`. Other containers (ArrayList, HashMap, BTreeMap, Deque, String) implement `Index` with ordinary methods.
- **`comptime_str` indexing is by BYTE offset**, like the runtime: `"Hello"(0)` is `"H"` (the rune starting at byte 0, as a 1-rune `comptime_str`; a runtime `String` reads a `u8` with `byte_at(i)`, a deliberate result-type split, `docs/en-US/STRINGS.md`), `"Hello"(0..3)` and `"Hello"(0..=2)` are `"Hel"`. An offset inside a rune, or out of range, is a compile error.
- **`Self.Output` with several Index impls** (`Index(usize)` and `Index(Range(usize))`): the associated-type field expressions are extracted from the impl body (`Output : T`), the re-evaluation loop in `find_methods_from_generic_impls` (`src/evaluator/values/impl.yo`) evaluates them with concrete substitutions, and `src/evaluator/exprs/property-access.yo` checks the env for `Output` before calling `find_associated_type_from_generic_impls` (which would be ambiguous).
- **Comptime element pointers**: comptime array indexing returns `EvalValue.PtrVal(target_value, target_index, aggregate_ty)` (`src/value.yo`; `target_value(0)` is the backing `ArrayVal`, `target_index` the element), which enables compile-time `arr(0) = val` (`src/evaluator/exprs/assignment.yo`) and `addr_of(arr(0))` (`src/evaluator/builtins/ptr-fns.yo`).

## Compiler-source (`src/`) pitfalls

Patterns that bite when editing the compiler's own Yo source; `yo check ./src` catches them.

### Environment/EvalContext parameters: never use `addr_of()`

`Environment` is an `Rc(RefCell(EnvironmentData))` handle (`src/env.yo`), so every holder sees the same frames; `EvalContext` is a value lent as `ctx : &EvalContext` / `ctx : &mut EvalContext`. `addr_of(env)` makes a `*(Environment)`, which matches neither.

**A parameter binder receives the POINTEE, not the declared slot.** `_build_def_time_body_env` (`src/evaluator/calls/function-type.yo`, `t_slot_pointee`), the FuncVal runtime arm (`src/evaluator/calls/function.yo`, `arg_info.ty()`) and `check_if_function_parameter_matches_argument` (`src/evaluator/calls/helper.yo`, `bind_pt` built from `slot_pointee_at`) all pass `bind_ty` as the value type `T`, never `&T`. A rule about the parameter's MODE (`&T` vs `&mut T` vs by-value, e.g. the UnsafeCell pointer-ABI term) cannot read it off `bind_ty` — `t_slot_is_borrow(bind_ty)` is false for every `&T` parameter; thread the declaration's slot flag from the caller instead (`bind_parameter`'s `slot_is_shared_borrow`).

```yo
// WRONG — addr_of() creates a pointer to the handle, a type mismatch:
_some_fn(addr_of(ee), addr_of(ge));

// CORRECT — lend the handle:
_some_fn(&ee, &ge);
```

### Taking over another env: `env_adopt`, never reassignment or `.*`

Parameters are immutable, and `env_ptr.* = info.env` is a C pointer operation that fails in `check`. To make an env parameter (`env`, `expected_env`, `env_mut`) take over another, call `env_adopt` (`src/env.yo`): it shares the frame list (`Rc`, copy-on-write on the next push/pop) and the other fields, and runs the `YO_DEBUG_FROZEN` guard. Do not write the fields one by one.

```yo
// WRONG — cannot reassign a parameter:
env_mut = result.env;

// CORRECT:
env_adopt(&env_mut, &result.env);
```

### Token positions: `character` is a rune offset, `byte_offset` indexes the source

`Token.character` counts runes (the lexer's `input.chars()` counter, served to the LSP as a `character`
position); `Token.input` is byte-indexed. Slicing `input` with `character` corrupts any source holding a
multibyte character (`issues/fixed/yo-self-formatter-corrupts-files-with-non-ascii.md`, where `yo fmt`
rewrote non-ASCII files at rc 0). Index with `Token.byte_offset` (`src/token.yo`).

### An early return skips the restore after the fallible call

A failure leaves the function that met it: `try(e)` returns on a `.Err` (the evaluator's own error path
since ERRORS_AS_VALUES E-4a–d). A save/restore around the fallible call in that same function never
restores on the failure path:

```yo ignore
saved := ctx.flag;
ctx.flag = true;
r := try(evaluate_something(...)); // a failure returns from here
ctx.flag = saved; // skipped on the failure path
```

Set the flag in a helper and save/restore in its caller, which the early return lands in. Swallowing a
failure is therefore not behaviour-preserving: a flag that leaked harmlessly while the error aborted the
compile stays set for the rest of it when a caller above goes on (a leaked
`is_analyzing_ctfe_capability` once hollowed `tests/fn.test.yo` while every single-file repro was clean).

### Fallible compiler functions return a `Result`

Since ERRORS_AS_VALUES E-4a–d the compiler fails through values: a fallible function in `src/` returns
`Result(T, AnyError)`. A new
fallible helper returns an `.Err`, and its callers pass a failure on with `try`
(`src/evaluator/builtins/try.yo`; the failure path is an ordinary `return(...)`):

```yo ignore
// Raise an error:
return(.Err(dyn(Box.new(format_error_message(ast_expr_token(&operand), `${sig}: failed to evaluate the place this lend borrows.`)))));

// Call a fallible helper: `try` returns its `.Err` from this function
try(_d3_judge_local_borrows(pending, Option(ParamMutationMask).Some(all_mask), call, ctx));
```

### A `try` as the value of an arm drops a moved local twice (the v0.2.84 seed)

Until the seed that builds the tree carries the fix of
`issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md` (fixed in
the tree for v0.2.85; the v0.2.84 seed still has the defect), `src/` must not write `try(…)` as the VALUE of a `cond`/`match` arm while a sibling arm moves a local of
the enclosing function: the error path then drops that local twice (heap corruption; `parse_primary`
SIGSEGVed on every parse error through a group). Clone instead of moving in the sibling arm, or bind the
`try` by a statement (`v := try(…)`). A scan of the emitted `yo.c` finds it: a drop glue (`static inline
void yo_id_N(T* __yo_v_self)`) called twice on one lvalue before one `return`.

### A `unit` value as an enum constructor's argument is not generated (the v0.2.84 seed)

Until the seed that builds the tree carries the fix of
`issues/fixed/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.md`, `src/` must not
write an expression of type `unit` as the argument of `.Ok(...)` or `.Some(...)`: a seed-built compiler
never runs it, so `.Ok(try(check(...)))` and `.Ok(if(c, { ... }))` silently skip the check (E-4d lost 38
checks that way, `issues/fixed/2026-12-07-after-e-4d-a-comptime-trial-no-longer-observes-an-error-raised-in-a-function-bodys-definition-time-evaluation.md`).
Return the callee's `Result(unit, AnyError)` itself (`check(...)`), or run the code as a statement and
answer `.Ok(())` after it (`{ if(c, { ... }); .Ok(()) }`). Scan: `python3 -I` over `src/` for an
`.Ok(`/`Some(` whose argument is a call to a `-> unit` / `-> Result(unit, _)` function or an
`if`/`cond`/`match`/block of type `unit`; the single-line `grep '\.Ok\(\s*if\('` misses the
multi-line form.

### Function-type re-evaluation during impl specialization

Generic-impl specialization (`src/evaluator/values/impl.yo`; older docs call the pass `reEvaluateFunctionType`) re-evaluates a function type's parameter/return type expressions with concrete substitutions. It must preserve:

- The **returned env** has the same frame count as the specialization env. Using the function type's own captured env (the definition scope) adds frames from impl field-list evaluation and breaks the "Cannot initialize a variable that is defined outside the function body" frame-level check in `src/evaluator/exprs/assignment.yo`.
- The **re-evaluation env** may differ from the returned env: it only evaluates type expressions and may include extra scope (HKT variables like `F`).
- Variables from the captured env missing from the specialization env (`F` from an HKT trait scope) are merged into the returned env, because parameters keep their ORIGINAL source type expressions (`F(A)` from a trait definition) and every re-evaluation needs the same variables.

| Purpose | Use |
| --- | --- |
| Returned function type's captured env | the specialization env (correct frame count) + merged missing vars |
| Re-evaluating the stored type expressions | an env built from the function type's captured env (has all scope vars) |
| Frame-level checks in `assignment.yo` | compared against the captured env's frame count |
