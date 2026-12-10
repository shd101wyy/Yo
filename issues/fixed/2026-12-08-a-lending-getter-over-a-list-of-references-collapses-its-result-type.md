# A lending getter over a list of references collapses `&T` to `T` (`ArrayList(&(str, static)).get`)

**Severity:** S2 — `xs.get(i)` on a collection whose element is itself a reference is rejected; `xs(i)` is the workaround.

Found 2026-12-08 by lane v86-p1p4 while sweeping STD_RUST_ALIGNMENT P-1 (the getters lend: `get -> Option(&T)`).
Seen on the v0.2.84 seed and on a develop binary (b9ce676e7) with the P-1 std.

## Reproducer

`issues/repros/2026-12-08-get-on-a-list-of-references.yo` (needs the P-1 std, where `ArrayList.get` returns `Option(&T)`):

```yo
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(values : &ArrayList(&(str, static))) -> bool)({
  v := match(values.get(usize(0)), .Some(s) => s.*, .None => "none");
  v == "a"
});
main :: (fn() -> unit)({
  mut(values) := ArrayList(&(str, static)).new();
  values.push("a");
  b := f(&values);
});
export(main);
```

```
error[E0601]: Incompatible types for field "value":
- Expected: &&str
- Given  : &str
    --> issues/repros/2026-12-08-get-on-a-list-of-references.yo:3:20
```

## What does and does not fail

| Variant | Result |
| --- | --- |
| `get`'s body `.Some(&self(index))`, `.Some(&_ptr.add(index).*)` or `.Some(self.index(index))` | the same E0601 |
| a non-generic `g :: (fn(x : &(&(str, static))) -> Option(&(&(str, static))))(.Some(x))` | checks |
| `values(i)` (the `Index` read of the element) | checks |

## Root cause

Generics were not the cause. The same body without generics fails the same way:
`V :: struct(x : &(str, static))` with `get : fn(self : &Self) -> Option(&(&(str, static)))` returning
`.Some(&self.x)` is E0601 "Expected &&str, Given &str", and `(y : &(&(str, static))) = &v.x` is E0601 "Expected &str,
Given str". The non-generic row in the table above passed a reference binding (`.Some(x)`), not a lend of a field.

The cause is in how the evaluator types the operand of a lend. P3 (`plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §7)
makes `&r` on a reference binding lend `r`'s own storage, a `&&T`. A FIELD of reference type did not follow it.
`_reference_field_read_place` (`src/evaluator/exprs/property-access.yo`) typed a lend operand `h.r` as the place it
refers to (decision 43 step 2, N1e-2). The only exceptions were a store target and `&mut h.r` on a `&` field
(VERDICTS-78 Q1). So `&h.r` was a `&T`, and a `&str` field went through the R1 read rule to the same `&T`.

The constructor's T9 path (`src/evaluator/calls/type.yo`) and a call's (`t9_lend_type`,
`src/evaluator/calls/helper.yo`) made it worse. A written lend of any other place whose type is a reference kept the
place's own type as the lend's: a raw pointer's dereference `&ptr.*` (ArrayList's `get` body), a reference's
dereference, a subscript. In a generic body at `T := &U`, every spelling of a lend of a `T`-typed place therefore
dropped one layer against the declared `&T`: `.Some(&self.x)`, `y := &self.x; .Some(y)`, `(&self.x, n)`,
`.Some(&_ptr.add(i).*)`, and `id(&self.x)` into `fn(generic(U), a : &U)`, which solved `U := str` (E0619). The
generic body was not parametric over a reference `T`, and the P-1 getters were the first std code to reach it.

## Fix

Fixed 2026-12-09 in v0.2.87 (lane `refcollapse`; coordinator ruling: P3 for every place). A lend `&p` / `&mut p` of a
place whose type is a reference lends the place itself, a `&&T` / `&mut &T`:

- Every lend site records a field operand, as it records an atom (`note_self_lend_operand`): call arguments, a
  constructor's reference field, a tuple element, a local borrow and a reference-field store.
- `_reference_field_read_place` makes such an operand a self place (`mark_reference_self_place`) in spelled code. It
  does so in compiler-synthesized code too when the slot takes a reference to a reference (`is_self_lend_forced`),
  and `&mut h.r` on a `&` field does so in every tree, as before. Codegen already emitted a self place's own storage.
- The T9 paths type any other written lend of a place of reference type as `&place_ty` (`lend_place_reference_type`).
- `&mut m.r` on a `&mut` field lends the slot too
  (`issues/fixed/2026-11-25-does-mut-h-r-on-a-mut-reference-field-lend-its-slot-or-its-referent.md`, option B).
- A written lend of a `&str` place is a `&&str` too (coordinator ruling, 2026-12-09). `&s` with `s : &str` no longer
  stands for the `str` at a `&str` or `&U` slot: `takes_str(&s)` is E0601, and its help names `&s.*` and `s`, and
  `id(&s)` solves `U := &str`. Decision 49 S2 keeps only the bare `&str` value (`written_lend_of_place`, at the
  argument lowering, the binder solve and a function value's parameter bind).
- A binding that holds a reference by value (`y := &x`, then `&y`) is a self place under a lend, like a reference
  parameter.
- The VERDICTS-74 static-subset walk (`_static_value_roots`, `src/evaluator/utils.yo`) reads a `match` like a
  `cond`: it walks the arm values and skips the scrutinee. A `&&str` payload read through `s.*` is static.
- Codegen reads a place of fat reference type through a thin pointer as `((*p))` (`thin_deref_code`)
  (`issues/fixed/2026-12-09-a-method-call-on-an-index-read-of-a-str-list-emits-a-dot-on-a-pointer.md`).
- The referent is lent with `&h.r.*`, or passed bare as `h.r` at a `&T` slot. The E0601 at a `&T` slot names
  `&h.r.*`, at a constructor field as well as at a parameter.

Tests: `tests/collections/getters-lend.test.yo` ("ArrayList(&str).get lends a `&&str`", the reproducer included) and
`tests/borrow-spelling.test.yo` (a reference field, a generic struct at `T := &str` / `&i32` / `i32`, and two negatives).
The `xs(i)` workarounds in `tests/rc.test.yo` and `tests/str.test.yo` are `.get(i)` again.
