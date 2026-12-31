# A field's reference to a reference: the declared origin admits a result of another origin, and a shared inner reference is refused

**Severity:** S1. The first half is a use after free in safe code; the second refuses a valid program.

- Status: fixed 2026-12-24 (v0.2.94). Found in the review of the merge of
  `issues/fixed/2026-12-23-a-mut-reborrow-through-a-mut-reference-to-a-mut-reference-is-returned-under-the-inner-origin.md`
  with the fix that reads a field's origins at the instance.

## Reproducer 1: a wrong accept

`tests/origins/unsound/outer-borrow-field-instance-exchanged.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
one :: (fn() -> ArrayList(i32))({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  xs
});
P :: (fn(comptime(a) : Origin, comptime(b) : Origin) -> comptime(Type))(struct(x : &(&mut(ArrayList(i32), a), a), y : &(ArrayList(i32), b)));
first :: (fn(generic(a : Origin, b : Origin), h : &P(b, a), k : &(ArrayList(i32), a)) -> &(ArrayList(i32), a))(&h.x.*.*);
use :: (fn(ys : ArrayList(i32)) -> i32)(ys.index(usize(0)).*);
main :: (fn() -> unit)({
  xs := one();
  mut(ys) := one();
  i := &mut ys;
  h := P((ys, i), xs)(x : &i, y : &xs);
  v := first(&h, &xs);
  n := use(ys);
  println(&(v.index(usize(0)).* + n));
});
export(main);
```

It passed `yo check`; under ASan: `AddressSanitizer: heap-use-after-free`.

**Cause.** `h.x` of `h : &P(b, a)` lives for the function's `b`. The root rule
of a place reached through a reference (`_reborrow_root_error`) asks the
reference's own origin after the outer one, and read it from the field as the
constructor declares it: `&(…, a)`, with the constructor's `a`. The function has
an `a` too, the result names it, and the place was admitted. A field read
directly (`&h.x.*`) already asked the instance (`_field_own_type`).

## Reproducer 2: a valid program refused

`tests/origins/unsound/outer-borrow-field-shared-inner-pos.yo`: with
`R(p) = struct(r : &mut(&(ArrayList(i32), p), p))`,

```yo ignore
held :: (fn(generic(q : Origin), x : &mut R(q)) -> S(q))(S(q)(m : &x.r.*.*));
```

```text
error[E0923]: Cannot return a value holding `x.r`: the result is declared `S(origin(q))`, whose origin does not name `x`, and a result points only into the places its origin lists.
```

**Cause.** `x.r.*` is rewritten to the node `x.r`, so `x.r.*.*` crosses two
references at one node: `r` itself and the one stored where `r` points. The walk
read the mode of `r` (`&mut`) and went on outward, but the inner reference is
shared, so what it points to is reached without `x`.

## Fix

`reference_crossed_at` (`src/evaluator/utils.yo`) gives the inner reference when
it is shared, and both walks ask it. `_reborrow_root_error` reads a field's
origin at the instance.

## Tests

In `tests/origins/unsound/`: `outer-borrow-field-instance-exchanged` (a use after
free before), its `-mut` form and `-pos` twin, `outer-borrow-field-shared-inner-pos`,
and `outer-borrow-field-shared-inner-whole` (the shared reference itself is
stored behind the `&mut`, so a reborrow of it stays E0923).

A projection of the second form, `-> &(ArrayList(i32), q)` with the body
`&x.r.*.*`, checks now, and its C does not compile:
`issues/fixed/2026-12-22-a-result-that-reborrows-through-a-nested-reference-emits-a-const-pointer.md`.
