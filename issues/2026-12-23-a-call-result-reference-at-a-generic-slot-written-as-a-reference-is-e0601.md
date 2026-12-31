# A call that returns `&T`, passed where the written type argument is `&T`, is E0601

**Severity:** S3 — `id(generic(&i32), at(&n))` is refused, although the slot is a `&i32` and the call returns one; `r := at(&n); id(generic(&i32), r)` and `(e : &i32) = id(at(&n))` are accepted.

**Status:** OPEN.
**Found:** 2026-12-23, while writing the rows of the generic-slot half of VERDICTS-132, on `v0293/literal-ref-wall` 390f72c62c (develop 1386e0a9a5).

## Reproducer

```yo ignore
at :: (fn(x : &i32) -> &i32)(&x.*);
id :: (fn(generic(T : Type), v : T) -> T)(v);
main :: (fn() -> unit)({
  n := i32(1);
  o := id(generic(&i32), at(&n));
  _u := o;
});
export(main);
```

```text
error[E0601]: Incompatible types for generic parameter "T": it is &i32 from the explicit generic(...) argument but i32 from argument 1. Every mention of a type parameter in one call stands for one type.
```

## Cause

The inline function-value arm of `evaluate_function_call` (`src/evaluator/calls/function.yo`) evaluates the argument with no expected type when the declared parameter is a bare binder, also when a written `generic(...)` has solved the binder. The call then reads its referent (`reference_read_wanted` sees no reference slot), and inference compares `i32` with `&i32`. A lend `&n` at the same slot is judged at the solved slot (`_fv_solved_slot`, VERDICTS-90 R3); the read rule does not ask it.
