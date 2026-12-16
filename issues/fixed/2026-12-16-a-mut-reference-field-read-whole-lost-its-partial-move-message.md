# A `&mut` reference field read whole lost its partial-move message under P1b-1b

**Severity:** S3. The diagnostic is misleading. `a := s.r` on a `&mut` field is still E0901, but the message no longer
says that the read would leave the holder partly moved, and the reborrow help is gone. The help it gives instead
(share the value with `Arc.new(...)`, or move its whole owner) does not fit a `&mut` field.

Found 2026-12-16 by the v0.2.90 union pre-gate on `integ/v0290` `75fb98bd8`: `scripts/cli-diff-test.sh` shard 1/6
reported a GOLDEN-DIFF for `check-a-mut-reference-field-read-whole-is-a-partial-move`. It is not a conflict between
rows: the `v0290/p1b1b` lane's own stage 1 prints the same message, and the seed (develop) prints the golden. The lane
did not re-record or fix the case.

## Reproducer

`tests/cli-cases/check-a-mut-reference-field-read-whole-is-a-partial-move/fixture/a.yo`:

```yo
S :: struct(r : &mut i32, n : i32);
main :: (fn() -> unit)({
  mut(x) := i32(1);
  s := S(r : &mut x, n : i32(0));
  a := s.r;
  a.* = i32(2);
});
export(main);
```

Expected (the golden, VERDICTS-76 row 12):

```text
error[E0901]: use of moved value: `s.r` is a `&mut` reference (`&mut i32`) held by its holder, and reading it whole would move it out, leaving the holder partly moved (Yo has no partial moves)
help: reborrow it: `&mut s.r.*` (`a := &mut s.r.*`, or the argument of a `&mut` parameter); `s.r.*` reads the value it refers to
```

On the union's stage 1:

```text
error[E0901]: use of moved value: cannot copy `s.r`, whose type `&mut i32` is move-only, and it cannot be moved either: it is a field of another value, and moving it out would leave that value partly moved (Yo has no partial moves). Move the whole value instead.
help: `&mut i32` is move-only (`&mut i32` is a `&mut` reference, and two copies of one exclusive borrow would alias): a value of it is moved, never copied. Lend it to a `&T` or `&mut T` parameter, move its whole owner, or share it: create it with `Arc.new(...)` and give each sharer its own `Arc.clone(...)` (`Rc.new`/`Rc.clone` within one thread; an `Rc(RefCell(...))` to write it).
```

## Root cause

Before P1b-1b, a bare reference field read in a by-value position was rejected at the read
(`reject_reference_field_without_deref`, `src/evaluator/exprs/property-access.yo`). For a `&mut` field, that rejection
is VERDICTS-76 row 12's E0901. P1b-1b (`field_read_binds_reference`) makes a `:=` initializer read the reference the
field holds, so the read is no longer rejected. A `&mut i32` is move-only, so the binding then reaches the generic
move-out check (`transfer_explicit_copy_value`, `src/evaluator/utils.yo`), which reports any field of another value
with its generic message.

## Fix

`src/evaluator/utils.yo`: the `&mut` message is now one helper, `_throw_mut_reference_field_partial_move`, with two
callers:

- `reject_reference_field_without_deref` (the bare read, as before);
- `transfer_explicit_copy_value`, for a field read whose type is a `&mut` reference. It reports at the field label,
  as before.

A move-only field of any other type keeps the generic message.

## Test

- `tests/cli-cases/check-a-mut-reference-field-read-whole-is-a-partial-move` passes again with its golden unchanged.
- `tests/borrow-spelling.test.yo` has a new `bs_mut_field_read_whole` row (`a := h.r` on a `&mut Point` field) that
  expects "reading it whole would move it out, leaving the holder partly moved". The row fails on the union's
  stage 1 and passes with the fix.
