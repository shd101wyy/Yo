# A method that consumes a holder cannot return a reference with the holder's origin (`Entry.or_insert`)

**Severity:** S2 — the designed entry API (`m.entry(k).or_insert(v) -> &mut V`) is rejected; std keeps the closure form `m.entry(k, e => …)` and `get_or_insert`.

Found 2026-12-07 by lane v86-p1p4 while scoping STD_RUST_ALIGNMENT P-4 row 8 ("row 8 when a consumed holder can
return its origin"). Seen on the v0.2.84 seed and on develop d52db8f1b. `plans/backlog/REFERENCES_AND_ORIGINS.md`'s
catalog table spells the shape this rejects: `entry(self : &mut(Self, p), k) -> Entry(K, V, p)`;
`or_insert(self, v) -> &mut(V, p)` (Rust's `Entry<'a, K, V>::or_insert(self, V) -> &'a mut V`).

## Reproducer

`issues/repros/2026-12-07-consumed-holder-returns-its-origin.yo`:

```yo
{ HashMap } :: import("std/collections/hash-map");
{ String } :: import("std/string");
Ent :: (fn(comptime(K) : Type, comptime(V) : Type, comptime(p) : Origin) -> comptime(Type))(
  struct(_map : &mut(HashMap(K, V), p), _key : K)
);
impl(
  generic(K : Type, V : Type, p : Origin),
  where(K <: (Hash, Eq(K), Clone)),
  Ent(K, V, p),
  or_insert : (fn(sink(self) : Self, default : V) -> &mut(V, p))(
    &mut self._map.*.get_or_insert(&self._key, default).*
  )
);
entry2 :: (fn(generic(K : Type, V : Type), m : &mut HashMap(K, V), key : K) -> Ent(K, V, m))(
  Ent(K, V, m)(_map : m, _key : key)
);
main :: (fn() -> unit)({
  mut(m) := HashMap(String, i32).new();
  e := entry2(&mut m, `a`);
  r := e.or_insert(i32(1));
  r.* = (r.* + i32(5));
});
export(main);
```

```
error: Cannot bind `r` to `(e.or_insert)(i32(1))`: the projection borrows no argument, so its place has no storage to borrow.
   --> issues/repros/2026-12-07-consumed-holder-returns-its-origin.yo:20:9
```

The chained form `entry2(&mut m, `a`).or_insert(i32(1))` is rejected the same way. The impl and `entry2` check;
only the binding of the result is refused.

## Root cause (not located)

#1846 binds an impl's origin parameter from the receiver's type for a `self : &Self` receiver
(`issues/fixed/2026-11-08-a-method-result-origin-cannot-name-its-impls-origin-parameter.md`). For a `sink(self)`
receiver the result's origin `p` is the holder's, and the holder is consumed by the call, so the binding rule finds
no argument place to root the projection in. The rule has to root the result where the holder's `&mut(…, p)` field
points (the map `m`), as the "holder passed by value" branch of `projection_call_root_args`
(`src/evaluator/utils.yo`) intends for N1e-2 composites; that branch does not reach this case.

## Consequence

STD_RUST_ALIGNMENT §2 row 8 (`Entry(K, V, p)` as a value; `entry(k).or_insert(v) -> &mut V`, `or_insert_with`,
`or_default`, `and_modify`) waits for this fix. The fix adds the reproducer as a test (an `origins` corpus row
with a rustc twin) that checks and runs.
