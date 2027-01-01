# A `Dyn` that owns a `&(str, static)` has no C name

**Severity:** S2
**Fixed:** 2026-12-31, `dyn_concrete_c_name` (`src/codegen/utils/index.yo`).

```yo
{ println, Display } :: import("std/fmt");
main :: (fn() -> unit)({
  (b : Box(Dyn(Display))) = dyn(Box.new("word"));
  println(`${b}`);
});
export(main);
```

`yo check` accepts it, and the C compiler refuses the file:

```
error: expected ';' after struct
 } __yo_dyn_box_unknown_&str;
```

The box, the vtable and the wrappers of a `Dyn` payload are named after the C name of
the payload's type, and a type with no registered one after `unknown_<key>`. The key of
`i32` is a C name. The key of a reference is `&str`.

A reference is now named by a hash of its key (`__yo_ref_<hash>`), as a `fn(...)`
payload is. Every emitter asks `dyn_concrete_c_name`, so the names agree.

Test: `tests/dyn-reference-type-arguments.test.yo`, "a Dyn that owns a static text".
