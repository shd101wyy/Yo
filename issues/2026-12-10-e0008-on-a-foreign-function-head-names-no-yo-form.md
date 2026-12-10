# E0008 on `name :: (a : i32) -> i32 {` says "paren-less function and operator calls are not supported" and names no Yo form: a model without the pack never recovers from it

**Severity:** S3 — a misleading diagnostic with no help on the foreign function head every model reaches for first. In the TD-1 surface audit `haiku` without the pack failed all 145 items (5 samples, 29 items) after the first attempt and after three repair rounds, 140 of them first with this E0008; `opus` and `sonnet` hit it on 74 and 33 items.

- Filed: 2026-12-10 by lane `v87-td1` from the surface audit (`plans/backlog/AGENT_ONLY_A1_RESULTS.md` §3, forms table, `function_definition`). The plan's answer is TD-2 (a coded diagnostic with a `unique` repair for each foreign spelling, `AGENT_ONLY_POSITION.md` §3.5); this doc is the measurement and the message to start from.
- Status: open. Reproduces on v0.2.86.
- No duplicate: `yo explain E0008` and no doc under `issues/` cover a function head.

## Reproducer

`tmp/fixme.yo` (not valid Yo, so the block is `ignore`):

```yo ignore
add3 :: (a : i32, b : i32, c : i32) -> i32 {
  return a + b + c;
}
```

## Output

```text
error[E0008]: paren-less function and operator calls are not supported; use parentheses
  --> tmp/fixme.yo:1:44
  |
1 | add3 :: (a : i32, b : i32, c : i32) -> i32 {
  |                                            ^
help: run `yo explain E0008` for more information
```

`--error-format json` carries `"repair":null,"help":null`. The error is at the `{` that follows `i32`: the parser reads `i32 {` as a paren-less call. `yo explain E0008` shows only `helper ();` and `helper();`.

## Expected

When the token before the `{` closes a parameter list and an arrow (`-> T {`), or a declaration is `name :: (params) -> T { … }`, a diagnostic that says the function form is `name :: (fn(params) -> T)(body);` and, where the rewrite is mechanical, a repair. At minimum `yo explain E0008` carries the function-head case.

## Root cause

Not investigated: E0008 is raised by the generic paren-less-call rule, which does not look at what precedes the `{`.
