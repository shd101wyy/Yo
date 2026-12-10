# A borrowed `match` over a reference field skips the redundant-marker error (E0926)

**Severity:** S3. The diagnostic is wrong, and the program is still rejected. `match(&r, …)` with `r : &i32` is E0926:
the marker is redundant, because a reference is matched through as written. `match(&h.r, …)` over a field
`r : &i32` reads through the field silently, and the pattern then fails against the referent (E0609) with no word
about the marker.

Found 2026-12-10 by the v0.2.87 lane `refcollapse`. Under that lane's ruling a WRITTEN lend `&h.r` is a `&&i32`
everywhere (`plans/reference/VALUES_AND_OWNERSHIP.md` §4). The `&` of a `match` scrutinee is not a lend: it is the
borrowed-match marker (A22). So the field form should get the binding form's E0926, and it should not become a
`&&i32` scrutinee. It reproduces on a develop build at 11fb9c773.

## Reproducer

`issues/repros/2026-12-10-a-borrowed-match-over-a-reference-field-skips-the-redundant-marker-error.yo`:

```yo
H :: struct(r : &i32);
g :: (fn(h : &H) -> i32)(match(&h.r, (q : & &i32) => q.*.*));
main :: (fn() -> unit)({
  i := i32(1);
  b := g(&H(r : &i))
});
export(main);
```

```text
error[E0609]: Pattern __yo_imm(q) : &(i32) cannot match a value of type i32 (no `==` between them)
  --> issues/repros/2026-12-10-a-borrowed-match-over-a-reference-field-skips-the-redundant-marker-error.yo:2:41
```

## Root cause

`evaluate_match` (`src/evaluator/exprs/match.yo`, the E0926 check before the scrutinee is evaluated) tests only an
ATOM scrutinee (`ast_expr_is_atom`) that names a reference binding. A field read of a reference field (`h.r`, a
`BF_DOT` call) is a place of reference type too, and nothing checks it.

## Test

The fix adds a `comptime_expect_error` row to `tests/borrow-spelling.test.yo`, with the reproducer's `g`, expecting
E0926's "the borrow marker is redundant".
