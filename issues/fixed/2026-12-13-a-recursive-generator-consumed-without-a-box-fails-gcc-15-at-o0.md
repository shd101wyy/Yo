# A recursive generator consumed without a box fails gcc 15 at -O0

**Severity:** S2. A valid program is rejected: with gcc as the C compiler,
`yo compile` and `yo test` at the default `-O0` fail in the C compiler on a
generator that consumes its own recursive call between two yields
(`tests/generators.test.yo`'s `subtree_size`), so
`yo test ./tests/generators.test.yo` runs none of its tests. gcc is the
default `cc` on most Linux systems. clang accepts the same C, and so does gcc
at `-O1` and `-O2`.

**Status: FIXED** (`v0288/gccinline`): the step of a generator whose step can
reach itself through the generators it consumes is emitted `static inline`
without `always_inline`; every other step and every `next` keeps the attribute.

Found by the `v0288/yieldsfix` lane, whose gate ran `yo test` outside
`nix develop` (so `cc` was Ubuntu's gcc 15.2), and by the `v0289/se` lane with
gcc 14.3.0. Measured on develop 913dfa6b2 with gcc 14.3.0 (the nix shell),
gcc 15.2.0 (Ubuntu) and clang 21.1.7: both gcc versions fail at `-O0` and
compile the reproducer at `-O1` and `-O2`; clang compiles it at `-O0`. CI
builds with clang, so no gate saw it.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
// A recursive generator consumed between two yields: no box, so its `next`
// is called from inside its own step function.
down :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    if(n <= i32(0), {
      return();
    });
    mut(below) := i32(0);
    for(down(n - i32(1)), k => {
      below = (below + k);
    });
    yield(below + i32(1));
  })
);
main :: (fn() -> unit)({
  for(down(i32(3)), v => println(`${v}`));
});
export(main);
```

```text
$ cc --version | head -1
cc (Ubuntu 15.2.0-16ubuntu1) 15.2.0
$ yo compile tmp/fixme.yo -o fixme
fixme.bin.c:3913:50: error: inlining failed in call to 'always_inline' '__yo_t_16860545528114887950_step': recursive inlining
yo: error: compile: C compiler failed (exit 1) on fixme.bin.c
$ yo compile tmp/fixme.yo -o fixme --optimize 2 && ./fixme
3
$ yo compile tmp/fixme.yo -o fixme --cc clang && ./fixme
3
```

The nix shell's gcc gives the same error at `-O0`:

```text
$ nix develop . --command bash -c 'gcc --version | head -1'
gcc (GCC) 14.3.0
$ yo compile tmp/fixme.yo -o fixme --cc gcc
x.c:3913:50: error: inlining failed in call to 'always_inline' '__yo_t_14144350707971874601_step': recursive inlining
yo: error: compile: C compiler failed (exit 1) on x.c
```

`yo test ./tests/generators.test.yo` fails the same way under gcc
("0 of 27 tests in this batch ran: the batch failed to compile").

## Root cause

Before the fix every generator's step and `next` was emitted with
`_GEN_INLINE`, `static inline __attribute__((always_inline))`
(`src/codegen/exprs/gen.yo`), and so is the `Iterator` method whose body is
`__yo_gen_next(self)` (`internal_function_linkage`,
`src/codegen/functions/declarations.yo`), so a consumer's loop holds the step's
body. When a step consumes a generator of its own type directly (no box: the
recursive generator is a local of the step, ended before the `yield`, not a
field of the frame), the step calls that type's `Iterator` method, which calls
`next`, which calls the step: a cycle of three `always_inline` functions. gcc
rejects an `always_inline` call it cannot inline ("recursive inlining") at
`-O0`; at `-O1` and above it accepts the same C. clang drops the attribute on
a recursive call in silence. Two generators that consume each other in their
steps make the same cycle through both.

A recursive call reached through `Box.new(...)` is not affected: the box's
`next` is the vtable's `__yo_v_next` entry, a `static` wrapper function called
through a function pointer, so that cycle has a call which is not
`always_inline`. The evaluator's G12 `_check_frame_cycle`
(`src/evaluator/builtins/gen.yo`) does not see this shape: it reports a frame
that keeps a generator of its own type across a `yield` (an infinite frame),
and a recursive call consumed inside one step is no field of the frame.

## Fix

Recursion detection in the emitter. While a step is emitted
(`gen_step_enter` / `gen_step_leave`, `src/codegen/functions/context.yo`),
every function its code calls by name is noted for it (`note_step_call`, from
`_c_func_name` in `src/codegen/exprs/other-fn-call.yo`), and every direct
`<G>_next` call records an edge from the step's generator to `G`
(`_note_step_callee`). After every step is emitted,
`emit_gen_function_declarations` (`src/codegen/codegen-c.yo`) declares each
requested generator's step and `next`: a generator whose step can reach itself
through these calls (`_gen_step_edges`, `_recursive_gen_steps`; a call to a
generator's `Iterator` method is an edge to the generator its `self` has) gets
a `static inline` step without `always_inline`, the one out-of-line call on the
cycle. Its `next` and every other generator's step and `next` keep
`always_inline`.

The attribute moved from the definitions to these declarations, which precede
every definition. gcc 14.3.0, gcc 15.2.0 and clang 21.1.7 all apply a
declaration's `always_inline` to the definition that follows it: compiled at
`-O0`, the emitted `tests/generators.test.yo` keeps only the recursive step
as a symbol in its object file. clang's C for a non-recursive generator is the
same program; its step and `next` declarations moved to the end of the
declarations section.

Regression test: the cli-case
`tests/cli-cases/a-generator-consuming-its-own-recursive-call-compiles-under-gcc`
runs a test file with a self-recursive generator (`subtree_size`), two
mutually recursive ones and a non-recursive one under `--cc gcc`. Before the
fix its batch fails to compile (0 of 3 tests run) under gcc 14.3.0 and gcc
15.2.0; after it 3 of 3 pass under both and under clang.
