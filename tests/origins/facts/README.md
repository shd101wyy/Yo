# The two ledgers of the loans pass

[`LOAN_FACTS_PASS.md`](../../../plans/backlog/LOAN_FACTS_PASS.md) §8. Under `YO_BORROW_FACTS` the tree checker
records its rejections of the five codes the pass owns (E0910, E0911, E0912, E0923, E0942) and goes on, the pass
judges the same body from its lowered form, and each body that either side rejects prints one line:

```text
[loan-facts] <key> instance=<i|-> checker=<code>@<token> then=<code>@<token> … pass=<code>@<token>:<rule> pass-then=… [unreached=…] [needs=…] [skip=…]
```

`src/evaluator/loans/rejections.yo` writes the line and `src/evaluator/loans/report.yo` the text from `pass=` on.
`scripts/yir-facts-gate.sh` runs the corpora one program a process and hands the logs to
`scripts/yir-facts-compare.py`, which reads the two files of this directory.

## `DISAGREEMENTS.tsv`

One row for each difference that the rules below do not excuse. Columns, separated by tabs:

| Column | Holds |
| --- | --- |
| `id` | the unit: `unsound/<name>`, `corpus/<id>`, `generators/<id>` for a program of a corpus; `<module>:<row>:<column> <instance>` for a body of `./src`, `./std` or a test. Never a `#<node>` |
| `checker` | the checker's entry the row is about, `<code>@<module>:<row>`; `-` when it has none |
| `pass` | the pass's entry, the same way; `ACCEPT` or `-` when it has none |
| `kind` | one of the kinds below |
| `evidence` | what shows the row is right: a rustc twin and a sanitizer run, the reason of a `code` or `site` row, the twin's unit id of a `follow-on` row |
| `issue` | the stem of the `issues/` doc; a `hole` always has one |

The kinds, as §8.1 defines them: `hole` (the checker accepts what the pass rejects, and the program is unsound),
`precision` (the checker rejects what the pass accepts; the row covers every left-over entry of the checker in
that unit), `pass-bug`, `facts-wrong`, `design`, `code` (one line under two codes, or the two sides' first
entries differ by code), `site` (one violation on two lines, or the firsts differ by line), `follow-on` (an entry
that exists only because its side went on after an earlier rejection; its `evidence` is the unit of the twin
`<name>.repaired.yo`, which that side accepts), `cut-short` (a rule the pass does not own ended the body after an
owned rejection; a row by name).

A difference with no row fails the job. So does a row that explains nothing any more.

## What needs no row

- **Both sides reject a line under different codes** and one of the codes is paired: the other entry is listed in
  the report (`same-line`) and needs no row. The checker's first entry is never excused this way.
- **A repeated N1** (`known:n1-repeat`). A placeholder that N1 refused stays in the class it entered, so a later
  flow out of that class is refused again. The pass writes every N1 entry after a body's first as `:N1+`, and a
  left-over entry with that mark is counted and not compared. The mark is by position, not by cause: a second,
  independent N1 violation carries it too, so the count is printed with each run and is to be read.
- **A line no path reaches** (`known:unreached`). The solver judges the statements a path from the body's entry
  reaches; the checker also judges code after a `return` or a `panic`. The pass lists those lines
  (`unreached=<module>:<row>;…`), and a left-over entry of the checker on one of them is counted and not compared.
- `signature` lines (an owned code raised by the check of an impl member's signature against its trait's) and
  units whose expected code the pass does not own (`not-owned`) are counted by the line and by the code.

## The ablation run

With `YO_BORROW_FACTS_ABLATE=1` the pass solves each body again with each rule switched off and writes the rules
whose absence changes the body's entries as `needs=<rule>,…`. The gate prints, for each rule, how many units need
it; a rule that no unit needs is reported, and gets a row of the corpus before B3 (§8.3).
`YO_BORROW_FACTS_OFF=<rule>,…` switches rules off for a whole run.

## `DROPS.tsv`

One row for each difference between the drop trace of the C emitter (`YO_DROP_TRACE=1`) and the `drop` and
`storage_dead` statements of the lowered body, per path (§8.2). Columns: `id`, `body`, `difference`, `kind`,
`issue`, with `kind` one of `codegen-bug`, `facts-wrong` and `order`. `scripts/yir-drop-compare.sh` reads it.
