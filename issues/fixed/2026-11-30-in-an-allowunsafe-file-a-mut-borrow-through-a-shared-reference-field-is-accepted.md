# In an `AllowUnsafe` file, a local `&mut` borrow through a `&` reference field is accepted: an immutable local is written through a shared reference

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a wrong verdict in a file that carries `pragma(Pragma.AllowUnsafe)`: `(m : &mut i32) = &mut h.r.*;` over a `&i32` field compiles outside any `unsafe(...)` block, and a write through `m` changes the immutable local `x` the field refers to. It is not S1 because the author has to mark the file unsafe-capable first, and every safe file gets E0908 for the same lines.

- Filed: 2026-11-30 by the `allowunsafe` lane of v0.2.82, while fixing `issues/fixed/2026-11-29-in-an-allowunsafe-file-a-local-borrow-of-a-place-behind-a-dereference-is-read-as-a-mut-borrow-by-variable-is-mut-borrow.md`. Same family (a privileged file's `*` hop skips a safe-code check), different check: this one is not `variable_is_mut_borrow`, so that fix does not cover it.
- Reproduces on the v0.2.81 seed with the tree's std (`--std-path ./std`, develop `0eace61eb`).
- No duplicate found under `issues/` (searched "reference field", "AllowUnsafe", "privileged").

## Reproducer

`tmp/fixme.yo`. The `pragma` is load-bearing.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

H :: struct(r : &i32);

writes :: (fn(h : &mut H) -> unit)({
  (m : &mut i32) = &mut h.r.*;
  m.* = i32(9);
});

main :: (fn() -> unit)({
  x := i32(1);
  mut(h) := H(r : &x);
  writes(&mut h);
  println(`${x}`);
});
export(main);
```

```bash
yo compile tmp/fixme.yo --std-path ./std -o tmp/fixme && ./tmp/fixme
```

## Output

`yo check` passes, and the binary prints:

```text
9
```

Expected: E0908, which is what the same lines get once the `pragma` is deleted:

```text
error[E0908]: Cannot borrow `h.r` with `&mut`: `(h.r)` is a `&` reference (`&i32`), which is read-only.
  --> tmp/fixme.yo:6:29
  |
6 |   (m : &mut i32) = &mut h.r.*;
  |                             ^
help: borrow it read-only: `&h.r`
```

## Root cause

`_evaluate_inout_local_binding`'s walk over the place's `*` hops in `src/evaluator/exprs/initialization-assignment.yo` holds the reference-field mode check (`d_is_reference_field_deref && is_mut && !d_field_is_mut` → E0908, VERDICTS-76 row 12) inside `if(!rhs_is_privileged, …)`. In an unsafe-capable file (`is_implicitly_unsafe_capable_file`) the whole walk is skipped, and every `*` hop sets `place_has_deref`, so the binding also registers no loan and the decision-47 `place_require_mut` is skipped. The privileged exemption exists for a pointer dereference (the prelude's borrowed `for` binds `x := &mut ptr.*`), but it also swallows the dereference of a reference field, which safe code tracks and checks.

## Fix direction

Judge a reference field's `*` hop the same in every file: run the row-12 mode check (and record the field's receiver for the reborrow join) whether or not the file is privileged, and set `place_has_deref` only for a dereference that is not a reference binding's or a reference field's own `.*`. `check ./std` and `check ./src` must stay green.

## Test

With the fix, the reproducer's `writes` is E0908 in `tests/deref-explicit-unsafe.test.yo` (an unsafe-capable test file), and a `&mut` field's `&mut h.r.*` in the same file still writes the caller's place.

## Re-check, 2026-12-27

The program in today's syntax. `yo check` refuses it with E0908: `h.r` is a `&` reference, which is read-only.

```yo
{ println } :: import("std/fmt");

H :: struct(r : &i32);

writes :: (fn(h : &mut H) -> unit)({
  (m : &mut i32) = &mut h.r.*;
  m.* = i32(9);
});

main :: (fn() -> unit)({
  x := i32(1);
  mut(h) := H(r : &x);
  writes(&mut h);
  println(`${x}`);
});
export(main);
```
