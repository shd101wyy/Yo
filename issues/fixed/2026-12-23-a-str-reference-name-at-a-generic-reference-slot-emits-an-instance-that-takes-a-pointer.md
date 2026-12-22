# A `&str` name lent bare to a generic `v : &T` emits an instance that takes a pointer to the pair

**Severity:** S2 — `r := h.r; println(r)` with a `&str` field `h.r` passes `yo check` and fails in the C compiler.

**Found:** 2026-12-23, by the v0.2.92 release-notes check of #2638, whose text claimed the case fixed. Reproduces with v0.2.91.

**Fixed:** 2026-12-23, v0.2.93.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
H :: struct(r : &str, n : i32);
main :: (fn() -> unit)({
  s := String.from("hey");
  h := H(r : s.as_str(), n : i32(1));
  r := h.r;
  println(r);
});
export(main);
```

```text
error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
```

The line is in `println`'s own instance, where `v.to_string()` passes the parameter on. v0.2.91 gives a second error at the call (`operand of type '__yo_str' where arithmetic or pointer type is required`), which #2638 removed.

| Form, `println` as the generic callee | Before the fix |
| --- | --- |
| `r := h.r; println(r)` | invalid C |
| `(q : &str) = h.r; println(q)` | invalid C |
| `t := (s.as_str(), i32(1)); r := t.0; println(r)` | invalid C |
| `a := [s.as_str(), s.as_str()]; println(a(usize(0)))` | invalid C |
| `println(&r)`, `println(h.r)`, `println(t.0)`, `println(&a(1))` | prints |
| `r := s.as_str(); println(r)` | prints |
| the same with a `&(str, static)` field | prints |

## Root cause

At a slot `v : &T`, a `&str` argument binds `T := str` (`_funcval_infer_forall_ty`, `src/evaluator/calls/function.yo`): the slot lends the `str`, whose pair is the argument itself. The specialization's parameter was still typed from the argument, a `&str`, so the slot over it became a `&(&str)` and its C type a pointer to the pair. The body, evaluated with `T := str`, passes `v` where a pair is taken.

## Fix

An argument whose binder was solved to `str` this way gives the specialization's parameter that same `str`.

## Tests

`tests/origins/reference-read-rule.test.yo`, "A str reference name at a generic reference slot is the str it refers to": each failing form of the table, with a callee that passes its parameter on.
