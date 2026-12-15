# A moved `&mut` reference leaf of a `cond` is reported under a hidden temporary's name

**Severity:** S3 (the right error code at the right place, naming a compiler temporary instead of the program's
binding).

Found 2026-12-13 by the v0.2.89 lane `p1b` (P1b-1a's G-B row `p1b-repoint-chain-mut-moved`), on `yo 0.2.87` and on
develop `73b10808a`. Not fixed here.

## Reproducer

```yo
P :: struct(x : i64);
main :: (fn() -> unit)({
  mut(x) := P(x : i64(1));
  mut(y) := P(x : i64(2));
  c := (x.x > i64(0));
  a := &mut x;
  b := &mut y;
  s := cond(c => a, true => b);
  s.x = i64(9);
  a.x = i64(5);
});
export(main);
```

```text
error[E0901]: use of moved value: `_file____home_temp_150745730596856489570`
  --> tmp/c4.yo:8:18
  |
8 |   s := cond(c => a, true => b);
  |                  ^
```

The leaf `a` moves into `s` (VERDICTS-76: a `&mut` reference binding moves), so `a.x = i64(5)` is a use of a moved
value. The code and the place are right; the message should name `a` and point at its later use.

## Root cause (read, not fixed)

`_bind_projection_result` consumes each moved chain leaf through `set_expr_as_consumed(&ml, &_chain_leaf_env(…))`.
The arm value the `cond` evaluator recorded for the leaf is a temporary it minted for the arm, so the consumed
variable and the name in the E0901 are that temporary's, and the location is the leaf's, not the later use. The
same name appears through R-ASSIGN's `r = cond(c => a, true => b)`.

## Test

To add with the fix: `tests/origins/unsound/p1b-repoint-chain-mut-moved.yo` (E0901 today) gains a
`comptime_expect_error` twin in `tests/borrow-spelling.test.yo` naming `a`.

## Fix

Already fixed on develop by #2476 (`fix(origins)`, v0.2.89), which moved the chain-leaf consumption to `consume_moved_chain_leaf_list` (`src/evaluator/utils.yo`): the leaf's own variable (`ExprInfo.source_variable`) is consumed, not the arm's temporary. On develop at `239c917dc` the reproducer reports `use of moved value: `a`` at the later use, `tmp/c4.yo:10:3`, with the note "value moved here" at the leaf (8:18); the same holds through R-ASSIGN's `r = cond(c => a, true => b)`. The v0.2.88 seed still prints the temporary's name.

Lane `diag` adds the missing tests: `tests/borrow-spelling.test.yo` gains two `comptime_expect_error` cases (`bs_cond_moved_leaf`, `bs_cond_moved_leaf_assigned`) that pin the name `a`.
