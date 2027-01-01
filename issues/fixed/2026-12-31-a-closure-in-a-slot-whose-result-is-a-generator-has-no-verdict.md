# A closure in a slot whose result is a generator is a `void*` in the C, and the loan-facts pass has no verdict on it

**Severity:** S2: a right program does not compile (the C compiler refuses it).

**Found:** 2026-12-31, by the attack programs on the call rule of an `FnMut`. No test of `tests/` had the form.

**Fixed:** v0.2.99.

## Reproducer

```yo
{ println } :: import("std/fmt");
count :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    yield(n);
  })
);
main :: (fn() -> unit)({
  (mut(g) : Impl(FnMut() -> Impl(Iterator(Item := i32)))) = (() => count(i32(3)));
  mut(a) := g();
  match(a.next(), .Some(v) => println(&v), .None => ());
});
export(main);
```

`yo compile`: the C holds `void* g = (closure record){};`. With the loan-facts pass alone, `yo check`:

```
error: internal compiler error: the borrow checker has no verdict on this body (pass=skip:unlowered)
```

`Impl(Fn() -> ...)`, a `Coroutine` or any other trait in the place of the iterator are the same. The literal as an argument of a
generic function, `twice(() => count(i32(3)))`, was right.

## Cause

`evaluate_anonymous_function_implementation` (`src/evaluator/values/anonymous-function.yo`) gives a closure the type of its slot, with
the closure's record as what the slot hides, when the result that the slot spells is concrete. An `Impl(...)` result counted as such
for `Fn` (`a-function-returning-impl-passed-to-a-function-typed-parameter-is-called-through-void-pointer.md`) and for `Future`
(`2026-11-25-a-closure-returning-a-future-behind-a-box-dyn-fn-is-called-through-a-zeroed-stub.md`), and for no other trait: the
closure kept its bare function type. The lowering of the bodies refused the record in a place of that type, so the body had no
verdict.

## Fix

Every result that is spelled `Impl(...)` counts, whatever its trait: the closure's body has fixed what it hides. Tests: three in
`tests/closure.test.yo`; `tests/origins/unsound/closure-slot-gives-a-generator*.yo`.
