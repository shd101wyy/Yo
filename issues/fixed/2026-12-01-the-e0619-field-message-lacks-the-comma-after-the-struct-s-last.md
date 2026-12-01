# The E0619 field message lacks the comma after "the struct's last"

**Severity:** S3 — a diagnostic's sentence reads wrong: "which is not the struct's last needs a size".

- Filed: 2026-12-01, seen in markdown-it-yo `src/token.yo:87` on v0.2.82.
- Status: fixed (2026-12-01, branch `v0283/e0923-static-field`).

## Reproducer

```yo
S :: struct(tag : str, n : i32);
main :: (fn() -> unit)(());
export(main);
```

## Output

```text
error[E0619]: `str` is not `Sized`: the field `tag`, which is not the struct's last needs a size, and an unsized type lives only behind a pointer (`&T`, `&mut T`, `*T`).
```

## Root cause

`unsized_by_value_error` (`src/types/utils.yo`) splices the position into "…: ${position} needs a size, …". The
struct-field position (`src/evaluator/types/struct.yo`) is the only one with a relative clause, and it did not close
the clause with a comma.

## Fix

The position reads "the field \`tag\`, which is not the struct's last,". `tests/sized.test.yo` pins the text
("which is not the struct's last, needs a size").
