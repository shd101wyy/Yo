# A compile-time array read at run time is emitted as a C compound literal at every read site

**Severity:** S3 — a performance observation: at `-O0` (the default `Optimize.Debug`) each read rebuilds the table; the generated C holds one copy of the table per read site.

**Status:** fixed in v0.2.98 by the new printer; the old one went in v0.2.99. Test: `tests/cli-cases/a-compile-time-table-is-one-constant`.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F8; MJ22 `global_constant`). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`, by reading the emitted C; run time was not re-measured (the study measured `-O0`: clang copies the table with `memcpy` per iteration and gcc writes 16 stores; at `-O2` both read constant data).

## Reproducer

`tmp/fixme.yo` (probe `t1.yo`):

```yo
{ assert } :: import("std/assert");
K :: [
  u32(1),
  u32(2),
  u32(3),
  u32(4),
  u32(5),
  u32(6),
  u32(7),
  u32(8),
  u32(9),
  u32(10),
  u32(11),
  u32(12),
  u32(13),
  u32(14),
  u32(15),
  u32(16)
];
sum :: (fn(n : usize) -> u32)({
  mut(s) := u32(0);
  mut(i) := usize(0);
  while(i < n, {
    s = (s + K(i));
    i = (i + usize(1));
  });
  s
});
main :: (fn() -> unit)({
  assert(sum(usize(16)) == u32(136), "136");
});
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std --emit-c --skip-c-compiler`, the loop body in `sum` (a line shortened to the part that matters):

```text
__yo_v_s = ((uint32_t)__yo_add_chk_u((unsigned long long)(__yo_v_s), (unsigned long long)((Array_uint32_t_16){ .data = { 1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U, 12U, 13U, 14U, 15U, 16U } }.data[__yo_idx_chk((size_t)(__yo_v_i), (size_t)(16), "tmp/mojo/t1.yo", 11, 14)]), ...
```

The table is a compound literal inside the loop, so it is materialized per iteration unless the C compiler hoists it.

## Root cause

A compile-time aggregate that run-time code reads is emitted inline at the use as its literal value; codegen has no "one `static const` per compile-time aggregate" form. `std/crypto/sha256.yo` holds 64 round constants read in its hot loop (the study's *verify*: whether the constructor form emits the same way).

## Fix direction

Emit one `static const` per compile-time aggregate that run-time code reads, and index that (the study's MJ22, size S, codegen).

## Test

Lands with the fix: a `tests/cli-cases/` emit-C case asserting that the table appears once outside the loop, plus the program above run in `tests/`; the `-O0` timing is measured on an idle box before and after.
