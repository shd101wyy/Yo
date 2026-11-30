# VERDICTS-29 — `Box`'s per-allocation overhead against Rust: the placed bit moves from the cell to the handle; a global `Box` cell is exactly `size_of(T)` bytes, a ZST box allocates nothing, a placed block's owner prefix is the one scheme for every owner

**Binding, 2026-11-06.** Design-only consult on BRIEF-29. Read against `origin/develop` at `142a2f972` (the brief names `8d475cd81`; the `Box`, `Rc`, `Allocator` and `ArrayList` code cited below is the same at both): `std/prelude.yo` L10030-10300 (`Box :: newtype(_cell : *V)` L10054, `_BoxOwner` L10075, `_BOX_PLACED` L10086, `_BoxAlignProbe` L10096, `Box.new` L10115-10160, `_header`/`_owner_span`/`_flags`/`_owner_of` L10163-10183, `allocator` L10190, `Drop` L10206, `_free_cell` L10236, `into_inner` L10250), `Rc` L9720, `Weak` L9931, `Arc` L10329; `src/codegen/types/generation.yo` L940-1115 (`__yo_ref_header_t` = `{uint32_t ref_count; uint16_t type_id; uint16_t borrow_count}`, 8 bytes; `__YO_RC_TAG`, `__YO_ALLOC_PREFIX_SIZE 16`, `__YO_RC_CELL_PREFIX_SIZE 32`, `__yo_alloc_extent_t {size, align}`, `__yo_rc_free`, `__yo_rc_alloc_in`, `__yo_scope_of_object`); `src/codegen/functions/gc_runtime.yo` L371-420 (the weak count lives in the 16 bits of `borrow_count`); `src/codegen/c/collection.yo` L187-215 (the `--allocator` arms) and L477 (`__yo_rc_alloc`); `std/allocator.yo` L185-345 (`ALLOC_PREFIX_SIZE`, `_span`, `_AllocPrefix`, `_stamp`, `Allocator.alloc/realloc/free/owner_of`); `std/collections/array_list.yo` L26-36 (`_CAP_TAG`) and L188-285 (`new`, `with_capacity`, `_placed`, the ZST anchor); `src/codegen/exprs/property_access.yo:446` and `src/codegen/exprs/match.yo:2250` (the two sites that emit a `Box` payload as `(*cell)`), `src/codegen/exprs/drop_dup.yo:438`/`:771` (null checks on an `Option(Box)`); `vendor/mimalloc/include/mimalloc.h:448-454` (`mi_check_owned` and `mi_is_in_heap_region` sit under the header's "Deprecated" banner); `src/codegen/c/allocator_fixed.yo:116`, `:326-327` (the TLSF region is one static array; its `free` bounds-checks); `plans/backlog/ALLOCATOR_PLACEMENT.md` §1 rule 4, §4, §8, §10.1, §11 and "Related: `Box`'s layout"; `plans/backlog/ZIG_STYLE_ALLOCATORS.md` §0, §4, §5; VERDICTS-27 (decision 49: `?Sized`, fat handles, `size_of_val`/`align_of_val`, S1 v0.2.77 / S2 v0.2.78 / S3 v0.2.78-79); `plans/handover/VBD_RELEASE_SCHEDULE.md` rows v0.2.76/v0.2.77. Probes under `~/Workspace/Yo-wt/v0273/fable/probe-29/` (`sizes.yo`, `sizes-mi.yo`, `bins.yo`, `rss_{i64,B24,B64}.yo`, `addrof.yo`, `rust/layout.rs`, `rust/rss.rs`), compiled with the v0.2.75 seed and `rustc 1.97.1`, run inside `nix develop`.

**Standing preferences applied:** the exact model over a patch rule; no migration-cost argument; explicit over cheap; placement is by argument and `Box(T)` is one type (maintainer, 2026-10-24/25); this consult decides a design and its placement, not a performance PR.

---

## Measured facts (separate from the reasoning below)

### Handles (`size_of`, bytes; Linux x86_64)

| | Yo (v0.2.75) | Rust 1.97.1 |
| --- | --- | --- |
| `Box(i64)` / `Box<i64>` | 8 | 8 |
| `Option(Box(i64))` / `Option<Box<i64>>` | 8 | 8 |
| `Rc(i64)`, `Arc(i64)`, `Weak(i64)` | 8, 8, 8 | 8, 8, 8 |
| `ArrayList(i64)` / `Vec<i64>`, `String` | 24, 24 | 24, 24 |
| `Allocator`, `Option(Allocator)` | 16, 24 | (`&Bump` 8; `Global` 0 — documented, not measured: `allocator_api` is unstable) |
| `Box<dyn Fn()>`, `Box<[u8]>` | (decision 49: 16, 16) | 16, 16 |

### Bytes requested per allocation (one `alloc` call each; a placed Yo block asks alignment 16)

| payload | Rust `Box` | Yo global `Box` | Yo placed `Box` | Rust `Rc` | Yo global `Rc` | Yo placed `Rc` |
| --- | --- | --- | --- | --- | --- | --- |
| `i32` (4 B) | 4 | 12 | 28 | 24 | 12 | 44 |
| `i64` (8 B) | 8 | 16 | 32 | 24 | 16 | 48 |
| 24 B struct | 24 | 32 | 48 | 40 | 32 | 64 |
| 64 B struct | 64 | 72 | 88 | 80 | 72 | 104 |
| ZST (`unit`) | **0 — no allocation** | 8 | 24 | 16 | 8 | 40 |
| 1 B struct (`Z`, two `unit` fields; `size_of == 1` in Yo) | — | 9 | 25 | — | — | — |

Containers: `ArrayList(i64).with_capacity(4)` global 32 (= Rust's `Vec::with_capacity(4)` 32); placed 48 (= 16 + 32); `ArrayList(i64).new(alloc : .Some(a))` 16 (prefix only; Rust's `Vec::new_in` allocates nothing).

### What the allocator actually hands out (usable bytes)

- glibc 2.40 `malloc_usable_size`: 8 → 24, 9 → 24, 12 → 24, 16 → 24, 32 → 40, 72 → 72 (a chunk is usable + 8, minimum 32). Rust's 4 and 8 → 24 (same 32-byte chunk as Yo's 12/16); Rust's 24 → 24 (32-byte chunk) against Yo's 32 → 40 (48-byte chunk); Rust's 64 → 72 against Yo's 72 → 72 (both 80-byte chunks).
- The vendored mimalloc (`mi_usable_size`): classes **8, 16, 32, 48, 64, 80, 96, 112, 128, 160** — there is no 24-, 40- or 56-byte bin (`bins.yo`). So: `Box(i32)` 12 → 16 against Rust's 4 → 8 (2×); `Box(i64)` 16 → 16 against 8 → 8 (2×); a 24 B payload 32 → 32 against 24 → 32 (equal); a 64 B payload 72 → 80 against 64 → 64 (+25 %); `Box(unit)` 8 → 8 against nothing.

