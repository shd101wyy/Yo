# A statement with a missing `;` is reported as a paren-less call or as an operator-grouping error

**Severity:** S3 — a statement sequence with one `;` missing is reported as a different mistake, and nothing names the `;`. GitHub issue #2882, Part B.

- Filed: 2026-12-29. Reproduces on v0.2.93 and on develop `b99d22b843`.
- Status: fixed (2026-12-29).

## Reproducers

```yo ignore
main :: (fn() -> unit)({
  println(`first`)
  println(`second`)
});
export(main);
```

```text
error[E0008]: paren-less function and operator calls are not supported; use parentheses
```

A next line that starts with `(` gets the other call-syntax message:

```yo ignore
main :: (fn() -> unit)({
  x := i32(1)
  (y : i32) = i32(2);
});
export(main);
```

```text
error[E0008]: whitespace before '(' is not allowed in function calls
```

A next line that starts with a prefix operator joins the line before it:

```yo ignore
main :: (fn() -> unit)({
  x := i32(1)
  -i32(2)
});
export(main);
```

```text
error[E0003]: Adjacent different operators need parentheses to clarify grouping (near :=). Wrap the right-hand side in parentheses: name := (i32(1) -i32(2)).
```

## Root cause

`parse_primary_end` (`src/parser.yo`) ends an expression at `;`, `,` and a closing bracket, continues it over an
operator or an adjacent `(`, and reported every other token with one of the two call-syntax messages. A line break was
not looked at. An operator on the next line continues the expression, which is the grammar (`;` is required, rule 6 of
`plans/reference/BRACE_BLOCKS.md`), and E0003's hint parenthesized the joined form.

## Fix

No change to what parses.

- A token that begins a line at a statement position (top level or a block) is reported as the missing `;` of the
  statement before (E0008), at the end of that statement, with the insertion as its repair.
- No repair where the `;` is not the only edit: a comment stands between, the line begins with `{`, or it begins with a
  `(` group that is not assigned to. A `{` after a statement that holds `->` keeps the old message
  (`issues/2026-12-10-e0008-on-a-foreign-function-head-names-no-yo-form.md`).
- Inside `(…)` and `[…]`, in a record, in a field list, in a template interpolation and on one line the old messages
  stay.
- E0003 adds "If `-i32(2)` is its own statement, end the line before it with `;`" when one of its two operators is a
  prefix operator that begins a line.

Tests: `tests/internal/parser.test.yo` and the cli-cases `a-missing-semicolon-is-named`,
`a-missing-semicolon-before-a-comment-has-no-repair`, `a-missing-semicolon-before-a-block-is-named`,
`a-missing-semicolon-before-a-paren-group-is-named`, `a-missing-semicolon-before-an-operator-line-is-hinted` and
`fix-inserts-a-missing-semicolon`.
