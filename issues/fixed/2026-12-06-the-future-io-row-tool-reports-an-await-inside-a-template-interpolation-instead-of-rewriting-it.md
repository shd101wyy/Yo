# `yo fix --future-io-row` reports an await inside a template interpolation instead of rewriting it

**Severity:** S2 — the migration leaves every `io.await(f, io)` written inside a `${...}` interpolation two-argument and exits non-zero, so a tree with such a site never finishes the sweep unattended.

Filed 2026-12-06 by ERRORS_AS_VALUES E-6b, the tree-wide run of the tool: twelve sites under `tests/` were reported ("the `Io` is not a written argument here; rewrite it by hand"). Fixed in the same PR.

## Symptom

```text
fix: future-io-row: tests/async/sm-shapes-4.test.yo:1803: the `Io` is not a written argument here; rewrite it by hand
yo: error: fix: future-io-row: 6 site(s) need a hand edit; see above
```

The site is an ordinary two-argument await whose only peculiarity is where it is written:

```yo ignore
s1 := io.await(io.async((io : Io) => `n=${io.await(_lt_num(io), io)}`), io);
```

## Reproducer

```yo
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

tick :: (fn(io : Io) -> Impl(Future(u64, Io)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(i64(1)), io), io);
    u64(1)
  })
);
main :: (fn(io : Io) -> unit)({
  _s := `a${io.await(tick(io), io)}b`;
});
export(main);
```

`yo fix main.yo --future-io-row` (v0.2.84) prints:

```text
fix: future-io-row: main.yo:9: the `Io` is not a written argument here; rewrite it by hand
yo: error: fix: future-io-row: 1 site(s) need a hand edit; see above
```

## Root cause

The rewrite is a text edit over tokens (`_fr_lex`, `src/fix-future-io-row.yo`): one `tokenize` call over the file, its code tokens indexed by byte offset. The lexer emits a template string as ONE `TemplateString` token and the parser lexes each `${...}` body from the file on its own (`tokenize_span`), so no token of the body is in that index. The evaluator records the await inside the body with the body tokens' file offsets, and the rewrite looks them up in the index: the `Io` is "not a written argument".

## Fix

`_fr_lex` appends the tokens of every `${...}` body of a template after the template's own token: the parser's `_template_scan` (now exported) finds the bodies and `tokenize_span` lexes each over its own bytes, so its last token ends at the body's `}`. A template inside a body is expanded the same way.

## Verification

The cli-case `tests/cli-cases/fix-future-io-row-drops-the-spelled-io` gains two sites inside interpolations, one of which replaces the receiver: before the fix the tool made 8 edits and reported 2 sites (rc 1); after it, 11 edits and rc 0, and `expected_tree` pins the rewritten file. E-6b's own sweep then rewrote the twelve reported sites.
