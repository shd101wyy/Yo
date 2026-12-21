# An arena-shaped `alloc` drops the origins its by-value argument carries: a use-after-free in safe code

**Severity:** S1 — memory safety: safe code reads freed memory. A `&mut(T, self)` result lent through a `&`
receiver that holds an `UnsafeCell` (ZIG_STYLE_ALLOCATORS.A4-lend, landed in #2582) borrows only the receiver,
so a reference that the by-value argument `v : T` carries into the receiver's memory is forgotten: its owner
stays writable and movable while the result reads through it.

- Filed: 2026-12-21, by lane `v91-arena-std` while writing `std/heap/bump.yo` (A4's std half); copied onto
  develop by lane `v91-fix-l-origin` the same day (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`, §8).
- Status: fixed on branch `fix/l-origin-holes` (v0.2.91), before L shipped in a release. Present on develop
  `425e1e8ea3` and `5332db3a3a`.

## Reproducer

`issues/repros/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.yo` (no std arena: a
one-method store of the same shape):

```yo
pragma(Pragma.AllowUnsafe);
{ GlobalAllocator } :: import("std/allocator");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
_Slot :: struct(count : usize);
Store :: struct(_s : UnsafeCell(_Slot));
impl(
  Store,
  new : (fn() -> Self)(Store(_s : UnsafeCell.new(_Slot(count : usize(0))))),
  put : (fn(generic(T : Type), self : &Self, v : T) -> &mut(T, self))({
    s := self._s.get();
    unsafe(s.*.count = (unsafe(s.*.count) + usize(1)));
    p := (*T)(GlobalAllocator.malloc(size_of(T)).unwrap());
    unsafe(__yo_ptr_write(p, v));
    &mut p.*
  })
);
H :: struct(r : &str);
main :: (fn() -> unit)({
  store := Store.new();
  mut(s) := String.from("hello");
  h := store.put(H(r : s.as_str()));
  mut(i) := i32(0);
  while(i < i32(100), {
    s.push_str("0123456789");
    i = (i + i32(1));
  });
  println(h.r);
});
export(main);
```

`yo check` accepts it. Compiled with `--sanitize address` (outside a package, so D11a's spec rule does not
apply to `Store`):

```text
=================================================================
==2218900==ERROR: AddressSanitizer: heap-use-after-free on address 0x734e9d1e0010 at pc 0x5ab3286b14a5 bp 0x732e9abfe9a0 sp 0x732e9abfe160
READ of size 5 at 0x734e9d1e0010 thread T1
```

`h.r` points into `s`'s buffer, and `s.push_str` reallocates it while `h` is live. The same program with
`std/heap/bump.yo`'s `arena.alloc(H(r : s.as_str()))` fails the same way. The second shape first reported
here (`b` links `&a.*`, then `a.val = …` while `b.prev` is read) stores no argument: it is its own issue,
`issues/fixed/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.md`.

## Routes into the cell

Every route by which a value reaches the memory a cell-lend call's result points at (the ruling's §2 rows
1-9). Each program below is a `Store` with the reproducer's shape plus `put_h(self : &Self, v : H) -> &mut(H,
self)` and `put_ref(self : &Self, s : &str) -> &mut(H, self)`; each is accepted by `yo check` before the fix.

| Route | Program | Before the fix |
| --- | --- | --- |
| by-value `v : T`, generic callee | the reproducer | accepted; ASan heap-use-after-free |
| by-value `v : H`, non-generic callee | `h := store.put_h(H(r : s.as_str())); s.push_str(…); h.r` | accepted |
| a `&` argument stored as is | `h := store.put_ref(s.as_str()); s.push_str(…); h.r` | accepted |
| a temporary lent to that `&` argument | `h := store.put_ref(String.from("hello").as_str()); h.r` | accepted |
| a closure argument | `store.put(<a closure borrowing s>)` | rejected at the call: a capture record is not `Sized` at a `Type` binder (E0619), so the route is closed today by accident |
| a `fill : T` of an `alloc_list` | `arena.alloc_list(n, s.as_str())` (`std/heap/bump.yo` only) | the generic route |
| an unbound result | `last = .Some(store.put(H(r : s.as_str()))); s.push_str(…)`; `last` read | accepted |
| a forwarder over its own local | `mk(a : &Store) -> &mut(H, a)` returning `a.put(H(r : t.as_str()))`, `t` its local | accepted (a dangling result) |
| a forwarder over a `&` parameter | `mk(a : &Store, s : &str) -> &mut(H, a)(a.put(H(r : s)))`; the caller writes `s`'s owner | accepted |
| a `&mut` payload | `h := store.put(M(r : &mut x)); x` read while `h` lives | accepted |
| `alloc_dropping` | the arena reads the value again in its destructor, after the result is dead | no rule on the result covers it: `T <: Escapable` (the arena-std branch) |
| a value-typed handle stored in a second handle | `a := store.put(String.from("x")); b := store.put(H(r : a.as_str())); a.push_str(…)`; `b.r` read | accepted |

## Root cause

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) roots the binding at
`projection_call_root_args(rhs, ctx)`: the reference arguments the result origin names, here only `self`
(the cell-lend makes that loan shared). A by-value argument is never a root, which is right for a projection
that cannot store it. A `&` receiver holding an `UnsafeCell` can: the callee writes `v` into memory the result
points at, so every origin `v` carries is reachable through the result. Nothing else catches it: the O3-3
wall (E0909, an origin under an `UnsafeCell` payload) reads the cell's payload type, `_Slot` here and
`std/heap/bump.yo`'s `_State`, which never names `T`. The same holds where the call is not bound by `:=`
(R-CALL's result origin, a holder store `last = .Some(store.put(…))`).

## Fix

Rule U of `plans/backlog/ZIG_STYLE_ALLOCATORS.md` §4.3 (the coordinator's ruling
`FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`): the result of a cell-lend call holds what every other argument holds,
each in its own mode.

- `projection_call_root_args` (`src/evaluator/utils.yo`): a cell-lend call (a `&mut` result whose origin names
  an argument passed to a `&` parameter whose type holds an `UnsafeCell`; one helper, `cell_lend_argument`, now
  also used by `_bind_projection_result` and the return rule) makes every other argument a root marked
  `ProjectionRootArg.stored`: a reference argument always, a by-value one when its type holds an origin, closure
  loans, a scoped handle or a future. Every reader of the list gets them: R-CALL (an unbound result), call
  operands and chain leaves.
- `_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`): a stored root contributes
  `origin_of(arg)`, each place registered as its own entry under the binding's name before the cell-lent entry
  (which must stay the newest); a temporary among them is E0911 (R-TEMP).
- `_projection_call_root_error` (`src/evaluator/builtins/ptr-fns.yo`): a stored root's held places are judged
  in every mode; a place of the forwarder's frame is E0912, a parameter's passes (its caller holds it).

## Verification

`tests/unsafe-cell.test.yo` ("What a cell-lent `&mut` result holds"): `uc_u_generic_by_value` (the
reproducer), `uc_u_plain_by_value`, `uc_u_reference_arg`, `uc_u_reference_arg_temporary`, `uc_u_forwarder_holder_caller`,
`uc_u_after_another_arg`, `uc_u_unbound_result`, `uc_u_forwarder_own_local`, `uc_u_forwarder_caller`,
`uc_u_mut_payload` and `uc_u_handle_payload` are accepted by develop `5332db3a3a` and rejected after; the two
`U:` tests (the write after the result's last use, a second result beside a `&mut` payload, a forwarder over a
`&` parameter or a by-value holder parameter, a loop-local root that dies with its result) pass before and after. The ASan pair
`tests/origins/unsound/l-origin-cell-lend-stores-a-by-value-argument{,-pos}.yo`: the negative is a
heap-use-after-free before and E0911 after; the control runs clean.
