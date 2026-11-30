# VERDICTS-47 — a record value is `.{ … }`; `{ … }` in an expression is always a block; binders keep bare braces

**Binding, 2026-11-10.** Fable consult on "should the record literal always be `.{ … }`", judged on what is right for Yo with
compatibility, sweep size and scheduling explicitly not inputs (maintainer). Amends VERDICTS-46 / decision 38 / `plans/backlog/BRACE_BLOCKS.md`.
Read against origin/develop `f422cb0a7`: `plans/backlog/BRACE_BLOCKS.md`, VERDICTS-46, VERDICTS-44,
`plans/archive/LLM_FRIENDLY_TOOLCHAIN_AND_SYNTAX.md` §4 (where `.{ … }` was declined on 2026-09-16 as options B and B′),
`.github/instructions/yo-syntax.instructions.md` (curly rules, match destructuring forms, capture lists), `build.yo`, `src/init.yo`.
Probes: 5 programs in `/tmp/fable47/p/` (tmpfs, not durable) with the installed seed v0.2.76. Census: a brace-matching classifier
(`/tmp/fable47/s/census.py`, comments and strings blanked) over an archive of origin/develop. Nothing in the repository was edited, built or tested.
Placement: the coordinator relayed that this lands after the VBD campaign (after v0.2.79), with no v0.2.77 rider; this verdict therefore
states only what the work consists of.

## Verdict

**Hybrid: replace decision 38's rule 1 and rule 3, keep its rule 2.** This is option B′ of the 2026-09-16 record. Option B (the dot in
binders too) is rejected.

1. **A record value is `.{ … }`, always.** `.{ x : 1, y : 2 }`, `.{ x, y }` (puns), `.{ x }` (one field, no comma needed), `.{}` (empty
   record), `.{ &y }`, `.{ ...base, x : 1 }`. The fields inside are spelled exactly as today (`label : value`, pun, `...spread`). With an
   expected struct type it is that type's value, as `.Some(x)` is the expected enum's; with none it is an anonymous record.
2. **A bare `{ … }` in expression position is always a block.** `{ e }` yields `e`, `{ s; e }` yields `e`, `{ s; }` yields unit, and
   **`{}` is the empty block, which yields unit**. A comma or a `label : value` pair directly inside a bare expression brace is an error
   whose repair is the dot.
3. **Binder position is unchanged from decision 38 rule 2: bare braces, a field list, no dot, no comma for one element.**
   `{ a } := s`, `{ a : alias } = s`, `{ String } :: import("std/string")`, `{ ... } :: import("m")`, `match(p, { x, y } => …)`,
   `.V({ x })`, `.V({ a, b : c })`, `.V({})`, and the capture list `{ y }(p) => …`, `{ &y, k : v }() => …`, `{}() => …`. A dot there is an
   error whose repair removes it.
4. **`(a, b)` stays the only tuple spelling.** `.{ 1, 2 }` is an error naming `(1, 2)`; Zig's tuple reading is not adopted.
5. **`Point(x : 1, y : 2)` stays the constructor of a named struct** and the form docs teach for one. `.{ … }` is for anonymous records
   and for slots whose type the context supplies (options records, effect records, a typed element slot).

The whole rule in one line, for the cheatsheet: **`.{ … }` builds a record; `{ names }` on a binding side picks fields; every other
`{ … }` is a block.**

## Why, ranked

1. **The value side is where the ambiguity lives, and there a record literal is rare while a block is everywhere.** Census (below):
   52,527 blocks, about 190 record values, about 11,900 binder groups. Decision 38 makes every expression brace content-classified (scan
   for `,` / `;` / a lone pair) to keep 190 sites unmarked, and pays for it with three exceptions a model has to remember: the one-field
   record `{ x, }`, `{}` being a record that is rejected where every other language's `{}` is accepted, and `{ k : v }` being a record
   without a comma. Under the dot there is no exception: the first token decides, for the parser and for the reader.
2. **Every mistake becomes a guaranteed, machine-repairable parse error; none is left to the type checker.** Under decision 38 a model's
   JavaScript-shorthand `{ io }` or `y := { x }` is a legal block, caught only if an expected type happens to disagree, and silent when
   nothing constrains it. Under the dot, `{ a, b }` and `{ k : v }` cannot be a block (comma, pair), so the parser reports them with the
   one-character fix; `.{ a } := s` cannot be a binder, same. The only type-dependent case left is `{ x }` meeting a struct expectation,
   and its help is the same one character.
3. **`{}` gets its universal meaning.** `v => {}`, `if(c, {})`, `1 => {}` are what models write for "do nothing"; today and under
   decision 38 each is an error whose help says "`{}` is the empty record; the unit value is `()`". The empty record keeps a spelling
   (`.{}`), which was my stated reason in VERDICTS-46 for rejecting `{}`-as-block; that reason is gone.
