# `yo doc` and `yo context` publish a doc-comment example that does not type-check and a link to a name that does not exist, with exit code 0

**Severity:** S3 — `yo context` is the API surface a model reads and copies from, and it serves an example that fails to compile and a link to nothing, with no warning.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §9, F3; the design side is UN26, "docs are checked code"). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open.
- Related: `issues/2026-12-17-yo-context-prints-yo-examples-fenced-as-rust.md` (the same output, a different defect).

## Reproducer

`lib.yo`:

````yo ignore
//! A tiny module for the doc probe.

/// The sum of `a` and `b`. See [`missing_fn`] and [`total2`].
///
/// ```yo
/// x := total("one", i32(2));
/// assert((x == i32(4)), "sum");
/// ```
total :: (fn(a : i32, b : i32) -> i32)(a + b);

/// Doubles `a` with [`total`].
total2 :: (fn(a : i32) -> i32)(total(a, a));
export(total, total2);
````

`yo check lib.yo` passes (rc 0: the example is a comment). `yo doc lib.yo --format markdown -o out` prints `Documentation generated successfully!` (rc 0) and writes the example and `[`missing_fn`]` unchanged. `yo context --path <dir> total`:

````text
p4/lib — total

fn  fn(a : i32, b : i32) -> i32

### `total`

…
The sum of `a` and `b`. See [`missing_fn`] and [`total2`].

```rust
x := total("one", i32(2));
assert((x == i32(4)), "sum");
```
…
rc=0
````

The example passes a string for an `i32` parameter, and `missing_fn` names nothing in the module.

## Root cause

Neither tool compiles a doc-comment block or resolves a `[`name`]` link: `yo doc` and the context index (`src/doc/context-index.yo`) render the comment text. `yo fmt` parses a block (the study's probe `p11`: a block with an unbalanced parenthesis is a parse error), so the syntax half exists; the type-check and link halves do not.

## Fix direction

The study's UN26: `yo test` compiles each doc-comment block against its module and runs the ones that assert (a fence word, for example ` ```yo ignore `, marks fragments), and `yo doc` fails on an unresolved link. Until then `yo doc` should warn on an unresolved link, which needs no compilation.

## Test

Lands with the fix: a `tests/cli-cases/` case for `lib.yo` expecting a non-zero `yo doc` for the dead link, and a doc-block test for the `total("one", …)` example.
