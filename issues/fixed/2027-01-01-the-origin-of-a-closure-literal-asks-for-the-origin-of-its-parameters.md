# The origin of a closure literal asks for the origin of its parameters

**Severity:** S3: the origin audit reports a node without a type. No program was found that is accepted or refused wrongly.

**Status:** FIXED 2027-01-01 (v0.2.100). Found by the audit's run over `src/evaluator/utils.yo` (`names_type_variable_of`).

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
same :: (fn(a : &i32, b : &i32) -> bool)(a.* == b.*);
share :: (fn(xs : &ArrayList(i32), ys : &ArrayList(i32)) -> bool)(xs.iter().any(x => ys.iter().any(y => same(x, y))));
```

`YO_AUDIT_ORIGIN_TOTALITY=1 yo check share.yo`:

```
[origin-totality] untyped origin_of share.yo:3:100 y
```

## Root cause

The order of evaluation has no part in it. The inner closure captures `x`, a reference with no origin name, so the type of the literal carries an origin and `origin_of` is asked for it. No rule is about a closure literal without a capture list, and the rule for a constructor answered: the union over its components, which for `y => same(x, y)` were `y` and the body. A parameter is no part of the closure's value and has no type where the literal stands.

What a closure holds by its captures is judged elsewhere. Ten programs that keep such a closure beyond what it refers to, or write the list while it lives, were each refused (E0910, E0911, E0912).

## Fix

The rule leaves the parameters out (`_origin_of_into`, `src/evaluator/utils.yo`).

## Test

`tests/ref-closure-capture.test.yo`, which the audit reads in CI.
