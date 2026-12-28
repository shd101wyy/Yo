# Remove macros: no macro definitions, no quote layer, `derive` a compiler builtin

**Status: Landed: v0.2.85–v0.2.87 (RM-1 to RM-4); RM-5, the records, on 2026-12-16: this plan moved from `backlog/` to `reference/` (its D1–D15 are live decisions), and [`MACRO_POLICY`](../archive/MACRO_POLICY.md) and [`MACRO_AND_ISO_REMOVAL`](../archive/MACRO_AND_ISO_REMOVAL.md) to `archive/`. User derivation continues in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md).**

**Adopted 2026-12-06 (maintainer: M1, M2, M4–M6 as recommended; M3 amended: derivation stays extensible, planned in EXTENSIBLE_DERIVE). RM-1 landed 2026-12-06 (v0.2.85); RM-2 (RM-2a and RM-2b, seven traits, Generation A) landed 2026-12-07 for v0.2.86; RM-3 (Generation B) landed 2026-12-09 for v0.2.87 (§8 has its landed notes); RM-4 (the channel rename and its per-consumer audit, §3.4) landed 2026-12-10 for v0.2.87; RM-5 landed 2026-12-16. Re-decided the same day ([VERDICTS-99](../verdicts/VERDICTS-99.md)): the builtin `derive` stays over a closed list of **seven** traits (`Error` and JSON leave it), RM-2c is deleted, RM-3 also rewrites the `Error` and JSON derivations as written impls, and user derivation is a written `impl` whose body is a shape form (no one-word `derive(T, MyTrait)`).** The maintainer decided on 2026-12-05 to plan the full removal of macros (`quote`/`unquote` macro definitions and the `Pragma.AllowMacroDef` gate) so that `PHILOSOPHY.md` can say "No macros". This document is that plan (Fable 5.2), adopted whole on 2026-12-06. It **supersedes Part C of** [`MACRO_AND_ISO_REMOVAL`](../archive/MACRO_AND_ISO_REMOVAL.md) (C1–C4 and C6 never landed) and reverses [`MACRO_POLICY`](../archive/MACRO_POLICY.md) (2026-08-21, "keep, gate, shrink"). §11 is the decision record. One item is outside RM-1–RM-5: letting a user derive their own traits (D-M3, §3.5, Q1), planned in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md) (shape forms in v0.2.88–89; they do not gate the 0.3 freeze).

The fact base is `origin/develop` `3f0ed4b15` (2026-12-05, seed v0.2.83). Line numbers are from that tree and will drift; each PR re-runs its greps. Evidence labels: **measured** (counted or run today), **read** (from the source or a plan), **estimated**. The probes `p1`–`p6` and the timing probe ran on a develop-built v0.2.83 binary (`yo-e3d-271e3ef99`) with that tree's `std`; their sources are in the author's scratch directory `remove-macros-probes/` and are not in the tree.

Related: [`COMPTIME_METAPROGRAMMING_AUDIT`](../backlog/COMPTIME_METAPROGRAMMING_AUDIT.md) (the 2026-10-22 audit this plan amends in §5.2), [`DERIVE_TRAITS`](DERIVE_TRAITS.md), [`GENERIC_CONTRACT_MODEL`](GENERIC_CONTRACT_MODEL.md), [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) (E-5 touches the same contract code), [`SEED_VERSION_AUTOMATION`](../backlog/SEED_VERSION_AUTOMATION.md).

## 0. Summary

Yo has three layers that the word "macro" covers. This plan deletes all three, in two stages.

| Layer | What it is | Today | After |
| --- | --- | --- | --- |
| Macro definitions | A function whose signature has a `quote(p) : Expr` parameter or an `-> unquote(Expr)` return; its call site is replaced by the code it returns | Gated by `Pragma.AllowMacroDef`. No definition is left in `std/` or `src/`; six remain in tests | Deleted (RM-1). A coded error names the signature |
| The quote layer | `quote`, `unquote`, `unquote_splicing`, `gensym`, the `Expr` type, six `__yo_expr_*` builtins, `s.to_expr()`, `comptime_eval(s)` | Ungated. Its only real user is `derive` | Deleted (RM-3) |
| Derive rules | `derive_rule(Trait, f)`: a comptime function that returns the `impl` as an `Expr`, which the compiler evaluates at the `derive` call | Ten rules in `std`, written as string concatenation plus `.to_expr()` | `derive(T, Trait)` keeps its spelling and becomes a compiler builtin over a closed list of seven traits (RM-2; re-decided 2026-12-06, VERDICTS-99: `Error` and JSON leave the list). `derive_rule` is deleted (RM-3) |

Stage 1 (RM-1) is what the 2026-12-05 decision names. It is deletion only and needs no seed. Stage 2 (RM-2, RM-3) answers the question that decision left open, what `quote`, `unquote` and `Expr` become, and the maintainer adopted it on 2026-12-06 (M1): they go too, because a derive rule is a procedural macro in everything but name (§1). Stage 2 needs one seed boundary. Deleting `derive_rule` does not close user derivation: a trait outside the list gets a written `impl` whose body is a shape form, a reflection mechanism that is not a macro (no function receives or returns syntax; D-M3, §3.5, EXTENSIBLE_DERIVE RF-1).

Sizes (§4): the compiler loses about 3,600 lines and gains about 850 for the builtin derivations; `std` loses about 1,070; tests lose about 1,000.

## 1. Motivation

**Macro definitions have no users and still cost.** `std/` and `src/` define none (measured: the only signature left is the commented-out `fill` block at `std/prelude.yo:7058-7066`). The mechanism survives for six definitions in five test files, each of which exists to test the mechanism. It still costs: the registries and dispatch on every call path, a macro-site borrow rule, a contract rule for a `return` that an expansion writes (`check_contracted_macro_expansion`), and an open S2 (`issues/retired/a-macro-that-duplicates-an-fnonce-call-calls-it-twice.md`).

**The quote layer is a macro system with one registered entry point.** A derive rule receives a type and returns code that the compiler evaluates in the caller's scope. Three measured facts show it has a macro's problems:

- **It bypasses the unsafe gate.** A file with no `pragma(Pragma.AllowUnsafe)` takes an address and dereferences it through a rule's code string (`p4`, accepted today; `issues/fixed/2026-11-30-a-derive-rules-code-string-runs-raw-pointer-operations-in-a-safe-file.md`, S2, open).
- **It is unhygienic.** `derive(E, Error(...))` in a file that imports `Error` but not `Display` fails with `Variable "Display" not found`, pointing into `std/error.yo:167` (`p6`). The generated text names `Display` and resolves it in the caller's scope.
- **It is keyed by spelling.** `MyClone :: Clone; derive(P, MyClone);` fails with "trait 'MyClone' does not have a derive rule" (`p5`). The registry maps the trait's name as written to a rule (`src/evaluator/builtins/derive-rule.yo`, `g_derive_rules : HashMap(String, EvalValue)`), so the trait's identity plays no part.

**It is slow.** A rule is interpreted by CTFE, builds a string, parses it, and evaluates the result. Sixty three-variant enums with `derive(E, Clone, Eq(E))` add 9.6 s to `yo check` on the probe binary; the same sixty with both impls written by hand add 0.85 s (measured, two runs each: 17.3–17.5 s, 8.6 s, baseline 7.7–7.8 s; the probe binary is slow in absolute terms, the ratio is the finding). `src/`, `std/` and `tests/` together hold about 2,400 trait derivations (an approximate count, from a grep over each `derive(` call and the six lines after it: 1,260 `Clone`, 730 `Copy`, 174 `Eq`, 70 `Error`, 66 `Hash`, 49 `Debug`, 37 `Ord`, 29 `Default`, 19 JSON). `issues/fixed/derive-clone-costs-17-ms-per-type.md` (S3, fixed by RM-2) is the same finding.

