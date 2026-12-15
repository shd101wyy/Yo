# A shape form's `&mut` context moves the reference out of the binding that holds it

**Severity:** S2. A correct program is rejected. `Type.try_build(T, c, helper)` with `c : &mut C` a parameter moves
`c`, so a second form, or any later use of `c`, is E0901. Passing `c` to a function's `&mut` parameter reborrows it.

Found 2026-12-14 by the `v0289/rf1bfix` lane, settling a second reader's question (Q2) on the context binding in
`_shape_form_code` (`src/evaluator/builtins/derive.yo`). It reproduces on the `rf1bfix` stage 1 at `d375467cb`.

## Reproducer

`issues/repros/2026-12-14-a-shape-forms-mut-reference-context-is-moved-out-of-its-binding.yo`:

```yo
{ String } :: import("std/string");
_Cursor :: struct(at : usize);
take_field :: (fn(generic(F : Type), ctx : &mut _Cursor, name : &str, where(F <: Default)) -> Result(F, String))({
  ctx.at = (ctx.at + usize(1));
  .Ok(F.default())
});
_Rec :: struct(a : i32, b : i32);
two :: (fn(c : &mut _Cursor) -> usize)({
  _r := Type.try_build(_Rec, c, take_field);
  _r2 := Type.try_build(_Rec, c, take_field);
  c.at
});
main :: (fn() -> unit)({
  mut(c) := _Cursor(at : usize(0));
  _n := two(&mut c);
});
export(main);
```

```text
error[E0901]: use of moved value: `c`
   --> issues/repros/2026-12-14-a-shape-forms-mut-reference-context-is-moved-out-of-its-binding.yo:10:31
   |
10 |   _r2 := Type.try_build(_Rec, c, take_field);
   |                               ^
help: a `&mut` reference moves where it is bound, assigned or passed by value, and the destination holds its borrow from then on. To keep using `c`, reborrow it instead: `&mut c.*` lends the place it refers to until the reborrow's last use, and `c` is usable again after it.
help: run `yo explain E0901` for more information

note: value moved here
   --> issues/repros/2026-12-14-a-shape-forms-mut-reference-context-is-moved-out-of-its-binding.yo:9:30
   |
 9 |   _r := Type.try_build(_Rec, c, take_field);
   |                              ^
```

## Root cause

A form with a context binds it once, first: `{ c := ctx; … }`. A context written as a lend (`&c`, `&mut c`) is bound
as a local borrow of its place. Any other context was bound by value, and a `&mut` reference bound by value moves
(`VALUES_AND_OWNERSHIP.md`: "A reborrow is spelled `a := &mut m.*`"). The test only passed the cursor as `&mut c` from
the owner, or as a parameter at its last use.

## Fix

A context that is a `&mut` reference held by a place (a `&mut` binding such as a parameter, or a field path whose
field is `&mut T`) is bound as the reborrow `c := &mut place.*` (`_shape_form_context_is_mut_reference_place`), as
passing it to a `&mut` parameter does. `TYPE_REFLECTION.md` (en, zh) says so.

## Test

`tests/shape-forms.test.yo`, "a &mut context a parameter holds is reborrowed by each form": two `try_build`s over one
`c : &mut _Cursor` parameter, which is read after each. The batch fails to compile before the fix (the E0901 above)
and passes after it.
