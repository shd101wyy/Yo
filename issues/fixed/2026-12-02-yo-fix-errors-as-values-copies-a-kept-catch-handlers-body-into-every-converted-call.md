# `yo fix --errors-as-values` mishandles a catch handler that stays: its body is copied into every converted call, and its `unwind` keeps the old result type

**Severity:** S3 — the rewrite duplicates the handler's body at each call (35 lines per call in `src/main.yo`), a copy can stop checking once the callee's error is narrowed to a typed enum, and a staying handler's `unwind` value no longer fits the converted frame; `yo check` names each site.

- Filed: 2026-12-02 by lane v84-e4a (ERRORS_AS_VALUES E-4a), converting `run_lsp_server` with the tool of E-2 (`src/fix-errors-as-values.yo`; stage 1 `yo-e3a-e6f4715a2`). E-3b's `src/main.yo` dispatched-status arm is the same shape: the copy of `main`'s handler body does `downcast(&err.*, ExitWith)` on an `IoError` once `Command.status` is narrowed, and `check ./src` fails with E0621.
- Status: fixed by lane v84-e4a (`src/fix-errors-as-values.yo`); verified with a stage 1 of `74570657b`: the cli-case's fixture converts, `yo check main.yo` passes, and the compiled program prints the same lines as before the rewrite.

## Reproducer

`tests/cli-cases/fix-errors-as-values` (fixture before this fix): `main.yo`'s
`run` binds

```yo ignore
top := Exception(
  throw : (
    err -> {
      println(`caught: ${err.to_string()}`);
      unwind(());
    }
  )
);
```

and passes `top` both to converted functions and inside a bundle,
`IoExn(io : io, exn : top)`, so the binding stays. `yo fix lib.yo
--errors-as-values --callers main.yo` writes each converted call as

```yo ignore
c := match(plain_sum(i32(2), i32(3)), .Ok(v) => v, .Err(err) => {
  println(`caught: ${err.to_string()}`);
  return(());
});
```

ten times over: `grep -c 'caught:' main.yo` is 11 after the run.

## Cause

`_ev_wrap_for` writes the `.Catch` arm, a copy of the handler body with
`unwind` turned into `return`, at the call, before the walk knows whether
every use of the handler is converted. The decision is made at the end of the
block (`uses == converted` deletes the binding); when the binding stays, the
copies stay too.

## A second shape: a handler that stays keeps its old `unwind` value

A catch handler around an UNCONVERTED callee inside a converted definition
stays as it is, so its `unwind(V)` still carries the old result type while
the frame it ends now returns `Result(T, AnyError)`. `src/doc-command.yo`'s
`document_one_file` (its `lex_exn` around `tokenize`) failed `check ./src`:

```text
error[E0604]: Incompatible type for `unwind` argument:
- Expected (enclosing function return type): Result(Option(DocumentedFile), Box(Dyn(Display, , Clone)))
- Got: Option(DocumentedFile)
    --> src/doc-command.yo:383:38
```

## Fix

The closing edit of each `.Catch` wrap is recorded on its `_EvCatch`
(`arms`). At the end of the block, a handler that stays has those edits
rewritten to `.Err(p) => h.throw(p)`, the bottom-up adapter: one copy of the
body, the handler's own. A handler whose every use is converted still becomes
the `match` with its body, and its binding goes. A handler that stays in a
converted definition's own frame has each `unwind(v)` rewritten to
`unwind(.Ok(v))` (`_ev_ok_unwinds`); the cli-case's `even_or_zero` is that
shape. The `fix-errors-as-values`
cli-case's `main.yo` is the regression test (its rewritten tree's hash in
`expected_tree`).
