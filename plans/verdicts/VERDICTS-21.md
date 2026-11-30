# VERDICTS-21 — D43 N2c scope (Q-B): lifting the container wall

**Binding, 2026-11-05.** Read against develop `5aa0e1800`: `plans/backlog/REFERENCES_AND_ORIGINS.md` O2/O3/O6/O7 and §7 ("Flow inference at a `&mut` lend", "A local's flow set after a `&mut` lend"), `plans/handover/D43_STEP3_N2_DESIGN.md` T7/T8/§3, `src/types/utils.yo:806-934`, `src/diagnostics.yo:296-334`, the 17 N2c rows in `tests/origins/corpus.tsv`, `std/collections/{array_list,deque,hash_map}.yo`.

## 1. Option 1, with one amendment: the rule fires at a `&mut` LEND, not at a `&mut`-receiver call

Five of the 17 rows lend the container to a FREE function (`_push(&mut out, &x)`: push-spelled-shared, push-outside-union, push-elided-unrelated, elided-container-lent-mut, -then-write). A receiver is just the first `&mut` argument. The rule:

For every `&mut`-lent argument A whose pointee type carries origin arguments p1..pn (`ArrayList(&(U, p))`, `HashMap(&(K, p), &(V, q))`):

- A spelled bound: pi is ground and invariant (O3-3). Every other argument whose SUBSTITUTED type names pi must coerce ⊆ pi, else E0925.
- Flow-inferred: pi is an inference variable (§7), solved as the union of the origins of every argument whose substituted type names pi; the solution is written back to A's flow set (§7, "after a `&mut` lend").

A `&`-lent argument's pi is covariant (O3-3, "a `&`'s pointee"): solved as a union for the call, never written back, since nothing is stored through it. That is what accepts `contains(&out, &r)` and `map.get(&k)` with unrelated keys (O2's `depends(self : ())` default) and rejects `_push(&mut out, &x)` against a spelled `{y}` — both from one rule, no container-specific code. Option 2 would hardcode a container in the evaluator; AGENTS.md forbids it, and Deque is the proof the rule is type-driven.

## 2. Soundness for the other method shapes

Sound: the callee is checked at its instantiation (return rule, place writes, O3-3), so the signature is the whole contract and the caller needs nothing else. By shape:

- Moves out (`pop`, `remove`, `swap_remove`, `take`, `get`, `first`/`last`): the result is `T := &(U, p)`; the binding carries the bound (spelled) or the current flow set (inferred). Conservative, sound.
- Rearrangement (`swap(i, j)`, `reverse`, `sort`, `truncate`, `clear`): no argument names p; nothing joins.
- Two containers (`append(&mut a, &mut b)`, `extend(&mut a, b)`): one p on both, the variables unify, both flow sets become the union. `extend_from_ptr(src : &*T)`: `*&(U, p)` names p; joins.
- Closure slots (`with`, `retain`, `entry`'s body): the slot's substituted type names p; the literal is checked with p GROUND (the spelled bound, or the solution from the direct arguments) — never an inference variable inside a literal (O2's rigid rule). A store `v.* = &z` inside needs z ⊆ p; widening is spelled. The literal's captured origins join A's flow set.
- Iterators: `iter(&self) -> ArrayListIterPtr(T)` carries p and `self` (O2's elided result); `into_iter(self)` carries p by Q1's by-value rule; `next -> Option(T)` is a move-out.
- `AllowUnsafe` std bodies are the trust boundary, as Rust's `unsafe`: N2c audits ArrayList and Deque that every buffer write goes through `?*T`. Not a checker obligation.

HashMap: the BOUND is per type-argument position by substitution — `insert(&y, &x)` into `HashMap(&(A, x), &(B, y))` fails at `key : &(A, x)`, and E0925 names the position. The LIVE flow set is per binding, a set of (place, mode) pairs: one set per container can only over-freeze, never under-freeze. No map special case.

## 3. Diagnostics: E0925, and no "named wall"

`E0925` is UNION (T7), registered in N2c between E0924 (`src/diagnostics.yo:322`) and E0926 (`:334`): "`&x` carries origin `{x}`, outside the declared origins `{y}` of `out : ArrayList(&(i32, y))`; widen the declaration to `ArrayList(&(i32, (x, y)))` (`yo fix`)". It is O3-3 at a CONTAINER's declared union, where the repair is a widening; E0923 keeps the projection/impl cases.

The named wall gets no code. Methods are specialized per call, so a container whose body fails at `T := &U` fails at THAT method's call with the instantiation trace — `contains(value : &T)` and `entry(key : &K)` hit N1e-2's reference-to-reference phase message (`&&(U, p)`), `HashMap(&A, V)` the missing `Eq`/`Hash` bound. A container-level wall would hide which method is blocked and name a phase instead of a rule. `origin_beyond_n2b` (`utils.yo:806`) narrows to cells (`_origin_shape_is_handle_or_cell` alone; the `Pointer` arm goes); its message keeps only "cell payloads with N2d"; rename to `origin_beyond_n2c`.

## 4. The v0.2.76 test set

- ArrayList: the 17 rows, plus a `pop`/`get`-carries-origin positive, an `append`-joins-both negative, a store-inside-`with`/`retain`-literal negative.
- Deque: `push_back`/`push_front` join, `pop_front` carries, `swap(i, j)` joins nothing, one E0925.
- Fixed arrays, tuples, Option: N2b's inline composites, regression only (`store-widen-mut-pointee`, `push-inside-union`'s `Array(&T, 3)`); add one `Array(&T, 3)` element-write row if none exists.
- Box, RefCell: N2d. HashMap: N3 beside `entry` (`K <: Clone` on `&(A, p)` and `Eq`/`Hash` for references are N1e/N3's); record one N3 row `map-insert-swapped-origins` (E0925) now.
