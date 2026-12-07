# Should an argument for a defaulted parameter be passed by label only?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-07 as
Q3 of the ruling on default parameter values
(`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`,
`## Ruling`), which the maintainer left undecided there.

## The question

A parameter with a default, `(p : T) ?= v`, may be left out of a call. When the
call does pass it, should the argument have to carry the parameter's label
(`f(x, p : v)`), everywhere in the language, or may it stay positional
(`f(x, v)`) as today?

## What is true today (probed 2026-12-07, the tree binary of `integ/v0285-b3`)

Every form below checks:

```yo
add :: (fn(n : i32, (d : i32) ?= i32(7)) -> i32)(n + d);
main :: (fn() -> unit)({
  _a := add(i32(10));
  _b := add(i32(10), i32(2));
  _c := add(i32(10), d : i32(2));
  b := Box.new(i32(1), Option(Allocator).None);
  _d := b.*;
});
export(main);
```

So a defaulted argument may be positional, `Box.new`'s `alloc` included
(`plans/reference/ALLOCATOR_PLACEMENT.md` rule 2 spells placement as a defaulted
`(alloc : Option(Allocator)) ?= .None`). The exception is `io.spawn`'s `alloc`,
which is label-only because a positional third argument would be ambiguous
while `io.spawn(f, e)` is accepted; ERRORS_AS_VALUES E-6c removes that reason.
`std/` and `src/` hold 272 lines with a `?= ` default; how many calls pass a
defaulted argument positionally has not been counted.

## Options

1. **Positional or labelled, as today.**
2. **Label-only, language-wide.** A call that passes an argument for a
   defaulted parameter must write its label; a positional one is a coded error
   with a `yo fix` repair that adds the label.
3. **Label-only for placement (`alloc`) only.** A rule keyed on one name.

## Recommendation

Option 2, in its own release after the extern-default work (D-1 of the ruling
above), preceded by a census of positional defaulted arguments in `std/`,
`src/`, `tests/` and the example repositories, and landed with the `yo fix`
migration.

- **A defaulted argument is one the reader does not expect.** A label says which
  optional behavior the call turns on (`Box.new(v, alloc : .Some(a))` against
  `Box.new(v, .Some(a))`).
- **A declaration can then gain a defaulted parameter without changing what an
  existing call means.** Today a new defaulted parameter placed before another
  one silently re-binds positional calls.
- **One rule, not a name list.** Option 3 is a special case keyed on a string,
  which the extern-default ruling just removed from `io.spawn`.
- **Cost.** A census, a coded error, the `yo fix` repair, `docs/*/FUNCTIONS.md`
  in both languages and the pack; every positional call site changes once.
