# `:=` in an `enum` reports an unbound name

**Severity:** S3 — Diagnostics only.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
E :: enum(A, B := 3);
main :: (fn() -> unit)({});
export(main);
```

**Output:**

```text
error[E0401]: Variable "B" not found.
  --> enum-walrus.yo:1:14
help: did you mean "?"?
```

**Expected:** "a discriminant is written `B = 3`", with the repair. `B :: 3` already has a message of its own
("Please use "impl" block to define members/methods for enum types").

**Cause:** `src/evaluator/types/enum.yo:550` tests a variant argument for `::` and `?=` only; `:=` falls through
to the evaluation of the argument as an expression.

**Planned repair (v0.2.99):** the message above, with the repair.

## Repair

The discriminant with `:=` has a message of its own, with the repair `=`.

Test: `tests/typed-binding-forms.test.yo`.
