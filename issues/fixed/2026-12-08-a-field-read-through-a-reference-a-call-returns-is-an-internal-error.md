# A field read through a reference a call returns is an internal error, spelled `.*.n` or not

**Severity:** S1 — a valid program (`o.unwrap().*.n` as a call argument) is rejected with an internal error; binding the reference first (`r := o.unwrap(); r.*.n`) works.

**Fixed:** 2026-12-23, v0.2.93, by #2666.

Found 2026-12-08 by lane v86-p1p4: with the lending getters (STD_RUST_ALIGNMENT P-1), `xs.get(i).unwrap().n` is
the natural first spelling of a field read on an element. Seen on the v0.2.84 seed and on develop b9ce676e7.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ assert } :: import("std/assert");
_AlTag :: struct(n : i32);
derive(_AlTag, Clone);
main :: (fn() -> unit)({
  t := _AlTag(n : i32(4));
  o := Option(&_AlTag).Some(&t);
  assert(o.unwrap().*.n == i32(4), "x");
});
export(main);
```

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> tmp/fixme.yo:8:20
```

With the reference bound first, `r := o.unwrap(); assert(r.*.n == i32(4), "x")` compiled.

The report also asked for E0623 at the unspelled `o.unwrap().n`. That was a mistake: `.` reads through a `&`/`&mut` reference (VERDICTS-73), so the spelling is valid, as `self.n` is, and both v0.2.92 and develop compile it. E0623 is for a payload member behind a handle, and a call that returns a reference to a handle gives it.

## Root cause

The `.*` arm for a place whose type is a reference (`_evaluate_property_access_node`, `src/evaluator/exprs/property-access.yo`) took a written `.*` only on a name, a field read or another `.*`. On any other expression that yields a reference, a call such as `o.unwrap()`, no arm applied, the property lookup looked for a field named `*`, and the node was left without an `ExprInfo`. #2666 widened the arm to every operand that is not a projection call.

## Test

`tests/deref-explicit.test.yo`: "a field read through a reference a call returns" and "a handle behind a reference a call returns takes its own star". `tests/collections/array-list.test.yo` reads the lend without binding it.
