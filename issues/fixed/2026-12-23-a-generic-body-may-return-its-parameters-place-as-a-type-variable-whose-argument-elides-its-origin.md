# A generic body may return its parameter's place as a type variable whose argument elides its origin (use after free in safe code)

**Severity:** S1: `yo check` accepts a safe program that reads freed memory. A generic function returns a borrow of its parameter in a field typed `T`, and the caller, typed by `T`, keeps it.

- Filed: 2026-12-23, from the ruling on `issues/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.md` (`plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md` §0 and §5).
- Status: fixed in v0.2.94 (rule O3-tv, `plans/backlog/REFERENCES_AND_ORIGINS.md`). Present in v0.2.92.

## Reproducer

`issues/repros/2026-12-23-a-generic-body-may-return-its-parameters-place-as-a-type-variable-whose-argument-elides-its-origin.yo`:

```yo
{ println } :: import("std/fmt");
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
Dupl :: trait(dupl : (fn(self : &Self) -> Self));
dup :: (fn(generic(T : Type), t : &Pair(Box(i32), T)) -> Pair(Box(i32), T))(Pair(Box(i32), T)(a : Box.new(i32(1)), b : &t.a.*));
main :: (fn() -> unit)({
  n := i32(3);
  mut(keep) := Pair(Box(i32), &i32)(a : Box.new(i32(2)), b : &n);
  {
    mut(h) := Pair(Box(i32), &i32)(a : Box.new(i32(7)), b : &n);
    keep = dup(&h);
  };
  println(&keep.b.*);
});
export(main);
```

`yo check` exits 0. Under ASan the run is a heap-use-after-free: `keep.b` points into the box of `h`, which the inner block released. So are the runs of `…-generic-impl.yo` and `…-closure-slot-hidden.yo`. (Compiled with `v0293/ref-instance-param`, whose fix the reproducer's `t : &Pair(Box(i32), T)` needs to compile in C at all; the two `fn-slot` repros failed in C there.)

No definition elides an origin, and there is no trait. The same function is refused when the caller spells the origin of its local (`mut(h) := Pair(Box(i32), &(i32, n))(…)`, `…-named.yo`): E0923, "the result is declared `Pair(Box(i32), &i32)`, whose origin does not name `t`". One body has two verdicts, chosen by how a caller spelled a local's type.

| Repro | Shape | Today |
| --- | --- | --- |
| `….yo` | a generic function, `T := &i32` | accepted |
| `…-named.yo` | the same body, the caller's local over `&(i32, n)` | E0923 |
| `…-generic-impl.yo` | a generic impl's `-> Self` over `Pair(Box(i32), T)` | accepted |
| `…-fn-slot.yo` | a function that lends its parameter, in a slot `Impl(Fn(x : &T) -> T)`, `T := Pair(Box(i32), &i32)` | accepted |
| `…-fn-slot-hidden.yo` | the same with `T := H`, whose definition hides the origin | accepted |
| `…-closure-slot-hidden.yo` | the same with a closure literal | accepted |

## Root cause

A result position the definition writes as a type variable holds what the variable's argument holds, and the caller reads it so. The callee's body is checked after instantiation, against the argument's type. When that type names its origin the check is exact. When it elides one, the result `-> Pair(Box(i32), &i32)` looks like a signature that elides, and is read as O2's union of the parameters: a borrow of any of them fits.

## Fix

Rule O3-tv (VERDICTS-135 §5): a position the definition writes as a type variable is never an elided one, for the callee's check as for the caller's. A part of the result written with type variables only accepts what was read at a type-variable part of a parameter, never a parameter's lent place. A function or closure that fills a slot `Fn(x : &T) -> T` with an elided result does not fit the type variable there.

**Planned, 2026-12-23.** The generic-body half (`….yo`, `…-generic-impl.yo`, and an impl header that elides, which O7-d walls until then) is planned for v0.2.93 if its census is small. The slot half is a known issue in v0.2.93: O2-d closes `…-fn-slot-hidden.yo` and `…-closure-slot-hidden.yo` in v0.2.94, where the definition hides the origin, and `…-fn-slot.yo` stays open.

**As fixed, 2026-12-24.** The generic body is E0923 at the result (`_reject_variable_result_place`, `src/evaluator/utils.yo`). The slot half is closed at the caller, not at the slot: what a function value gives out at a type variable counts as a lend of every reference argument, for the call of the value and for the call of a function that takes one, so the five repros are refused at the store that outlives the argument. That also refuses right programs, `issues/2026-12-24-what-a-function-value-gives-out-at-a-type-parameter-counts-as-a-lend-of-every-argument.md` (S3).

## Test

The repros as must-reject rows in `tests/origins/unsound/`, with a body that returns `t.b` as the accept control.
