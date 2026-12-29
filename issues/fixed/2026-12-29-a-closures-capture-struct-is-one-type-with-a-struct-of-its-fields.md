# A closure's capture struct is one type with a struct that has its fields

**Severity:** S2

A valid program does not compile. v0.2.95, v0.2.96 and develop
at `62a402d374` have it.

## Reproducer

`issues/repros/2026-12-29-a-closures-capture-struct-is-one-type-with-a-struct-of-its-fields/main.yo`
(two modules, no test runner). In one module:

```yo
{ println } :: import("std/fmt");
G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : i32));
Sink :: trait(put : (fn(self : &Self) -> i32));
impl(G(i32), Sink(put : (fn(self : &Self) -> i32)(self.n)));
main :: (fn() -> unit)({
  n := i32(3);
  (h : Box(Dyn(Fn(x : i32) -> i32))) = dyn(Box.new((x : i32) => (x + n)));
  (d : Box(Dyn(Sink))) = dyn(Box.new(G(i32)(n : i32(41))));
  println(`${h(i32(1))} ${d.*.put()}`);
});
export(main);
```

```
error[E0601]: Cannot unify incompatible struct types: "<struct:capture_14009013925650540376>" and "G(i32)"
  --> tmp/two/one.yo:8:38
```

With the two `Box.new` lines in the other order the evaluator accepts and the C
does not compile (`-Werror=incompatible-pointer-types`):

```
error: incompatible pointer types returning '__yo_t_...' from a function with result type '__yo_t_...'
```

Found as two test files that pass alone and fail in one program:
`dyn(Box.new((x : i32) => (x + n)))` in one, `dyn(Box.new(G(i32)(n : i32(1))))`
in the other.

## Root cause

A capture struct has no name and no type constructor. `_compat_impl`
(`src/types/compatibility.yo`) compared two capture structs by id, and a capture
struct with any other struct field by field. So it was identical to an instance
`G(i32)` whose one field has the capture's name and type, and the compile-time
call memo answered `Box(V)` or `Rc(V)` with the other's instance.

A struct declared as `S :: struct(n : i32)` was not affected: a named
declaration is told apart from an anonymous struct.

## Silent wrong behaviour

None was found. The two types have their own C types, so every mix the
evaluator accepted was a pointer mismatch, which every `yo compile` turns into
an error. Tried: a `Drop` and a `Clone` impl on `G(i32)` beside a closure of its
shape, the closure behind `Dyn(Fn, Trait)` where only `G(i32)` implements the
trait (E0602, on the captures), and `G(Rc(i32))` marked `Send`/`Sync` beside a
closure capturing an `Rc(i32)` behind `Arc(Dyn(Fn, Send, Sync))` (E0602).

## Fix

In `_compat_impl`, under the identity rule, a struct whose id is `capture_<id>`
is compatible with that id alone. The older rule for two capture structs is the
same arm.

The flow rule still compares fields. A closure literal of a generic function has
a capture id per specialization, and the lowering compares one with another:
with the rule under flow too, `tests/origins/facts/review/result-holds-none-closure-wrapper.yo`
was refused (E0912).

## Test

`tests/closure-capture-identity.test.yo` (both orders). Before the fix the file
does not compile (E0601).
