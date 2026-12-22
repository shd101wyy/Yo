# The std interior-mutability census gate is not implemented

**Severity:** S3 — the U0 study's gate is missing: no test enumerates every std nominal that has a `&self` method whose mutation summary writes `self` and fails when the nominal holds neither the interior-mutability primitive `UnsafeCell(T)` nor an atomic shape. The compiler rule itself is in place (`tests/unsafe-cell.test.yo`), and the wall is fail-closed (E0909), so nothing is unsound today; the gap is a missing enforcement test over std's nominal surface.

- Filed: 2026-12-18 (lane `v91-cells-u0`, U0 of the v0.2.91 N2 work), deferred from the U0 PR by the coordinator; lands with K1, before the cut.
- Design: `fable/STUDY-2026-12-18-N2-for-v0291.md` §2 U0; `plans/backlog/REFERENCES_AND_ORIGINS.md` O3 step 3; `issues/fixed/2026-11-11-how-the-checker-knows-a-type-is-interior-mutable.md`.

## Why the gate matters

The rule "a type is interior-mutable iff it holds `UnsafeCell(T)`" is only as strong as its coverage over std: a new cell that writes its payload through `&self` without storing `UnsafeCell` (or an atomic shape) would be accepted silently and its origin parameter would stay covariant, which is an accepted use-after-free once K1 replaces the E0909 wall with invariance. The study therefore asks for a test that derives the set from std itself rather than a name list: list every std nominal with a `&self` method whose mutation summary writes `self` and fail when a nominal has neither the primitive nor the atomic shape.

## Missing mechanisms

Three pieces do not exist in the compiler today:

1. **Test-visible enumeration of every registered method.** `src/evaluator/values/type-trait-methods.yo` keeps `_type_trait_methods` private. `get_type_trait_methods_for_type(type_id)` needs a concrete id and `type_trait_methods_entry_count()` only counts entries; there is no exported list of `(type_id, MethodEntry)` pairs.
2. **Test-visible enumeration of every registered generic impl.** `src/evaluator/values/impl.yo` keeps `g_impl_registry_keys` and `g_impl_registry_entry_lists` private. `get_generic_impl_doc_entries(concrete_type, env, name)` needs a concrete type and `generic_impl_entry_count()` only counts entries; there is no exported list of `GenericImplEntry`s.
3. **A structural atomic-shape predicate and retained mutation summaries.** `is_atomic_reference_struct_type`, `is_atomic_reference_enum_type`, `is_atomic_counted_handle_type` and `is_arc_type` cover only atomic reference objects and cell handles. `std/sync/atomic.yo`'s `AtomicBool`/`AtomicI8`/…/`AtomicUsize` are value structs holding `Box(atomic_*)` over C11 extern opaque types (`atomic_bool`, `atomic_int`, `atomic_size_t`, …), and `std/sync/mutex.yo`, `once.yo`, `waitgroup.yo`, `channel.yo`, `condvar.yo` hold inline C11 atomics or OS opaque types; no structural predicate admits them. Separately, `mm_load_file` on a cache hit returns a fresh empty `EvalContext` (`module-manager.yo`), so a census that loads the std modules cannot obtain the ExprInfo table needed by `function_param_mutation_mask` for cache-hit modules.

## What moved since filing

The `std/sync` payloads that the census would flag as atomic-shaped or not are now under the one primitive: `Mutex(T)`, `RwLock(T)` and `OnceLock(T)` keep their payload in an `UnsafeCell` (as `std/async/mutex.yo` does), so `type_holds_unsafe_cell` covers them, and only genuinely atomic shapes (C11 atomics, OS opaque handles) remain as the second class. The gate's disjunction is therefore closer to two disjuncts: holds an `UnsafeCell`, or is atomic-shaped.

## Recommended design (lands with K1)

- **Where:** a new test file `tests/internal/std-interior-mutability-census.test.yo` (or a section of `tests/unsafe-cell.test.yo`, whichever the K1 lane prefers); one file, run with `yo test <file> --parallel 1`.
- **Exports:** add two small read-only accessors next to the existing count helpers: `type_trait_methods_snapshot() -> ArrayList(Tuple(String, MethodEntry))` in `src/evaluator/values/type-trait-methods.yo`, and `generic_impl_entries_snapshot() -> ArrayList(GenericImplEntry)` in `src/evaluator/values/impl.yo`. Both walk their private registries and return clones; no new ownership or registry semantics.
- **Predicate:** add `type_has_atomic_shape(ty : &TypeValue) -> bool` in `src/types/utils.yo`, walking fields, buffer elements, tuple/array elements and unique `Box` payloads like `type_holds_unsafe_cell`, returning true at an atomic reference struct/enum, an atomic counted handle, an `Arc`, a cell primitive with `is_atomic_rc`, or an `ExternOpaqueT` whose C name is a C11 atomic type (`atomic_*`); stop at references and pointers.
- **Census:** load every `std/**/*.yo` with `mm_load_file` (or one `mm_preload_prelude` + per-file `mm_load_file` under a shared `ExprInfoTable`), collect `TypeValue` nominals from module types and generic impl patterns, take every entry whose type is a function whose first parameter is a `&Self`-shaped receiver, compute `function_param_mutation_mask(fid, body, table)` and `param_mutation_mask_hits(&mask, 0)` (self is parameter 0), and assert each hitting nominal satisfies `type_holds_unsafe_cell(ty, false) || type_has_atomic_shape(ty)`. The test lists its findings on failure so a missing cell is named by its type.

