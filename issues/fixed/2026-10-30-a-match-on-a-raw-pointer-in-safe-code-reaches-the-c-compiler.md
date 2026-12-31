# A `match` on a raw pointer in safe code reaches the C compiler

**Severity:** S1 — safe code read memory through a raw pointer, without `unsafe` and without E1001.

**Status:** fixed 2026-12-31.

## The read (found 2026-12-31)

```yo
{ println } :: import("std/fmt");
E :: enum(A, B(v : i32));
main :: (fn() -> unit)({
  s := "zzzzzzzzzzzzzzzz";
  p := (*E)(s.ptr());
  println(match(p, .A => i32(0), .B(v) => v));
});
export(main);
```

It printed 2054847098; through LLVM the program died with SIGILL. The same held for a pattern at a raw pointer position
inside a payload, a field or a tuple, and for a struct pattern on a `*(P)`.

## The older form

Found 2026-10-30 as a C compiler error on the `*T` element of `xs.iter()`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array_list");
N :: ref(enum(Leaf(v : i32), Pair(a : i32, b : i32)));
main :: (fn() -> unit)({
  xs := ArrayList(N).new();
  xs.push(N.Leaf(i32(1)));
  for(xs.iter(), e => {
    match(e, .Leaf(v) => println(&v), _ => ());
  });
});
export(main);
```

`yo compile` (develop `b7e873958`) passes the evaluator and fails in clang:

```text
error: member reference base type '__yo_t_… *' (aka 'struct __yo_t_…_struct *') is not a structure or union
yo: error: compile: C compiler failed (exit 1) on probe.c
```

The same body with `ArrayList(i32)` and `match(e, _ => println("elem"))` fails with `statement requires expression of integer type ('int32_t *' ... invalid)`. Using `e` anywhere else, for example `(x : bool) = e;`, is rejected by the evaluator as intended:

```text
error: Raw pointer values are not available in safe code: 'e' has type '*(N)'.
```

## Root cause

`match` took a raw pointer scrutinee as its pointee (one level of implicit dereference), and the pattern compiler did the
same at every position inside a pattern. Neither asked for `unsafe`, and the read was not counted as a raw operation
(`unsafe(match(p, …))` was E1002, "wraps no raw operation").

## Fix

Neither reads through a raw pointer now, in `unsafe` code too: E0623, because `.*` is the only dereference. Write
`unsafe(match(p.*, …))`, or `match(&p.*, …)` for a value that is not `Copy`. A binding or `_` at a pointer position
binds the pointer. Test: `tests/match-raw-pointer.test.yo`.
