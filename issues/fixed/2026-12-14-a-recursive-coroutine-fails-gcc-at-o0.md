# A recursive coroutine fails gcc at -O0: its step and `resume` form an `always_inline` cycle

**Severity:** S2 — a valid program is rejected: with gcc as the C compiler, `yo compile` and `yo test` at the default `-O0` fail in the C compiler on a coroutine that resumes its own recursive call, unboxed in a nested block or through E0944's `Box.new(...)` repair. clang compiles it.

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found by the second reader's review of `v0289/coro` at `824cfc4e3` (finding F3), before C-1 merged. It is the coroutine twin of `issues/fixed/2026-12-13-a-recursive-generator-consumed-without-a-box-fails-gcc-15-at-o0.md` (#2460).

## Symptom

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
depth :: (fn(n : i64) -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    (mut(below) : i64) = i64(0);
    if(n > i64(0), {
      mut(c) := depth(n - i64(1));
      below = match(c.resume(first), .Yielded(v) => v, .Complete(r) => r);
    });
    x := yield(below + first);
    x + n
  })
);
main :: (fn() -> unit)({
  mut(c) := depth(i64(3));
  match(c.resume(i64(1)), .Yielded(v) => println(`yielded ${v}`), .Complete(r) => println(`done ${r}`));
  match(c.resume(i64(5)), .Yielded(v) => println(`yielded ${v}`), .Complete(r) => println(`done ${r}`));
});
export(main);
```

Inside `nix develop` (gcc 14.3.0, clang 21):

```text
$ yo compile tmp/fixme.yo --cc gcc -o fixme
tmp/rv/f3a-gcc.c:4000:42: error: inlining failed in call to ‘always_inline’ ‘__yo_t_14032280179827724227_resume’: recursive inlining
yo: error: compile: C compiler failed (exit 1) on tmp/rv/f3a-gcc.c
$ yo compile tmp/fixme.yo --cc clang -o fixme && ./fixme
yielded 4
done 8
```

The boxed form (`mut(c) := Box.new(depth(n - i64(1))); … c.*.resume(arg)`) fails the same way on `…_step`.

## Root cause

#2460 leaves a generator's step out of the `always_inline` set when the step-call graph puts it on a cycle (`_recursive_gen_steps`, `src/codegen/exprs/gen.yo`). The graph's edges come from `_note_step_callee`, which only `_generate_member_call`'s `next` recorded, and from `_gen_next_callee_of`, which matched only a method whose body is `__yo_gen_next(self)`. `generate_coro_resume` recorded no edge and a `Coroutine` method (`__yo_coro_resume(self, arg)`) was never matched, so no coroutine was ever on a cycle: its step and its `resume` (both `always_inline`, `declarations.yo`'s `internal_function_linkage`) called each other.

## Fix

`generate_coro_resume` records the edge (`_note_step_callee`), and `_gen_next_callee_of` also matches `__yo_coro_resume(self, arg)`. A recursive coroutine's step is then `static inline` without the attribute, as a recursive generator's is; its `resume` keeps it.

## Tests

`tests/coroutines.test.yo`, "a recursive coroutine resumes its own recursive call" (both forms). Outside `nix develop` (the box's gcc 15) and inside it with `--cc gcc`, the file failed in the C compiler before the fix.
