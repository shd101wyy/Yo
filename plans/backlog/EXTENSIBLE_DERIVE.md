# Extensible derivation without macros: shape forms

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** RF-1a and RF-1b are built, as the status says. RF-J is the only open part and is not built: `Type.build_variant`, `Type.try_build_variant`, and the per-field JSON helpers in `std/encoding/json.yo`. §4's gates that name `yo verify` were run for RF-1 (#2474) and are history.

**Status: Adopted 2026-12-06. RF-1a built for v0.2.88: `Type.fold_fields`, `Type.variant_index` and `Type.variant_name` lower through the derive walker; the operand is lent (`&x` or a reference binding), the helper is a named function, a malformed form is E0636, a form on a type variable is E0634, and an unmet bound of a user callee is E0602 at the call with a note at the bound (O5). RF-1b built for v0.2.89 as [VERDICTS-116](../verdicts/VERDICTS-116-rf1b-shape-forms.md) rules: `Type.fold_fields2(a, b, init, helper, mismatch)`, `Type.map_fields(x, ctx, helper)`, `Type.build(T, ctx, helper)` and `Type.try_build(T, ctx, helper)` (a `Result` value); every operand is checked whether or not the shape uses it. RF-1's gates, run on RF-1b (2026-12-12, [`tests/shape-forms.test.yo`](../../tests/shape-forms.test.yo) plus a form-versus-hand-lowered pair over every form): `yo verify` gives each function the same outcome; the C is the hand-lowered impl's modulo names, except that a form with a context (`map_fields`, `build`, `try_build`) emits its lowering as a nested block, one more C scope and a result temporary (`try_build` one more copy of its `Result`). `Clone`, `Eq`, `Ord` and `Debug` match a `derive`d twin over the whole battery (a struct, a struct without fields, an enum with payload-free and payload variants, a one-variant enum, `_SBox(T)` in its own impl, a nested type; `derive`'s own `Debug` of a generic type [printed the binder](../../issues/fixed/2026-12-12-a-derived-debug-of-a-generic-type-names-the-binder-not-the-instance.md) until v0.2.90, which writes the name without arguments, `_DBox(6, 2)`, as the fold does); `Default` over its three structs whose fields have a `Default` (an enum is E0636, and the nested type's enum field has no `Default`, as `derive(_DNest, Default)` is rejected); `Hash` is a fold with a `&mut H` accumulator over the whole battery, written as a statement, since [an arm's or a block's value can be a reference](../../issues/fixed/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.md). [Binding that fold with `:=`](../../issues/2026-12-13-binding-a-shape-forms-reference-result-with-colon-equals-is-e0901.md) is still E0901. M-1 as first recommended (re-decided 2026-12-06, [VERDICTS-99](../verdicts/VERDICTS-99.md)): the `derive` list is closed, a user's trait gets a written `impl` whose body is a shape form, and RF-2 ([`RF2_USER_DERIVE`](RF2_USER_DERIVE.md)) is a parked design record with no release. M-2 re-decided the same day: JSON is never builtin; RF-J is std's per-field helpers over RF-1b's forms. M-3 re-decided: RF-1a and RF-1b are firm for v0.2.88 and v0.2.89. M-4 as recommended.** Written by Fable 5.2. Answers the maintainer's question on [`REMOVE_MACROS`](../reference/REMOVE_MACROS.md) D-M3 / §3.5: can `derive` be extensible without macros, must macros come back, should `derive` be deleted, or should Yo grow a `go generate`? §9 is the decision record.

Related: [`GENERIC_CONTRACT_MODEL`](../reference/GENERIC_CONTRACT_MODEL.md) (GCM-3 is the rule on type variables that the forms live under), [`DERIVE_TRAITS`](../reference/DERIVE_TRAITS.md).

Fact base: `origin/develop` `dce824ffb`; binary `yo-e3d-271e3ef99` (v0.2.83, develop-built) with the tree's `std`. The probes `a1`–`t_*300` (§7) are the author's scratch files and are not in the tree. Evidence labels: **measured** (run or counted today), **read**, **estimated**.

## 1. Ruling

