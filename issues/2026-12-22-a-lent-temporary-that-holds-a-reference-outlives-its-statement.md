# A lent temporary that holds a reference outlives its statement

**Severity:** S1 — a safe program passes `yo check` and reads a dead stack slot: `w = wrap(&mkf(&b))` keeps a reference to the temporary that holds `mkf`'s result.

Found 2026-12-22 by lane `v92-v122q2`. The v0.2.91 seed and the lane's stage 1 behave the same.

## Reproducers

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

Read from the source, not traced. `is_temporary_operand` (`src/evaluator/utils.yo`) answers false for a call whose type is a reference: "a reference passed on is its own origin". That is right at a `&U` slot, where the reference itself is passed. At a `&&U` slot the call lends the storage that holds the reference, which is a hidden statement local (R-TEMP, `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §3).

## Fix

Open. An operand lent at a slot whose pointee is a reference is a temporary when the operand is a call result by value. Test: both programs in `tests/origins/unsound/` with their expected codes, and a positive control that uses the holder in the same statement.
