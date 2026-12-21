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

What is rejected, correctly:
- The same read through a `&self` method that spells the origin in its result (`get_link : (fn(self : &Self) -> Option(&(Node(p), p)))`).
- A read out of a LOCAL cell (`c := Cell(Option(&(i32, x))).new(...)`, `r := c.get().unwrap()`, then `x = 2`).
- An `Option` built from the handle itself (`b := Option(&(i32, arena)).Some(a)`).

## Root cause

Traced on 2026-12-21 (lane `v91-fix-k1-origins`). The handle is not the cause: the direct read `o := n.link` and an elided holder's `o := h.r` (`h := H(r : &x)`) are accepted too, without the pragma, on K1's stage 1 and the v0.2.90 seed. Two defects in `src/evaluator/utils.yo` combine:

1. **A field read gets no look-ahead.** `local_borrow_may_bind_projection_stmt` arms the look-ahead only for a `:=` whose right-hand side is an atom or a non-infix call. A field read (`h.r`, `a.link`, `a.*`) is an infix `.`, so `bind` registers `o`'s roots with the statement-local range (`last_use` is the binding itself): `o` freezes nothing past its own statement, whatever its roots. (`YO_DEBUG_N2B`: `bind o: roots=[x(imm)]`, then `registered; range last_use=<decl>`.)
2. **A field's spelled origin is resolved in the wrong scope.** R-FIELD (`_origin_field_into`) reads the field type's origin names and resolves them in the reader's environment. A field type keeps its constructor's origin parameter (`link : Option(&(i32, p))`), which the receiver's instance binds (`n : _N(arena)` binds `p` to `arena`). Resolved as written, `p` names nothing in `main`, so `origin_of(n.link)` and `origin_of(a.link.get())` are empty (renaming the local to `p` makes the root appear). The cell form is a call, so it is armed; this half alone accepts it.

The method form is rejected because its result type spells the origin in the method's signature, which the call substitutes.

## Test

`issues/repros/2026-12-21-k1-cycle-reset-live.yo` expects E0911. It moves back to `tests/origins/unsound/k1-cycle-reset-live.yo` with the fix, together with a row for the field form above.
