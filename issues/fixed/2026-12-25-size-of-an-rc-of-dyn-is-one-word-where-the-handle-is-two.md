# `size_of(Rc(Dyn(T)))` is one word where the handle is two, so a list of them writes past its buffer

**Severity:** S1 — `ArrayList(Rc(Dyn(T))).push` stores 16-byte handles in a buffer sized for 8-byte ones: a heap overflow from safe code.

Found by the layout assertions (`YO_LAYOUT_CHECK`) on `tests/cell-handles.test.yo`, `closure`, `dyn`,
`dyn-pointer-kinds`, `explicit-allocators` and `fmt-display`.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Area :: trait(area : (fn(self : &Self) -> i32));
Square :: struct(side : i32);
impl(Square, Area(area : (fn(self : &Self) -> i32)(self.side * self.side)));
main :: (fn(io : Io) -> unit)({
  mut(xs) := ArrayList(Rc(Dyn(Area))).new();
  (mut(k) : i32) = i32(0);
  while(k < i32(9), k = (k + i32(1)), {
    (r : Rc(Dyn(Area))) = dyn(Rc.new(Square(side : k)));
    xs.push(r);
  });
  println(`${xs.len()} ${size_of(Rc(Dyn(Area)))}`);
});
export(main);
```

With `--sanitize address`: `heap-buffer-overflow … 0 bytes after 32-byte region`, inside `ArrayList.push`.

## Root cause

The cell of an `Rc(Dyn(T))` or an `Arc(Dyn(T, ...))` is not a pointer to a counted struct: it is the pair
`{ data, vtable }` over the block `dyn(Rc.new(v))` built (decision 49 S2, `is_dyn_cell_type`, `src/types/guards.yo`).
`get_size_of_type` (`src/types/utils.yo`) answered every `ref` struct with one word, this cell included, so `size_of` of
the handle and of every aggregate that holds one was a word short. The alignment was right.

## Fix

`get_size_of_type` answers two words for a dyn cell. Test: `tests/size-of-declared-types.test.yo`.
