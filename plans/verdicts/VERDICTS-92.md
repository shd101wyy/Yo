# VERDICTS-92 — the name of the spec-function form, and the family it belongs to (Fable 5.2, 2026-11-27)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `plans/reference/SPEC_AND_PROOF.md` (VERDICTS-91), `src/expr.yo`, `std/fmt/`, `docs/en-US/FORMAL_VERIFICATION.md` and `BUILD_SYSTEM.md` on develop `7bfc358e1`; `issues/fixed/builtin-name-shadows-user-definition.md` and the brief `reserve-builtin-names.md`; VERDICTS-78 §Q3; `THEOREM_PROVING_DIRECTION.md` §3; a token census of every `.yo` file on develop (`v92-probes/census.py`); four probes on the installed v0.2.80 (`v92-probes/q01`–`q04`); and the Verus guide, the ACSL grammar and the Creusot guide, read today. Nothing in the repository was edited or filed. *Judgment* marks an assessment.

**Verdict: spell it `logic`. The family is `logic`, `lemma`, `law`, `ghost`: four bare lowercase nouns. `lemma` does not change. Do not spell it `spec`.**

| Claim | Confidence |
| --- | --- |
| `logic` is the best name for the spec-function form, given that the family must be consistent | 65% |
| The form should not be spelled `spec` | 85% |
| `lemma` keeps its name | 90% |
| The choice changes no rule, no PR boundary and no seed gating | 95% |

```yo ignore
non_zero :: logic((fn(x : i32) -> bool)(x != i32(0)));
member_frame :: lemma((fn(…, requires(…), ensures(…), decreases(n)) -> unit)(…));
contains_agrees :: law(fn(…, requires(…), ensures(…)) -> unit, { member_frame(a, b, a.len(), v); });
ghost(member_frame(xs, out, xs.len(), v));
```

## 1. Question 1: why not `spec`, with the tree's uses renamed

**The rename itself is not a problem.** It is small, mechanical and seed-compatible.

Measured on develop `7bfc358e1`, comments and string text stripped (`census.py spec`): `spec` is an identifier 116 times in 11 `.yo` files.

