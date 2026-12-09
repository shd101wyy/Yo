# A method call on an index read of a list of `str` references emits `.` on a pointer

**Severity:** S2. The program fails to compile in the C compiler: `xs(i).len()` on an `ArrayList(&(str, static))`.

Found 2026-12-09 by lane v86-p1fix. It happened while rewriting a `str.test.yo` site from `xs.get(i)` to `xs(i)`, the workaround for `issues/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`. Status: open.

## Reproducer

`issues/repros/2026-12-09-a-method-on-an-index-read-of-a-str-list.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(&(str, static)).new();
  xs.push("cde");
  assert(xs(usize(0)).len() == usize(3), "a method on an index read");
});
export(main);
```

```text
error: member reference type '__yo_str *' is a pointer; did you mean to use '->'?
  ... ((yo_id_…_ret__str(&__yo_v_xs, 1ULL).len)) == (3ULL)
```

## What works

Binding the read first compiles and runs: `s := xs(usize(0)); s.len()`.

## Root cause (not located)

The `Index` call returns a pointer to the element. The element is a `&str` fat pair (`__yo_str`). The method's receiver code takes `.len` of the returned pointer without dereferencing it. So the place read of an `Index` call is not applied when the element is an unsized reference and the read feeds a method receiver directly. A binding goes through the ordinary place read.

## Test

The fix adds the reproducer's assertion to `tests/str.test.yo`. That file's raw-pointer case binds the read today (`s1 := xs(usize(1))`).
