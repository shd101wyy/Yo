#!/usr/bin/env python3
"""check-shown-rows.py: every row that is shown goes through `row_in_text` or `line_of_row`.

In `yo check --watch` a token's row holds, above the row in the text, which parse
of its file it is from (`rows_of_next_parse`, src/utils.yo). A message that prints
the bare row would say line 262145. So in src/ this finds

- `<row> + 1`, which is how a row becomes a line number: use `line_of_row`;
- a bare `.row` in a line that writes a path for a reader (`module_text`,
  `display_module_path`, `site_text`, `source_display_path`): use `row_in_text`.

A key may hold the bare row, and must. Files that count the rows of a text of
their own are left out: EXEMPT.
"""
import os, re, sys

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EXEMPT = re.compile(
    r"src/(lexer|parser|formatter|toml-edit|emitter|fix-[\w-]+|public-safe-report)\.yo$"  # the text itself; `yo fix` parses once
    r"|src/(lsp|doc|codegen)/"  # no watch: codegen asserts it (`parses_have_rows`)
)
PLUS = re.compile(r"\brow(?:\(\))?\)* \+ (?:u32|usize|u64|i64)\(1\)")
COUNTER = re.compile(r"\brow = \(row \+ usize\(1\)\)|^line_of_row :: .*")  # a loop over rows; the function itself
READER = re.compile(r"\b(?:module_text|display_module_path|site_text|source_display_path)\(")
BARE = re.compile(r"\$\{[^{}]*\.row(?:\(\))?(?:\.to_string\(\))?\}")


def is_bare(line):
    """Whether this line of code shows a row that may hold an offset."""
    code = COUNTER.sub("", line)
    if code.lstrip().startswith("//"):
        return False
    return bool(PLUS.search(code) or (READER.search(code) and BARE.search(code)))


if sys.argv[1:] == ["--self-test"]:
    assert is_bare("  x := `line ${(tok.*.*.row + u32(1)).to_string()}`;")
    assert is_bare("  x := (usize(d.*.row()) + usize(1));")
    assert is_bare("  x := `${module_text(&p)}:${tok.*.row.to_string()}`;")
    assert not is_bare("  x := `${module_text(&p)}:${line_of_row(usize(tok.*.row)).to_string()}`;")
    assert not is_bare("  key := `${tok.*.module_path.*}:${tok.*.row.to_string()}`;")
    assert not is_bare("    row = (row + usize(1));")
    print("check-shown-rows: self-test ok")
    sys.exit(0)
wrong = 0
for folder, _, names in os.walk("src"):
    for name in sorted(names):
        path = f"{folder}/{name}".replace(os.sep, "/")
        if not name.endswith(".yo") or EXEMPT.search(path):
            continue
        for n, line in enumerate(open(path, encoding="utf-8"), 1):
            if is_bare(line):
                wrong += 1
                print(f"{path}:{n}: {line.strip()[:160]}")
if wrong:
    sys.exit(f"{wrong} place(s) show a bare row: use `line_of_row` or `row_in_text` (src/utils.yo)")
