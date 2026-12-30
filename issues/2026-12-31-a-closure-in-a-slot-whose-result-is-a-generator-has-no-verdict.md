# A closure in a slot that says its result is a generator is not lowered, and the loan-facts pass has no verdict

**Severity:** S3: no user sees it while both borrow checkers must accept, because the tree checker decides such a body alone. With
the pass alone a right program is an internal compiler error. It has to be repaired before the tree checker is deleted
(`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

**Found:** 2026-12-31, by the attack programs on the call rule of an `FnMut`. No test of `tests/` has the form.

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

`YO_BORROW_FACTS=pass yo check`:

```
error: internal compiler error: the borrow checker has no verdict on this body (pass=skip:unlowered)
```

`YO_YIR=survey` names the literal: `unlowered =>`. `Impl(Fn() -> ...)` and a `Coroutine` in the place of the iterator are the same. The
literal as an argument, `twice(() => count(i32(3)))` with `f : Impl(Fn() -> R)`, is lowered.

## Cause

`_deliver_record` (`src/evaluator/yir-build/aggregates.yo`) gives the capture record to a slot that hides what it holds. The type
of this slot is none of the types that it knows as such. Which one it is was not looked at.
