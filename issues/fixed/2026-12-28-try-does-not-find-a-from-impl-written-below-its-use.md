# `try` does not find a `From` impl that is written below its use

**Severity:** S2 — a correct program is refused. Definitions and `impl`s of a module are independent of their order
(`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`), and this one was not.

**Found:** 2026-12-28, on `develop` `164ec72da7`, by pasting the enum and the `impl` that E0642 prints at the end of a file.

**Status:** FIXED in v0.2.97.

## Reproducer

```yo
ParseError :: enum(Empty);
AppError :: enum(Parse(e : ParseError));
parse :: (fn(n : i32) -> Result(i32, ParseError))(cond((n <= i32(0)) => .Err(.Empty), true => .Ok(n)));
run :: (fn(n : i32) -> Result(i32, AppError))(.Ok(try(parse(n))));
main :: (fn() -> unit)({
  _r := run(i32(1));
});
export(main);
impl(AppError, From(ParseError)(from : (e -> .Parse(e))));
```

```text
error[E0935]: `try` returns this `.Err` from a body whose error type is `AppError`, but the operand's error is a `ParseError` and `AppError` does not implement `From(ParseError)`. `AppError.Parse` holds a `ParseError`: implement the conversion, `impl(AppError, From(ParseError)(from : (e -> .Parse(e))));` …
```

The message asks for the line that is there.

## Root cause

`_require_from` (`src/evaluator/builtins/try.yo`) asked `type_implements_trait_bool` once. That reads the `impl`s that are registered, and an `impl`
further down is still pending. A dot call and an operator force the pending ones on a miss; `try` did not.

The machinery that does so could not have found it either. It looks for the pending `impl`s that name the trait, and `_impl_arg_trait_name`
(`src/evaluator/context.yo`) had no name for `From(A)(from : …)`, where the callee is itself a call. It knew `Clone`, `Clone(…)` and `Eq(T)`, so
an `impl` of any trait with both an argument and a body was passed over.

## Fix

- `_impl_arg_trait_name` follows the callee down to the name.
- `_converts_from` forces the pending `From` impls of the body's error type on a miss and asks again. An error in the `impl` is reported as that
  error.

**Test:** `tests/try.test.yo`, "try finds a conversion that is written below its use": two `impl`s below, one of them used by a method of the type
itself. The cli-case `tests/cli-cases/union-of-types` pastes the printed code at the end of the file.
