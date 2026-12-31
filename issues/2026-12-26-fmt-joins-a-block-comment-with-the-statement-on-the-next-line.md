# `yo fmt` joins a `/* … */` comment with the statement on the next line, and formats it differently on the second run

**Severity:** S3 — formatter cosmetics: the comment and the statement end on one line, and a file `yo fmt` has just written fails `yo fmt --check` once.

## Reproducer

```yo ignore
/* The forms the fix rewrites. */
plain :: (fn() -> unit)(());
```

`yo fmt a.yo` writes (no space between `*/` and `plain`):

```yo ignore
/* The forms the fix rewrites. */plain :: (fn() -> unit)(());
```

and a second `yo fmt a.yo` changes it again:

```yo ignore
/* The forms the fix rewrites. */ plain :: (fn() -> unit)(());
```

Both the v0.2.93 release and a build of develop (`ca5ff5db39`) do this.

## Expected

The line break after a comment that stands on its own line is kept, as it is for `//`, and one run of `yo fmt` reaches a fixed point.

## Root cause

Not investigated. The first output shows the formatter drops the newline that follows a block comment at the start of a statement (`src/formatter.yo`).

## Found by

The CLI case for `yo fix --rest-patterns`, whose fixture had such a comment: `yo fmt --check` failed on the file the command had just formatted.