4. **It is the rule Yo already has for the other context-typed literal.** A leading dot means "the type comes from the expected type":
   `.None`, `.Some(x)`. A brace literal already behaves that way (probe `a.yo`: `(p : Point) = { x : i32(1), y : i32(2) }` and
   `take({ name : "a", level : i32(2) })` compile and run); the dot names what is happening.
5. **The position rule is not a new cost.** On 2026-09-16 B′ was declined because it "reintroduces a position rule". Decision 38 already
   adopted that rule (binder vs expression), with Rust and JavaScript as precedent. Given the split, B′ is strictly simpler than 38 on the
   expression side and identical on the binder side.
6. **"A record literal is a valid pattern" is not a property Yo has to lose.** It already fails for the commonest brace pattern: probe
   `d.yo`, `(e : E) = .V({ a : i32(1), b : i32(2) })` is E0601 (the braces build a record for field `a`), while `.V({ a, b })` is the
   preferred pattern; the pattern braces are a label shorthand for the variant's own fields, not a record. A capture list holds `&y` /
   `&mut z` puns and is a binder (VERDICTS-44). Decision 38 itself breaks the symmetry for one field (`{ x, }` vs `{ x }`). Naming the
   two things differently (`.{` builds, `{` picks) is more honest than a near-symmetry with holes.
