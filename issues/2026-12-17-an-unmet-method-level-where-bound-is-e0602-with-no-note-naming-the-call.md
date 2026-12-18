# E0602 for an unmet method-level `where` bound points at the bound in the `impl` and names no call

**Severity:** S3 — the error span is inside the library's `impl`, so a caller sees a location in code they did not write and no hint of which call or which type argument failed the bound.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F5).
- Status: open. Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Checked against the existing doc `issues/2026-12-04-an-unmet-bound-on-a-constructed-trait-prints-the-trait-s-members.md`: that doc is about the printed trait text (a member list where `Ord(T)` belongs). Its reproducer's span is also the bound, but it does not say the missing call-site note is part of the defect. Not a duplicate; both land in the same message builder.

## Reproducer

`tmp/fixme.yo` (probe `m14b.yo`):

```yo
Box2 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T, b : T));
impl(
  generic(T : Type),
  Box2(T),
  larger : (fn(self : &Self, where(T <: Ord(T))) -> &T)(cond((self.a > self.b) => &self.a, true => &self.b))
);
Opaque :: struct(v : i32);
main :: (fn() -> unit)({
  q := Box2(Opaque)(a : Opaque(v : i32(1)), b : Opaque(v : i32(2)));
  _ := q.larger();
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning is left out):

```text
error[E0602]: Type Opaque does not implement required trait (< : fn(lhs : &Self : ((== : fn(lhs : &Self, rhs : &Opaque) -> bool, != : fn(lhs : &Self, rhs : &Opaque) -> bool)), rhs : &Opaque) -> bool, <= : fn(lhs : &Self, rhs : &Opaque) -> bool, > : fn(lhs : &Self, rhs : &Opaque) -> bool, >= : fn(lhs : &Self, rhs : &Opaque) -> bool, cmp : fn(lhs : &Self, rhs : &Opaque) -> Ordering, max : fn(self : Self, other : Self) -> Self, min : fn(self : Self, other : Self) -> Self).
  --> tmp/mojo/m14b.yo:6:38
  |
6 |   larger : (fn(self : &Self, where(T <: Ord(T))) -> &T)(cond((self.a > self.b) => &self.a, true => &self.b))
  |                                      ^^
```

Line 11, `q.larger()`, the call that failed the bound, is not mentioned.

## Root cause

The unmet-bound message is built at the bound's token (`_unmet_trait_message`, `src/evaluator/types/function.yo`, the site the 2026-12-04 doc names) with no secondary location. The diagnostics have no note channel for the call yet (`src/diagnostics.yo:1252`: `notes` "empty for now"), but other errors already print a "note: in `f`, instantiated here" block (the E1102 output of `c2d` in the MJ20 question).

## Fix direction

Print the same "instantiated here" note at the call (`q.larger()`, with `T = Opaque`), and use the trait's name (the 2026-12-04 doc's fix) instead of its members.

## Test

Lands with the fix: a `tests/cli-cases/` case for the program above whose golden names the call line and `T = Opaque`.
