# A generic `Index(usize)` impl on `[T]` types `xs(i)` as the impl's `T`, not the element type

**Severity:** S3: a generic `impl(generic(T : Type), [T], Index(usize)(Output : T, ...))` cannot be written; `xs(i)` on a `&[u8]` is typed `T` and every use of it is E0601. A concrete `impl([u8], Index(usize)(...))` works, which is what std ships (STD_RUST_ALIGNMENT S-5's `s.as_bytes()(i)`).

**Status:** FIXED 2026-12-19.
**Found:** 2026-12-02, on develop 620a59523, writing S-5's `[T]` indexing in `std/prelude.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
pragma(Pragma.AllowUnsafe);
impl(
  generic(T : Type),
  [T],
  Index(usize)(
    Output : T,
    index : (fn(self : &Self, idx : usize) -> &Self.Output)({
      if(idx >= __yo_slice_len(self), {
        __yo_panic("slice: index out of bounds");
      });
      p := unsafe(__yo_slice_ptr(self));
      unsafe(__yo_ptr_add(&p, idx))
    })
  )
);
pick :: (fn(bs : &[u8], i : usize) -> u8)({
  (a : u8) = bs(i);
  a
});
main :: (fn() -> unit)({
  arr := [u8(1), u8(2), u8(3)];
  println(pick(unsize(&arr), usize(1)));
});
export(main);
```

`yo compile` gives:

```text
error[E0601]: Incompatible types:
- Expected: u8
- Given   : T
   --> tmp/slidx.yo:18:4
   |
18 |   (a : u8) = bs(i);
   |    ^
```

With `a := bs(i);` instead the function body is typed `unit` (E0604) — the element type
never becomes `u8`. The same impl with `[u8]` and `Output : u8` in place of `[T]` and
`Output : T` compiles and prints `2`; `ArrayList(T)`'s generic `Index(usize)` impl works.

## Cause

Not yet isolated. The index dispatch (`_find_all_index_methods`,
`src/evaluator/calls/index-trait.yo`) takes the `index` method of a non-trait receiver from
`get_receiver_methods_by_name_from_env`, whose generic-impl candidates are meant to arrive
specialized to the receiver. For a slice receiver the impl's `T` is not substituted in the
method's result `&Self.Output`; the slice's registry id (`[<element id>]`,
`type_id_or_empty`) and the generic impl's match of `[T]` against `[u8]` are where to look.

## Fix

The hidden-type stamping path judges a generic impl method concrete when its binder occurs
only under `[T]` or `&T`: `type_contains_some_type_for_codegen_param`
(`src/evaluator/trait-checking.yo`), the deep predicate behind `should_defer_ft`, had no
`SliceT`, `Reference`, `ValueSlot` or `RefineT` arms. The body was then evaluated at
definition time with the abstract binder, and the stamping (`src/types/function-type.yo`)
left a `resolution` on the result `T`, which unadopted substitution reports as `&T` (E0601
Expected i32 Given T). The four arms were added (commit `6b5b36f5ec`), so such a body is
deferred to call time like every other generic-impl body.

Verified with `yo-base` (base `f40e838006`) vs `yo-wip2` (head `451763a502`): the
reproducer (`tmp/probe-i1f.yo`) is E0601 on base and checks clean on the fix; the
regression test "Index: a generic impl on [T] types the element as the receiver's T" in
`tests/index.test.yo` fails to compile on base (E0601 at `:1542`) and passes 86/86 on the
fix.
