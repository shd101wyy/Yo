# A parameter `s : & &(T, static)` loses a pointer level in C

**Fixed** 2026-12-23 (v0.2.93).

**Severity:** S1: safe code that `yo check` accepts reads a wild address. Over `i32` the C compiles and takes the value for a pointer; over a struct the C compiler refuses it.

**Found:** 2026-12-23, by lane `array-origins`, when the control `tests/origins/unsound/static-below-reference-own-slot-pos.yo` was compiled. v0.2.92 fails in both programs too.

## Reproducer

```yo
g0 := i32(7);
_keep :: (fn(s : & &(i32, static), h : &mut Option(&(i32, static))) -> unit)({
  h.* = .Some(s.*);
});
_run :: (fn(g : &(i32, static)) -> unit)({
  (mut(h) : Option(&(i32, static))) = .None;
  r := g;
  _keep(&r, &mut h);
  match(
    h,
    .Some(v) => if(v.* != i32(7), {
      __yo_panic("x");
    }),
    .None => ()
  );
});
main :: (fn() -> unit)(_run(&g0));
export(main);
```

```text
AddressSanitizer: SEGV on unknown address 0x000000000007
```

The same function over `T :: struct(n : i32, m : i32)`:

```text
error: initializing 'const __yo_t_676604378785352278 *' (aka 'const struct __yo_t_676604378785352278_struct *') with an expression of incompatible type 'const __yo_t_676604378785352278'
```

## What was measured

The emitted parameter has one pointer level too few:

| Parameter                                        | C type of `s` | Result       |
| ------------------------------------------------ | ------------- | ------------ |
| `s : & &(T, static)`                             | `T const *`   | invalid C    |
| `s : & &(i32, static)`                           | not looked at | reads `0x7`  |
| `s : & &T`                                       | `T const **`  | runs         |
| `s : & &(T, static)` in a `generic(A : Type)` fn | `T const **`  | runs         |
| `s : &mut &(T, static)`                          | not looked at | runs         |

## Root cause

A `&T` parameter is passed as a pointer when the callee may keep it, and as a copy otherwise (`fn_param_is_ptr_borrow`, `src/types/utils.yo`). A parameter over a reference, `& &T`, was a pointer only because `&T` carries an origin (`_params_may_store_a_reference`). `&(T, static)` carries none, so `s : & &(T, static)` was passed as a copy of the reference, while the body reads a parameter over a reference as a pointer to the place that holds it. `s.*.*` alone fails; no store is needed. With a type parameter in the signature that the arguments bind, the specialization took the pointer form.

## Fix

A parameter over a reference is always passed as a pointer (`slot_is_over_a_reference`), in a function, a closure trait and a specialization alike.

An `extern` signature accepted `& &(T, static)` and declared it with one pointer level too few, while `& &T` was E0909 there. Both are E0909 now (`_reject_extern_origin`, `src/evaluator/exprs/extern.yo`).

## Tests

`tests/ref-of-ref.test.yo`, "a parameter over a reference to a static reference"; `tests/origins/unsound/extern-ref-to-static-ref.yo`.
