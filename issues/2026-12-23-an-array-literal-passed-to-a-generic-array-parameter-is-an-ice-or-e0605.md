# An array literal passed to a generic `Array(T, 2)` parameter is an internal compiler error (typed elements) or E0605 (untyped ones)

**Severity:** S2 — a valid program does not compile; no wrong code is emitted.

**2026-12-31:** with yo-b1b (e298e7ce56) the reproducer is refused with E0613 ("Cannot infer the type of this argument: `array(i32(1), i32(2))` has the type `Array(T, 2)` ...") instead of the internal compiler error. Still open: a valid program does not compile.

- Filed: 2026-12-23 (lane `v93-comptime-slots`, a probe of the slots an array constant can reach). Seen on develop's stage 1 `typed-literal-refs` of 2026-12-23.
- Status: open.

## Symptom

The reproducer is [`issues/repros/2026-12-23-an-array-literal-passed-to-a-generic-array-parameter-is-an-ice-or-e0605.yo`](repros/2026-12-23-an-array-literal-passed-to-a-generic-array-parameter-is-an-ice-or-e0605.yo). With `f :: (fn(generic(T : Type), x : Array(T, 2)) -> usize)(usize(2))`:

- `f([i32(1), i32(2)])`:

  ```text
  error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
  ```

- `f([1, 2])`:

  ```text
  error[E0605]: Array element type mismatch:
  Expected type: T
  Given type: comptime_int
  ```

- `(a : Array(i32, 2)) = [i32(1), i32(2)]; f(a)` compiles.

## Root cause

The literal is evaluated with the parameter's type `Array(T, 2)` as its expected type, and `evaluate_array_value` (`src/evaluator/values/array.yo`) adopts the expected element type for the first element whatever it is: `array_elem_type_opt` becomes the unbound type variable `T`, so the literal has the type `Array(T, 2)` and binds nothing. An untyped second element then fails the comparison with `T`. That the typed form's call stays unresolved for the same reason is read from the code, not traced.

## Fix shape

When the expected element type still holds an unbound type variable, take the element type from the elements (an untyped one at its run-time default, `i32` or `f64`, as `rc(1)` infers `T = i32`), and let the argument bind `T`.

## Test

`f([i32(1), i32(2)])` and `f([1, 2])` beside the existing `f(a)` in a language test.
