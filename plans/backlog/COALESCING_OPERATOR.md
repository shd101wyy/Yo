# `??`: the value of an `Option`, or else

**Status: C-1 (the operator, §9) adopted and built 2026-12-24 for v0.2.94; C-2 (the rewrite and the deletions,
D8) is proposed.** Written by the design adviser (Fable 5.2) for the maintainer's
question "Can we make Yo support ?? operator like in Blood?". **Recommendation: adopt, for `Option` only**, in
two steps (§9). Where C-1 differs from the text below: §13.

## 1. The answer

Yes. `a ?? b` is the payload of `a` when `a` is `.Some`, and otherwise the value of `b`, which is evaluated only
then and may leave the function instead of giving a value.

```yo ignore
port := (config.port ?? u16(8080));
node := (nodes.get(id) ?? return(.Err(GraphError.NoSuchNode(id))));
item := (queue.pop() ?? break);
```

- The left side is an `Option(T)`, and nothing else: a `Result` is refused, because `??` would drop its error
  without a word (D2).
- The result is a `T`, exactly the payload's type. Nothing is copied, cloned or dereferenced (D3).
- It is a reserved operator, lazy on the right like `&&` and `||`, with no overload (D7).
- It has no precedence and no associativity of its own (D4, D9).
- The evaluator lowers it to the `match` it stands for, the way `try` is lowered, so the borrow rules, the drop
  schedule, the async analyses, YIR and the C emitter get nothing new (D5).
- It replaces `Option.unwrap_or`, `Option.unwrap_or_else`, `Option.comptime_unwrap_or` and `Result.unwrap_or`,
  which are deleted, and the two-arm `match` whose `.Some` arm is its own binding, which `yo fix` rewrites and a
  warning then names (D8).

## 2. What is written today

Counts by the coordinator on 2026-12-24, by regular expression over the tree, so approximate:

| Shape | `src` | `std` | `tests` |
| --- | --- | --- | --- |
| `match(x, .Some(v) => v, .None => d)`, `d` a value | 4,113 | 98 | 387 |
| the same with `d` a `return`, `break`, `continue` or `panic` | 494 | 15 | 39 |
| `match(r, .Ok(v) => v, .Err(_) => d)` | 32 | 55 | 110 |
| a line with `.unwrap_or(` | 131 in `src` and `std` together (my count) | | |

Two facts follow, and neither was weighed by the records that refused the operator
([`ROC_ADOPTION_CANDIDATES`](ROC_ADOPTION_CANDIDATES.md) RO11 and
[`BLOOD_ADOPTION_CANDIDATES`](BLOOD_ADOPTION_CANDIDATES.md) BL34, both "already matched: `unwrap_or`").

1. **The method is not what is written.** The shape is spelled with `match` about thirty times as often as with
   `unwrap_or`. A reader of the `match` has to check that the `.Some` arm is the identity before reading it as
   "or else"; 4,600 times in the compiler alone.
2. **The leaving default has no method at all.** `unwrap_or(d)` evaluates `d` before the call, and a closure
   given to `unwrap_or_else` cannot `return` from its caller, `break` or `continue`. So `x ?? return(…)` can only
   be the `match`, about 500 times in `src`.

Yo already has one word for "when it is absent": `(p : T) ?= d` gives a parameter its value when the caller
leaves it out. `a ?? d` gives an expression its value when the `Option` is `.None`. And `try(a)` on an `Option`
is `a ?? return(.None)`; `try` stays, because it is the one spelling of "hand the absence or the error to my
caller", and on a `Result` it converts the error.

## 3. The rule

**Form.** `a ?? b`, an infix operator. The token `??` is new in the closed operator table
([`OPERATOR_SET_AND_PRECEDENCE`](../reference/OPERATOR_SET_AND_PRECEDENCE.md) Part 1).

**Types.** `a : Option(T)`. `b` is checked against `T`, or has a type that never yields (`return(…)`, `break`,
`continue`, `panic(…)`, a block that ends in one). The expression has type `T`. When the expression itself has
an expected type `T`, `a` is checked against `Option(T)`, so `.None` and a bare variant infer as they do in a
`match`.

**Evaluation.** `a` is evaluated once and taken by value, as the scrutinee of a `match` is. When it is
`.Some(v)` the result is `v`, moved out, and `b` is not evaluated. When it is `.None`, `b` is evaluated and is
the result.

**What "by value" means for the left side** is what it means for `match(a, …)` today:

