# An inner reference read into a tuple, a record or `.Some(…)` keeps the outer place borrowed (E0911)

**Severity:** S2. A correct program is rejected. With `s := &r` and `r : &Foo`, `s.*` is the reference `r` holds, so
`t := (s.*, i32(7))` borrows what `r` points to and not `r`. The checker records `r` for `t`.

Found 2026-12-23 while probing rule O of VERDICTS-127 against the later-element check of literals (#2649). The v0.2.91
seed rejects the program with the same message, so neither change caused it.

## Reproducer

`tests/origins/accepted/an-inner-reference-read-into-a-literal-keeps-the-outer-place-borrowed.yo`:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
repoint :: (fn(generic(q : Origin), r : &mut&(Foo, q), to : &(Foo, q)) -> i32)({
  r.* = to;
  i32(1)
});
main :: (fn() -> unit)({
  a := Foo(n : i32(3));
  b := Foo(n : i32(4));
  mut(r) := &a;
  s := &r;
  t := (s.*, i32(7));
  k := repoint(&mut r, &b);
  println(t.0.n.to_string());
  println(k.to_string());
});
export(main);
```

```text
error[E0911]: Cannot write `r` here: `t` borrows `r` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `r`, the places inside it and the places containing it are not written or moved.
   --> tests/origins/accepted/an-inner-reference-read-into-a-literal-keeps-the-outer-place-borrowed.yo:13:21
```

`.{ x : s.*, k : i32(7) }` and `Option(&Foo).Some(s.*)` fail in the same way. These pass: `t := s.*`,
`(t : &Foo) = s.*`, and `u := s.*; t := (u, i32(7))`, which is the workaround.

## Root cause (not located)

A binding reads `s.*` through `_deref_read_held_into` (`src/evaluator/utils.yo`), which gives what the referent of
`s` holds. An element of a literal reaches the origin walk by another route, and what it records is the referent
`r` itself. The route has not been traced.

## Test

The fix adds the reproducer as an `accept` row in `tests/origins/unsound/`, with a record and a `.Some` beside the tuple.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/an-inner-reference-read-into-a-literal-keeps-the-outer-place-borrowed.yo` (`scripts/origins-unsound.sh`).
