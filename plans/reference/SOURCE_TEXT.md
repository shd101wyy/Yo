# Source text: the line ends of a source file

**Status:** landed in v0.2.93. Decided 2026-12-23; registry row `SOURCE_TEXT.crlf-is-lf`. The line numbers below
are develop `6c6758af78`, before the change.

## Decision

1. **Source text.** The text of a Yo source file is its bytes decoded as UTF-8, with each CR LF pair replaced by one LF. A line ends at LF and nowhere else. A backtick template that spans lines contains LF and never CR, on every OS and for every checkout.
2. **A CR that is not followed by LF is an error, E0013**, wherever it stands: between tokens, in a comment, in a template, in a string, at the end of the file. `CR CR LF` is an error at the first CR.
3. **A CR on purpose is written `\r`.** The escape exists in templates (`src/lexer.yo:652`) and in `"..."` strings (`src/lsp/transport.yo:51` uses it). Escapes are decoded after the rule, so `` `a\r\nb` `` is 4 bytes with a CR and a template line that ends in `\r` before its line break yields CR LF.
4. **One function makes source text**, and the lexer enforces it. `source_text` (new, in `src/lexer.yo`, bytes in, `String` out) does the replacement. The decode pass at the top of `tokenize_span` (the pass that skips the BOM) returns E0013 for any U+000D it meets. A reader that forgets `source_text` therefore fails on the first CR LF file instead of giving it another meaning.
5. **`comptime_read_file` stays byte for byte**, as do `yo.toml` and `yo.lock` reads. Take the lane's `_O_BINARY` in `read_file_sync`. Reject the fallback.
6. **Land 4 and 5 in one PR.** `_O_BINARY` alone would make every imported module on Windows start to see the CR.

## Reasons

- **Today one release gives one file two meanings.** `read_file_sync` (`src/manifest.yo:71`) opens through the CRT, which is text mode on Windows; std's async `read` goes through `ReadFile` and is exact. So on Windows the entry module of `yo compile`, `yo build` and `yo test` (`src/cli.yo:5133`, `7392`), `yo fmt`, `yo doc` and `yo fix` keep the CR, while every imported module (`_load_module_at_abs`, `src/module-manager.yo:2395`), the entry of `yo check` (`mm_load_file`, `3107`), the manifest and `comptime_read_file` lose it. A template's length depends on whether its file is the entry or an import. The fallback keeps exactly this, plus the stop at 0x1A, so it is not a neutral option.
- **The line ending of a checkout is not something the author wrote.** Git's `autocrlf` picks it per machine. A program written by a model must mean the same after a clone on any OS, so the rule belongs to the language, not to the host's file API.
- **Reject the lone CR instead of treating it as whitespace or as a line break.** As whitespace (today) it is an invisible byte in a template and it breaks rows: LSP clients and most editors count a lone CR as a line end, Yo would not, so every position after it would be off by a line. As a line break (JavaScript) it adds a second line terminator to every line counter in the tree. An error is one rule, and `\r` already says the same thing visibly.
- **Normalize at load, not inside the lexer only.** Several consumers slice or split the loaded string without the lexer: the echoed diagnostic line (`src/error.yo:547`), the formatter's raw template copy, the LSP's `lines`, the std index scan (`src/cli.yo:663`), `yo doc`. A lexer-only rule would leave a CR in each of them (this is why `yo fmt` keeps CRs inside templates today and why `src/doc/render-html.yo:336` strips one by hand). After `source_text` no consumer can see a CR, and token `byte_offset`s index the text everyone holds.
- **Embedded data is not source.** `comptime_read_file` also reads binaries; changing its bytes is the S1 the lane is fixing.

Other languages, from memory:

| Language | CR LF in a multi-line literal | Lone CR | Embedded file |
| --- | --- | --- | --- |
| Rust | LF: rustc normalizes the whole file at load | error in string literals and doc comments, whitespace elsewhere | `include_str!` byte for byte |
| Go | raw strings drop every CR | dropped in raw strings, whitespace elsewhere | `//go:embed` byte for byte |
| JavaScript | LF, in the cooked and the raw value | a line terminator, LF in templates | none |
| Zig | LF: a CR is accepted only right before LF | error | `@embedFile` byte for byte |

I am sure of Rust, Go and JavaScript. For Zig I am sure of the direction (older releases rejected every CR) but not of which release changed it. Yo's rule is Zig's for the lone CR and Rust's for where the replacement happens.

## Where it applies