- A local or a temporary of a type that is not implicitly copyable is moved; a use of the local afterwards is
  E0901.
- A part of another value (`s.name` with `name : Option(String)`) cannot be moved out, since Yo has no partial
  moves: E0901, and the help names the three ways on: `s.name.as_ref() ?? &fallback` for a `&String`,
  `s.name.clone() ?? fallback` for a `String`, `s.name.take() ?? fallback` to empty the field.
- A `&Option(T)` or `&mut Option(T)` on the left is refused (§5). A `match` matches through a reference and
  binds the payload by borrow; `??` does not do that silently. `.as_ref()` and `.as_mut()` say it.

**A reference payload stays a reference.** `xs.get(i)` is an `Option(&T)`, so `xs.get(i) ?? return(…)` is a
`&T`, and `xs.get(i) ?? T.default()` is a type mismatch whose help is `xs.get(i).copied() ?? …` (`.cloned()`
when `T` is not `Copy`).

## 4. Decisions

| # | Decision | Why |
| --- | --- | --- |
| **D1** | **Adopt `??`.** | §2: the commonest `Option` shape is written as a four-part `match`, and its leaving form has no other spelling. The operator carries a prior that models and readers already have (C#, Swift, JavaScript, PHP, Dart; Kotlin's `?:`), and its meaning cannot be changed by an arm |
| **D2** | **`Option` only.** A `Result` on the left is an error (§5). | On a `Result`, `??` discards the error value and nothing in the text says so. `try(r)` keeps the error; `r.ok() ?? d` drops it by name; `match` and `unwrap_or_else(e => …)` use it. "As explicit as possible" decides this against Blood's wider operator |
| **D3** | **The right side is lazy and may leave. The result is the payload type, exactly.** No deref, copy or clone is inserted on either side. | Laziness is what makes `?? return(…)` possible and is what every language with `??` does. An inserted `.*` or `.clone()` would be a conversion the text does not show |
| **D4** | **No rule of its own for a chain.** `a ?? b ?? c` groups to the left, as every chain of one operator does, and then types only when `a` is an `Option(Option(T))`. The usual chain is written `a ?? (b ?? c)`, and the diagnostic for an `Option` on the right says so (§5). | Three ways were open. Grouping `??` to the right would give one operator its own associativity, against the one-sentence rule. Letting `Option ?? Option` be an `Option` would make the meaning depend on the right side's type, and is `a.or(b)`. Refusing the chain in the parser would refuse the nested-`Option` reading, which is sound. The parenthesized form is what `yo fmt` already keeps: parentheses on a right operand are never dropped |
| **D5** | **Lowered in the evaluator, as `try` is** (§6), not at parse time. | The source keeps the node, so `yo fmt`, the LSP and diagnostics speak of `??` and not of a `match` nobody wrote. The left side's type is known before the arms are built, so a `Result` or a reference gets its own message. `try`'s machinery (the hidden binding, the recorded lowering, the one position for synthesized nodes) is reused whole |
| **D6** | **`??` is one token. In prefix position it is two `?`** (`??T` stays `Option(Option(T))`). `??=` is E0010. | `?` is the prefix alias of `Option` (`? :: Option` in the prelude) and `??i32` is a type today. The parser knows whether an operator stands in prefix or infix position, as it does for `-`, `*` and `&` |
| **D7** | **Reserved: no user binding, no overload**, with `&&` and `\|\|`. | An overload would lose the laziness, and a `Coalesce` trait would bring `Result` back by the side door |
| **D8** | **One spelling.** Deleted: `Option.unwrap_or`, `Option.unwrap_or_else`, `Option.comptime_unwrap_or`, `Result.unwrap_or` (it is `r.ok() ?? d`). Rewritten by `yo fix --coalesce`: those calls, and each two-arm `match` on an `Option` by value whose `.Some` arm is its binding. Afterwards that `match` is a warning that names `??`. Kept: `unwrap_or_default`, `Result.unwrap_or_else` (it uses the error), `or`, `or_else`, `map_or`, `map_or_else`. | Adding a fourth spelling and deleting none would be the worst outcome under "one spelling per thing". Without the warning the `match` comes back, since it is what Rust-trained models write |
| **D9** | **No precedence**: `x := (a ?? d)`, `(a ?? d) == n`, `ok && (flag ?? false)`. E0003's hint for `:=` and `=` already names the grouping. | [`OPERATOR_SET_AND_PRECEDENCE`](../reference/OPERATOR_SET_AND_PRECEDENCE.md) Part 2, unchanged |
| **D10** | **Two steps: the operator in v0.2.94, the rewrite and the deletions after v0.2.99** (§9). | The compiler's own source is parsed by the seed, so it cannot use `??` in the release that adds it. The rewrite touches most files of `src`, and v0.2.95 to v0.2.99 are the YIR campaign |

## 5. Diagnostics

One new code, for the left side: E0639 (E0638 is reserved for the `c_include` header checker, MJ42). The texts are
drafts; each names the rewrite, as E0003 and E0010 do.

| Written | Code | The message says |
| --- | --- | --- |
| `r ?? d`, `r : Result(T, E)` | E0639 | `??` takes an `Option` on its left and this is a `Result(T, E)`: `??` would drop the error without a word. To return it: `try(r)`. To drop it in writing: `r.ok() ?? d`. To use it: `r.unwrap_or_else(e => …)` or a `match` |
| `o ?? d`, `o : &Option(T)` or `&mut Option(T)` | E0639 | The left side is a reference to an `Option`. `o.as_ref() ?? d` yields a `&T` (and `d` must be one); `o.clone() ?? d` yields a `T` |
| `n ?? d`, `n` of any other type | E0639 | The left side is a `T`, which is never absent |
| `xs.get(i) ?? i32(0)` | E0605 | The left side is an `Option(&i32)`, so `??` yields a `&i32`, and the right side is an `i32`. For an `i32`: `xs.get(i).copied() ?? i32(0)` (`.cloned()` when the type is not `Copy`) |
| `a ?? b`, `b : Option(T)`; so also `a ?? b ?? c` | E0605 | The right side is the value used when the left is `.None`, a `T`, and this is an `Option(T)`. To try `b` next and then a value: `a ?? (b ?? c)`. For an `Option` result: `a.or(b)` |
| `s.name ?? d`, a part of another value, not copyable | E0901 | As for `match` today, with the three ways of §3 in the help |
| `x ??= d` | E0010 | Yo has no compound assignment: `x = .Some(x ?? d)` |
| `a ?? b == c`, `x := a ?? b` | E0003 | As for any two operators |
| the two-arm identity `match` (after C-2) | warning | This `match` is `x ?? d`; `yo fix --coalesce` rewrites it |

## 6. The lowering

`a ?? b` parses to an operator call node whose head is `??`, like any infix operator. Its evaluator builtin
(`src/evaluator/builtins/coalesce.yo`, modelled on `try.yo`) expands it in two stages and records both on the
node (`ExprInfo.lowered_to`, `record_lowering`):

```yo ignore
{ __yo_co_s_K := a; __yo_co_match(__yo_co_s_K, b) }
// and, once the subject's type is known to be an Option(T):
match(__yo_co_s_K, .Some(__yo_co_v_K) => __yo_co_v_K, .None => b)
```

- `a` is evaluated once, as the binding's initializer; the binding is what lets the left side's type be read
  before the arms exist, so §5's first three messages are given there and no `match` diagnostic ever mentions a
  pattern the user did not write.
- `b` is the user's own node, in arm position: it is evaluated once, lazily, with `T` expected, and a `return`,
  `break` or `continue` in it is an ordinary one with its ordinary early-exit drops.
- Every synthesized node carries one position, the end of the left side's last token, as `try`'s do.
- The hidden `.Some` binding yields the payload as it is, a reference included, as `try`'s `.Ok` and `.Some`
  bindings do today (`r := try(xs.get(i))` binds a `&T`; checked, §10).

What each later stage sees is a block, a binding and a `match`:

| Stage | Change |
| --- | --- |
| Moves, drops, origins, the borrow rules | none: the scrutinee is moved, the payload is moved out, the arm's value carries its origins |
| `io.async`, `gen`, `coro` | none: an `await` or `yield` on either side is one in a binding's initializer or in a `match` arm |
| Contracts, the verifier | none: a clause with `??` is checked, or counted `unchecked`, as the same clause with the `match` is |
| CTFE | none: the `match` is evaluated at compile time when its subject is known, so `comptime_unwrap_or` has no reason left |
| YIR ([`LOWERED_IR`](LOWERED_IR.md)) | one row: the head `??` joins the list of heads lowered through their record (`scripts/check-yir-kinds.sh`), beside `try`. The builder reads the recorded `match` |
| The C emitter | none, in either emitter. No file of zone Z3 is touched |

The lowered form has one more local than the hand-written `match` (the hidden subject). Whether the C compiler
removes it in every case was not measured.

## 7. The lexer, the parser and the formatter

- **Lexer.** `??` joins the two-character operators. `tests/internal/lexer.test.yo` asserts today that `??`
  splits into two `?`; that assertion becomes "one token".
- **Parser.** In infix position `??` is the operator. Where a prefix operator may stand, the token is read as
  two prefix `?`, so `??T` and `(o : ??i32)` keep their meaning. `a ? ?b`, with a space, stays what it is today,
  an infix `?` that no type implements (E0610). `??` followed by `=` is E0010.
- **Reserved.** `??` joins the reserved list of
  [`OPERATOR_SET_AND_PRECEDENCE`](../reference/OPERATOR_SET_AND_PRECEDENCE.md): `(??) :: …` is refused where
  `(&&) :: …` is.
- **Formatter.** Infix `??` is printed with a space on each side. A chain keeps the parentheses on its right
  operand, by the rule the formatter has. The prefix pair is printed as today.
- **Editors.** `vscode-extension/syntaxes/yo.tmLanguage.json` and `yo.vim` get the token.

## 8. What becomes redundant

| Today | After C-2 | Sites in `src` and `std` |
| --- | --- | --- |
| `o.unwrap_or(d)` | `o ?? d` | 131 lines hold `.unwrap_or(`, for `Option` and `Result` together |
| `o.unwrap_or_else(() => e)` | `o ?? e` | 0 |
| `o.comptime_unwrap_or(d)` | `o ?? d` | 0 outside its definition; `tests/comptime-option-result.test.yo` uses it |
| `r.unwrap_or(d)`, `r : Result` | `r.ok() ?? d` | in the 131 |
| `match(o, .Some(v) => v, .None => d)`, `o` an `Option` by value | `o ?? d` | about 4,700 (§2) |
| `match(r, .Ok(v) => v, .Err(_) => d)` | unchanged | 87 |

`yo fix --coalesce` is a migration of the kind `--unsafe-wraps` is: it evaluates the files, because the rewrite
of a `match` is right only when the scrutinee is an `Option` by value. A `match` through a reference
(`match(&o, …)`, or `o` a `&Option(T)`) binds the payload by borrow and is left alone, and so is a `.Some` arm
that is anything but its binding (`.Some(v) => v.*`, `.Some(v) => v.clone()`). An `unwrap_or` whose argument
has a side effect changes meaning under the rewrite, from "always evaluated" to "evaluated when absent"; the
tool lists those sites and does not rewrite them.

The `Result` shape with `.Err(_)` is not rewritten and gets no warning: the arm that discards the error is
written there, which is the point of D2.

## 9. Steps and releases

| Step | What | Release |
| --- | --- | --- |
| **C-1** | The token, the parser's two positions, `builtins/coalesce.yo`, the new code with `yo explain` in both languages, the E0605 and E0901 helps, the reserved-operator row, the formatter, the editors' grammars, the YIR kinds row; `tests/coalesce.test.yo`; a CLI case for the diagnostics; `docs/en-US` and `docs/zh-CN` (`ERROR_HANDLING`, `SYNTAX`, `GRAMMAR`), the pack; `yo fix --coalesce` with its own fixtures. `src` and `std` do not use the operator | **v0.2.94**, the last release that may add syntax ([`LOWERED_IR`](LOWERED_IR.md) §14.8). If v0.2.94 is cut before C-1 is ready, C-1 is the one named exception in v0.2.95: it adds a head that is lowered through its record and touches no file of zones Z1 to Z3 or Z5 |
| **C-2** | `yo fix --coalesce` over `src`, `std`, `tests`, the docs and the example projects; the four methods deleted; the warning on; `OPERATOR_SET_AND_PRECEDENCE`, the pack and `STD_RUST_ALIGNMENT` updated | **A release of its own between v0.2.99 and v0.3.0** (v0.2.100), so that v0.3.0's surface has one spelling. Not earlier: the rewrite touches most files of `src` while about twenty lanes work on them, and the tree emitter it would rewrite (zone Z3, frozen for refactors) is deleted at v0.2.99 |

Between the two steps the operator and the methods both exist. That is not a deprecation window, since nothing
warns; it is the seed's one-release delay plus the campaign.

**Tests of C-1** (`tests/coalesce.test.yo`, and the rejections as `comptime_expect_error` cases or CLI cases):
a value default; laziness (a right side with a side effect that must not run); `return`, `break`, `continue`
and `panic` on the right, each with a value that needs dropping live at the exit; a reference payload kept and
`.copied()`; an owned payload moved; a field through `.as_ref()`, `.clone()`, `.take()`; `a ?? (b ?? c)`;
`Option(Option(T))` chained to the left; inside `io.async` with an `await` on each side, inside a `gen` with a
`yield` on the right; in a `requires` and an `ensures`; at compile time in a `::` constant and a `comptime`
parameter; `??T` as a type; every row of §5.

**Tier 1 of C-1** is the one for a change to what parses (`testing.instructions.md`): the seed-run steps must
not be handed the new test file, `scripts/check-embedded-yo.sh`, and the tree binary first on `PATH`.

**Size, a judgment:** C-1 is one lane for about three days, most of it tests and the two-language docs; the
builtin is a few hundred lines beside `try.yo`'s. C-2 is a day of tool runs and review, plus one full battery
and the fixpoint.

## 10. What was checked by programs, and what was not

Checked on 2026-12-24 with the train-A binary `yo-r14` and develop's `std` at da69739ee6 (the programs are in
`~/Workspace/Yo-wt/v0273/fable/coalescing-probes/`):

