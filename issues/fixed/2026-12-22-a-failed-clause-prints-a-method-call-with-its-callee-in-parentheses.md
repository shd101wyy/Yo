# A failed clause prints a method call with its callee in parentheses

**Severity:** S3: the text of a run-time failure, or of a diagnostic, is not the program's text.

- **Status:** fixed 2026-12-22, with PROVED_BY_DEFAULT UA-A (`v0292/ua-a-r2`).
- **Found:** 2026-12-22, when `unwrap` and `expect` got a `requires` and every failed one began to print it.

## Reproducer

```yo
main :: (fn() -> unit)({
  x := Option(i32).None;
  _ := x.unwrap();
});
export(main);
```

Compiled and run with UA-A's stage 1 (`ccad8e4eea`), it reports:

```text
requires failed: (self.is_some)() (at unwrap.yo:5:5)
```

The clause is written `requires(self.is_some())`. The same rendering was in diagnostics: E1105 said
`(Allocator.global)() is evaluated at runtime` for `Allocator.global()`.

## Root cause

`ast_expr_to_string` (`src/expr.yo`) prints a member access `a.b` as `(a.b)`, which keeps an operand's grouping, and
printed the callee of a call the same way.

## Fix

The callee of a call that is a member access prints bare: `a.b(x)`. A member access anywhere else prints as before.

## Tests

- `tests/internal/parser.test.yo`, "method call": `obj.method(x)`.
- `tests/cli-cases/std-panics-report-the-callers-site`: `requires failed: self.is_some()`.
- `tests/cli-cases/observers-form-and-run-time` and `tests/cli-cases/contracts-runtime-coro-completes-fails-at-each-exit`: an `ensures` and a
  `completes` clause.