1. **Derivation can be extensible without macros, and macros do not come back.** What a user-written derivation needs is typed access to "each field of this value". No function has to receive or return syntax for that.
2. **`derive` is not deleted.** For the builtin list it states an intent with a fixed meaning. A written struct `Eq` that forgets a new field is accepted silently (`b3`), and writing every impl out adds about 5,700 lines (`tools/count.py`).
3. **No `yo generate`.** A generator needs the type's shape, which only the compiler has, so it is a derive rule that writes its text to a file. It adds a second source of truth and a staleness gate, and it saves typing, which costs a model nothing.
4. **The mechanism is a small set of builtin *shape forms*** (§3): a form unrolls over the fields of a value at a site where the type's shape is known, calling one bounded generic helper per field. The helper is checked once at its definition; the unrolled calls are ordinary calls checked at the site. This holds under GCM-3 with no `duck` binder. The per-type opt-in is a written `impl` whose body is the form, so the code that runs is named in the file and cannot go stale.
5. **The one-word spelling `derive(T, UserTrait)` for a user's trait is not planned** (M-1, re-decided 2026-12-06, [VERDICTS-99](../verdicts/VERDICTS-99.md)). The `derive` list is closed: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` and `Debug`. Its design is kept as a parked record, [`RF2_USER_DERIVE`](RF2_USER_DERIVE.md), reopened only when a named real trait with many implementing types shows that the one-line shape-form impl is too heavy.

RM-2 and RM-3 keep their content and their releases. §5 lists the sentences that change.

## 2. Options compared