7. **Model priors, weighed both ways.** Against: JavaScript's `{ a : 1, b }` is a strong prior, and the first `build.yo` a model writes
   will hit it. For: Yo's named construction is `Point(x : 1)` (about 6,000 labelled-call sites, regex estimate) so the brace record is
   not how models build most values; the place they do write one, `build.executable(.{ name : "app", root : "./src/main.yo" })`, is
   Zig's `b.addExecutable(.{ … })` shape; and a prior that produces a deterministic error with a `yo fix` repair costs one round trip,
   while a prior that produces a silently different value (38's `{ x }`) costs a debugging session. Yo already asks models to unlearn
   precedence, `cond(…)` and `(fn(…) -> T)(…)`; what it owes them is one spelling per meaning.

**Why not the dot in binders (option B).** `.{ String } :: import(…)` on 8,416 lines, `.V(.{ x })` with a double dot, `.{ y }() => …`.
In a binder nothing needs disambiguating (no block can occur), the dot would not mean "type from context" in any way the reader uses,
and it fights the `import { a }` / `const { a } =` / `let S { a } =` prior at the densest lines in the tree. A marker that distinguishes
nothing is the same defect as decision 38's rejected "comma everywhere".

**Why not keep decision 38.** It is a sound rule and better than the status quo; it is not the best one. Its remaining costs (three
exceptions, content scan, type-dependent detection, `{}` rejected) are all on the expression side and all removed by one character on
about 190 sites.

## Every curly position

| Position | Decision 38 | This verdict |
| --- | --- | --- |
| Value, record with 2+ fields | `{ a, b }`, `{ a : 1, b }` | **`.{ a, b }`**, **`.{ a : 1, b }`** |
| Value, one pair | `{ k : v }` | **`.{ k : v }`** |
| Value, one punned field | `{ x, }` | **`.{ x }`** (`.{ x, }` legal, never required) |
| Value, borrow pun as a record entry | `{ &y, }` | **`.{ &y }`** |
| Value, empty record | `{}` | **`.{}`** |
| Value, `{}` | empty record; error where unit is expected | **empty block, yields unit** |
| Value, `{ e }` | block yielding `e` | same |
| Value, `{ s; e }` / `{ s; }` | block | same |
| Value, bare brace with a comma or a pair | record | **error E0007, repair: insert `.`** |
| Record argument (effect/implicit records) | `io.await(fut, { io, exn })`, `f(a, { yield, })` | **`io.await(fut, .{ io, exn })`**, **`f(a, .{ yield })`** |
| Build options | `build.executable({ name : "n", root : "r" })` | **`build.executable(.{ name : "n", root : "r" })`** |
| Module-level record constant | `Platform :: { Linux : "linux", … }` | **`Platform :: .{ Linux : "linux", … }`** |
| Record nested in a record | `{ inner : { x : 1 } }` | **`.{ inner : .{ x : 1 } }`** (each is a value) |
| Named struct | `Point(x : 1, y : 2)` | same |
| Tuple | `(a, b)`, `(x,)` | same |
| `:=` / `=` destructuring | `{ a } := s`, `{ a : x, mut(b) } := s` | same |
| `::` module destructuring, import, glob | `{ A } :: M`, `{ A } :: import("m")`, `{ ... } :: import("m")` | same |
| `match` struct pattern and sub-patterns | `match(p, { x : 0, y } => …)` | same |
| Variant curly shorthand | `.V({ x })`, `.V({ a, b : c })`, `.V({})` | same |
| Closure capture list | `{ y }() => …`, `{ &y, k : v }(x) => …`, `{}() => …` | same (a binder; VERDICTS-44 stands) |
| Bodies | `(fn(…) -> T)({ … })`, `=> { … }`, `test("n", { … })` | same; `{}` is now a valid empty body |
| `${x}` in a template string, `asm` `{name}` placeholders | not brace groups | same |

Binder positions are decision 38's list, unchanged: the left operand of `:=`, `::` and a destructuring `=`; a `match` arm's pattern and
every sub-pattern; a `for` element pattern; a closure's parameter list; the brace group heading a closure literal. A `cond` arm's left
side is an expression.

## Grammar

```abnf
Record      ::= '.{' (Field (',' Field)* ','?)? '}'  ;; expression position only; '.' and '{' adjacent
Field       ::= Identifier ':' Expr | Identifier | '&' Identifier | '&mut' Identifier | '...' Expr
Block       ::= '{' '}'                              ;; unit
              | '{' Expr '}'                         ;; yields Expr
              | '{' (Expr ';')+ Expr? '}'            ;; yields the last Expr, or unit after a trailing ';'
FieldList   ::= '{' (Binder (',' Binder)* ','?)? '}' ;; binder position only
Binder      ::= Identifier | 'mut' '(' Identifier ')' | Identifier ':' Pattern | '&' Identifier | '&mut' Identifier | '...'
```

- **Lexing.** No new token is required: the seed already parses `.{ … }` as the prefix dot applied to a brace group (probe `b.yo`:
  "Expected identifier for enum variant access, got: `_(x : x, y : i32(2))`"). The parser's prefix-dot arm takes a `{` operand as a
  record. Yo has no juxtaposition application, so `.{` can only start an operand; `x.{ … }` after an operand stays an error (reserved),
  and does not collide with `x.*`, `x.(e)` or `x.name`. `yo fmt` writes `.{ a, b }` and `.{}`, with no space after the dot.
- **Mechanism (recommended, not binding).** As in VERDICTS-46: the parser builds a bare brace group as one node that records its
  separator (none, `,`, `;`); `desugar_if_calls` rewrites it to `_(…)` in binder positions, so pattern, destructuring and capture-list
  evaluation is unchanged. In expression position a `,`-separated group or a lone pair is E0007; everything else is `begin`. `.{ … }`
  goes straight to `_(…)` (`BK_ANON_STRUCT`). `_is_punned_single_field` and the `{}`-vs-unit check are deleted.

## Diagnostics

| A model writes | It is told | Repair |
| --- | --- | --- |
| `{ a, b }`, `{ k : v }`, `{ a : 1, b }` as a value | E0007: "`{ … }` is a block, and a block separates statements with `;`. A record literal is written `.{ a, b }`" | insert `.`; plain `yo fix` applies it |
| `{ x }` where a struct / anonymous record / `Type.Struct` is expected | E0601 plus "`{ x }` is a block that yields `x`; the one-field record is `.{ x }`" | insert `.`; plain `yo fix` |
| `{ a; b, c }` | E0007: mixing `,` and `;` | none |
| `.{ a } := s`, `.{ A } :: import(…)`, `.V(.{ x })`, `.{ y }() => …`, a `.{ … }` pattern | "a field list on the binding side is written without the dot: `{ a }`. `.{ … }` builds a record value" | delete `.`; plain `yo fix` |
| `.{ .x = 1 }` (Zig) or `.{ x = 1 }` | "a record field is `x : 1`" | rewrite when every field has that shape |
| `.{ 1, 2 }`, `.{ f(x) }` | "a record's fields are named; a tuple is `(1, 2)`" | none |
| `.{ a; b }` | "`.{ … }` is a record; a block has no dot" | delete `.` |
| `{}` where a record is expected | E0601 plus "`{}` is the empty block (unit); the empty record is `.{}`" | insert `.` |

Deleted: the "`{}` is the empty record; the unit value is `()`" error, the one-field-record note and its mirror from decision 38, E0007's
"insert `;`" repair and the cli-case `fix-inserts-block-semicolon`. `yo explain E0007` (en + zh-CN) is rewritten around the table above.

## Census (origin/develop `f422cb0a7`, `.yo` files, every brace group including multi-line ones)

| Kind | std | src | tests | total |
| --- | --- | --- | --- | --- |
| Block (contains `;`) | 4,375 | 28,507 | 19,645 | 52,527 |
| Import / module destructure `{…} ::` | 571 | 4,252 | 3,593 | 8,416 |
| Capture list `{…}(…) =>` | 124 | 977 | 876 | 1,977 |
| Pattern (`.V({…})`, struct pattern) | 25 | 1,331 | 61 | 1,417 |
| `:=` / `=` destructure | 0 | 0 | 28 | 28 |
| **Record value** (2+ fields / one pair / one pun) | 9 | 14 | 169 | **192** |
| `{}` as a value | 0 | 0 | 6 | 6 |

Of the 169 test-side record values, 124 are `build.*({ … })` option records in cli-case fixtures. Docs, skills and instruction files hold
about 60 more (39 lines with a `build.x({` call, the `{ io, exn }` / `{ io, raise }` effect-record arguments, a handful of others).
`build.yo` has 2, the `yo init` template in `src/init.yo` has 1. Labelled named construction (`Name(label : …)`, regex estimate that
also counts labelled variant and call arguments): 819 std, 1,539 src, 3,689 tests. The classifier is approximate at the pattern/value
boundary (it calls a group a pattern when the enclosing `.V(` … `)` is followed by `=>` or `&&`); the order of magnitude is not in doubt.

What models write, reasoned from the repo's own teaching material: the skills and docs show records almost only in three shapes, the
build options record, the effect-record argument and the import line. The first two are values and take the dot; the third is a binder and
does not change. Decision 38's one-field comma would have landed on the effect-record argument (`{ yield, }`, `{ io, }`), the feature the
docs showcase.

## What the work consists of (after the VBD campaign; no release placement decided here)

Two PRs separated by one seed bump, because std, src and the repository's `build.yo` are compiled by the seed.

1. **Generation A (compiler only).** The parser accepts `.{ … }` as a record value beside today's bare form; `yo fmt` lays it out;
   `yo fix <path> --migrate record-literal` rewrites every expression-position brace group that parses as a record today (including the
   punned `{ x }` and the value `{}`) to `.{ … }`, and touches no binder. Tests: parser cases for each row of the position table, a
   cli-case for the migration with an `expected_tree`. Nothing else changes meaning in this PR.
2. **Generation B (after `SEED_VERSION` carries 1).** One PR: run the migration over `std src tests docs build.yo`, the `yo init`
   template, the skills and instruction files and the programs embedded in test strings and workflow files; then flip: a bare expression
   brace is a block, `{}` is the unit block, the diagnostics table above, the deletions. Re-record the goldens
   (`check-punned-one-field-record` and `check-struct-literal-vs-block` rewritten, `fix-inserts-block-semicolon` deleted, the seven skills
   goldens, the `init*` ones). Tier 1 includes a census with the tree binary: zero expression-position record-shaped bare groups before
   the flip commit. The README projects run the same migration in the release's README stage.
3. **Docs (in PR 2, en-US and zh-CN together).** `plans/backlog/BRACE_BLOCKS.md` rewritten to this rule and moved to `plans/reference/`
   when it lands; schedule §5f decision 38 amended; `yo-syntax.instructions.md` opening section becomes the one-line rule plus the table;
   `yo-syntax` skill and cheatsheet; `GRAMMAR.md`, `DESIGN.md`, `ERROR_DIAGNOSTICS.md`; `BUILD_SYSTEM` docs; `AGENTS.md` gets a "Design
   decisions" line and a "Reading historical documents" line ("a bare `{ a, b }` value is the pre-flip spelling of `.{ a, b }`; `{}` was
   the empty record").

## Consequences for the schedule (facts)

- Decision 38's v0.2.77 tests-only rider (`{ x }` → `{ x, }`) is dropped; `{ x, }` is never taught.
- Decision 38's v0.2.78 flip PR is dropped. Until Generation B lands the tree keeps today's rule ("record unless `;`"), so the warnings in
  the syntax instructions and E0007's current text stay until then.
- The post-VBD work is two PRs across one seed release, about 190 `.yo` record sites plus about 60 doc sites, one migration mode, and no
  change to any import, pattern, destructuring or capture list.
- `plans/backlog/BRACE_BLOCKS.md` as merged describes a rule that will not ship; it should be rewritten or marked superseded by this
  verdict when the coordinator next touches plans.

## On reversing VERDICTS-46

VERDICTS-46 answered "is the maintainer's `{ x }`-is-a-block proposal right, and what about binders". Its two durable results stand:
`{ e }` is a block, and binders are field lists that never change. What it did not weigh was the dot for values, and it did not have the
census showing that record values are about 0.4% of expression braces. Its rejection of "`{}` as the empty block" rested on the empty
record needing a spelling, which `.{}` supplies.
