# A store through a `&mut` reference read out of an element by index fails without a code

**Severity:** S2: a valid program is refused, and the error has no code and no reason. `ws(i).* = v` over `ws : Array(&mut T, n)` or `&mut ArrayList(&mut T)` does not check.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

```yo ignore
_set :: (fn(w : Array(&mut i32, usize(1))) -> unit)({
  w(usize(0)).* = i32(2);
});
main :: (fn() -> unit)({
  mut(x) := i32(1);
  m := &mut x;
  _set(Array(&mut i32, usize(1))(m));
});
export(main);
```

```text
error: Failed to evaluate left-hand side of assignment: (w(usize(0)).(*))
```

The same store through a field (`h.r.* = v`) checks, so does one through a tuple's (`w.0.* = v`).

## Root cause

Observed only. The assignment evaluates its left side as a place, and an element read whose type is a reference is no place for it. The message is the assignment's fallback, which has no code (`issues/2026-11-30-a-field-write-through-a-mut-match-binding-of-a-mut-payload-has-no-error-code.md` is another road to it).

## Workaround

A struct holder for the reference: `H :: struct(r : &mut T)` and `ws(i).r.* = v`.
