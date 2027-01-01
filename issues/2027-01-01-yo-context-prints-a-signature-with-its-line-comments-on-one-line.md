# `yo context` prints a signature with its `//` comments on one line

**Severity:** S3

**Found:** 2027-01-01, with the compiler of the docs sweep for v0.3.0.

## Reproduction

```bash
yo context push
```

```text
'push' names 6 items — yo context <module> push for one:
  std/collections/array-list  push  method  ( fn( self : &mut Self, value : T, // The element clause is proof-only (it quantifies), so it is never // spliced as a runtime assert; the verifier uses it to prove what a // loop of pushes built. ensures( self.len() == ...
```

## What is wrong

A list row puts the signature on one line by replacing its line breaks with spaces. A
`//` comment in it then comments out the rest of the signature, for a reader who takes
the text as Yo, and the comment takes more room than the types. The result type, which a
reader looks for, comes last. `yo context <module> <name>` prints the signature with
its line breaks and is right, but for the one-line copy above it.

## Repair

Leave comments out of the one-line form (`src/context-command.yo`), and show the
contract clauses only in the full entry.
