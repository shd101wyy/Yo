# VERDICTS-46 — `{ x }` is a block; a one-field record value is `{ x, }`; binders never need the comma

**Binding, 2026-11-10.** Fable consult on the maintainer's proposal of 2026-11-10.
Read against origin/develop `9e4e9956e`: `.github/instructions/yo-syntax.instructions.md` (curly rules, curly shorthand, capture lists);
`src/parser.yo` `parse_curly_bracket_expr` / `is_valid_struct_field_arg`; `src/expr.yo` `ast_expr_is_capture_list_params`, `desugar_if_calls`,
`_strip_mut_binders`; `src/evaluator/exprs/_expr.yo` (`_is_punned_single_field`, the `{}`-vs-unit check); `src/formatter.yo`;
`plans/archive/LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX.md` §4 (the 2026-09-16 decision this supersedes); `plans/reference/MATCH_PATTERN_MATCHING.md`;
`plans/reference/REMOVE_OPEN_BUILTIN.md`; VERDICTS-44; `plans/handover/VBD_RELEASE_SCHEDULE.md` rows v0.2.77–v0.2.79.
Probes: 6 programs in `/tmp/fable46/` (tmpfs, not durable) with the installed seed v0.2.76. Census: `git grep` / `grep -P` over an archive of
origin/develop. Nothing in the repository was edited, built or tested.

## Verdict

**Adopt, amended.** The proposal is right for expressions and is silent on binders; the amendment fills that in.