| Place | Rule |
| --- | --- |
| Files the compiler loads | `source_text` replaces `String.from_bytes` at: `mm_module_source` (`src/module-manager.yo:621`), `mm_changed_definitions` (`:677`), `_load_module_at_abs` (`:2423`), `mm_load_file` (`:3115`); `src/cli.yo:507`, `663`, `1018`, `1072`, `1357`, `5144`, `6049`, `7393`; `src/doc-command.yo:366`; `src/unsafe-report.yo:557`; `src/public-safe-report.yo:784`. Check `src/evaluator/memory-safety.yo:409` and `src/doc/context-index.yo:646`; E0013 finds any site this list misses. |
| `yo fmt` | Input goes through `source_text` (`format_yo_files`, `src/formatter.yo:4209`). Output has LF only. The changed test compares the formatted text with the file's bytes, so `--check` reports a CR LF file and `yo fmt` rewrites it to the bytes of its LF twin, templates and block comments included. In a Markdown file a fence's body is source text, and a fence is replaced only when that text differs from its formatted form; text outside fences is copied as read. |
| `yo doc` | Reads through `source_text`: Markdown, HTML and JSON are the same bytes for both checkouts. Delete the CR strip at `src/doc/render-html.yo:336`. |
| LSP documents | Apply `source_text` to the client's text in `didOpen` and `didChange` (`src/lsp/server.yo:1146`, `1163`), before `DocState` and `mm_set_open_document`. Positions stay right: sync is full-text (`textDocumentSync` 1), so the client never sends an offset, only line and character; the replacement keeps the line count and every line's content before its end. The comment at `src/lsp/protocol.yo:195` goes. A lone CR yields one E0013 diagnostic at a row and column the client agrees with, because no earlier lone CR exists. `_format_document` compares with the source text, so a canonical CR LF buffer gets an empty edit list; the editor owns its buffer's line ends, `yo fmt` owns the file's. |
| stdin | No command reads Yo source from stdin (`yo fmt` takes paths; `run_watch_once` reads path names). A future one calls `source_text`. |
| `yo.toml`, `yo.lock` | Not Yo source. Read byte for byte, parsed by TOML's grammar, whose newline is LF or CR LF and which rejects a lone CR (`std/encoding/toml.yo`, with the lane's comment fix). Yo writes both with LF. The comment fix closes `issues/fixed/2026-11-17-a-crlf-yo-lock-breaks-yo-install-on-windows-and-retries-self-poison.md`. Whether a CR LF inside a TOML multi-line string is kept is a std question, not ruled here. |

## `comptime_read_file` and the manual

The value is the file's bytes on every OS. `docs/*/CTFE.md` ("Reading a file at compile time") must say, in both languages: the result is the file byte for byte, line ends included; for a text file those are whatever the checkout wrote, so a project that embeds text pins it with `.gitattributes` (`* text=auto eol=lf`), as this repository does; a template in a `.yo` file needs no such care. The manual's section on templates states rules 1 to 3. `yo explain E0013` says: write `\r`, or delete the character. Recommended as a separate small PR: `yo init` writes that `.gitattributes`.

## Hashes and caches

- `record_input_file` keeps hashing the bytes as read, before `source_text` (`src/module-manager.yo:2409`, `3108`; `src/cli.yo:5137`). One rule for source and for `comptime_read_file` data. A change of line ends is then a cache miss, which is always safe.
- The artifact stamp carries `yo-version` and the compiler binary's identity (`src/build-runner.yo:1589`), so the release with this rule rebuilds everything once. No manual cache bump.
- Per-definition hashes (`mm_changed_definitions`) and proof-cache keys come from parsed source text and become independent of line ends.
- The package store's integrity is over fetched bytes, and the fetch already checks out with `core.autocrlf=false` and `core.eol=lf` (`src/fetch.yo:1221`). No change.

## Tests

CR LF inputs are written by the test (a string with `\r\n`, or a cli-case `cmd`), not committed: `.gitattributes` would turn a committed fixture into LF.

Must accept:

- A 3-line template is 20 bytes from the LF and from the CR LF file, as the entry of `yo compile`, as the entry of `yo check`, and as an imported module.
- `` `a\r\nb` `` and `"a\r\nb"` are 4 bytes; a template line ending in `\r` yields CR LF.
- For a CR LF file and its LF twin: the same diagnostic text (the echoed line has no CR), the same `yo doc` Markdown and JSON, the same LSP diagnostics and hover positions.
- `yo fmt --check` reports the CR LF file; `yo fmt` makes it byte-equal to the LF twin; a second `--check` is clean. LSP formatting of a canonical CR LF buffer returns `[]`.
- A file with a BOM and CR LF line ends compiles.
- `comptime_read_file` of `a CR LF b 0x1A c LF` is 7 bytes on every OS (the lane's test); a CR LF `yo.toml` and `yo.lock` load.

Must reject, each with E0013 at the CR's row and column:

- A lone CR between tokens, in a line comment, in a block comment, in a doc comment, in a template, in a `"..."` string, and as the last byte of the file.
- `CR CR LF`.
- `yo fmt` on such a file fails and leaves it untouched; the LSP publishes one diagnostic.

## As built

- `source_text` and the E0013 check are in `src/lexer.yo`; the diagnostic is `lone_cr_error` (`src/error.yo`),
  whose echoed line shows each CR as `␍`.
- Load sites beyond the table above, found by reading every caller of `tokenize`, `parse` and `Parser.new`:
  `yo fix --module-names` (`src/cli.yo`), `yo fix`'s re-read before it formats (`src/cli.yo`), the generic-bounds
  repair (`src/fix-generic-bounds.yo`), the barrel scan of the context index (`src/doc/context-index.yo`) and the
  verifier's name index (`src/verifier/driver.yo`). `src/evaluator/memory-safety.yo`'s re-parse takes a token's
  `input`, which already is source text.
- A Markdown fence that `yo fmt` changes takes the line end of its opening fence, so the file keeps one kind.
- `yo fix` writes the source text back: a CR LF file it changes gets LF line ends, as from `yo fmt`.
- Tests: `tests/internal/lexer.test.yo`, `tests/internal/formatter.test.yo`, and the CLI cases `crlf-source`, `crlf-source-check-and-doc`,
  `lone-cr-is-e0013`, `lsp-crlf-document`, `fmt-crlf`, `fmt-check-crlf`, `fmt-lone-cr` and
  `crlf-manifest-and-lock`.
