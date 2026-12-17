# A one-element array literal is read as a slice type, and neither error names the trailing comma

**Severity:** S3 (a diagnostic that does not lead to the fix; the language rule is documented)

Found by the E-2 evals (`plans/reference/ERRORS_AS_VALUES.md` §4, "The evals"):
three of four model-written programs hit it, each on its first one-element
list, and each worked around it with a `push` helper instead of finding `[x,]`.

## Reproducer

`[x]` is the slice type `[T]`; a one-element array value is `[x,]`
(`docs/en-US/GRAMMAR.md`, "Square Bracket Expressions"). Both spellings below
are meant as a one-element array:

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  xs := ArrayList(String).from([`host=a`]);
  ys := ArrayList(String).from([String.from("host=a")]);
});
export(main);
```

## The errors (verbatim, `yo check`, develop `4aed994b4`)

```text
error[E0601]: Cannot unify incompatible types: "String" and "Array(String, N)"
  --> b.yo:4:33
  |
4 |   xs := ArrayList(String).from([`host=a`]);
  |                                 ^^^^^^
help: run `yo explain E0601` for more information
```

```text
error: Expected a type for the slice's element, got:
(String.from)("host=a")
  --> c.yo:4:39
```

## Cause

The parser reads `'[' Expression ']'` as the slice type. A value in it reaches
either a unification against the expected `Array(T, N)` (the template-string
case, E0601) or `src/evaluator/types/array.yo`'s slice-element check (the
call case, an uncoded error). Neither says that `[x,]` is the array value.

## Fix

Both sites add a help line when the bracket holds one expression that is not a
type: "a one-element array value is written `[x,]`; `[T]` is the slice type".
The uncoded error takes a code. The test is a cli-case per spelling whose
golden carries the help line.
