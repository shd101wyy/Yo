# `Deque(String).into_iter().next()` is E0901: `DequeIter.next` copies a move-only element

**Severity:** S2 — a valid by-value walk of a `Deque` of any move-only element (`String`, `ArrayList`, a `Drop` type) is rejected, so `for(d, x => ...)` and `ArrayList.extend(d)` cannot take such a deque; `ArrayListIter` moves its elements out, `DequeIter` does not.

**Found:** 2026-11-29, by STD_RUST_ALIGNMENT PR S-2, while testing `ArrayList.extend` over a `Deque(String)`.

## Reproducer (`tmp/fixme.yo`)

```yo
{ String } :: import("std/string");
{ Deque } :: import("std/collections/deque");
main :: (fn() -> unit)({
  mut(d) := Deque(String).new();
  d.push_back(`x`);
  mut(it) := d.into_iter();
  _ := it.next();
});
export(main);
```

## Error (tree stage-1 built from `wip/v0281-s1`, and the v0.2.80 seed)

```
error[E0901]: use of moved value: cannot copy what `DequeIter(String).next` copies (its element), whose type `String` is move-only, and it cannot be moved either: it is the value a pointer or reference points to, and that storage still owns it (a dereference copies, it never moves).
    --> tmp/fixme.yo:7:10
    |
  7 |   _ := it.next();
    |          ^
...
note: raised here, inside the standard library
    --> std/collections/deque.yo:416:34
    |
416 |           value := (buf.add(idx)).*;
    |                                  ^
```

## Root cause

`DequeIter.next` and `next_back` read each element with `(buf.add(idx)).*`, a copy of the slot. For a move-only `T` that is rejected. `ArrayListIter` (`std/collections/array-list.yo`) reads with `__yo_ptr_read(p.add(i))`, moving the element out bitwise, and its `Drop` drops only the elements not yet yielded and then empties the list so the list's own `Drop` frees just the buffer. `DequeIter` has no such `Drop`: the iterator holds the whole `Deque`, whose `Drop` drops every live slot, so simply switching to `__yo_ptr_read` would double-drop a yielded element.

## Fix sketch

Move out with `__yo_ptr_read` in `next` and `next_back`, and give `DequeIter` a `Drop` like `ArrayListIter`'s: drop the not-yet-yielded window (`_pos` up to `_pos + _remaining`), set the deque's length to zero, then let the deque free its buffer. The collections' iterator reshaping is STD_RUST_ALIGNMENT PR S-3, which edits the same iterators, so the fix belongs there or right after it.

## Test (lands with the fix)

`tests/collections/deque.test.yo`: a `Deque(String)` walked by value (`for(d, s => ...)` and `d.into_iter().collect(ArrayList(String))`) yields every element in order and frees each exactly once (a `Drop` counter), including a walk abandoned half way. It fails today at compile time with the E0901 above.

## Fixed, 2026-12-28

`DequeIntoIter` moves each element out of the ring (`__yo_ptr_read`) and has a `Drop`, as
`ArrayListIntoIter` does: it drops the elements not yet yielded and sets the deque's length
to zero, so the deque's own `Drop` frees only the buffer. Tests:
`tests/collections/deque.test.yo`, "Deque into_iter - a move-only element moves out in
order, dropped once" and the two after it.
