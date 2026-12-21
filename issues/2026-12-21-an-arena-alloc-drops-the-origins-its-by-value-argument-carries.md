# An arena-shaped `alloc` drops the origins its by-value argument carries: a use-after-free in safe code

**Severity:** S1 — memory safety: safe code reads freed memory. A `&mut(T, self)` result lent through a `&`
receiver that holds an `UnsafeCell` (ZIG_STYLE_ALLOCATORS.A4-lend, landed in #2582) borrows only the receiver,
so a reference that the by-value argument `v : T` carries into the receiver's memory is forgotten: its owner
stays writable and movable while the result reads through it.

- Filed: 2026-12-21, by lane `v91-arena-std` while writing `std/heap/bump.yo` (A4's std half); copied onto
  develop by lane `v91-fix-l-origin` the same day (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`, §8).
- Status: open. Present on develop `425e1e8ea3` (lane arena-c's stage 1 `bin-l1`, built from `f7267d516f`, and
  lane arena-std's stage 1 `bin-b0`, built from `425e1e8ea3`) and `5332db3a3a`. No std module had the shape
  before `std/heap/bump.yo`'s `Arena.alloc`; any user type of A4-lend's shape has it. L has not shipped in a
  release (v0.2.90 predates it).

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
`issues/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.md`.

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

## Decided fix

Decided by `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21` (rule U): the result of a cell-lend call holds what
every other argument holds, each in its own mode. The rows are in `tests/unsafe-cell.test.yo`.
