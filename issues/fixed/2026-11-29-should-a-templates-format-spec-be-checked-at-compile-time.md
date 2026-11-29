# Should a template's format spec be checked at compile time?

**Kind:** design question — an open decision, not a defect. Filed 2026-11-29, from the
to-file list of the `Display`/`Debug` verdict (VERDICTS-78, item 5): "a template's spec is
always a literal, so it could be validated at compile time. Recommendation: decide it with
the spec-aware `fmt` PR, not before."

## Where it stands

`FormatSpec.parse` (`std/fmt/spec.yo`) is TOTAL: it ignores what it does not recognise, so a
malformed spec degrades silently. Its stability note keeps it total for interpolation on
purpose ("a typo in a log line should not abort the program") and names the cost: "a spec
typo is invisible forever".

Through `.format("8z")` the spec is a run-time string, so nothing else is possible. Through a
template, `` `${x:spec}` `` , the spec is ALWAYS a literal: the parser peels it. A literal can
be checked where it is written.

The grammar is `[[fill]align][+][#][0][width][.precision][kind]`, with kind one of `x`, `X`,
`b`, `o`. Measured on the `wip/v0281-display-pr2` tree (its stage 1 at 4363e0126), with
`n := i32(255)`:

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  n := i32(255);
  println(`${n:8z}`);
  println(`${n:xx}`);
  println(`${n:>8.2q}`);
  println(`${n:8d}`);
});
export(main);
```

| Template | Prints | What happened |
| --- | --- | --- |
| `` `${n:8z}` `` | `[     255]` | plain width 8; the `z` is dropped |
| `` `${n:xx}` `` | `[ff]` | hex; the second `x` is dropped |
| `` `${n:>8.2q}` `` | `[     255]` | right-aligned width 8; `.2q` is dropped |
| `` `${n:8d}` `` | `[     255]` | width 8; the `d` is dropped |

Nothing is reported: not a warning, not a diagnostic.

## Options

1. **The parser checks the literal against the grammar.** A spec that does not parse is a
   compile-time error at the template part, with a new code and a `yo explain` entry.
   `FormatSpec.parse` stays total for a spec computed at run time and handed to
   `spec_begin("…")`. Type-independent.
2. **Option 1, plus a type rule**: a radix kind, or `+`, `#`, `0`, on a non-numeric value is
   an error.
3. **Status quo**: the total parse, and a sentence in the docs that says so.
4. **`FormatSpec.parse` returns `Result`**, and a compile-time spec and a run-time spec are
   both validated.

## Recommendation

Option 1.

- It reports every typo at the site that wrote it, costs nothing at run time, and keeps the
  run-time path total. Totality is the right default for a computed spec, which is what
  `spec.yo`'s stability note says.
- Option 2 is wrong for Yo: any `Display` impl may read `f.spec()` and give any flag a
  meaning of its own, so a type rule would reject formats a user legitimately wrote.
- Option 4 breaks the computed-spec path, and a typo in a log line would then abort the
  program or need handling: the opposite of the default the stability note states.
- Option 3 keeps the invisibility that the stability note itself names as the cost.
- The tree has no malformed spec (the spec-aware `fmt` PR rewrote its `.format(` call sites
  as templates, all valid), so the check only rejects: nothing that compiles today stops
  compiling. It is seed-safe for the same reason.
- Size: one check in the parser, one error code with a `yo explain` entry in both languages,
  and a sentence in the string and grammar pages in both languages.
- For `spec.yo`'s stability note, the "parse is total" item would close for a literal spec;
  the dynamic width and precision item stays open.

## Decision (maintainer, 2026-11-29)

Option 1, the parser check — "Lets do what you recommend." The literal spec a
template spells is validated at parse time against `std/fmt/spec.yo`'s grammar
(`FormatSpec.validate`, the same scan `FormatSpec.parse` walks, so the two
readers cannot drift); a spec that does not fit is E0931 at the spec's own
span, naming the first rune that does not fit and what was expected there.
`FormatSpec.parse` stays total for a spec computed at run time and handed to
`spec_begin("…")`, and there is no type rule: any `Display` impl may read
`f.spec()` and give a flag its own meaning. `spec.yo`'s stability note closes
its "a spec typo is invisible forever" cost for literal specs; the dynamic
width and precision item stays open.
