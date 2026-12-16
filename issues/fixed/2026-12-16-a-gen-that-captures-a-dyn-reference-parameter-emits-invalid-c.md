# A `gen` that captures a `&Dyn(Trait)` parameter emits invalid C

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler; std's `error_chain` (a generator
since GENERATORS G-4) did not compile.

## Symptom

Found converting `std/error.yo`'s `error_chain` to a `gen` (G-4). Reproducer (`tmp/fixme.yo`):

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ Display } :: import("std/fmt/display");

shown_twice :: (fn(d : &Dyn(Display)) -> Impl(Iterator(Item := String)))(
  gen({ d }() => {
    yield(d.to_string());
    yield(d.to_string());
  })
);

main :: (fn() -> unit)({
  (shown : Box(Dyn(Display))) = dyn(Box.new(i32(42)));
  mut(n) := usize(0);
  for(shown_twice(&shown.*), _s => {
    n = (n + usize(1));
  });
  assert(n == usize(2), "two items");
});
export(main);
```

The v0.2.89 seed and the tree of `8dbf0fdca` (stage 1):

```text
error: indirection requires pointer operand ('__yo_t_12875987112877499445' invalid)
  __yo_gen0.__yo_lent___yo_v_d = *(__yo_gen0.__capture.__yo_v_d);
error: indirection requires pointer operand ('__yo_t_9258289812456890487' invalid)
  ... .__yo_v_value = (*sm->__capture.__yo_v_err) ...       (error_chain's `.Some(err)`)
error: assigning to '__yo_t_12875987112877499445' from incompatible type '__yo_t_12875987112877499445 *'; remove &
  sm->__capture.__yo_v_d = &sm->__yo_lent___yo_v_d;
```

## Root cause

A capture of a `&T` parameter that C receives by value (`CaptureBorrow.root_is_value_param`) gets a frame slot
holding a copy of the referent (`_lent_param_capture_fields`, `src/codegen/exprs/async.yo`): the parameter's C local
dies with the function that made the generator (or future), so the frame keeps its own copy and repoints the capture
at it on each step. The test took every `Pointer` capture field, including one whose pointee is unsized. A
`&Dyn(Trait)` (or `&str`, `&[T]`) parameter is a fat pair whose referent lives outside that frame, and the capture
field already stores the pair itself (`borrow_capture_place_is_fat`, the `&str` fix of 2026-12-15), so the copy
`*(capture.d)` dereferenced a struct and the repoint stored a pointer into the pair's slot.

A second site read the capture back: a value read of the captured name in the body (`Option(&Dyn(Error)).Some(err)`
in `error_chain`) is `(*sm->__capture.err)` (`generate_atom`, `src/codegen/exprs/atom.yo`), the dereference a
reference binding's slot gets when it holds a pointer. The fat capture holds the pair, not a pointer to it
(a method call on it, `d.to_string()`, folded the `(*F)` back to `F` and hid this).

## Fix

`_lent_param_capture_fields` takes a `Pointer` field only when its pointee is sized (`type_is_sized`). The fat
capture keeps the caller's pair, which outlives the generator by the call's origin (G7). The same function serves
`io.async` futures, which had the same defect for a `&Dyn` parameter. A frame's capture read of a reference to an
unsized place is the field itself.

Test: `tests/generators.test.yo`, "a generator captures a &Dyn parameter as the fat reference" (fails to compile
before the fix); `tests/error-source-chain.test.yo` walks `error_chain`.
