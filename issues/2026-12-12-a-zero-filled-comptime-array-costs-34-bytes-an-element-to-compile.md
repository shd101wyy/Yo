# A zero-filled comptime array costs 34 bytes an element to compile, and 3 bytes of C

**Severity:** S3. Compile time and memory grow with the size of a static region: a `heap.Tlsf` root's
`_HEAP :: Array(u8, N).comptime_fill(u8(0));` makes the compile, and above all the C compiler, pay for every byte of
the region, although the region is all zeros and lands in `.bss`.

Found 2026-12-12 by the VERDICTS-115 consultation (finding 4), measured with seed `yo 0.2.87` on the Linux box.

## Reproducer

```yo ignore
_R :: Array(u8, usize(4194304)).comptime_fill(u8(0));
holder :: (fn() -> *Array(u8, usize(4194304)))(addr_of(_R));
main :: (fn() -> unit)({
  _p := holder();
});
export(main);
```

| Region | `yo compile --emit-c --skip-c-compiler` | C file | clang `-O0` |
| --- | --- | --- | --- |
| none (a hello-world) | 12.7 s, 290 MB | | 1.1 s, 113 MB |
| 4 MiB | 14.2 s, 441 MB | 12.8 MB | 7.7 s, 469 MB |
| 16 MiB | 15.6 s, 830 MB | 50.5 MB | 28.7 s, 1.59 GB |

Per MiB: yo +0.2 s and +34 MB; +3 MB of C; clang +1.7 s and +92 MB.

## Root cause

`comptime_fill` (`__yo_array_fill`, `src/evaluator/builtins/array-fns.yo`) builds an `ArrayVal` of `N` element values,
and the constant emitter writes every element into the static's initializer (`{0, 0, 0, …}`).

## Fix

Two parts, independent:

1. Codegen writes an all-zero array (or any all-zero constant) as `{0}`. This removes the C half, the larger one, and
   changes no source.
2. The evaluator keeps a compact form for a filled array (one value and a length) until an element is written.

Until then `docs/*/EXPLICIT_ALLOCATORS.md` says what a region costs to compile, and the tree's cases use 64 KiB to
1 MiB regions.
