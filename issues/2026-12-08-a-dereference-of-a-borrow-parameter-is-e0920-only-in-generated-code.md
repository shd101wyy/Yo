# A dereference of a borrow parameter is E0920 only in generated code

**Severity:** S3: written code and generated code disagree on one expression. `lhs.*` on a `&` borrow
parameter is accepted in written code and rejected with E0920 in compiler-generated
(`auto-generated://`) code, so a template copied from a written impl fails when the compiler
generates it.

Found 2026-12-08 by REMOVE_MACROS RM-2 (lane v86-rm2): the builtin `derive(T, Eq(T))` first generated
`std`'s rule text `(!=) : ((lhs, rhs) -> not(lhs.* == rhs.*))`, and the prelude's
`derive(Pragma, Eq(Pragma))` failed. The builtin now writes `not(lhs == rhs)`: a borrow reads as its
value (decision 43). Measured with the stage-1 compiler of branch `v0286/rm2` and the tree's `std`.

## Reproducer

```yo
E2 :: enum(A, B);
impl(
  E2,
  Eq(E2)(
    (==) : ((lhs, rhs) -> match(lhs, .A => match(rhs, .A => true, _ => false), .B => match(rhs, .B => true, _ => false))),
    (!=) : ((lhs, rhs) -> comptime_eval("lhs.* == rhs.*"))
  )
);
main :: (fn() -> unit)({
  _x := (E2.A != E2.B);
});
export(main);
```

```text
error[E0920]: `lhs` is a `&` borrow: a borrow reads as its value, and `.*` does not apply to a borrow.
  --> auto-generated://comptime-string
```

The same body written directly, `(!=) : ((lhs, rhs) -> (lhs.* == rhs.*))`, checks clean, and so does
`f :: (fn(a : &E2, b : &E2) -> bool)(a.* == b.*);`.

## Cause

Not traced to a line. The E0920 arm is in `src/evaluator/exprs/property-access.yo` (the
"`.*` on a borrow" check, after the pointer-dereference paths); written code takes an earlier
dereference path for the same `lhs.*` and never reaches it.

## Expected

One answer for both. Decision 43 says a borrow reads as its value and `.*` does not apply to it, so
the written form is the one that should be E0920 (with `yo fix` dropping the `.*`), or both accept
it. A test pins whichever is decided, for a written and a generated body.