- `a ?? b` today is E0610, "No matching call found for operator `?`": two `?` tokens.
- `(o : ??i32)` is an `Option(Option(i32))` today, compiles and runs, and `yo fmt` keeps `??i32`.
- A `match` arm that is `return(…)`, `continue` or `panic(…)` types against a value arm.
- With an `Option(&i32)` scrutinee, `.Some(r) => r` in an untyped binding is E0926; `r.*`, `&r.*`, a typed
  `&i32` slot and `.copied()` before the `match` all pass. `r := try(xs.get(i))` passes untyped, so `try`'s
  hidden binding already yields a reference payload as it is.
- `match(s.name, …)` on a field of type `Option(String)` is E0901 with the help "match through a borrow".
- A `match` on an `Option` in a `requires` clause, in a `::` constant and over a `comptime` parameter passes,
  and the program runs.
- `x ??= d` today is E0008.

Not verified:

- **Nothing of the operator exists**, so every statement about its behaviour is by design and by analogy with
  `try`. In particular I did not read how `try.yo` exempts its hidden binding from E0926, only that it does.
- **Blood's `??`.** I did not read Blood's reference. BL34 lists it among Blood's error forms, and the
  coordinator's brief says it takes a `Result` and drops the error.
- **The counts of §2** are a regular expression's. My own narrow count (one line, the binding named `v`) finds
  216 in `src`, so the 4,113 includes other names and line breaks I did not sample.
