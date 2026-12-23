# A generic container's spelled-origin value slot is not paired by `lend_through`: its methods store references unchecked

**Severity:** S3 — a wall (E0909) rejects what the planned union rule should; no build accepts the unsound program
(re-triage 2026-12-22, below). Filed as S1: soundness hole: a generic container instantiated over a spelled reference value type accepts a
store of a reference outside its declared union, a second `&mut` lend of the same root while the first is stored, and
a store of a block local whose later read returns stale storage (`OUT: 777`).

Found 2026-12-19 by the v0.2.91 lane `c1` while reproducing the study's unsound corpus row `list-mut-two-pushes`
(`plans/backlog/REFERENCES_AND_ORIGINS.md` §8, `plans/archive/D43_STEP3_N2_DESIGN.md` N2c). `ArrayList(&mut T)` is
still E0909 on this tree, so the row cannot be written yet; the same shape through a user generic container
`Stack(T)` reproduces.

## Reproducer

`tests/origins/unsound/generic-value-slot-spelled-two-mut-pushes.yo` (the `list-mut-two-pushes` shape through a user
generic container at a spelled reference value type):

```yo
Stack :: (fn(comptime(T) : Type) -> comptime(Type))(struct(top : Option(T), n : usize));
impl(
  generic(T : Type),
  Stack(T),
  push : (fn(self : &mut Self, v : T) -> unit)({
    self.top = .Some(v);
    self.n = (self.n + usize(1));
  })
);
main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(st) := Stack(&mut(i32, x))(top : .None, n : usize(0));
  st.push(&mut x);
  st.push(&mut x);
  _ := st.n;
  ()
});
export(main);
```

