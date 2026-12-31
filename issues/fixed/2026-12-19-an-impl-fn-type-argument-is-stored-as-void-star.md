# An `Impl(Fn(...))` type argument is stored as `void *` while the closure value is its struct: `Option(Impl(Fn(..)))` and `ArrayList(Impl(Fn(..)))` pass the evaluator and fail the C compile

**Severity:** S2 — a program the evaluator accepts fails in the C compiler with a generated-code type error; it fails closed under clang and gcc 14, and under a gcc older than 14 the same C is a warning and a wrong binary.

Found on 2026-12-19 by the coordinator (GLM-5.4, ZCode) while probing U0's by-address rule with a function value kept in a list. It reproduces on develop `de6ba802d7`'s stage 1 and on the v0.2.89 seed, so it is not U0's; U0's stage 1 fails the same way.

## Reproducer

`issues/repros/2026-12-19-an-impl-fn-type-argument-is-stored-as-void-star.yo`:

```yo
{ println } :: import("std/fmt");
_Ctr :: struct(n : i32, tag : i32);
_call :: (fn(generic(U : Type), f : Impl(Fn(s : &U) -> i32), s : &U) -> i32)(f(s));
_call_opt :: (fn(f : Option(Impl(Fn(s : &_Ctr) -> i32)), s : &_Ctr) -> i32)(match(f, .Some(g) => _call(g, s), .None => i32(0)));
main :: (fn() -> unit)({
  c := _Ctr(n : i32(0), tag : i32(7));
  (f : Impl(Fn(s : &_Ctr) -> i32)) = (
    s => {
      s.tag
    }
  );
  (o : Option(Impl(Fn(s : &_Ctr) -> i32))) = .Some(f);
  n := _call_opt(o, &c);
  println(`OUT: ${n.to_string()}`);
});
export(main);
```

Run from the repo root with a stage 1 of develop `de6ba802d7`:

```text
$ yo compile issues/repros/2026-12-19-an-impl-fn-type-argument-is-stored-as-void-star.yo --std-path ./std --cc clang -o r
```

The evaluator passes the file. The verbatim diagnostic of the C compile (clang 21, 2026-12-19):

```text
r.c:2518:185: error: initializing 'void *' with an expression of incompatible type '__yo_t_16296382669681849666' (aka 'struct __yo_t_16296382669681849666_struct')
r.c:2520:85: error: passing '__yo_t_1239316149982903103' (aka 'struct __yo_t_1239316149982903103_struct') to parameter of incompatible type '__yo_t_8040163765307932059' (aka 'struct __yo_t_8040163765307932059_struct')
2 errors generated.
yo: error: compile: C compiler failed (exit 1) on r.c
```

`gcc 14.3.0` reports the two sites as errors of its own (`incompatible types when initializing type ‘void *’ ...`). gcc before 14 makes `-Wincompatible-pointer-types` a warning, so there the binary is built from C that stores a struct where a `void *` is read back.

The same defect behind `ArrayList`, `issues/repros/2026-12-19-an-arraylist-of-closures-is-stored-as-void-star.yo` (`ArrayList(Impl(Fn(s : &_Ctr) -> i32))`, `fs.push(f)`, `fs.pop().unwrap()`):

```text
r.c:2718:14: error: incompatible pointer types initializing 'void **' with an expression of type '__yo_t_2694644219141666015 *' (aka 'struct __yo_t_2694644219141666015_struct *') [-Werror,-Wincompatible-pointer-types]
r.c:2742:28: error: assigning to 'void *' from incompatible type '__yo_t_2694644219141666015' (aka 'struct __yo_t_2694644219141666015_struct')
```

## What already works

- A bare generic parameter, `f : Impl(Fn(s : &U) -> i32)`: `_call(f, &c)` prints `7`.
- A tuple field: `t := (f.clone(), i32(1))`, then `_call(t.0, &c)` prints `7`.
- A struct field spelled with the type is refused by the evaluator: `error: Cannot use Impl(Fn(...)) as a field type`.

## Root cause

Read from the emitted C. The storage a nominal gives a field typed by a type parameter — `Option`'s payload, `ArrayList`'s `_ptr : ?*T` — is emitted as `void *` when the argument is `Impl(Fn(...))`, the erased form. The closure VALUE is emitted as its capture struct, and the parameter it is passed to has a second struct type. The wall that refuses an `Impl(Fn(...))` FIELD sees only a field spelled with the type; through a type argument the same position reaches codegen with two representations of one type.

## Fix

Not fixed here. The surface is the closures plan's P4-1 and P5 (by-value `Impl(FnOnce(...))` and `Impl(Fn(...))` slots; `Option`/`Result` callback slots by value), which either makes the two representations one or has the evaluator refuse an `Impl(Fn(...))` type argument of a nominal that stores it by value, with the field-type diagnostic. Either way the two reproducers compile and print `7`, and are the regression tests.

Related, filed apart: `issues/fixed/2026-12-19-an-option-of-impl-fn-over-a-type-parameter-does-not-unify.md` — the generic parameter that names the same shape does not unify.

## Status (2026-12-30)

A result or a parameter of such a type is refused now (E0644), the first reproducer included. Its case that did not fail closed, a function that returns
`Option(Impl(Fn(...)))`, was an S1: `issues/fixed/2026-12-30-a-function-that-returns-an-option-of-an-impl-fn-calls-its-captured-value-as-code.md`. A local with
a value of a known type runs, `(o : Option(Impl(Fn() -> i64))) = Option(type_of(f)).Some(f)`. Left are locals whose annotation gives the
type and whose value is a literal: `.Some(f)`, `(f, i32(1))` and the list of the second reproducer are invalid C.

## A generic function that gives back `Option(F)` (added 2026-12-30)

The same where the closure's type is a type variable with a function bound. v0.2.96 and v0.2.97 pass `yo check` and give C that clang refuses:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
op :: (fn(generic(F : Type), f : F, where(F <: (Fn() -> usize))) -> Option(F))(.Some(f));
main :: (fn() -> unit)({
  s := String.from("hello heap string, long");
  g := op(() => s.len());
  match(g, .Some(h) => println(h()), .None => ());
});
export(main);
```

```text
error: initializing '__yo_t_..._struct' with an expression of incompatible type '__yo_t_..._struct'
```

With a `struct` of `F` as the result (`W(F)`), with a `String` for `F`, and with an `ArrayList(F)` the call is right.

## Fixed (2026-12-31, v0.2.99)

- A local's annotation and a value's type that hold an `Impl(...)` inside another type are E0644 as well, as a result and a
  parameter are (`reject_impl_inside_a_written_type`, `src/evaluator/types/function.yo`): `(o : Option(Impl(Fn() -> i64))) = .Some(f)`,
  `(f, i32(1))` at `Tuple(Impl(...), i32)`, `ArrayList(Impl(...)).new()`. `type_of(f)` names the type: `ArrayList(type_of(f)).new()`.
- The result `Option(F)` of a generic function and the caller's slot for it had two C types: an enum's payload was keyed by the
  variable's id, and a struct's type argument by what the variable stands for. The payload is keyed as the argument is
  (`_type_key_at`, `src/types/type-key.yo`).

Test: `tests/impl-inside-a-type.test.yo`, "a local and a value" and "a closure in the result of a generic function".
