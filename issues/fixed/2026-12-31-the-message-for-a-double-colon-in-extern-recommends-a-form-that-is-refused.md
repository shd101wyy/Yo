# The message for `::` in `extern(...)` recommends a form that is then refused with an internal text

**Severity:** S3 — Diagnostics only.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ abs } :: extern("C", abs :: (fn(x : int) -> int));
main :: (fn() -> unit)({});
export(main);
```

**Output:**

```text
error: Cannot use "::" for module field. Use ":=" instead.
All module fields are compile-time only by default.
```

With `abs := (fn(x : int) -> int)`, as advised:

```text
error: evaluate_module_field: assigned value form is not yet supported (Phase 3)
```

**Expected:** one message for `::`, `:=`, `=` and `?=`: a member of `extern(...)` or `c_include(...)` is declared
`abs : (fn(x : int) -> int)`, with that as the repair.

**Cause:** `evaluate_module_field`, `src/evaluator/types/record.yo:60`–`:100`: three stubs of the removed
`module(...)` type, one of which names a function of the compiler.

**Planned repair (v0.2.99):** the one message above, with the repair.

## Repair

One message for `f :: T`, `f := T`, `f = T` and `f ?= T`: a member of `extern(...)` or `c_include(...)` is `f : T`. The
first three have the repair `:`.

Test: `tests/typed-binding-forms.test.yo`.
