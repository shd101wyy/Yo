# A lend of a string literal is read as a place named by its text

**Severity:** S3. Correct programs are rejected with a wrong diagnostic; writing the literal bare works. `x := &"ho"`
is E0404 ("Variable `"ho"` is not defined"), and `f(&"ho")` at a `&(str, static)` parameter is E0923 ("the value
holds `"ho"`"): both take the literal's token text for the name of a place.

Found 2026-12-10 by the v0.2.87 lane `refcollapse` while fixing `panic(&"…")` (std writes it in
`std/heap/logging.yo` and `std/heap/registry.yo`). It reproduces on the v0.2.86 seed.

## Reproducer

`issues/repros/2026-12-10-a-lend-of-a-string-literal-is-read-as-a-place-named-by-its-text.yo`:

```yo
f :: (fn(a : &(str, static)) -> usize)(a.len());
main :: (fn() -> unit)({
  n := f(&"ho");
  x := &"ho";
});
export(main);
```

```text
error[E0923]: Cannot keep this value in `a`: its type is declared over the empty origin `static` (`&(str, static)`), which holds only values that borrow no place, and the value holds `"ho"`.
  --> issues/repros/2026-12-10-a-lend-of-a-string-literal-is-read-as-a-place-named-by-its-text.yo:3:10
```

With the `f` line removed:

```text
error[E0404]: Variable ""ho"" is not defined.
```

## Root cause

Two place walkers stop at any atom and use its token text as the root binding's name, a literal atom included:

- `_lend_place_root_name` (`src/evaluator/calls/helper.yo`) gives a lent argument the origin `{"ho"}`, which a
  `static` slot rejects (E0923).
- The local-borrow path of `src/evaluator/exprs/initialization-assignment.yo` (the `root_atom` lookup before
  `Variable … is not defined`) looks the literal up as a variable (E0404).

A literal is no place. `&"ho"` should be the `&(str, static)` value the literal is, as it already is at a generic
`&T` slot (`tests/borrow-spelling.test.yo`, "&\"text\" at a generic `&T` slot is the literal's `&str`").

## Test

The fix adds a test to `tests/borrow-spelling.test.yo` that runs the reproducer's two lines (`f(&"ho") == 2`, and
`x := &"ho"` read as `x.len() == 2`).
