# Written type arguments on a call through a bare type constructor are E0401 `Variable "generic" not found`

**Severity:** S3 — a call that should compile, or fail with a message about type arguments, fails with a message about a
name the program did not use as a variable. No wrong program is accepted.

- Filed: 2026-12-25, found while making written type arguments follow one rule on every call path.
- Affects: the seed v0.2.93 (run). Status: open.

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  W(T),
  other : (fn(generic(C : Type, B : Type), self : &W(C), b : B) -> usize)({
    self;
    b;
    (size_of(C) * usize(100)) + size_of(B)
  })
);
main :: (fn() -> unit)({
  w := W(i64)(v : i64(1));
  println(`${W.other(generic(_, bool), &w, true)}`);
});
export(main);
```

```
error[E0401]: Variable "generic" not found.
```

`W(i64).other(generic(_, bool), &w, true)` and `W.other(&w, true)` both print `801`.

## Root cause

Not traced to a line. A call through a bare constructor (`Rc.clone(b)`) infers the constructor's arguments from the first
argument of the call (`docs/en-US/FUNCTIONS.md`), and here the first argument is the `generic(...)` node, which is then
evaluated as an expression.

## Fix shape

Take the first argument after a leading `generic(...)` for the inference, and leave the node to the call.
