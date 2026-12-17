# A `derive` over a field with no impl of the trait is reported inside the generated text, not at the field

**Severity:** S3 — the program is rightly rejected, but the error names a method the user never wrote (`debug_fmt`) at
a column of generated text under `auto-generated://`, not the field whose type lacks the impl.

- Filed: 2026-12-17 by the v0.2.91 integrator, split from part 2 of
  `issues/fixed/2026-12-16-derive-debug-fails-for-a-field-of-option-result-array-slice-or-collection-type.md` (the
  language-feature gap audit's G1; its part 1, the missing std impls, is fixed).
- Status: open.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
{ Debug } :: import("std/fmt");
Inner :: struct(n : i32);
P :: struct(a : Inner, b : i32);
derive(P, Debug);
main :: (fn() -> unit)({
  p := P(a : Inner(n : i32(1)), b : i32(2));
  assert(p.debug_string().len() > usize(0), "derive Debug over a field with no Debug impl");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, a stage 1 of the v0.2.91 integration chain (`integ/v0291`), 2026-12-17:

```text
error[E0610]: derive on "P" failed: No method "debug_fmt" on Inner: the type has no field or method with that name.
Receiver slot types probed: Inner, &Inner, &mut Inner, &&Inner.
  --> auto-generated://
// === START auto-generated code ===
impl(P, Debug(debug_fmt : ((self, f) -> { __yo_fr := f.spec_begin(""); f.write_str("P("); self.a.debug_fmt(f); f.write_str(", "); self.b.debug_fmt(f); f.write_str(")"); f.spec_end(__yo_fr) })))
// === END auto-generated code ===
:1:95
```

## Root cause

`derive(T, Debug)` writes the `impl` as text and evaluates it; a field whose type has no `Debug` impl fails the method
lookup inside that text, so the error carries the generated span. The fix is to check each field's type against the trait before the generated impl
is evaluated, and report the field ("field `a : Inner` has no `Debug` impl") at the struct's declaration and the
`derive` line.

## Test

Lands with the fix: a `tests/cli-cases/` golden on this program, whose error names field `a` and its type at the
struct's line, with no `auto-generated://` span.
