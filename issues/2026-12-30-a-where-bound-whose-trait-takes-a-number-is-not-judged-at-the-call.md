# A `where` bound whose trait takes a number is not judged at the call

**Severity:** S3 — a wrong program compiles: a method is called on an instance that its `impl`'s `where` excludes. The body runs another instance's method.

- Filed: 2026-12-30, left over from `issues/fixed/2026-11-13-a-method-call-ignores-a-generic-impls-where-clause.md`.

## Reproducer

`Both` implements `Cap(3)` only, and `Buf(Both, 2)` asks for `Cap(2)`.

```yo
{ println } :: import("std/fmt");
Cap :: (fn(comptime(N) : usize) -> comptime(Trait))(trait(cap : (fn(self : &Self) -> i32)));
Both :: struct(k : i32);
impl(Both, Cap(usize(3))(cap : (self -> i32(32))));
Buf :: (fn(comptime(G) : Type, comptime(N) : usize) -> comptime(Type))(struct(g : G, a : Array(u8, N)));
impl(generic(G : Type, N : usize), where(G <: Cap(N)), Buf(G, N), go : (fn(self : &Self) -> i32)(self.g.cap()));
main :: (fn() -> unit)({
  b := Buf(Both, usize(2))(g : Both(k : i32(0)), a : [u8(1), u8(1)]);
  println(b.go());
});
export(main);
```

It passes `yo check`. Expected: E0610 that names the `impl` and the bound, as for `where(G <: Tag(A))` with a type `A`.

## Root cause

`try_match_generic_impl` (`src/evaluator/values/impl.yo`) binds a value parameter `N` to its type (`usize`) and keeps the number beside it (`g_last_match_binding_vals`). `_param_clause_holds` substitutes types only, so it cannot tell `Cap(2)` from `Cap(3)`. A clause whose trait has an open value argument (`OPEN_VALUE_ARGUMENT`) is therefore not judged.

## Fix direction

Give `_param_clause_holds` the matched values too and compare `trait_instance_key`s, as `_entry_is_of_instance` does.
