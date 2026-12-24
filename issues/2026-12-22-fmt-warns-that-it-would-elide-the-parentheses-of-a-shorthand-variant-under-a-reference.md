# `yo fmt` warns that it would elide the parentheses of `&(.None)`

**Severity:** S3 (a false warning; the output is right)

Found writing the proof kernel's tests (`tests/internal/kernel-export.test.yo`), with the v0.2.91 seed.

## Reproducer

```yo
f :: (fn(x : &Option(i32)) -> unit)(());
main :: (fn() -> unit)({
  f(&(.None));
});
export(main);
```

```
$ yo fmt --check a.yo
warning: a.yo: yo fmt kept parentheses it would elide, because the elided text re-parses differently; this is a formatter bug, please report it
fmt: 1 file(s) checked, 0 unformatted
```

The program checks as written. Without the parentheses it is `f(&.None)`, which is E0008 ("paren-less function and
operator calls are not supported").

## Root cause (read from the behaviour, not from the code)

The elision rule takes `(.None)` for an atom that needs no parentheses as the operand of a prefix `&`. The lexer
reads `&.` in another way, so the re-parse gate catches the change and keeps the text. The rule should keep the
parentheses of a shorthand variant under a prefix operator, and then there is nothing to warn about.

The same warning comes from `&(&mut(ArrayList(i32), q))`, the type of a parameter in
`tests/origins/unsound/outer-borrow-shared-result.yo` (develop compiler of 2026-12-24): without the parentheses the
text begins with `&&`, which is another operator. The rule should also keep the parentheses of an operand that begins
with a prefix operator.

`issues/fixed/2026-12-11-the-fmt-verify-gate-switches-paren-elision-off-file-wide.md` is the change that made the gate
keep only the parentheses in question instead of all of them in the file.
