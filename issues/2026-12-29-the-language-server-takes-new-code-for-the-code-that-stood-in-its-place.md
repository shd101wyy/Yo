# The language server takes new code for the code that stood in its place

**Severity:** S2

After an edit the language server can report no error in a file that `yo check` refuses. The editor shows a clean file until the server is started again.

## Reproducer

Open a file with this text, then replace it by the second one (`textDocument/didChange`):

```yo
use :: (fn(n : i32) -> i32)({
  a := n;
  b := n;
  mut(x) := a;
  x = (x + b);
  x
});
export(use);
```

```yo
use :: (fn(n : i32) -> i32)({
  if(n > i32(0), {
    if(n > i32(1), {
      x := n;
      x = (x + i32(1));
      return(x);
    });
  });
  n
});
export(use);
```

The server publishes an empty list for the second text. A server that opens the second text at once publishes E0917, "Cannot assign to `x`: it is a binding declared without `mut`, so it is immutable". The `x` of both texts is at line 4, column 7.

`mut(x) := n;` changed to `x := n;` in place, where `x` moves to another column, is reported.

## Root cause

`g_mut_binder_sites` (`src/expr.yo`) says by source position and name which bindings are `mut`, and nothing removes an entry when the module is evaluated again (`mm_invalidate_document`). More variables are kept by position; see [the issue on the watch](fixed/2026-12-29-a-watch-takes-new-code-for-the-code-that-stood-in-its-place.md).

## Recommendation

The repair of the watch, rows of its own for every parse, needs more here: the server compares the rows of tokens with positions from the editor in about 45 places (`src/lsp/`), and all of them would have to take the offset off.
