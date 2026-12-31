# A local lent by `&mut` to a value that lives across an `await` stays on the dead stack

**Severity:** S1: a use after return in safe code. The value reads and writes a C stack frame that is gone.

**Status:** fixed (v0.2.95).

Found on 2026-12-26 while probing the old value of a store in a body that suspends, a bug of its own. v0.2.94 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
C :: struct(at : &mut i32);
main :: (fn(io : Io) -> unit)({
  io.await(
    io.async((io : Io) => {
      mut(n) := i32(0);
      a := C(at : &mut n);
      io.await(yield_now(io));
      println(`${a.at.*}`);
    })
  );
});
export(main);
```

`yo check` accepts it. With `--sanitize address --optimize 0`:

```text
ERROR: AddressSanitizer: stack-use-after-return
```

The same with `Option(&mut i32).Some(&mut n)`, with a store `a.at = &mut k`, with `at : &p.x` and `at : &mut arr(i)`, and with a future that captures `{ z : &mut n }` and is awaited after another `await`. `at : &n` is right, and so is `p := &mut n`, or any program that names `n` again after the `await`. A local with drop glue is right, because its drop is such a use.

## Root cause

`compute_cross_boundary_variables` (`src/codegen/async/state-machine.yo`) keeps in the task's frame the locals that live across a suspension. A local whose address is taken lives to the end of its scope. The walk (`_lv_walk`) asked for the address by `ast_expr_is_address_of_call`, which is `&` and `addr_of`. `&mut` is an operator of its own (`BK_BORROW_MUT`), which the other readers in `src/codegen` ask for beside it. For `&` it marked the operand only when that was a plain name, so a field's or an element's root was missed too.

## Fix

The arm takes both operators and marks the root of the lent place (`_lv_place_root`).

Tests: `tests/async/borrowed-local-across-await.test.yo`.
