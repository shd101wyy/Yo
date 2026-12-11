# A local reborrow of a raw pointer's place cannot be returned: E0912 names the binding as a local

**Severity:** S3 — an `AllowUnsafe` body that binds `ra := &mut a.*` over a raw pointer `a` and returns `ra` is rejected with E0912, though returning `&mut a.*` written in place is accepted; the workaround is to write the lend in the result.

- Filed: 2026-12-11 (found under `issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md`).
- Status: open.

## Reproducer

`issues/repros/2026-12-11-a-local-reborrow-of-a-raw-pointers-place-cannot-be-returned.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
halves :: (fn(xs : &mut [i32], mid : usize) -> Tuple(&mut [i32], &mut [i32]))({
  p := unsafe(__yo_slice_ptr(xs));
  a := unsafe(__yo_slice_from_raw_parts(p, mid));
  b := unsafe(__yo_slice_from_raw_parts(p.add(mid), xs.len() - mid));
  ra := &mut a.*;
  rb := &mut b.*;
  (ra, rb)
});
main :: (fn() -> unit)({
  mut(v) := ArrayList(i32).new();
  v.push(i32(1));
  v.push(i32(2));
  (lo, hi) := halves(&mut v.*, usize(1));
  println(&(lo.len() + hi.len()));
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `ra`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
   --> issues/repros/2026-12-11-a-local-reborrow-of-a-raw-pointers-place-cannot-be-returned.yo:11:3
   |
11 |   (ra, rb)
   |   ^^^^^
help: build the result over a parameter's place, or return an owned value
```

A projection returning the one reborrow (`ra := &mut a.*; ra` in a `-> &mut [i32]` function) fails the projection root rule instead:

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `ra` is a local: its storage ends with the call.
```

The same with a sized pointee (`a := addr_of(x.*); ra := &mut a.*; ra` in a `-> &mut i32` function). Writing the lend in place, `(&mut a.*, &mut b.*)` or a tail `&mut a.*`, is accepted, and so is a reborrow of a reference parameter's place bound first (`ra := &mut x.*; ra` with `x : &mut i32`).

Measured with the v0.2.86 seed on develop `db07e2db7`.

## Root cause

A raw pointer's dereference is rooted at no name: `lend_place_reference_type` (`src/evaluator/utils.yo`) gives its lend the elided origin, the unsafe code's claim, and `plans/backlog/REFERENCES_AND_ORIGINS.md` says "Only a `.*` on a reference or a raw pointer leaves the frame". The local borrow `ra := &mut a.*` records no frozen place for it, and both checks read an empty place set as "rooted at the binding itself": `_local_borrow_root_error` (`src/evaluator/builtins/ptr-fns.yo`) answers "`ra` is a local" when `info.places` is empty, and the return check's origin (`src/evaluator/utils.yo`, the `Cannot return a value holding` arm) names `ra` as the root.

## Fix and test

Record a local borrow through a raw place as leaving the frame (a flag on its local-borrow info, or the elided origin the in-place lend carries) and accept it in both checks. Test in `tests/unsized-places.test.yo`: the reproducer's `halves` returns both halves and they write into the owner.
