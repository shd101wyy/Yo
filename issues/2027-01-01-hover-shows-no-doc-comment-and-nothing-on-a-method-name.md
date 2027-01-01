# Hover shows no doc comment, and nothing on the name of a called method

**Severity:** S3 — in the editor, the documentation of a name and the type of a method have to be looked up elsewhere; nothing wrong is shown.

**Status:** OPEN.

Found on 2027-01-01 in the docs sweep for v0.3.0, with the compiler built from `v0300/docs-sweep` (5cfecd1a64). `docs/en-US/LSP.md` promised both; it says what is so today.

## Reproducer

Open this document through `yo lsp` and ask for `textDocument/hover` at the places named in the comments:

```yo
{ ArrayList } :: import("std/collections/array-list");
/// Half of a number.
half :: (fn(a : i32) -> i32)(a / i32(2));
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(half(i32(4))); // on `half`: the type, no "Half of a number."; on `push`: null
});
export(main);
```

The reply for `half`, at its definition and at its use:

```text
{"contents": {"kind": "markdown", "value": "```\ncomptime(half)\n: fn(a : i32) -> i32\n= <fn(a)>\n```"}, ...}
```

and for `push` (and `len`, `dist` of an `impl` in the same file): `null`. `textDocument/definition` at the same place answers.

## Root cause

- **Doc comments.** `src/lsp/hover.yo` prints `variable_doc_comment`, which `src/evaluator/exprs/initialization-assignment.yo` sets from `ctx.doc_comment_lookup`. Nothing fills that table: every place that makes a context writes `doc_comment_lookup : Option(HashMap(String, String)).None` or copies it (`src/evaluator/context.yo`). The lexer and `src/doc/extractor.yo` have the comments.
- **Method names.** Not traced. The call is lowered, and the atom of the method's name seems to have no `ExprInfo` of its own.
