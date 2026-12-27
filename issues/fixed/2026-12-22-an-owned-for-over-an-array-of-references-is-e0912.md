# An owned `for` over an array of references is E0912

**Severity:** S2 — a valid loop is refused, and the error is in the prelude's code.

**Status:** fixed; seen on develop 7c281c71f9.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

```yo
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
main :: (fn() -> unit)({
  base := i32(1);
  r := &base;
  xs := _mk(r);
  for(xs, x => {
    if(x.* == i32(9), {
      __yo_panic("x");
    });
  });
});
export(main);
```

`yo check`:

```text
error[E0912]: Cannot return a value holding `out`: the origin names a local of this function (a binding of the block or `match` arm that produced the value), and a result may name only origin parameters or reference-typed parameters' places.
      --> fixme.yo:6:3

note: raised here, inside the standard library
      --> std/prelude.yo:12000:7
```

Over `ArrayList(&T)` the loop checks.

## Root cause

`_ArrayIter.next` (`std/prelude.yo`) is `out := self._arr(self._index); …; .Some(out)`, typed `Option(T)`. At `T := &i32` the element read makes `out` a reference binding. The part of `self` it is read from is declared `T`, which names no origin, so `bind` registers no roots for `out` (`YO_DEBUG_N2B` printed `bind out: roots=[]` on the compiler of the day). A reference binding without roots is then read as a reference to its own place, a local of the block. `return_check` refuses that place as it should; the binding holds nothing of this function and should contribute nothing. `ArrayListIntoIter.next` reads the element through a raw pointer into an `Option`, so a list is not affected.

## Workaround

Walk the indices: `x := xs(i)`. A borrowed `for(&xs, …)` over an array was E0610 (`issues/fixed/2026-12-16-a-borrowed-for-over-an-array-is-e0610-so-an-array-of-move-only-values-has-no-for.md`).

## Fixed, 2026-12-28

`_ArrayIter.next` no longer binds the element to a local: it moves it out through a raw
pointer straight into the `Option`, as `ArrayListIntoIter` does
(`issues/fixed/2026-10-25-the-value-form-over-an-array-of-move-only-elements-is-e0901.md`).
Test: `tests/array.test.yo`, "Array iter - value form over an array of references".
