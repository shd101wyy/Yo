# A recursive generator consumed without a box fails gcc 15 at -O0

**Severity:** S2. A valid program is rejected: with gcc 15 as the C compiler,
`yo compile` and `yo test` at the default `-O0` fail in the C compiler on a
generator that consumes its own recursive call between two yields
(`tests/generators.test.yo`'s `subtree_size`). clang, gcc 14 and gcc 15 at
`-O2` accept the same C.

Found by the `v0288/yieldsfix` lane, whose gate ran `yo test` outside
`nix develop` (so `cc` was Ubuntu's gcc 15.2). Measured on develop 913dfa6b2.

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

`yo test ./tests/generators.test.yo` fails the same way under gcc 15
("0 of 27 tests in this batch ran: the batch failed to compile").

## Root cause

A generator's step function and its `next` are emitted with `_GEN_INLINE`,
`static inline __attribute__((always_inline))`
(`src/codegen/exprs/gen.yo`), so a consumer's loop holds the step's body. A
generator that consumes its own recursive call without a box calls its own
type's `next` from inside its step, so the step is recursively always-inlined.
gcc 15 rejects recursive `always_inline` at `-O0`; clang, gcc 14 and gcc 15
at `-O2` drop the attribute in silence.

Lane `v89-se` filed the same failure a second time (that copy is dropped
when COROUTINES CV-1a merges develop; this doc is the record): there the
`subtree_size` case of `tests/generators.test.yo` failed the same way with
gcc 14.3.0 at `-O0`, and clang 19 compiled and ran it. A recursive call
reached through a `Box` (`in_order`, `evens_down`/`odds_down` in that file)
compiles under gcc: the box's `next` is an out-of-line call.

## Fix direction

Emit the step and `next` of a generator type whose step reaches its own
`next` (the recursion `_check_frame_cycle` already sees for the boxed case)
without `always_inline`, and add a gcc-run test of `subtree_size`.
