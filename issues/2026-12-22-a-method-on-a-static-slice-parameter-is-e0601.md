# A method call on a `&([u8], static)` parameter is E0601

**Severity:** S3 (valid code is refused at compile time; writing the dereference, `s.*.len()`, is accepted).

**Found:** 2026-12-22, by lane v92-clause-scope, while probing which declared origins a contract clause mishandles. No
contract is involved. The v0.2.90 seed and a develop-built binary (`49793c7018`) behave the same.

## Reproducer

```yo
n0 :: (fn(s : &([u8], static)) -> usize)(s.len());
main :: (fn() -> unit)({
  _ := n0("abc".as_bytes());
});
export(main);
```

`yo check f.yo`, rc=1:

```text
error[E0601]: Cannot unify incompatible types: "Slice(u8)" and "&Slice(u8)"
  --> f.yo:1:42
  |
1 | n0 :: (fn(s : &([u8], static)) -> usize)(s.len());
  |                                          ^
```

Accepted on both: the same body with `s : &([u8], p)` under `generic(p : Origin)`, `s(usize(0))` on the static
parameter, `s.*.len()`, and `&(str, static)` with `s.len()`.

## Root cause (not traced to a line)

A `&(U, static)` parameter over an unsized `U` binds by value as the static view (`is_static_view_slot`,
`src/types/utils.yo`), so its type at the call is the reference itself. The receiver of `len` on a slice is then
matched as `&Slice(u8)` against the `Slice(u8)` that the reference-binding path supplies for every other origin.

## Fix and test

Make the receiver match read the static view of a slice as it reads that of a `str`. Test: the reproducer as a row of
the static-reference language tests.