**Nobody outside `std` uses it.** No file in `markdown-yo` or `hello-word-yo` contains `derive_rule`, `quote(`, `gensym(`, `.to_expr(`, `comptime_eval(` or `AllowMacroDef` (measured on the local clones). `comptime_eval` has one caller in the tree, a test. `macro_expand` has none.

**The principles point one way.** Models write Yo, so a second way to produce code is a second thing to get wrong and a second thing a reader must expand in their head. "Explicit over implicit" says the code that runs should be the code in the file. Formal verification wants every body to have one definition the verifier can read; §6 shows removal deletes a verifier rule and weakens nothing.

## 2. Inventory

### 2.1 Macro definitions (measured)

| Definition | Where | What it tests | Replacement |
| --- | --- | --- | --- |
| `fill` (commented out) | `std/prelude.yo:7058-7066` | Nothing. `Array.fill` is an ordinary function and `comptime_fill` a comptime function | Delete the comment block |
| `_recv_one` | `tests/async/channel.test.yo:417` | An `await` reached only through an expansion suspends the task | Delete the test and the file's pragma. The lowering channel's await walk stays covered by the `for` and `try` tests |
| `_return_if` | `tests/contracts-every-return.test.yo:16` | A `return` written by an expansion is checked against `ensures` | Delete the macro cases; the written-`return` cases stay |
| `_unwinding_handler` | `tests/contracts-every-return.test.yo:24` | An `unwind` handler written by an expansion is E0932 | Delete. E-5 deletes `unwind` itself; whichever lands first removes it |
| `return_if` | `tests/cli-cases/contracts-runtime-macro-early-return/` | The same rule at run time | Delete the case |
| `_drop_spelled_by_macro` | `tests/unsafe.test.yo:165` | `__yo_drop` is not spellable through an expansion | Delete the macro arm (RM-1) and the derive-rule arm (RM-3); the direct arm stays |
| `_lend_new` | `tests/origins/corpus/macro-ret-local.yo` | An expansion returning a borrow of its own local | Delete the row (`tests/origins/corpus.tsv`, `tests/origins/model-corpus.test.yo`) |

Two strings in `tests/internal/formatter.test.yo` (:502, :528) hold macro signatures as formatter input. The formatter only parses, so they survive every stage unchanged.

Stale pragma lines with no definition behind them: `std/prelude.yo:130` and `std/encoding/json.yo:39`.

### 2.2 Macro-shaped builtins

A builtin is macro-shaped when it takes an operand unevaluated or produces code. Most of these are the closed form set the language keeps.

