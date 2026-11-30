# A derive over a `Box`, `Rc` or `Arc` field finds no impl on the handle: `derive(Debug)` is E0623 at auto-generated code, and `Eq`/`Ord`/`Hash` over an `Arc` field do not compile

**Severity:** S2 — valid programs are rejected: `derive(Debug)` on any struct or enum with a `Box`/`Rc`/`Arc` field whose payload is `Debug` fails with E0623 pointing at `auto-generated://`, and a derived `Eq`, `Ord` or `Hash` does not compile over an `Arc` field.

Found 2026-11-29 while gating VERDICTS-78 Q2 (lane v81-display-q2) on `wip/v0281-display-pr2` `4363e0126` (develop `5cc23fb6f` plus Q3 PR 2).

## Reproducer

```yo
{ assert } :: import("std/assert");
{ Debug } :: import("std/fmt");
P :: struct(x : i32);
derive(P, Debug);
S :: struct(b : Box(P), r : Rc(P));
derive(S, Debug);
K :: struct(a : Arc(i32));
derive(K, Clone, Eq(K), Ord(K), Hash);
main :: (fn() -> unit)({
  s := S(b : Box.new(P(x : i32(1))), r : Rc.new(P(x : i32(2))));
  assert(s.debug_string() == "S(P(1), P(2))", "Debug");
  k := K(a : Arc.new(i32(3)));
  assert(k == K(a : Arc.new(i32(3))), "Eq");
});
export(main);
```

## Error

Tree-built binary, the std of `4363e0126`:

```text
error[E0623]: derive on "S" failed: `(self.b)` has type `Box(P)`, which has no member "debug_fmt"; its payload `P` has one. `.` does not read through a handle.
  --> auto-generated://
// === START auto-generated code ===
{ __yo_fr := f.spec_begin(""); f.write_str("S("); self.b.debug_fmt(f); f.write_str(", "); self.r.debug_fmt(f); f.write_str(")"); f.spec_end(__yo_fr) }
// === END auto-generated code ===
:1:58
```

With the `Debug` derive removed, the next one fails:

```text
error[E0610]: derive on "K" failed: No matching call found for operator "==" with receiver type "Arc(i32)"
     --> std/prelude.yo:8591:55
     |
8591 |             quote(lhs.(unquote(field.name.to_expr())) == rhs.(unquote(field.name.to_expr())))
```

`derive(K, Hash)` is accepted at the `derive` line and fails at the first `hash` call:

```text
error: Type "Arc(i32)" does not implement trait "Hash".
```

Before the fix `derive(Eq(K), Ord(K))` over an `Rc(i32)` field failed one operator later:

```text
error[E0610]: derive on "K" failed: No matching call found for operator "<" with receiver type "Rc(i32)"
```

and `derive(S, Debug)` over `Box(P)` and `Rc(P)` fields at `debug_fmt`, as above. `Rc(T)` and `Box(T)` had `Eq` and `Hash` but no `Ord`; none of the three had `Debug`.

## Root cause

VERDICTS-73 F2 deleted member forwarding: `.` never reads through a handle, so a member of the payload is reached with `.*` (E0623). A derive writes its field operations as members of the field: `__derive_debug_body` emits `self.f.debug_fmt(f)`, `__derive_eq` emits `lhs.f == rhs.f`, `__derive_ord` emits `lhs.f.cmp(&rhs.f)`. On a handle field each of those asks the handle's own type for a trait it did not implement: the handles had no `Display`/`Debug` at all, `Arc(T)` had no `Eq`/`Hash`, and none had `Ord`.

VERDICTS-78 Q2 is the design answer: the traits whose meaning is the payload's value are declared impls of the handle's own type, bounded on the payload. This is the gap it closes.

## Fix

`impl(generic(T : ?Sized), where(T <: Debug), Box(T) | Rc(T) | Arc(T), Debug(…))` in `std/fmt/to_string.yo`, and `Ord` for the three plus `Eq` and `Hash` for `Arc(T)` in the prelude. A derived body's `self.f.debug_fmt(f)`, `lhs.f == rhs.f` and `lhs.f.cmp(&rhs.f)` now resolve on the handle and act on the payload. The derives themselves are unchanged.

`derive(Clone)` and `derive(Hash)` already had a `Deref` arm (`(type_of(self.f) <: Hash).hash(&self.f, hasher)`, `(type_of(self.f) <: Clone).clone(&self.f)`), which reaches the same impls by the bound instead of by member lookup; they needed the handle's `Hash` all the same, so `derive(Hash)` over an `Arc` field was failing too. (Both arms were deleted in v0.2.82: the derive now spells `self.f.clone()` / `self.f.hash(hasher)` for these fields, as for any other.)

## Test

`tests/fmt-display.test.yo`, "a derive reads a handle field through the handle's impls": `derive(_FdHolder, Eq(_FdHolder), Ord(_FdHolder), Hash, Debug)` over a `Box(String)` field and an `Arc(i32)` field. Before the fix the file does not compile (its first error is the `==` one above, at `_FdHolder`); after it, the test passes with the tree-built binary.

## Not covered

The v0.2.80 seed still rejects `derive(Ord)` over a handle field with E0616 (`"cmp" is a method of Arc(i32) and of its payload i32`), because it evaluates the tree with member forwarding alive. Nothing under `src/` or `std/` derives `Ord` (or `Debug` over a handle field), so the seed builds the tree; a user program with such a derive compiles with the tree-built binary only.
