# A generic method called inside a generic impl's method reuses one instantiation's specialization for every instantiation (invalid C)

**Severity:** S1 (filed as S2) — with struct types the emitted C does not compile; with number types it does, and the call runs the code of another type without a message (see "The wrong value" below).

**Status:** fixed on 2026-12-31 (v0.2.99).

Found 2026-11-27 while gating VERDICTS-78 Q3 PR 1 (`ToString` → `Display`/`Debug`, lane v81-display-pr1): `ArrayList(Option(i32))` rendered through a `Display` impl that called `f.write(value)` failed to compile. Reproduced with the v0.2.80 seed and with the tree compiler, with no std involved.

## Reproducer

`tmp/fixme.yo`:

```yo
Show :: trait(show : (fn(self : &Self, out : &mut Sink) -> unit));
Sink :: struct(n : i32);
impl(
  Sink,
  put : (fn(generic(T : ?Sized), self : &mut Self, v : &T, where(T <: Show)) -> unit)(T.show(v, self))
);
impl(
  i32,
  Show(
    show : (
      (self, out) -> {
        out.n = (out.n + self.*);
      }
    )
  )
);
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), where(T <: Show), W(T), Show(show : ((self, out) -> out.put(&self.v))));
main :: (fn() -> unit)({
  mut(s) := Sink(n : i32(0));
  w := W(W(i32))(v : W(i32)(v : i32(5)));
  s.put(&w);
  _ := s.n;
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o fixme
fixme.c:2152:44: error: passing '__yo_t_5063275384088113671' (aka 'struct __yo_t_5063275384088113671_struct') to parameter of incompatible type '__yo_t_8866777745494437917' (aka 'struct __yo_t_8866777745494437917_struct')
yo: error: compile: C compiler failed (exit 1) on fixme.c
```

`yo check tmp/fixme.yo` reports no error.

## What the C shows

`W(W(i32)).show` calls `put<W(i32)>`, which calls `W(i32).show`, whose `out.put(&self.v)` must be `put<i32>`.
The emitted `W(i32).show` calls `put<W(i32)>` instead, the specialization the OUTER instantiation's call site
resolved to: the one call node `out.put(&self.v)` in the generic impl body is resolved once and that
resolution is reused for the other instantiation.

Controls (same file shape):

- `T.show(&self.v, out)` (type-qualified trait call) instead of `out.put(&self.v)`: compiles and runs.
- `self.v.show(out)` (receiver trait call): compiles and runs.
- The same nesting through two NON-generic types (`L` holding a `P` holding an `i32`): compiles and runs.
- The v0.2.80 seed and the tree compiler fail identically.

So the defect is specific to a call of a method that has its own `generic(...)` parameters, made inside a
generic impl's method body, when the method's type argument depends on the impl's binder.

## The wrong value

Nothing in it needs a generic impl. A method with a binder of its own is enough, reached again at another type
through a second generic function:

```yo
{ println } :: import("std/fmt");
Name :: trait(name : (fn(self : &Self) -> i32));
impl(i32, Name(name : ((self) -> i32(32))));
impl(u8, Name(name : ((self) -> i32(8))));
P :: struct(n : i32);
impl(
  P,
  show : (fn(generic(T : Type), self : &Self, v : T, deep : bool, where(T <: Name)) -> i32)(cond(deep => self.inner(v), true => v.name())),
  inner : (fn(generic(T : Type), self : &Self, v : T, where(T <: Name)) -> i32)(self.show(u8(1), false))
);
main :: (fn() -> unit)({
  p := P(n : i32(0));
  println(`${p.show(i32(5), true)}`);
});
export(main);
```

v0.2.97 prints 32; 8 is right. C converts the `u8` to the `i32` parameter of `show(i32)`.

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) had a guard against endless mutual recursion:
a callee that is being specialized further up the stack was answered with that unfinished specialization. The guard
compared the function's id and the bindings of its impl (`_find_mutual_specializing_info`), not the type arguments of
the call. `put` at `i32` inside `put` at `W(i32)` was therefore `put` at `W(i32)`. The first guess, that
the call node's record is reused, was wrong.

## Fix

The guard is gone. `create_specialized_function_inline` already answers a call whose own specialization is in progress
(`_specialization_in_progress`), by the specialization's id, which holds every type argument. It does so for a
specialization with an empty signature now, too. A recursion whose type grows is E1106 on the method path as well.

## Impact on Q3

`Formatter.write(&v)` / `write_debug(&v)` are generic methods of exactly this shape. The std impls of PR 1
(`Option`, `Result`, `ArrayList`, `Array`) and `derive(Debug)` call the child's own `fmt` / `debug_fmt`
instead, so std nests correctly; a user generic impl that calls `f.write(&self.field)` hits this bug.

## Test

`tests/generic-recursion.test.yo`: a method reached again at another type through one method, two methods and a free
function; methods that call each other at one type, two and three deep; the reproducer's shape over two fields. The CLI
case `a-growing-method-recursion-is-e1106`: a pair of methods whose type grows.
