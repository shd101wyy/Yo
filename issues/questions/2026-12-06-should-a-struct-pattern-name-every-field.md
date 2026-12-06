# Should a struct pattern name every field, with `..` to opt out?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-06
from the derive-or-delete consultation (`plans/verdicts/VERDICTS-99.md` §2
point 3 and Q7, probes `s04` and `s05a`; Fable 5.2, decided by the
maintainer the same day).

## The question

A struct pattern matches only the fields it names. `P(x, y)` on a
three-field struct is accepted and ignores `z`, and there is no way to say
"every field" in a pattern: `P(x, y, ..)` is E0609, because `..` is only the
whole payload of an enum variant (`.V(..)`). Rust's struct patterns are
exact (`let Point { x, y } = p;` is an error when `Point` has a `z`), with
`..` to opt out. Should Yo's struct patterns be exact, with `P(x, y, ..)` as
the explicit partial form?

## Reproducers

Measured 2026-12-06 with a develop-built v0.2.83 binary and the tree's
`std`.

A hand-written `Eq` that destructures with a struct pattern compiles after a
field `z` is added and says two different values are equal:

```yo
{ println } :: import("std/fmt");
P :: struct(x : i32, y : i32, z : i32);
impl(P, Eq(P)((==) : ((lhs, rhs) -> match(lhs, P(x, y) => ((x.* == rhs.x) && (y.* == rhs.y))))));
main :: (fn() -> unit)({
  a := P(x : i32(1), y : i32(2), z : i32(3));
  b := P(x : i32(1), y : i32(2), z : i32(99));
  println(a == b);
});
export(main);
```

It prints `true`.

The explicit rest marker does not exist for a struct:

```yo
{ println } :: import("std/fmt");
P :: struct(x : i32, y : i32, z : i32);
f :: (fn(p : &P) -> i32)(match(p, P(x, y, ..) => (x.* + y.*)));
main :: (fn() -> unit)({
  a := P(x : i32(1), y : i32(2), z : i32(3));
  println(f(&a));
});
export(main);
```

```text
error[E0609]: `..` stands for a variant's whole payload and is written alone, as `.V(..)`
  --> s05a_struct_rest.yo:4:43
  |
4 | f :: (fn(p : &P) -> i32)(match(p, P(x, y, ..) => (x.* + y.*)));
  |                                           ^^
help: delete the `..`: a struct pattern matches only the fields it names
```

## What the consultation found

- **The enum side is already exact.** A positional payload pattern that is
  one field short is E0626 (`s06`), so a written enum impl is caught when a
  payload field is added. A struct pattern has no such check.
- **It is the missing idiom for a safe hand-written impl.** A written
  `Clone`, `Default` or `FromJson` builds with the constructor and is caught
  (E0603); a written struct `Eq`, `Hash`, `Ord`, `Debug` or `ToJson` reads
  fields and is silent when one is added, whichever idiom it uses (field
  access, a `{ x, y } :=` binder, or a struct pattern).
- **It does not close the gap alone.** Nothing makes a written impl
  destructure; naming a field is not using it (no unused-binding
  diagnostic, `s09`); and a wrong pair (`lhs.h == rhs.w`) is not caught
  (`s10`).
- **Cost.** Every existing partial struct pattern gains `, ..`; a `yo fix`
  rewrite could do it mechanically.

## Recommendation

File it on its own; it does not decide the derive question. The builtin
`derive` stays for its seven traits either way, and custom impls remain under
every option. Exact struct patterns would let a hand-written `Eq` or `Debug`
that chooses to destructure be caught when a field is added, which matches
the enum side and Rust. Decide it with the `match` design
(`plans/reference/MATCH_PATTERN_MATCHING.md`), with a count of partial struct
patterns in `std`, `src` and `tests` before choosing.
