# A closure written from its type records no loan of what it captures

**Severity:** S1. `yo check` accepts a closure that outlives the place it reads, with no `unsafe`.

**Status:** fixed (v0.2.96). Tests: `tests/closure-capture-list.test.yo`, "a closure written from its type …" and the two
`comptime_expect_error`s after them.

- Filed: 2026-12-28, by the lane that fixed
  `issues/fixed/2026-12-27-a-returned-future-that-holds-a-reference-parameter-inside-a-value-reads-the-callees-dead-frame.md`.
- Component: `src/evaluator/calls/closure-type.yo`.
- Seen with a build of `17a646fd6c` and with the v0.2.95 candidate.

## Reproducer

`issues/repros/2026-12-28-a-closure-written-from-its-type-records-no-loan-of-what-it-captures.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
_make :: (fn() -> Impl(Fn() -> usize))({
  s := String.from("a text that is long enough for the heap");
  h := Option(&(String, s)).Some(&s);
  Impl(Fn() -> usize)(match(h, .Some(x) => x.len(), .None => usize(0)))
});
main :: (fn(io : Io) -> unit)({
  f := _make();
  println(`${f()}`);
});
export(main);
```

`yo check` ends with 0. With `--optimize 0 --sanitize address` and `detect_stack_use_after_return=1`:

```text
ERROR: AddressSanitizer: stack-use-after-return
```

The same closure written with `=>` is refused: E0912, "Cannot return a value holding `s`". A write of `s` while the closure
lives was accepted too.

## Root cause

A closure literal has two evaluators. The one for `(…) => body` registers on the capture struct the places that its captures
borrow (`register_capture_borrows`), which the escape, freeze and exclusivity checks read. The one for `Impl(Fn(…) -> R)(body)`
registered nothing. It also captured a `&T` binding by value: E0901 over a move-only referent, and invalid C where the binding
is a pointer in C.

## Fix

Both evaluators run the same steps, in `src/evaluator/values/anonymous-function.yo`: `references_spelled_in`,
`push_reference_frame`, `take_reference_captures`, `capture_struct_fields` and `register_literal_borrows`.
