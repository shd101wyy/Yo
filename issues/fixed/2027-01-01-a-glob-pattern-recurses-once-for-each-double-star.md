# A glob pattern takes a call for each `**`, and time exponential in their number

**Severity:** S2: a pattern from outside the program ends it with SIGSEGV, or holds a thread for as long as the pattern asks.

**Found:** 2027-01-01, with [the parsers that recursed without a limit](./2027-01-01-json-and-toml-parse-recurse-without-a-limit.md).

**Status:** fixed in v0.2.100.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ glob_match } :: import("std/glob");

main :: (fn() -> unit)({
  mut(p) := String.new();
  for(i32(0) .. i32(100000), _i => p.push_str("**/"));
  println(`${glob_match(p.as_str(), "x")}`);
});
export(main);
```

Expected `true`. Without optimization the program ended with `stack overflow in the main thread, whose stack has 8 MiB`. The pattern `**a` thirty times and
`**b`, against sixty `a`, had not returned after 60 s with `--optimize 2`.

## Cause

`_glob_match_impl` (`std/glob.yo`) called itself at every `**`, once for each place of the text to resume at.

## Fix

A `**` is a place to resume at, as `*` was already: a mismatch that no `*` can absorb goes back to the most recent `**` and gives it one byte
more. An earlier `**` need not be tried again, since the later one absorbs the same bytes. 3,000,000 random patterns and texts gave the
same answer before and after (393,024 of them a match).

Test: `tests/glob/glob.test.yo`.
