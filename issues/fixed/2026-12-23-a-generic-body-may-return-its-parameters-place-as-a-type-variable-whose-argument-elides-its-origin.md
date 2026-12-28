# A generic body may return its parameter's place as a type variable whose argument elides its origin (use after free in safe code)

**Severity:** S1: `yo check` accepts a safe program that reads freed memory. A generic function returns a borrow of its parameter in a field typed `T`, and the caller, typed by `T`, keeps it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/closure-slot-hidden-lend.yo` (E0923), `tests/origins/facts/review/fn-slot-elided-lend.yo` (E0923), `tests/origins/facts/review/fn-slot-hidden-copy.yo` (E0923), `tests/origins/facts/review/fn-slot-hidden-lend.yo` (E0923), `tests/origins/facts/review/sr-param-origin-typevar-result-method.yo` (E0923), `tests/origins/facts/review/sr-variable-result-lent-by-a-function.yo` (E0923), `tests/origins/facts/review/sr-variable-result-own-place.yo` (E0923), `tests/origins/facts/review/sr-variable-result-own-place-early.yo` (E0923), `tests/origins/facts/review/sr-variable-result-own-place-in-a-struct.yo` (E0923), `tests/origins/facts/review/typevar-result-lends-parameter.yo` (E0923), `tests/origins/facts/review/typevar-result-lends-receiver.yo` (E0923).

- Filed: 2026-12-23, from the ruling on `issues/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.md` (`plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md` §0 and §5).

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

## State, 2026-12-25 (a known issue of v0.2.94)

The tree checker accepts all five accepted repros on develop (`996e1a06e8`), and under ASan each is a
heap-use-after-free on a build of `8bb4715883`. No fix lands in the tree checker
(`plans/backlog/LOAN_FACTS_PASS.md` §12): the loans pass closes both halves at B4.

| Half | Repros | The pass on the combined tree `9122147601` | Who closes it |
| --- | --- | --- | --- |
| The generic body | `….yo`, `…-generic-impl.yo` | E0923 in the instance of the callee, rule N1: the borrow of the parameter reaches a position of `T` | the pass as it is, at B4 |
| The slot | `…-fn-slot.yo`, `…-fn-slot-hidden.yo` | E0923 in the instance of `apply`, for the wrong reason: the same entry refuses a function that lends nothing, because the call through the function value reads the slot's result as elided at the instance | the pass, before B4 (decided 2026-12-25) |
| The slot | `…-closure-slot-hidden.yo` | accepted: the closure's body is judged with an elided result, the instance by the slot as written | the pass, before B4 |

Rule O2-d (`VERDICTS-135`), which was to close the two `hidden` slot repros in v0.2.94, comes after B4 (the
ruling of 2026-12-25 on the named-origins branch) and closes none of them in time. The pass takes the slot half
instead, with three pieces: a call through a function value carries its type as the definition writes it
(`Callee.Indirect.def_sig`), a slot's parameter that is a reference of its own is a place lent for one call (a
`lent` row of the facts), and solver rule N5 refuses the call when that place reaches a variable that outlives
it. A function is judged by its signature, so one that copies what its parameter holds is refused with one that
lends it when both are written `fn(x : &H) -> H`; the accepted spelling names the origin (`H(p)`).

The rows: `tests/origins/facts/review/typevar-result-lends-parameter.yo` and `typevar-result-lends-receiver.yo`
(the generic body), `fn-slot-elided-lend.yo`, `fn-slot-hidden-lend.yo`, `fn-slot-hidden-copy.yo` and
`closure-slot-hidden-lend.yo` (the slot), with accepted twins beside them. They stand in `review/` and not in
`tests/origins/unsound/` because the tree checker accepts them.

## Test

The repros as must-reject rows in `tests/origins/unsound/`, with a body that returns `t.b` as the accept control.