- **How many of the `match` sites have a scrutinee that is a reference**, and so stay; and how many
  `unwrap_or` arguments have a side effect.
- **That the extra hidden local costs nothing** in the emitted C, and that the fixpoint holds after C-2.
- **Whether a statement of the kind `o ?? return(…);`, with the payload unused,** should have a message of its
  own. It types today's way and discards the value.
- **A right side that leaves, inside a contract clause.** It is whatever a `return` in a clause's `match` arm is
  today; I did not probe it.
- **The draft rewrite for `x ??= d`** (`x = .Some(x ?? d)`) was not run.

## 11. The case against, and what was considered

- **The set is closed, and this operator was refused twice.** It was, on the ground that `unwrap_or` already
  spells it. §2 shows that the tree does not write `unwrap_or`, and that half a thousand sites could not. A
  closed set means a new token is a deliberate compiler change, which this is.
- **One more thing to learn.** Less than a method name: the operator has the same meaning in the languages
  models have read most.
- **Parentheses.** `x := (a ?? d)` costs two characters where the method costs none. The `match` it replaces
  costs thirty.
- **Rust-trained models will write `.unwrap_or(`** after it is deleted. That is one round trip, and the
  "no such method" diagnostic on an `Option` can name `??`.

Considered and not proposed:

| Alternative | Why not |
| --- | --- |
| A lazy argument for `unwrap_or` (a method that does not evaluate its argument) | A call that looks eager and is not: the opposite of explicit |
| A builtin form, `else(a, b)` or `some_or(a, b)`, in the style of `try(…)` and `cond(…)` | It would work, and has no prior anywhere; the maintainer asked for the operator people know |
| A `let … else` binding form | It covers only the leaving half, and is a second binding form |
| `??` on `Result` too | D2 |
| `??` groups to the right | D4 |
| `Option ?? Option` is an `Option` | D4; it is `a.or(b)` |
| Lowering at parse time, as `if` becomes `cond` | D5 |
| `??` through a reference, binding the payload by borrow as `match` does | §3: `.as_ref()` says it |

