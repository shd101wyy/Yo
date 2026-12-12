# A generator whose step consumes its own recursive call fails to compile under gcc: "recursive inlining"

**Severity:** S2 — a valid program (a generator that consumes a recursive call to its own function between two yields, GENERATORS G-2) fails the C compile with gcc, the default `cc` on most Linux systems; clang compiles and runs it. `yo test ./tests/generators.test.yo` with gcc fails the whole batch (0 of 27 tests run). CI builds with clang, so no gate sees it.

- Filed: 2026-12-13, found by lane v89-se while running `tests/generators.test.yo` with gcc 14.3.0 (the systemd unit had no `nix develop`, so `cc` was gcc). Unrelated to that lane's change.
- Status: open. Reproduces on `v0289/se` `67514a401` (develop `913dfa6b2` plus SE-A, which touches no codegen) with gcc 14.3.0; clang 19 compiles it.

## Reproducer

`tmp/fixme.yo` (the `subtree_size` case of `tests/generators.test.yo`):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
TreeNode :: struct(value : i32, left : i32, right : i32);
derive(TreeNode, Copy, Clone);
/// A tree of five nodes, in-order 1 2 3 4 5, rooted at index 0.
_tree5 :: (fn() -> ArrayList(TreeNode))({
  mut(t) := ArrayList(TreeNode).new();
  t.push(TreeNode(value : i32(3), left : i32(1), right : i32(2)));
  t.push(TreeNode(value : i32(2), left : i32(3), right : i32(-1)));
  t.push(TreeNode(value : i32(5), left : i32(4), right : i32(-1)));
  t.push(TreeNode(value : i32(1), left : i32(-1), right : i32(-1)));
  t.push(TreeNode(value : i32(4), left : i32(-1), right : i32(-1)));
  t
});
/// The size of the subtree at `at`: each recursive generator is consumed by
/// a loop that ends before the `yield`, so it is no field of the frame and
/// needs no box.
subtree_size :: (fn(t : &ArrayList(TreeNode), at : i32) -> Impl(Iterator(Item := usize)))(
  gen({ t, at }() => {
    if(at < i32(0), {
      return();
    });
    mut(below) := usize(0);
    for(subtree_size(t, t(usize(at)).left), k => {
      below = (below + k);
    });
    for(subtree_size(t, t(usize(at)).right), k => {
      below = (below + k);
    });
    yield(below + usize(1));
  })
);
main :: (fn() -> unit)({
  t := _tree5();
  for(subtree_size(&t, i32(0)), k => println(&k));
});
export(main);
```

`yo compile tmp/fixme.yo --cc gcc -o tmp/fx`:

```text
tmp/fx.c:4147:50: error: inlining failed in call to ‘always_inline’ ‘__yo_t_17190088614942766624_step’: recursive inlining
 4147 | static inline __attribute__((always_inline)) int __yo_t_17190088614942766624_step(__yo_t_17190088614942766624* sm, size_t* __yo_res) {
      |                                                  ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
tmp/fx.c:4240:7: note: called from here
yo: error: compile: C compiler failed (exit 1) on tmp/fx.c
```

With `--cc clang` it compiles and prints `5`. A recursive call reached through a `Box` (`in_order`, `evens_down`/`odds_down` in the same test file) compiles under gcc: the box's `next` is an out-of-line call.

## Root cause

Every generator's step function and the `next` that calls it are emitted `static inline __attribute__((always_inline))` (`_GEN_INLINE`, `src/codegen/exprs/gen.yo:280`; the `next` wrapper in `src/codegen/functions/declarations.yo:817`). When the step consumes a generator of its own type directly (no box: the recursive generator is a local of the step, not a field of the frame), the step calls its own `next`, which inlines the step again: an always-inline cycle. gcc rejects an `always_inline` function it cannot inline; clang drops the attribute on a recursive call silently.

## Fix

Not fixed. The emitter should not mark a step (or its `next`) `always_inline` when the step reaches its own type's `next`, or should break the cycle with one out-of-line copy, as the dyn path does. Regression test: run `tests/generators.test.yo` (or the reproducer as a test there) with `--cc gcc`; it fails today.
