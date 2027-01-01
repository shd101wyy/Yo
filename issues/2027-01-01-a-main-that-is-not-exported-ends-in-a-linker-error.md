# A `main` that is not exported ends in an error of the linker

**Severity:** S3: the program is refused, and the message does not say what to write.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/MEMORY_SAFETY.md` and `FFI.md`, four of which had no `export(main);`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)(println("hi"));
```

```text
ld.lld: error: undefined symbol: main
clang: error: linker command failed with exit code 1 (use -v to see invocation)
yo: error: compile: C compiler failed (exit 1)
```

`yo check` accepts the file. This is the first program that many people write.

## Root cause

`yo compile` of an executable does not ask whether the root module exports a `main`.

## Fix direction

A coded diagnostic before C is emitted. When the root module has a `main` that it does not export: "add `export(main);`". When it has none: "a program needs a `main`", and how to build a library.
