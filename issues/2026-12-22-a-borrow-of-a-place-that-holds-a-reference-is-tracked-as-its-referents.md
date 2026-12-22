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

Not traced to a line. What the programs show: at a slot `x : &(T, p)` with `T = &Foo`, `&r` borrows `r`'s own storage, and its origin is taken from what `r` points to. For a temporary there is a second exemption: `is_temporary_operand` (`src/evaluator/utils.yo`) answers false for a call whose type is a reference, "a reference passed on is its own origin". That is right at a `&U` slot, where the reference itself is passed, and wrong at a `&&U` slot, where its storage is lent.

## Fix

Open; the rule is being decided with VERDICTS-122's follow-up (receivers typed by a type parameter), which makes `&&U` borrows common. Tests: every program above in `tests/origins/unsound/` with its expected code, and positive controls that use the holder inside the scope of what it borrows.