### 4,000,000 live global boxes, peak RSS (includes the 32 MB `ArrayList`/`Vec` of handles)

| payload | Yo, glibc | Rust, glibc | Yo, mimalloc | Rust, mimalloc (derived from the bins above; not run) |
| --- | --- | --- | --- | --- |
| `i64` | 159.9 MB | 158.5 MB | 100.6 MB | ≈ 64 MB |
| 24 B | 222.1 MB | 158.5 MB | 164.1 MB | ≈ 160 MB |
| 64 B | 347.1 MB | 346.0 MB | 352.6 MB | ≈ 288 MB |
| `Rc<i64>` | — | 158.5 MB | — | — |

### Two facts found on the way

- `addr_of(b.*)` on a `Box(unit)` (and `addr_of(h.*)` on an `Rc(unit)`) emits `((void*)1)`: the compiler's address of a `unit` place is a dummy constant, not the cell (`addrof.yo`, `addrof2.c`). It is the existing rule for unit places, not a `Box` bug; it matters below because that constant has bit 0 set.
- `mi_check_owned` and `mi_is_in_heap_region` are declared under the "Deprecated" banner of the vendored `mimalloc.h` (L448-454).

---

## Q1 — The facts, and the first-pass answer corrected

Confirmed: a global `Box` pays `max(8, align_of(T))` bytes per cell and allocates a ZST payload; a placed `Box` pays `max(16, align) + max(8, align)`; `Rust`'s `Box<T, A>` pays `size_of::<A>()` in the handle, once per handle rather than per block.

Corrected:

