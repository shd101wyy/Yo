# VERDICTS-88 — a variant pattern has parentheses exactly when the variant has fields; `.V(..)` ignores the whole payload; the bare `.V` on a payload variant, `.V()` and `.V({})` become errors with repairs; the 2,963-arm sweep is not applied (Fable 5.2, 2026-11-26)

Status: the verdict as delivered. Options weighed: A (bare `.V`), B (`.V(..)`), C (both), D (`.V(_)` for any arity), E (`.V({})`).
Fact base: the main checkout at `a471c290c` and `origin/develop` `bc706b0a3`, read only; the lane branch `origin/wip/v0281-bare-variant` at `daa93dd31`, read only. Probes in `~/Workspace/Yo-wt/v0273/probe-variant/v88/` (`run.sh`, `census.py`), checked with the released v0.2.80 `yo` (`yo check` only; nothing was compiled or run, so runtime behaviour below is quoted from the docs, not observed). Nothing in a repository was edited and no issue was filed.

## 1. Headline

- **Adopt B, narrowed: `.V(..)` is the one spelling for "this variant, whatever its payload".** A variant declared with fields is always matched with parentheses, a variant declared without fields never is. Confidence 0.8 over A, 0.85 over D, 0.75 over E, 0.9 over C.
- **The bare form is sound but hides two things.** `.V` on a payload variant is unambiguous, exhaustiveness-correct and drop-correct today. What it costs is that a reader cannot see that data is discarded, and that an arm written against a unit variant keeps compiling when the variant gains a payload (§3).
- **Develop already follows B.** Of about 3,000 payload-ignoring patterns in `src/`, `std/` and `tests/`, about 24 are bare and none of those is in `src/`. The sweep to the bare form would rewrite 2,963 arms into a spelling almost nobody wrote; B rewrites a few dozen.
- **The lane drops its sweep commits and flips one branch.** Its `..` machinery, issue docs and script stay. With no 383-file sweep, its conflict surface with Deref F1/F2 and V87-A disappears.
- **One ordering constraint: the v0.2.80 seed does not accept `.V(..)`.** `src/` and `std/` use the exact form `.V(_, _)` until `SEED_VERSION` carries the change (§7).

## 2. Measured

| Probe | Written | Result (v0.2.80) |
| --- | --- | --- |
| `p3`, `p7`, `p14` | `.Circle`, `.Rect`, `.Some` as arms on payload variants; nested `.Some(.Some)`; `(w := .Rect)`; `(.Rect, 0)` in a tuple | all accepted |
| `p5` | `.Circle`, `.Empty` arms, `.Rect` missing | E0607 "Missing case: .Rect(_, _)": the witness uses the exact form even beside bare arms |
| `p1` | `(s : Shape) = .Rect;` | E0601 "Expected: Shape, Given: Type": in expression position `.Rect` is not a `Shape` value |
| `p11` | arms `Shape.Empty` and `Shape.Rect` | `Shape.Rect` is E0609 "cannot match a value of type Shape (no `==` between them)", while `.Rect` is accepted |
| `p8` | `Timeout(pending : Fd)` with `Fd : Drop`, owned scrutinee, arm `.Timeout => i32(-1)` | accepted; per `PATTERN_MATCHING.md` the unbound payload is dropped when the arm is entered |
| `p9`, `p9b` | `(.A \| .B)` and `(.A(_) \| .B(_))`, payloads with a drop, owned scrutinee | the same uncoded error; the bare one reads "leaves a part with a drop unbound (`.A`)", naming a part the arm does not show |
| `p4`, `p10` | `.Empty()` on a unit variant; `.Rect()` and `.Circle({})` on payload variants | all accepted |
| `p13` | `.Empty(_)` | uncoded "Variant "Empty" has no fields, but destructuring parameters were provided" |
| `e6`, `e7` | `.Rect(_)` on two fields; `.Pair(_, _)` on one tuple-typed field | uncoded "Variant "Rect" expects 2 parameters, got 1"; "expects 1 parameters, got 2". `.Pair(_)` and `.Pair((0, _))` are accepted |
| `e1`, `e2` | `.Tick({})` on a `unit` field, `.N({})`, `.P({})` on a struct field, `.T({})` on a tuple field; `{} =>` on a struct; `.P({}, 0)` | all accepted: in pattern position `{}` is a field list naming no fields |
| `e3`, `e4` | `{} =>` on a `unit` and on an `i32` scrutinee | "Pattern _() needs a struct value to match against, but this position has type unit": never read as the unit value |
| `e5` | `.Tick(())` on a `unit` field | "Pattern () needs a tuple to match against, but this position has type unit" |
| `f1` | `.Circle( .. )` and `.Rect(..)` | `yo fmt` writes `.Circle(..)`. `yo check`: `.Rect(..)` is "Variant "Rect" expects 2 parameters, got 1"; `.Circle(..)` on one field passes (it binds a variable named `..`) |
| `p6`, `p12`, `p12b` | `f := (..);` `(..5)` and `(5..)` as patterns | `(..)` is an expression today (the range operator as an atom); `(..5)` is E0008 and `(5..)` is E0001: Yo has no open-ended range |

