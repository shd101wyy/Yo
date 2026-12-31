# An element of a list field, read in a closure whose parameter is a `&`, passes a `const` pointer and the C build fails

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler; `for` instead of the closure works.

**Status:** FIXED in v0.2.99.

**Found:** 2026-12-27, in the prover's `join` (`src/verifier/yir/gen.yo`), by the first build that ran clang without `-w`. v0.2.93, v0.2.94 and the
v0.2.95 candidate (1c8e61b91d) all fail.

## Reproducer

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
S :: struct(vals : ArrayList(i32));
main :: (fn(io : Io) -> unit)({
  mut(xs) := ArrayList(S).new();
  xs.push(S(vals : ArrayList(i32).from([i32(1), i32(2)])));
  assert(xs.iter().all(one => (one.vals(usize(0)) == i32(1))), "each list begins with 1");
});
export(main);
```

```text
error: passing 'const __yo_t_… *' to parameter of type '__yo_t_… *' discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
  return (((*yo_id_…(&(*__yo_v_one).__yo_v_vals, 0ULL)) == …
note: passing argument to parameter '__yo_v_self' here
```

`one.vals.index(usize(0))` fails the same way, and `one.vals.len()` does not.

## Cause

Not looked for beyond the C. The closure's parameter is a pointer to `const`, so the address of its field is one too, and the emitted `index` of
`ArrayList` takes a pointer that is not. The two fixed bugs of this kind added a cast at the call
(`issues/fixed/2026-12-16-an-element-read-through-a-shared-reference-values-star-passes-a-const-pointer.md`,
`issues/fixed/2026-12-20-a-cell-reached-through-a-shared-reference-is-passed-as-a-const-pointer-to-a-non-const-parameter.md`); a field of a closure's
parameter is not among the places they cover.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a closure whose parameter is a reference reads through it".
