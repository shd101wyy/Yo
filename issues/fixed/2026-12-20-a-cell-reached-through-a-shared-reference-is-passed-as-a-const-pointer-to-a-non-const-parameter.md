# A cell reached through a shared reference is passed as a `const` pointer to a non-`const` parameter

**Severity:** S2 — a valid program that calls a `&self` method of a type holding an inline `UnsafeCell` (std's `Cell`, a user cell) on a place reached through a `&` reference fails to compile its C (`-Werror,-Wincompatible-pointer-types-discards-qualifiers`); the arena's node links (`n.link.get()` with `n : &Node`) are exactly that shape.

**Found:** 2026-12-20, by lane `v91-k1` (K1's cycle gate, `tests/origins/unsound/k1-cycle-pos.yo`). Reproduces on develop (`11b1ebca35`, U0's pointer-passed `&T` rule) without K1.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ assert } :: import("std/assert");
_UcCounter :: struct(_n : UnsafeCell(i32));
impl(
  _UcCounter,
  bump : (fn(self : &Self) -> unit)({
    p := self._n.get();
    unsafe(consume(p.* = (p.* + i32(1))));
  }),
  count : (fn(self : &Self) -> i32)(unsafe(self._n.get().*))
);
_UcH :: struct(tag : i32, c : _UcCounter);
main :: (fn() -> unit)({
  h := _UcH(tag : i32(0), c : _UcCounter(_n : UnsafeCell.new(i32(0))));
  o := Option(&_UcH).Some(&h);
  r := o.unwrap();
  r.c.bump();
  assert(h.c.count() == i32(1), "the bump through the stored reference reached h.c");
});
export(main);
```

`yo compile <file> --cc clang` on develop's stage 1:

```text
/tmp/k1-cst.c:2343:36: error: passing 'const __yo_t_15277145253554921377 *' (aka 'const struct __yo_t_15277145253554921377_struct *') to parameter of type '__yo_t_15277145253554921377 *' (aka 'struct __yo_t_15277145253554921377_struct *') discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
yo: error: compile: C compiler failed (exit 1) on /tmp/k1-cst.c
```

## Root cause

U0 passes a `&T` whose `T` holds an `UnsafeCell` in its own storage as the caller's address (`fn_param_is_ptr_borrow`, `src/types/utils.yo`), and the callee declares it `T*` (`pointer_c_type_string`), because it writes the cell through it. A shared reference VALUE is a `const T*` in C, so the address of a place reached through one, `&((*r).c)`, is `const`. `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) took that address as it is; only a reference value passed at its own slot was cast to `T*`.

## Fix

`_apply_ref_amp` casts the argument of a pointer-passed shared slot whose pointee holds an `UnsafeCell` inline to the parameter's C type (`(T*)(…)`): the write through it is the interior mutability the type declares, and the object behind the `const` pointer is never a C `const` object. Other pointer-passed `&T` slots (projections, a slot spelling `static`) keep their arguments as they were; a `const` place lent to one of them was not probed. Test: `tests/unsafe-cell.test.yo` ("a cell reached through a shared reference is the caller's cell"), and the cycle gate's `k1-cycle-pos.yo` / `k1-cycle-reset-pos.yo` under ASan.
