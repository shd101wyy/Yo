# `yo compile --sanitize address` at `-O1` and above misses a double free of a block that clang removes

**Severity:** S3 (a diagnostic tool reports nothing; no program behaves differently)
**Status:** fixed 2026-12-28 (v0.2.96): `_keep_heap_calls` in `src/cli.yo` passes `-fno-builtin-malloc`, `-calloc`, `-realloc` and `-free` with `--sanitize address` and `--sanitize leak`. Test: `tests/cli-cases/sanitize-address-keeps-the-heap-calls`
**Found:** 2026-12-25, while reproducing `issues/fixed/2026-12-25-a-return-over-a-branch-that-ends-in-a-return-drops-a-moved-local-again.md`

## Reproducer

With v0.2.93, whose C drops `e` twice on the failing path:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
parse :: (fn(s : String, limit : usize) -> Result(usize, i32))(cond((s.len() > limit) => .Err(i32(1)), true => .Ok(s.len())));
run :: (fn(ok : bool, limit : usize) -> Result(usize, i32))({
  e := String.from("a heap text that is long enough to be on the heap");
  n := cond(ok => try(parse(e, limit)), true => usize(0));
  .Ok(n)
});
main :: (fn() -> unit)({
  match(run(true, usize(3)), .Ok(_) => println("ok"), .Err(_) => println("err"));
});
export(main);
```

| `yo compile --sanitize address` | Result |
| --- | --- |
| `--optimize 0` | `attempting double-free` |
| `--optimize 1`, `--optimize 2` | `err`, no report |
| the C at `-O1` with `-fno-builtin-malloc -fno-builtin-free -fno-builtin-calloc` | `attempting double-free` |

`yo test` compiles at `-O0` and reports it.

## Root cause

Nothing reads the string's bytes, so clang removes the `malloc` and both `free`s before the sanitizer's calls are added. A string built at run time is read, and is reported at every level.

## Fix

Pass the three flags with `--sanitize address` and `--sanitize leak`. Until then, look for such a fault at `--optimize 0`.
