# VERDICTS-26 — `dyn` without auto-boxing: `Dyn(Trait)` becomes the one unsized type, `dyn` is the spelled unsizing of a pointer, and the owned trait object is `Box(Dyn(Trait))`

**Binding, 2026-11-05.** Read against develop `58ec8be03` (v0.2.75's tree plus V5 part B #1791; the installed `yo` is 0.2.75), in a throwaway worktree: `src/evaluator/values/dyn.yo` (1,839 lines: `_create_box_type_via` L65-124, `_dyn_cell_constructor_of` L134-150, `_dyn_cell_args_recognized` L156-178, `_prelude_cell_callee` L260, `_prelude_cell_constructor` L288-301, `_dyn_target_requires_send` L307-325, the atomic-payload check L456-459, the `Sync` demand L568-575, `evaluate_dyn_value` L1315-1838 with the auto-box arms at L1580-1612 and L1674-1735), `src/codegen/exprs/dyn.yo` (L102-105 "dyn() requires an object type", the `_A` vtable key L127-131), `src/codegen/functions/dyn.yo` (`generate_dyn_box_functions` L99-200, `_emit_dyn_clone_function` L341-390), `src/codegen/functions/gc_runtime.yo:622-650` (the vtable prefix `{type_id, retain, release, clone}`), `src/types/guards.yo` (`is_box_type` L460, `unique_box_payload_type`/`is_unique_box_type` L530-543, `cell_handle_view` L586, `is_counted_handle_type` L616, `is_boxed_type` L1012), `src/types/utils.yo` (`type_is_move_only` L1488, `size_of` of a `DynT` L3271/L3477, `dyn_member_unsafe_reason` L3997), `std/prelude.yo` (`Rc` L9708/`Rc.new` L9727, `Box` L10042/`Box.new` L10105/its `Drop`, `into_inner`, `Clone` L10170-10240, `Arc` L10317, `__yo_rc_cell` L13558, `__yo_arc_cell` L13572), `std/error.yo` (`AnyError` L63, `impl(AnyError, is …)` L206-214, `Exception.throw` L267-269), `src/main.yo` (`_run_migrate_dyn_spelling` L3843-3970, the mode list L5195), `src/diagnostics.yo:179` (E0618) and its `_mk_explain` entry, `plans/VALUES_BY_DEFAULT.md` decision 7 (L1876), §3.7 (L872-890), decision 44 (L4242-4421), decisions 46-48 (L4573-4786), `plans/backlog/ALLOCATOR_PLACEMENT.md` (the coordinator correction L16-19, rule 1 L48-50, §2.4 L129-150, §8 item 9 L534-535), `plans/backlog/REFERENCES_AND_ORIGINS.md` L357 (`Dyn(Trait, p)`), `plans/handover/VBD_RELEASE_SCHEDULE.md` §5f decisions 27-29 (L406-418), the v0.2.76/v0.2.77 rows (L144-145) and §7, `docs/en-US/DYN_DESIGN.md`, VERDICTS-7 Q1, VERDICTS-13 Q2, VERDICTS-25 Q1, and the maintainer's input of 2026-11-05 ("`dyn(Box.new(v))` gives `Box(Dyn(T))`, for uniformity … `Dyn(T)` is just like the DST in Rust"). Six probes compiled and run with v0.2.75 (`tmp/p1`-`p6` in the throwaway worktree; quoted below). Maintainer preferences, binding: the semantically exact model over a coercion or patch rule; breadth and a slip are acceptable; no compatibility scaffolding; explicit beats cheap.

**Counts (measured on `58ec8be03`, multi-line aware; the brief's numbers corrected where they differ).** `dyn(` call sites: src 1,797 (1,625 of them the argument of a `throw(`), std 132 (114 in `throw(`), tests 605 (47). Argument heads in src: `format_error_message` 1,055, a backtick string 204, `with_code` 64, `format_eval_failure` 60, `String.from` 39, `make_parse_error` 27, `format_coded_error` 21. **Live adoption sites `dyn(Rc.new|Arc.new|Box.new …)`: src 0, std 0** (the brief's 9 and 2 are doc comments and plan prose: `dyn.yo:177,281,447,1367,1377`, `comptime_fn.yo:1370`, `expr.yo:539`, `guards.yo:399,1011`, `prelude.yo:13547,13568`); tests 40 (handle_constructors 14, rc_cell 5, explicit_allocators 5, fn 3, dyn 3, two codegen-bootstrap files 5, ref_field_borrow 1, parallelism_soundness 1, …). **Live `dyn(&…)` sites: 0** (the brief's 7 are identifiers ending in `_dyn(&`). `Dyn(` TYPE spellings not already under a pointer (the ones that gain `Box(`): src 187 in 48 files (97 nominal, 90 `Fn`/`FnMut`), std 19 in 5 files, tests 554 in 51 files; `Option(Dyn(`/`ArrayList(Dyn(`/… wrappers 51 tree-wide; `&Dyn(`/`&mut Dyn(` slots: tests 45, src 2; `Rc(Dyn(`/`Arc(Dyn(` 6 (tests, every one the two-allocation `Rc(Dyn(T)).new(dyn(…))`). `downcast(`: tests 76, src 25, std 2; `upcast(`: tests 10, src 17. Docs: `Dyn(` 92 en-US / 91 zh-CN, `dyn(` 74 / 24; instruction files and skills 49 mentions in 8 files. Compiler surface of "a `Dyn` is a value": `is_dyn_type` 60 call sites, `DynT` 115 mentions in src.

---

## Q1 — Remove auto-boxing: YES, (A); and (A) is adopted in the maintainer's uniform form, not the brief's

**Verdict.** `dyn(v)` of a plain value is deleted. `dyn` erases the pointee of a pointer the caller builds, and the pointer kind is what the result is: `dyn(Box.new(v)) : Box(Dyn(T))`, `dyn(Rc.new(v)) : Rc(Dyn(T))`, `dyn(Arc.new(v)) : Arc(Dyn(T, Send, Sync))`, `dyn(&v) : &Dyn(T)`, `dyn(&mut v) : &mut Dyn(T)`. `Dyn(T)` itself is unsized and never a value (Q2). The brief's (A) — "`dyn(Box.new(v)) : Dyn(T)`", with `Dyn(T)` staying the sized owned fat value — is rejected: it keeps the name `Dyn(T)` meaning `Box<dyn T>` when bare and `dyn T` under `&` (decision 44's own "the only place `Dyn` behaves like an unsized type"), which is the brief's Observation 1 moved from the keyword to the type. (B), uniform auto-boxing with `dyn(v, alloc : …)`, is rejected: it is a fourth allocating constructor with its own `alloc` spelling for a payload every other allocation site already places through `Box.new`/`Rc.new`/`Arc.new` (ALLOCATOR_PLACEMENT rule 2: ONE placement spelling).

**The four observations, checked.**

1. *Two meanings under one keyword* — confirmed. `evaluate_dyn_value` boxes unless `is_reference_struct_type || is_dyn_type || cell_handle_view(...).is_some()` (dyn.yo:1581, :1675), so `dyn(x)` wraps a value and adopts an `Rc`/`Arc` cell, decided by `x`'s type.
2. *Uniqueness* — confirmed, and it is a real bug. Probe `p1`: `r := Rc.new(Counter(n : 0)); r2 := Rc.clone(r); (mut(d) : Dyn(Bump)) = dyn(r); d.bump(); d.bump();` compiles and prints `through d: 2; through r2: 2` — a `&mut Self` vtable method writes the payload of a cell another handle still reads. Probe `p5`: the direct spelling `r.*.n = 1` is E0919 ("an `Rc`'s payload is shared, so it is read-only through the handle … a borrow of the payload held elsewhere would change under it"). Probe `p6` shows that sentence violated: `v := &r.*.s` then `d.grow()` through `dyn(Rc.clone(r))` reassigns `self.s`, and `v.*` reads the new string. Decision 46 is enforced syntactically on `h.*` writes; the adoption path hands the wrapper `&mut` of the cell payload (`generate_dyn_wrapper_functions`, the `is_boxed` branch) with no check. **Severity S2** (`issues/README.md`: a valid-looking program is accepted and breaks the decision-46 invariant; the S1 shape — a view into a buffer inside the payload dangling after the write — is reachable but not demonstrated by the probe). The `Clone` slot and the last-handle drop are sound today (`__yo_dyn_clone_<impl>` makes a fresh cell; release is the cell's own decrement); the `Dyn(T, Send)` over an `Rc` cell is already rejected (dyn.yo:456). The issue text is in §Issue below; it closes by construction under Q2 (there is no adoption path), so its fix is Gen A and its test is a `comptime_expect_error` row in `tests/dyn.test.yo` added by Gen B.
3. *A unique value in a counted cell* — confirmed: `generate_dyn_box_functions` builds every auto-box with `__yo_rc_alloc` under a `__yo_ref_header_t` (functions/dyn.yo:140-148), and the vtable prefix is `{type_id, retain, release, clone}` (gc_runtime.yo:631-636), so a decision-7 `Dyn` pays a count and, for `Send`, atomics (`_A` keys, exprs/dyn.yo:127-131) that nothing reads.
4. *Hidden allocation* — confirmed. Probe `p3`: a plain `dyn(v)` puts 0 blocks in a counting allocator and one on the global heap; `dyn(Rc.new(v, alloc : .Some(a)))` puts 1 in `a`; the clone of that `Dyn(T, Clone)` lands in `a` (2 blocks); `Rc(Dyn(Probe)).new(dyn(v), alloc : .Some(a))` puts 1 in `a` and one hidden global block. Also measured: **the v0.2.75 seed rejects `dyn(Box.new(v))`** outright (`p2`: "Type Box(Sq) does not implement the trait Probe required by dyn(Probe)") — the generations in Q5 follow from that.

**One correction to the brief's premises.** The open S2 `issues/fixed/2026-10-24-dyn-of-a-placed-rc-closure-literal-is-not-typed-from-the-dyn.md` is **fixed on develop**: `_dyn_cell_args_recognized` (dyn.yo:156-178, B3's widening per VERDICTS-7 Q1 condition 3) accepts `(<closure>, alloc : a)`, and probe `p4` — `use_cb(41, dyn(Rc.new(u => (u + k), alloc : .Some(a))))` — compiles and prints 42. Its repro file still spells the deleted `rc(`, which is why it looks open (E0401). It moves to `issues/fixed/` with the counting-allocator row it asks for (nobody added it; `tests/rc_cell.test.yo` has no `alloc : .Some` row). Not a decision item; a housekeeping PR.

Confidence: 0.95 on removing auto-boxing; the model is Q2's.

---

## Q2 — The model: `Dyn(Trait)` is Yo's one unsized type, confined by a closed rule; every pointer over it is a fat, one-allocation form; `dyn` is the one spelled unsizing

### 1. The rule (R-DYN)

- **`Dyn(T1, …, Tn[, p])` is a pointee, never a value** — Rust's `dyn Trait`. It is a legal type only as the IMMEDIATE argument of `Box`, `Rc`, `Arc`, `Weak`, `ArcWeak`, `&` and `&mut`, as the receiver of an `impl(Dyn(…), …)` whose methods take `self : &Self`/`&mut Self` (Rust's `impl dyn Error`), and as the type `type_id`/`downcast`/`upcast` name. Anywhere else it is **E0619** ("`Dyn(…)` has no size of its own: it lives behind a pointer — `Box(Dyn(…))` owns one, `Rc(Dyn(…))` shares one, `&Dyn(…)` borrows one"): a `:=`/annotated binding, a by-value parameter, a field, a tuple/enum/array/collection element, a type argument of any other constructor (`Option(Dyn(…))` → `Option(Box(Dyn(…)))`), a return type, `size_of(Dyn(…))`, and a generic binder (`T := Dyn(…)` at an instantiation: `swap(&mut a, &mut b)` at `Dyn`, `Rc(Dyn(T)).new(d)`, `fn(generic(T), b : Box(T))` called with a `Box(Dyn(X))`).
- **No `?Sized`.** The confinement is the closed list above, not a bound. Yo has exactly one unsized type (slices are sized views, decision 44 and L1; `str` is a `Copy` fat value), and the seven pointer kinds are all prelude types the compiler already knows by shape (`unique_box_payload_type`, `cell_handle_view`, `is_weak_handle_type`, `Reference`). A `?Sized` kind would have to be threaded through every `generic(…)` in the tree, and the prelude's `Box`/`Rc`/`Arc`/`Weak` impls (`Box.new`'s `size_of(T)`, `_align` via `_BoxAlignProbe(T)`, `_free_cell`, `into_inner`'s `__yo_ptr_read`, `Rc.new`'s `__yo_cell(T)(value, alloc)`) would have to be rewritten over fat raw pointers with `size_of_val`/`align_of_val` and a vtable-dispatched `drop_in_place` — Rust's whole DST machinery, built to serve one type. Its only benefit, user generics abstracting over `Box(T)` at `T = Dyn`, is a feature no file in the tree uses. Reopenable the day a second unsized type exists; none is planned.
- **What the closed rule costs generics, stated.** `impl(generic(T), Box(T), Clone)` and the other prelude impls never cover `Box(Dyn(…))`, because `T := Dyn(…)` fails R-DYN. So the fat forms' `Drop`, `Clone` (when `Clone` is listed), `Send`/`Sync`, `allocator`, deref, `downgrade`/`upgrade`, `get_mut`/`make_mut` are **compiler-provided**, exactly as today's `Dyn` codegen provides dup/drop/clone for the fat value (functions/dyn.yo). The special case moves from "the `Dyn` value" to "the fat forms"; it does not grow, and it loses two members: decision 44's `&d`-lends-the-payload rule and the adoption arm. A user generic called at `T = Dyn` gets E0619 with the help "take `Box(Dyn(X))` or `&Dyn(X)` as the concrete type". This is what Rust does for `T: Sized` generics; the difference is that Yo cannot write the `?Sized` opt-out, which nothing needs.

