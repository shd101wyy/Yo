# `duck(T)` on a `comptime(T)` type constructor is not honored in its nested function literals

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a type constructor whose nested `logic`/function literal uses `T` per instantiation is rejected with E0634 even though its signature lists `T` in `duck(...)`; the only way out is a bound, which does not exist for `T(<literal>)`

**Found:** 2026-12-11, sweeping every `tests/**/*.yo` with the GCM-3 compiler (develop 7d20cdb7c; same on 2f2a11692) for E0634 sites after #2410.

## Reproducer

`tmp/fixme.yo`:

```yo
f1 :: (fn(generic(T : Type), x : T, duck(T)) -> bool)((x % T(2)) == T(3));
C :: (fn(comptime(T) : Type, duck(T)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)((x.* % T(4)) == T(5)))));
E :: (fn(comptime(T) : Type, duck(T)) -> comptime(Type))({
  _z :: (fn(x : &T) -> bool)((x.* % T(6)) == T(7));
  struct(v : T)
});
main :: (fn() -> unit)({
  _a := f1(i32(1));
  (_c : C(i32)) = i32(4);
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (stage 1 of 2f2a11692):

```text
error[E0634]: no bound of `T` provides `%` (`T` declares no bound)
  --> tmp/fixme.yo:2:100
error[E0634]: `T(...)` constructs a value of the type variable `T`, and no trait provides a constructor
  --> tmp/fixme.yo:2:111
error[E0634]: no bound of `T` provides `%` (`T` declares no bound)
  --> tmp/fixme.yo:4:35
error[E0634]: `T(...)` constructs a value of the type variable `T`, and no trait provides a constructor
  --> tmp/fixme.yo:4:46
```

`f1`, a `generic(T)` function with the same body, is accepted. `C` and `E` are not, and their messages say
"`T` declares no bound", as if the `duck(T)` clause were not there.

## Root cause

Not pinned. `plans/backlog/GENERIC_CONTRACT_MODEL.md` covers "functions and type constructors with a
`comptime(T) : K` type parameter, nested function literals included" and makes `duck(T)` a per-binder
signature clause. The nested literal's trial does not see the enclosing constructor's duck binder, which
`gbc_is_duck_binder` (`src/evaluator/utils.yo`) reads from the binders a trial on the stack recorded.

## Where it shows

Two verifier fixtures fail `check` (E0634) and cannot take `duck(T)`:
`tests/spec/fixtures/valid/spec-alias-generic.yo` (`Doubly`) and `tests/spec/fixtures/negative/spec-alias-negative.yo`
(`EvenI32`). CI does not see them: they run only under `yo verify`, which does not run the bounds check.
They cannot take `T.from_int_literal(...)` instead either:
`issues/2026-12-11-the-verifier-encodes-a-from-int-literal-divisor-at-the-wrong-bit-width.md`.

## Status

Open. A fix needs a test with `C` and `E` above that fails before it and passes after.
