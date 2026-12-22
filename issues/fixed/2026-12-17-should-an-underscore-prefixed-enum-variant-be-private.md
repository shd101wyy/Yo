# Should an enum variant named `_x` be private, as a field named `_x` is?

**Kind:** design question — an open decision, not a defect.

**Status:** DECIDED 2026-12-17 by [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md) (adopted by the coordinator under the maintainer's standing delegation to Fable), differing from the Recommendation below: no variant privacy, and not a lint either. A name that starts with `_` inside an `enum(...)`, a variant name or a variant payload label, is an error at the declaration (E0409; positional `_0`, `_1` labels and the compiler's `___` names excepted); an opaque enum is a `newtype` with a `_` field over an unexported enum. Registry row `MEMBER_VISIBILITY.enum-has-no-private-part`. Slot v0.2.92 (latest v0.2.94; it deletes a spelling, so it must precede the freeze); landed in v0.2.92: `evaluate_enum_type` raises E0409 (`yo explain E0409`), checked by `tests/cli-cases/check-an-underscore-name-in-an-enum-is-e0409` and `tests/member-visibility.test.yo`. Originally: surfaced 2026-12-17 by the Roc study (`plans/backlog/ROC_ADOPTION_CANDIDATES.md` §9 F4 and RO28, opaque tag unions). A reproducer is in the section below.

## The question

A struct or `newtype` field named `_x` is private to its module: another module can neither read it nor build the value with it (E0405). A variant named `_Low` is not: another module builds and matches it. A model reads `_Low` as private because `_x` is, so it will write the second kind of enum for an opaque tag and get a public one.

Should a `_`-prefixed variant be private (a new rule, with the cost of the pattern-matching and exhaustiveness consequences), or should the language keep variants public and say so (a sentence in the pack and the manual, and a lint)?

```yo ignore
// lib/level.yo
Level :: enum(_Low, High);
export(Level);

// app/a.yo
{ Level } :: import("../lib/level.yo");
main :: (fn() -> unit)({
  l := Level._Low;                                          // builds a "private" variant
  k := match(l, ._Low => i32(0), .High => i32(1));          // and matches it
});
export(main);
```

## Evidence

`yo check` of `app/a.yo` (probe `roc-p3/app/a.yo` with `lib/level.yo` above, tree binary `yo 0.2.89`, 2026-12-17) accepts the program: the only output is an unused-variable warning for `k`. The Roc study measured the same on 2026-12-16 (`p3a`: built and matched from another directory). The opaque shapes that do work are a `newtype` over a private enum:

```yo ignore
Repr :: enum(Low, High);
Opaque :: newtype(_v : Repr);
```

where `o._v` from another module is refused (study probes `p3b`, `p3c`).

## Options

1. **Keep every variant public; document it.** One sentence in `pack/context.md` and the manual ("a `_` prefix privatizes a field, never a variant; an opaque enum is a `newtype` over a private one"), and a lint on a `_`-prefixed variant name. No change to what parses or type-checks.
2. **Privacy for a `_`-prefixed variant.** Another module could not name it, so a `match` outside would have to cover it with `_` or be non-exhaustive, a rule that interacts with exhaustiveness (usefulness over a type some arms cannot name) and with `derive`. A sizeable change for one idiom that `newtype` already spells.

## Recommendation

Option 1: adopt the sentence and the lint (study RO28, slot "any", size S); no variant privacy. The idiom it protects is already available through a `newtype` over a private enum, and option 2 puts a visibility rule into exhaustiveness checking.
