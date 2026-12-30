# A view that leaves a `match`, a `cond` or a block is read after its temporary is released

**Severity:** S1 — use after free in safe code: `println(match(mk().view(), v => v))` reads the `String` of a temporary released when the inner `match` ended.

Found 2026-12-29 while fixing `issues/fixed/2026-12-29-a-match-on-a-str-view-of-a-temporary-releases-the-temporary-before-the-arm.md`. It predates that fix and is not closed by it: that one keeps a scrutinee's temporaries to the end of its `match`, and here the value outlives the `match`.

## Reproducer

`issues/repros/2026-12-29-a-view-that-leaves-an-inner-construct-is-read-after-its-temporary-is-released.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: struct(s : String);
impl(D, view : (fn(self : &Self) -> &str)(self.s.as_str()));
mk :: (fn() -> D)(D(s : String.from("a heap allocated string, long enough")));
main :: (fn() -> unit)({
  println(match(mk().view(), v => v));
});
export(main);
```

Under `--sanitize address`: `heap-use-after-free`.

| expression | before | now |
| --- | --- | --- |
| `println(match(mk().view(), v => v))` | use after free | E0911 |
| `` println(`${match(mk().view(), v => v)}`) `` | use after free | E0911 |
| `ls(match(mk().view(), v => v))` | use after free | E0911 |
| `match(ident(match(mk().view(), v => v)), w => ...)` | use after free | E0911 |
| `match(cond(true => mk().view(), true => "x"), v => ...)` | use after free | refused |
| `match({ mk().view() }, v => ...)` | use after free | refused |
| `println(cond(true => mk().view(), true => "x"))` | E0910 | E0910 |
| `println({ mk().view() })` | E0910 | E0910 |
| `println(match(mk().maybe(), .Some(s) => s, .None => ""))` | E0911 | E0911 |

## Root cause

The loan pass had no verdict on these bodies. A lowered body copied a `str` out
of its place, into the scrutinee of a `match` or into a binding of it, so the
`str` it gave on carried no loan, or the body did not check at all
(`2026-12-29-a-str-a-match-binds-loses-the-owners-loan.md`).

## Fix

The lowered scrutinee of a `match` on a `str` is a `&` to it, and a binding of a
`str` is lent (`src/evaluator/yir-build/match.yo`). The loan then follows the
value out of the `match`, the `cond` arm or the block, and the pass refuses the
use after the temporary's release. Nothing is released at another time.

Releasing such a temporary at the end of the statement instead, which would
accept these programs, is part of
`issues/fixed/2026-12-29-a-temporary-a-statement-does-not-lend-lives-to-the-end-of-the-block.md`.

## Test

`tests/borrow-spelling.test.yo`, "A `str` a `match` binds keeps its owner's
loan", and `tests/origins/facts/review/match-str-*.yo`.
