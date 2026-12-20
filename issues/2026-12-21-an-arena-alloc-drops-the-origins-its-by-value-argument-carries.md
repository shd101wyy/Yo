# An arena-shaped `alloc` drops the origins its by-value argument carries: a use-after-free in safe code

**Severity:** S1 — memory safety: safe code reads freed memory. A `&mut(T, self)` result lent through a `&`
receiver that holds an `UnsafeCell` (ZIG_STYLE_ALLOCATORS.A4-lend, landed in #2582) borrows only the receiver,
so a reference that the by-value argument `v : T` carries into the receiver's memory is forgotten: its owner
stays writable and movable while the result reads through it.

- Filed: 2026-12-21, by lane `v91-arena-std` while writing `std/heap/bump.yo` (A4's std half).
- Status: open. Present on develop `425e1e8ea3` (lane arena-c's stage 1 `bin-l1`, built from `f7267d516f`, and
  lane arena-std's stage 1 `bin-b0`, built from `425e1e8ea3`). No std module had the shape before
  `std/heap/bump.yo`'s `Arena.alloc`; any user type of A4-lend's shape has it.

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
`std/heap/bump.yo`'s `arena.alloc(H(r : s.as_str()))` fails the same way. A second shape breaks `&`'s
immutability without freeing anything: with `Tok :: struct(val : i64, prev : Option(&Self))`,

```yo ignore
a := arena.alloc(Tok(val : i64(1), prev : .None));
b := arena.alloc(Tok(val : i64(2), prev : .Some(&a.*)));
match(b.prev, .Some(r) => {
  before := r.val;   // 1
  a.val = i64(99);   // a write through `a` while `r`, a `&` to the same Tok, is live
  after := r.val;    // 99
}, .None => ());
```

is accepted and prints 1 then 99; the same lines over a stack `Tok` (`a := &mut x;`) are E0911 ("`r` borrows
`a` with `&` and is still live").

## Root cause

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) roots the binding at
`projection_call_root_args(rhs, ctx)`: the reference arguments the result origin names, here only `self`
(the cell-lend makes that loan shared). A by-value argument is never a root, which is right for a projection
that cannot store it. A `&` receiver holding an `UnsafeCell` can: the callee writes `v` into memory the result
points at, so every origin `v` carries is reachable through the result. Nothing else catches it: the O3-3
wall (E0909, an origin under an `UnsafeCell` payload) reads the cell's payload type, `_Slot` here and
`std/heap/bump.yo`'s `_State`, which never names `T`. The same holds where the call is not bound by `:=`
(R-CALL's result origin, a holder store `last = .Some(store.put(…))`).

## Fix (a design question, not yet decided)

The result of a cell-lend call must hold the origins its by-value arguments carry, as Rust's
`fn alloc<T>(&'a self, v: T) -> &'a mut T` does through `&'a mut T<'b>`. Where the rule sits, and how a
reborrow through a handle local (`&a.*` above) is rooted, decides whether a chain built in a loop
(`n := arena.alloc(Tok(prev : last)); last = .Some(&n.*);`, accepted today) stays expressible: see the lane
report's `DESIGN QUESTION`. Test: the reproducer's `push_str` and the second shape's `a.val = …` become E0911,
rows in `tests/unsafe-cell.test.yo` and `std/heap/bump.test.yo`, and the chain rows of `bump.test.yo` keep
passing.
