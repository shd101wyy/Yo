# A result `Tuple(&(K, self), &(V, self))` is conflated with an iterator's `Tuple(&(K, p), &(V, p))`

**Severity:** S2 — a std signature that spells its result's origin as `self` breaks an unrelated iterator of the same element types later in the module (E0923); std spells `HashMap.get_key_value`'s result without an origin instead.

**Fixed (2026-12-31):** with `HashMap.get_key_value` spelled `Option(Tuple(&(K, self), &(V, self)))` in a copy of std, `yo check tests/collections/hash-map.test.yo --test-bodies` passes with yo-b1d; the repairing commit was not identified. No test: the fault needs that std spelling.

Found 2026-12-08 by lane v86-p1p4 (STD_RUST_ALIGNMENT P-1). Seen on the v0.2.84 seed.

## Reproducer

With the P-1 std, change `HashMap.get_key_value`'s result to spell its origin, as `get` does:

```yo ignore
get_key_value : (fn(self : &Self, key : &K) -> Option(Tuple(&(K, self), &(V, self))))({ … })
```

then `yo check tests/collections/hash-map.test.yo --test-bodies`. The test that calls `m.get_key_value(&key)` on a
`HashMap(String, String)` checks; the NEXT test, `m.keys().next()` on another `HashMap(String, String)`, fails:

```
error[E0923]: Cannot return a value holding `self`: the result is declared `Option(&K)`, whose origin does not name `self`, and a result points only into the places its origin lists.
     --> tests/collections/hash-map.test.yo:1158:18
note: raised here, inside the standard library
     --> std/collections/hash-map.yo:1673:7
```

`hash-map.yo:1673` is `HashMapKeys.next`: `match(self._inner.next(), .Some(kv) => .Some(kv.0), .None => .None)`,
where `kv : Tuple(&(K, p), &(V, p))` from `HashMapIter`. Without the earlier `get_key_value` instantiation, or
with `get_key_value` spelled `Option(Tuple(&K, &V))`, the test checks.

## Root cause (not located)

The two tuple types differ only in the origin names of their reference fields (`self` against the impl's `p`).
The `Tuple(&(String, self), &(String, self))` minted for `get_key_value` is apparently reused for `HashMapIter`'s
`Tuple(&(String, p), &(String, p))` (a type cache keyed without the origin names), so `kv.0` reads as
`&(String, self)` inside `HashMapKeys.next`, whose declared result names `p`. The same family as
`issues/2026-11-09-a-callers-local-named-like-an-impls-origin-breaks-the-methods-result.md`.

## Consequence

`HashMap.get_key_value` keeps an elided result `Option(Tuple(&K, &V))`, which roots the pair in the key argument
too: `m.get_key_value(&`k`)` with a temporary key cannot be bound (E0911); bind the key to a local first. Rust's
signature roots it in `self` only. The fix spells `Option(Tuple(&(K, self), &(V, self)))` and adds the two-test
sequence above to `tests/collections/hash-map.test.yo`.
