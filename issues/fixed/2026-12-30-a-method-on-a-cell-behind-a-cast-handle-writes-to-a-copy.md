# A method on a cell behind a cast handle writes to a copy

**Severity:** S1 (a write is lost without a message; only code that casts a raw pointer to a handle)

**Status:** FIXED (v0.2.97). v0.2.96 has it.

```yo
{ println } :: import("std/fmt");
{ Cell } :: import("std/sync/cell");
W :: Rc(Cell(i32));
through_cast :: (fn(ud : *u8) -> unit)(unsafe(unsafe.cast(&ud, W)).*.set(i32(3)));
main :: (fn() -> unit)({
  w := Rc.new(Cell(i32).new(i32(1)));
  unsafe(through_cast(unsafe.cast(&w, *u8)));
  println(w.*.get());
});
export(main);
```

prints `1`; it must print `3`.

## Root cause

A `&` of a type that holds an `UnsafeCell` in its own storage is passed as an address, so codegen takes the address of the
receiver's C text when that text is an lvalue, and of a copy when it is not. `_is_addressable_c_expr`
(`src/codegen/exprs/other-fn-call.yo`) decides it from the text. For `(e)->field` it asked that `e` be a dereference or a
cast to a type whose name ends in `*`. The C type of a handle is a typedef, so `((__yo_t_475)(ud))->_u42_` was a value to
it, and the C was

```c
__yo_t_125 __yo_ref_spill_0 = ((__yo_t_475)(__yo_v_ud))->_u42_;
set(&__yo_ref_spill_0, 3);
```

## The fix

`(e)->field` is an lvalue in C whatever `e` is, so the rule asks nothing of `e`.

`RefCell` did not show it, because its value lies in a block of its own; it was found when that block was taken out. Test:
`tests/unsafe-cast-rc-borrow.test.yo`.
