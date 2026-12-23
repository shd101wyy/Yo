# A `&mut` reborrow through a `&mut &mut` is returned under the inner origin, so two of them live at once

**Severity:** S1: a safe program reads freed memory. `yo check` accepts it.

- Filed: 2026-12-23, found while probing the copy case of `issues/fixed/2026-12-23-a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.md`.
- Status: open. On a build named utr-1 (develop `6bf88a0432` or later). Older releases were not tried.

## Reproducer

`issues/repros/2026-12-23-a-mut-reborrow-through-a-mut-reference-to-a-mut-reference-is-returned-under-the-inner-origin.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &mut(ArrayList(i32), p)));
take :: (fn(generic(q : Origin), x : &mut &mut(ArrayList(i32), q)) -> W(q))(W(q)(m : &mut x.*.*));
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  mut(r) := &mut xs;
  s := take(&mut r);
  t := take(&mut r);
  e := s.m.index(usize(0));
  mut(i) := i32(0);
  while(i < i32(100), i = (i + i32(1)), {
    t.m.push(i);
  });
  println(e);
});
export(main);
```

`take` lends the list out of `x` for as long as `q`, which outlives the borrow of `r`. The second call gets the same list again, `s` and `t` are both live, and `t.m.push` moves the buffer that `e` points into. Compiled with `--sanitize address`:

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 4
... is located 0 bytes inside of 16-byte region
```

| Program | Result |
| --- | --- |
| `W(q)(m : &mut x.*.*)` with `x : &mut &mut(T, q)` (above) | accepted |
| `W(q)(m : x.*)`, the same with no reborrow written | accepted |
| the holder in place of the inner reference, `M(q)(m : &mut x.m.*)` with `x : &mut M(q)` | E0923, "the result … does not name `x`" |
| `-> &mut(i32, q)` with the body `x.*` | E0901 |
| `-> &mut(i32, q)` with the body `&mut x.*.*` | accepted at the definition; a binding of the call is E0951, "the projection borrows no argument" |

An exclusive reborrow through an outer reference may not outlive that reference: the result must name `x`, as the third row does. `x : & &mut(T, q)` with a shared reborrow has the same bound and was not tried.

## Root cause

Not traced. `return_check` (`src/evaluator/utils.yo`) judges the roots of the returned value; for the field form the root is `x` and is refused, and for the pointee form it is not.

## Test

The reproducer as an E0923 row in `tests/origins/unsound/`, with the second row's form and a shared twin.
