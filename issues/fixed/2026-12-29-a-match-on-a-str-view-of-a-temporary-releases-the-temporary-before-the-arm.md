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

A subject of type `&str` or `&[T]` is matched through the reference, so its type is the bare `str` or `[T]` (the arm's `v` has type `str`). `_generate_match_expression_body` (`src/codegen/exprs/match.yo`) and `_scrutinee` (`src/evaluator/yir-build/match.yo`) kept a scrutinee's temporaries only when `type_carries_origin(subject)`, which counts origins and is false of a bare `str`, so the release right after the subject stayed.

## Fix

Both ask `type_holds_no_reference` (`src/types/utils.yo`) instead: a scrutinee's temporaries live to the end of the `match` unless its type is known to hold no reference — a scalar, or an array, a tuple, a struct or an enum of such. Anything else holds them, `str`, `[T]`, a raw pointer, a function, a `Dyn`, an opaque type and a type variable among it. A `for`, a `try` and a destructuring over a view of a temporary are refused by the borrow checker (E0911, E0951), and a `cond` condition keeps no view.

A view that leaves the `match` was a separate bug: `issues/fixed/2026-12-29-a-view-that-leaves-an-inner-construct-is-read-after-its-temporary-is-released.md`.

A second, smaller thing seen on the way: `println(v)` in that arm is E0914 saying `v : &T`, while `v.*` is E0621 saying `v` has type `str`.

## Test

`tests/match-structs.test.yo`, "a `str` view of a scrutinee's temporary outlives the arms that read it": a `Drop` counter read inside an arm, for a method's view, a view of a field, a view into a box, a view passed through a call, a view in a tuple and a raw pointer.