### 2. The pointer kinds, their layouts and their ownership (all fat, ONE allocation each)

| Form | C layout | Owns | Built by | Copies | Notes |
| --- | --- | --- | --- | --- | --- |
| `Box(Dyn(T))` | `{ V* data; const vtable* }` — today's `Dyn` struct, over today's `Box(V)` block (flags word and owner record in front of `data`) | uniquely; drop = `vtable->drop_in_place(data)` then free through the Box header (align from the vtable) | `dyn(Box.new(v[, alloc : …]))` | move-only; `.clone()` only when `Clone` is listed: a fresh Box of `vtable->size`/`align` in `Box.allocator(self)` (decision 12), filled by `vtable->clone_into` | Rust's `Box<dyn T>`; `AnyError :: Box(Dyn(Error, Clone))` |
| `Rc(Dyn(T))` | `{ cell* ; const vtable* }` — today's ADOPTION representation (data = the cell) with its honest type | shared, read-only through the handle (decision 46); release = count decrement; at zero `drop_in_place(&cell->payload)` and free the cell | `dyn(Rc.new(v[, alloc : …]))` | `Rc.clone(h)`: a count bump, both words copied | Rust's `Rc<dyn T>`; `make_mut` clones through `clone_into` into a fresh cell when the count is above 1 (needs `Clone` listed); `try_unwrap` is unavailable (unsized result; Rust's is `T: Sized` too); `get_mut` → `Option(&mut Dyn(T))` |
| `Arc(Dyn(T, Send, Sync))` | as `Rc`, atomic cell | shared, read-only | `dyn(Arc.new(v[, alloc : …]))` | atomic bump | the pointee's list must say `Send, Sync` (`Arc`'s `where(V <: (Send, Sync))`, applied to the list) |
| `Weak(Dyn(T))` / `ArcWeak(Dyn(T))` | `{ cell*; vtable* }` | nothing | `h.downgrade()` (keeps the vtable word) | copy | `upgrade() -> Option(Rc(Dyn(T)))` |
| `&Dyn(T)` / `&mut Dyn(T)` | `{ V* data; const vtable* }` | nothing; origin-carrying | `dyn(&v)` / `dyn(&mut v)`; `&b.*`, `&h.*`, `&mut b.*` | `&` is `Copy` | decision 44's borrowed object, unchanged; `&mut h.*` through an `Rc` is E0919 |

