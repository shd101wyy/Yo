# A generator function's result does not keep its `&mut` argument's loan in the caller

**Severity:** S1 — safe code is accepted that moves and drops a list while a generator still holds a `&mut` borrow of it; the generator then writes freed memory (AddressSanitizer: heap-use-after-free).

Found 2026-12-15 by lane `v90-s1-vpin` (Claude Opus 5.5) while probing which results keep a `&mut` parameter's borrow
(`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`).
Reproduced on the stage 1 of develop `239c917dc` built by the v0.2.88 seed.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections");
o :: (fn(buf : &mut ArrayList(i32)) -> Impl(Iterator(Item := i32)))({
  gen({ buf }() => {
    buf.push(i32(42));
    yield(i32(buf.len()));
  })
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  q := o(&mut xs);
  ys := xs;
  drop(ys);
  for(q, v => {
    println(&v);
  });
});
export(main);
```

`yo check` accepts it (no diagnostic). `yo compile --sanitize address`, run:

```text
==3321441==ERROR: AddressSanitizer: heap-use-after-free on address 0x6e72dcfe0014 at pc 0x63773e7eb4a5 bp 0x6e52db1fe830 sp 0x6e52db1fdff0
0x6e72dcfe0014 is located 4 bytes inside of 16-byte region [0x6e72dcfe0010,0x6e72dcfe0020)
SUMMARY: AddressSanitizer: heap-use-after-free
```

The same holds for a read: `q := o(&mut x); y := x; _ := q;` with `x : i32` checks clean, and so does a result of
type `Option(Impl(Iterator(Item := i32)))` whose payload is such a generator.

## Root cause (to confirm)

The caller's borrow checker gives the call's result no loan of the `&mut` argument when the result is an opaque
`Impl(...)` value: GENERATORS G7 says the elided origin of an opaque result is every reference parameter
(`_result_may_point_into_params` reads it so for the ABI), but the loan the caller records for the binding `q` does not
include `xs`. So `ys := xs` (a move out of a place a live `&mut` borrows, E0911) and the drop pass. The verifier's walk
has the matching gap (fixed in the doc above); the checker's is the memory-safety one.

## Test

A `tests/` case (or a `tests/generators/corpus/` row) with the reproducer's `ys := xs` and the read variant: E0911
naming `q` as the live borrow of `xs`.
