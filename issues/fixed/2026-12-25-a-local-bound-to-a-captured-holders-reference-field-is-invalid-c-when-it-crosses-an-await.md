# A local bound to the reference field of a captured holder is invalid C when it lives across an `await`

**Severity:** S2 — a right program passes `yo check` and its C does not compile.

**Status:** fixed (v0.2.96).

**Found:** 2026-12-25, by lane `future-holds-arguments`, with the lane's compiler and with one built from develop before it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
H :: struct(r : &String);
main :: (fn(io : Io) -> unit)({
  y := String.from("y");
  h := H(r : &y);
  io.await(
    io.async({ h }(io : Io) => {
      r := h.r;
      io.await(io.async((io : Io) => ()));
      println(`${r.*}`);
    })
  );
});
export(main);
```

`yo compile --cc clang` (the C type's name is shortened to `S`):

```text
error: assigning to 'const S *' from incompatible type 'S' (aka 'struct S_struct'); take the address with &
  sm->var_r = (*((S*)sm->__capture.__yo_v_h.__yo_v_r));
```

Without the inner `await`, `r` is a C local and the program compiles and runs.

## Root cause

Observed only. `r` becomes a field of the task's state machine when it lives across an `await`. The store into that field is emitted from the field read `h.r` as a place read, which dereferences the reference, where the slot takes the pointer. `issues/fixed/2026-12-22-a-field-typed-by-a-type-parameter-returned-at-a-reference-type-emits-its-referent.md` is the same mistake at a `return`.

## What to write until then

Read through the holder after the `await` (`h.r.*`), or capture the reference itself.

## Fix

A `:=` whose value is read as the reference a field holds folds `(*p)` back to `p` (`_reference_read_init_code`,
`src/codegen/exprs/init-assignment.yo`). The branch that stores into a slot of the frame did not do it.

A destructuring (`{ r } := h`) failed at the same place for another cause: the field of the frame was declared from the
type of the pattern's atom, `&T`, with one more pointer over it. It has that type now
(`_capture_env_variable`, `src/evaluator/shared/suspension-analysis.yo`). Test:
`tests/async/borrowed-local-across-await.test.yo`.
