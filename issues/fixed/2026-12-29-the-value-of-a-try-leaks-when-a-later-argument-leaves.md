# The value of a `try` leaks when a later argument of the call leaves

**Severity:** S2 (a leak on the error path of ordinary code; the `Drop` of the value does not run)

**Status:** fixed in v0.2.97. v0.2.96 has it.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: struct(s : String);
part :: (fn(k : i32) -> Result(D, String))(if(k < i32(3), .Ok(D(s : `a long name on the heap ${k}`)), .Err(String.from("a long error text on the heap"))));
two :: (fn(a : D, b : D) -> usize)(a.s.len() + b.s.len());
run :: (fn(k : i32) -> Result(usize, String))(.Ok(two(try(part(k)), try(part(k + i32(1))))));
main :: (fn() -> unit)(match(run(i32(2)), .Ok(n) => println(&n), .Err(e) => println(&e)));
export(main);
```

The second `try` returns the error, and nothing drops the value of the first one. Under LeakSanitizer: one direct leak a failed
call. The same with a struct literal's fields, a tuple literal, a receiver (`try(a).eat(try(b))`), and with a `return` or a `break`
in the place of the second `try`. With `plain(k)` in the place of the first `try` nothing leaks.

Rule V8 of the validator of lowered bodies found it, 45 times in `src/evaluator/builtins/build.yo`
(`try(_build_extract_string(…))`, argument after argument). It was filed as a gap of the lowered body. The lowered body was right:
the C has no drop there.

## Root cause

An argument is moved when the call runs, after every argument was evaluated, so an exit in a later argument still owns the
earlier values (`issues/fixed/2026-11-11-a-temporary-argument-leaks-when-a-later-argument-returns-continues-or-unwinds.md`).
`_m3_operand_moves_variable` (`src/evaluator/exprs/begin.yo`) finds the argument a temporary belongs to by comparing the token the
temporary was made at with the argument's token. The temporary of a `try(e)` is made for the node the `try` is lowered to, which has
another token. No argument matched, so the move was ordered at the `try`, before the exit.

## Repair

An argument with a recorded lowering is compared by the node it was lowered to as well.

Tests: `tests/move-only.test.yo`, "the value of a `try` is dropped when a later argument …";
`tests/internal/yir-build-lowered.test.yo`, the dump `both_named`.
