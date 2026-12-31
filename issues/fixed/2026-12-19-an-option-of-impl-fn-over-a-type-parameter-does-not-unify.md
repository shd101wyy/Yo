# An `Impl(Fn(&U) -> R)` under a nominal in a generic parameter's type does not unify with the concrete argument: E0601 on `Option(Impl(Fn(s : &U) -> i32))`

**Severity:** S2 — a valid generic program is rejected at check time with "Cannot unify incompatible types" for two spellings of one type; it fails closed.

Found on 2026-12-19 by the coordinator (GLM-5.4, ZCode) beside `issues/fixed/2026-12-19-an-impl-fn-type-argument-is-stored-as-void-star.md`. It reproduces on develop `de6ba802d7`'s stage 1 and on the v0.2.89 seed.

## Reproducer

`issues/repros/2026-12-19-an-option-of-impl-fn-over-a-type-parameter-does-not-unify.yo`:

```yo
{ println } :: import("std/fmt");
_Ctr :: struct(n : i32, tag : i32);
_call_opt :: (fn(generic(U : Type), f : Option(Impl(Fn(s : &U) -> i32)), s : &U) -> i32)({
  match(
    f,
    .Some(g) => g(s),
    .None => i32(0)
  )
});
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
$ yo compile issues/repros/2026-12-19-an-option-of-impl-fn-over-a-type-parameter-does-not-unify.yo --std-path ./std --cc clang -o r
```

The verbatim diagnostic (2026-12-19):

```text
error[E0601]: Cannot unify incompatible types:
Expected: "Option(Impl(Fn(&U) -> i32))"
Given: "Option(Impl(Fn(&_Ctr) -> i32))"
   --> issues/repros/2026-12-19-an-option-of-impl-fn-over-a-type-parameter-does-not-unify.yo:20:18
help: run `yo explain E0601` for more information
```

The bare parameter unifies: with `f : Impl(Fn(s : &U) -> i32)` the same call accepts and prints `7`.

## Root cause

Not located: this doc is filed from a probe. The unifier substitutes `U := _Ctr` in the bare `Impl(Fn(s : &U) -> i32)` and does not inside `Option(Impl(Fn(s : &U) -> i32))`, or it compares the two `Impl(Fn)` nominal ids before instantiating the argument's.

## Fix

Not fixed here. The shape is the closures plan's P5 (`Option`/`Result` callback slots by value), so the lane that opens those slots locates the cause and makes this reproducer its regression test: it compiles and prints `7`. Until then a caller writes the bare parameter and the `Option` at the call site's own level.

Related, filed apart: `issues/fixed/2026-12-19-an-impl-fn-type-argument-is-stored-as-void-star.md` — the non-generic spelling passes the evaluator and fails the C compile.

## Fixed (2026-12-30, v0.2.97)

`f : Option(Impl(Fn(s : &U) -> i32))` is refused with E0644: no parameter of such a type ever ran, with or without a type parameter in it. The
closure's type is named by a type variable: `generic(F : Type), f : Option(F), where(F <: (Fn() -> i32))`. Test: `tests/impl-inside-a-type.test.yo`.
