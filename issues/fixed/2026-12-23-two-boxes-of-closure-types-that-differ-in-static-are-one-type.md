# Two `Box(Dyn(Fn(…)))` types that differ only in `static` are one type

**Severity:** S3: a sound program is refused.

**Found:** 2026-12-23, by lane `dyn-call-origins`.

## Reproducer

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  (d : Box(Dyn(Fn(x : &str) -> Option(&str)))) = dyn(Box.new((x : &str) => Option(&str).Some(x)));
  (a : Box(Dyn(Fn(x : &str) -> Option(&(str, static))))) = dyn(Box.new((x : &str) => Option(&(str, static)).Some("lit")));
  (mut(h) : Option(&(str, static))) = .None;
  {
    s := String.from("abc");
    _held := d(s.as_str());
    h = a(s.as_str());
  };
  _set := h.is_some();
});
export(main);
```

`h = a(…)` is E0923 since the closure-call fix of that lane (v0.2.92 accepts it), "the value holds `s`", though `a`'s result is spelled over `static`. Without `d`, or with `Impl(Fn(…))` in place of both boxes, it is accepted.

With the two declarations in the other order, `d`'s closure is E0923 at its literal ("the result is declared over the empty origin `static`"): the first spelling is the type of both. So the order that could hide a loan is refused as well, and no unsound program is known.

## Root cause

Read in the code, not traced: instances of a generic type are keyed with origins erased, so `Box(X)` is made once for both spellings of `X` and keeps the first.

## Test

The reproducer in both orders, as `// expect: accept` rows.

## Fixed (2026-12-31, v0.2.99)

By the repair of `2026-12-23-the-second-box-dyn-fn-type-of-a-program-is-read-as-the-first.md`: the memo of type constructors marks the
`static` places inside a function type too (`_static_origin_marks`). Both orders are accepted, and `h = d(…)` is E0912.

Test: `tests/dyn-generic-slots.test.yo`, "a result over static beside one that lends the argument".