| Kind | Count | Where |
| --- | --- | --- |
| Parameter | 23 | 14 in `std/fmt/format.yo` (the `Format` trait's `format(self, spec : &str)`, its 12 impls, `_format_int`); 2 each in `src/install-command.yo` and `src/evaluator/exprs/import.yo`; 5 singles |
| `:=` local | 12 | 9 in `src/pattern.yo`, 3 in `src/main.yo` |
| Match binding | 1 | `.Some(spec)` in `src/evaluator/calls/helper.yo:6367` |
| Uses of those 36 binders | 73 | |
| One struct field, `_SpecSplit.spec` | 7 | `src/parser.yo`: 1 declaration, 4 constructor labels, 2 accesses |

- The brief's 43 is a line grep. Two of its hits (`std/fmt/spec.yo`) are comment lines, and it misses the match binding. The true count is 36 binders and one field.
- No Markdown code block binds `spec`. Module paths (`std/spec/`, `std/fmt/spec.yo`, `tests/spec/`, a project's `spec/`), `FormatSpec`, `spec_begin` and `${x:spec}` are not binders and would not change.
- What the reserved-names rule would hit, shown with today's builtins standing in for `spec` (v0.2.80):

| Probe | Program | Today | Under "builtin names are reserved" |
| --- | --- | --- | --- |
| `q01` | a field, a method and a trait method named `law`, `ghost`, `refine`, `old`, used as `p.law`, `p.refine()`, `p.old()` | compiles, prints `1 2 3 1` | **not hit**: a label is reached through `.` and cannot shadow, which is the brief's own test for labels |
| `q02` | a parameter, a local, a match binding and a destructuring pun `{ refine } := p` | compiles, prints `6 7 9` | all four are errors. A field named after a builtin is legal, and its pun is not |
| `q03` | a trait method parameter named `law`, copied by the impl | compiles, prints `3` | *Judgment:* an error at both sites. A parameter is a binder wherever it is written, and a trait must not publish a name its impls cannot write. The lane decides |
| `q04` | a field `law` holding a function, called as `(h.law)(i32(1))`; a local `ghost` bound to a function, then `ghost(i32(1))` | the field call prints `2`. The local is never called: the builtin wins, prints `()`, and the compiler warns "unused variable `ghost`" | the field is not hit; the local is the hole the rule closes |

So for `spec`: the 36 binders are forced, the `_SpecSplit.spec` field is not, and the `Format` trait's parameter is.

**The lasting costs are in the language, and they are why the answer is no.**

1. **The word names the whole by one part, and the part is the one that specifies nothing.** `SPEC_AND_PROOF.md` §4.1 already uses "spec" for a context: a `requires`, an `ensures`, an `invariant`, a law's clauses, a `refine` predicate and a spec-function body are all "spec". The form is the one item in that list that claims nothing (§4.3: "A non-recursive `spec_fn` has no task. It claims nothing"). The plan's own diagnostics show the result. With the bare word, diagnostic 2 reads "a `spec` has no post-condition" and diagnostic 1 reads "a `spec` is total and has no precondition". Both are false as English, because a post-condition is a spec. §4.2's table would have a column "from spec" (the context) and a row "`spec`" (the form).
2. **"A spec" already means something else in the shipped docs.** `FORMAL_VERIFICATION.md:374`: "a spec may call it" (a clause). `:788`: "the spec's own guards". `:544`: "a `spec/` directory the humans own", holding laws. `BUILD_SYSTEM.md:845`: `yo init` scaffolds `spec/README.md` and `spec/example.yo`, "the verification spec". A project's spec is its laws and contracts. A `spec(...)` form would not be what `spec/` exists to hold. Rewording is possible ("a spec function" everywhere), and then the keyword and its prose name differ, which is what the rename was meant to avoid.
3. **It is a common name, and it stays reserved for every program that never uses the verifier.** The tree binds it 36 times. In the local cargo cache (992 crates, 33,861 `.rs` files, a convenience sample) it is bound about 184 times in 29 crates; in Python 3.13's standard library, about 168 binding lines in 750 files. Calibration: `old` (236 in 72 crates) and `runtime` (193 in 36) are reserved already, so `spec` would be the third most common reserved name, not an outlier. `logic` is bound twice in 2 crates and never in the Python library. Each hit is one failed compile and one `yo fix` for the model that wrote it. *Judgment:* a real cost, and not the deciding one.
4. **It lands on the formatting vocabulary VERDICTS-78 adopted.** `spec_begin(self, spec : &str)` would need another parameter name. `Formatter.spec()` stays legal (`q01`) and then reads as the builtin: `f.spec()` beside `spec(...)`.
5. **Verus is evidence for `spec_fn`, not for `spec`.** The Verus guide never uses the bare word as a declaration: "Every function in Verus is either a `spec` function, a `proof` function, or an `exec` function", and the only declaration form is `spec fn`. The word is a mode and a modifier. So Verus shows that the modifier causes no confusion, and says nothing about the noun. I found no evidence that the bare noun hurts in practice; the case against it is points 1 and 2.

## 2. Candidates

"Binders" is the census of `.yo` files on develop. "Crates" is bindings (`let`, parameter or field position) in the local cargo cache.

| Rank | Name | Binders in tree | Crates | Beside `lemma`, `law`, `ghost` | What a model brings to it | Prose | Precedent |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | **`logic`** | 0 | 2 in 2 | one bare noun, same shape. Prose says "a logic function", as it says "ghost code" | recognised, not guessed: ACSL, Creusot and old Why3 use this word for this thing. A Creusot habit (a lemma is a `#[logic]` with `ensures`) is caught by diagnostic 2 | clean. "Logic" is a mass noun in the docs today ("logic errors", `set-logic`), never "a logic" | ACSL: `logic`, `predicate` and `lemma` are one keyword family. Creusot: `#[logic]`, with `#[logic(law)]`. Why3 before 0.80: `logic` (from memory) |
| 2 | `spec` | 36, and one field | 184 in 29 | same shape; names a context, not a thing | the best recognition (Verus `spec fn`) | the worst: §1 points 1 and 2 | Verus, as a modifier only |
| 3 | `formula` | 0 | 0 | same shape, and the only count noun here ("a formula, a lemma, a law") | nothing: no proof language has the keyword. To a logician a formula is `bool`-valued and a `usize` result is a term | clean | none |
| — | `spec_fn` | 0 | 0 | **fails the requirement**: a `_fn` compound naming a mode, beside nouns naming things. `lemma` also wraps a function, so "`_fn` means it wraps a function" does not save it | the best guess (Verus) | clean ("a spec function") | Verus; `comptime_fn`, `ghost_fn` in Yo |
| 4 | `defn` | 0 | 1 in 1 | an abbreviation among words | Clojure's runnable function | "definition" already means any `::` binding (`AGENTS.md`: "`::` definitions") | none in a proof language |
| 5 | `def` | 36 | 152 in 22 | Lean's pair is `def` with `theorem` | Python, Ruby, Scala: a function that runs. That is the opposite of the one property that matters here | as `defn` | Lean 4 |
| 6 | `predicate` | 3 | 647 in 65 | same shape | `bool`-only in Dafny, ACSL, Why3 and VeriFast | misnames `-> usize`; a second word would be needed | many, all `bool`-only |

Considered and dropped without a row:

- `function` (Dafny, Why3, Viper): unreadable beside `fn`.
- `definition`: ten letters and the same prose clash as `def`.
- `fixpoint` (VeriFast, Coq): wrong for a non-recursive body, and "fixpoint" is the bootstrap gate in this repository.
- `model`, `pure`, `term`, `property`: each already means something else here or in every codebase.
- `spec` with `proof` (rename `lemma` to match the contexts of §4.1): two mode names, both of which collide with prose, and it gives up Dafny's word.

*Judgment* on guessability: no candidate is guessable in Yo's syntax. `name :: form((fn(…) -> T)(body))` has no corpus (`THEOREM_PROVING_DIRECTION.md` §3: "The training-data argument applies to Yo's own dialect too"). A model learns the form from the pack. What a name can do is map to the right concept once seen. `logic` and `spec` both do; `def` maps to the wrong one. No model was run for this verdict.

## 3. Recommendation

**`logic`, `lemma`, `law`, `ghost`.**

- **The family rule.** A declaration form of the verification vocabulary is one bare lowercase noun, like `struct`, `enum` and `trait`. `logic` defines, `lemma` proves and can be cited, `law` claims and cannot be cited. `ghost` is the door from executable code. The two claims are named by what they are; the two others by where the code lives.
- **`lemma` stays.** It is the keyword in Dafny, ACSL, Why3 and VeriFast, and in Coq, Isabelle and Mathlib. It is bound 0 times in the tree and 0 times in the 992 crates. The docs, the T1 plan and the fixtures already say "lemma". `theorem` only makes sense as Lean's partner of `def`.
- **`law` and `ghost` stay.** Creusot's law is `#[logic(law)]`, so `logic` and `law` already sit together in one system.
- **Prose.** English: "a logic function" on first mention, "a `logic` function" in diagnostics. zh-CN: 逻辑函数. "Spec" keeps its three existing meanings (a clause, the `spec/` directory, the context of §4.1) and gains no fourth.
- **`assert_by` (E2) is not decided here.** It is a statement and its sibling is `assert`, as `comptime_assert` is. *Judgment:* that makes it a member of the `assert` family, not of this one, and E2 should say so when it picks the spelling. `assert(P, { … })` is not available: the second argument of `assert` is its message.
- **If `logic` is unwelcome**, the second choice is `spec`, accepting §1. It is a cost, not an error. `formula` is third. `spec_fn` is the best name that fails the requirement.
- **Optional, PR 2:** one line in `pack/context.md` mapping the words a model arrives with: Dafny `ghost function` and `predicate`, Verus `spec fn`, ACSL `logic`, Creusot `#[logic]` are `logic`; Dafny `lemma` and Verus `proof fn` are `lemma`.

Why 65% and not higher: `logic` is not a count noun, so the docs write "a logic function" where they write "a lemma"; and three of the four words start with `l`. *Judgment:* both are small. The first is how `ghost` already reads, and the second helps memory as much as it risks a misread (`lo`, `le`, `la`).

## 4. Edits to `SPEC_AND_PROOF.md`

**No rule, PR boundary or seed generation changes.**

- PR 0, 1a and 1b use today's `ghost_fn` spelling and are untouched.
- PR 2 adds `BF_LOGIC` where it said `BF_SPEC_FN`, and the report id is `logic@<file>:<row>`. Generations A and B are the same with the word swapped.
- The reserved-names lane derives its set from the code, so `logic` and `lemma` join it in whichever of the two PRs lands second. Both words have 0 binders in `src/`, `std/`, `tests/`, `docs/` and `issues/repros/`, so neither order needs a sweep.

The edits are scripted: `v92-probes/apply_plan_edits.py IN.md OUT.md`. Each hand edit asserts its old text occurs exactly once. It applies to the plan on develop `7bfc358e1` and on `wip/v0281-spec-proof-0` `104563153` (PR 0 rewords the status line). The results are `v92-probes/SPEC_AND_PROOF.develop.patch` and `SPEC_AND_PROOF.wip-spec-proof-0.patch`. Both edited files pass `yo fmt --check` with v0.2.80; the tree formatter was not run.

The hand edits, by section:

| Section | Old | New |
| --- | --- | --- |
| Title | `` `spec_fn` and `lemma` replace `ghost_fn` `` | `` `logic` and `lemma` replace `ghost_fn` `` |
| Status | after `("update the backlog directly with Fable's recommendation").` | add: ``The spec-function form is spelled `logic` by VERDICTS-92 (2026-11-27), which replaced VERDICTS-91's `spec_fn`; no rule changed.`` |
| §1, first bullet | ``**`spec_fn`**: a total function used in specifications.`` | ``**`logic`**: a total function used in specifications (in prose, a logic function).`` |
| §1, after "`assumed()` on a `lemma` is the one spelling of an axiom." | — | a new paragraph: ``The four words are one family: each is one lowercase noun with no suffix, like `struct`, `enum` and `trait`. `logic` defines, `lemma` proves and can be cited, `law` claims and cannot be cited, and `ghost` is the door. A later declaration form follows the same shape. A later statement (`assert_by`) follows `assert`.`` |
| §1, confidence table | ``The names `spec_fn` and `lemma` \| 70%`` | three rows: ``The name `logic` for the spec function (VERDICTS-92) \| 65%``; ``The spec function is not spelled `spec` \| 85%``; `` `lemma` keeps its name \| 90%`` |
| §2.4, last bullet | ``one word net: `spec_fn` and `lemma` in, `ghost_fn` out.`` | ``one word net: `logic` and `lemma` in, `ghost_fn` out. Neither word is bound anywhere in `src/`, `std/` or `tests/` (VERDICTS-92 §1), so the reservation needs no sweep.`` |
| §4.3, "Report id" | `` `spec@<file>:<row>` `` | `` `logic@<file>:<row>` `` |
| §8, PR 2 | `` `BF_SPEC_FN` ``, `` `spec@` `` | `` `BF_LOGIC` ``, `` `logic@` `` |
| §9, the Verus row | one row, `` `spec_fn` and `proof_fn` (Verus) `` | five rows: `spec_fn` with `lemma` (not one family); `spec` with `lemma` (§1 of this verdict); `def` or `defn`; `predicate` and `formula`; `proof_fn` with either spelling (the old row's reasons, plus ACSL, Why3 and VeriFast). Full text in the script |
| §10, question 1 | ``**The names.** `spec_fn` and `lemma` are recommended at 70%. …`` | ``**The names.** Closed by VERDICTS-92: `logic` (65%) and `lemma` (90%). If `logic` is unwelcome the second choice is `spec`, at the costs of §9; PR 2 then also renames the tree's 36 `spec` binders, and every diagnostic says "a `spec` function". No name changes a rule, a PR boundary or the seed gating.`` |

The mechanical pass, over everything else (52 occurrences on 45 lines): "a `spec_fn`" becomes "a `logic` function" (also after "A", "a recursive", "A non-recursive", "a one-parameter"); every other `spec_fn` becomes `logic`. That covers §3.1's heading and code, §3.4, §4.1 to §4.3, diagnostics 1 to 4, 9 and 12 to 15, §6's table and the `AGENTS.md` row, §7's generations and §10 questions 2 and 4. Three `spec_fn` remain on purpose, where the plan names the old spelling.

Outside the plan:

- `plans/ROADMAP.md:51`: `` `spec_fn` and `lemma` replace `ghost_fn` `` becomes `` `logic` and `lemma` replace `ghost_fn` ``.
- If `spec` is chosen instead: PR 2 gains the sweep of §1 (36 binders, 116 tokens, 11 files, plain renames in Generation A), and VERDICTS-78 PR 2 picks another name for `spec_begin`'s parameter.

## 5. Probes and what was not verified

`~/Workspace/Yo-wt/v0273/fable/v92-probes/`:

| File | Shows |
| --- | --- |
| `census.py WORD [--list]` | every identifier token equal to WORD in the `.yo` files of `origin/develop`, by kind. It counts block-comment text as code (one false `logic` token in `std/prelude.yo:739`) |
| `q01_field_method_label` | builtin names as field, method and trait-method labels work through `.` |
| `q02_param` | builtin names as a parameter, a local, a match binding and a pun work as values |
| `q03_trait_param` | a trait method parameter named after a builtin, copied by its impl |
| `q04_field_fn_call` | a local named `ghost` bound to a function is never called: the builtin wins |
| `apply_plan_edits.py`, the two `.patch` files | §4 |

Not verified:

- That models write or read `logic` better or worse than `spec_fn`. No model was run; the guessability column is judgment.
- Read today: ACSL's `logic`, `predicate` and `lemma` grammar terminals, Creusot's `#[logic]` and `#[logic(law)]`, and the Verus sentence. From memory: Why3's old `logic` keyword, and `lemma` in Dafny, Why3, VeriFast, Coq, Isabelle and Mathlib.
- The crate and Python counts are a sample of what is installed on this machine, and the parameter pattern also matches struct-literal fields.
- Which binders the reserved-names lane will hit. It has not started; `q01` to `q04` show today's behaviour, and the trait-parameter row is my expectation.

## 6. Summary for the maintainer

Renaming the tree's `spec` identifiers is cheap (36 binders and their 73 uses in 11 files, plus one struct field), so that is not the obstacle. The obstacle is the word: "spec" already names a contract clause, the `spec/` directory of laws that `yo init` scaffolds, the spec context of the plan and a format spec, and the function form is the one piece of that vocabulary that specifies nothing, so "a `spec` has no post-condition" would be a true diagnostic that reads false. Verus does not settle it, because Verus only ever writes `spec` as a modifier of `fn`. I recommend `logic`, giving the family `logic`, `lemma`, `law`, `ghost`: four bare nouns in the shape of `struct` and `trait`, with ACSL (`logic` beside `lemma`) and Creusot (`#[logic]`, `#[logic(law)]`) as precedent, zero binders in the tree and two in 992 crates against 184 for `spec`. `lemma` stays; it is the most widely shared proof keyword there is. Confidence is 65% on `logic`, 85% that it should not be `spec`, 90% that `lemma` stays. Nothing else in `SPEC_AND_PROOF.md` moves: same rules, same PRs, same two seed generations, and the plan edit is scripted and checked against both branches that carry it. If `logic` does not sit right, `spec` is the second choice at the costs above.