| | A1. Reflection under `duck(T)` (Zig's `inline for` and `@field`) | A2. Shape forms at a known-shape site (**recommended**) | A3. Shape traits (serde's model: derive one `Shape` trait, write the rest as visitors) | B. Delete `derive`, write every impl | C. `yo generate` writes checked-in source | D. Macros back |
| --- | --- | --- | --- | --- | --- | --- |
| A macro? | No | No | No | No | No (a text generator outside the build) | Yes |
| Exists today | The unrolled loop does (`a1b`); computed field access does not (`a1`) | Its lowering checks and runs when written by hand (`f1`); the forms do not exist | Checks and runs today in event-visitor form (`s1b`); mutually recursive traits are rejected (`s1`) | Yes | No generation step in `std/build.yo`; `yo fix` rewrites source | Yes, until RM-3 |
| Checked | Per instantiation | Helper once at its definition; unrolled calls at the `impl`, where the shape is known | Once at each definition | Once | Once (the output is source) | When spliced |
| Fits GCM-3 | Only through `duck`, which is contagious (GCM risk 4) | Yes, no `duck` | Yes | Yes | Yes | No |
| Verifier sees | One body per instantiation; no generic proof | Ordinary calls and a `match` through the lowering channel, as for `for` and `try` (read, not probed) | A visitor state machine; facts about fields must be proved through it | The written body | The written body | Spliced code |
| Per-field dispatch to the user's own trait | Yes | Yes (`f1`) | No: the walk is structural down to the leaves | Yes | Yes | Yes |
| Drift when a field is added | None | None | None | Silent for a struct's `Eq`, `Hash`, `Ord`, `Debug`, `ToJson` (`b3`); caught for constructors and `match` (`b1`, `b4`) | Stale until regenerated; needs a CI gate | None |
| Cost per impl in `yo check` (`t_*300`) | Not measured; estimated between A2 and D (CTFE unrolling per type) | About 1.6 ms | Not measured; one instantiation per type and visitor | About 0.4 ms | About 0.4 ms | About 24 ms |
| Error for a field that lacks the trait | At the `derive`, with notes into the helper | At the `impl`, naming the field (`f2` shows today's E0602, to be re-anchored) | At the derive of `Shape` | At the written line | In generated source | Into generated text (`p6`) |
| New machinery | Computed field access, a constructor by fields, variant dispatch, all usable only under `duck` | Four to six builtin forms that reuse RM-2's field and variant walker | Two builtin derivations and visitor boilerplate in every library | A stale-impl lint with no exact definition | A generator API, reflection outside the compiler, a staleness gate | Everything RM-1 and RM-3 delete |

Hybrids considered: "the builtin list plus B's generator for the rest" inherits B's silent drift for exactly the traits a user adds; "A restricted to structural traits" is A2.

## 3. The design in one page

```yo ignore
// The trait author writes one bounded generic helper. It is checked once, at its definition.
total_field :: (fn(generic(F : Type), acc : i32, name : &str, f : &F, where(F <: Total)) -> i32)((acc + f.total()));

// A type opts in with a written impl whose body is a shape form.
impl(Line, Total(total : (self -> Type.fold_fields(self, i32(0), total_field))));

// The compiler lowers the form here, where the shape of `Line` is known:
//   total_field(total_field(i32(0), "a", &self.a), "b", &self.b)
// For an enum the lowering is a `match` with one arm per variant, folding that variant's payload.
```

- **Forms ([VERDICTS-116](../verdicts/VERDICTS-116-rf1b-shape-forms.md)):** `Type.fold_fields(x, init, helper)`, `Type.fold_fields2(a, b, init, helper, mismatch)` (the `Eq` and `Ord` shape; `mismatch` is the value for two different variants), `Type.map_fields(x, ctx, helper)` (the `Clone` shape), `Type.build(T, ctx, helper)` and `Type.try_build(T, ctx, helper)` (the `Default` and `FromJson` shape, `T` a struct; `try_build`'s value is `Result(T, E)`), `Type.variant_index(x)`, `Type.variant_name(x)`; RF-J adds `Type.build_variant(E, index, ctx, helper, otherwise)` and `Type.try_build_variant`.
- **Where a form is legal:** the operand's type has a known constructor: a concrete type, or `Wrapper(T)` inside `impl(generic(T : Type), where(T <: Total), Wrapper(T), …)`, whose field `value : T` is passed under the `where` bound (`f1`, measured: prints 12). On a bare type variable the form is the GCM error "no bound of `T` provides it".
- **Why this is not a macro:** the helper is a function value, the form is a builtin of the same class as `for` and `try`, and no user function receives or returns syntax. In RF-1 there is no registry, so there is nothing keyed by spelling (`p5`), nothing resolved in the caller's scope (`p6`), and no code string that can carry an unsafe operation (`p4`).
- **Verification:** the lowered body is the code `f1` wrote by hand. The helper is verified once under its bound (GCM-4); the `impl` is verified as the calls it lowers to. The seven builtin derivations keep their fixed meaning for future laws (`REMOVE_MACROS` Q5; a planned GCM-4 item, filed when RM-3 lands).
- **What it cannot do, on purpose:** generate declarations (a builder type, a function named after a field), or honour per-field annotations, which Yo does not have.

## 4. Staged pieces

| Piece | Content | Size | Depends on |
| --- | --- | --- | --- |
| **RF-0** | This plan, adopted 2026-12-06; `REMOVE_MACROS` D-M3, §3.5 and RM-F point here. A design round beside RM-2 fixes the form set, the callback shape (O1), the enum rules (O2) and the fallible build (O3), and updates this document | S, docs | None |
| **RF-1a** | `Type.fold_fields`, `Type.variant_index`, `Type.variant_name`: the lowering over RM-2's field and variant walker, the re-anchored E0602 (`f2`), tests, `TYPE_REFLECTION.md` in both languages, the pack | M (about +400, estimated) | RM-2 (the walker), GCM-3 (the rule on type variables) |
| **RF-1b** | `Type.fold_fields2(a, b, init, helper, mismatch)`, `Type.map_fields(x, ctx, helper)`, `Type.build(T, ctx, helper)`, `Type.try_build(T, ctx, helper)` (VERDICTS-116 §6): E0636 for each malformed use, every operand checked whether or not the shape uses it; acceptance test: a written shape-form impl and `derive` give the same observable results for the traits with bodies over one battery of types (VERDICTS-116 restated the earlier "same C modulo names") | M (about +400, estimated) | RF-1a |
| **RF-J** | M-2 (re-decided 2026-12-06, VERDICTS-99 Q4, J3): std's per-field JSON helpers over RF-1b's forms and the documented one-line `ToJson`/`FromJson` impls; `Type.build_variant(E, index, ctx, helper, otherwise)` and `Type.try_build_variant` (VERDICTS-116 §4), with the enum encoding. JSON is never in the compiler's list. It adds surface and removes none, so it can follow RF-1b in any release | S | RF-1b |

**Gates for RF-1:** the lowered C of a shape-form impl equals the hand-lowered impl's; `yo verify` gives the same per-function outcome for both; the 300-type probe costs no more than the hand-lowered impl (about 1.6 ms per impl on the probe binary); a form on a bare type variable is the GCM diagnostic.

## 5. What changes in `REMOVE_MACROS`

- **RM-2:** release unchanged; RM-2c is deleted (VERDICTS-99 Q3, Q4), so RM-2 is RM-2a and RM-2b over seven traits. The "source-selection boundary" requirement (§3.3 "Structure", and its gate line) is replaced by a narrower one: the seven generators share one field and variant walker (payload binders under hidden names, tokens anchored at the site), because RF-1 lowers through the same walker. There is no second derivation source.
- **RM-3:** release unchanged; it also rewrites the 29 `Error` derivations and the 6 JSON derivations as written impls (VERDICTS-99). The `derive_rule` hint and the `DERIVE_TRAITS` chapter say "write the `impl`", with no "not available yet"; RF-1 later adds the shape-form example there.
- **D-M3, §3.5, Q1, RM-F:** "design open, candidates `duck` or a typed field-iteration builtin" becomes "shape forms, per this plan; the `derive` list is closed (M-1)". D13's last clause points here.
- **§9.1:** the sentence's last clause ("`derive` writes a trait `impl` for a fixed list of traits") stays true and is final as RM-3 writes it; no function receives or returns syntax.

## 6. Schedule

| Release | Piece |
| --- | --- |
| v0.2.86 | RM-2 (RM-2a, RM-2b; seven traits). RF-0's design round runs beside it, docs only |
| v0.2.87 | RM-3, GCM-3 (unchanged) |
| v0.2.88–v0.2.89 | RF-1a (v0.2.88), then RF-1b (v0.2.89), firm (M-3, re-decided 2026-12-06). They add surface and delete none, so they do not gate the v0.2.90 freeze. RF-J follows RF-1b in any release |

## 7. Probe log (measured, 2026-12-06)

| Probe | Question | Result |
| --- | --- | --- |
| `a1` | Field access by a computed name, `p.(name)` with `name :: fields.get(i).name` | Rejected: E0406 `No field "name" on Point`. No computed field access exists |
| `a1b` | A `while(comptime(i < n), …)` loop inside a runtime body | Accepted and unrolled: the binary prints `2` for a two-field struct |
| `a1c` | `Type.get_struct_fields(T)` on a type variable in a `generic` body | Accepted, prints `2` |
| `s1` | Two traits whose method bounds name each other (`Fields`, `FieldVisitor`) | Rejected: `cyclic definition: FieldVisitor → Fields → FieldVisitor` |
| `s1b` | The shape-trait model as an event visitor (the shape of `Hash` and `Hasher`), written by hand | Accepted; the binary prints `3` |
| `s2` | A method bound `where(F <: Tr)` with `Tr` a comptime parameter of a trait constructor | Rejected at the definition: `Expected trait type for right-hand side of where clause constraint, got: Tr` |
| `f1` | A shape form's lowering written by hand: an enum (`match` arms calling one bounded generic helper) and `Wrapper(T)` under `where(T <: Total)` | Accepted; the binary prints `3` and `12` |
| `f2` | The same with a `bool` field that lacks the trait | E0602 `Type bool does not implement required trait Total`, anchored at the helper's `where` clause with no note at the call |
| `b1` | A written constructor call that forgets a new field | Caught: E0603 `Missing field "z"` |
| `b4` | A written `match` that forgets a new variant | Caught: E0607 |
| `b2` | `{ x, y } := a` on a three-field struct | Accepted: the binder picks fields and is not an exhaustiveness check |
| `b3` | A written `Eq` over two of three fields | Accepted silently |
| `tools/count.py` | Lines a written `impl` would add for every `derive` call in `src`, `std`, `tests` (calls at line start, parsed; shapes read from the same file; line counts estimated per trait and field count) | 1,124 calls, 1,680 derivations: 950 `Clone`, 511 `Copy`, 78 `Eq`, 39 `Hash`, 29 `Error`, 23 `Debug`, 21 `Ord`, 7 `Default`, 6 JSON, 16 user rules in tests. About +5,700 lines (src +2,400, std +800, tests +2,500) on 629,000; 74% is `Clone`. `REMOVE_MACROS` §1 counts about 2,400 by a looser grep |
| `t_*300` | `yo check` of 300 three-field structs with a user trait: bare; a written impl; an impl whose body is three calls of one bounded generic helper; a `derive_rule` | 3.65–3.66 s; 3.72–3.80 s; 4.06–4.18 s; 10.8–11.0 s (two runs each). Per impl: about 0.4 ms, 1.6 ms, 24 ms |

Not probed: the verifier on the hand-lowered form (no Z3 run here; it is RF-1's gate), and the cost of A1 or A3.

## 8. Open questions (design round)

| # | Question | Recommendation |
| --- | --- | --- |
| **O1** | Is the per-field code a named bounded generic function, or an inline body unrolled per field (`(name, f) => …`)? | The named function. It is checked once, the lowering is plain nested calls, and there is one spelling. An inline body allows `return` and `try` per field but is checked once per field. **Settled** (VERDICTS-116 §5): the helper is a named bounded generic function (built in RF-1a) |
| **O2** | Enums: what do `fold_fields2` on two different variants and `build` on a chosen variant mean? | `fold_fields2` takes the result for a variant mismatch as an operand; `build` takes the variant index. Fix both against `Eq`, `Ord` and `FromJson` in RF-0. **Settled** (VERDICTS-116 §5): `fold_fields2` takes `mismatch` as its fifth operand for every type; building a chosen variant is `Type.build_variant(E, index, ctx, helper, otherwise)`, a separate form built in RF-J |
| **O3** | A fallible build (`FromJson`): a `try` variant of the form, or a helper that returns `Result` folded by the form? | The `try` variant, lowered to `try(f(…))` per field, since `try` is already a builtin form. **Settled** (VERDICTS-116 §5): a separate form, `Type.try_build(T, ctx, helper)`, whose value is `Result(T, E)`: not `try` per field, not a flag |
| **O4** | Should the form be spelled as a `Type.` call or as a keyword-like builtin? | `Type.`, beside the reflection family it extends |
| **O5** | E0602 for an unsatisfied bound points at the callee's `where` clause and gives no call-site note (`f2`). Diagnostic bug or intended? | File it; RF-1a needs the site anchor either way. **Done in RF-1a**: an unmet bound of any user callee is reported at the call, with a note at the bound; a helper call a shape form wrote names the field (`issues/fixed/2026-12-04-an-unmet-bound-at-a-call-to-a-user-generic-never-names-the-call.md`) |
| **O6** | RF-2 (parked, VERDICTS-99): what is the structural bound and how does a trait author declare the template that `derive(T, MyTrait)` instantiates? `s2` shows a method bound cannot take a trait as a comptime parameter today | **Answered** by [`RF2_USER_DERIVE`](RF2_USER_DERIVE.md) (now a parked design record): `Fields(B)` and a `derive(T)` derivation impl beside the trait. The constraints it met: the template is the shape-form impl a user writes by hand, abstracted over `T`; checked once at its declaration under the bound, not per instantiation; the error for a field that lacks the trait is at the `derive` and names the field; trait identity, not spelling (`REMOVE_MACROS` D8); hygiene (D9); no path around the unsafe gate (`p4`) |

## 9. Maintainer decisions (2026-12-06)

| # | Question | Recommendation | Decided |
| --- | --- | --- | --- |
| **M-1** | Does a written `impl` whose body is a shape form (one line per method, cannot go stale) satisfy "users can derive their own traits", or must the spelling be `derive(T, MyTrait)`? | It satisfies it. Keep the `derive` list closed for good and do not build RF-2 until a real trait shows the per-type line is too heavy. If RF-2 is wanted, use a structural bound, not `duck` | **As recommended** (re-decided 2026-12-06, [VERDICTS-99](../verdicts/VERDICTS-99.md) Q1/Q2: the list is closed; a user's trait gets a written `impl` whose body is a shape form; RF-2 is a parked design record with no release). Superseded first decision, the same day: the spelling was to be `derive(T, MyTrait)`, RF-2 a planned stage for v0.3.1–v0.3.2 |
| **M-2** | Once RF-1b exists, do `ToJson` and `FromJson` leave the compiler (std code over the forms; the list becomes eight language-level traits)? | Yes, at RF-J. Until then M2 stands and RM-2c builds them as decided. The tree has six parsed JSON derivations, all in tests | **Re-decided 2026-12-06** ([VERDICTS-99](../verdicts/VERDICTS-99.md) Q4, J3): JSON is never builtin; RM-2c is deleted; RM-3 rewrites the six test derivations as written impls; RF-J is std's per-field helpers over RF-1b's forms. The list is seven (`Error` also leaves it, Q3). Superseded first decision: the list of ten until RF-J, then eight |
| **M-3** | RF-1 before the v0.2.90 freeze, or in v0.3.x? | v0.2.88–v0.2.89 if a lane is free; it never gates the freeze | **Re-decided 2026-12-06** ([VERDICTS-99](../verdicts/VERDICTS-99.md) Q5): firm for v0.2.88 and v0.2.89; still not a freeze gate |
| **M-4** | Confirm: no `yo generate`, no `yo fix --write-impl`, no stale-impl lint | Confirm. Each solves the cost of typing, which a model does not have, and none solves drift exactly | **Confirmed** |
