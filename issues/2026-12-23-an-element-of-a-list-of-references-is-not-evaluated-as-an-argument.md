# An element of a list of references, passed bare to a reference parameter, is an internal error

**Severity:** S2 (a right program is refused, with a message that says nothing about it)

Found 2026-12-23 while writing the rows of VERDICTS-134 (`static-part-of-a-type-variable-element`). Older than that work: a compiler built from develop shows it too.

Reproducer: `issues/repros/2026-12-23-an-element-of-a-list-of-references-is-not-evaluated-as-an-argument.yo`.

```yo ignore
_n :: (fn(r : &i32) -> i32)(r.*);
// ys : ArrayList(&i32)
n := _n(ys(usize(0)));
```

```text
error: evaluate_function_call: arg not evaluated
  |
7 |   n := _n(ys(usize(0)));
  |           ^^
```

The same call in a generic body (`m : &ArrayList(A)` at `A := &i32`, `_n(m(usize(0)))`) fails alike.

Workaround: bind the element first (`k := ys(usize(0)); _n(k)`).

Root cause: not found. The message is raised in `src/evaluator/calls/function.yo`: the call reads an argument that has no evaluated node. The argument is an element read, whose value is already a reference, in a slot that takes one.
