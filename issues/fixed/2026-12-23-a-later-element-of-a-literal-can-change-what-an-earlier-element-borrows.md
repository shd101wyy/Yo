# A later element of a literal can change what an earlier element borrows

**Severity:** S1 — `t := (s.as_str(), clear(&mut s)); println(&t.0);` passes `yo check` and reads freed memory.

**Found:** 2026-12-23, by lane `v93-ref-reads`, while reading for `issues/fixed/2026-12-22-a-call-result-reference-in-a-tuple-is-emitted-as-its-referent.md`. Reproduces with v0.2.91.

**Fixed:** 2026-12-23.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
clear :: (fn(v : &mut String) -> i32)({
  v.* = String.from("another string, long enough");
  i32(1)
});
main :: (fn() -> unit)({
  mut(s) := String.from("hello, a heap string long enough");
  t := (s.as_str(), clear(&mut s));
  println(&t.0);
});
export(main);
```

```text
ERROR: AddressSanitizer: heap-use-after-free
```

| Earlier element | Tuple | Array | Record |
| --- | --- | --- | --- |
| a projection call, `s.as_str()` | use after free | use after free | use after free |
| a reference binding, `r := s.as_str()` | use after free | accepted by `check` | accepted by `check` |
| a binding of a sized place, `r := &s` | reads the changed value | not a form of an array | not a form of a record |
| a lend, `&s` | E0910 | not a form of an array | not a form of a record |

A struct or enum constructor (`T(r : s.as_str(), n : clear(&mut s))`, `.A(s.as_str(), clear(&mut s))`) is a call, and was E0910 already.

## Root cause

The elements of a literal are evaluated in order, and the literal's value holds what each one borrows. Decision 28 checks a call's later arguments against the loans its earlier argument values hold (`_check_call_value_loans`, `src/evaluator/calls/function.yo`). A tuple literal had a check of its own that recognizes only an element written as a lend (`check_tuple_element_lends`); array and record literals had none.

## Fix

`check_literal_element_loans` runs the call's walk (`_check_later_operands`) over the elements of a tuple, array or record literal. An element holds loans when its value is a reference or carries an origin, so `(xs(usize(0)), xs.pop())` over an `ArrayList(i32)`, whose first element is a copy, is accepted as before. So is a literal whose change comes first, `(clear(&mut s), s.as_str())`.

## Tests

`tests/origins/unsound/literal-later-*.yo`: 21 rows that must be rejected, and the control `literal-later-pos.yo`, run under ASan. Without the fix 20 of the 21 are accepted; `literal-later-tuple-lend` was E0910 already.
