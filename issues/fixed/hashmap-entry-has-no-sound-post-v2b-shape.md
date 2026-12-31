# `HashMapEntry` stores a loan of its map: its post-V2b shape (OPEN-DESIGN, answered by decision 43)

**Kind:** design question — an open decision, not a defect. Filed 2026-10-10
from the `plans/backlog/RUST_REFERENCE_PATTERNS.md` audit (§4.5), verdict
supplied by the session carrying the V3b stack (`feat/vbd-v3b-markers-a`).

**Status (2026-12-18, built in v0.2.91, STD_RUST_ALIGNMENT P-4 row 8):** the Recommendation's holder is std's entry API. `HashMap.entry(self : &mut Self, key : K) -> HashMapEntry(K, V, self)` returns a value whose `_map : &mut(HashMap(K, V), p)` is a stored loan; `or_insert`, `or_insert_with` and `or_default` consume it and return `&mut(V, p)`, and `and_modify` returns it. The closure door `entry(key, body)` with its raw-pointer `_map` is deleted. The checker gaps that kept the holder from being written are `issues/fixed/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md` and `issues/fixed/2026-12-18-a-generic-constructors-holder-freezes-nothing-when-its-result-holds-a-binder.md`. The 2026-12-17 status below is the record of the door.

**Status (2026-12-17, the Hylo study, `plans/backlog/HYLO_ADOPTION_CANDIDATES.md` §3.1, N13):** the holder below was never built; std shipped the closure door instead. `HashMap.entry(key, body)` (`std/collections/hash-map.yo`) lends a `HashMapEntry(K, V)` to a synchronous `FnOnce` body as `e : &mut HashMapEntry(K, V)`; the entry's `_map` is a raw pointer to the receiver's slot (`addr_of(self)`), not a stored `&mut` loan, and no `HashMapEntry` outlives the call. Soundness rests on that comment and on the invalidation rule (a rehash inside the body), not on origins. So the Recommendation's `entry(self : &mut Self, k) -> HashMapEntry(K, V, self)` with a loan field is still unbuilt, and the stale "Yo has no borrow object" wording in the std doc comments was updated to say so. What remains open is whether the holder form is wanted at all: the closure form covers `counts.entry(w, e => e.or_insert(0))`, and the gap audit's N13 (scoped borrows) names it only "if the `entry` question finds no library answer", which it did. The Hylo study proposes that N13's trigger become the async mutex section instead (`issues/fixed/2026-12-17-an-early-try-or-return-between-an-async-mutex-lock-and-unlock-leaves-the-lock-held.md`).

## The hole

Rust's `HashMap::entry(k)` returns `Entry<'a, K, V>`, a value that holds
`&'a mut HashMap` and resolves the slot once. std's port
(`std/collections/hash_map.yo`, `HashMapEntry`) is

```yo ignore
HashMapEntry :: (fn(comptime(K) : Type, comptime(V) : Type) -> comptime(Type))(
  struct(_map : HashMap(K, V), _key : K, _hash : u64, _slot : BucketProbe)
);
```

`_map` is a stored loan of the map. It is sound today only because `HashMap`
is still a counted handle. Under VALUES_BY_DEFAULT:

- decision 38 A forbids a borrow in a field, so `_map : &mut HashMap(K, V)`
  cannot be spelled there;
- decision 24's projections (`-> &mut T`) may not be bound, stored or
  returned, so `entry()` cannot hand back a place either;
- once the collections are values (V2b) the field is a **copy or a move of
  the map**, not a loan: `counts.entry(w).or_insert(0)` would mutate a copy.

The only second-class values are closures and futures; there is no
"second-class record" mechanism. `issues/fixed/collection-iterators-have-no-sound-post-v2b-shape.md`
has the same root (a stored borrow of a container in a returned value).

## Options

1. **Closure-taking methods only.** `get_or_insert(k, v) -> V`,
   `get_or_insert_with(k, f) -> V` and `update_with(k, f) -> bool` already
   exist on `HashMap`; `entry()` and `HashMapEntry` are deleted. `or_insert`'s
   `&mut V` result becomes the value out (a copy or a clone) or a `with`-shaped
   body.
2. **(1) plus a `mut` projection form of `or_insert`.**
   `get_or_insert_with(k, f) -> &mut V` (decision 24): usable as a receiver,
   an argument or the left of `=`, never bound — Rust's
   `*map.entry(k).or_insert(0) += 1` becomes
   `map.get_or_insert_with(k, () => 0) = (map.get_or_insert_with(k, () => 0) + 1)`
   or, cleaner, `map.update_or_insert(k, 0, n => n + 1)`.
3. **A second-class record decision**: let a struct declare borrow-mode
   fields (`struct(_map : &mut HashMap(K, V), …)`) that make the value
   second-class under 38 A's structural rule, with A2's return exception
   generalized to values rooted at the callee's own parameters. Decision 39
   recorded this as "for later, not adopted", triggered together with
   decision 37's parked stateful call.

## Recommendation

**Answered by decision 43 (2026-10-10), which is option 3 made general;
since its 2026-10-19 amendment (#1483) the field is `_map : &mut(HashMap(K, V), p)`
with `p` the entry type's origin parameter, `entry` returns
`HashMapEntry(K, V, self)` and `or_insert` returns `&mut(V, p)` —
`REFERENCES_AND_ORIGINS.md` §3's entry row:**
`&T`/`&mut T` are reference types, a struct may hold one as a field
(`REFERENCES_AND_ORIGINS.md` R1, now O4), and a function may return such a struct when
its roots are the function's own parameters (R3, now O3's return rule). So `HashMapEntry` keeps
its shape with the field spelled as what it is,
`struct(_map : &mut HashMap(K, V), _key : K, _hash : u64, _slot : BucketProbe)`,
`entry(self : &mut Self, k : K) -> HashMapEntry(K, V)` returns it rooted at
`self`, `or_insert(self, v) -> &mut V` is a projection, and the
`Occupied`/`Vacant` split stays. The closure-taking methods
(`get_or_insert_with`, `update_with`) remain the short spellings. Lands
with the design note's phase N3; until then `entry` is sound only because
the map is still a counted handle.
