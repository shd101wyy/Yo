# A future does not hold the borrows of a closure lent to the call that made it

**Severity:** S1: the checker accepts a program that reads a local after its block ended (ASan: stack-use-after-scope).
In v0.2.94.

**Status:** fixed (v0.2.95). Found on 2026-12-27 beside
[the future of a closure value](2026-12-27-the-future-of-a-closure-value-does-not-hold-what-the-closure-borrows.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
run :: (fn(f : &Impl(Fn(e : Io) -> usize), io : Io) -> Impl(Future(usize)))(io.async({ f }(e : Io) => f(e)));
main :: (fn(io : Io) -> unit)({
  n := {
    t := String.from("abcd");
    run(
      &({ &t }(_e : Io) => t.len()),
      io
    )
  };
  println(io.await(n));
});
export(main);
```

## Root cause

A call that makes a future lends it each `&` argument and what the argument's place holds (`lent_place_held_roots`,
`src/evaluator/utils.yo`). That function asked only whether the type carries an origin. A closure's borrows are on its
capture struct, not in an origin, so a lent closure held nothing.

## Fix

`lent_place_held_roots` also reads the places of a closure that borrows (`type_holds_closure_loans`).

Tests: `tests/origins/unsound/closure-lent-to-a-future{,-pos}.yo`.
