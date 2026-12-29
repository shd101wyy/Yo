# A `match` on a `&str` view of a temporary releases the temporary before the arm reads it

**Severity:** S1 — use after free in safe code: the arm of `match(mk().view(), v => ...)` reads the `String` of a temporary that was released before the arm started.

Found 2026-12-29 while probing when temporaries are dropped. It happens with v0.2.95 and its bundled std, and with a tree-built compiler at develop `7aab056336` (plus verifier-only commits), under `--sanitize address`.

## Reproducer

`issues/repros/2026-12-29-a-match-on-a-str-view-of-a-temporary-releases-the-temporary-before-the-arm.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: struct(s : String);
impl(D, view : (fn(self : &Self) -> &str)(self.s.as_str()));
mk :: (fn() -> D)(D(s : String.from("a heap allocated string, long enough")));
main :: (fn() -> unit)({
  match(mk().view(), v => println(&v));
});
export(main);
```

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 36
```

The emitted C materializes the subject, releases the temporary, and only then runs the arm:

```c
__yo_t_... temp = mk();
__yo_str seq = view(&temp);
__yo_str subject = seq;
drop(&temp);
{
  __yo_str v = subject;
  ... println(v) ...
}
```

## Which subjects fail

| subject | result |
| --- | --- |
| `match(mk().view(), v => ...)` | use after free |
| `match(mk().s.as_str(), v => ...)` | use after free |
| `match(Box(D).new(mk()).*.s.as_str(), v => ...)` | use after free |
| `match(ident(mk().s.as_str()), v => ...)` | use after free |
| `match(mk().xs.first(), .Some(p) => ...)` (`Option(&i64)`) | correct: released after the `match` |
| `match(mk().s.split_once("text"), .Some(p) => ...)` | correct: released after the `match` |
| `println(mk().view())`, `cond((mk().s.as_str() == "...") => ...)` | correct |

## Root cause

Not confirmed in the compiler; what the evidence shows: a subject of type `&str` is matched through the reference, so the arm's `v` has type `str` (E0621 says so for `v.*`). `_generate_match_expression_body` (`src/codegen/exprs/match.yo`) keeps a scrutinee's temporaries only when `type_carries_origin(match_value_type)` (the fix of `issues/fixed/2026-12-20-a-match-scrutinees-temporaries-are-released-before-the-arms-read-a-view-into-them.md`). A bare `str` has no `Reference` in it, so the predicate is false and the early release stays. The `Option(&T)` and pair-of-views rows, which do carry an origin, are correct.

A second, smaller thing seen on the way: `println(v)` in that arm is E0914 saying `v : &T`, while `v.*` is E0621 saying `v` has type `str`.

## Test

To be added with the fix, beside "a view into a scrutinee's temporary outlives the arms that read it" in `tests/match-structs.test.yo`: a `Drop` counter read inside an arm over `mk().view()`.
