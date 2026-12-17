# `derive(T, Debug)` fails for a struct with an `Option`, `Result`, array, slice or collection field

**Severity:** S2 — an agent's first `derive(T, Debug)` on a real struct is rejected: the error is raised inside the generated `impl`, names a method (`debug_fmt`) the user never wrote, and the only repair is to write the `Debug` impl by hand.

- Filed: 2026-12-16 from the language-feature gap audit (G1; `~/Workspace/Yo-wt/v0273/fable/AUDIT-2026-12-16-language-feature-gaps.md`).
- Status: fixed 2026-12-17 (part 1, the impls; `v0291/std-filler`, v0.2.91); part 2 is filed separately (see Fix).
- No duplicate: `issues/fixed/2026-11-29-a-derive-over-a-box-rc-or-arc-field-finds-no-impl-on-the-handle.md` fixed the same error for `Box`, `Rc` and `Arc` fields; `Option` and the rest were never filed.
- Related: `issues/fixed/2026-12-16-tuples-implement-no-eq-ord-hash-default-or-debug.md` (the tuple column of the same table) and `issues/fixed/2026-12-16-std-containers-and-bool-lack-eq-ord-hash-and-default-impls.md` (the other trait columns).

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ Debug } :: import("std/fmt");
P :: struct(a : Option(i32), s : String);
derive(P, Debug);
main :: (fn() -> unit)({
  p := P(a : .Some(i32(1)), s : `x`);
  assert(p.debug_string().len() > usize(0), "derive Debug with an Option field");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (built from `75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```text
error[E0610]: derive on "P" failed: No method "debug_fmt" on Option(i32): the type has no field or method with that name.
Receiver slot types probed: Option(i32), &Option(i32), &mut Option(i32), &&Option(i32).
  --> auto-generated://
// === START auto-generated code ===
impl(P, Debug(debug_fmt : ((self, f) -> { __yo_fr := f.spec_begin(""); f.write_str("P("); self.a.debug_fmt(f); f.write_str(", "); self.s.debug_fmt(f); f.write_str(")"); f.spec_end(__yo_fr) })))
// === END auto-generated code ===
:1:95
help: run `yo explain E0610` for more information
```

The same error, with the field's own type in place of `Option(i32)`, for each of these fields (audit probes `b2`, `b3`, `b4`, re-run on 2026-12-16 for `Option`, `Array(i32, 2)`):

| Field type | Message names |
| --- | --- |
| `Option(i32)` | `No method "debug_fmt" on Option(i32)` |
| `Result(i32, String)` | the same, for `Result` |
| `Array(i32, 2)` | `No method "debug_fmt" on Array(i32, 2)` |
| `ArrayList(i32)` | `No method "debug_fmt" on ArrayList(i32)` |
| `HashMap(String, i32)` | `No method "debug_fmt" on HashMap(String, i32)` |
| `Tuple(i32, i32)` | `No method "debug_fmt" on Tuple(0 : i32, 1 : i32)` |

Written directly, `` `${o:?}` `` over an `Option(i32)` or over an `Array(i32, 2)` is the same E0610 at the use site.

## Root cause

`Debug` is implemented for the primitives, `String`, `&T`, `Box`, `Rc`, `Arc` and `SourceLocation` (`std/fmt/display.yo`) and for no `Option`, `Result`, array, slice, tuple or std collection. `derive`'s rule is "each field through its own `Debug`", so the derive is only as wide as that list. `docs/en-US/DERIVE_TRAITS.md` documents the `ArrayList` row only.

Two parts, only the first is a defect in the derive's design:

1. The missing impls (the fix). `Option`, `Result`, `Array(T, N)`, `&[T]`, `ArrayList`, `HashMap`, `HashSet`, `Deque`, `BTreeMap`, `PriorityQueue`, `OrderedMap` and `Range` get `Debug` impls in `std/`. The tuple impls need a compiler builtin and are tracked in the tuple doc.
2. The diagnostic. The error is reported at column 95 of generated text under `auto-generated://`. It should point at the field in the `derive` line's struct and say "field `a : Option(i32)` has no `Debug` impl", as E0602 does for the other seven traits' bounds.

## Test

Lands with the fix: rows in `tests/derive.test.yo` deriving `Debug` over a struct with one field of each type above and comparing the formatted text, plus one `tests/cli-cases/` golden for the diagnostic of part 2 on a field type that stays without `Debug`.

## Fix

Part 1 fixed 2026-12-17 by `v0291/std-filler` (v0.2.91): `Debug` impls for `Option`, `Result`, `Array(T, N)`, `&[T]`,
`Range`, `RangeInclusive`, `ArrayList`, `Deque`, `HashMap`, `HashSet`, `BTreeMap`, `PriorityQueue` and `OrderedMap`
(`std/fmt/display.yo` and each collection module), with Rust's shapes (`Some(1)`, `[1, 2]`, `{a: 1}`, `{a, b}`,
`1..3`); tuples of 2 to 4 elements get theirs from the same branch (the tuple doc). `derive(T, Debug)` over a struct
holding any of them compiles, and `` `${o:?}` `` formats one directly. `docs/{en-US,zh-CN}/DERIVE_TRAITS.md` carry the
coverage table.

Tests: `tests/fmt-display.test.yo` ("derive(Debug) over Option, tuple, array and Result fields", and a `Debug` row per
type), and the "has a Debug text" and "derive over a struct with a … field" rows in `tests/collections/*.test.yo`.

Part 2, the diagnostic, is not fixed: a field type with no `Debug` impl still reports E0610 inside the generated text.
It is filed on its own as
`issues/2026-12-17-a-derive-over-a-field-with-no-impl-is-reported-inside-the-generated-text.md`.