Text census, no type information. The wildcard rows are a `grep` over `src/`, `std/`, `tests/`, `docs/` and `pack/`; the bare rows are `census.py` over `src/`, `std/` and `tests/` without `tests/cli-cases`:

| What | Count |
| --- | --- |
| all-wildcard patterns `.V(_)` | 1,599 (of which `.Some(_)` 627, `.Ok(_)` 250, `.Err(_)` 345) |
| all-wildcard patterns with two or more `_` | 1,380: `src` 1,299, `tests` 55, `std` 13, `docs` 12. `.Atom(_, _)` 896, `.FnCall(_, _, _, _, _)` 133, `.EnumT(` ten `_` `)` 15. The brief's "about 87" is wrong |
| bare arms whose name is a payload variant in every enum that declares it | 24 real match arms: `std` 7, `tests` 17, `src` 0. Another 43 lines are `derive(Error)` message tables, which are not match arms |
| bare arms whose name is a unit variant in one enum and a payload variant in another | 264 (`src` 55, `std` 50, `tests` 159); the ones sampled (`.Other`, `.Done`, `.Return`, `.Error`) are unit variants |
| bare `.Some` / `.Ok` / `.Err` arms | 1 (`tests/async-await.test.yo:5285`) |
| `.V({})` | 3 arms in two test files that test the form itself; `.V()` 0 |
| partial field forms (for sub-question Q1) | about 1,465 curly `.V({ a … })` and 934 labeled `.V(a : …)` |

Read from the source:

- **How `..` lexes.** The dot family (`.`, `..`, `..=`, `...`) has its own branch in `tokenize` (`src/lexer.yo:168`); `..` is one `Operator` token. A range is the infix call `(lo .. hi)`. A lone `..` between `(`, `,` and `)` parses as an operator atom, so `.V(..)` needs no parser or formatter change.
- **Derive rules do not emit a bare payload arm.** `__derive_eq`, `__derive_clone`, `__derive_hash`, `__derive_ord` (`std/prelude.yo`), the structural `ToString`/`Debug` body and `__derive_error_head` (`std/error.yo:78`) all branch on `v.fields.len() == 0` and bind every field otherwise.
- **`derive(Error)` uses the bare key with the opposite meaning.** In `.Io => err.to_string()` (`std/net/errors.yo:116`) the generated arm binds every field under its own name, here `err`.
- **Today's five spellings of one meaning:** `.Rect`, `.Rect()`, `.Rect({})`, `.Rect(_, _)` and `.Rect(w : _)` all match any `Rect`.

## 3. Does the bare `.SomeVariant` cause problems?

It causes no wrong answer. The leading dot marks a variant, so the binding ambiguity that Rust's rule guards against does not exist in Yo; exhaustiveness counts the arm; an owned payload is dropped exactly as under `.V(_)`. Swift and Zig, the two other leading-dot languages, both allow it. The problems are these:

1. **The arm does not show that a payload exists or is discarded.** `.Err => u8(0)` (the lane's rewrite of the pack's example) reads like a unit variant; `.Err(_)` and `.Err(..)` show an error value being thrown away. On an owned scrutinee that value may run a `Drop` (`p8`), and the or-pattern error already has to name a part the bare arm does not display (`p9`).
2. **A unit variant that gains a payload keeps compiling.** An arm written `.Timeout => retry()` never decided to ignore data. When `Timeout` gains a field, every constructor site breaks (`p1`), but the arms silently match and drop the new payload. Under B those arms are errors. An arm written `.Timeout(..)` did decide, so it rightly survives a second field.
3. **The pattern has no expression twin.** `.Empty` is a value and its pattern matches that value; `.Rect(a, b)` constructs and its pattern destructures. A bare `.Rect` is a `Type` in an expression (`p1`) and "any `Rect`" in a pattern, and the qualified `Shape.Rect` is rejected as a pattern while `.Rect` is accepted (`p11`).
4. **The same text means the opposite in `derive(Error)`.** There a bare `.V =>` binds every field.
5. **It is the fifth spelling of one meaning, and the one nobody chose.** Authors, most of them models, wrote the wildcard form about 2,980 times and the bare form about 24 times (§2).

## 4. Why each other option loses

