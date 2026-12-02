# A static field read through a reference is E0923 at a static parameter

**Severity:** S2 — a regression in v0.2.82: valid safe code that v0.2.81 compiles and runs is rejected, with no
workaround but copying the field into a local first.

- Filed: 2026-12-01, found while porting markdown-it-yo to v0.2.82 (`push_pending`).
- Status: fixed (2026-12-01, branch `v0283/e0923-static-field`).
- Seen on: v0.2.82 and develop at `14edb7950`; v0.2.81 accepts the reproducer.

## Reproducer

```yo
{ assert } :: import("std/assert");
S :: struct(src : &(str, static), pos : usize);
take :: (fn(bytes : &(str, static)) -> usize)(bytes.len());
f :: (fn(s : &S) -> usize)(take(s.src));
main :: (fn() -> unit)({
  s := S(src : "hello", pos : usize(0));
  assert(f(&s) == usize(5), "len");
});
export(main);
```

## Output

```text
error[E0923]: Cannot keep this value in `this parameter`: its type is declared over the empty origin `static` (`&str`), which holds only values that borrow no place, and the value holds `s`.
```

at `take(s.src)`. The message has two flaws of its own: `this parameter` is a placeholder for the parameter's name
(`bytes`), and the declared type prints without its origin (`&str` for `&(str, static)`).

## The shapes

| Shape | v0.2.82 |
| --- | --- |
| `take(s.src)` for `s : &S` or `s : &mut S`, `self : &Self` or `self : &mut Self` | E0923 |
| `r := &s; take(r.src)` (a local reference binding) | E0923 |
| The same over a sized pointee: `r : &(X, static)` passed to `x : &(X, static)` | E0923 (also on v0.2.81) |
| `take(s.src)` for a by-value `s : S`; `take(o.inner.src)` for `o : &Outer`; `take(s.*.src)` | accepted |
| `x := s.src; take(x)`; `-> &(str, static)` returning `s.src`; `s.src` to a `&str` parameter | accepted |

## Root cause

The rejection is VERDICTS-74 rule 2 at an argument (`lend_through` step 1b, `src/evaluator/calls/function.yo`): a
parameter spelled over `static` takes only values that borrow no place, judged by `_static_value_offense`, which
walks `origin_of` of the argument. For a field read, `origin_of` is R-FIELD (`_origin_field_into`,
`src/evaluator/utils.yo`): the field type's spelled origin names, or, when it spells none, the receiver's origin.
A field declared `&(str, static)` spells no name, so the read fell back to its receiver `s`; for a reference
binding that is the loan on `s`, which is no static place. The field's declared origin is `static`: what it holds
was checked when it was written (rule 2), so its read is static whatever it is read through (rule 3). A by-value or
a nested receiver happened to have an empty origin, which hid the fallback.

The fallback has been wrong since `static` became a checked origin (#2082), for a sized pointee. #2198 made it a
regression for strings: it widened `type_spells_checked_static` from references over a sized pointee to every
reference, `&(str, static)` included, so step 1b began to check `&(str, static)` parameters, and every `&str` field
read through a reference into one was rejected.

## Fix

`_origin_field_into` returns the empty origin for a field type that spells `static` and carries no other origin
(`type_spells_checked_static && !type_carries_origin`). The E0923 at an argument names the parameter
(`_lend_through_labels`, parallel to `_lend_through_slots`), and `_static_origin_reject` prints the declared type
with its origin (`_spell_shared_origin` keeps a spelled `static`): `Cannot keep this value in \`bytes\`: its type is
declared over the empty origin \`static\` (\`&(str, static)\`)`.

Test: `tests/unsized-places.test.yo`, "a static field read through a reference is a static argument", and the
`_up_static_len_of_param` rejection that pins the message.
