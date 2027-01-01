# A `static` local passed to a reference parameter makes the result hold the local

**Severity:** S3: a sound program is refused.

**Found:** 2026-12-23, by lane `dyn-call-origins`. v0.2.92 and develop refuse it for a function called by name or by pointer. Since that lane's fix, a closure call is refused the same way; before it nothing checked a closure's composite result.

## Reproducer

```yo
{ println } :: import("std/fmt");
idf :: (fn(x : &str) -> Option(&str))(.Some(x));
main :: (fn() -> unit)({
  (mut(h) : Option(&(str, static))) = .None;
  (v : &(str, static)) = "abc";
  h = idf(v);
  match(h, .Some(r) => println(r), .None => ());
});
export(main);
```

```text
error[E0923]: Cannot keep this value in `h`: its type is declared over the empty origin `static` (`Option(&(str, static))`), which holds only values that borrow no place, and the value holds `v`.
```

`h = idf("abc")` is accepted, and so is a `static` parameter in place of the local. `v := "abc"` is refused like the typed local.

## Root cause

Read in the code, not traced: a reference argument that is a bare name contributes the places its binding borrows, and with none recorded the binding's own place (`_origin_of_into`, the atom branch, `src/evaluator/utils.yo`). A binding of a literal has no recorded place. `_static_offending_root` accepts a root whose slot spells `static` only for a parameter (`_static_slot_param`), not for a local.

## Test

The reproducer as a `// expect: accept` row, with a twin where `v` is a local's reference (E0923).

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-static-local-passed-to-a-reference-parameter-is-judged-as-a-place.yo` (`scripts/origins-unsound.sh`).