| Option | What it gets right | Why it loses |
| --- | --- | --- |
| A, bare `.V` | shortest; unambiguous; needs no new form; seed-compatible | the five points of §3. It also needs follow-up B does not: the witness text (`.Rect(_, _)`) would contradict the documented "never write `.Rect(_, _)`", and `.V(_, _)` stays legal, so the tree drifts back to what writers produce by habit |
| C, both | no migration | two spellings for one meaning, and it keeps every problem of A |
| D, `.V(_)` for any arity | keeps the parentheses; no new token; 1,599 arms already read that way | `_` is exactly one position everywhere else (`.V(_, x)`, `(_, 1)`), so D makes arity depend on whether a sub-pattern is literally `_`: replacing `_` by a binding in `.Rect(_)` would turn a valid arm into an arity error. It silently weakens 1,599 existing arms, which today break when their variant gains a field. A reader can no longer tell "one field" from "all fields" |
| E, `.V({})` | already legal and seed-compatible; a regular case of the partial field list (`e1`) | `{}` is the unit block on the other side of the same `=>`, and Rust rejects `V {}` on a variant that has fields, so a Rust reader takes it for "no fields"; it leans on the curly form's known trap (labels inside `.V({ … })` are read against the variant, not the field); six characters inside `Rc(.FnCall({}))`; and in about 3,000 opportunities nobody used it outside the tests that test it |
| exact only (`.V(_, _)`, no whole-payload form) | most explicit | `.EnumT(` ten `_` `)`; a field added to `AstExprNode.FnCall` would touch 133 arms that only test the tag |

D's four questions, answered directly:

- **`_` meaning one field in `.V(_, x)` and all fields in `.V(_)`:** yes, and that is the reason it loses.
- **A one-field variant whose field is a tuple:** no semantic clash (`.Pair(_)` matches under both readings, `.Pair((_, _))` destructures the tuple, `.Pair(_, _)` is an arity error, `e7`), but the reader's question "one field or many?" has no answer under D.
- **Does D avoid the `..`/range question?** Yes, but the question is benign (§6), and the compiler must handle `..` in patterns anyway: today it binds a variable named `..`.
- **How would a reader tell D from a one-field match?** They could not. Under B `.V(_)` says "exactly one field" and `.V(..)` says "whatever the payload".

## 5. The rule, as the docs would state it

> A variant pattern mirrors the variant's declaration. A variant declared without fields is matched by its name alone: `.Empty`. A variant declared with fields is matched with parentheses:
>
> | Form | Meaning |
> | --- | --- |
> | `.Rect(p, q)` | one sub-pattern per field, in declaration order |
> | `.Rect(w : p)`, `.Rect({ w, h : p })` | names the fields it needs; the others match anything |
> | `.Rect(..)` | matches the variant whatever its payload and binds nothing |
>
> `..` is written alone in the parentheses. `.Rect(_, _)` also matches every `Rect`, and unlike `.Rect(..)` it stops compiling when `Rect` gains a field. A bare `.Rect` on a variant with fields, parentheses on a variant without fields, and an empty list (`.Rect()`, `.Rect({})`) are errors (E0625) that `yo fix` repairs. On an owned scrutinee the payload that `..` or `_` leaves unbound is dropped when the arm is entered.

A missing case keeps today's exact witness (`Missing case: .Rect(_, _)`): it is legal under this rule and can be pasted.

## 6. Diagnostics and `yo fix`

A new code, E0625 "variant pattern does not match the variant's shape" (E0625 is free on develop and on the lane; take the next free code if it is claimed first), with `yo explain` text in en and zh-CN.

| Written | Variant | Message | Help | Repair |
| --- | --- | --- | --- | --- |
| `.Rect` | has fields | variant `Rect` has fields (`w`, `h`); its pattern takes parentheses | write `.Rect(..)` to match it whatever its payload, or bind the fields: `.Rect(w, h)` | insert `(..)` after the name |
| `.Rect()`, `.Rect({})` | has fields | an empty list names none of `Rect`'s fields | write `.Rect(..)` | replace the group with `(..)` |
| `.Rect(_)`, `.Rect(a)`, `.Pair(_, _)` | wrong count | variant `Rect` has 2 fields (`w`, `h`); the pattern has 1 sub-pattern | write one sub-pattern per field, name the fields you need (`.Rect(w : p)`), or write `.Rect(..)` to ignore the payload | none: more than one edit fits |
| `.Empty(..)`, `.Empty()`, `.Empty({})`, `.Empty(_)` | no fields | variant `Empty` has no fields | write `.Empty` | delete the parenthesized group |
| `.Empty(x)` | no fields | the same | the same | none: the body may use `x` |

The count and no-fields rows are today's two uncoded errors given the code. E0609 keeps every other `..`, with the lane's repairs unchanged: beside positional sub-patterns (`.Rect(a, ..)`, `(a, ..)`: one `_` per skipped element), beside labels or in a struct pattern (delete it), and alone as a whole pattern (write `_`). Its headline changes from "Yo has no rest pattern" to "`..` stands for a variant's whole payload and is written alone, as `.V(..)`".

