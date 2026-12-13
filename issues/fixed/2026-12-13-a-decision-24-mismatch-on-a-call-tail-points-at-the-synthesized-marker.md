# A decision-24 mismatch on a call tail points at the synthesized marker, `auto-generated://projection-ref-call`

**Severity:** S3. A diagnostic names a file that is not the user's. A function whose result is a reference and whose
body ends with a call that yields a value is rejected with the right message, but the error's location is
`auto-generated://projection-ref-call:8:39` (or `projection-mut-call`), underlined 36 columns wide. The row and the
column are the call's, so the CLI prints the right source line under a path nobody can open.

Found 2026-12-13 by the v0.2.89 lane `armref`, at its first build carrying P8b's call leaves (`e0a021716`, built as
`9b66a9ac0`). The cli case `projection-body-value-call-tail` was run with `--keep` before being recorded, and its
`run/stdout.raw` held the marker's path. The marker `PROJECTION_*_CALL_PATH` is that lane's own, so the defect was on
no develop build: it is fixed in the lane's change, and this doc is its record.

## Reproducer

The fixture of `tests/cli-cases/projection-body-value-call-tail`:

```yo
{ ArrayList } :: import("std/collections/array-list");
Bag :: struct(items : ArrayList(i32));
impl(
  Bag,
  first : (fn(self : &Self) -> i32)(self.items(usize(0))),
  at : (fn(self : &Self) -> &i32)(self.first())
);
main :: (fn() -> unit)({
  (mut(bag) : Bag) = Bag(items : ArrayList(i32).new());
  bag.items.push(i32(1));
  _ := bag.at();
});
export(main);
```

`yo check main.yo` on the lane's build before the fix:

```text
error: This function returns `&i32`, a projection: its result is a reference: a place of type `i32` written `&place`, or a reference binding (`x` for `x : &i32`), and this body has type `i32`.
  --> auto-generated://projection-ref-call:8:39
  |
8 |   at : (fn(self : &Self) -> &i32)(self.first())
  |                                       ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```

| Compiler | Program | Location | Underline |
| --- | --- | --- | --- |
| the lane's build before the fix | the fixture above | `auto-generated://projection-ref-call:8:39` | 36 carets |
| the lane's build before the fix | `first_mut : (fn(self : &mut Self) -> &mut i32)(self.items(usize(0)))` on its file's line 5 | `auto-generated://projection-mut-call:5:54` | 36 carets |
| the v0.2.87 seed | the fixture above (E0601, the internal pointer) | `main.yo:8:39` | 1 caret |
| the v0.2.87 seed | the same `first_mut` line (the same decision-24 message) | `fixme.yo:5:54` | 1 caret |

36 is the length of `auto-generated://projection-ref-call`, the marker token's value.

## Root cause

`projection_tail_diag_token` (`src/expr.yo`) picks the token a decision-24 diagnostic points at. For a result
written as a bare name (`PROJECTION_*_READ_PATH`) it returns the name, not the marker: the marker's module path
leaked into the diagnostic on the P8 binary, and the name case
`tests/cli-cases/by-value-name-result-reports-at-the-name` pins the user's token.

P8b's call leaves gave it a second kind of node to undo. `rewrite_projection_tails` rewrites a call in result
position to the marked `addr_of(call)` (`_projection_call_tail`) and makes the marker that node's token. The
function fell through to its last arm and returned the marker.

Both sites that raise the message go through it: the body check in
`try_to_implement_function_by_function_type` (`src/evaluator/calls/function-type.yo`) and the specialized body's
check (`src/evaluator/calls/helper.yo`). A closure literal's body is reported at its own token already, and is not
affected.

## Fix

A result written as a call points at the call. `projection_tail_diag_token` returns the inner call's token for a
`PROJECTION_*_CALL_PATH` node, as it returns the name for a read node.

## Test

`tests/cli-cases/projection-body-value-call-tail` records `main.yo:8:39` with one caret, as the seed reports the
same call. On the lane's build before the fix the case is a GOLDEN-DIFF (stdout: the marker's location and the
36-caret underline); after it, PASS.
