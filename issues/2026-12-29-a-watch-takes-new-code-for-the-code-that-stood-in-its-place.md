# A watch takes new code for the code that stood in its place

**Severity:** S2

`yo check --watch` can accept an edited program that `yo check` refuses. The error appears when the watch is started again.

## Reproducer

Under `yo check use.yo --watch`, replace the first text by the second:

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

The round reports no error. `yo check` gives E0917: `x` is declared without `mut`. The `x` of both texts is at line 4, column 7.

## Root cause

`g_mut_binder_sites` (`src/expr.yo`) says by source position and name which bindings are `mut`. Nothing removes an entry when the module is evaluated again, so it answers for whatever stands at that position now.

This is a kind, not one table: of the 209 variables of class `state` with a text key, a scan of the source found 158 that no purge, reset or drop function writes, and many of the keys are positions or type ids made from one. How many can give a wrong answer is not known. Such a table can hold as many entries as before and the wrong ones, so counting them shows nothing.

## Fix, in progress

Branch `v0297/watch-forks`: each round is a process of its own, a copy (fork(2)) of one that has not seen the edited file, so it has nothing to forget. It waits for a second copy that holds the modules an edit does not reach: without it a round costs a whole check.

The other way, an owner for every entry, so that a dropped module takes its entries with it, was tried for `yo build --watch` in one process (branch `v0297/rebuild-gate`, not merged). It made the C of 43 compared steps equal to clean builds, and then failed on a closure whose captures were edited and on the program above. It has to be right for every table, and for every one added later.

The language server has the same fault: [its issue](2026-12-29-the-language-server-takes-new-code-for-the-code-that-stood-in-its-place.md).
