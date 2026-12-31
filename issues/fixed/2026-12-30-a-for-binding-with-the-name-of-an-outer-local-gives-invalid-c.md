# A `for` binding with the name of an outer local gives invalid C

**Severity:** S2 (a right program does not compile)

**Status:** fixed in v0.2.98 by the new printer; the old one went in v0.2.99. Test: `tests/c-of-lowered-bodies.test.yo`.

Found 2026-12-30: a build of the compiler failed on it. v0.2.96 has it too.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(l) := ArrayList(String).new();
  l.push(String.from("a"));
  l.push(String.from("b"));
  of_ := String.from("a");
  mut(t) := usize(0);
  while(t < usize(1), t = (t + usize(1)), {
    for(&l, t => if(t.* != of_, println("other")));
  });
});
export(main);
```

```text
error: passing '__yo_t_..._struct *' to parameter of incompatible type '__yo_t_..._struct'
      yo_id_...(__yo_v_t_s0, __yo_v_of_);
```

`t.*` is a `String`, and the C passes the reference without reading through it. With another name for the binding or for the counter it is right, and so
it is over a list of `usize`.

## Fix (v0.2.98)

The C of a body is printed from YIR since v0.2.98 (`plans/backlog/LOWERED_IR.md`). A local is a number there, so two locals of one
name are two. Test: "a `for` binding with the name of an outer local is the one that is read" in `tests/for-read-walk.test.yo`,
which v0.2.97 does not compile.

## Root cause

Not established. The comparison of two `String` values has its operands lowered by name, and the name `t` has two locals there.

## What to write instead

Give the binding another name.
