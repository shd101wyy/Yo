# `std/libc/stdlib`'s `qsort` and `bsearch` cannot be called: C wants a callback over `const void *`

**Severity:** S3 — two raw libc bindings fail to compile at every use; `std` has its own sort and search.

- Filed: 2026-12-24 by the E0638 lane; the class was found by the v0.2.92 header-checker census (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5).
- Status: open. Reproduced on `yo 0.2.92` (a stage 1 of develop near `da69739ee6`), clang 21, at `-O0` and `--optimize 2`.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ qsort } :: import("std/libc/stdlib");
cmp :: (fn(a : *void, b : *void) -> int)({
  x := unsafe((*i32)(a).*);
  y := unsafe((*i32)(b).*);
  if(x < y, int(-1), int(1))
});
main :: (fn() -> unit)({
  (xs : Array(i32, 3)) = [i32(3), i32(1), i32(2)];
  unsafe(qsort((*void)(addr_of(xs(usize(0)))), usize(3), usize(4), cmp));
  println(&xs(usize(0)));
});
export(main);
```

```text
q.out.c:2448:116: error: incompatible function pointer types passing 'int (void *, void *)' to parameter of type '__compar_fn_t' (aka 'int (*)(const void *, const void *)') [-Wincompatible-function-pointer-types]
```

With the header checks on, the error is E0638 at the declaration in `std/libc/stdlib.yo`.

## Root cause

The header's comparator takes `const void *`. Yo's pointer types have no `const`, so the C function type of `cmp` differs from the header's, and C refuses to convert one to the other.

## Fix direction

Give a callback's pointer parameter a spelling that emits `const`, which is a language question. Or remove both from `std/libc/stdlib`: declaring `compar : *void` would satisfy the header (C converts `void *` to a function pointer), but a Yo function does not cast to `*void` ("Expected a pointer type or comptime_str"), so no caller could pass one. A program can bind a wrapper from its own header whose callback takes `void *` (checked: it sorts).

## Test

Lands with the fix: a run of `qsort` and `bsearch` in `tests/`.
