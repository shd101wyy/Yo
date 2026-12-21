# A reference read out through a reference handle does not keep its origin borrowed

**Severity:** S1 — `yo check` accepts a write to a place while a reference into it is still live. The reference was copied out of a field (or a cell) reached through another reference: once the handle's last use has passed, nothing keeps the origin's place frozen. With an arena whose `reset` frees or reuses its slots, or a `String` field in place of the `i32`, the later read is a use-after-free.

**Found:** 2026-12-21, by lane `v91-k1`, through K1's cycle-gate guard `k1-cycle-reset-live` (now `issues/repros/2026-12-21-k1-cycle-reset-live.yo`): `arena.reset()` while `nb := a.link.get().unwrap()` is read afterwards was accepted. The field form reproduces on develop, with the v0.2.90 seed and without cells or K1.

## Reproducer

The field form (seed v0.2.90 and K1's stage 1 both exit 0):

```yo
pragma(Pragma.AllowUnsafe);
_N :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, link : Option(&(i32, p))));
_Ar :: struct(n : i32, m : i32);
impl(
  _Ar,
  node : (fn(self : &Self) -> _N(self))(_N(self)(v : i32(1), link : Option(&(i32, self)).Some(&self.m))),
  reset : (fn(self : &mut Self) -> unit)({
    self.m = i32(0);
  })
);
main :: (fn() -> unit)({
  mut(arena) := _Ar(n : i32(1), m : i32(2));
  n := arena.node();
  a := &n;
  o := a.link;
  arena.reset();
  _ := o.is_some();
});
export(main);
```

`o` holds `&arena.m` (origin `arena`), and `arena.reset()` writes `arena.m` while `o` is live. Expected: E0911 ("`o` borrows `arena` … and is still live").

The cell form (K1): `o := a.link.get()` with `a : &(Node(arena), arena)` and `link : Cell(Option(&(Node(arena), arena)))`, then `arena.reset()`, then a read of `o`. It is also accepted.

The `std/heap/bump` `Arena` form (lane `v91-arena-std`, parked under G1 of `FABLE-PREEXISTING-S1-CUT-RULING-2026-12-21` §3): `b := arena.alloc(_Link(val : i64(2), next : .Some(&a.*)))`, enough further allocations to need a second chunk, `o := b.next`, `arena.reset()`, then a read of `o`. It is accepted, and the read is a heap-use-after-free under ASan, since `reset` returned the chunk `a` lives in. Reproducer: `issues/repros/2026-12-21-arena-reset-live-read-out.yo`. `std/heap/bump.yo`'s module doc, its `reset` doc and the Known gaps of `docs/*/EXPLICIT_ALLOCATORS.md` state the gap until the fix.

What is rejected, correctly:
- The same read through a `&self` method that spells the origin in its result (`get_link : (fn(self : &Self) -> Option(&(Node(p), p)))`).
- A read out of a LOCAL cell (`c := Cell(Option(&(i32, x))).new(...)`, `r := c.get().unwrap()`, then `x = 2`).
- An `Option` built from the handle itself (`b := Option(&(i32, arena)).Some(a)`).

## Root cause

Not traced in the code. In each accepted form the read's root is the handle binding (`a`), a local reference whose own loan of `arena` ends at its last use. The read value's type names the origin `arena`, but the value is not grounded to the places `a` borrows. A method whose result type spells the origin is grounded through its signature, which is why the method form is rejected. The fix is to ground a reference read through a reference handle, whether a field read whole or a call whose result's origin is the receiver's type argument, at the handle's roots, as `_origin_ground_roots` does for a registered borrow.

## Test

`issues/repros/2026-12-21-k1-cycle-reset-live.yo` expects E0911. It moves back to `tests/origins/unsound/k1-cycle-reset-live.yo` with the fix, together with a row for the field form above. `issues/repros/2026-12-21-arena-reset-live-read-out.yo` expects E0911 too; with the fix it becomes a `comptime_expect_error` row in `tests/arena-origin.test.yo`, and the gap text in `std/heap/bump.yo` and both manuals goes.
