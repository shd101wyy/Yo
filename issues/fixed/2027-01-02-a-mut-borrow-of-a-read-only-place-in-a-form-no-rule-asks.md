# A `&mut` of a read-only place is accepted in the forms that no rule asks about

**Severity:** S1 — safe code writes what a live `&` borrow reads: a use after free.

**Status:** fixed (v0.2.100). Found 2027-01-02 by an independent reader of the loan-facts pass. v0.2.99 has the forms of the first list.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
T :: trait(go : (fn(self : &mut Self) -> unit));
impl(
  String,
  T(
    go : (fn(self : &mut Self) -> unit)({
      self.* = String.from("x");
    })
  )
);
f :: (fn(p : &String) -> unit)({
  (z : &mut Dyn(T)) = dyn(&mut p.*);
  z.go();
});
main :: (fn() -> unit)({
  v := String.from("a string that is long enough for the heap");
  r := v.as_str();
  f(&v);
  println(r);
});
export(main);
```

It compiled, and `println(r)` read freed memory. A `&mut` of a place behind a `&` was accepted in:

- `dyn(&mut p.f)` and `unsize(&mut p.a)`, as an argument, a local and a result, and `dyn(&mut rc.*)` of an `Rc`'s payload;
- a labelled argument, `wm(a : &mut p.f)`;
- an argument for a type variable, `l.push(&mut p.f)`, `Box.new(&mut p.f)`;
- a store into a reference field, `h.r = &mut p.f`;
- a capture entry, `{ k : &mut q.* }`, through a local `&` borrow;
- a write through an element that is a `&mut`, `l.*(i).* = v` with `l : &ArrayList(&mut T)`.

Only builds without the tree borrow checker also accepted a `&mut` of a module-level binding declared without `mut`, as a local borrow, the scrutinee of a `match` or the argument of `unsize`, and `l(i).* = v` while another borrow through `l(i).*` is live.

## Root cause

Each form that makes a `&mut` asked the mode question by itself, and these asked nothing. `.*` ended the walk that turns `index` into `index_mut`, so a write through a `&mut` element borrowed the container with `&`. The pass gives an unmarked module-level binding no loan, because nobody writes one, and relied on the evaluator for it.

## Fix

1. The pass refuses every write, move, drop or `&mut` of a read-only place in the finished body (`src/evaluator/loans/modes.yo`): behind a `&` (E0908), in an `Rc`'s or an `Arc`'s payload (E0919), in an unmarked module-level binding (E0917). A form that no rule asks about is refused there, and not accepted.
2. The evaluator asks for the mode where a builtin takes a `&mut` (`dyn`, `unsize`, `upcast`, `downcast`), and for a module-level root in every written `&mut`.
3. A write through a `&mut` element dispatches `index_mut`.
4. The lowering lends the binding of a `&mut` payload that the `match` owns with `&mut` and not with `&`.

Tests: `tests/origins/unsound/read-only-place-lent-mut-*.yo`, and two tests in `tests/internal/loans-explain.test.yo`.
