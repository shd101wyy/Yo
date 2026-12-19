# `__yo_slice_len(&x.*)` on a `&[T]` local or parameter emits `.len` through a pointer to the fat struct

**Severity:** S2: any std or user body that re-lends the pointee of a `&[T]` local or parameter and reads
its length or pointer through a slice primitive (`__yo_slice_len(&x.*)`, `__yo_slice_ptr(&x.*)`) fails to
compile — the emitted C takes a member of a `__yo_slice_t *`. `yo check` passes; only the C compiler
reports it. The spellings `__yo_slice_len(x)` (pass the reference directly) and a lend through a field
(`&self._src.*`) emit correctly, so no tree code hits it today.

**Found:** 2026-12-19, on the `v0291/slices` branch (base `f40e838006`, head `a2badb31a4`), writing the
`[T]` `chunks`/`windows` iterators (STD_RUST_ALIGNMENT §3.5): the natural body spellings for
`extend_from_slice` hit it. Present on the base build and on the branch's build alike. Reproducer:
`issues/repros/2026-12-19-slice-lend-of-a-reference-pointee-reaches-slice-builtins.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
pragma(Pragma.AllowUnsafe);
main :: (fn() -> unit)({
  arr := [i32(1), i32(2), i32(3), i32(4)];
  s := unsize(&arr);
  w := s;
  println(__yo_slice_len(&w.*));
});
export(main);
```

`yo check` passes. `yo compile` fails:

```text
/tmp/sl-relend.c:2448:100: error: member reference type '__yo_slice_t *' is a pointer; did you mean to use '->'?
 2448 |   yo_id_11522023114328877778000000_usize_id_usize_rtparam0_usize_ret_unit((size_t)((((&(__yo_v_w))).len)));
      |                                                                                     ~~~~~~~~~~~~~~~^
      |                                                                                                    ->
1 error generated.
yo: error: compile: C compiler failed (exit 1) on /tmp/sl-relend.c
```

The same failure with the argument a `&[T]` parameter instead of a local
(`f :: (fn(s : &[i32]) -> usize)(__yo_slice_len(&s.*));`), and for `__yo_slice_ptr(&x.*)`. A plain local
holds the fat struct by value (`__yo_slice_t __yo_v_w = __yo_v_s;`), so the correct C is `__yo_v_w.len` —
what `__yo_slice_len(w)` emits.

## Root cause

`_pointer_arg_code` (`src/codegen/exprs/sizeof.yo`), the shared argument path of the decision-49 slice
builtins, handles a borrow argument by taking the address of the generated place
(`_address_of_code(gen(place))`, lines 68–76). The lend `&x.*` of an unsized slice pointee is the fat
`__yo_slice_t` VALUE — the same two words the reference holds — not a place to take the address of: the
generated place for a `&[T]` local or parameter is already the fat struct, so wrapping it in `(&(...))`
produces a pointer whose `.len` member access is ill-typed. For a `(*F)`-shaped place the strip-back arm
hides the problem, which is why lending through a field of a reference type emits correctly.

The fix belongs in that borrow arm: when the borrowed place's pointee is unsized, the lend's C is the
place's own generated code (the fat struct value), not its address.
