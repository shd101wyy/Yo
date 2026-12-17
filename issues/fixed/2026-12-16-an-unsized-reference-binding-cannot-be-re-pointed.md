# An unsized reference binding cannot be re-pointed

**Severity:** S2 — a valid program does not compile: re-pointing a binding of a reference to an unsized pointee (`w = b` with `w : &[u8]`, `w = f(b)` with `f` returning `&[u8]`, `chunk = yield(n)` in a `coro` resumed with `&[u8]`) is an internal compiler error (E1301) in a function body and invalid C in a `coro` body. The workaround is a fresh binding.

Found 2026-12-16 by the v0.2.91 `coro-s2` lane, writing the test of `issues/fixed/2026-12-16-a-coro-whose-resume-type-is-a-slice-reference-emits-invalid-c.md` (COROUTINES C3: a `yield` at a reference resume type re-points, `w = yield(e)`). Reproduced with the stage 1 of `ee71a78a6` (base `ad2f6e172`, the v0.2.90 integration chain); the v0.2.89 seed fails the same way.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
f :: (fn(a : &[u8], b : &[u8]) -> usize)({
  mut(w) := a;
  n := w.len();
  w = b;
  n + w.len()
});
main :: (fn() -> unit)({
  x := [u8(1), u8(2), u8(3)];
  y := [u8(4), u8(5)];
  assert(f(unsize(&x), unsize(&y)) == usize(5), "3 + 2");
});
export(main);
```

```text
error[E1301]: internal compiler error: re-point of "w": the borrow lowered to __yo_v_w, not a pointer read
```

In a `coro` resumed with `&[u8]`, `chunk = yield(total)` emits `sm->var_chunk = (&(tmp));` with `tmp` the received `__yo_slice_t`:

```text
error: assigning to '__yo_slice_t' from incompatible type '__yo_slice_t *'; dereference with *
```

## Root cause

`generate_local_borrow_repoint` (`src/codegen/exprs/init-assignment.yo`) handles only a thin pointer: it expects the binding's read to be `(*p)` and stores the new place's address, `&(place)` or the `p` of a `(*p)`. A reference to an unsized pointee (`&[T]`, `&str`, `&Dyn(T)`) is the fat pair itself (decision 49): its C local holds the pair, and its read is that local (`__yo_v_w`), which the function rejects; in a frame slot the read is spelled `(*sm->slot)`, so it passed that check and stored the address of the received pair.

## Fix

The binding's type tells the fat case (`borrow_capture_place_is_fat`, the predicate every capture builder asks): the re-point stores the new value's pair, `unsized_place_fat_code` of each side, whether the right side is a reference value, a projection call, a lend of a place or a `yield`.

Tests: `tests/borrow-spelling.test.yo` ("a `&[T]` or `&str` binding re-points to another slice (P1b-1b)": a reference value, a projection call, `unsize(&b)` and a `&str` projection call) and `tests/coroutines.test.yo` ("a coroutine resumed with a slice or a str reference", `chunk = yield(total)`). Both failed to compile with the stage 1 of `ee71a78a6` (the first also with the v0.2.90 union binary `a52659cc0`: E1301) and pass with the fix.
