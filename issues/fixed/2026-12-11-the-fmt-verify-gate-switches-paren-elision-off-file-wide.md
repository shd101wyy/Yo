# The fmt verify gate switches paren elision off file-wide, silently

**Severity:** S3 — `yo fmt` left `!(flag)`, `-(x)`, `((a + b) + c)` and every other elidable group unelided in 1,060 of the tree's 2,324 `.yo` files while eliding them elsewhere, and `fmt --check` passed both spellings; no program changes meaning.

- Filed: 2026-12-11 by lane v88-fmtgate, on develop `6458bc44a`, after the maintainer saw `!(flag)` survive `yo fmt` in some files.
- Status: fixed on branch `v0288/fmtgate`.

## Reproducer

With yo 0.2.87:

```bash
printf 'f :: (fn(x : i32) -> String)(`a ${x}`);\nz :: (fn(flag : bool) -> bool)(!(flag));\n' > tmp/fixme.yo
yo fmt tmp/fixme.yo && cat tmp/fixme.yo   # `!(flag)` stays
printf 'z :: (fn(flag : bool) -> bool)(!(flag));\n' > tmp/fixme.yo
yo fmt tmp/fixme.yo && cat tmp/fixme.yo   # `!flag`
```

`yo fmt` prints nothing about it, and `yo fmt --check` passes the first file.

To count the affected files: append that `z :: ...(!(flag));` line to a copy of each file, run `yo fmt` on the copy, and see whether `!(flag)` survives. With 0.2.87 it survives in 1,060 files: 222 of `src/`'s 267, 28 in `std/` and 810 in `tests/`. Two more show up but are not affected: a corpus file that does not parse, and a test whose string literals contain `!(flag)`.

## Root cause

`format_yo_source` elides parens, then parses the original and the formatted text and compares the top-level trees (the verify gate of `plans/archive/FMT_PAREN_ELISION.md`). If they differed, it formatted the whole file again with elision off and said nothing. Three causes made them differ:

1. **Names the parser mints (all but 14 of the files).** A template string's builder local is `__yo_tpl_N` (and `__yo_spec_M` for a `:spec`), and `return(x.await(io))` binds a `__yo_return_await_N`. `N` comes from the process-wide ExprId counter (`src/parser.yo`, `src/expr.yo`), so the second parse of the SAME text mints different names, and `exprs_are_equal` compares atom text. Every file holding a `${...}` failed the gate. This began with #1699 (2026-10-31), which gave template strings their builder local.
2. **The call of a postfix deref (9 files once minted names are paired).** In `closure.*(1)` and `&x.*(usize(0))`, the `*` after the `.` is the deref member, and `(1)` is the call of the dereferenced value. `prefix_call_paren_shape` read it as the prefix call `*(1)` and D3 elided it (`closure.*1`, E0008). D1's "an atom-like group after any operator" made the same mistake.
3. **A doubled group around an infix chain next to an operator (the other 5).** In `((20 - 5 - 4 - 3)) == 8` and `((p && (q <= r))) => v`, each wrapper holds a single group, which counts as atom-like, so `is_redundant_grouping_paren` accepts it. The inner group sees only its wrapper's own `(` and `)`, and `paren_removal_would_expose_operator_rhs_infix` looks one level up and only to the left. Both levels were elided, which put the chain next to `==` (E0003).

The same mechanism, a single bad candidate turning elision off for the whole file, was fixed once before for the spread operator (`issues/fixed/fmt-pointer-type-paren-verdict-is-context-dependent.md`). The fallback being silent is what let a new cause go unseen for six weeks.

## Fix

- The gate compares the trees with `_exprs_equal_up_to_minted_names`: two identifiers the lexer did not write (`written == false`) are equal when they pair one-to-one across the two trees. A bijection, so the comparison stays exact.
- `is_postfix_deref_operator` / `paren_follows_postfix_deref`: a `*` or `&` right after a `.` is never a prefix operator, and the `(` after it is a call delimiter. Both D3's shape and D1 skip it.
- `paren_removal_would_expose_through_wrappers`: an infix-chain group that is the only content of candidate wrappers keeps its parens when the outermost wrapper sits next to an operator on either side. The wrappers are still elided: `((a - b)) == c` becomes `(a - b) == c`.
- The fallback is scoped to items and reported. `fmt_verify_reparse` returns the spans of the top-level items that differ. `format_yo_source` reformats with elision off inside those spans only, so every other item keeps its elisions. It falls back to the whole file only when the difference cannot be scoped to items (a parse failure, a different item count, or a retry that still differs). `yo fmt` and `yo fmt --check` print a `warning: <file>:<line>: yo fmt kept parentheses it would elide ...` line for each such file.
- An original that does not parse is not counted as a fallback. It is the source's error: the text is formatted without elisions, and the existing parse gate rejects that rendering if it changes the text. Four archived plans have ```yo blocks that do not parse, and so does one cli-case fixture. They would otherwise have printed the warning.
- The exit code does not change. A `--check` that failed would be one that running `yo fmt` can never satisfy, because the kept parens are exactly what `yo fmt` writes. The fallback means the formatter has a bug, not the user's file, so the warning names it on every run.

Regression tests are in `tests/internal/formatter.test.yo`: the "fmt verify gate" tests, plus one D3 test for `!(a.b) && c` → `!a.b && c` and `!(f(x).y) && c` → `!f(x).y && c`. Most affected files had nothing left to elide. Sweeping the tree with the fixed formatter changed 108 files; every hunk is a documented elision.
