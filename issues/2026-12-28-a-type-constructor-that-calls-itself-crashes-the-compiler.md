# A type constructor that calls itself by name crashes the compiler

**Severity:** S2: the compiler dies with a segmentation fault and prints nothing.
**Found:** 2026-12-28, on `try/batch3` 9e45aa1291, while testing local functions that call themselves.

```yo
{ println } :: import("std/fmt");
Nest :: (fn(comptime(n) : usize) -> comptime(Type))(cond((n == usize(0)) => i32, true => Option(Nest(n - usize(1)))));
main :: (fn() -> unit)({
  (a : Nest(usize(2))) = .Some(.Some(i32(7)));
  println(`nest ${match(a, .Some(.Some(v)) => v, _ => i32(0))}`);
});
export(main);
```

`yo compile` ends with `Segmentation fault` and no output. The same constructor defined in a block crashes too since
v0.2.96, when a block's function can name itself; before, it was E0401.

With `recur(n - usize(1))` in its place the program is refused: "Failed to infer enum variant type" at the
annotated binding. A function over values that recurses the same way (`pow(b, n - i32(1))`) works.

## Cause

Not traced. Both arms of the `cond` are probably evaluated when the constructor's body is checked with `n` unknown, so
the call has no end; `recur` is not evaluated there.

Related: `issues/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md` (a recursion that has no end)
and `issues/2026-12-19-a-generic-recursive-constructor-over-a-type-parameter-runs-away-minting-structs.md` (one through
a struct's field). This one has an end.
