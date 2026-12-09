# A field read through a reference a call returns is an internal error, spelled `.*.n` or not

**Severity:** S1 — a valid program (`o.unwrap().*.n` as a call argument) is rejected with an internal error; binding the reference first (`r := o.unwrap(); r.*.n`) works.

Found 2026-12-08 by lane v86-p1p4: with the lending getters (STD_RUST_ALIGNMENT P-1), `xs.get(i).unwrap().n` is
the natural first spelling of a field read on an element. Seen on the v0.2.84 seed and on develop b9ce676e7.

## Reproducer

`issues/repros/2026-12-08-field-read-through-a-call-returned-reference.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ assert } :: import("std/assert");
_AlTag :: struct(n : i32);
derive(_AlTag, Clone);
main :: (fn() -> unit)({
  t := _AlTag(n : i32(4));
  o := Option(&_AlTag).Some(&t);
  assert(o.unwrap().n == i32(4), "x");
});
export(main);
```

```
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> issues/repros/2026-12-08-field-read-through-a-call-returned-reference.yo:8:20
```

The VALID spelling `assert(o.unwrap().*.n == i32(4), "x")` fails the same way. Outside a call argument the
unspelled `x := o.unwrap().n;` reports `error: Failed to evaluate, got ((o.unwrap)().n)`. With the reference bound
first, `r := o.unwrap(); assert(r.*.n == i32(4), "x")` checks.

## Root cause (not located)

A member read (`.n`, or `.*` then `.n`) whose base is a call returning a reference leaves the operand with no
`ExprInfo` when it is itself an argument of a call, and that call's parameter check reports the missing entry as
an internal error; the unspelled form is not given E0623 either (the F1 rule is checked for a bound name, not for
a call result).

## Test

The fix adds `assert(o.unwrap().*.n == i32(4), …)` and `comptime_expect_error(o.unwrap().n, "write")` (the E0623
repair) to `tests/deref-explicit.test.yo`. Until then `tests/collections/array-list.test.yo` binds the lend first.