1. **"`Box(i32)`: 12 against 4, both in a 16 B class" is wrong under mimalloc.** The vendored mimalloc has an 8-byte bin: Rust's 4- and 8-byte boxes land in it, Yo's 12- and 16-byte cells in the 16-byte bin — a factor of two, and 36 MB of the 100 MB above. Under glibc the two coincide (minimum chunk 32).
2. **The boundary cases are the common ones.** mimalloc has no 24-byte bin, so a 24 B payload costs the same both ways, but a 64 B payload (a typical tree node, a closure environment) costs 80 against 64, and under glibc the 24 B payload costs 48 against 32 (the measured 222 MB against 158 MB). For the dominant `Box` uses — recursive nodes and, after decision 49, `Box(Dyn(…))` — the header is a 20-40 % tax, not a rounding error.
3. **`Rc`'s global cell is SMALLER than Rust's.** Yo's count header is 8 bytes (`ref_count` u32, `type_id` u16, the weak count in `borrow_count`'s 16 bits); Rust's `RcBox` is 16 (`strong` and `weak`, each a `usize`). `Rc(i64)`: 16 against 24. A placed `Rc` pays 32 more (owner 16 + extent 16), not 16: the brief's "32 B prefix" is right and the W3 weak count adds nothing (it lives in the existing header word).
4. **The containers are at parity.** A global buffer is a plain block (Rust's `Vec`); a placed buffer pays the 16-byte prefix; a placed EMPTY list pays one 16-byte block where Rust's `Vec::new_in` allocates nothing — the price of recording an owner the 24-byte handle has no room for.
5. **The root cause is stated correctly but one step short.** Placement not being in the type means ONE bit per box must be stored at run time. It does not mean that bit must be stored in the BLOCK. The containers already store it in the handle (`_CAP_TAG`), and a counted cell stores it in a word it has anyway (`__YO_RC_TAG` in `ref_count`). `Box` is the only owner that bought a word for it.

---

## Q2 — Position: the overhead is a defect of the ENCODING, not of placement-by-argument. The exact model: the placed bit is bit 0 of the `Box` handle's cell pointer; a global cell is `[payload]` and nothing else

### The rule

- **Every `Box` cell is at least 16-byte aligned by construction, so the low four bits of its address are free.** A global cell comes from `__yo_malloc` (16 on glibc, musl, mimalloc and the Windows CRT; 8 on wasi-libc's dlmalloc — bit 0 is free everywhere) or from the aligned family; a placed cell comes from `a.alloc(…, span)` with `span = max(16, align_of(T))`, whose contract (allocator interface v2, ALLOCATOR_PLACEMENT §11.2 "Alignment") is a result aligned to `max(align, 16)`. An allocator that returns a misaligned block already violates its contract.
- **The handle stays `newtype(_cell : *V)`, 8 bytes, with bit 0 of `_cell` = "placed".** `Box.new(v)` stores the payload address; `Box.new(v, alloc : .Some(a))` stores it with bit 0 set. The payload address is `_cell & ~1`; nothing else about the handle changes: `Option(Box(T))` keeps the null niche (a tagged pointer is never 0), `Box` stays a C-transparent newtype, `unique_box_payload_type`'s shape test (`src/types/guards.yo:529`) is untouched, `Send`/`Sync` are untouched (the bit is written once by the constructor and never changes).
- **A global cell is exactly `size_of(T)` bytes: `[payload]`, Rust's allocation.** No flags word, no padding. `_free_cell` for a global cell is `__yo_free(payload)` (or `__yo_aligned_free` above 16).
- **A placed cell is `Allocator.alloc`'s layout: `[max(16, align) prefix ending in {ctx, vtable}][payload]`**, `max(16, align) + size_of(T)` bytes (24 for `i64`, today 32). The drop reads bit 0, then the owner record, and frees `span + size_of(T)` at alignment `span` — the extent is static (`size_of(T)`, or `size_of_val` under decision 49), so no extent is stored.
- **Who reads the bit.** `Box`'s `Drop`, `into_inner`, `allocator`, `Clone` (through `allocator`) in the prelude; and codegen at the sites that project the payload — `b.*`, `b.field`, `b.method()`, `&b.*`, `&mut b.*`, `addr_of(b.*)`, a `Box` pattern — which emit `__yo_box_payload(cell)` = `(T*)((uintptr_t)(cell) & ~(uintptr_t)1)` instead of `(*cell)` (`property_access.yo:446`, `match.yo:2250`; the `drop_dup.yo` sites only compare against NULL and need nothing). A projected reference is a plain pointer afterwards: the mask is paid once per projection, not per use of the reference.
- **Under decision 49** the handle of an unsized `V` is `{ptr, meta}`; the bit is in `ptr`, the extent comes from `meta` (`size_of_val`/`align_of_val`), and `downcast`/`upcast` ("the same block retyped") carry the bit with `ptr`. `Box(Dyn(T))`, `Box([T])`, `Box(str)` follow the one rule with no per-type arm.

### Why this is the exact model and not a trick

One `Box(T)` type is the decided model: placement is a run-time property of each box. A run-time property is information, and the honest question is where ONE BIT of information belongs. It belongs with the owner that must read it — the handle — and the handle has four free bits by the alignment contract the design already relies on. Storing it in the block instead costs a word per global cell for a fact the global cell does not need to know (a global block's identity IS "no record"; that is why rule 4's owner prefix is written only on placed blocks). The containers decided this on 2026-10 for exactly this reason ("one more field would push the object across a malloc size class", `array_list.yo:31-33`), and the counted cell stores its bit in a word the count already occupies. **`Box` is the one owner that put the bit in the wrong place; the verdict makes it follow the rule the other two already follow.** That is one rule for every owner, not a third encoding.

What it costs: one `and` before each payload projection. It sits in front of a load that follows a pointer, is hoisted out of loops by the C compiler (the box is loop-invariant), and is the same instruction every tagged-pointer runtime pays for its heap words. Not measured here; it is below the noise of the 2× memory factor above, and RSS and wall time are not gates in VBD in any case.

### Soundness, item by item (the brief's list)

- **A wrong guess.** There is no guess: the constructor writes the bit, the same type's destructor reads it. A misrouted free is impossible by the same argument rule 4 makes for the prefix.
- **`heap.System` with no ownership query**, a user `GlobalAlloc` (§11.2), the TLSF region: none is asked anything. `GlobalAlloc` keeps its three methods.
- **Dereference cost:** one `and` per projection, as above.
- **`Rc`/`Arc` consistency:** a counted cell keeps `__YO_RC_TAG` in `ref_count` — the same principle (the bit lives in a word that exists anyway), and `__yo_rc_free(void*)` keeps working on a bare cell pointer, which the weak-release path needs. See Q4 for the extent.
- **FFI.** A `Box` is never handed to C as a handle today (no `into_raw`/`from_raw`/`leak` exist in std or tests). The payload's address for C is `addr_of(b.*)` while `b` is alive — untagged by the projection rule. When a raw round trip is added it must be `Box.into_raw(b) -> (*T, Option(Allocator))` and `Box.from_raw(p, alloc)`: a bare `into_raw -> *T` would drop the owner of a placed box on the floor, which Rust avoids only because its TYPE names the allocator. The bare pair is rejected in advance.
- **`unsafe.cast(&b, *T)`** in user code yields the tagged word for a placed box; the cell pointer is private and the doc comment says so (Q6).
- **ZSTs:** Q3.
- **Decision 49's fat handles:** covered by the rule; nothing in S1's compiler half needs a per-type arm.
- **The existing `(void*)1` unit-place constant** must never become a `Box` handle (bit 0 set): the ZST handle is the constant 16 (Q3), and `addr_of(b.*)` on a ZST box keeps emitting whatever the unit-place rule emits, since nothing reads it.

### Rejected

1. **Keep the flags word (status quo).** 8-16 bytes per global cell; 2× for small payloads under mimalloc, +50 % for a 24 B payload under glibc, +25 % for 64 B under mimalloc; the bit stored by the one owner that has nowhere else to put it — except that it does (the handle).
2. **1(b): the global allocator answers `owns(ptr)` at drop.** Unsound as a rule: libc `malloc` has no such query, so `heap.System` cannot implement it and a user `GlobalAlloc` backed by malloc cannot either; mimalloc's `mi_check_owned`/`mi_is_in_heap_region` are deprecated in the vendored header and answer "inside some mimalloc region", not "this live block is mine" (a placed allocator backed by `GlobalAllocator.malloc`, as every counting/logging/failing allocator in the tree is, hands out blocks that ARE in mimalloc's regions); a wrong answer frees a placed block with `free()` — heap corruption. Also every global drop would pay a region lookup. The coordinator's lean is refuted.
3. **1(c): placed allocators answer "is this mine" through a registry.** Every drop, global ones included, walks the registry; an allocator over malloc cannot answer without a per-block record (the prefix again); a registry is global mutable state with a lifetime rule for allocator values that have died. Rejected.
4. **2: an arena or page header found by masking the address.** Only for allocators designed that way; `Box` cannot know the design behind an arbitrary vtable; and it answers "which allocator" only once "is it placed" is already known, which is the bit. Nothing forbids an allocator from using such a header for its OWN bookkeeping behind `alloc`/`free`.
5. **3: `Box(T, A)`, the allocator in the type.** Reverses placement-by-argument (ALLOCATOR_PLACEMENT §8 item 6, maintainer 2026-10-24/25): two types for one thing, `ArrayList(Box(T))` unable to mix, every generic over `Box` gaining a parameter. Rejected again, on the same grounds.
6. **A fat handle** — `{ptr, Option(Allocator)}` (24 bytes) or `{ptr, placed : bool}` (16): paid per copy and per field by EVERY box, global ones included, where Rust's 16-byte `Box<T, &A>` is paid only by the placed type. Worse than the flags word for the common case.
7. **A smaller in-cell header, `max(1, align_of(T))` bytes:** still 8 for every 8-aligned payload, i.e. the common case; the small-payload cases it would help are the ones the handle bit fixes for free.
8. **A high bit instead of bit 0:** the same cost, but it breaks on 32-bit and wasm32 address spaces and on pointer-authentication ABIs; bit 0 is free by the alignment contract everywhere.

Confidence 0.9 on the position; 0.85 that the two codegen sites plus the prelude are the whole change (the implementer greps `is_unique_box_type`/`unique_box_payload_type` in `src/codegen` and the pattern paths once more).

---

## Q3 — ZST payloads: a global `Box` of a zero-sized type allocates nothing; a placed one allocates the owner prefix only

- **Rule.** When `size_of(T) == 0` (or `size_of_val(v) == 0` under decision 49), `Box.new(v)` allocates nothing: `_cell` is the dangling constant `16` (non-null, bit 0 clear, aligned for every ZST, which is 1-aligned — Yo has no over-alignment attribute), `drop_in_place` runs the payload's `Drop` if it has one (a ZST can implement `Drop`), the free is skipped, `into_inner` reads zero bytes, `allocator` answers `.None`. This is Rust's rule (`Box::new(())`: 0 allocations, measured). `Box.new(v, alloc : .Some(a))` for a ZST allocates `max(16, 1) = 16` bytes — the prefix alone — because the owner must be recorded and the handle has no room: the same rule as `ArrayList.new(alloc : .Some(a))`'s prefix-only block, and `allocator` answers `.Some(a)`. Rust's `Box::new_in((), a)` allocates nothing because `a` is in the handle; Yo's placed ZST box pays 16 bytes, by the same accounting as Q4.
- **Why it matters beyond `Box(unit)`.** Under decision 49, `dyn(Box.new(f))` over a CAPTURELESS closure boxes an empty environment: with this rule it is a two-word handle `{16, vtable}` and no allocation, as Rust's `Box<dyn Fn()>` of a non-capturing closure. The vtable's `size` of 0 makes the drop skip the free under the one `size_of_val` rule — no special arm.
- **Codegen note.** The C side must emit no `memcpy`/store of zero bytes through the dangling pointer (a `memcpy(p, q, 0)` with an invalid `p` is technically undefined in C11); the prelude's `cell.* = value` for a ZST must lower to nothing, which is the `size_of == 0` case `ArrayList` already handles ("a store writes nothing"). `ArrayList`'s own one-byte ZST anchor (`_zst_anchor`) is a container-local choice tied to `_ptr == .None` meaning "no buffer"; it is not changed by this verdict (a later consistency PR may adopt the dangling constant; not required).

Confidence 0.9.

---

## Q4 — Placed blocks: the 16-byte owner prefix per placed block is the right price and the one scheme; the placed `Rc` extent (16 more) is `__yo_rc_free`'s type-erasure tax and goes once every release path is typed; no fat placed handle

- **The prefix is the model's honest price.** With one type per owner, the allocator a block belongs to is a per-block fact, and `{ctx, vtable}` is the smallest faithful record of a type-erased `Allocator` (16 bytes; a vtable pointer alone cannot name the instance). It is paid once per placed block, by placed blocks only, and it is what makes rule 4 ("frees route by owner prefix") and §4's table true: a free through the wrong allocator is impossible. Rust pays `size_of::<A>()` per HANDLE of the placed TYPE (8 for `&Bump`); Yo pays 16 per placed BLOCK. For `Box` and `Rc` that is one block per handle anyway; for containers it is less than Rust's per-handle cost whenever the handle is copied or stored.
- **"The allocator in the handle" does not fit one type.** A fat placed handle in Yo would have to be fat for EVERY handle (there is one `Box(T)`): 24 bytes per box, global ones included. Rejected (Q2 item 6). An indexed prefix (an 8-byte or 4-byte index into a registry of `Allocator` values) is rejected with 1(c): a registry with lifetime rules.
- **One scheme, stated.** *A placed block carries `Allocator.alloc`'s layout — a `max(16, align)` prefix ending in the owner record `{ctx, vtable}` — whoever owns it (`Box`, `Rc`/`Arc`, the containers). Whether a block is placed is one bit, stored in a word its owner already has: `_capacity`'s top bit for a container, `ref_count`'s top bit for a counted cell, bit 0 of the cell pointer for a `Box`. A global block carries nothing.* `Box` is the only owner changed by this verdict; the other two already comply.
- **The placed `Rc`/`Arc` extent.** The 16 bytes of `{size, align}` before the owner (`__YO_RC_CELL_PREFIX_SIZE 32`) exist because `__yo_rc_free(void*)` is type-erased: the weak-release path and the collector sweep free a cell whose type they do not know. The extent is not placement's price; it is type erasure's. Decision 49 S2 makes `Rc`/`Arc`/`Weak`/`ArcWeak` drops ordinary std code over `?Sized` with `size_of_val`/`align_of_val`, so the handles' `Drop`, `Weak.drop`/`upgrade`, `try_unwrap` and `make_mut` can all free typed. **Position:** after S2, the extent goes — placed `Rc(i64)` 48 → 32 — on the condition that no type-erased release remains: the collector sweep (a dropped feature since W1, `--cycle-collector off`) either frees through the per-`type_id` dispose table it already dispatches by, or keeps the extent until it is deleted. That is L3 in Q5. `Rc`'s 8-byte count header itself is already smaller than Rust's and is not touched.
- **The placed empty list's 16-byte block** stays: it is the same accounting (the owner must live somewhere; the handle is full).

Confidence 0.85 (0.75 on the extent's timing, which depends on the collector's deletion date).

---

## Q5 — Placement in the schedule: L1 compiler half with decision 49 S1 (v0.2.77, seed-safe); L2 std half INSIDE S2's `Box` rewrite (v0.2.78, on the v0.2.77 seed); L3 the `Rc` extent after S2 (v0.2.79, or post-VBD with the collector's deletion)

| PR | Release | What | Seed gating | Gates |
| --- | --- | --- | --- | --- |
| **L1** `codegen: the Box payload projection masks bit 0 of the cell pointer` (`src/` only) | **v0.2.77**, beside decision 49 S1 (order-independent with it; a v0.2.76 landing only if a Tier-1 slot is free before the ~2026-11-09 cut and it delays nothing — v0.2.76's hard gates are N1e-2b/N1f-2/G1, not this) | `__yo_box_payload(p)` emitted at `property_access.yo:446`, `match.yo:2250` and any other `(*cell)` projection of a unique `Box` (grep `is_unique_box_type` in `src/codegen`); the `Option(Box)` null checks unchanged | **Seed-safe:** today bit 0 is always clear, so the mask is the identity; the seed compiles the tree's std and src unchanged | `yo check ./src`; emit-diff of the compiler's own C: only the projection sites differ; fixpoint unchanged; `tests/box*`/`tests/dyn.test.yo`/`tests/explicit_allocators.test.yo`/`tests/rc.test.yo`; `tests/internal/codegen*.test.yo` files that name the two modules |
| **L2** `std: Box's placed bit moves to the handle; a global cell is the payload; a ZST box allocates nothing` (`std/prelude.yo`, the plan section, the doc comment, docs both languages) | **v0.2.78, INSIDE decision 49 S2's rewrite of `Box` over `?Sized`** — one rewrite of `Box`, not two: S2 replaces `size_of(T)`/`_align()` with `size_of_val`/`align_of_val` in `_free_cell` and `Clone`, which is exactly the code L2 rewrites | **Generation B on the v0.2.77 seed** (a seed without L1 would compile the tree's std at stage 1 with tagged pointers its codegen does not mask: stage 1 crashes on the first placed box) | `tests/explicit_allocators.test.yo`: through a recording allocator a placed `Box(i64)` asks `16 + 8` at alignment 16, a placed `Box(unit)` asks 16, a placed `Box(B64)` asks 80, `Box.allocator(b)` answers `.Some(a)`, the drop frees through `a` (its live count returns to 0), `b.clone()` lands in `a`, `into_inner` of a placed box frees through `a`; `tests/debug_allocator.test.yo` or `tests/allocator.test.yo`: a global `Box(i64)` requests exactly 8 and `Box(unit)`/`Box(empty struct)` request nothing (under `--allocator debug`'s tracker if it reports bytes, else a `malloc_usable_size` row guarded to Linux); `tests/dyn.test.yo` (post-S2 spelling): `dyn(Box.new(captureless))` allocates nothing, a placed `dyn(Box.new(v, alloc : .Some(a)))` frees through `a`; `tests/rc.test.yo`/`tests/arc.test.yo` unchanged; **measurement recorded in the plan's "As built":** probe B rerun on the PR binary (expected: `Box(i64)` 100.6 → ≈ 64 MB and the 24 B payload 164 → 160 MB under mimalloc; 222 → ≈ 158 MB for the 24 B payload under glibc); the memory-ratchet job (`scripts/bootstrap/memory-ratchet.tsv`) moves down or holds, never up; fixpoint; fmt with the tree binary |
| **L3** `codegen: a placed Rc cell drops its extent` (`src/codegen/types/generation.yo`, `gc_runtime.yo`; `std/prelude.yo` if the weak path moves to typed frees) | **v0.2.79**, after S2's typed drops; if the collector sweep still needs a type-erased free then, with the collector's deletion (post-VBD) | Codegen writes and reads the extent (`__yo_rc_alloc_in`, `__yo_rc_free`); std reads only `ctx`/`vtable` through `__yo_rc_owner_*`: codegen-only, seed-safe | `tests/explicit_allocators.test.yo`: a placed `Rc(i64)` asks 32 (16 + 8 + 8), a placed `Arc(i64)` 32; `tests/rc.test.yo`/`tests/arc.test.yo`/`tests/weak*.test.yo` placed rows: a `Weak` that frees the cell last frees through the owner; `tests/explicit_allocators.test.yo:`'s cross-thread `Arc` row |

- **Nothing needs to land before S2 to avoid rewriting `Box` twice** — the opposite: L2 is a clause of S2's `Box` rewrite. L1 is the only piece that must precede it, and it is seed-safe, so it can precede by any margin.
- **Not in VBD's count.** Decision 49 is already a post-gate track (VERDICTS-27 Q7; §5f decision 30); L1/L2/L3 ride that track and add no release and no `--migrate` mode (no spelling changes; the layout is invisible to source).
- **The compiler's own `Box` uses** are few (`Box(V)` recursion in types and the AST): the compiler's self-compile is the emit-diff canary for L1 and the RSS canary for L2.

---

## Q6 — Rule text

### For `plans/backlog/ALLOCATOR_PLACEMENT.md`, replacing "Related: `Box`'s layout"

```markdown
### Related: `Box`'s layout (the verdict's §7, maintainer decision 2026-10-24; revised by VERDICTS-29, 2026-11-06)

**The rule (2026-11-06).** Whether a block is placed is one bit, and every owner stores it in a word it already
has: `_capacity`'s top bit for a container, `ref_count`'s top bit for a counted cell, **bit 0 of the cell pointer
for a `Box`**. A global block carries nothing. A placed block carries `Allocator.alloc`'s layout — a
`max(16, align)` prefix ending in the owner record `{ctx, vtable}` — whoever owns it; its drop reads the bit, then
the record, and frees through the owner, telling it the block's size and alignment.

- **`Box(T) :: newtype(_cell : *V)`, 8 bytes.** Every cell is at least 16-byte aligned by construction (`__yo_malloc`
  and the aligned family for a global cell; `a.alloc(…, max(16, align))` for a placed one, whose contract is a
  result aligned to `max(align, 16)`), so bit 0 of the address is free. `Box.new(v)` stores the payload address;
  `Box.new(v, alloc : .Some(a))` stores it with bit 0 set. The payload is `_cell & ~1`, which codegen emits at every
  projection (`b.*`, `b.field`, `&b.*`, `addr_of(b.*)`, a `Box` pattern) and the prelude reads in `Drop`,
  `into_inner`, `allocator` and `Clone`. `Option(Box(T))` keeps the null niche. Under decision 49 the handle of an
  unsized `V` is `{ptr, meta}`, the bit in `ptr`, the extent from `meta`.
- **Global cell: `[payload]`, exactly `size_of(T)` bytes** (Rust's allocation). A zero-sized payload allocates
  nothing: the handle is the dangling constant `16`, the drop runs the payload's `Drop` and frees nothing, and
  `allocator` is `.None`. `dyn(Box.new(f))` over a captureless closure therefore allocates nothing.
- **Placed cell: `[max(16, align) prefix ending in {ctx, vtable}][payload]`**, `max(16, align) + size_of(T)` bytes
  (24 for an `i64`). The drop frees `span + size_of(T)` at alignment `span` through the owner; no extent is stored,
  the size is static (`size_of_val` for an unsized payload). A placed zero-sized payload allocates the 16-byte
  prefix alone, so that `allocator` can answer — the rule a placed empty `ArrayList` follows.
- **A counted cell keeps its 8-byte count header and `__YO_RC_TAG`.** Its placed form also carries a 16-byte extent
  `{size, align}` before the owner (a 32-byte prefix) because `__yo_rc_free(void*)` is type-erased; once decision 49
  S2 types every release path (the handles' `Drop`, `Weak`, `try_unwrap`, `make_mut`) the extent is dropped (L3).
- **Raw round trips.** None exist. When one is added it is `Box.into_raw(b) -> (*T, Option(Allocator))` and
  `Box.from_raw(p, alloc)`; a bare `into_raw -> *T` would lose the owner of a placed box and is rejected.
- **Rejected:** the in-cell flags word (the 2026-10-29 layout: 8-16 bytes per global cell, 2× for small payloads
  under mimalloc, +50 % for a 24 B payload under glibc); asking the global allocator `owns(ptr)` (libc has no
  such query; mimalloc's is deprecated and answers the wrong question; a wrong answer corrupts the heap); a
  registry of placed allocators (every drop pays; malloc-backed allocators cannot answer); an address-masked
  arena header (allocator-specific; answers "which" only after "whether"); `Box(T, A)` (reverses placement by
  argument); a fat handle (paid by every box, placed or not); a smaller in-cell header (still 8 for 8-aligned
  payloads); a high tag bit (breaks on 32-bit, wasm32 and pointer-authentication ABIs).
- **Schedule:** L1, the codegen mask, v0.2.77 beside decision 49 S1 (seed-safe: the bit is clear today); L2, the
  std half, inside S2's `Box` rewrite over `?Sized`, v0.2.78 on the v0.2.77 seed; L3, the `Rc` extent, v0.2.79 or
  with the collector's deletion. Tests and measurements: VERDICTS-29 Q5.

**Measured (2026-11-06, v0.2.75, `~/Workspace/Yo-wt/v0273/fable/probe-29/`; 4,000,000 live global boxes, peak RSS
with the 32 MB handle list):** under mimalloc `Box(i64)` 100.6 MB against Rust's ≈ 64 MB (the 16- against the
8-byte bin), a 24 B payload 164.1 MB against ≈ 160 MB (no 24-byte bin), a 64 B payload 352.6 MB against ≈ 288 MB
(80 against 64); under glibc 159.9 / 222.1 / 347.1 MB against Rust's 158.5 / 158.5 / 346.0 MB. Per cell: a global
`Box(i64)` asks 16 bytes (Rust 8), a placed one 32 (owner 16 + flags 8 + 8); a global `Rc(i64)` asks 16 (Rust's
`Rc<i64>` 24), a placed one 48. A global `Box(unit)` asks 8 (Rust: nothing). (As built: L1, L2, L3 PRs and the
rerun numbers.)

**As built (2026-10-29, branch `vbd/box-layout`)** — the flags-word layout, superseded by the rule above; kept as
the record of what v0.2.73-v0.2.77 ship: …(the existing "As built" paragraph, unchanged)…
```

### For the `Box` doc comment (`std/prelude.yo`, replacing the paragraph "The cell is one allocation: an 8-byte flags word…")

```markdown
/// The cell is the payload and nothing else: a global `Box(T)` allocates
/// exactly `size_of(T)` bytes, as Rust's does, and a zero-sized payload
/// allocates nothing. A cell placed by an `alloc` argument sits behind
/// `Allocator.alloc`'s owner prefix (`std/allocator.yo`), which records the
/// allocator so the drop frees the cell through it, telling it the cell's
/// size and alignment. Whether the cell is placed is bit 0 of the handle's
/// cell pointer — free, because every cell is at least 16-byte aligned — so
/// the handle is one word and the cell carries no header. The cell pointer
/// is private: the payload's address is `addr_of(b.*)`, never a cast of
/// the handle (plans/backlog/ALLOCATOR_PLACEMENT.md, "Related: `Box`'s
/// layout").
```

### For `plans/VALUES_BY_DEFAULT.md` decision 49, one sentence in "The prelude over `?Sized`"

> `Box`'s `Drop` reads the placed bit from the handle's pointer word and the extent from `size_of_val`/`align_of_val`; a global cell is the payload alone, and a `size_of_val` of 0 frees nothing (VERDICTS-29).

---

## Summary of positions

1. The first-pass answer is right on the headers and wrong on the classes: under mimalloc small boxes cost 2×, 64 B boxes +25 %; `Rc` is 8 bytes smaller than Rust's per cell; containers are at parity.
2. The overhead is a defect of the encoding, not of placement by argument: the placed bit belongs in the handle (bit 0 of the cell pointer, free by the 16-byte alignment contract), as the containers' `_CAP_TAG` and the cells' `__YO_RC_TAG` already do. A global `Box` cell becomes exactly `size_of(T)` bytes; a placed one `max(16, align) + size_of(T)`. One `and` per payload projection. 1(b) is refuted (unsound, deprecated API, wrong question); 1(c), 2, 3 and the fat handle are rejected.
3. A ZST box allocates nothing globally (dangling `16`), and the prefix alone when placed.
4. The 16-byte owner prefix per placed block is the right price and the one scheme for every owner; the placed `Rc` extent is type erasure's tax and goes after decision 49 S2 types the release paths.
5. L1 (codegen mask, seed-safe) in v0.2.77 beside S1; L2 (std) inside S2's `Box` rewrite in v0.2.78; L3 (`Rc` extent) in v0.2.79 or with the collector's deletion. Nothing is added to VBD's count; no migration mode.
6. Rule text above, ready to paste.
