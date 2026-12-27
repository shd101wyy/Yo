# A local borrow of a collection's element, taken as the value of a block, an `if`, a `cond` or a `match`, lends a copy

**Severity:** S1 (writes through the borrow are lost, with no diagnostic; the borrow points at a dead temporary)
**Status:** fixed (v0.2.96). Tests: `tests/local-borrows.test.yo`, the three "a borrow of an element in an arm …" and the ones
after them.
**Found:** 2026-12-28, in v0.2.95 and develop, while changing `src/codegen/chunk-assembly.yo`: a test of it stopped with ASan's `stack-use-after-scope`

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(lists) := ArrayList(ArrayList(u8)).new();
  lists.push(ArrayList(u8).new());
  mut(rest) := ArrayList(u8).new();
  mut(i) := usize(0);
  while(i < usize(4), i = (i + usize(1)), {
    into := if(i < usize(2), &mut lists(usize(0)), &mut rest);
    into.push(u8(i));
  });
  println(`${lists(usize(0)).len()} ${rest.len()}`);
});
export(main);
```

It prints `0 2`; `2 2` is right. With `--sanitize address` it stops at the `push` with `stack-use-after-scope`.

| `into :=` | Result |
| --- | --- |
| `&mut lists(usize(0))` | refused, E0927: a local borrow needs a place |
| `{ &mut lists(usize(0)) }` | accepted, `0 0` |
| `if(…, &mut lists(usize(0)), &mut rest)`, and the same with `cond` | accepted, `0 2` |
| `match(i, usize(0) => &mut lists(usize(0)), _ => &mut rest)` | accepted, `0 3` |
| `if(…, &mut a, &mut rest)` over two locals | right |

## Root cause

E0927 looks at the initializer's own shape: `&mut lists(0)` is no place, because the element comes from `Index`'s
projection, and is refused. The same expression as the tail of a block or an arm is not looked at. The emitter then
lends a copy whose scope is the arm:

```c
if (__yo_v_i < 2ULL) {
  T tmp = (*index(&__yo_v_lists, 0ULL));
  into = &tmp;
}
```

## Fix

Ask the question of E0927 of the value each arm yields, or lower a projection in that position to the pointer the
projection returns, which is what an argument `f(&mut lists(0))` gets. The second accepts the program and is right.
Either way the emitter must never take the address of a temporary for a borrow that outlives its block.

## What was done

The second way. `generate_address_of` (`src/codegen/exprs/ptr-fns.yo`) takes the pointer that the projection returned. A borrow that is
a value and has no place in the emitted C is an error of the emitter now, not a temporary.

The evaluator had the same hole: it typed the arm's lend and judged nothing about its place. It kept the read method `index` for a
`&mut` lend, and it accepted `&mut` of a place that is read-only: a field or an element of a `&T` parameter, a binding without
`mut`, an `Rc`'s payload. With the emitter alone corrected, such a write would have gone through a shared borrow. An arm, a tuple's
element, a constructor's field, a payload and a store into a reference field now share one check, `judge_mut_lend_value`.

`into := &mut lists(usize(0))` stays E0927: a binder's `&place` takes a named place, and `lists.index_mut(usize(0))` is the spelling
for an element.
