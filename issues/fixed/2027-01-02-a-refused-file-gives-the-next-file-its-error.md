# A file that is refused gives the next file its error

**Severity:** S3 (`yo check <dir>` refuses a right file when a wrong one comes before it, and can call it an internal compiler error; the same in `--watch` and in the language server)

## Reproducer

`check src` over two files, the first one wrong:

```yo
inc :: (fn(x : i64) -> i64)(x + i64(1));
repeated :: (fn(n : i64) -> Impl(Fn(x : i64) -> i64))({
  rest := repeated(n - i64(1));
  { rest }(x : i64) => inc(rest(x))
});
```

and any right file after it. The first is E0648, as it should be. The second was E1301, "the borrow checker has no verdict on `repeated`", at a place in the first file.

With `f :: (fn(x : i32) -> i32)(unsafe(x + i32(1)));` and a name that does not exist in the first file, the second one was E1002 (also in v0.2.99).

## Cause

The bodies without a verdict, the expectations that nobody answered and the `unsafe(...)` wraps that wait are kept in lists while a program is evaluated, and judged where it ends without an error. A program that ended with one left them, and the next program in the same process was judged with them.

## Fix

The outermost walk forgets all three when it starts (`evaluate_anonymous_module_begin_exprs`), beside the owed drops. Test: `tests/cli-cases/check-a-refused-file-leaves-nothing-to-the-next`; `tests/internal/diagnostics-registry-examples.test.yo` found it.
