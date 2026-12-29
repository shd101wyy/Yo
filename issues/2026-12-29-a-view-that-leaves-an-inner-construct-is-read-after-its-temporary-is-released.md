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

| expression | result |
| --- | --- |
| `println(match(mk().view(), v => v))` | use after free |
| `` println(`${match(mk().view(), v => v)}`) `` | use after free |
| `ls(match(mk().view(), v => v))` | use after free |
| `match(ident(match(mk().view(), v => v)), w => ...)` | use after free |
| `match(cond(true => mk().view(), true => "x"), v => ...)` | use after free |
| `match({ mk().view() }, v => ...)` | use after free |
| `println(cond(true => mk().view(), true => "x"))` | refused (E0910) |
| `println({ mk().view() })` | refused (E0910) |
| `println(match(mk().maybe(), .Some(s) => s, .None => ""))` | refused (E0911) |

## Root cause

The borrow checker takes a temporary to live to the end of the enclosing statement, as the design says, and accepts the program. Codegen releases a temporary made inside a `match` subject, a `cond` arm or a block when that inner construct ends. Where the value that leaves the construct views the temporary, the two disagree.

## Recommendation

Release such a temporary at the end of the enclosing statement, together with the statement-end rule of `2026-12-29-a-temporary-a-statement-does-not-lend-lives-to-the-end-of-the-block.md`: both are one change of where an unbound temporary's drop sits.

## Test

To be added with the fix: each row with a `Drop` counter read at the use.
