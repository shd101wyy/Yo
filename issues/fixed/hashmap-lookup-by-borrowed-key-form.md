# Looking up a `HashMap(String, V)` by a `str` (Rust's `Borrow<Q>`) is undecided (OPEN-DESIGN)

**Kind:** design question — an open decision, not a defect. Filed 2026-10-10
from the `plans/backlog/RUST_REFERENCE_PATTERNS.md` audit (§9), checked with
the session carrying the V3b stack: not decided anywhere in the migration.

## The hole

Rust's `HashMap<K, V>::get<Q>(&self, k: &Q) where K: Borrow<Q>, Q: Hash + Eq`
lets a `HashMap<String, V>` be probed with a `&str` and a `HashMap<Vec<u8>, V>`
with a `&[u8]`, with no allocation, because `String: Borrow<str>` promises
the two hash and compare identically.

std's `get` is `(fn(self : &Self, key : &K) -> Option(V))`
(`std/collections/hash_map.yo`), and the same holds for `contains_key`,
`remove`, `entry` and the `Index` impl. A `str`-keyed lookup on a
`String`-keyed map therefore allocates: `map.get(String.from(s))`. The
compiler's own symbol tables (`HashMap(String, …)` throughout `src/`)
pay this on every lookup from a token's text, and so will every ported
Rust program whose maps are keyed by owned strings.

## Options

1. **Status quo**: `String.from(s)` per lookup. Simple, allocates.
2. **A `Borrow(Q)` trait, as Rust**: `impl(String, Borrow(str))`,
   `impl(ArrayList(u8), Borrow(…))` once a byte view exists; `get` (and the
   other probing methods) become generic in `Q`:

   ```yo ignore
   get : (fn(generic(Q) : Type, imm(self) : Self, imm(key) : Q) -> Option(V))
     where(K <: Borrow(Q), Q <: (Hash, Eq(Q)))
   ```

   `K = Q` is the identity impl, so the common call is unchanged. Yo has no
   overloading, so this is one method, not a second `get_str`.
3. **An `Equivalent(K)` trait on the query type** (the `hashbrown`/`indexmap`
   shape): `impl(str, Equivalent(String))` says "a `str` hashes and compares
   like a `String`". Same call surface as 2, the impl lives on the query
   type rather than the key type, and it composes with newtype keys more
   easily (a `Symbol` newtype can declare itself equivalent to `str`).

## Recommendation

Option 3, after V2b (when `String` has a unique buffer and `str` is the
`Copy` view decision 36 made it). It is the Rust-shaped answer with the
impl on the side that knows the equivalence, it needs no new language
feature (a trait bound on a generic parameter), and the identity impl keeps
every existing call site. Until then option 1 stands and the catalog says
so. Not a VBD phase: a std PR with its own benchmark (`check ./src` symbol
lookups before and after).

## Resolution (2026-12-07, STD_RUST_ALIGNMENT P-2, branch `v0286/p2-borrow`)

Decided and built as the recommendation, option 3. STD_RUST_ALIGNMENT §3.3 had named option 2 (`Borrow(Q)`), and the
build found it cannot be written yet: `K.borrow(…)` in a lookup body has to pick the `Borrow(Q)` impl among a
`String`'s two (`Borrow(String)`, the identity, and `Borrow(str)`), Yo dispatches on argument types, the two differ
only in the result, and the `Into`-style selector argument does not reach a blanket impl
(`issues/2026-12-07-a-comptime-selector-parameter-does-not-pick-a-blanket-impl.md`). `Equivalent(K)` dispatches on
its argument `&K`, so it needs nothing new.

- The prelude declares `Equivalent(K)` (`equivalent(self, key : &K) -> bool`) and, for the ordered collections,
  `Comparable(K)` (`compare(self, key : &K) -> Ordering`), the `equivalent` crate's pair (the traits `hashbrown` and
  `indexmap` probe with), each with the identity impl for every type.
- `std/string`: `str` hashes as `String` does, and `impl(str, Equivalent(String))`, `impl(str, Comparable(String))`.
- `HashMap.get`/`get_mut`/`get_key_value`/`contains_key`/`remove`/`remove_entry`, `HashSet.contains`/`remove` take
  `key : &Q, where(Q <: (Hash, Equivalent(K)))`; `BTreeMap.get`/`get_mut`/`contains_key`/`remove` take
  `k : &Q, where(Q <: Comparable(K))`. The identity keeps every existing call; `map.get("name")` on a
  `HashMap(String, V)` allocates nothing.
- The identity impls state no `where(T <: Eq(T))` / `where(T <: Ord(T))`:
  `issues/fixed/2026-12-07-a-blanket-impl-whose-where-names-a-parameterized-trait-of-its-binder-is-never-met.md`.
- Tests: `tests/collections/hash-map.test.yo`, `hash-set.test.yo`, `btree-map.test.yo` (the `Equivalent` and
  `Comparable` tests).
