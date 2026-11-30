# VERDICTS-86 — neither `|=` nor `|-`: the bound stays `<:`; the turnstiles belong to the verifier (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: origin/develop `fc89e3195`, read only. Probes in `v86-probes/` (`MEASURED.txt`, `run.sh`, `out/`, `bin/`, `fmt/`), run with the `v0280-p12` worktree's binary (yo 0.2.79 + develop). Nothing in a repository was edited and no issue was filed. This builds on VERDICTS-84 and -85, which stand.

## 1. Headline

- **Keep `<:`.** Neither `|=` nor `|-` should replace it: confidence 90%. The overall "keep `<:`" stays at VERDICTS-85's 70%, because the live alternative is still `impls(...)`, not a turnstile.
- **Scores (§4): `<:` 30, `impls(...)` 24, `|=` 19, `|-` 17, Unicode `⊨` with an ASCII fallback 15.**
- **The coordinator's analysis holds, with three changes.**
  - `|=` is less exact than it looks. Yo traits carry contracts, and a bound holds on registration alone, so "models" overclaims (§3.1).
  - `|-` is not grep-clean outside `.yo` files, and it is worse on meaning than "off": Yo's own verifier source writes `⊢` with the hypotheses on the left, and a `where` bound is a hypothesis (§3.2).
  - The `a |-b` hazard is real but latent and loud: no file in the tree changes meaning (§2).
- **One thing to do regardless:** `x |= 1` and `x += 1` get E0008 "paren-less function and operator calls are not supported" today, with no word about compound assignment (§5). Confidence 90% that this deserves its own diagnostic.

## 2. Measured

