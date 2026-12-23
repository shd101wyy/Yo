# A CR LF source file means two things in one Windows release: its templates hold CRs when it is the entry, none when it is imported

**Severity:** S2 — a value changes silently with the role of its file and with the checkout's line ends; a program that embeds a protocol text or compares lengths behaves differently after a clone on Windows.

## Reproducer

`text.yo`, with CR LF line ends, is both the entry of a compile and an import of `other.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
text :: (fn() -> String)(
  `one
two
three`
);
main :: (fn() -> unit)(println(`${text().len()} bytes`));
export(text, main);
```

The template is 13 bytes with LF line ends. With CR LF line ends:

| v0.2.91 | as the entry of `yo compile` | as an imported module |
| --- | --- | --- |
| Windows (`windows-latest` and `windows-11-arm`) | 15 | 13 |
| Linux | 15 | 15 |

`yo check` on Windows showed its entry without the CR. After the fix the count is 13 in every cell.

## Root cause

The compiler had two readers of source text. std's async `read` ends in `ReadFile` and keeps every byte; it read
the entry of `yo compile`, `yo build` and `yo test`, and the files of `yo fmt`, `yo doc` and `yo fix`.
`read_file_sync` opened with the CRT's text mode on Windows, which turns CR LF into LF; it read every imported
module and the entry of `yo check`. No rule said which was right, and on Linux and macOS both kept the CR, so the
checkout's line ends reached the program there too.

On every OS the CR also reached the echoed line of a diagnostic, the output of `yo doc`, and the templates and
block comments that `yo fmt` wrote back.

## Fix

A source file's text is its bytes with each CR LF read as one LF, on every OS, made by one function
(`source_text`, `src/lexer.yo`) at each place that reads a `.yo` file; any other CR is E0013. The rule and its
reasons: `plans/reference/SOURCE_TEXT.md`.

Tests: `tests/internal/lexer.test.yo`, `tests/internal/formatter.test.yo`, and the CLI cases `crlf-source`, `crlf-source-check-and-doc`,
`lone-cr-is-e0013`, `lsp-crlf-document`, `fmt-crlf`, `fmt-check-crlf` and `fmt-lone-cr`.
