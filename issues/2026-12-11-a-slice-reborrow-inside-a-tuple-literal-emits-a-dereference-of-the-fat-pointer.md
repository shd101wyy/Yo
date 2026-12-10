# A slice reborrow inside a tuple literal emits a dereference of the fat pointer, and the C compiler rejects it

**Severity:** S2 — a program `yo check` accepts fails in the C compiler ("indirection requires pointer operand"), and there is no workaround: binding the reborrows to locals first is E0912. It blocks a user-written `split_at_mut` and so `[T].split_at_mut` (VERDICTS-108 §6.3 row 1).

- Filed: 2026-12-11 (found under GitHub #2405; `plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §6.1 E6).
- Status: open. Release: v0.2.88 or v0.2.89; `[T].split_at_mut` waits for it.

## Reproducer

`issues/repros/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.yo`, a tuple with one slice reborrow element:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
pair :: (fn(xs : &mut [i32]) -> Tuple(&[i32], usize))({
  p := unsafe(__yo_slice_ptr(xs));
  a := unsafe(__yo_slice_from_raw_parts(p, xs.len()));
  (&a.*, usize(1))
});
main :: (fn() -> unit)({
  mut(v) := ArrayList(i32).new();
  v.push(i32(1));
  (s, n) := pair(&mut v.*);
  println(&s.len());
  println(&n);
});
export(main);
```

`yo check` passes (`tupref.yo — evaluator OK`). `yo compile`:

```text
/tmp/docs108_tupref.c:2797:112: error: indirection requires pointer operand ('__yo_slice_t' invalid)
 2797 |   __yo_t_7609887975823350774 _file____home_temp_12237716440264560920 = (__yo_t_7609887975823350774){ ._0 = (&((*__yo_v_a))), ._1 = 1ULL };
```

The practical form is the same shape: `split_at_mut(xs : &mut [T], mid) -> Tuple(&mut [T], &mut [T])` ending in `(&mut a.*, &mut b.*)` over two raw slices fails with two such errors (measured on `split3.yo`). It passes the borrow checker: both halves are live together and a `push` on the owner while a half is live is E0911. Binding the reborrows first, `ra := &mut a.*; rb := &mut b.*; (ra, rb)`, is rejected with:

```text
error[E0912]: Cannot return a value holding `ra`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
```

Measured on develop `bf1505a0f` (stage-1 binary of tree `93f05bf02`, equal in `src/` and `std/`).

## Root cause

A tuple element `&x.*` over an unsized place (a slice is a `__yo_slice_t` pair, not a pointer) is emitted as `&((*x))`. The tail-expression path collapses `&x.*` of an unsized place to the pair itself (compare `ArrayList`'s `deref_mut`, `std/collections/array-list.yo`), and the call-argument path reads an unsized lend through its pair (`unsized_lend_pair_code`, `unsized_place_fat_code` in `src/codegen/`); the tuple-element path does not.

## Fix and test

Fix in `src/codegen/`: make the tuple-element path collapse an unsized reborrow the way the tail-expression path does. Test in `tests/`: the repro above (compiles and prints `1` and `1`), and the two-half `split_at_mut` form with the E0911 owner-frozen negative.
