# An owned `for` over an array of references is E0912

**Severity:** S2: a valid loop is refused, and the error is in the prelude's code. `for(xs, x => …)` over `xs : Array(&T, n)` does not check. Over `ArrayList(&T)` it does.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

```yo ignore
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
main :: (fn() -> unit)({
  base := i32(1);
  r := &base;
  xs := _mk(r);
  for(xs, x => { if(x.* == i32(9), { __yo_panic("x"); }); });
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `out`: the origin names a local of this function (a binding of the block or `match` arm that produced the value), and a result may name only origin parameters or reference-typed parameters' places.
note: raised here, inside the standard library
      --> std/prelude.yo:11778:7
```

## Root cause

@@ROOT@@

## Workaround

Walk the indices: `x := xs(i)`. A borrowed `for(&xs, …)` over an array is E0610 (`issues/2026-12-16-a-borrowed-for-over-an-array-is-e0610-so-an-array-of-move-only-values-has-no-for.md`).
