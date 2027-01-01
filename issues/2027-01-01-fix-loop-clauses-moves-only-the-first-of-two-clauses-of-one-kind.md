# `yo fix --loop-clauses` moves only the first of two leading clauses of one kind

**Severity:** S3: the file is half migrated, and a second run asks for a hand edit.

**Status:** open. Found while giving every loop clause one condition (GitHub #3047). The fixer has the fault without
that change.

## Reproducer

```yo
f :: (fn(n : i32) -> unit)({
  (mut(i) : i32) = i32(0);
  while(i < n, {
    invariant(i >= i32(0));
    invariant(i < i32(100));
    decreases(n - i);
    i = (i + i32(1));
  });
});
export(f);
```

```text
$ yo fix . --loop-clauses
fix: main.yo:4:5: `invariant(...)` moves into the head of its `while`
fix: moved 1 loop clause(s) into the head of their loops in 1 file(s)
$ yo fix . --loop-clauses
fix: main.yo:3:5: this `while` has a clause in its head and `invariant(...)` leading its body; merge them by hand
```

The second `invariant` and the `decreases` stay in the body after the first run.

## Root cause

Not looked for beyond `_run_fix_loop_clauses` (`src/cli.yo`), which takes the first leading clause of each kind.

## Workaround

Move the other clauses into the head by hand, or join the conditions with `&&` before the run.