- **One vtable per (impl, trait set), shared by every pointer kind.** The prefix becomes `{ type_id, size, align, drop_in_place, clone_into }` (`clone_into` NULL without `Clone`), then the method slots: the vtable describes `V`, the pointer kind manages memory. Today's `{retain, release, clone}` prefix and the `_A` atomic keys (exprs/dyn.yo:127-131; gc_runtime.yo:627-650 `__yo_dyn_retain/release/clone`) are deleted. That is what makes `&b.*`/`&h.*` a word copy and `upcast` valid on a shared handle (below).
- **Why `Rc(Dyn)` must be fat NOW, not "a later optimization".** An `Rc(V)` cell cannot be turned into a cell holding a fat pair without a second allocation, and it cannot be re-laid out at all when another handle exists. So `dyn(Rc.new(v)) : Rc(Dyn(T))` forces the fat-handle layout in the same PR, and decision 44's "`Rc(Dyn(Trait))` in one allocation (a later codegen optimization)" is subsumed: it is the type's layout, delivered by the unsizing, not an optimization. Today's 6 `Rc(Dyn(T)).new(dyn(…))`/`Arc(…)` sites (tests) are E0619 after Gen B (`new` takes `value : T` with `T` unsized) and are rewritten by hand to `dyn(Rc.new(…))`; the help names that spelling. `Rc(Box(Dyn(T)))` stays a legal, ordinary, two-allocation instantiation (`Box(Dyn)` is sized) — Rust's `Rc<Box<dyn T>>` — and nothing converts between the two (Rust's `Rc::from(Box<dyn T>)` relocation is not needed by any site; add it as `Rc.from_box` the day it is).
- **Deref and calls.** `b.*`, `h.*` are places of type `Dyn(T)`: borrowable (`&b.*`), never bound, moved, assigned or `size_of`'d (R-DYN) — decision 44's `r.* = dyn(other)` hole and its `swap` carve-out become one rule with one reason. Method calls and call syntax auto-deref through the pointer to the pointee's vtable by R-PROBE's deref step (VERDICTS-25 Q2): `d.m()`, `d(3)` on every kind; a `&mut Self` slot needs a writable place — `mut(d)` for a `Box`, `&mut Dyn`, and through `Rc`/`Arc`/`&` it is E0919/E0908, which closes Observation 2 by construction. `&d` on `d : Box(Dyn(T))` is `&Box(Dyn(T))`, as for every other `T`; the trait-object borrow is `&d.*`, and the 45 tests + 2 src `&Dyn` slots are reached by `&d.*`/`&mut d.*` (the migration rewrites `&d` → `&d.*` where today's lend rule applied).
- **`dyn`.** `dyn(e)` requires `e : P(V)` with `P` one of the five constructors or a reference; the result is `P(Dyn(T…))` with the trait set from the expected type or from `V`'s `Impl(…)` bounds (as today); `V` must implement every listed trait (checked on `V`, as today's `_require_dyn_traits_implemented` does after `_unwrap_box_for_method_lookup`); a `dyn` of a `P(Dyn)` is the existing dyn-of-dyn error; a non-pointer argument is **E0620** ("`dyn(…)` erases the pointee of a pointer; `v` is a value: write `dyn(Box.new(v))` to own it on the heap, `dyn(&v)` to borrow it"), carrying the `yo fix` repair `Box.new(…)`. A closure literal inside `Box.new`/`Rc.new`/`Arc.new` under `dyn` is typed from the expected `Dyn(Fn…)` by `_dyn_cell_constructor_of`, which gains the `Box` arm (Q4). `reject_second_class_escape(…, "made a Dyn")` (dyn.yo:1598) judges `V` for the owning kinds only; `dyn(&v)` of a second-class `v` is the `&Dyn(T, p)` decision 44 already admits.
- **`downcast`, by pointer kind** (Rust's signatures): `downcast(r : &Dyn(T), V) -> Option(&V)` and `&mut` → `Option(&mut V)` (`downcast_ref`/`downcast_mut`; no copy, no `Clone`); `downcast(b : Box(Dyn(T)), V) -> Result(Box(V), Box(Dyn(T)))`, `Rc`/`Arc` likewise (`Rc::downcast`): the same block retyped by dropping the vtable word, the pointer handed back on failure (the real `AnyError` pattern needs the error back: `match(downcast(e, Io), .Ok(io) => …, .Err(e) => exn.throw(e))`). Today's copying downcast, `__yo_dyn_self_copy`, and "a downcast to a move-only type needs a Dyn that lists Clone" go. `AnyError.is` becomes `impl(Dyn(Error), is : (fn(self : &Self, comptime(T) : Type) -> bool)(downcast(self, T).is_some()))` and serves every pointer kind. The 103 `downcast(` sites are a hand rewrite (listed by the migration; most tests choose `&d.*`).
- **`upcast(p, Dyn(A))`** names the target pointee and keeps the pointer kind: `Box(Dyn(A, B)) → Box(Dyn(A))`, `Rc(Dyn(A, B)) → Rc(Dyn(A))` (valid because the vtable lives in the handle, which today's two-allocation `Rc(Dyn)` could not do), `&Dyn(A, B) → &Dyn(A)` (decision 44). Never a coercion (`DYN_DESIGN.md` "No implicit upcasting").
- **`Send`/`Sync`.** A `Dyn`'s markers come only from its list (decision 38 E; a function payload is still judged by value, `call_function_value_marker`). `Box(Dyn(…))` is `Send` iff the list says `Send`, `Sync` iff `Sync` (the `Box` rule: the payload's); `&Dyn(…, Sync)` is `Send`; `&mut Dyn(…, Send)` is `Send`; `Rc(Dyn)`/`Weak(Dyn)` neither; `Arc(Dyn(…))` only over a `Send, Sync` list. **Deleted:** the `Sync` demand on a `Dyn(T, Send)` payload (dyn.yo:568-575, whose own comment says "until Dyn becomes uniquely owned"), the "payload must be atomically counted" check (dyn.yo:456-459), `_dyn_target_requires_send`'s `Arc` choice, the `Arc(Dyn(T, Send))` "shares its one payload" text of §3.7. Under `Box` ownership `Send` of `V` is sufficient, as Rust's `Box<dyn T + Send>`.
- **Origins.** `Dyn(T, p)` stays a pointee attribute (`REFERENCES_AND_ORIGINS.md` L357: `Box(Dyn(Fn(Event), p))` is `Box<dyn Fn + 'a>`); `Dyn(T)` without an origin is `Escapable`. `Rc`/`Arc` over a `Dyn(T, p)` keep O9's `Escapable` demand until counted-cell origin propagation lands (unchanged).
- **Decision 7 restated.** A `Dyn` has no ownership of its own; its pointer's applies: `Box` unique (move-only, `clone` through the slot when `Clone` is listed), `Rc`/`Arc` shared and read-only, `&`/`&mut` borrowed. "Sharing is `Rc(Dyn(Trait))`" stays true, with one allocation.

### 3. Tested against decisions 7, 43, 44 and 48

- Decision 7: kept in substance, moved onto the pointer (above).
- Decision 43: `&Dyn(T)` is an ordinary `Reference` over a pointee — the one place a reference pointed at "the payload of a handle" (decision 44's `&d`) is gone, so decision 43's reference rules apply to `&Dyn` with no carve-out; R-PROBE's deref step covers the pointee's vtable; `Dyn(T, p)` and `Escapable` unchanged.
- Decision 44: its three deliverables survive — the borrowed object with no allocation (`dyn(&v)`), the spelled erasure, no implicit route — and its two costs go: the `&d` special case and the deferred single allocation. **Amended:** "No DST" becomes "one unsized type, confined by R-DYN; no `?Sized`"; the "Today"/"Owned form"/"`&dyn(v)`"/"`&Dyn` is the borrowed object, not a pointer to the handle"/"one allocation (later)" bullets are rewritten (list in Q7).
- Decision 48: no interaction beyond `Weak(Dyn)` being fat; the collector's absence is what makes a fat `Rc(Dyn)` cell a plain `__yo_cell` block with no `traverse_fn`.
- Decision 46: Observation 2's hole is closed structurally.

### 4. Rejected

- **The brief's (A) with `Dyn(T)` the owned sized value** (Rust's `Box<dyn T>` under the name `Dyn`): two meanings for one type name; `Rc(Dyn(T))` stays `Rc<Box<dyn T>>` with the one-allocation form needing a relocating `Rc.new` later; `&d` stays special.
- **`?Sized`**: above.
- **`dyn` accepting only `Box` and references** (the "minimal A" I weighed first): it keeps `Rc(Dyn)` at two allocations, placement of a shared object at two `alloc :` arguments, and `upcast` impossible over a shared handle. Once `Dyn` is a pointee, excluding `Rc`/`Arc` from the unsizing is the special case.
- **A relocating `Rc.new(b : Box(Dyn))`** (`Rc::from(Box<dyn T>)`): no site needs it; it is a one-liner on the vtable's size/align when one does.

Confidence: 0.9 on the model; 0.85 on the vtable/layout specifics (they are the straightforward reading of today's codegen and the prelude's `Box` block; Gen A's emit-diff will say the rest).

---

## Q3 — The ~1,625 error sites: `exn.throw(dyn(Box.new(e)))`, with no second spelling

**Verdict.** The spelling is accepted as is: `exn.throw(dyn(Box.new(format_error_message(&tok, &msg))))`, `exn.throw(dyn(Box.new(`fix: …`)))`, `exn.throw(dyn(Box.new(NetError.Other(…))))`. Three nested calls, each with one meaning (build the error, own it on the heap, erase it); placement is `dyn(Box.new(e, alloc : .Some(a)))`, the same rule as any other value, so errors are not a special kind. The rewrite is mechanical (`--migrate dyn-box`, Q5) over 1,625 + 114 + 47 sites; nothing is written by hand.

**Rejected, each a second spelling of the erasure or a hidden allocation:**

- **`AnyError.new(e)` / `error(e)`** with `alloc ?= .None`: a function whose body is `dyn(Box.new(e, alloc : alloc))` — the second spelling ALLOCATOR_PLACEMENT §8 item 9 struck `Dyn.new` for; it also fails for a closure or an `Impl` payload the same way `Rc.new(closure)` did until the recognizer special-cased it.
- **`throw` taking `e : Impl(Error)` and boxing inside.** `throw` is a `ctl` operation whose handler-side type must be one `AnyError`; a generic wrapper would box inside std (an allocation no caller spelled, against rule 1 of ALLOCATOR_PLACEMENT) and would have to tell an `AnyError` rethrow (`throw(e)` with `e` already erased: dyn-of-dyn) from a fresh error — two paths under one name, which is a coercion rule by another route.
- **Helpers returning `AnyError`** (`format_error_message -> AnyError`): the 64 `with_code(format_error_message(…), E_…)` chains and every `downcast(err, YoError)` reader need the concrete `YoError`; the helpers would have to grow `AnyError`-taking twins — the overload the tree forbids.

The E0618-style "a value flows bare into a `Box(Dyn(…))` slot" case does not arise for errors: `throw`'s parameter is `AnyError`, and a `YoError` there is the ordinary E0601 mismatch whose help names `dyn(Box.new(e))`.

Confidence: 0.9.

---

## Q4 — Closures: `dyn(Box.new(f))`, `dyn(&f)`; the recognizer gains a `Box` arm; E0618's text and repair move to the new spellings; no non-allocating default beyond the reference form

- An owned erased callable is `dyn(Box.new(f))` into a `Box(Dyn(Fn(…)))` slot; a closure LITERAL is contextually typed from the expected `Dyn(Fn…)` through `_dyn_cell_constructor_of` extended to `Box.new` (today it matches `Rc`/`Arc` only: dyn.yo:143-145; probe `p4`'s `dyn(Box.new(u => (u + k)))` is E0613 for that reason), with `alloc :` forwarded as `_dyn_cell_args_recognized` already does. The open-payload fallback (`_is_open_payload` → the prelude's generic FUNCTION constructor, because a `.new` specialization over `TypeVal(Rc(W))` re-adopts its declared return over the Dyn payload wrapper — the S3 `issues/2026-10-23-a-generic-constructors-specialization-…`) applies to `Box(W).new` identically, so Gen A adds a third private, non-exported constructor **`__yo_box_cell :: (fn(generic(V : Type), value : V, (alloc : Option(Allocator)) ?= .None) -> Box(V))(Box(V).new(value, alloc : alloc))`** beside `__yo_rc_cell`/`__yo_arc_cell`. All three are temporary: the S3's exit criterion (VERDICTS-7 Q1, condition 4) now reads "delete the three constructors and `_is_open_payload`/`_prelude_cell_callee`/`_prelude_cell_constructor`".
- A borrowed erased callable is `dyn(&f)` into `&Dyn(Fn(…))`, allocating nothing (decision 44; `dyn(&mut f)` for `&mut Dyn(FnMut(…))`). A literal in that position, `use(dyn(&(u => u + k)))`, is a borrow of a temporary as a call argument, legal under decision 33's temporary exemption, like `use(&dyn(v))` was. That is the only non-allocating form and it is already the default for a callback parameter that does not escape (`&Dyn(Fn)` or `&Impl(Fn)`); nothing new is added.
- **E0618** ("a callable flows bare into a `Dyn(Fn(...))` slot") keeps its code and its sites (`reject_bare_callable_into_dyn_fn`); the predicate's slot test becomes "a fat form over a `Dyn` carrying a closure trait" (`Box(Dyn(Fn))`, `Rc(…)`, `&Dyn(Fn)`, …); the message, the `yo explain` entry (en + zh-CN) and the repair name `dyn(Box.new(f))` for an owning slot and `dyn(&f)` for a reference slot. `--migrate dyn-spelling` found zero sites in std/src when it shipped and retires in v0.2.77 regardless; it is not extended.
- `Dyn(FnMut)` slots (N1f-1): `(mut(d) : Box(Dyn(FnMut() -> i32))) = dyn(Box.new({ n : 0 }() => …))`; `_fm_call_through_mut_dyn(&mut d.*)`.

Confidence: 0.9.

---

## Q5 — Generations: Gen A (compiler, legacy spellings aliased), `yo fix --migrate dyn-box`, the sweep, Gen B (the errors; the deletions)

The seed facts: v0.2.75 compiles only today's spellings — it **rejects** `dyn(Box.new(v))` (`p2`) and double-boxes nothing (there is no path to try). So the tree's src and std cannot be swept before a seed carries Gen A, while tests, docs, skills and cli fixtures can be swept as soon as Gen A merges (the tree binary compiles them).

**Gen A — one compiler PR (`src/` only; the seed builds it unchanged; the emit-diff over `src/main.yo` is NOT empty: the vtable prefix and the box constructor change — compare run output and the allocation ratchet, not bytes).**

1. R-DYN's fat forms as types: `Box(Dyn(…))`, `Rc(…)`, `Arc(…)`, `Weak(…)`, `ArcWeak(…)`, `&`/`&mut Dyn(…)` (the reference forms exist since N2g). One predicate, **`dyn_legacy_value_spelling`** (temporary; `src/types/guards.yo`), under which a bare `Dyn(…)` in a value position is the SAME `TypeValue` as `Box(Dyn(…))` and `&d` over such a binding keeps decision 44's lend-the-payload meaning: the tree's own src/std (which still spell `Dyn(T)`, `AnyError :: Dyn(Error, Clone)`) and swept tests then name one type, not two.
2. `dyn(P(V))` for the five constructors and the two references; under the same predicate, `dyn(v)` of a non-pointer is the legacy auto-box retargeted onto `Box.new(v)` (global) — never `Rc`, never `Arc`. The adoption arm (`cell_handle_view` at dyn.yo:1581/:1675), `_create_box_type_via`'s `Rc`/`Arc` synthesis, `_synthesized_cell_call`, `_dyn_target_requires_send`, the atomic-payload check and the `Sync` demand are dead from this PR (deleted in Gen B); the Observation-2 hole closes here.
3. Codegen: the vtable prefix `{type_id, size, align, drop_in_place, clone_into}`; `Box(Dyn)`'s drop/clone over the prelude `Box` block (header, owner record, `Box.allocator`); the fat `Rc(Dyn)`/`Arc(Dyn)`/`Weak` handles with their clone/release/downgrade/upgrade/`get_mut`/`make_mut`; `&Dyn` word copies; `upcast` across kinds; `downcast`'s four signatures; the deletion of `__yo_dyn_retain/release/clone`, `generate_dyn_box_functions`' `__yo_rc_alloc` box, `__yo_dyn_self_copy`, the `_A` keys.
4. `__yo_box_cell` in the prelude (Q4) and the `Box` arm of the recognizer. (The prelude edit is std, compiled by the seed: a private generic function with no new builtin is seed-safe — the same shape `__yo_rc_cell` has today.)
5. **`yo fix <path> --migrate dyn-box`** (`src/main.yo`, modeled on `_run_migrate_dyn_spelling`: every file evaluated with a recorder on, sites rewritten only when their text prints back on one line, the rest listed; `yo fmt` after). It rewrites (a) a bare `Dyn(…)` type spelling in a value position → `Box(Dyn(…))` (recorded by the R-DYN check in record mode: binding, parameter, field, element, return, wrapper argument); (b) `dyn(v)` of a non-pointer → `dyn(Box.new(v))`; (c) `dyn(Rc.new(e…))`/`dyn(Arc.new(e…))` → `dyn(Box.new(e…))` when the expected type is an owning box (every existing site: their declared types were `Dyn(T)`) — the Rc was only ever the placement or closure-typing spelling, and an inline `Rc.new` has no second handle, so uniqueness is unchanged; (d) `&d`/`&mut d` of a `Box(Dyn)` into a `&Dyn`/`&mut Dyn` slot → `&d.*`/`&mut d.*`. It **lists** for a hand rewrite: `dyn(h)` over an `Rc`/`Arc`-typed variable (the user chooses `Rc(Dyn(T))` or `dyn(Box.new(…))`), `Rc(Dyn(T)).new(…)` (6 sites), every `downcast(` site (103), and multi-line sites. Its cli case: `tests/cli-cases/fix-migrate-dyn-box/`.
6. Tests of the new forms (Q7's list), under the tree binary; the legacy forms keep passing.

**The sweeps.** (i) v0.2.76, after Gen A merges: `yo fix ./tests ./docs ./.github --exclude tests/cli-cases --migrate dyn-box`, the cli fixtures by hand with their goldens re-recorded, the skills and instruction files, both language docs (`DYN_DESIGN.md` rewritten: the "Reference-Semantics Type Requirement" and "Reference Counting for Dyn" sections go; "Construction", "Ownership", "downcast", "Upcasting" rewritten to the table of Q2). (ii) v0.2.77, first PR after the seed bump: `yo fix ./std ./src --migrate dyn-box` plus the hand list, REGENERATED on the tip (it collides textually with the deref adoption and part B's sweep; never hand-merged — lane76's rule). `AnyError :: Box(Dyn(Error, Clone))`, or `Box(Dyn(Error))` if D43-Q2 has landed by then (independent: `Error.source -> Option(&Dyn(Error))` is spelled identically under both models).

**Gen B — one compiler PR right after sweep (ii), before the retirement PR.** `dyn_legacy_value_spelling` deleted: a bare `Dyn(…)` in a value position is E0619, `dyn(v)` of a non-pointer E0620 (both with `yo explain` entries, en + zh-CN, and the per-site repair, which stays after the mode retires, as E0401's does); the lend-the-payload rule deleted (`&d` into a `&Dyn` slot is E0601 with the help `&d.*`); the dead arms of items 2 and 3 deleted; `is_boxed_type`'s dyn arms, `_unwrap_box_for_method_lookup`, `_unwrap_box_concrete` deleted; `is_dyn_type`'s 60 readers reread for "value" assumptions (`type_is_move_only`'s DynT arm, `size_of`'s DynT arms at utils.yo:3271/3477 become E0619). `__yo_rc_cell`/`__yo_arc_cell`/`__yo_box_cell` stay until the S3 is fixed (they serve the recognized closure forms, not the deleted auto-box). Tests: the error rows, the Observation-2 row.

**Temporary names, stated:** `dyn_legacy_value_spelling` (Gen A → Gen B), `--migrate dyn-box` (Gen A → the retirement PR), `__yo_box_cell` (Gen A → the S3 fix, with its two siblings).

Confidence: 0.85 (the generation shape is forced by `p2`; the alias trick is the one the `if`→`cond` and `handle-ctors` Gen As used).

---

## Q6 — Placement: Gen A + the mode + the tests/docs sweep in v0.2.76 as a STRETCH after the two hard gates; the std/src sweep + Gen B in v0.2.77 before the retirement PR; a stated fallback that costs no release

- **v0.2.76 (cut ~2026-11-09; FORCED #3, last migrations).** Gen A, `--migrate dyn-box`, and sweep (i) are added to the row AFTER N1e-2b and N1f-2 (HARD, the seed gates of G2 — VERDICTS-25 Q1) and alongside G1/P1/N2c. **Not a hard gate:** making it one would risk the two gates that are, four days before the cut, for a piece whose only seed-gated content is "the seed accepts the new spellings" — which is needed by the std/src sweep but by no other v0.2.77 item. If it lands: README stage 2 (§5f decision 29, binding on v0.2.76) adds `--migrate dyn-box` to its list, and the v0.2.77 retirement PR deletes it with the rest. The `--migrate` mode count in the v0.2.76 row's retirement list grows by one (`dyn-box`); the release count stays 10.
- **v0.2.77.** Sweep (ii) as the first PR after the seed bump (before the deref adoption's regeneration, or regenerated with it); Gen B next; then G2's PRs, the parser PR, the retirement PR last (deleting `dyn-box`). Nothing in VERDICTS-25's order moves.
- **Fallback if Gen A misses v0.2.76:** Gen A + the mode + sweep (i) are v0.2.77's first PRs; sweep (ii) + Gen B + the `dyn-box` retirement ride v0.2.78 beside G3. The v0.2.77 retirement PR then retires every mode except `dyn-box` (one line in its list and one row in ERROR_DIAGNOSTICS' last-releases table), and the README projects get a **stage 3** on v0.2.77 for `dyn-box` alone — the fallback's whole cost; the count stays 10 (v0.2.78 exists already as G3's release), and "VBD is complete" is said at v0.2.78 instead of v0.2.77.
- **What it does not change.** The D43-Q2 `AnyError`/`Error.source` follow-up (v0.2.76) is independent and order-free. G1's `FnMut` slot rewrites in std spell `Impl(FnMut(…))`, not `Dyn`, so they do not collide. The `sink` deletion is unaffected.
- **Owner.** A new agent, not lane76 (which carries N1e-2b/N1f-2). Gen A is dyn.yo + exprs/dyn.yo + functions/dyn.yo + downcast.yo + the handle codegen + the mode: 3-5 days with its gate.

Confidence: 0.8 on the primary placement; 0.9 on the fallback's cost.

---

## Issue to file (Observation 2): `issues/fixed/2026-11-05-a-dyn-over-a-shared-rc-cell-writes-its-payload-through-a-mut-self-method.md`

```text
**Severity:** S2 — `dyn(h)` over an `Rc(V)` handle whose cell has another live handle gives a `Dyn` whose
`&mut Self` vtable methods write the shared cell's payload, which decision 46 forbids (E0919 for the direct
spelling `h.*.f = v`); a `&` borrow of the payload held through the other handle changes under the write.

Repro (v0.2.75, tmp/p1_shared.yo / p6_dangle.yo in the consult's worktree):
  Bump :: trait(bump : (fn(self : &mut Self) -> unit), get : (fn(self : &Self) -> i32));
  r := Rc.new(Counter(n : i32(0))); r2 := Rc.clone(r);
  (mut(d) : Dyn(Bump)) = dyn(r); d.bump(); d.bump();
  // prints "through d: 2; through r2: 2"; `r.*.n = 1` at the same point is E0919.
Root cause: `evaluate_dyn_value` adopts a `cell_handle_view` payload as the Dyn's data object
(src/evaluator/values/dyn.yo:1581, :1675) and the vtable wrapper hands the method `&mut` of the cell payload
(src/codegen/functions/dyn.yo, the `is_boxed` branch); decision 46's rule is checked only on syntactic
writes through `h.*`.
Fix: decision 49 (VERDICTS-26): `dyn(h)` yields `Rc(Dyn(Bump))`, read-only through the handle, so `d.bump()`
is E0919 — Gen A removes the adoption path; Gen B adds the `comptime_expect_error` row to tests/dyn.test.yo.
```

Also: move `issues/fixed/2026-10-24-dyn-of-a-placed-rc-closure-literal-is-not-typed-from-the-dyn.md` to `issues/fixed/` (fixed by B3's recognizer widening; probe `p4`), adding the counting-allocator row it specifies to `tests/rc_cell.test.yo` and respelling its repro's `rc(` as `Rc.new(`.

---

## Q7 — The decision text (next number: 49; decision 48 is the last in §4)

```markdown
49. **`Dyn(Trait)` is the one unsized type: it lives only behind a
    pointer, the pointer owns, shares or borrows the erased value, and
    `dyn` is the spelled unsizing of that pointer** (maintainer,
    2026-11-05: "`dyn(Box.new(v))` gives `Box(Dyn(T))`, for uniformity.
    In this case I feel `Dyn(T)` is just like the DST in Rust"; the
    advisor's VERDICTS-26). It amends decisions 7 and 44 and closes the
    auto-boxing `dyn(v)` did since Phase 3.
    - **The rule.** `Dyn(T1, …, Tn[, p])` is a pointee, Rust's `dyn
      Trait`. It is a legal type only as the immediate argument of `Box`,
      `Rc`, `Arc`, `Weak`, `ArcWeak`, `&` and `&mut`, as the receiver of
      an `impl(Dyn(…), …)` whose methods take `self : &Self` or
      `&mut Self`, and as the type `type_id`, `downcast` and `upcast`
      name. Anywhere else — a binding, a by-value parameter, a field, an
      element, a payload, a return type, `size_of`, a type argument of any
      other constructor, a generic binder at an instantiation — it is
      E0619. There is no `?Sized`: the confinement is this closed list,
      because Yo has one unsized type and seven compiler-known pointer
      kinds; a user generic instantiated at `T = Dyn(…)` is E0619 with
      the help naming the fat form, as Rust's `T : Sized` default rejects
      it.
    - **`dyn(e)`.** `e` must have a pointer type `P(V)` with `P` one of
      the five constructors or a reference; the result is `P(Dyn(…))`,
      with the trait set from the expected type or from `V`'s `Impl`
      bounds, and `V` must implement every listed trait. `dyn(Box.new(v))
      : Box(Dyn(T))` (Rust's `Box<dyn T>`), `dyn(Rc.new(v)) :
      Rc(Dyn(T))`, `dyn(Arc.new(v)) : Arc(Dyn(T, Send, Sync))`, `dyn(&v)
      : &Dyn(T)`, `dyn(&mut v) : &mut Dyn(T)`. A non-pointer argument is
      E0620, whose help names `dyn(Box.new(v))` and `dyn(&v)`; placement
      is the pointer's own argument, `dyn(Box.new(v, alloc : .Some(a)))`,
      and nothing allocates that the program did not spell. `dyn` of a
      `P(Dyn)` stays the dyn-of-dyn error; the erasure is spelled, never
      coerced (decision 44); a closure literal inside the constructor is
      typed from the expected `Dyn(Fn…)`.
    - **Layout: every form is fat and one allocation.** `Box(Dyn(T))` is
      `{data, vtable}` over the ordinary `Box` block (its header and owner
      record in front of `data`); `Rc(Dyn(T))` / `Arc(…)` / `Weak(…)` are
      `{cell, vtable}`; `&Dyn(T)` is `{data, vtable}`. One vtable per
      (impl, trait set) serves every pointer kind, with the prefix
      `{type_id, size, align, drop_in_place, clone_into}` describing `V`
      alone; the pointer kind manages memory: `Box` drops in place and
      frees through its header, `Rc`/`Arc` decrement and drop in place at
      zero, a reference does nothing. `Rc(Dyn(T))` in one allocation is
      therefore the type's layout, not decision 44's "later
      optimization". `Rc(Box(Dyn(T)))` is a legal, ordinary,
      two-allocation instantiation and nothing converts between the two.
    - **Ownership follows the pointer** (decision 7 restated). `Box(Dyn)`
      is move-only, `.clone()` only when `Clone` is listed (a fresh `Box`
      of the vtable's size and align in `Box.allocator(self)`, decision
      12, filled by `clone_into`); `Rc(Dyn)`/`Arc(Dyn)` are shared and
      read-only through the handle (decision 46: a `&mut Self` slot
      through them is E0919; `make_mut` clones through `clone_into`;
      `try_unwrap` is unavailable); `&Dyn`/`&mut Dyn` borrow under
      decision 43 and are what `&b.*`, `&h.*` and `&mut b.*` produce.
      `b.*`/`h.*` are unsized places: borrowable, never bound, moved,
      assigned or `size_of`'d — one rule replacing decision 44's
      `r.* = dyn(other)` and `swap` carve-outs. Method and call syntax
      auto-deref through the pointer to the vtable (R-PROBE's deref
      step).
    - **`downcast`, by kind.** `downcast(r : &Dyn(T), V) -> Option(&V)`,
      `&mut` → `Option(&mut V)`; `downcast(b : Box(Dyn(T)), V) ->
      Result(Box(V), Box(Dyn(T)))`, `Rc`/`Arc` likewise: the same block
      retyped, the pointer handed back on failure, no copy and no `Clone`
      requirement. **`upcast(p, Dyn(A))`** keeps the pointer kind and
      narrows the vtable, on a shared handle too.
    - **`Send`/`Sync`.** The markers are the list's (decision 38 E).
      `Box(Dyn(…, Send))` is `Send`, `Box(Dyn(…, Sync))` is `Sync`;
      `&Dyn(…, Sync)` and `&mut Dyn(…, Send)` are `Send`; `Rc(Dyn)` is
      neither; `Arc` takes only a `Send, Sync` list. The `Sync` demand on
      a `Dyn(T, Send)` payload and the atomic-payload check are deleted:
      under `Box` ownership `Send` of `V` suffices.
    - **Origins.** `Dyn(T, p)` stays a pointee attribute (`Box(Dyn(Fn,
      p))` is `Box<dyn Fn + 'a>`); `Dyn(T)` without one is `Escapable`.
    - **Rollout.** Generation A (compiler, v0.2.76): the fat forms, the
      pointer-kinded `dyn`, the vtable and handle codegen, `downcast`'s
      forms, `yo fix --migrate dyn-box`, and the private
      `__yo_box_cell`; a bare `Dyn(…)` value spelling and a plain `dyn(v)`
      survive as aliases of `Box(Dyn(…))` / `dyn(Box.new(v))` behind
      `dyn_legacy_value_spelling`, so the seed's tree and swept tests name
      one type; tests, docs, skills and cli fixtures are swept at once.
      Sweep (v0.2.77, on the v0.2.76 seed): std and src, regenerated on the
      tip; `AnyError :: Box(Dyn(Error, Clone))` (then `Box(Dyn(Error))`
      with D43-Q2). Generation B (v0.2.77, before the retirement PR): the
      predicate deleted, E0619/E0620 raised, the lend-the-payload rule,
      the adoption arm, `_create_box_type_via`, `_synthesized_cell_call`,
      `_dyn_target_requires_send`, `is_boxed_type`'s dyn arms,
      `__yo_dyn_retain/release/clone`, the `__yo_rc_alloc` dyn box and
      `__yo_dyn_self_copy` deleted. `__yo_rc_cell`, `__yo_arc_cell` and
      `__yo_box_cell` stay until the open S3 on return adoption is fixed
      (VERDICTS-7 Q1's exit criterion, now three constructors). If
      Generation A misses v0.2.76, each step moves one release and
      `dyn-box` retires in v0.2.78 with the README projects' stage 3.
    - **As built.** (Generation A: PR, date, the emit-diff verdict and
      the allocation-ratchet delta. The sweep: PR. Generation B: PR.)
    - **Tests** (`tests/dyn.test.yo`, `tests/dyn_pointer_kinds.test.yo`
      new, `tests/explicit_allocators.test.yo`, `tests/rc_cell.test.yo`,
      the cli case `fix-migrate-dyn-box`), with the counting allocator:
      `dyn(Box.new(v, alloc : .Some(a)))` puts exactly one block in `a`
      and none elsewhere; `dyn(Rc.new(v, alloc : .Some(a)))` and
      `dyn(Arc.new(…))` one block each; `Box(Dyn(T, Clone)).clone()` of a
      placed box puts its block in `a`; `Rc.clone` of an `Rc(Dyn)` adds
      none; `dyn(&v)` and `dyn(&mut v)` allocate nothing and call through
      the vtable; a plain `dyn(v)` is E0620 with its help, and `yo fix`
      repairs it; a bare `Dyn(T)` binding, field, parameter,
      `Option(Dyn(T))`, `size_of(Dyn(T))`, `swap` at `Dyn` and
      `Rc(Dyn(T)).new(…)` are E0619 each with its help; `dyn(h)` over an
      `Rc(V)` whose cell has a second handle is accepted as `Rc(Dyn(T))`
      and a `&mut Self` slot through it is E0919 (the Observation-2 row);
      `&mut d.*` on a `mut` `Box(Dyn(FnMut))` calls and the state persists;
      `&d` into a `&Dyn` slot is E0601 naming `&d.*`; `downcast(&b.*, V)`
      borrows without a copy on a move-only payload, `downcast(b, V)` hands
      `Box(V)` back or the box on failure, `downcast(h, V)` on an `Rc`;
      `upcast` on a `Box`, an `Rc` and a `&`; `Box(Dyn(T, Send))` crosses
      a spawn and `Box(Dyn(T))` does not; `Arc(Dyn(T, Send))` without
      `Sync` is rejected at the `dyn`; a closure literal inside
      `Box.new`/`Rc.new`/`Arc.new` under `dyn`, with and without `alloc :`,
      is typed from the `Dyn`; `Rc(Box(Dyn(T)))` is accepted and counts
      two blocks; the migration's four rewrites and its hand list on a
      fixture.
```

### Amendments the decision forces (every one, with where)

- **`plans/VALUES_BY_DEFAULT.md`:** decision 7 (L1876) gains "amended by decision 49: ownership is the pointer's"; §3.7 (L872-890) rewritten (the `Dyn` bullet and the retain/release sentence); §3.8 (`Arc(Dyn(Trait, Send))` sharing); decision 44 (L4242-4421): the "Today" bullet, "Owned form, unchanged in shape", the "`&dyn(v)` is also `&Dyn(Trait)`, over a temporary" bullet (deleted: `&dyn(…)` is now `&Box(Dyn)`), "`&Dyn(Trait)` is the borrowed object, not a pointer to the handle" (deleted), "No DST" (rewritten to "one unsized type, no `?Sized`"), "`Rc(Dyn(Trait))` in one allocation (a later codegen optimization)" (deleted), "Phase", and its Tests paragraph (`use(&dyn(v))`, `r := &dyn(v)`, the `swap` row); decision 38's audit route sentence unchanged; `is_bare_callable_into_dyn_fn`'s description in 44's "As built" (the slot is a fat form); §6 gains the phase "Decision 49".
- **`plans/backlog/ALLOCATOR_PLACEMENT.md`:** the coordinator correction (L16-19) and §2.4 (L129-150) replaced by "the cell `dyn` wraps is the caller's pointer: `dyn(Box.new(v, alloc : …))`, `dyn(Rc.new(v, alloc : …))`"; rule 1's "the cell `dyn` synthesizes" (L48-50) and the §3 table row (L160) drop `dyn` from the implicit creations; §7's `dyn` rows become the counter tests above; §8 item 9 keeps its verdict with the new reason (no `Dyn.new`: the pointer constructor places).
- **`plans/backlog/REFERENCES_AND_ORIGINS.md`** L357/369/492: `Dyn(Trait, p)` → `Box(Dyn(Trait, p))` in the examples; the rule text unchanged.
- **`plans/handover/VBD_RELEASE_SCHEDULE.md`:** the v0.2.76 row (Gen A + mode + sweep (i), stretch; the retirement list gains `dyn-box`), the v0.2.77 row (sweep (ii), Gen B before the retirement PR), §5f a decision 30 recording this verdict and the fallback (v0.2.78, stage 3); §7 unchanged unless the fallback fires.
- **Docs, both languages:** `DYN_DESIGN.md` (the four sections named in Q5), `DESIGN.md` (the `Dyn(Fn(...))` closure bullet ~L3175, "Dynamic dispatch" ~L3773-3790, "Use `Dyn`…" ~L3887-3972, the error examples ~L4155-4214, the allocator paragraph ~L3604), `EXPLICIT_ALLOCATORS.md` (~L111, ~L357), `ERROR_DIAGNOSTICS.md` (E0619, E0620, E0618's new text, the last-releases table); `docs/zh-CN/` mirrors.
- **Instruction files and skills:** `yo-syntax.instructions.md` (L339 `(err1 : AnyError) = dyn(ErrA(…))`, L825's `Dyn` parenthetical, L1537 "`dyn` it", L1558-1559 the `FnMut` lines), `yo-design.instructions.md` (19 mentions), `c-codegen.instructions.md` (the vtable prefix), `yo-syntax/syntax-cheatsheet.md` (L263-268, L413-419), `yo-core-patterns/core-patterns-cheatsheet.md` (16), `yo-async-effects/async-effects-recipes.md` (3): every `Dyn(…)` value spelling → `Box(Dyn(…))`, every `dyn(v)` → `dyn(Box.new(v))`, the E0618 sentence, and one new line: "`Dyn` is unsized: behind `Box`/`Rc`/`Arc`/`&` only (E0619); `dyn` takes a pointer (E0620)".
- **E0618** (`src/diagnostics_registry.yo`, the `_mk_explain` entry, en + zh-CN): the slot is `Box(Dyn(Fn(...)))` / `&Dyn(Fn(...))`; the example's `run(dyn(f))` → `run(dyn(Box.new(f)))`; the note "moves it into the `Dyn`'s heap cell" → "into the `Box`". New entries E0619 and E0620 with `diagnostics_registry_examples` rows.
- **`src/expr.yo:539`** and the nine other comments the counts section lists: respelled with the sweep.
- **`issues/`:** the S2 above filed; the 2026-10-24 S2 moved to `fixed/`; the S3 of 2026-10-23 gains the third constructor in its exit criterion.

Confidence on the decision text: 0.85 — it is the model of Q2 in the house format; Gen A's emit-diff fixes the layout sentences' details.

---

## Summary of what changed against the brief and earlier verdicts

- The brief's (A) is adopted in the maintainer's uniform form: `Dyn` is the pointee, the pointer is the type. Decision 44's "no DST" is amended, not overridden: no `?Sized`, one unsized type under a closed rule; its `&d` special case and deferred single allocation are the two things the amendment removes.
- Observation 2 is a real S2 (probe `p1`/`p6`), closed by construction in Gen A.
- The brief's counts are corrected: zero live adoption sites in src/std, zero live `dyn(&…)` sites; 1,625 of src's `dyn(` are `throw` arguments; 187/19/554 type spellings gain `Box(`.
- The 2026-10-24 S2 on `dyn(rc(<closure>, alloc : …))` is fixed on develop (probe `p4`) and should be moved.
- VERDICTS-7 Q1's exit criterion now covers three private constructors (`__yo_box_cell` added).
- VERDICTS-25's v0.2.76/v0.2.77 order is unchanged; this decision is appended as a stretch in v0.2.76 and a forced pair in v0.2.77, with a no-cost fallback to v0.2.78.
