# A generator whose step consumes its own recursive call fails to compile under gcc: "recursive inlining"

**Severity:** S2 — a valid program (a generator that consumes a recursive call to its own function between two yields, GENERATORS G-2) fails the C compile with gcc, the default `cc` on most Linux systems; clang compiles and runs it. `yo test ./tests/generators.test.yo` with gcc fails the whole batch (0 of 27 tests run). CI builds with clang, so no gate sees it.

- Filed: 2026-12-13, found by lane v89-se while running `tests/generators.test.yo` with gcc 14.3.0 (the systemd unit had no `nix develop`, so `cc` was gcc). Unrelated to that lane's change.
- Status: fixed 2026-12-13 (`v0288/gccinline`). Reproduced on `v0289/se` `67514a401` (develop `913dfa6b2` plus SE-A, which touches no codegen) with gcc 14.3.0; clang compiles it.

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

Every generator's step and `next`, and the `Iterator` method whose body is `__yo_gen_next(self)`, were emitted `static inline __attribute__((always_inline))` (`_GEN_INLINE`, `src/codegen/exprs/gen.yo`; the method's linkage is `internal_function_linkage`, `src/codegen/functions/declarations.yo`). When a step consumes a generator of its own type directly (no box: the recursive generator is a local of the step, ended before the `yield`, not a field of the frame), the step calls the `Iterator` method, which calls `next`, which calls the step: a cycle of three `always_inline` functions. gcc rejects an `always_inline` call it cannot inline ("recursive inlining" at `-O0`/`-O1`; at `-O2` it inlines a self-recursive one once and accepts it); clang drops the attribute on a recursive call silently. Two generators that consume each other in their steps make the same cycle through both. A recursive call through `Box.new(...)` breaks it: `Box`'s `Iterator` method is a plain `static inline` function, and a `Box(Dyn(Iterator))` call goes through the vtable wrapper.

## Fix

Recursion detection in the emitter (`src/codegen/exprs/gen.yo`). While a step is emitted, every call to a generator's `Iterator` method (`note_gen_next_call`, from `_c_func_name` in `src/codegen/exprs/other-fn-call.yo`) and every `<G>_next` call records an edge from the step's generator to the callee's. After every step is emitted, `emit_gen_function_declarations` declares each requested generator's step and `next`: a generator on a cycle of these edges (`_recursive_gen_steps`) gets a `static inline` step without `always_inline`, the one out-of-line call on the cycle; its `next` and every other generator's step and `next` keep `always_inline`. The attribute moved from the definitions to these declarations, which precede every definition; clang's output for a non-recursive generator is the same program (its step and `next` declarations moved to the end of the declarations section).

Regression test: the cli-case `tests/cli-cases/a-generator-consuming-its-own-recursive-call-compiles-under-gcc` runs a test file with a self-recursive generator (`subtree_size`), two mutually recursive ones and a non-recursive one under `--cc gcc`; before the fix its batch fails to compile (0 of 3 tests run).
