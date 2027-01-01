# `expect` on what a filtered iterator over references gives is refused, as if the result held the message

**Severity:** S2 — a valid program is refused; `unwrap`, or `expect` on an iterator that is not filtered, works.

**Found:** 2026-12-28, in `tests/internal/prove-report.test.yo`. The v0.2.95 candidate (1c8e61b91d) and the compiler of batch 6 of v0.2.96 both refuse it.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(String).new();
  xs.push(String.from("ab"));
  first := xs.iter().filter(v => v.contains("a")).next().expect("a proof");
  println(first);
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `msg`: the result is declared `(&String)`, whose origin does not name `msg`, and a result points only into the places its origin lists.
```

The error is raised in the body of `Option.expect` (`std/prelude.yo`), which returns the payload and nothing of `msg`. Each of these is accepted:

- `xs.iter().next().expect("a proof")`: no filter;
- `xs.get(usize(0)).expect("a proof")`;
- `xs.iter().filter(v => v.contains("a")).next().unwrap()`: no message.

Binding the option to a name first changes nothing.

## Cause

Not found. What differs is the item's type: `Filter` hands on the `Item` of the iterator it wraps, so `T` of `expect` may be a `&String` whose origin is elided, and `msg` is the only reference among the parameters that is written with an elided origin of its own. That is a guess from the four programs above.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/expect-on-the-next-of-a-filtered-iterator-over-references-is-refused.yo` (`scripts/origins-unsound.sh`).