| Probe | Written | Today |
| --- | --- | --- |
| `l1a`–`l1f` | `x \|= i32(1)`, `x\|=1`, `x += i32(1)`, `x <<= i32(1)`, `x -= 1` | `\|`,`=` are two tokens; E0008, anchored at the right operand; with a grouped operand the text is "whitespace before '(' is not allowed in function calls" |
| `l2a`–`l2d` | `(a \|-b)`, `(a \| -b)`, `(a\|-1)`, `(a \|- 1)` | all valid: `a \| (-b)`; compiled, `4 \|- 1` prints `-1`; `yo fmt` rewrites each to `a \| -b` |
| `w1a`, `w1c`, `w2a` | `where(T \|= Shape)`, `(Circle \|= Shape).area(&c)` | E0008 at parse, called or not |
| `w1b`, `w1d` | `where(T \|- Shape)` | called: uncoded `Expected constraint in the form "T <: Trait" …, got: T \| -(Shape)`; uncalled: accepted silently (VERDICTS-84's gap) |
| `w2b` | `(Circle \|- Shape).area(&c)` | E0610 No matching call for operator `\|` with receiver type `Type` |
| `u1a`, `u1b` | `where(T ⊨ Shape)`, `where(T ⊢ Shape)` | E0008: every char from U+00A0 up starts an identifier (`src/token.yo:192`), so `⊨` is a name today |
| `m1a`, `m1b` | `x <: i32(1);` (what `x \|= 1` becomes after a switch) | uncoded "Expected type for left-hand side expression of `<:`." |

Census, lines on develop:

- `|=`: 53 in `src/`, all C or JavaScript text inside string literals (7 files); 0 in `std/` and `tests/`; 6 in `docs/` (`WASM.md`'s JavaScript, both languages).
- `|-`: 6 in `src/main.yo` doc comments (`[--verbose|-v]`); 64 in `tests/cli-cases/*/opts` regexes (`…|--> main\.yo`); 62 under `plans/`, `issues/` and `docs/`, nearly all Markdown table delimiter rows (`|---|`).
- No `.yo` file has `|` directly followed by `=` or `-` outside a string or a comment. Adding either token changes no token stream in std, src or tests.
- 93 `where(...)` groups hold a `:=` next to the bound; 73 bounds have the binder `I`.

## 3. The two readings

### 3.1 `|=` (⊨)

1. **For the reader it is or-assignment.** That is its meaning in C, C++, Rust, Go, Java, C#, JavaScript and Python, and in 59 lines of this tree. Where it does mean satisfaction (Isabelle and TLA+ ASCII, Maude's model checker), the left side is a structure or a state, never a type parameter. I know of no language that spells a bound this way, so the logic reading is one a model must be taught and will not volunteer.
2. **It overclaims in Yo specifically.** A trait here is not only a signature: trait methods carry `requires`/`ensures`, and an impl's refinement of them is a proof obligation under `yo verify` only (FORMAL_VERIFICATION.md V6 task 1, merged in #685). `where(T <: Ord)` holds as soon as an impl is registered; `assumed()` passes. C++ keeps two words for this: a type *satisfies* a concept syntactically and *models* it semantically. `⊨` is the second word, and the compiler checks the first. "Implements" claims exactly what is checked.
3. **It ends in `=` in a language whose `=`-tailed pairs are bindings or comparisons** (`:=`, `?=`; `==`, `!=`, `<=`, `>=`). It would sit beside them in real signatures: `where(S |= Stream(Item := A), F |= (FnMut(item : &A) -> B))`; `(msg : &str) ?= "", where(A |= (Eq(A), ToString))`.
4. **The glyph.** `where(I |= Iterator(Item := A))` puts `I` next to `|` (73 sites); `l`, `1` and `|` are the classic confusables.
5. **It takes the diagnostic slot.** With `|=` in the table, `flags |= MASK` no longer fails in the parser with the other nine `op=` forms; it reaches the evaluator as a bound on values (`m1a`). It can be special-cased, but then one form of ten has its own error path.
6. **Pipes and tools.** In a Markdown table a `|` must be written `\|`, as this file does in §2 and §4 (67 table rows under `plans/` and `issues/` quote `<:` today; each would need the escape). `rg '|='` and `grep -E '|='` match every line, because `|` is alternation; `<:` has no metacharacter.
7. **What it does well.** It is a token swap, so every position and the witness keep one form, and `T |= !Send` reads correctly (M ⊨ ¬φ). The witness `(T |= Tr).m(a)` reads no better than today: a satisfaction judgment is a truth value in every text, so it invites `comptime_assert((T |= Tr))` at least as much as `<:` does (`s1b` in VERDICTS-85).

### 3.2 `|-` (⊢)

1. **The arity is wrong, and Yo already uses the symbol the right way.** `Γ ⊢ φ` puts assumptions on the left. `src/verifier/vc.yo:9` writes "assume requires ⊢ prove ensures", and V6 task 2 says a `where` bound contributes its contracts as axioms. So the bound belongs on the left of a turnstile; `T |- Tr` puts a type where the context goes. In the type-class literature entailment is likewise "context entails predicate", never "type entails class".
2. **No code prior; a Markdown prior.** The token a model has seen most as `|-` opens a table delimiter row. It can neither guess the spelling nor recognise it.
3. **Lexing, and the look.** `a |-b` and `a |- 1` are valid today (`l2`). After a switch they become a bound on integers: loud, not silent, and the formatter never writes the adjacency. But the closed operator set dropped `**` and `?*` so that two operators written together stay two tokens (`**i32` is `*(*(i32))`); `|-` brings back a pair that fuses. Next to `->` it reads as arrow fragments: `where(F |- (Fn(x : A) -> B))`.

### 3.3 Unicode `⊨`, and words from the same framing

- `⊨` needs the identifier class changed (`u1a`) and breaks the lexer's "every operator char is ASCII, one byte, one column" invariant. An ASCII fallback means two spellings for one operation, which Yo removed elsewhere (`#` against `unquote`). A person types it only through an editor input method, and U+22A7, U+22A8 and U+22A9 look alike. A model can emit it; a person cannot easily grep for it.
- `satisfies(T, Tr)` or `models(T, Tr)` fall into VERDICTS-85's call family and lose to `impls(...)`: Yo's own word is `impl`, `Type.impls` exists, and TypeScript's `satisfies` checks a value. No new candidate comes out of the framing.

## 4. Ranking

VERDICTS-85's seven criteria, 1–5, unweighted. Rows A and B are copied from it.

| Candidate | Says what it means | Fits the grammar | One form, every position | Reads in a signature | Model-writable, diagnosable | Grep | Migration | Total |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A. `T <: Tr` | 2 | 5 | 5 | 4 | 4 | 5 | 5 | 30 |
| B. `impls(T, A, B)` | 5 | 4 | 3 | 3 | 4 | 4 | 1 | 24 |
| F. `T \|= Tr` | 2 | 4 | 5 | 2 | 3 | 2 | 1 | 19 |
| G. `T \|- Tr` | 1 | 3 | 5 | 3 | 2 | 2 | 1 | 17 |
| H. `T ⊨ Tr`, `\|=` as fallback | 3 | 1 | 2 | 4 | 2 | 2 | 1 | 15 |

F's first column is 2, not 5: exact for a logician, or-assignment for everyone else, and an overclaim against the verifier. Without the migration column A leads F 25 to 18. Every position (function `where`, supertrait, associated-type bound, impl header, derive, tuple of bounds, `!Tr`, witness) works under F and G, because each is a token swap. That is their one full score, and `<:` has it too.

## 5. Recommendation

1. **Keep `<:`, named "implements"** (VERDICTS-85 §6 unchanged). Do not add `|=`, `|-` or `⊨` to the token table.
2. **Reserve the turnstiles for the verifier.** If Yo ever writes a logic judgment in code, it will be there, beside `==>`. One line in OPERATOR_SET_AND_PRECEDENCE.md is enough.
3. **Take the true part of the framing into the docs.** In the "Bounds" section VERDICTS-84 adds to `TRAITS.md`: "A bound says an impl is registered. Whether the impl meets the trait's contracts is `yo verify`'s question."
4. **Give compound assignment its own diagnostic** (parser; no seed dependency; fits VERDICTS-84's PR 2 in v0.2.81). When an assignment target is followed by one of `+ - * / % & | ^ << >>` and then `=`: "Yo has no compound assignment. Write `x = (x | 1)`." with a `yo fix` rewrite. Add the same sentence to `pack/context.md` and `yo-syntax.instructions.md`; neither mentions `+=` today (only `TRAITS.md:318` states the rule). **To file, S3:** every compound assignment is E0008 about paren-less calls, anchored at the right operand, and `yo explain E0008` does not mention it (`l1a`–`l1f`). A grep of `issues/` for "compound assign" and `+=` found no existing report.

**If the maintainer overrules, take `|=`, not `|-`.**

- Generation A (v0.2.83): `|=` joins the two-char table and the reserved list; the evaluator reads both spellings; the tree stays on `<:` because the v0.2.82 seed rejects the new token.
- Generation B (v0.2.84, after the seed bump): `yo fix` swaps the token at all 1,637 occurrences, bounds and witnesses alike (simpler than the `impls` rewrite); `<:` becomes the E0624 case; docs in both languages, the pack, instructions, goldens and compiler-synthesised source follow; Markdown tables escape the pipe.
- Generation C (v0.2.85): delete `<:` and the old reader.
- Diagnostics: a value on the left of `|=` gets the compound-assignment text above; `T <: Tr` and `T : Tr` get E0624 with a fix; a witness used as a `bool` gets the `Type.impls` hint.

## 6. Not checked

- Tokenizer splits of `|=`, `|-` and `⊨` (no tokenizer on this box), and any cold-start generation test. The "model-writable" scores are judgment.
- Whether ligature fonts draw `|=` and `|-` as turnstiles (I recall Fira Code does), and whether the VS Code extension has a Unicode input method. Either would help only in an editor, not in a terminal, a diff or a model's context.
- The uses cited for other systems (Isabelle, TLA+, Maude, C++ concepts, type-class entailment) are from memory, not fetched today.
- §5's staging is a specification; nothing was prototyped.
