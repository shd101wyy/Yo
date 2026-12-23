# A borrow of a place that holds a reference is tracked as a borrow of its referent

**Severity:** S1 — a safe program passes `yo check` and reads a dead stack slot: with `r : &Foo` a local, `wrap(&r)` can be returned or stored in an outer holder, and the holder keeps the address of `r`. The program below segfaults at `--optimize 2`.

Found 2026-12-22 by lane `v92-v122q2`, for a lent temporary (`w = wrap(&mkf(&b))`); widened the same day by the v0.2.92 coordinator to a named local. Older than v0.2.91: v0.2.90 accepts the returning programs too. The branch of `v0291/fix-k1-origins` (H2) does not change it.

## Reproducer: a named local

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
W :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(r : &(T, p)));
wrap :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> W(T, p))(W(T, p)(r : x));
esc :: (fn(generic(p : Origin), f : &(Foo, p)) -> W(&(Foo, p), p))({
  r := f;
  wrap(&r)
});
burn :: (fn(n : i32) -> i32)({
  (a : Array(i32, usize(64))) = Array(i32, usize(64)).fill(&n);
  a(usize(3))
});
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  w := esc(&a);
  println(burn(i32(9)).to_string());
  println(w.r.*.n.to_string());
});
export(main);
```

`yo check`: rc 0 on v0.2.90 and v0.2.91. The emitted C returns the address of `esc`'s own local:

```text
struct W { Foo const * const * r; };
... Foo *r = f; W tmp = wrap(&(r)); return tmp;
```

At `--optimize 2` the program ends with a segmentation fault (rc 139). Also accepted: `r := mkf(f)` in place of `r := f`, and, on v0.2.91 only (v0.2.90: E0923), a store from an inner block, `{ r := &b; w = wrap(&r); }` with `w` declared outside. A local that is a value is caught: `{ c := Foo(n : i32(7)); w = wrap(&c); }` is E0911.

Until it is fixed: keep the holder in the scope of the local it borrows.

## Reproducers: a temporary

A store into an outer holder from an inner block:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
W :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(r : &(T, p)));
wrap :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> W(T, p))(W(T, p)(r : x));
mkf :: (fn(f : &Foo) -> &Foo)(f);
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  b := Foo(n : i32(7));
  ra := &a;
  mut(w) := wrap(&ra);
  {
    w = wrap(&mkf(&b));
  };
  {
    z := wrap(&mkf(&a));
    println(z.r.*.n.to_string());
  };
  println(w.r.*.n.to_string());
});
export(main);
```

A return:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
W :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(r : &(T, p)));
wrap :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> W(T, p))(W(T, p)(r : x));
mkf :: (fn(f : &Foo) -> &Foo)(f);
esc :: (fn(generic(p : Origin), f : &(Foo, p)) -> W(&(Foo, p), p))(wrap(&mkf(f)));
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  w := esc(&a);
  println(w.r.*.n.to_string());
});
export(main);
```

Both pass `yo check`. `yo compile --sanitize address --optimize 1 --cc clang`, then run:

```text
ERROR: AddressSanitizer: stack-buffer-overflow
READ of size 8
```

`mkf(&b)` is a `&Foo`. `&mkf(&b)` at the slot `x : &(T, p)` with `T = &Foo` lends the temporary that holds that `&Foo`, so `w.r` points at the temporary. Expected: E0911 at the store and an escape error at the return, as for a lent temporary that owns its value.

## Root cause

Three places dropped the lent slot from the origin (`src/evaluator/utils.yo`):

- **The `=` join.** `_origin_ground_root` replaced a root that is a reference binding by what the binding borrows. For a `&&U` the binding's own slot is what the value points into, so `o = .Some(&rb)` lost it.
- **A generic slot.** `wrap(&r)` with `x : &(T, p)` at `T = &Foo`: `projection_call_root_args` strips the lend marker, so the call's origin could not tell `wrap(&r)` from `wrap(r)` and took what `r` holds.
- **A temporary.** `is_temporary_operand` answers false for a call typed as a reference, which is right only where the reference itself is passed on.

A future that borrows a lent slot (`af(&f, io)`) lost it in the same way, in `_future_value_roots_into`.

## Fix

VERDICTS-127 rule O. An origin entry says when it is a binding's own slot (`LocalBorrowPlace.own_storage`), a call's root argument says when it is lent as storage (`ProjectionRootArg.lends_slot`: the parameter's reference is one deeper than the operand's type), and a lend of a slot that holds a reference contributes the slot, or the statement's temporary, beside what the slot holds (`_slot_lend_into`). No join, return, scope check or static check reads an own-slot entry as the binding's referent. A result that names only the inner reference (`-> &(Foo, q)`, `-> T`) holds only that.

Tests: `tests/origins/unsound/ref-place-*.yo`, every program above and the forms found on the way (a field, an element, a tuple, a box payload, a `cond` arm, a `match` and a `for` binding, a parameter's slot, a future), each with its code, and positive twins.