| Builtin | Mechanism today | Fate |
| --- | --- | --- |
| `if(c, t, e)` | Parse-time desugar to `cond` (`desugar_if_calls`, landed 2026-08-21; prelude macro deleted in #374) | Stays, a builtin form |
| `for(xs, x => body)` | Parse-time desugar (#1727); the prelude macro went in #1953 | Stays |
| `try(e)` | Evaluator builtin; lowers through an internal template (`src/evaluator/builtins/try.yo`) | Stays |
| `cond`, `match`, `while`, `&&`, `\|\|`, `the`, `unsafe(...)`, `comptime_expect_error(body, msg)`, the contract forms (`requires`, `ensures`, `old`, `forall`, …) | Builtins that read an operand as written | Stay. None hands syntax to user code as a value |
| `derive(T, Trait…)` | Looks up a rule by the trait's spelling, calls it under CTFE, evaluates the returned `Expr` at the call site | Surface stays. The implementation becomes builtin derivations (§3.3) |
| `derive_rule(Trait, f)` | Registers `f` under the trait's spelled name | Deleted (RM-3); user derivation returns as shape forms, a written `impl` whose body is a form, not as a rule (§3.5, EXTENSIBLE_DERIVE) |
| `quote(e)`, `unquote(x)`, `unquote_splicing(xs)` | Build `Expr` values (`builtins/quote.yo`) | Deleted (RM-3) |
| `gensym(prefix)` | Mints a fresh identifier `Expr` | Deleted (RM-3) |
| `macro_expand(e)` | Shows an expansion; no caller anywhere | Deleted (RM-1) |
| `comptime_eval(s)` | Parses a string and evaluates it in the caller's scope; one caller, a test | Deleted (RM-3) |
| `s.to_expr()`, `TypeFieldInfo.to_expr`, `FieldInfo.to_expr` | `__yo_comptime_string_to_expr` | Deleted (RM-3) |
| `Expr.is_atom`, `is_fn_call`, `get_callee`, `get_args`, `cons`, `==`, `to_comptime_string` | The six `__yo_expr_*` builtins | Deleted (RM-3) |
| `Type.join_fields`, `Type.map_variants` | Fold a type's fields or variants into an `Expr` | Deleted (RM-3) |

Type reflection that yields values or types is not macro-shaped and stays whole: `Type.get_info`, `TypeInfo`, `Type.get_struct_fields`, `Type.get_enum_variants`, `Type.impls`, `ComptimeList`, `comptime_assert`.

### 2.3 The ten derive rules (lines measured, uses approximate)

| Trait | Rule | Lines | Uses in `src` + `std` + `tests` |
| --- | --- | --- | --- |
| `Eq`, `Clone`, `Copy`, `Hash`, `Ord`, `Default` | `std/prelude.yo:8660-9345`, with `DeriveContext` and the `__s2`–`__s5` string helpers | 686 | 2,296 |
| `Debug` | `std/fmt/display.yo:946-1073` | 128 | 49 |
| `Error` | `std/error.yo:60-174` | 115 | 70 |
| `ToJson`, `FromJson` | `std/encoding/json.yo:1872-1946` | 75 | 19, all in tests |

Every rule but `Eq`'s struct arm builds its body as a `comptime_str` and parses it with `.to_expr()`. `quote` supplies only the outer `impl(...)` wrapper.

User rules in the tree: eight registrations in `tests/derive.test.yo`, one in `tests/unsafe.test.yo`, two cli-case fixtures (`check-derive-rule-error-reaches-the-user`, `ftt-stub-names-itself-before-aborting`), and the examples in `docs/*/DERIVE_TRAITS.md` and `TYPE_REFLECTION.md`.

### 2.4 Compiler machinery

Macro definitions (RM-1):

| Piece | Site |
| --- | --- |
| Registries and re-keying | `src/evaluator/types/function.yo:126-232`, cleanup `:6871-6873`, exports `:6924-6930` |
| Signature flags | The `quote(name)` parameter modifier and `-> unquote(...)` return in `types/function.yo` (`:4966-5090`, `:5339-5571`) |
| The gate | `types/function.yo:6017-6043`; `is_macro_def_capable_file` (`src/evaluator/memory-safety.yo:601`); the variant at `std/prelude.yo:81-86`; `src/evaluator/builtins/pragma.yo:39`, `:169-177` |
| Call dispatch | `src/evaluator/calls/function.yo`: `MACRO_DISPATCH_ENABLED` `:172`, `fv_is_macro` `:14797`, quoted-argument binding `:14884-14915`, the force-execute flags `:16372-16395`, the unquote-return splice `:16402-16460`, the quoted variadic `:16104`; `calls/function-type.yo:1943`; `calls/comptime-fn.yo:942` |
| `macro_expand` | `src/evaluator/builtins/macro-expand.yo` (292 lines), `BF_MACRO_EXPAND` (`src/expr.yo:158`, `:629`, `:1885`), the arm at `exprs/dispatch.yo:1098` |
| Macro-site borrow rule | `src/evaluator/utils.yo`: `g_lb_macro_sites`, `LocalBorrowMacroSite`, `_lb_macro_site_of`, `local_borrow_enter_macro_site`, `local_borrow_leave_macro_site` |
| Contract rule | `check_contracted_macro_expansion` and the `through_macro` arms (`src/evaluator/builtins/contracts.yo:3646-3660`, `:3973`, `:4006-4026`) |
| Codegen suppression | `_any_expr_param` (`src/codegen/functions/collection.yo:365`), `src/codegen/functions/declarations.yo:306` |

The quote layer and derive rules (RM-3):

| Piece | Site | Lines |
| --- | --- | --- |
| `quote`, `unquote`, `unquote_splicing` | `src/evaluator/builtins/quote.yo` | 275 |
| `gensym` | `src/evaluator/builtins/gensym.yo` | 163 |
| `__yo_expr_*` | `src/evaluator/builtins/expr-fns.yo` | 659 |
| `derive_rule` and its registries | `src/evaluator/builtins/derive-rule.yo` | 177 |
| `comptime_eval`, `__yo_comptime_string_to_expr`, `__yo_type_join_fields`, `__yo_type_map_variants` | `src/evaluator/builtins/type-fns.yo:1411-2172` | 762 |
| Rule calling and `DeriveContext` binding | `src/evaluator/builtins/derive.yo:184-460` | about 280 |
| `EvalValue.ExprVal`, the `Expr` type (`t_expr_t`, `is_expr_type`) | 45 and 73 references across about 25 files | about 150 (estimated) |
| `COMPTIME_STRING_CODE_PATH` and the "user-written code string" branch of `is_compiler_synthesized_code` | `src/expr.yo:192-195`, `src/evaluator/memory-safety.yo` | small |

### 2.5 The lowering channel stays

`ExprInfo.macro_expansion` and the durable table `g_macro_expansions` were named after macros and were not a macro mechanism (RM-4 renamed them, §3.4). Nine non-macro lowerings write them (read): `try` (`builtins/try.yo:268`), the `Copy` clone (`calls/function.yo:1426`), the structural clone (`utils/closure.yo:1684`), pointer and numeric casts (`calls/pointer-type.yo:185`, `calls/numeric-type.yo:474`), a rewritten assignment (`exprs/assignment.yo:2187`), match-arm tests (`exprs/match.yo:2035`), and the borrow pin (`exprs/initialization-assignment.yo:792`, `:1777`, `:1920`). The macro splice at `calls/function.yo:16438-16444` is the tenth writer and the only one RM-1 removes. `git grep -c macro_expansion -- src` gives 164 lines in 27 files, the verifier's ten included. RM-4 renames the channel; it does not shrink it.

## 3. Design

### 3.1 Macro definitions: deleted

A parameter modifier `quote(name)` and a return `-> unquote(T)` are no longer part of a function signature. Writing either is one coded error (D2). `Pragma.AllowMacroDef` is deleted from the enum, so a file that still declares it gets the ordinary unknown-variant error. Nothing replaces the mechanism:

- A value computed from arguments is a function.
- An operand that must not be evaluated unless needed is a closure parameter, or a `cond` or `match` arm at the call site.
- A new control form is a builtin, added to the compiler with a plan.

### 3.2 `quote`, `unquote`, `Expr`: deleted, not kept for reflection

The layer is deleted whole (D5). Keeping `Expr` "for reflection only" has no consumer: once `derive_rule` and macro definitions are gone, an `Expr` value cannot become code, and nothing in the tree inspects syntax for any other purpose. An inert value type with six builtins and a 275-line constructor is surface a model will reach for and then find leads nowhere.

After RM-3, `quote`, `unquote`, `unquote_splicing`, `gensym`, `Expr`, `ExprList`, `derive_rule`, `DeriveContext`, `comptime_eval` and `macro_expand` are ordinary unbound names, as `ghost_fn` became in #2266. The unbound-name hint table (`src/diagnostics.yo`, beside the `vec` hint at `:825`) gains one line for them: Yo has no macros, and `yo explain` on the D2 code says what to write. The hint for `derive_rule` says: write the `impl`. The hint names only what exists when it ships: RF-1 extends it to "write the `impl` with a shape form" (EXTENSIBLE_DERIVE). It never claims user derivation is impossible (§3.5).

### 3.3 `derive` is a compiler builtin over a closed list

**Surface: unchanged for the listed traits.** Every `derive(...)` call of a listed trait keeps compiling as written, including `derive(generic(T : Type), where(T <: Clone), Wrapper(T), Clone)`. No `yo fix` is needed (D10). The 29 `Error` and 6 JSON derivations are rewritten as written impls by RM-3 (re-decided 2026-12-06, VERDICTS-99 Q3, Q4).

**The list (D7).** Seven traits: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (prelude); `Debug` (`std/fmt`). `derive(T, X)` for any other trait is a coded error that says to write the `impl`. (Re-decided 2026-12-06, VERDICTS-99: `Error`, `ToJson` and `FromJson` were on the list as first adopted.)

**Identity, not spelling (D8).** `derive` evaluates the trait argument to the trait value and matches it against a table of (canonical defining module, declared name) pairs. The prelude half has a precedent, `_is_prelude_trait_named` (`src/evaluator/trait-checking.yo:2404`), which already identifies `Copy`, `Clone` and `Drop` this way; the one trait outside the prelude (`Debug`) extends it to one more std module (`std/fmt`). `MyClone :: Clone; derive(P, MyClone);` works; a user trait that happens to be named `Hash` is not mistaken for std's. Module paths are canonicalized before comparison (the AGENTS.md pitfall).

**Structure (D-M3).** The builtin is one entry point: `derive` resolves the trait's identity (D8) and indexes the closed table of seven compiler generators. Each generator takes the type's reflected shape (`Type.get_info` data: fields, variants, their types) and returns the `impl` as the internal template's tokens. The list is closed. The seven generators share one field and variant walker, which stays because the shape forms of [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md) RF-1 lower through it. (Re-decided 2026-12-06, VERDICTS-99: the entry point no longer selects a *derivation source*; RF-2's second source is parked.)

**Generation (D9).** Each derivation is compiler code that reads the type's fields or variants and builds the `impl` from an internal template, the way `try` does today (`generate_expr_from_code` plus `_retoken`, `builtins/try.yo:240-324`). Three properties follow that a rule could not have:

- The template is compiler-synthesized `auto-generated://` code, the same class as a synthesized drop. With `s.to_expr()` and `comptime_eval` gone, no `auto-generated://` code is user-written, and the "comptime string" pseudo-path is deleted. This closes the S2 of `p4` by construction.
- Std names the template uses (`Formatter`, `Hasher`, `Ordering`, …) are bound in a frame the builtin pushes over the caller's scope, under hidden names. The caller needs no import and cannot capture them. `p6`'s reproducer is a `derive(E, Error(…))`, which has no form left after RM-3.
- Tokens are re-anchored at the `derive` call and the field or variant concerned. A failure reads "field `children` of `Node` does not implement `Hash`" at the user's line, not a printout of generated text pointing into the prelude.

**`Error`: not derived.** Void (re-decided 2026-12-06, VERDICTS-99 Q3; D11 and Q4 are void). An error enum writes its `Display` impl and `impl(E, Error())`; the written `match` names the payload fields the message uses, and a new variant or payload field is caught (E0607, E0626). RM-3 rewrites the 29 `derive(E, Error(…))` sites this way. As first adopted, `Error`'s arms were a builtin form of RM-2c.

**What a user writes for their own trait.** The `impl`, beside the type:

```yo ignore
// Before: a rule registered once, then `derive(P, Area);` per type.
// After: the impl is the code.
impl(P, Area(area : (self -> (self.w * self.h))));
```

A comptime function over a reflected type remains the tool for anything that computes a value or a type from a type's shape (a field count, a layout check, a type constructor). It cannot produce a per-field body, and this plan adds nothing that can. The written `impl` is the answer, and from EXTENSIBLE_DERIVE RF-1 its body can be a shape form (§3.5, [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md)).

### 3.4 The lowering channel is renamed

`ExprInfo.macro_expansion` becomes `lowered_to`, `g_macro_expansions` becomes `g_lowerings`, `record_macro_expansion` and `lookup_macro_expansion` become `record_lowering` and `lookup_lowering`. `LocalBorrowInfo.macro_site`, which the `for` desugar already shares, becomes `desugar_site`; `mark_macro_pattern_binding` (`src/env.yo:1410`) becomes `mark_desugar_pattern_binding`. The consumers keep following the channel (D4). This is `MACRO_AND_ISO_REMOVAL` C3 and C4 unchanged.

**Landed (RM-4, 2026-12-10).** The rename is exactly the one above, plus the names that carried the old word: `ExprInfo.lowered_to`, `g_lowerings`, `record_lowering`, `lookup_lowering`, `expr_info_lowered_to`, `expr_info_set_lowered_to`, `LocalBorrowInfo.desugar_site`, `mark_desugar_pattern_binding`, `is_desugar_pattern_binding`, `g_desugar_pattern_binding_ids`, `is_desugar_elem`, `check_contracted_lowering` (RM-1's landed note), the detector flag `follow_lowerings` and the verifier's `_recorded_lowering`. Comments in the consumers say "lowering" where they said "macro expansion". The C emitted for `src/main.yo` is identical before and after, modulo those names. The channel did not shrink: its nine writers (a `record_lowering` plus an `expr_info_set_lowered_to`, or the set alone for the match-arm tests and the borrow pin) and its 16 reading files stay.

**Per-consumer audit** (`MACRO_AND_ISO_REMOVAL` C4: a consumer leaves the channel only if it follows it for macro expansions alone). After RM-1 no macro writes the channel, and `if(...)` is a `cond` before the evaluator runs (`desugar_program_if_calls`), so every remaining entry is written by one of the nine lowerings. Each consumer below sees at least one of them, so all keep following (D4):

| Consumer | What it reads the channel for | Lowerings it must see | Verdict |
| --- | --- | --- | --- |
| `codegen/exprs/generation.yo` | The emission dispatch: a call with a lowering is generated as that node, per-expression first, durable table as fallback | casts, clones, `try`, rewritten assignment | Keeps (authoritative) |
| `codegen/exprs/init-assignment.yo` | The object expression a pinned binding holds | the borrow pin | Keeps |
| `codegen/exprs/other-fn-call.yo` | Whether an operand names a variable, lowerings included | any | Keeps |
| `codegen/functions/collection.yo`, `codegen/types/collection.yo` | The collectors must walk the node codegen emits, or its functions and capture structs are never declared | casts, clones, match-arm tests | Keeps |
| `codegen/exprs/async.yo`, `codegen/async/state-code-gen.yo`, `codegen/async/state-machine.yo` | The async state machine's walks (await expressions, runtime need, live ranges) follow what codegen emits | `try`, casts, clones | Keeps |
| `evaluator/exprs/begin.yo` | The dup/drop optimizer's walks (assigned-name, loop exit, implicit-copy scan) | clones, `try`, assignment | Keeps (the dup/drop emit-diff gate) |
| `evaluator/effects/mutation-summary.yo` | The M3 mutation walks, eight reads | clones, `try`, assignment | Keeps |
| `evaluator/calls/function.yo` | Future-value leaves, `&mut` lend and loan access scans | `try`, clones, casts | Keeps |
| `evaluator/utils.yo` | Origins of a lowered call (`_origin_of_into`) and the roots a borrowing future holds | `try`, clones | Keeps |
| `evaluator/builtins/contracts.yo` | The callsite-contract walk | `try`, clones | Keeps |
| `evaluator/shared/suspension-analysis.yo`, `evaluator/async/await-analysis.yo` | Suspension points that only a lowering contains | `try` | Keeps |
| `expr-traversal.yo` | Await and loop walks over raw trees that must find an await inside a lowering | `try` | Keeps |
| `verifier/vc.yo` | Its reads: task-call edges, the havoc set, loop annotations of a desugared `for`, the `return` rule, the frame scan | `try`, clones, `for` (the desugar's loop) | Keeps |
| `env.yo`, `evaluator/utils.yo` (`desugar_site`) | Not the channel: the binding and borrow marks the `for` desugar shares, renamed with it | `for` | Renamed only |

Two vestiges the rename does not touch, recorded for the plan that next shrinks the channel: the `"if"` arm of `follow_expansion` in `suspension-analysis.yo` and the `"if"` entry in `mutation-summary.yo`'s head list are unreachable now that the parser lowers `if`, and `follow_lowerings` is `true` at its one production construction (`await-analysis.yo`) and `false` only in `tests/internal` constructions, so the flag and the `"if"` arm can go together.

### 3.5 Derivation stays extensible: shape forms (D-M3)

The maintainer's 2026-12-06 ruling on M3 is "closed list now, but keep derivation extensible". The closed list (D7) stays closed; a user derives their own trait without a compiler change by a written `impl` whose body is a shape form (re-decided 2026-12-06, VERDICTS-99: the one-word `derive(T, MyTrait)` is not planned). The mechanism is **reflection, not macros**: no function receives syntax and none returns syntax to be compiled, so the "No macros" sentence (§9.1) stays true. This plan adds no part of it and forecloses none of it. A Fable design round the same day settled the shape in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md).

**Status: planned in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md) (RF-1a and RF-1b shape forms, firm for v0.2.88 and v0.2.89; they do not gate the 0.3 freeze). The one-word `derive(T, MyTrait)` (RF-2, [`RF2_USER_DERIVE`](../backlog/RF2_USER_DERIVE.md)) is a parked design record with no release (VERDICTS-99).** The problem was the one Fable raised against Q1 in this plan: reflective field access (a field chosen by a computed name, a loop unrolled over the fields) is checked *per instantiation*, because the body's use of `T` depends on which type `T` is, and [`GENERIC_CONTRACT_MODEL`](GENERIC_CONTRACT_MODEL.md) GCM-3 (v0.2.87) removes exactly that. The answer is not `duck(T)`, which is contagious and brings the per-instantiation errors back:

- **Shape forms (RF-1).** A builtin form unrolls over the fields of a value at a site where the type's shape is known and calls one bounded generic helper per field, checked once at its definition; a type opts in with a written `impl` whose body is the form. Errors are at the `impl`, naming the field.
- **A typed field-iteration builtin.** Iterating `T`'s fields is a form whose per-field operations are checked at definition under a bound such as "each field's type implements the trait being derived". More machinery, errors at the definition.
- **One-word `derive` of a user trait (RF-2): not planned.** Parked as a design record ([`RF2_USER_DERIVE`](../backlog/RF2_USER_DERIVE.md)), reopened only when a named real trait with many implementing types shows the one-line shape-form impl is too heavy (VERDICTS-99). Whatever reopens it keeps these constraints: output is an `impl` the compiler checks like a written one (§6); std names are hygienic (D9); the unsafe gate cannot be bypassed (`p4`); trait identity, not spelling (D8); one definition the verifier can read.

What RM-2 and RM-3 owe this item: one field and variant walker shared by the seven generators (RM-2), no deletion of the type reflection family `Type.get_info`, `TypeInfo`, `Type.get_struct_fields`, `Type.get_enum_variants` (D13), and a `DERIVE_TRAITS` chapter that says "write the `impl`" for a trait outside the list. The unbound-name hint for `derive_rule` (§3.2) points a user to the written `impl` (with a shape form from EXTENSIBLE_DERIVE RF-1). It does not say that user derivation can never exist.

## 4. What is deleted, and how much

| | Deleted | Added | Basis |
| --- | --- | --- | --- |
| RM-1, `src/` | about 1,200 | about 40 (the D2 error) | `macro-expand.yo` 292 measured; the rest estimated from the §2.4 ranges |
| RM-1, `std/` and tests | about 110 | 0 | The variant and its doc comment, two pragma lines, the `fill` comment, six test definitions and their cases, one cli-case, one corpus row |
| RM-2, `src/` | 0 | about 850 | Estimated from the 1,004 lines of rules it replaces; RM-2c (about +250) is deleted (VERDICTS-99) |
| RM-3, `src/` | about 2,450 | about 20 (hints) | 2,036 measured as whole files and blocks; the rest estimated |
| RM-3, `std/` | about 1,070 | 0 | 1,004 measured (the rules), plus `Expr`'s impls (`std/prelude.yo:7858-7895`), `to_expr` ×3, `join_fields`, `map_variants` |
| RM-3, tests | about 1,000 | about 100, plus the written `Error` and JSON impls | `tests/internal/quote-macro-eval.test.yo` (186), `macro-helpers.test.yo` (280), `ast-reflection.test.yo` (233) deleted; the rule cases of `tests/derive.test.yo` (about 250 of 1,143) deleted or rewritten as written impls |
| RM-4, `src/` | 0 net | 0 net | A rename over 164 lines in 27 files |

Net: `src/` about −2,750, `std/` about −1,070, tests about −1,000. RM-3 also writes out the 29 `Error` and 6 JSON derivations, about +100 lines for `Error` across `std` and tests (estimated, VERDICTS-99 §4.2).

## 5. Interactions

### 5.1 `derive`

Covered in §3.3. Behaviours that change on purpose and are release-noted: a trait alias derives (D8), and `Error`, `ToJson` and `FromJson` are no longer derivable (written impls, VERDICTS-99). `pack/context.md:91` and `:368-369` describe the `Error` rule and are corrected in RM-3. The "Rule Lookup Order" of `DERIVE_TRAITS.md`, including its second step (a trait argument that evaluates to a comptime function), is deleted.

### 5.2 CTFE and `COMPTIME_METAPROGRAMMING_AUDIT`

CTFE itself is untouched: macro calls ran on the ordinary engine, and RM-1 removes only the three hooks around it. RM-1 also removes the exemption that made macro bodies execute during every overload trial (`calls/comptime-fn.yo:942`).

The audit's verdict stands (no capability Yo wants is lost) and three of its statements change:

- Its invariant "Exprs are data; two doors make code" becomes "no value becomes code": both doors (`derive_rule`, `comptime_eval`) are deleted.
- Its item C3 (AST constructors `Expr.make_atom`, `Expr.make_call`, provenance) is withdrawn. Its C1 loses the `__s2`–`__s5` motivation and keeps the rest. C2, C4, C5 and later are unaffected.
- Its §4 demonstration, a Lisp with its own macros running inside comptime, is unaffected: the guest's syntax is the guest's own data, not `Expr`.

### 5.3 LSP, formatter, editor grammars

- **LSP:** `quote` and `gensym` leave the keyword list (`src/lsp/completion.yo:140-141`). The `tests/cli-cases/lsp-analysis-resilience` golden loses `Expr`, `ExprList`, `DeriveContext`, `to_expr`, `join_fields` and `map_variants`; re-record after reading the diff.
- **Formatter:** no change. It works on tokens and has no quote-specific path (read). Fixtures 33–36 under `tests/internal/formatter_fixtures/` still parse and stay.
- **Lexer:** the two removed-operator messages (`src/lexer.yo:48-49`) tell the user to write `unquote(x)`. They are reworded in RM-3 to a plain "`#` is not an operator".
- **Grammars:** `vscode-extension/syntaxes/yo.tmLanguage.json:156` and `:178` and `yo.vim` drop `quote`, `unquote`, `unquote_splicing`, `gensym`, `derive_rule`, `macro_expand` and `comptime_eval`.

### 5.4 `yo fix`

None. A file cannot hold a macro definition without the pragma, and no file outside this repository's tests has one. The derive surface of the seven listed traits does not change; the tree's `Error` and JSON derivations are rewritten by hand in RM-3. The tree's own fixtures are rewritten by hand in the PR that breaks them.

### 5.5 Docs, pack, instructions

Docs describe only current features, in both languages:

- `docs/*/CTFE.md`: the "Meta-programming" and "Macro functions" sections (en `:341-405`) are deleted.
- `docs/*/SYNTAX.md` (en `:343-360`, `:459-468`) still shows a prelude `if` macro and calls `for` a macro. Both are already false; RM-1 rewrites them as builtin forms.
- `docs/*/DERIVE_TRAITS.md`: the `derive_rule` chapter (en `:205-332`) is replaced by the list of derivable traits and "write the `impl` for any other trait" (D-M3 plans shape forms for a user trait in EXTENSIBLE_DERIVE; the chapter describes only what exists). `TYPE_REFLECTION.md` loses "Using with derive_rule", `Type.join_fields` and `Type.map_variants`.
- `GRAMMAR.md` (`:158-159`, `:276`, `:285`), `DATA_TYPES.md:43` (`Expr`), `MEMORY_SAFETY.md:50`, `FORMAL_VERIFICATION.md:626`, `INLINE_ASSEMBLY.md`, `THREAD_SAFETY.md`, `BUILD_SYSTEM.md`, `INDEX.md`: each "macro" hit is reviewed by hand ("macro" also names C macros).
- `docs/about/*/PHILOSOPHY.md`: §9.
- `pack/context.md`, `.github/instructions/yo-syntax.instructions.md` (`:51-54`, `:314`, `:1206`), `yo-design.instructions.md:182`, and AGENTS.md's "Macros are gated" bullet, its `macro_expansion` pitfall and its historical-names table.
- Records: `MACRO_POLICY.md` and `MACRO_AND_ISO_REMOVAL.md` move to `plans/archive/` with a banner naming this plan; `plans/README.md:62` and `POST_VBD_PLAN.md:36` (which already says macros are deleted) are corrected.

### 5.6 Open issues

| Issue | Outcome |
| --- | --- |
| `issues/fixed/2026-11-30-a-derive-rules-code-string-runs-raw-pointer-operations-in-a-safe-file.md` (S2) | Fixed by RM-3; its reproducer becomes a test that the names are unbound |
| `issues/fixed/derive-clone-costs-17-ms-per-type.md` (S3) | Fixed by RM-2 (2026-12-08): the measurement gate holds |
| `issues/retired/derive-body-field-name-collides-with-a-builtin-type.md` (S2) | Retired at RM-3 (re-decided 2026-12-06, VERDICTS-99): its reproducer is a `derive(E, Error(…))`, which has no form left. RM-2a keeps a field named `unit` as a test of the seven |
| `issues/retired/a-macro-that-duplicates-an-fnonce-call-calls-it-twice.md` (S2) | Retired by RM-3: no user path can place one argument twice. RM-3 carries a probe that the `for` and `try` lowerings do not either |
| `issues/retired/yo-self-dup-eval-inside-macro-generated-body-corrupts-module-eval.md` (S2) | Stays open, retitled without "macro": the fragility is a nested evaluation inside a derive-generated body, and derived bodies remain |

## 6. Verification impact

Removal weakens nothing and deletes one rule.

- **Deleted:** the rule that a `return` or an unwinding handler written by an expansion counts as written in the contracted body (`check_contracted_macro_expansion`; `FORMAL_VERIFICATION.md:626`). With no expansions, every exit of a contracted body is in the body's own text.
- **Unchanged:** the verifier follows the lowering channel in ten places (`src/verifier/vc.yo`) for `for`, `try` and clone lowerings. RM-4 renames those reads. The `tests/internal/verifier*.test.yo` files and `yo verify ./tests/spec` gate it.
- **Unchanged:** a derived `impl` is verified as the ordinary code it is. The builtin generates the same bodies the rules do (RM-2's emit-diff gate), so no proof outcome may move; RM-2 runs `yo verify ./std/collections --format json` and `./tests/spec` before and after and requires identical per-function outcomes.
- **Stronger by construction:** unsafe operations can no longer enter a safe file through generated code, so "this file has no `AllowUnsafe`" means what it says to the verifier's trust model.
- **Opened, not taken:** a builtin derivation has a fixed meaning, so the verifier could later assume laws for it (`Eq` reflexive and symmetric, `x.clone() == x`) without reading the body. That belongs to GCM-4 and is not part of this plan: a planned item there, filed when RM-3 lands ([`GENERIC_CONTRACT_MODEL`](GENERIC_CONTRACT_MODEL.md) GCM-4; Q5).

`GENERIC_CONTRACT_MODEL.md:26` ("A `derive` rule's quoted code is checked when spliced") becomes "a derived `impl` is checked like a written one". Under GCM-3 a `derive` on a generic type whose `where` clause misses a bound is a definition-time error, reported at the `derive` call.

## 7. Decisions

| # | Decision | Status |
| --- | --- | --- |
| **D1** | Macro definitions are deleted: the `quote(p)` parameter, the `-> unquote(T)` return, `Pragma.AllowMacroDef`, the registries, the dispatch, `macro_expand`. No replacement mechanism | Decided (maintainer, 2026-12-05) |
| **D2** | A macro signature is one coded error in the syntax band (E0011 if still free at landing; E0010 is taken), with `yo explain` text in both languages and a cli-case. It is permanent: a diagnostic for a thing models will try, not a compatibility shim | Decided (maintainer, 2026-12-06: M6) |
| **D3** | No `yo fix` migration at any stage | Proposed |
| **D4** | The lowering channel stays and is renamed (§3.4); every consumer keeps following it | Proposed (as `MACRO_AND_ISO_REMOVAL` C3/C4) |
| **D5** | The quote layer is deleted whole: `quote`, `unquote`, `unquote_splicing`, `gensym`, `Expr`, `ExprList`, the `__yo_expr_*` builtins, `to_expr`, `Type.join_fields`, `Type.map_variants`, `comptime_eval`. Their names become unbound | Decided (maintainer, 2026-12-06: M1) |
| **D6** | `derive_rule` and `DeriveContext` are deleted. A trait outside the list is implemented by a written `impl`; from EXTENSIBLE_DERIVE RF-1 its body can be a shape form | Decided (maintainer, 2026-12-06: M1, M3 amended); re-decided 2026-12-06, VERDICTS-99: no RF-2 stage |
| **D7** | The derivable list is closed: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (prelude) and `Debug` (`std/fmt`). Adding one is a compiler change with a plan | Decided (maintainer, 2026-12-06: M2); re-decided 2026-12-06, VERDICTS-99: seven traits (`Error`, `ToJson`, `FromJson` leave the first-adopted ten); the list is closed, no RF-2 |
| **D8** | `derive` resolves the trait by identity (canonical defining module and name), not by the spelling at the call. One trait is outside the prelude (`Debug`, one module) | Proposed; the list re-decided 2026-12-06, VERDICTS-99 |
| **D9** | A derivation is compiler-synthesized code built from an internal template, with std names bound hygienically and tokens anchored at the `derive` call | Proposed |
| **D10** | The `derive` surface does not change, the generic and `where` forms included | Proposed |
| **D11** | `Error`'s arms keep their spelling and are defined as arms of a `match` on `self` with payload fields bound by name | **Void** (re-decided 2026-12-06, VERDICTS-99 Q3): `Error` leaves the list; an error enum writes its `Display` impl and `impl(E, Error())` |
| **D12** | RM-2 is Generation A (the builtin wins for the seven traits; `std` keeps its rules for the seed) and RM-3 is Generation B (after `SEED_VERSION` carries RM-2). During Generation A an environment knob selects the rules for the emit-diff; RM-3 deletes the knob | Proposed |
| **D13** | Type reflection (`Type.get_info` and its family) is unchanged. This plan adds no field access by a computed name and no unrolled loop over fields; D-M3 plans typed shape forms instead (EXTENSIBLE_DERIVE) | Proposed; see D-M3, Q1 |
| **D-M3** | Derivation stays extensible. A user derives their own trait with a written `impl` whose body is a shape form (RF-1, v0.2.88–89), by reflection and not macros, planned in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md). The seven generators share one field and variant walker that the shape forms reuse (§3.3). RF-1 does not gate the 0.3 freeze | Decided (maintainer, 2026-12-06); re-decided 2026-12-06, VERDICTS-99: no one-word `derive(T, MyTrait)` (RF-2 parked) |
| **D14** | The "No macros" sentence enters `PHILOSOPHY.md` once, in the PR that lands RM-3 | Decided (maintainer, 2026-12-06: M5) |
| **D15** | A `derive` written outside the declaring module (and its same-directory siblings) of a type that has a `_`-private field is E0405 at the `derive`, naming the field. It was accepted until RM-2 (`issues/fixed/2026-12-06-derive-reads-and-builds-a-type-s-private-fields-from-another-module.md`) | Decided (maintainer, 2026-12-06: [`RF2_USER_DERIVE`](../backlog/RF2_USER_DERIVE.md) M-h); unchanged by VERDICTS-99, landed with RM-2 (2026-12-07). Since v0.2.97 a sibling may not derive either: E0642 ([`TRAIT_COHERENCE`](TRAIT_COHERENCE.md) rule 5) |

## 8. Staged PRs

Each PR merges on its Tier 1 and follows `.github/pull_request_template.md`. Heavy steps take a heavy-lock slot.

| PR | Content | Size | Depends on | Seed gate |
| --- | --- | --- | --- | --- |
| **RM-0** | This plan into `plans/reference/REMOVE_MACROS.md`; `MACRO_AND_ISO_REMOVAL` Part C marked superseded; `COMPTIME_METAPROGRAMMING_AUDIT` amended (§5.2); the roadmap line | S, docs | The M1–M6 rulings | None |
| **RM-1** (landed 2026-12-06, v0.2.85) | Macro definitions out: everything in §2.4's first table; the D2 error; the six test definitions (§2.1); `std`'s variant, two pragma lines and the `fill` comment; docs `CTFE.md` "Macro functions", `SYNTAX.md`, the instructions. Landed notes for the later stages: `check_contracted_macro_expansion` and `inherit_contracted_site` stay, because `try`'s lowering (`src/evaluator/builtins/try.yo`) uses them (RM-4 renames them); E0011 says Yo has no macro functions and does not claim "no macros", which is true only after RM-3 | M (about −1,300) | RM-0 | None. `std` and `src` define no macro, so the v0.2.83 seed builds the tree with the variant gone (the seed reads the pragma by AST shape and never sees it) |
| **RM-2a** (landed 2026-12-07 with RM-2b, v0.2.86) | Builtin derivations for `Copy`, `Clone`, `Eq`, `Default`; the trait-identity table (D8); the hygienic frame (D9); the privacy check at the `derive` (D15); a test that a field named `unit` derives; the Generation A knob | L (about +500) | None (parallel to RM-1) | None to land. It must ship in a release before RM-3 |
| **RM-2b** (landed 2026-12-07, v0.2.86) | `Hash`, `Ord`, `Debug`. Landed notes for RM-3: the knob is `YO_DERIVE_RULES=1`; the hidden std names are `__yo_derive_Ordering`, `__yo_derive_Hasher` and `__yo_derive_Default`, bound once per scope from the prelude's binding; a user trait spelled like one of the seven is rejected at the `derive` (std's rule for that spelling no longer runs on it); `Error`, `ToJson`, `FromJson` and a test's `derive_rule` still go through rules | M (about +350) | RM-2a | Same |
| **RM-3** (landed 2026-12-09, v0.2.87) | Generation B: `std` deletes its ten rules, `DeriveContext`, `Expr`'s impls, `to_expr`, `join_fields`, `map_variants`; the compiler deletes §2.4's second table and the knob; unbound-name hints; the 29 `Error` derivations and the 6 JSON derivations rewritten as written impls (VERDICTS-99); tests and docs of §4 and §5; the `PHILOSOPHY.md` sentence; issues moved (§5.6). Landed notes: a `derive` of any trait outside the seven (or a user trait spelled like one) is the new code E0635, with the `impl` to write as its help; `FieldInfo`, `MapFieldsFn`, `MapVariantsFn` (only `join_fields` read them), `ParamInfo.is_quote` and the `TypeInfo.Expr` variant went with the layer; the E0011 detection and its explain text are the one place `quote(`/`unquote` stays in `src/` (they name what not to write); the `#`/`...#` lexer messages say only that it is not an operator; the `ftt-stub-names-itself-before-aborting` and `check-derive-rule-error-reaches-the-user` cli-cases are deleted (no user path reaches either now) | L (about −4,500 across the tree) | RM-1, RM-2a–b | **`SEED_VERSION` must be a release that contains RM-2a–b.** Stage 1 is the seed compiling the tree's `std`, which no longer has rules |
| **RM-4** (landed 2026-12-10, v0.2.87) | The channel rename (§3.4) and the per-consumer audit of `MACRO_AND_ISO_REMOVAL` C4 (recorded in §3.4: every consumer keeps following) | M (rename, 27 files) | RM-1 | None |
| **RM-5** (landed 2026-12-16; this plan went to `reference/`, not `archive/`) | Records: the two plans to `archive/`, `plans/README.md`, `POST_VBD_PLAN.md:36`, the roadmap line removed | S, docs | RM-3 | None |
| **RM-F** | The mechanism for user-defined derivation (D-M3, §3.5): now [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md) (RF-0, RF-1a, RF-1b, RF-J) | See that plan: RF-1a, RF-1b about +400 each | RM-2 (the walker), GCM-3's rules | RF-1a in v0.2.88, RF-1b in v0.2.89, firm; RF-J after RF-1b; none gates the freeze |

**Gates.**

- **RM-1:** `yo build --std-path ./std`, both checks, `yo compile src/main.yo --skip-c-compiler` (the call path changed); `tests/contracts-every-return.test.yo`, `tests/async/channel.test.yo`, `tests/unsafe.test.yo`, `tests/derive.test.yo`, `tests/comptime.test.yo`, `tests/local-borrows.test.yo`, `tests/origins/model-corpus.test.yo`; `tests/internal/memory-safety-paths.test.yo` (its gate-path section is trimmed); `scripts/cli-diff-test.sh` (the D2 case added, `contracts-runtime-macro-early-return` deleted); `scripts/check-embedded-yo.sh`; `fixpoint_only.sh`.
- **RM-2a–b:** the seven generators share one field and variant walker, which the shape forms reuse (§3.3; the table is consulted through one entry point); the C emit-diff, builtin against rules, over the language corpus and the compiler's stage-2 C, empty modulo ExprIds and hidden-local names; `tests/derive.test.yo`, the `Debug` tests; `yo verify` per-function outcomes identical (§6); the derive cli-case goldens re-recorded after reading each diff (their text improves); and the measurement: the sixty-enum probe and `yo check ./src` wall time, before and after, on a stage-2 binary. Target: a builtin derivation costs at most twice the hand-written `impl`.
- **RM-3:** the full Tier 1, `scripts/bootstrap/hollow_sweep69.sh` (every language test through the built binary), `fixpoint_only.sh`, `scripts/cli-diff-test.sh`, `scripts/check-embedded-yo.sh`, the docs gate, and three grep gates to zero outside `plans/archive/`, `issues/fixed/` and `issues/retired/`: `AllowMacroDef`; `derive_rule|DeriveContext|gensym|comptime_eval|macro_expand|unquote`; and `\bquote\(` in `std/`, `src/`, `docs/`, `pack/`.
- **RM-4:** the emit-diff, empty; the verifier files and `yo verify ./tests/spec`; `fixpoint_only.sh`.

**Risks.**

- **RM-2's emit-diff will not be empty at first.** The rules' output depends on evaluation order (hidden names, `Type.join_fields` folds). The gate normalizes ids and hidden names; a real difference in a body is a bug in the port.
- **The seed window.** Between RM-2 and RM-3 the tree carries both implementations, and the rules still cost their definition time. The window is one release.
- **Conflicts with E-5.** RM-1 and E-5 both edit `contracts.yo` (the `through_macro` arms) and the call path. Land RM-1 first or rebase it after E-5; never in the same days.

## 9. Schedule

The roadmap's v0.2.86 is full (E-5, E-6c, AFA-7, GCM-2), and v0.2.90 is the 0.3 freeze. RM touches `builtins/derive.yo`, the macro arms of the call path and `std`'s rules, none of which E-5, AFA or GCM own, so it runs as one extra lane.

| Release | Piece |
| --- | --- |
| v0.2.85 | RM-0; RM-1 (no seed gate, and E-5 then has no macro arms to carry) |
| v0.2.86 | RM-2a, RM-2b (Generation A). Independent of E-5 and AFA-7 |
| v0.2.87 | RM-3 (Generation B, seed v0.2.86); RM-4; RM-5. `PHILOSOPHY.md` says "No macros". Lands beside GCM-3, which then checks derived impls as written code |
| v0.2.88–v0.2.89 | RM-F as [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md): RF-1a (v0.2.88), RF-1b (v0.2.89), firm; RF-J after RF-1b. None gates the 0.3 freeze |
| Slack | One release: RM-2 may slip to v0.2.87 and RM-3 to v0.2.88. RM-3 must land by v0.2.89 so "No macros" is in the frozen 0.3 surface |

If RM-3 misses the freeze, v0.3.0 ships with RM-1 only and the narrow sentence of §9.1, and RM-2 and RM-3 move to v0.3.x.

### 9.1 The `PHILOSOPHY.md` sentence

Added to "A few NO design choices" in `docs/about/en-US/PHILOSOPHY.md` when RM-3 lands:

> - **No macros** (the code that runs is the code in the file: no function receives its arguments as syntax or returns syntax to be compiled; `if`, `for` and `try` are builtin forms, and `derive` writes a trait `impl` for a fixed list of traits)

`docs/about/zh-CN/PHILOSOPHY.md`:

> - **没有宏**（运行的代码就是文件里写的代码：没有函数以语法形式接收参数，也没有函数返回待编译的语法；`if`、`for` 和 `try` 是内建形式，`derive` 只为固定的一组 trait 生成 `impl`）

The sentence's last clause ("a fixed list of traits") is exactly true at RM-3 and is final as RM-3 writes it: the list is closed (VERDICTS-99), and shape forms (RF-1) are builtin forms that no function receives or returns syntax through.

The maintainer continued through RM-3 (M1), so the narrow form below is not used; it is kept as the record of the alternative that was weighed:

> - **No macros** (no function rewrites its call site; `if`, `for` and `try` are builtin forms, and `derive` is the one place code is generated)

## 10. Open questions, with recommendations

| # | Question | Recommendation |
| --- | --- | --- |
| **Q1** | How does a user derive their own trait once `derive_rule` is gone: field access by a computed name and a comptime-unrolled loop over fields (Zig's `@field` and `inline for`), a typed field-iteration builtin, or something else? | **Decided as a separate plan (D-M3, maintainer 2026-12-06).** Not in this plan's PRs. Fable's design round chose a typed builtin whose per-field operations are checked under a bound (shape forms, RF-1), not `duck(T)`, in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md). The one-word `derive(T, MyTrait)` (RF-2) was adopted, then unscheduled the same day (VERDICTS-99). §3.5 lists the constraints |
| **Q2** | Should JSON derivation live in the compiler? | **No** (re-decided 2026-12-06, VERDICTS-99 Q4, J3). JSON derivation is std code over RF-1b's forms (EXTENSIBLE_DERIVE RF-J). Superseded first answer: yes (M2), because every serialized type would otherwise hand-write two impls |
| **Q3** | A coded error for a macro signature, or let `quote` fall to "unbound name"? | The coded error (D2). A model coming from Lisp or Rust will write the signature, and `yo explain` is where it learns the rule |
| **Q4** | Should `Error`'s arms be matched by variant name instead of declaration order? | **Void** (VERDICTS-99 Q3): `Error` leaves the list, so there are no arms |
| **Q5** | Should the verifier assume laws for builtin derivations? | Not here. **A planned item under [`GENERIC_CONTRACT_MODEL`](GENERIC_CONTRACT_MODEL.md) GCM-4** (decided 2026-12-06, VERDICTS-99 Q6): a derived `Eq`, `Hash` or `Ord` has a fixed meaning the verifier can assume; filed when RM-3 lands |
| **Q6** | Should the builtin derivations build AST nodes directly instead of parsing a template? | Templates, as `try` does. One precedent, fewer lines, and positions are re-anchored either way. Revisit only if the measurement gate fails |
| **Q7** | Does deleting `comptime_eval` lose anything? | No. One test calls it. The audit already restricted it to declarations, and a declaration computed from a string has no use once derivations are builtin |
| **Q8** | Should RM-2 land as one PR? | No. Two PRs by trait group (RM-2c deleted, VERDICTS-99): `Clone` and `Copy` are about 82% of all uses and should be gated and measured alone |

## 11. Maintainer decisions (2026-12-06)

The decision record. M1, M2 and M4–M6 were adopted as recommended; M3 was amended. M2 and M3 were re-decided the same day after the derive-or-delete consultation ([VERDICTS-99](../verdicts/VERDICTS-99.md)).

| # | Question | Recommendation | Decided |
| --- | --- | --- | --- |
| **M1** | Scope: stop after RM-1 (macro definitions and the gate, as decided), or continue through RM-3 (the quote layer and `derive_rule`) | Continue. A derive rule is a procedural macro, and "No macros" with `quote` and `derive_rule` in the prelude is a claim a reader can falsify in one grep. RM-3 also closes one S2 by construction, fixes one S2 and one S3, and removes about 3,500 lines | **Continue through RM-3**, as recommended: RM-1 in v0.2.85, RM-2 in v0.2.86, RM-3 in v0.2.87 |
| **M2** | The closed list of ten, with `Debug`, `Error`, `ToJson` and `FromJson` (traits outside the prelude) known to the compiler | Accept all ten | **Re-decided 2026-12-06** (VERDICTS-99 Q3, Q4): seven, `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (prelude) and `Debug` (`std/fmt`); `Error` and JSON are written impls. Superseded first decision: all ten, as recommended |
| **M3** | User-defined derivation is lost: a trait outside the list gets a written `impl` per type | Accept. No program outside the tree's tests registers a rule. Q1 is the route back if a real need appears | **Not as recommended.** Closed list now, but derivation stays extensible (D-M3): a reflection mechanism (not macros) is added later so users can derive their own traits. Its design round via Fable produced [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md) the same day: a written `impl` whose body is a shape form (re-decided 2026-12-06, VERDICTS-99: the one-word `derive(T, MyTrait)` first chosen there is unscheduled). RM-2's seven generators share one field and variant walker that the shape forms reuse; nothing in RM-2 or RM-3 forecloses it (§3.3, §3.5) |
| **M4** | Schedule: one extra lane across v0.2.85–v0.2.87, RM-3 before the v0.2.90 freeze | Accept. If lanes are short, RM-2 slips one release; RM-1 does not wait | **Accepted**, as recommended |
| **M5** | When the sentence lands: once at RM-3 (strong form), or at RM-1 (narrow form) and again at RM-3 | Once, at RM-3 | **Once, at RM-3**, in the strong form (§9.1), as recommended |
| **M6** | A permanent coded error for a macro signature (D2) | Accept | **Accepted**, as recommended: E0011 if still free at landing, with `yo explain` text in both languages |

## 12. Roadmap line

For `plans/ROADMAP.md`, lane A (the link below is written relative to this file; ROADMAP.md uses `reference/REMOVE_MACROS.md`), plus `RM-1` in the v0.2.85 row, `RM-2` in v0.2.86 and `RM-3` in v0.2.87:

> No macros ([`REMOVE_MACROS`](REMOVE_MACROS.md), adopted 2026-12-06): macro definitions and `Pragma.AllowMacroDef` deleted in v0.2.85 (RM-1); `derive` a compiler builtin over seven traits in v0.2.86 (RM-2, Generation A); `quote`, `Expr` and `derive_rule` deleted in v0.2.87 (RM-3, Generation B); user derivation returns as shape forms, planned in EXTENSIBLE_DERIVE (D-M3); supersedes MACRO_AND_ISO_REMOVAL Part C.

## 13. Rejected alternatives

- **Keep the quote layer, restrict a rule's result to items** (`MACRO_AND_ISO_REMOVAL` C2). It keeps the unsafe bypass, the hygiene failures, the spelling-keyed registry and the cost, and it keeps a macro system behind the word "No macros".
- **A rule returns source text instead of an `Expr`.** This deletes `Expr` and keeps everything else that is wrong with rules. It is what the rules already do internally.
- **Keep `Expr` as inert reflection.** No consumer (§3.2).
- **Reflective generic functions in place of the builtin `derive`** (Q1). Rejected as this plan's mechanism: a second mechanism, checked per instantiation, added in the release that makes generic bodies checked at their definition. Not rejected as a future extension of derivation: D-M3 plans it, as shape forms checked under a bound rather than `duck(T)`, in [`EXTENSIBLE_DERIVE`](../backlog/EXTENSIBLE_DERIVE.md); the one-word `derive(T, MyTrait)` is not planned (VERDICTS-99).
- **Blanket impls over reflected shapes.** Implicit: a type would gain `Eq` without saying so.

## 14. Evidence

| Probe | Shows | Result |
| --- | --- | --- |
| `p1` | A macro definition without the pragma | Rejected, an uncoded error |
| `p2` | The same with the pragma | Accepted: the mechanism is live |
| `p3` | `quote`, `gensym` and `comptime_eval` in a file with no pragma | Accepted: the quote layer is ungated |
| `p4` | A derive rule's code string doing `addr_of` and a dereference in a safe file | Accepted (the open S2) |
| `p5` | `MyClone :: Clone; derive(P, MyClone);` | Rejected: "trait 'MyClone' does not have a derive rule" |
| `p6` | `derive(E, Error(...))` without importing `Display` | Rejected: `Variable "Display" not found`, at `std/error.yo:167` |
| `d_none`, `d_derive`, `d_hand` | `yo check` of sixty enums: bare, with `derive(E, Clone, Eq(E))`, with both impls written | 7.7–7.8 s, 17.3–17.5 s, 8.6 s (two runs each) |
