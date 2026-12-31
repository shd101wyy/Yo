# A method called on an element of an untyped string table bound by a pattern emits C that does not compile

**Severity:** S2 (an accepted program whose C is refused)

Found with yo 0.2.93 while writing a test of the YIR statics.

```yo
{ println } :: import("std/fmt");
_NAMES :: ["ab", "xyz"];
pick :: (fn(i : usize) -> usize)(match(&_NAMES, all => all.*(i).len()));
main :: (fn() -> unit)(println(&pick(usize(1))));
export(main);
```

`yo check` accepts it. `yo compile`:

```
error: call to undeclared function 'yo_id_11695380223978692618000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
yo: error: compile: C compiler failed (exit 1)
```

These spellings of `pick` compile and print `3`: `_NAMES(i).len()`, `usize(_NAMES(i).len())` and `{ s := _NAMES(i); s.len() }`.

## Cause

Not traced to a line. What the lowering reports for the same body says where to look:

```
fault V4: the result of the function len has the type i32, which is not its definition's comptime_int under the type arguments at the body
```

So `len` is resolved to the method of `comptime_str`, a compile-time function, which has no C. The pattern binding `all` keeps the table's untyped type (`Array(comptime_str, 2)`), and its element is then a `comptime_str` at run time. Where the table is named directly the element is read as a `&(str, static)`.

## Direction

The binding should have the type the table is stored with, as the direct read does. An untyped table in a generic `Array(T, n)` slot, whose elements stay `comptime_int`, may be the same defect; that was not checked.

## Fix (v0.2.99)

**Root cause.** `match` bound its patterns with the type of the scrutinee expression, and the expression `_NAMES` has the untyped one, `Array(comptime_str, 2)`. A direct read converts the element, a parameter converts the argument (`run_time_aggregate_type`), a pattern converted nothing. An element was then a `comptime_str` in code that runs, and its methods the compile-time ones, which have no C. A table of numbers was the same defect: `println(all.*(i))` was an internal error about `&comptime_int`, while the arithmetic happened to work.

**Change.** `evaluate_match` (`src/evaluator/exprs/match.yo`) gives an array or a tuple of literals without a written type its run-time type when the code runs and the arm is not picked while compiling. The generic slot mentioned above was checked: it converts already.

The same `match` as the value of a `::` constant (`X :: match(&_NAMES, all => all.*(i).len())`) had another fault: an array was no known value to `match`, so `X` had none, `yo check` accepted it, and the C named an undeclared `X`. That is the cause of [the tuple that holds an enum](2026-12-31-a-compile-time-match-on-a-tuple-that-holds-an-enum-is-refused.md) and is fixed there.

**Test.** `tests/array.test.yo`, "an untyped table bound by a pattern"; `tests/match-known-scrutinee.test.yo`, the last test.
