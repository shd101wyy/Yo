# `yo fix --errors-as-values` leaves the statements after a converted `throw`, and the result does not check

**Severity:** S3 — the migration tool writes a program that fails `yo check`; the site is easy to fix by hand, and the check names it.

- Filed: 2026-12-02 by lane v84-e3 (ERRORS_AS_VALUES E-3), converting `std/process/command.yo` with the tool of E-2 (`src/fix-errors-as-values.yo`, built from `cfe828df9`).
- Status: fixed 2026-12-04 by lane v84-e4b (ERRORS_AS_VALUES E-4b, branch `v0284/e4b-build`). E-3 fixed its three sites by hand (`Child.write_stdin`, `take_stdout`'s and `take_stderr`'s neighbours in `std/process/command.yo`).
  E-4b's own run left 27 such sites in `src/` (dropped by hand before the fix).
  E-4a's run (lane v84-e4a, 2026-12-02) left one: `read_lsp_message` in `src/lsp/transport.yo`, whose `.None` arm was `exn.throw(...); return(Option(String).None)`; fixed by hand.
  Three further shapes E-3c recorded here (a tuple tail, the adapter's import, an `Rc` receiver's method) are a separate record (never fixed in the tool; retired with it at E-4d): `issues/retired/2026-12-05-yo-fix-errors-as-values-drops-a-tuple-tails-parens-omits-the-adapters-import-and-misses-an-rc-receivers-method.md`.

## Reproducer

```yo
{ Exception } :: import("std/error");
{ IoError } :: import("std/sys/errors");
pick :: (fn(o : Option(i32), exn : Exception) -> i32)({
  fd := match(
    o,
    .Some(f) => f,
    .None => {
      exn.throw(dyn(Box.new(IoError.BadFileDescriptor)));
      i32(-1)
    }
  );
  fd + i32(1)
});
```

`yo fix tmp/fixme.yo --errors-as-values` writes

```yo ignore
    .None => {
      return(.Err(dyn(Box.new(IoError.BadFileDescriptor))));
      i32(-1)
    }
```

and `yo check` then reports

```text
error: The "return" keyword can only be used as the last expression.
```

## Cause

The rewrite turns `exn.throw(x)` into `return(.Err(x))` in place. A `throw`
statement may be followed by a value that only exists to give the arm its
type (the handler never resumes, but the old checker needed the arm typed);
`return` must be the last expression of its block (`src/evaluator/exprs/begin.yo`),
so the following statements make the rewrite invalid.

## Fix direction

When the rewritten `throw` is a statement followed by more statements in the
same block, drop the rest of the block (it is dead after the `return`), or
make the `return` the block's value when the block is an arm. A cli-case with
the reproducer goes with the fix.

## Fix

`_ev_block` in `src/fix-errors-as-values.yo` checks each statement it walks:
when it is a `throw` of the converted definition's own handler in its own
frame (`exn.throw(x)`, `e.exn.throw(x)`) and not the block's last, the `;` and
every statement after it are deleted unwalked, and the block yields the
`return(.Err(x))`; the tail check that adds `.Ok(())` is skipped for that
block. The `fix-errors-as-values` cli-case's fixture has such an arm
(`first_or_throw`), and the rewritten tree checks.

Not covered: a statement that only diverges as a whole, like an `if` whose
two branches both throw, followed by a dead value. The rewrite checks there
(each `return` ends its own branch), and the dead value then breaks the C
build: `issues/fixed/2026-10-23-a-statement-after-an-always-exiting-statement-in-a-loop-body-leaves-the-function-untranspiled.md`
(E-4b hit it in `src/resolver.yo`).