The gate needs the three mechanisms above and can land with K1 without changing U0's checker rule or the `UnsafeCell`/E0909 behavior.

## Resolution

Landed as `tests/internal/std-interior-mutability-census.test.yo`. The design above was replaced: the test certifies readers from the AST rather than reading mutation summaries, and it asks whether a nominal can carry an origin rather than whether it has an atomic shape. The test's header is the authoritative statement of everything below.

**The rule.** Every std nominal that has a `&Self`-receiver method which writes `self` must satisfy `type_holds_unsafe_cell(&N, false) || !nominal_may_carry_origin(&N)`. Either it holds the interior-mutability primitive, or it can carry no origin at any instantiation. `_violates` is the one place the rule is spelled.

**What is judged.** The judged set comes from std itself: `type_trait_methods_snapshot` and `generic_impls_snapshot` over every non-test `std/**/*.yo`. A judged site is a member whose first parameter is `self`, taken by shared borrow. A two-pass reader certificate judges each site's own body:

- Pass 1 roots the first parameter and every name bound from a rooted value.
- Pass 2 looks for a write form:
  - W1, an assignment of a place that writes `self`;
  - W2, a `&mut` of such a place;
  - W3, `__yo_ptr_write` through a self-derived pointer, an uncertified method call on `self`'s storage, or a plain call that hands a rooted value to an unlisted head.

**Corrections of the predicate or the certificate (none changes the rule):**

- W-1: the walk reads the prelude's `Rc` and `Arc` as counted handles by name (`src/types/utils.yo`, `is_counted_handle_value_type`).
- The target test: W1 and W2 judge the place written, W3 a method's receiver only, and `__yo_ptr_write` its target pointer. A write of a local does not write `self`, and only W2 judges a `&mut` node.
- S-1: binders are read through `mut(…)`, `name : Type` and destructuring.
- S-2: a static-spelled call is a method call on its first argument.
- S-3: a body is rooted at its first parameter, and only a `self`-first member is judged.
- S-4: a certified name does not exempt a call through a rooted pointer when some std member of that name takes `&mut` first.
- J-1: each site is judged by its own body.
- J-2: a name's bodies are the first non-empty tier: generic shared-borrow, then generic by-value `self`, then concrete shared-borrow.
- J-3: a fourth tier holds the remaining by-value members, rooted at every parameter. A `&mut`-first member never certifies a name.
- J-4: certified names are the greatest fixpoint, with the cell-covered names pinned.
- J-5: a body declared on a nominal the rule passes is rule-covered.
- C-1: the writer controls are judged by a strict certificate with no coverage.
- P-1 to P-8: variant heads, type-application constructors, casts, scalar type names, operator and keyword heads, index reads, the member's other parameters, and the three reviewed head lists (read-only, form, runtime-header).
- V-1: reviewed local helpers (4, cap 8).
- V-2: reviewed over-flags (1, `Box/1.clone`, cap 4; shrink-only).

**Controls.** 15 reader controls must certify writer-free. 18 writer controls must stay writers and pass the rule for the stated reason (cell or no origin): the std cells, the channel, and the eleven `BufReader`/`BufWriter` methods plus `Thread.join` fixed with this gate.

**Residuals.** Each is listed in the test header with its count, why it is sound today, and the step that closes it:

- per nominal, not per field;
- a counted handle's payload (7 nominals);
- runtime-header writes (7 heads);
- the read-only heads;
- same-named methods;
- a self-derived value as a non-receiver argument;
- a reference through an erased pointer;
- no types in a generic body;
- a concrete impl on an instance of a generic nominal;
- a free `fn` taking `&T`;
- functions that are not methods;
- bounds are not read;
- an origin-free nominal is not asked for the primitive.

**Findings.** The pre-correction run named 293 nominal-method rows. After the corrections, these were real:

- `BufReader`/`BufWriter`: eleven `&Self` methods wrote boxed state with no cell. Filed as `issues/fixed/2026-12-20-bufreader-and-bufwriter-write-their-boxed-state-through-a-shared-borrow-with-no-unsafecell.md`.
- `Thread.join` had the same defect. Filed as `issues/fixed/2026-12-20-thread-join-writes-its-boxed-state-through-a-shared-borrow-with-no-unsafecell.md`.
- Both are fixed with `Box(UnsafeCell(state))`.
- While reading `BufWriter`, a flush racing a write across a suspension lost acknowledged bytes. That is fixed too: `issues/fixed/2026-12-20-bufwriter-flush-clears-bytes-written-during-its-suspension.md`.

`_expected` is empty and `_EXPECTED_MAX` is 0.
