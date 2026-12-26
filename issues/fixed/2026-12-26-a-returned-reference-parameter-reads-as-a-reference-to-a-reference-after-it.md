# After `return(x)` of a `&(T, static)` parameter, `x` reads as a `&&T`

**Severity:** S2 (a correct program is refused: E0604)
**Found:** 2026-12-26, from a refusal of the lowered body (`YO_YIR`): the place of `x` had the type `&&X`. v0.2.93 has it.
**Fixed:** 2026-12-26. Test: `tests/ref-of-ref.test.yo`, "a static reference parameter is still what it refers to after a return of it".

## Reproducer

```yo
X :: struct(n : i32);
K :: X(n : i32(5));
pick :: (fn(x : &(X, static), b : bool) -> &(X, static))({
  if(b, {
    return(x);
  });
  x
});
main :: (fn() -> unit)({
  _a := pick(&K, true);
});
export(main);
```

```
error[E0604]: Function body has type `&&X`, but the declared result type is `&X`.
```

## Root cause

`x` is a reference binding: its variable stores `&X`, and its value type is the referent, `X`. Where the binding is read as the reference itself (`is_reference_read`), as `return(x)` does, the node is typed `&X`. `attach_temp_variable_to_expr` (`src/evaluator/utils.yo`) then wrote the node's type back to the variable as its value type, so the variable stored `&&X` from there on. The write was left out only for a reference to an unsized type (`&str`, decision 49 S2).

## Fix

The type of a read of the reference itself is the read's own, whatever it refers to: it is not written back to the binding.
