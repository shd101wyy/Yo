# What a closure in a type's argument is, is judged two ways: an `FnOnce` closure passes for `Fn` in an impl's bound, and not for `FnOnce` in a function's

**Severity:** S2 (a right program is refused, and an impl applies where its bound does not hold; no memory error follows)

Found 2026-12-30 while closing `issues/fixed/2026-12-30-a-once-closure-in-a-field-is-called-again.md`.

`mk(f)` gives a `W(F)` in which `F` is the closure's own capture record. What a bound of `F` says is then judged by the place of the bound.

## 1. In the `where` of an impl the kind is not compared

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
W :: (fn(comptime(F) : Type) -> comptime(Type))(struct(f : F));
mk :: (fn(generic(F : Type), f : F, where(F <: (FnOnce() -> usize))) -> W(F))(W(F)(f : f));
Go :: trait(go : (fn(self : &Self) -> usize));
impl(generic(F : Type), where(F <: (Fn() -> usize)), W(F), Go(go : (fn(self : &Self) -> usize)(usize(3))));
ask :: (fn(generic(T : Type), t : &T, where(T <: Go)) -> usize)(t.go());
main :: (fn() -> unit)({
  s := String.from("hello heap string, long");
  w := mk({ s }() => {
    t := s;
    t.len()
  });
  println(ask(&w));
});
export(main);
```

Accepted; `W(F)` has no `Go` there, so this should be E0602. The parameters and the result are compared, and not that an `FnOnce` closure is less than
an `Fn` (`_function_bounds_hold`, `src/evaluator/values/impl.yo`). A body that calls `self.f` is typed again for the instance and refused (E0901,
or E0908 for an `FnMut` closure).

## 2. In the bound of a function it meets nothing

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
W :: (fn(comptime(F) : Type) -> comptime(Type))(struct(f : F, n : i32));
mk :: (fn(generic(F : Type), f : F, where(F <: (FnOnce() -> usize))) -> W(F))(W(F)(f : f, n : i32(1)));
run :: (fn(generic(F : Type), w : W(F), where(F <: (FnOnce() -> usize))) -> usize)({
  { f } := w;
  f()
});
main :: (fn() -> unit)({
  s := String.from("hello heap string, long");
  w := mk({ s }() => {
    t := s;
    t.len()
  });
  println(run(w));
});
export(main);
```

```text
error[E0602]: Type <struct:capture_...> does not implement required trait FnOnce() -> usize.
```

## Direction

One judge for "this type meets this function trait" that knows a capture record: its signature, and its kind (`is_fnonce_capture_struct`,
`type_is_typed_fnmut_closure`). `_closure_call_type` in `impl.yo` has the first half.
