# Binding a cell-lent `&mut` result through a reference parameter is E0951: an arena passed as `&Arena` cannot bind what it allocates

**Severity:** S2 — a valid program is rejected: inside a function that takes the arena by reference
(`fn(arena : &Arena)`, ZIG_STYLE_ALLOCATORS §4.1's `tokenize(src, &arena)`), `t := arena.alloc(v)` reports that
the projection borrows no argument. The same call used inline (`arena.alloc(v).*`) or returned
(`-> &mut(T, arena)`, the forwarding row of `tests/unsafe-cell.test.yo`) is accepted, and so is the binding in
the frame that owns the arena.

- Filed: 2026-12-21, by lane `v91-arena-std` (the A4 tokenizer benchmark,
  `scripts/bench/arena-tokenizer.yo`, keeps its bump-arena round in `main` because of it).
- Status: open. Present on develop `425e1e8ea3`. A `&mut B` parameter fails the same way.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
_S :: struct(a : i32);
B :: struct(_s : UnsafeCell(_S));
impl(
  B,
  alloc_a : (fn(self : &Self, v : i32) -> &mut(i32, self))({
    s := self._s.get();
    unsafe(consume(s.*.a = v));
    &mut s.*.a
  })
);
f :: (fn(b : &B) -> i32)({
  t := b.alloc_a(i32(1));
  t.*
});
main :: (fn() -> unit)({
  b := B(_s : UnsafeCell.new(_S(a : i32(0))));
  _x := f(&b);
});
export(main);
```

```text
error[E0951]: Cannot bind `t` to `(b.alloc_a)(i32(1))`: the projection borrows no argument, so its place has no storage to borrow.
   --> lparam2.yo:10:9
   |
10 |   t := b.alloc_a(i32(1));
   |         ^
help: a projection's result borrows an argument's place — for a `&mut` result, a `&mut` argument or a `&` one whose type holds an `UnsafeCell`: declare the method with a `&mut` receiver (`self : &mut Self`), or return the value instead of a borrow
help: run `yo explain E0951` for more information
```

## Root cause (not yet traced to a line)

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) collects no place for the
receiver when it is a reference parameter: the cell-lend arm (`cell_lend`) adds `local_borrow_place_of(&root.arg)`
only when `holder_roots` is empty, and the reference-binding arm above it (`root_arg_is_ref_binding`, then
`origin_of`) or the read-through arm may consume the root first, leaving `places` empty with
`reads_through_reference` unset, so the E0951 check at the end fires. The binding should be rooted at the
parameter (the caller's arena), with a shared loan, as the forwarding projection already is
(`_projection_call_root_error` in `src/evaluator/builtins/ptr-fns.yo`).

## Fix and test

Root a cell-lent binding at a reference-parameter receiver. Test: the reproducer passes `yo check` (a row in
`tests/unsafe-cell.test.yo`), and `scripts/bench/arena-tokenizer.yo` can move its bump round into a function
taking `&Arena`.