Stage 1 built from `e32583c442` (the lane's base before merging `de6ba802d7`):

```bash
yo check tests/origins/unsound/generic-value-slot-spelled-two-mut-pushes.yo --std-path ./std
# rc=0, "evaluator OK" — accepted; expected E0911 at the second push.
```

The same gap accepts a store of a block local and returns its dead storage:

```yo
main :: (fn() -> unit)({
  x := i32(1);
  mut(st) := Stack(&(i32, x))(top : .None, n : usize(0));
  {
    y := i32(777);
    st.push(&y);
  };
  match(st.top, .Some(r) => println(`OUT: ${r.*.to_string()}`), .None => println("none"));
  _ := st.n;
  ()
});
```

`yo check` rc=0; compiled with `--optimize 1 --sanitize address --cc clang` and run: prints `OUT: 777`. And an
outside-union store (`Box3(&(i32, x))`, `b.put(&y)` with `y` not in the union) is accepted too (expected E0923;
now walled E0909, see Resolution).

## Root cause

The specialization of `v : T` at `T := &X` is R3's by-value `ValueSlot(&X)`, and two origin
walks do not look through `ValueSlot`:

- `origin_param_names_of` (`src/evaluator/utils.yo`) matches `Reference`, `OriginSet`, `Struct`, `EnumT`, `Tuple`
  and `_ => ()`, with no `ValueSlot` arm: `origin_param_names_of(ValueSlot(&mut(i32, x)))` returned `[]`.
- `_argument_origin_pairs` (`src/evaluator/calls/function.yo`) handles a `Reference` slot specially (a lend roots
  at its place, a reference value pairs its origin) and falls through to `_origin_position_pairs(slot, a_ty)` for
  any other slot; for `slot = ValueSlot(&mut(i32, x))` and a lend `&mut x` (`a_ty` = `i32`, the place's type),
  `_origin_position_pairs(ValueSlot(Reference(...)), i32)` pairs nothing.

`lend_through` step 1 therefore fixes `x` from the receiver `st`'s pointee (`[n2b] lend-through &mut arg st:
place=st atom=true fixed=1`), step 3 computes `w_names = origin_param_names_of(t_slot_pointee(w_slot)) = [x]` and
runs `_lend_through_solve`, but the value argument matches no name: `names_it` is false, the fallback
`origin_param_names_of(&x_slot)` is empty, and `by_type_argument` is false (`w_names` is non-empty). `solved` stays
empty, so no write-back joins `x` into `st` (the second push never meets a loan) and step 2's subset check also sees
no pair (the outside-union store is unchecked). The elided instance `Stack(&mut i32)` rejects the same program
E0911: there `w_names` is empty, `by_type_argument` is true, and `_lend_through_solve` unwraps the `ValueSlot` at
its needle (`src/evaluator/calls/function.yo`, `x_needle`).

## Fix

- `origin_param_names_of` (`src/evaluator/utils.yo`): `Rc(.ValueSlot(op_vs)) => origin_param_names_of(&op_vs.*,
  out, depth + u32(1))`.
- `_argument_origin_pairs` (`src/evaluator/calls/function.yo`): a `ValueSlot` holding a reference recurses into
  the reference arm with the unwrapped slot:
  `Rc(.ValueSlot(av_vs)) => if(t_slot_is_borrow(&av_vs.*), _argument_origin_pairs(arg, &av_vs.*, env, ctx, out_p,
  out_a), _origin_position_pairs(slot, &a_ty, out_p, out_a, u32(0)))`.
- With the value argument paired, the `two-mut-pushes` shape (`st.push(&mut x); st.push(&mut x);`) and the
  block-local store are rejected E0911. The outside-union store `Box3(&(i32, x))` / `b.put(&y)` is still accepted
  by pairing alone: the specialized method slot `v : T` at `T := &(i32, y)` is minted from the argument's type (its
  `type_key` keeps the shape, not the origin), so the argument pairs against a slot spelling its own origin. That
  shape is walled in `_wall_value_slot_outside_container` (`src/evaluator/calls/function.yo`, called from
  `lend_through` step 3 for a ground spelled receiver): a reference argument (a `ValueSlot` holding a reference or a
  plain reference slot) whose origin names — the type's spelled names and the argument's `origin_of` roots, so a
  direct lend, a local binding and a call result are judged alike — are not in `w_names` and not `static` raises
  E0909 with the N2c text naming the minted slot, the container's declared origin and the argument's origin.
- The wall reads the container's declared origins through `lend_through` step 1's fixed map: each spelled name
  stands for the origins the `&mut` argument's type carries at that position, so an impl's `generic(p : Origin)`
  binder (`Keep(p)` at a receiver `Keep(xs)`) is `xs`. A name that no argument fixed and no binding of the body
  resolves is a formal of the callee and is not walled. A plain reference slot stores the reference itself only when
  its own origin is spelled (`v : &(i64, p)`); otherwise it stores only the spelled positions inside its pointee
  (`src : &Keep(p)` does not store `&d`'s own root). Without these two rules the wall rejected ordinary impl-binder
  methods with E0909 (`d.put(&xs(0))`, `c.copy_from(&d)`, `_Slot(a).put(&a)`).

## Resolution

Open. The direct-lend spelling is walled (E0909); the local-variable (`r := &y; b.put(r)`), helper-result (`b.put(pick(&y))`) and capture-list borrow (`ry : &y` stored through a captured `&mut`) spellings are now walled on the argument's origin (E0909, outside the declared union; the same origin inside the union is accepted). C1's union rule replaces the wall.

**Still open on 2026-12-22, in safe code over `ArrayList`:** an argument that is a holder and not a reference passes the wall. `mut(xs) := ArrayList(W(Foo, a)).new(); { b := Foo(n : i32(7)); xs.push(wrap(&b)); }` and then a read of `xs(usize(0)).r.*.n` is accepted (`W(T, p)` is a struct over `&(T, p)`, `wrap(x : &(T, p)) -> W(T, p)`), and is a stack-use-after-scope under ASan. With an elided element type, `ArrayList(&Foo)`, the push is E0911.

## Tests

`tests/origins/unsound/generic-value-slot-spelled-two-mut-pushes.yo` (`expect: E0911`), its positive twin
`-pos.yo` (the holder scoped to the inner block, ASan-clean), and
`tests/origins/unsound/generic-value-slot-spelled-store-outside-union.yo` (`expect: E0909`) with its `-pos.yo`
twin (the union `(x, y)`). The local-variable and helper-result spellings: `generic-value-slot-spelled-store-outside-union-via-local.yo`, `-via-helper.yo` (E0909) and `generic-value-slot-spelled-two-mut-pushes-via-local.yo`, `-via-helper.yo` (E0911), each with its `-pos.yo` twin; `generic-value-slot-spelled-static-arg.yo` (`expect: accept`); `generic-value-slot-spelled-closure-capture-outside-union.yo` (E0909) with `generic-value-slot-spelled-closure-capture-in-union.yo` (accept).

## Re-triage 2026-12-22

S1 to S3. Every program of this doc is rejected on v0.2.91 and on develop at `1ed05e758f`:

- the seventeen `tests/origins/unsound/generic-value-slot-spelled-*.yo` rows answer as they expect (the negatives
  E0909 or E0911, the positive twins accept);
- the block-local store through `Stack(&(i32, x))` is E0909;
- through `ArrayList` at a spelled reference value type (#2601), the block-local store and the closure parameter
  into a capture are E0909, and the two `&mut` pushes are E0911.

What stays open: both `ValueSlot` arms of "Fix" are in (#2586), but a specialized method slot is still minted from
the argument's type, so the wall (`_wall_value_slot_outside_container`), not the union rule, rejects the store.