## 12. On adoption

**Choices the maintainer may want to overturn:**

1. D8's deletions. Keeping `unwrap_or` leaves two spellings of the eager case and costs nothing else.
2. D8's warning on the identity `match`. Without it the rewrite of C-2 is hygiene done once.
3. `Result.unwrap_or` going with `Option`'s. It could stay; then `unwrap_or` exists on one of the two types.
4. D10's slot for C-2. It can run at the first seed that has `??`, each lane running the tool on its own
   branch as the YIR rename was done, at the price of the churn §9 names.

**Registry rows** ([`DECISIONS.tsv`](../DECISIONS.tsv)), added by the adopting PR:

| id | rule | check |
| --- | --- | --- |
| `COALESCING_OPERATOR.option-only` | `a ?? b` takes an `Option(T)` on its left and yields a `T`; a `Result`, a reference to an `Option` and any other type are refused | the new code, `tests/coalesce.test.yo` |
| `COALESCING_OPERATOR.lazy-exact` | The right side is evaluated only when the left is `.None` and may leave; no deref, copy or clone is inserted | `tests/coalesce.test.yo` |
| `COALESCING_OPERATOR.no-own-grouping` | `??` has no precedence and chains to the left like every operator; `a ?? (b ?? c)` is written | E0003, E0605, `tests/operator-grouping.test.yo` |
| `COALESCING_OPERATOR.one-spelling` | `Option.unwrap_or`, `unwrap_or_else`, `comptime_unwrap_or` and `Result.unwrap_or` do not exist; the two-arm identity `match` on an `Option` is a warning (from C-2) | the warning's test, `tests/coalesce.test.yo` |

