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
