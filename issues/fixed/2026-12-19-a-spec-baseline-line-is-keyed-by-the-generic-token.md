# A spec-baseline line is keyed by the first `impl` argument, so every generic impl in a module is `generic.<member>`

**Status:** fixed in v0.2.94 (S6c): `_spec_name_index` skips `generic(…)`, and both baselines are regenerated. Test:
`tests/cli-cases/written-specs-are-checked-without-a-solver` (`Pair.size`).

**Severity:** S3. The written-spec baseline (`plans/backlog/DEFAULT_ON_VERIFICATION.md` D11a §2.4 item 9) names a
function `<module>\t<qualified name>`. `_spec_name_index` (`src/verifier/driver.yo`) takes the first argument of
an `impl(...)` entry that is not a `name : value` member, `forall(…)` or `where(…)` as the owner, so
`impl(generic(T : Type), ArrayList(T), …)` is named `generic.<member>`, not `ArrayList.<member>`:
`std/fmt/display.yo` has one name `generic.debug_fmt` on 14 reports, and `std/spec-baseline.tsv` holds 374
`generic.*` lines across 34 modules. A waiver or debt line for one generic impl therefore covers every
same-named member of every generic impl in the module, and a `--write-baseline` run cannot tell them apart.
Found by the GLM-5.4 review of S6a (`~/Workspace/Yo-wt/v0273/reviews/GLM-S6A-REVIEW-2026-12-18.md` S3-2; 71
(module, name) pairs shared by 143 reports in the p7 `yo verify ./std --format json`).

## Reproducer

Two generic impls of one trait in one module, each with an unspecified member, in `tmp/m.yo`:

```yo
Owed :: trait(
  value : (fn(self : &Self) -> i64)
);
Alpha :: struct(inner : i64);
Beta :: struct(inner : i64);
impl(generic(T : Type), Alpha, Owed(value : (fn(self : &Self) -> i64)(i64(1))));
impl(generic(T : Type), Beta, Owed(value : (fn(self : &Self) -> i64)(i64(2))));
export(Owed);
```

`yo verify tmp/m.yo --format json` reports both members with `name` `generic.value` (one `module`, two rows):

```text
fn@tmp/m.yo:5 'generic.value' tmp/m.yo trait
fn@tmp/m.yo:6 'generic.value' tmp/m.yo trait
```

so the baseline names them only together (one line `m.yo\tgeneric.value`), and the report cannot say which of
the two impls a finding belongs to.

## Root cause

`_spec_name_index` (`src/verifier/driver.yo`) scans an `impl(...)` entry's arguments: the first argument that is
not a `name : value` member pair, not `forall(…)` and not `where(…)` is taken as the owner (`_type_head_name`)
and the first `FnCall` after it is treated as the trait constructor (`_index_members(targs, &owner, "trait")`).
`generic(T : Type)` is a `FnCall`, so it becomes the owner before the receiver (`Alpha`, `ArrayList(T)`, …) is
read.

## Fix (not in S6a)

Skip `generic(…)` when choosing the owner (and any other binder-shaped argument), and derive the owner from the
type after it, dropping a leading `&` or `*` so `impl(generic(T : Type), T, …)` and `&T` stay distinct. The change
moves every `generic.*` key in the two committed baselines, so it needs a census before and after and its own PR
(S6c, with `--write-baseline` regeneration). Left as is in S6a: the classifier is honest (the report's `name`
is the same key the baseline uses), only coarser than the rule.
