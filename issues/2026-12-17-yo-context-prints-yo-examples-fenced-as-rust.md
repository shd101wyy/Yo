# `yo context` prints Yo examples in code fences tagged `rust`

**Severity:** S3 — the context index is the text an agent copies from, and every Yo example in it is labelled as another language, which tells a model the wrong thing about what it is reading.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §9, F4). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open.
- Related: `issues/2026-12-17-yo-doc-and-yo-context-publish-an-example-that-does-not-type-check-and-a-dead-link-with-exit-zero.md` (the same output, a different defect).

## Reproducer

With the `lib.yo` of the related issue (its example is a ` ```yo ` block), `yo context --path <dir> total` prints:

````text
### `total`

```rust
fn(a : i32, b : i32) -> i32
```

The sum of `a` and `b`. See [`missing_fn`] and [`total2`].

```rust
x := total("one", i32(2));
assert((x == i32(4)), "sum");
```
````

Both the signature and the doc-comment example are fenced `rust`; the source fence was `yo`.

## Root cause

The index stores `render_module_md` output (`src/doc/context-index.yo:403`), and that renderer retags `yo` fences as `rust` for GitHub (`src/doc/render-markdown.yo:9` to `:15`: "Only this renderer's output is read on GitHub"). The context index reuses it for a reader that is not GitHub.

## Fix direction

Give the renderer a flag (or a second entry point) that keeps ` ```yo `, and use it for the context index; the GitHub retag stays for `yo doc --format markdown` output committed to a repository.

## Test

Lands with the fix: a `tests/cli-cases/` case for `yo context --path <fixture> total` whose golden contains ` ```yo ` and no ` ```rust `, and the existing `yo doc --format markdown` golden unchanged.
