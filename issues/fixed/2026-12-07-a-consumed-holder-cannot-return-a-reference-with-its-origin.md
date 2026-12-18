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
Ent :: (fn(comptime(K) : Type, comptime(V) : Type, comptime(p) : Origin, where(K <: (Eq(K), Hash))) -> comptime(Type))(
  struct(_map : &mut(HashMap(K, V), p), _key : K)
);
impl(
  generic(K : Type, V : Type, p : Origin),
  where(K <: (Hash, Eq(K))),
  Ent(K, V, p),
  or_insert : (fn(self : Self, default : V) -> &mut(V, p))({
    { _map, _key } := self;
    &mut _map.entry(_key).or_insert(default).*
  })
);
entry2 :: (fn(generic(K : Type, V : Type), m : &mut HashMap(K, V), key : K, where(K <: (Hash, Eq(K)))) -> Ent(K, V, m))(
  Ent(K, V, m)(_map : m, _key : key)
);
main :: (fn() -> unit)({
  mut(m) := HashMap(String, i32).new();
  e := entry2(&mut m, `a`);
  r := e.or_insert(i32(1));
  r.* = (r.* + i32(5));
  assert(m.get("a").unwrap().* == i32(6), "written");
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

## Fix (2026-12-18, v0.2.91)

Re-probed on develop bee4c4dcb with the v0.2.90 seed (`sink(self)` is gone, so the reproducer takes
`self : Self`, and its `Ent` needs the `where(K <: (Eq(K), Hash))` bounds, E0634): the METHOD form
(`HashMap.entry(self : &mut Self, k) -> Ent(K, V, self)`, then `e.or_insert(v)`) already checked and
ran. Two gaps remained in the checker (neither a rule change), and a std bug of the new API came out
once the checker let it work:

1. **A generic constructor's holder froze nothing.** `_origin_carrying_roots_shallow`
   (`src/evaluator/utils.yo`), the walk that finds what a by-value composite result freezes, reads each
   parameter's mode twice: from the result's spelled origin (`Ent(V, m)` names `m`: mode 0, the lent
   place) and from the generic binders the result holds (`V` is held, and `m : &mut HashMap(K, V)`
   reaches it through its pointee: mode 2, "the pointee's holder, never the argument's own place").
   `_with_binder_mode` let mode 2 win, on the assumption that a spelled 0 and a mode 2 never co-occur;
   they do when the binder is a type argument beside the origin. So `e := entry2(&mut m, k)` froze
   nothing: the consuming call's projection had no root ("borrows no argument"), and, worse, a write or
   a reallocation of `m` while `e` lived was accepted (a hole: `m.len()` between `entry2` and
   `or_insert` checked on the seed; filed on its own as
   `issues/fixed/2026-12-18-a-generic-constructors-holder-freezes-nothing-when-its-result-holds-a-binder.md`,
   S1). Now a parameter the spelled origin names is a root at its own place as well as through its
   pointee (`_call_origin_names_own_place`), for a receiver and for an argument.
2. **A destructured holder's reference field was "a local".** Writing `or_insert` with a move-only key
   needs `{ _map, _key } := self` (Yo has no partial moves). The binder `_map : &mut(HashMap(K, V), p)`
   is a local borrow with no place of this frame, and `_local_borrow_root_error`
   (`src/evaluator/builtins/ptr-fns.yo`) rejected every such binding as E0912. Under a spelled result
   origin it is now judged as the field it came from is (`self._map.*`, `_field_origin_error`): its
   type's origin must be in the result's, so the owned field (`&mut _key`) stays E0912 and a field of
   another origin (`b : &mut(T, q)` under `-> &mut(T, p)`) is E0923. Two supporting pieces came out
   of the same probe: the destructuring binder (`src/evaluator/exprs/destructuring-assignment.yo`)
   sets the bound type with the field's spelled origin (`t_reference_with_origin`), since
   `variable_set_is_ref`/`variable_set_is_imm_borrow` resync the slot's elided reference and drop
   it; and `_held_place_root_error` (`src/evaluator/builtins/ptr-fns.yo`), reached when code
   borrows a place held through the destructured field, uses the same
   `_spelled_reference_binding_error` judgment instead of calling the binding "a local".
3. **A chained entry call cached a stale slot.** `HashMapEntry` first stored the probed bucket
   index from `entry(key)`. A single expression holding two entries of one map
   (`m.entry(a).or_default().* = (m.entry(b).or_default().* + 3)`, accepted by the checker and by
   rustc) evaluates both entries before either insert: the first `or_default` grows the table, and
   the second entry wrote its key at the index the old table had. No slot is cached: `entry` keeps
   only `_map`, `_key`, `_hash`, and each consuming method probes once (`_map._probe(&_key, _hash)`)
   at consume time, in the same expression the entry was made for.

Tests: `tests/origins/impl-origin-result.test.yo` (the reproducer's shape through a generic
constructor, the freeze of the map while the holder and its result live, the destructured field, and
the two neighbors that stay errors); `tests/origins/unsound/` pairs with rustc twins
(`destructured-holder-owned-field-returned`,
`destructured-holder-other-origin-returned`); `tests/collections/hash-map.test.yo` for the entry API
the fix unblocked (STD_RUST_ALIGNMENT P-4 row 8), including the two-entries-on-one-map expression
and `tests/move-only-collections.test.yo`'s `and_modify`.