`OPERATOR_SET_AND_PRECEDENCE.closed-set` and `.reserved` keep their rows; their anchor text gains the token in
C-1's PR. [`ROADMAP`](../ROADMAP.md) gets C-1 in v0.2.94's row and a row for v0.2.100 when this is adopted.

## 13. As built (C-1)

- **The lexer decides what `??` is**, not the parser (§7, D6): it is one token after an operand, and as `(??)`, the
  operator's name; anywhere else two prefix `?`. Every reader of tokens (the parser, the formatter, the LSP) then
  sees the same thing.
- **The synthesized nodes sit at the `??` token**, not at the end of the left side (§6): `try`'s nodes sit at the
  end of their operand, and in `try(x) ?? d` the two would share a position.
- **The hidden binding and E0926** (§10): `try` marks the names its `match` yields as read by reference
  (`note_chain_ref_leaves`) when the payload is one, and expects the payload's type of the `match`. `??` does the
  same, for both arms.
- **`a` is not checked against `Option(T)` when the whole expression has an expected type `T`** (§3): the hidden
  binding is untyped, as `try`'s is, so `.None ?? d` is an error, as `match(.None, …)` is.
- **A `??` is no result of a function that returns a reference, and no leaf of a chain that binds one**
  (`f :: (fn(…) -> &T)(xs.get(i) ?? d)`, `x := cond(c => (xs.get(i) ?? d), true => d)`). `xs.get(i).unwrap()` and
  `try(xs.get(i))` are refused there too; the `match` is accepted
  ([issue](../../issues/2026-12-24-a-reference-out-of-an-option-is-a-result-only-through-a-written-match.md)).
  C-2's rewrite leaves those `match`es, or waits for the loan-facts pass.
- **`yo fix --coalesce` and the warning** go with C-2.
- **The hidden binding is `::`** where the left side is known at compile time, where its type has no run-time values
  (`Option(Type)`, `Option(comptime_int)`), and in the body of a function that returns a compile-time value, which has
  no `:=`. `try`'s is too in such a body
  ([issue](../../issues/fixed/2026-12-24-try-in-a-compile-time-function-body-is-refused-for-its-own-hidden-binding.md)).
- **A module-level `G := (f() ?? d)`** needed a compiler fix: a local in a block of a module-level initializer was an
  undeclared C name
  ([issue](../../issues/fixed/2026-12-24-a-local-in-a-block-of-a-module-level-initializer-is-an-undeclared-c-name.md)).