**`..` and ranges do not conflict.** A range always has two operands, `(lo .. hi)`; the rest marker is a `..` with none. Yo has no open-ended range (`p12`), and if it gains one (`(5..)`, `(..5)`) that form has one operand, as in Rust, where both coexist. `yo fmt` already prints `.V(..)` (`f1`). In expression position `(..)` stays the range operator as an atom (`p6`); only a variant's parentheses in pattern position read it as the rest marker.

## 7. Effect on the lane `v81-bare-variant`

| | What |
| --- | --- |
| Keeps | the rest helpers in `pattern-compile.yo` (`_is_rest_atom`, `_first_rest`, `_rest_parens_span`, `_rest_with_comma_span`, `_reject_positional_rest`, `_throw_rest_pattern`); the E0609 paths outside the lone-`(..)` variant case; both issue docs; the sweep script; the cli-case `a-rest-pattern-is-e0609` |
| Flips | the variant-site branch: `.V(..)` compiles to what the bare form compiles to today (a variant test with every field a wildcard), and a bare name on a variant with fields throws E0625. `_rest_parens_span` now serves the `.Empty(..)` deletion repair |
| Drops | the sweep commits `0430a6fa0` and `daa93dd31` (2,963 arms, 383 files) and the docs edits that rewrote `.Err(_)` to `.Err`. The cli-case `fix-writes-a-bare-variant-for-a-rest-pattern` becomes its mirror, `yo fix` writing `.V(..)` for a bare payload variant |
| Re-does | the rule text in `docs/en-US` and `docs/zh-CN` `PATTERN_MATCHING.md`, the pack and `yo-syntax.instructions.md` (§5); a dated amendment to `plans/reference/MATCH_PATTERN_MATCHING.md` §4.1 item 4 and §4.5, which record the bare form and `.V({})` as kept; `tests/match-bind-nothing.test.yo` (the bare and `({})` cases become `comptime_expect_error`, `(..)` gets the positive cases) and `tests/basic.test.yo:1443`; the cli goldens; the wording of the open S3 (its fix direction says "Yo has no rest pattern"); gates A to C |

**Order across the seed.** The v0.2.80 seed rejects `.Rect(..)` and reads `.Circle(..)` as a binding named `..` (`f1`), so:

1. **This PR (v0.2.81):** the compiler change, E0625, docs, tests. The bare payload arms in `std/` (7 by text: five in `std/encoding/utf8.yo`, two in `std/encoding/error.yo`) and any in `src/` are written in the exact form `.V(_)` / `.V(_, _)`, which the seed accepts. The stage-1 binary's own E0625 over `./src`, `./std` and `./tests` gives the exact list; the text census cannot (264 arms have names that are unit in one enum and payload in another). Test files that a seed-run CI step executes take the exact form too; docs, the pack and the other tests may use `(..)`.
2. **After `SEED_VERSION` is v0.2.81:** run the script with `--to rest` on patterns with two or more wildcards only (1,380 patterns, 1,299 in `src/`), as a separate style commit. `.V(_)` is left alone: it is no longer than `.V(..)`, it is exact, and about 1,220 of the 1,599 are `Option`/`Result` arms whose arity never changes. Confidence 0.6; skipping this step breaks nothing.

## 8. Open sub-questions, each with the default this verdict takes

1. **Should the partial field forms require `..` too (`.Rect(w : w, ..)`, Rust's struct rule)?** Default: no change here. They show the parentheses and name what they read, and requiring `..` would touch about 2,400 patterns and needs the curly group to parse `..` (the open S3). B is compatible with deciding yes later; A and E are not.
2. **`..` beside positional sub-patterns, in tuples and in destructuring binders (`.V(a, ..)`, `(a, ..)`, `(x, ..) := t`).** Default: rejected with the lane's E0609 repairs. Accepting them later is purely additive, and would turn the open S3's fix from "reject" into "accept".
3. **`derive(Error)`'s table key.** A bare `.V => message` on a payload variant binds every field. Default: unchanged, since it is a keyed table and not a match; revisit when keyed lookup replaces declaration order.
4. **E0625 or one more message under E0609.** Default: E0625, so the migration's `yo fix` diff comes from one code and `yo explain` can show the three forms.

## 9. Side findings (not filed: this consultation was read-only)

- `{}` as a pattern at a non-struct position prints the desugared spelling: "Pattern _() needs a struct value" (`e3`, `e4`), uncoded.
- A `unit` position cannot be matched by `()`: "Pattern () needs a tuple to match against, but this position has type unit" (`e5`), uncoded.
- `.Empty()` and `.Rect()` are accepted today (`p4`, `p10`); §6 covers both.
- The lane brief's "about 87 arms with 2+ `_`" is 1,380 (§2).
