# A `comptime_fn` whose body calls a function defined outside it emits an undeclared C name

**Severity:** S2 — a `::` binding of a `comptime_fn` call folds to nothing and no error is reported, so the program fails in the C compiler (`use of undeclared identifier`) instead of folding or being rejected.

Found 2026-11-07 on develop 142a2f972 while probing CTFE for the
borrowed-`for` fix lane (`fix/borrowed-for-over-mut-param-with-fn-slot`). The
v0.2.75 seed fails the same way, so it predates that lane and is unrelated to
its fix.

## Reproducer

```yo ignore
{ println } :: import("std/fmt");
helper :: (fn(y : i32) -> i32)(y + i32(1));
outer :: (fn(x : i32) -> i32)(helper(x));
c :: comptime_fn(outer);
r :: c(20);
main :: (fn() -> unit)({
  println(`r=${r}`);
});
export(main);
```

`yo compile` (tree binary at 142a2f972, and the v0.2.75 seed):

```
/tmp/forfix_c8.c:2350:40: error: use of undeclared identifier '__yo_v_r'
yo: error: compile: C compiler failed (exit 1) on /tmp/forfix_c8.c
```

`yo check` reports `evaluator OK`.

## Which shapes fail

Measured on the same binary, each a `comptime_fn(outer)` bound to `c`, then
`r :: c(20)` read at run time:

| `outer`'s body | result |
| --- | --- |
| `{ v := x; (v + i32(1)) }` (no call) | folds, prints `r=21` |
| calls a `helper` NESTED inside `outer` | folds, prints `r=21` (the case `tests/comptime_fn_nested.test.yo` covers) |
| calls a MODULE-LEVEL `helper` | the C error above |
| calls a `helper` declared beside `outer` in `main`'s body | the same C error |

The bindings may sit at module level or inside `main`; both fail.

## Root cause

The compile-time version of a function was made for `comptime_fn`'s argument and for functions nested in it. A function that its body calls by
name kept its run-time form, so the call had no value, and nothing said so.

## Fix

In the body of a `comptime_fn` function a run-time function called by its name runs as its compile-time version
(`_use_compile_time_version`, `src/evaluator/calls/function.yo`). Functions that call each other are capable when each is, given the others.
A call that still comes to no value, because its body calls what cannot run while compiling, is E1101.

## Test

`tests/comptime-fn-nested.test.yo`: a function of the module, one beside it, one that calls itself, two that call each other.
