# A `&mut` reborrow through a `&mut &mut` is returned under the inner origin, so two of them live at once

**Severity:** S1: a safe program reads freed memory. `yo check` accepts it.

- Filed: 2026-12-23, found while probing copies of a holder read through a reference.
- Status: fixed 2026-12-24 (v0.2.94). Found on a build of develop `6bf88a0432` or later.

## Reproducer

`issues/repros/2026-12-23-a-mut-reborrow-through-a-mut-reference-to-a-mut-reference-is-returned-under-the-inner-origin.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &mut(ArrayList(i32), p)));
take :: (fn(generic(q : Origin), x : &mut&mut(ArrayList(i32), q)) -> W(q))(W(q)(m : &mut x.*.*));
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

The origin walk (`origin_of`, `src/evaluator/utils.yo`) stops at the first reference a lend crosses and takes that reference's own origin. In `&mut x.*.*` that reference is `x.*`, a separate node of type `&mut(T, q)`; its origin was computed as a field read of a parameter, which holds nothing of this function: an empty set. So the value had no root, and `return_check` and the store checks had nothing to judge. The place the reference is stored in, `x`, was lost.

The holder form was refused by accident of its shape: the evaluator rewrites `x.m.*` to the node `x.m`, so no reference is crossed on the way and the place `x.m` is rooted at `x`. One step further down (`&mut x.m.*.f`, or `&mut x.m.f`) the walk crosses `x.m`, and that form was accepted too: a method `part(self : &mut Self) -> W(q)` over a `&mut(B, q)` field had the hole.

A second walk judges a reference result (`_projection_root_error`, `src/evaluator/builtins/ptr-fns.yo`): it admitted every `.*` through a reference.

The same lost root left a local's reborrow unprotected: `s := W(xs)(m : &mut x.*.*)` beside `t := W(xs)(m : &mut x.*.*)`, or two reborrows below a local holder's `&mut` field, were two live `&mut` with no call between them.

A generic body had one more gap. At `T := &mut U` the instance's result type `G(T, q)` holds `T`'s own elided origin, and a result with an elided origin was judged as if it spelled none.

## Fix

The rule is Rust's. A lend that crosses a `&mut` reference also holds the place that reference is stored in, and so on outward; a shared reference on the way ends the walk, because it is `Copy`. Both walks follow it. A place of this frame that the reference is stored in (a by-value `h` in `&mut h.m.f`) is frozen by the reborrow and does not bound it (`LocalBorrowPlace.path_only`), unless its drop may write through the reference (Rust's E0713). `return_check` reads the origins a generic definition spells from the definition's type when the instance's type elides one.

## Tests

`tests/origins/unsound/outer-borrow-*.yo`: 27 refused programs and 16 accepted twins (two more accepted and three more refused ones are of `issues/fixed/2026-12-24-a-shared-reference-behind-a-mut-reference-field-is-refused-and-a-fields-origin-is-read-as-declared.md`). 17 of the refused ones were a heap-use-after-free under ASan before the fix.