1. **Expression position.** A brace group is a **record** when it is empty, contains a comma, or its single element is a `label : value` pair.
   Otherwise it is a **block**: `{ e }` yields `e`, `{ s; e }` yields `e`, `{ s; }` yields unit (Rust's rule, and the trailing-`;` half is
   already Yo's). The punned one-field record value is `{ x, }`, joining `(x,)` and `[a,]`.
2. **Binder position: a brace group is always a field list, and a one-element one does NOT take the comma.** `{ a } := s`,
   `{ a : alias } := s`, `{ String } :: import("std/string")`, `{ a } :: SomeModule`, `{ ... } :: import("m")`, `.Variant({ x })`,
   `.Variant({ a, b : c })`, `match(p, { x } => …)` and the capture list `{ y }() => …` all stay exactly as written today. A block cannot occur
   where a name is being bound, so there is nothing to disambiguate. A trailing comma there stays legal (it is today) and is never required;
   the docs teach the form without it.
3. **`{}` is the empty record in every position; unit is `()`.** Unchanged, including the existing error where unit is expected.
4. **No `--migrate` mode, no deprecation window, no Generation B sweep.** `{ x, }` already parses as a record in the published seed
   (probe `p1`: value, `:=`, pattern and capture-list positions, compiled and run) and `yo fmt` already preserves the comma (probe `p3`).
   std and src contain **zero** value-side `{ x }` records, so the flipped compiler's own source reads the same under the seed.
5. **Release: v0.2.78, one compiler PR** after `deref` Generation B and before the kebab rename. A tests-only respell of the ~10 affected
   sites may ride v0.2.77 now. std/src may write `{ e }` blocks from v0.2.79 (seed v0.2.78).

## Every curly position

| Position | Today | After |
| --- | --- | --- |
| Value, one bare name | `{ x }` = record `_(x : x)` | `{ x }` = block yielding `x`; the record is **`{ x, }`** |
| Value, one non-field expression | `{ f(x) }` = E0007 | block yielding `f(x)` |
| Value, one borrow pun outside a capture list | `{ &y }` = record entry (then an error) | block yielding `&y`; the record entry is `{ &y, }` |
| Value, one pair | `{ k : v }` = record | unchanged (the pair classifies it) |
| Value, two or more | `{ a, b }`, `{ a : 1, b }` = record | unchanged |
| Value, with `;` | `{ s; e }` yields `e`; `{ e; }` yields unit | unchanged |
| Value, empty | `{}` = empty record (error where unit is expected) | unchanged |
| Value, 2+ comma items with a non-field | E0007 | E0007, reworded (below) |
| `:=` / `=` destructuring | `{ a } := s`, `{ a : x } := s`, `{ a, mut(b) } := s` | unchanged, no comma |
| `::` module destructuring and import | `{ A } :: M`, `{ A } :: import("m")`, `{ env : dbg } :: import(…)` | unchanged, no comma |
| Glob import | `{ ... } :: import("m")` | unchanged |
| `match` struct pattern | `match(p, { x } => …)`, `{ x : 0, y }` | unchanged, no comma |
| Variant curly shorthand | `.V({ x })`, `.V({ a, b : c })`, `.V({})` | unchanged, no comma |
| Closure capture list | `{ y }() => …`, `{ &y }(x) => …`, `{ k : v }() => …`, `{}() => …` | unchanged, no comma (VERDICTS-44 stands as written) |
| Record passed as an argument (effect/implicit records, build options) | `f(a, { yield })`, `io.await(fut, { io })` | **`f(a, { yield, })`** — it is a value; `build.x({ name : "n" })` unchanged |
| Bodies: `(fn(…) -> T)({ … })`, `=> { … }`, `test("n", { … })`, `impl({ … })`, `comptime_expect_error({ … })` | need a `;` to be a block | a single expression is a block too |
| `${x}` in a template string, `asm` `{name}` placeholders | not brace groups | unchanged |

Effect handler sets, `impl(T, Trait(…))`, `struct(…)`, `enum(…)`, `where(…)` and `export(…)` use parentheses and are not affected.

## The direct answer to the maintainer's question

No. A one-element destructuring does not need the trailing comma, in any of its forms: `{ a } := s`, `{ a : alias } := s`,
`{ Name } :: import(…)`, `.Variant({ x })`, `.Variant({ a, b : c })`, and a one-entry capture list. Two separate reasons:

- `{ a : alias }` and `{ a, b : c }` are records by their own punctuation in every position, value side included. The comma question only
  ever concerns the bare pun `{ x }`.
- For the bare pun, the comma exists to tell a record from a block, and a binder position has no blocks. Requiring it there would add a
  token that distinguishes nothing, on 5,586 one-name import lines, 116 one-field variant shorthands, 12 one-field `:=` destructurings and
  1,140 one-entry capture lists (census below). Rust (`let S { a } = s;`, `use m::{x};`) and JavaScript (`const { a } = s`, with
  `x => { a }` a block) draw the same line, so it is also the prior an LLM brings.

"The comma makes a collection" is a rule about **values**: `(x)` groups and `(x,)` is a tuple; `{ x }` is a block and `{ x, }` is a record.
In a binder, `{ … }` was never a value; it is a list of field names to bind.

## Why adopt

- **Today there is no brace spelling for a one-expression block that yields its value.** Probe `p4`: `(x : i32) = { a; };` is E0601,
  "Expected i32, Given unit", because a trailing `;` appends unit. So the current help ("write `{ a; }` for a block") and E0007's
  machine-applicable repair ("insert `;` before `}`") both turn a value into unit and produce a second error. `{ e }` yielding `e` is the
  only repair of that which does not need a second rule.
- **It is the shape models write.** `v => { f(v) }` and `cond(c => { g() }, …)` are the first thing the syntax instructions, the cheatsheet
  and `yo explain E0007` have to warn about ("Yo's most distinctive brace rule"). After the flip those warnings are deleted, not reworded.
- **The value-side cost is ten test sites.** The one-field punned record value is nearly unused, and its new spelling already parses.
- **The 2026-09-16 objection does not hold against the amended rule.** §4.2 declined "comma decides" because uniformity would force
  `{ String, } :: import(…)`, and called exempting patterns "option A again". Option A was a positional lint among expressions (after `=>`,
  after `:=`). Pattern versus expression is not that: it is the distinction under which `x` binds or reads, `.Some(x)` matches or
  constructs, and `_` discards. What §4 wanted to protect survives in the direction that matters: every record literal is also a valid
  pattern (`{ a, }`, `{ a, b }`, `{ a : x }`, `{}`); only the pattern side has one extra, shorter form.

## Rejected alternatives

- **The comma everywhere, binders included.** Consistent on paper, but it taxes the most common line in the tree for no information and
  contradicts both priors.
- **Type-directed `{ x }`** (a record when a record is expected, else a block). A coercion rule; the same shape as the empty-struct/unit
  unification deleted on 2026-10-18.
- **`{}` as the empty block.** It would leave the empty record value without a spelling and make `{}` differ between value and binder
  positions. The parenthesis parallel is exact as it stands: zero elements is the empty collection (`()`, `{}`), one element without a comma
  is not a collection (`(x)`, `{ x }`), one with a comma is (`(x,)`, `{ x, }`).
- **A one-release error window or a `--migrate` mode.** Not needed: the tree census is zero in std/src, the new spelling is already
  seed-valid, and the misuse that remains is caught by type (below).

## Grammar, exactly

```abnf
BraceExpr   ::= Record | Block                      ;; expression position
Record      ::= '{' '}'
              | '{' Pair '}'                        ;; one `label : value`
              | '{' Field ',' '}'                   ;; one field, comma required when it is a pun
              | '{' Field (',' Field)+ ','? '}'
Block       ::= '{' Expr '}'                        ;; yields Expr
              | '{' (Expr ';')+ Expr? '}'           ;; yields the last Expr, or unit after a trailing ';'
Field       ::= Pair | Identifier | '&' Identifier | '&mut' Identifier | '...' Expr
FieldList   ::= '{' (Binder (',' Binder)* ','?)? '}' ;; binder position; a ';' here is an error
Binder      ::= Identifier | 'mut' '(' Identifier ')' | Identifier ':' Pattern | '&' Identifier | '&mut' Identifier | '...'
```

Binder positions, complete: the left operand of `:=`, `::` and a destructuring `=`; a `match` arm's pattern and every sub-pattern (variant
payloads, tuple elements, a field's sub-pattern, the right side of `(x := p)`, the `p` of `(p && (g))`, or-alternatives); a `for` element
pattern; a closure's parameter list; the brace group heading a closure literal (`{…}(params) =>`). A `cond` arm's left side is an
expression. Mixing `,` and `;` stays an error.

**Mechanism (recommended, not binding).** The parser emits a one-element, separator-free group as a `begin` call that remembers it came
from braces. `desugar_if_calls`, which already walks every binder to strip `mut(…)` (`_strip_mut_binders`), rewrites such a node to
`_(x : x)` in binder positions, including the callee `ast_expr_is_capture_list_params` tests. Evaluator pattern, destructuring and
capture-list code therefore keeps seeing `_(…)` and does not change. An element that cannot be a binder there (`{ f(x) } := s`) is an
error naming the field-list rule.

## Diagnostics

- **E0007** no longer fires for a single element. It remains for a comma-separated group holding a non-field: "`{ a, f(x) }` is a record
  (its items are separated by commas) and `f(x)` is not a field; a block separates statements with `;`". Its "insert `;`" repair and the
  cli-case `fix-inserts-block-semicolon` are deleted. `yo explain E0007` and the zh-CN registry text are rewritten.
- **The footgun check inverts.** Delete `_is_punned_single_field`'s "is a one-field record, but i32 is expected" error. Add its mirror at
  the same site: a braces-written one-element block whose element is a bare name `x` (or `&x` / `&mut x`), meeting an expected type that is
  a struct, an anonymous record or a `Type.Struct` bound, reports "`{ x }` is a block that yields `x`; a one-field record is `{ x, }`",
  with a machine-applicable repair (insert `,` before `}`) that plain `yo fix` applies. This is permanent: it is the JavaScript-shorthand
  prior, not a transition aid.
- **`{}` where unit is expected** keeps its error; the help becomes "`{}` is the empty record; the unit value is `()`", and gains the
  `()` repair if it has none.
- **`yo fmt`** is token-based and needs no rule change. Add tests pinning that `{ x, }` keeps its comma (it is now semantic), that
  `{ x }` never gains one, and that `{x,}` still normalises to `{ x, }`. It does not strip a trailing comma in binders.
- **Tests and goldens in the flip PR:** `tests/algebraic_effects.test.yo` (5 × `{ yield }`), `tests/async/effect_bundle.test.yo` (`{ io }`),
  `tests/basic.test.yo:1059` (`return({ balance })`), `tests/parameter_modes.test.yo:303` (`{ &mut c }`),
  `tests/closure_capture_list.test.yo:199` (`{ &y }`), `tests/internal/parser.test.yo` (the `{ x }` shorthand test becomes two: block,
  and `{ x, }` record), `tests/sync/mutex.test.yo:79` (the warning comment goes); cli-cases `check-punned-one-field-record` (inverted and
  renamed), `check-struct-literal-vs-block` (re-recorded), `fix-inserts-block-semicolon` (deleted), plus the seven skills goldens.
- **Census gate.** Tier 1 of the flip PR runs a local, never-merged binary that rejects every expression-position one-element group, over
  `std src tests docs` and the programs embedded in test strings and workflow files, and requires zero hits before the flip commit. The
  README projects are checked the same way in v0.2.78's README stage (it already runs for `--migrate module-names`).

## Census (origin/develop `9e4e9956e`, `.yo` files)

| Shape | std | src | tests |
| --- | --- | --- | --- |
| Value-side `{ x }` record (real code) | 0 | 0 | ~10 |
| `{ Name } ::` (import / module destructuring) | 479 | 2,384 | 2,723 |
| `{ a } :=` | 0 | 7 | 5 |
| `{ a : b } ::` / `:=` (one pair) | 2 | 15 | 23 |
| `.V({ x })` | 13 | 75 | 28 |
| `.V({ a : b })` (one pair) | 0 | 891 | 4 |
| Capture list, one pun (`{ y }(`, `{ &y }(`) | 34 | 812 | 294 |
| Capture list, one pair | 13 | 49 | 423 |
| `{ ... }` glob | 6 | 65 | 16 |

Grep counts, exact for the first row (each hit read), approximate for the rest. Under the amended rule every row but the first is untouched.

## Release placement

- **v0.2.77 (now): only the tests-only respell**, `{ x }` → `{ x, }` at the listed sites. Valid under the seed and the tree today; a
  rider, never a cut gate. Not the flip: v0.2.77 is FORCED #4 with decision 49 S1 as its gate, P4 rewrites `closure_capture_list` in the same
  window, and a parser change in a forced seed is risk without benefit.
- **v0.2.78: the flip**, one Generation A compiler PR (parser, the desugar rewrite, the two diagnostics, tests, cli goldens, docs, skills).
  Order: after `deref` Generation B and the `--migrate unsized` sweep have merged or between them, never open across a sweep, and before
  the kebab rename, which is the window's last PR. It touches `src/parser.yo`, `src/expr.yo`, `src/evaluator/exprs/_expr.yo` and
  `src/diagnostics_registry.yo` and sweeps nothing in std or src, so a rebase over a regenerated sweep is mechanical.
- **v0.2.79 onward:** std and src may write `{ e }`. No sweep is prescribed: existing `{ e; … }` blocks and bare expressions stay. K7's
  docs sweep, already in v0.2.79, then writes the brace rule once.
- **Not forced.** It gates nothing and retires nothing. If it misses v0.2.78 it rides v0.2.79 before the `Token` retype, and the release
  count is unchanged. After VBD is the fallback of last resort only: K7 would then document a rule about to be replaced.

## Docs, skills, records (en-US and zh-CN together, in the flip PR)

- `.github/instructions/yo-syntax.instructions.md`: replace the opening "Curly braces" section with the three-line rule (record: empty,
  comma, or pair; block: otherwise; binders: always a field list, no comma) and delete the WRONG/CORRECT examples that no longer fail. The
  curly-shorthand and capture-list sections gain one sentence: "no trailing comma for one field".
- `.github/skills/yo-syntax/SKILL.md` line 34 and `syntax-cheatsheet.md` (the two brace sections, including "`yo fmt` is not a syntax
  gate for this"); `yo-core-patterns` cheatsheet if it shows a one-field record value. These move the seven skills goldens.
- `docs/en-US/GRAMMAR.md` and `docs/zh-CN/GRAMMAR.md`: the `CurlyBracketExpression` production and its comment become the grammar above;
  `CaptureEntry`'s `{ x }` comment stays. `DESIGN.md` (both languages): the brace paragraph. `ERROR_DIAGNOSTICS.md`: E0007.
- `AGENTS.md` "Design decisions": one line, "Braces: `{ e }` is a block, `{ x, }` the one-field record, binders never take the comma",
  pointing at a new `plans/reference/` record of this verdict. `plans/archive/LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX.md` §4 is a frozen record
  and is not rewritten; AGENTS.md's "Reading historical documents" gains the translation line ("record unless `;`" is the pre-v0.2.78 rule).
- `plans/handover/VBD_RELEASE_SCHEDULE.md`: the v0.2.77 rider and the v0.2.78 row entry, as a §5f decision.
