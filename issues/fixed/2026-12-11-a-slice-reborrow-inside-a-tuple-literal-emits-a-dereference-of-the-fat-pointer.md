# A slice reborrow inside a tuple literal emits a dereference of the fat pointer, and the C compiler rejects it

**Severity:** S1 — a lend of an unsized place in a tuple element over a `&[T]` parameter (`(&xs.*, n)`) compiled with only a C warning and built a slice of length 0 (a miscompile); over a raw slice (`(&a.*, n)`) it failed in the C compiler ("indirection requires pointer operand"), with no workaround (binding the reborrows first is E0912). It blocked a user-written `split_at_mut` and so `[T].split_at_mut` (VERDICTS-108 §6.3 row 1). Filed as S2; the miscompile was found while fixing it.

- Filed: 2026-12-11 (found under GitHub #2405; `plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §6.1 E6).
- Status: fixed on branch `v0288/slicereb` (v0.2.88). `[T].split_at_mut` is unblocked.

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

## More forms, measured while fixing it

On develop `db07e2db7` and on `fix-develop-refcollapse` `2053a5e79` alike (that branch fixes `.*` of a by-value `&T` parameter at a fat `T`, not this):

| Form | Before |
| --- | --- |
| `(&a.*, n)`, `a : *[i32]` (the reproducer) | C error: `&((*a))` on a `__yo_slice_t` |
| `(&xs.*, n)` or `(&mut xs.*, n)`, `xs : &[i32]` / `&mut [i32]` | `._0 = (&(xs))`: with brace elision C stores the pair's address into `._0.ptr` and `0` into `._0.len` (only `-Wmissing-braces`); `s.len()` printed `0` for a two-element list |
| `(&v.*.*, n)`, `v : &ArrayList(i32)` (`Deref`'s projection) | C error: "cannot take the address of an rvalue of type `__yo_slice_t`" |
| `View(s : &a.*, n : 2)`, `s : &[i32]`, `a : *[i32]` | `.s = (*a)`: C error |
| `Cell(r : &p.*, n : 7)`, `r : &i32`, `p : *i32` (sized) | `.r = (*p)`: C error, int to pointer |
| `.Some(&a.*)` (an enum payload) | correct |
| `[&a.*, &a.*]` (an array element) | not a lend slot: the evaluator rejects `&a.*` there |

The E0912 on binding the reborrow to a local first is a second bug: `issues/2026-12-11-a-local-reborrow-of-a-raw-pointers-place-cannot-be-returned.md`.

## Root cause

The `&` marker of a lend into a reference slot of a composite (decision 43 step 3, T9) is peeled out of the tree; the slot's C is decided per composite in `src/codegen/exprs/`. The enum payload path (`other-fn-call.yo`) read the slot's type: a reference to an UNSIZED pointee (decision 49) holds the fat pair, so the lend is the pair the place reads through (`unsized_lend_pair_code` folds `(*F)` to `F`). The other two paths did not:

- The tuple element path (`tuple-fn.yo` `_build_tuple`) took `place_addr_code` of every lend, the address of the place, also when the place is unsized.
- The struct field path (`other-fn-call.yo`, the value-struct and newtype constructors) read only the evaluator's lend record (`_lend_field_addr`, the place's converted runtime type). `lend_place_reference_type` (`src/evaluator/utils.yo`) records it for a lend rooted at a name, and for a raw pointer's place only when the place's type is itself a reference, so a raw-rooted lend reached the field as the place's value.

## Fix and test

One helper, `reference_slot_operand` (`src/codegen/exprs/other-fn-call.yo`), gives the C of an operand in a slot of a composite from the slot's type: a reference to an unsized pointee is the fat pair (a reference value as it is, a lend folded through `unsized_lend_pair_code`), a reference to a sized pointee filled by a lend is the place's address, and a reference value is itself. The tuple element, struct field, newtype and enum payload paths all call it; `_lend_field_addr` is gone.

Tests in `tests/unsized-places.test.yo`: "a lend of an unsized place fills a tuple element, a struct field and a payload" (every row of the table above but the array), "split_at_mut over two raw halves lends both" (both halves write into the owner), and the E0911 negative (a `push` on the owner while a half lives).
