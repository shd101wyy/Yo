# VERDICTS-87 — four operator traits take Rust's names (`Rem`, `Neg`, `Shl`, `Shr`); `LogicalNot`/`BitNot`, `Eq(T)`/`Ord(T)` and the rest stay; std must start honouring `Ord.cmp` (Fable 5.2, 2026-11-26)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: origin/develop `1f8482b1f` (`std/`, `src/`, `tests/` are unchanged through `030d63040`), read only. Probes in `v87-probes/` (`run.sh`, `rename.sh`, `out/`), run with the `v0280-p12` worktree's binary (yo 0.2.79 + develop) against a std extracted from origin/develop; the seed runs (`seed-check-*.sh`, under the heavy lock) use the released v0.2.79 `yo` on scratch copies of develop's `src/` and `std/`. Nothing in a repository was edited and no issue was filed.

## 1. Headline

- **Q1. Rename four traits and their `Comptime*` twins: `Mod` → `Rem`, `Negate` → `Neg`, `BitLeftShift` → `Shl`, `BitRightShift` → `Shr`.** Members do not change. `LogicalNot` and `BitNot` keep their names and `Not` stays unbound. Confidence 0.85 on the four, 0.7 on keeping the two.
- **Q2. Keep `Eq(Rhs)` and `Ord(Rhs)`: no rename, no split.** Confidence 0.7 on no split, 0.9 on no rename-without-split. But D3.3's promise is not kept today: no generic code in std calls `cmp`, so a NaN misorders `sort` and aliases a `BTreeMap` key (§2). Fixing that is a std bug fix, confidence 0.9.
- **Q3. No other prelude trait should be renamed.** Confidence 0.8. One optional member rename (`FromIterator.Elem` → `Item`, 0.6).
- **Q4. One scripted PR, first in v0.2.81, no seed split, no `yo fix`.** Confidence 0.85. The released v0.2.79 seed checks `./std` and `src/main.yo` against the renamed std (§2).
- **Retraction (mine).** VERDICTS-82 §4 said of these traits "the compiler finds them by name, so a rename is a seed split". That was not measured and is false. The sentence is now in `docs/en-US/DATA_TYPES.md:711`, its zh-CN twin, `yo-design.instructions.md` and `STD_RUST_ALIGNMENT.md` §4, all through #2084.

## 2. Measured

| Probe | Written | Result |
| --- | --- | --- |
| `r1` | `-7 % 3`, `7 % -3` on `i32`, `i64`, `comptime_int`; `-7.5 % 2.0` | `-1`, `1` at runtime and at comptime; `-1.5`. `%` is the truncated remainder (sign of the dividend), Rust's `Rem`. `(-7).rem_euclid(3)` is `2` |
| `r1` | `-8 >> 1` on `i32`; `0xF0000000 >> 4` on `u32` | `-4`; `251658240`: arithmetic on signed, logical on unsigned, as Rust's `Shr` |
| `r2` | `!i32(5)`, `!f64(0.0)`, `~i32(5)` | `false`, `true` (C truthiness, a `bool`), `-6` |
| `r3` | `flags & !mask` on `u32` | E0610 "No matching call found with arguments: !(mask)"; no mention of `~` |
| `r4` | `~longdouble(1.0)` | `check` passes; clang rejects the C ("invalid argument type 'long double' to unary expression") |
| `r5`, `r4` | `-uint(1)`; `-u32(1)` | `4294967295`; E0610. `Negate` is implemented for `uint`, `ulong`, `ushort`, `ulonglong`, `char` and not for `u8`–`u64`, `usize` |
| `n0`, `n1` | one program implementing `%`, unary `-`, `<<`, `>>` on a user type, a `where(T <: Rem(T))` bound, comptime `%` and `<<` | today's names on develop's std and Rust's names on the renamed std print the same line |
| seed | released v0.2.79 `yo check ./std`, `yo check ./src`, `--std-path` the renamed std | `./std`: rc 0. `./src`: 267 of 273 files pass; `main.yo` and five modules it imports fail on one error, the scratch tree's uninstalled `markdown-yo` dependency. With `yo.lock` and `yo install`, `yo check ./src/main.yo`: rc 0. The pinned `markdown-yo` v0.0.28 names none of the traits |
| seed, no `!` on numbers | the same two checks on a std with the 22 numeric `LogicalNot` impls deleted | `./std`: rc 0. `./src`: the same 267 pass, the same six stop at the missing dependency before their bodies are read |
| `o1` | a stale `Mod`, `Negate`, `BitLeftShift` after the rename | E0401; did-you-mean says `Add` for `Mod`, `Neg` for `Negate`, nothing for the shifts |
| `u3` | `impl(V, Negate(Output : W, …))`, then `-v` | uncoded "Cannot unify incompatible struct types: W and V", raised inside the prelude: the `(-)` and `(~)` dispatchers return `_Self`. With `-> _Self.Output` on two prelude lines it compiles and runs |
| `u2` | `-b` after `b` was moved | E0610 "No matching call", not E0901 |
| `k1` | a user trait with a unary `(-)` member beside `Sub(V)` on one type | `a - b` still resolves |
| `e1` | `ArrayList(f64)` `[3, NaN, 1, 2, NaN, 0.5]`, `.sort()` | `1 2 3 NaN NaN 0.5`: not sorted. `nan.cmp(1)` is `Greater`, `nan.cmp(nan)` is `Equal`, as documented, but `sort` calls `<` |
| `e2` | `BTreeMap(f64, i32)`: insert `2.0`, `NaN`, `1.0`, `NaN`, `3.0` | `len` 3 for four distinct keys, and every `contains_key` is true: a NaN aliases a stored key and overwrites its value |
| `e3` | `PriorityQueue(f64)` with two NaNs | pops `5 4 NaN 2 1 NaN` |
| `d9` | `HashMap(f64, i32)` | E0602, `f64` has no `Hash`: the only guard on float keys |
| `d4` | `derive(P, PartialEq, Eq, PartialOrd, Ord, Hash, Clone)` | uncoded "trait 'PartialEq' does not have a derive rule. Use derive_rule() to register one."; `derive.yo:495` does not consult `rust_std_name_hint` |
| `d1`, `d3` | `derive(P, Eq, Ord)`; `where(T <: Ord)` | E0603 "Argument count mismatch: expected 1, got 0", pointing into the prelude; uncoded "Expected trait type for right-hand side of where clause constraint." |
| `m1`, `m2` | `B :: trait(where(Self <: A(Self)))`, with `A` a user trait or `Eq` | every `impl(P, B())` is E0602: `Self` in the supertrait's argument is not the impl target |
| `s1` | Rust's four comparison traits written as user traits | stops at the `m1` error: `Eq : PartialEq<Self>` cannot be written today |

Read from the source:

- **What `src/` keys on by name** (string comparisons and `get_trait_type_from_env`): `Drop`, `Copy`, `Clone`, `CloneInto`, `Deref`, `DerefMut`, `Sized`, `Escapable`, `Acyclic`, `Send`, `Sync`, `Comptime`, `Runtime`, `IndexUnchecked`, `IndexUncheckedMut`, `Fn`/`FnMut`/`FnOnce`, `Future`. No operator trait, no `Eq`, `Ord`, `Hash`, `Index`, `Iterator`, `From`, `RangeOp`. Operators are found by member name (`%`, `index`, `into_iter`, `next`); unary `-`, `!`, `~` go through the prelude's own `(-)`, `(!)`, `(~)` modules; derive rules are registered by the prelude (`derive_rule(Eq, __derive_eq)`). At the tag `v0.2.79` no operator trait name, `Eq` or `Ord` is in a string literal of `src/` either.
- **The four names in `src/`:** comments in three files and the hint rows of `src/diagnostics.yo:740`–`743`. In the rest of the tree: 121 lines of `std/prelude.yo`, `tests/prelude.test.yo`, `tests/parameter-modes.test.yo`, two cli-case goldens, three `docs/` pages per language, the pack, `yo-design`, and plans. `Rem`, `Neg`, `Shl`, `Shr` are bound nowhere in `std/`, `src/` or `tests/`.
- **std already says `rem`, `neg`, `shl`, `shr`:** `checked_rem`, `wrapping_rem`, `rem_euclid`, `checked_rem_euclid`, `checked_neg`, `wrapping_neg`, `overflowing_neg`, `checked_shl`, `checked_shr`, `wrapping_shl`, `wrapping_shr`, `overflowing_shl`, `overflowing_shr`. The doc comment of `rem_euclid` explains that `%` is not a modulo.
- **`Ord` in std:** `sort`, `sort_unstable` (`a.* < b.*`), `sort_by_key` (`key(a) < key(b)`), `binary_search`, `Iterator.min`, `BTreeMap._find` and `PriorityQueue` all compare with operators. `.cmp(` appears once in non-test std outside the prelude (`net/addr.yo`). D3.3 is the maintainer's decision of 2026-08-23 and its text ends "`PartialOrd` can be ADDED later — the reverse is impossible".
- **Census for a split:** `Eq(` 74 `src` / 135 `std` / 131 `tests` / 34 `docs`; `Ord(` 6 / 71 / 34 / 16; derives naming `Eq` 19 / 4 / 67, `Ord` 1 / 1 / 9.

## 3. Q1. The operator traits

| Today | Becomes | Operator | Member | Why |
| --- | --- | --- | --- | --- |
| `Add`, `Sub`, `Mul`, `Div`, `BitAnd`, `BitOr`, `BitXor` and twins | unchanged | `+ - * / & \| ^` | the symbol | already Rust's |
| `Mod(Rhs)`, `ComptimeMod(Rhs)` | `Rem(Rhs)`, `ComptimeRem(Rhs)` | `%` | `(%)`, `Output` | a misnomer, not only an abbreviation: `%` is a remainder (`r1`) |
| `Negate`, `ComptimeNegate` | `Neg`, `ComptimeNeg` | unary `-` | `neg`, `Output` | Rust's name; the member already is Rust's `Neg::neg` |
| `BitLeftShift(Rhs)`, `ComptimeBitLeftShift(Rhs)` | `Shl(Rhs)`, `ComptimeShl(Rhs)` | `<<` | `(<<)`, `Output` | Rust's name; std's methods say `shl` |
| `BitRightShift(Rhs)`, `ComptimeBitRightShift(Rhs)` | `Shr(Rhs)`, `ComptimeShr(Rhs)` | `>>` | `(>>)`, `Output` | the same; semantics are Rust's (`r1`) |
| `LogicalNot`, `ComptimeLogicalNot` | unchanged | `!` | `(!)`, yields `bool` | no Rust counterpart |
| `BitNot`, `ComptimeBitNot` | unchanged | `~` | `(~)`, `Output` | sits in Rust's `BitAnd`/`BitOr`/`BitXor` family |

1. **Why rename.** The maintainer's observation is right and it is wider than `Mod` against `Negate`: three-letter `Add`/`Sub`/`Mul`/`Div`/`Mod` stand beside the full words `Negate`, `BitLeftShift`, `BitRightShift`. Rust's set is uniform, a model already knows it, and std's own method families use those four roots. The only reason recorded for keeping the Yo names was the one retracted in §1.
2. **`neg` stays a named member.** It is the one operator member that already matches Rust. A symbol member `(-)` would give every numeric type two members named `-`, `Sub`'s and `Neg`'s. `a - b` still resolves in that state (`k1`), but two traits declaring one member name on one type is the shape #2085 filed (one of them is picked silently), and `T.(-)` would no longer name one function.
3. **`Not` stays unbound.** Rust's `Not` is one trait with an `Output` for `!` on both `bool` and integers. Yo has two operators, and `!` always yields `bool`. Bound to `LogicalNot`, a Rust-shaped `impl(Flags, Not(Output : Flags, …))` fails on `Output`; bound to `BitNot`, the impl is accepted and `!flags` still does not call it. Unbound, E0401 states the fork in one line. `LogicalNot` is then the one long name left, and it is the one with no Rust equivalent.
4. **The intrinsics keep their names** (`__yo_op_mod`, `__yo_op_not`, `__yo_op_bit_complement`): the compiler keys on those and no user writes them.

## 4. Q2. `Eq(Rhs)` and `Ord(Rhs)`

**What exists.** `Eq(Rhs)` is Rust's `PartialEq<Rhs>` in shape and in law (`nan == nan` is false). `Ord(Rhs)` is `PartialOrd<Rhs>`'s four operators plus a `cmp` that is contractually total, which floats override (NaNs equal, greater than everything, `-0 == +0`). There is no reflexivity or totality marker. Float map keys are excluded only because floats have no `Hash` (`d9`).

**Three options.**

| Option | What a Rust-trained model meets | Float NaN | Cost |
| --- | --- | --- | --- |
| K. Keep, and make std call `cmp` | `PartialEq`/`PartialOrd` are E0401 with a help line (not yet in `derive`, `d4`); `Eq`, `Ord`, `cmp` are as it expects | sorts, heaps and sorted maps place NaN after every number, deterministically. Generic user code that writes `a < b` under `Ord` stays IEEE | a std-only fix |
| R. Rename to `PartialEq(Rhs)`/`PartialOrd(Rhs)`, no split | the derive line half works: `Eq` and `Ord`, the names it writes in bounds, are now the unbound ones | as today | about 500 sites, for a worse mapping; `PartialOrd` with a total `cmp` is a new misnomer |
| S. Rust's four traits | everything verbatim | `f64` is not `Ord`: `xs.sort()`, `PriorityQueue(f64)`, `BTreeMap(f64, V)` are compile errors; `total_cmp` and a wrapper type replace them | a compiler fix first (`m1`), so a seed split; about 500 sites; `ComptimePartialEq`/`ComptimePartialOrd`; reverses D3.3 |

**Recommendation: K.**

1. `Eq` and `Ord` are already the names a model writes where it matters most, in bounds (`K : Hash + Eq`, `T : Ord`) and in `cmp`. The two names it writes only in derive lines and impl heads get a one-line help. R gives up the first to gain the second.
2. D3.3 wanted float sorts to compile and be deterministic. That is a user-facing property S removes, and S's replacement idiom in Rust (`partial_cmp(..).unwrap()`) is E0611 in safe Yo, so every float heap needs a wrapper type std does not have.
3. The measured failures (`e1`, `e2`, `e3`) are not evidence against the single trait. They are std not doing what the trait's doc comment says. Nothing in the design stops the fix.
4. S is not expressible today. `Eq : PartialEq<Self>` is the `m1` error. A parametric marker `Eq(Rhs)` with `where(Self <: PartialEq(Rhs))` would be expressible, but an equivalence "with `Rhs`" means nothing unless `Rhs` is `Self`.

**What K leaves inexact, stated plainly.** Under `where(T <: Ord(T))` the operator `<` is not guaranteed total; `cmp` is. Every `Ord` consumer in std got this wrong, so a convention will not hold on its own. Two things make it hold:

- the doc comments of `Ord` and of the docs' class-D row say it as a rule: "code that needs a total order calls `cmp`; the operators are the type's own and are partial on floats";
- std follows it (PR B), with NaN rows in the tests of every `Ord`-bounded algorithm.

**What would flip this to S** (the choice is the maintainer's, since it reverses his decision): ranking a compile-time rejection of NaN-unsafe generic code above float sorts that just work; wanting float keys in hash maps; or the verifier taking a bound's laws as axioms over `<` (V6 task 2), where a total-order axiom is false for `f64` under K and must be stated on `cmp` alone. If it flips: non-parametric `Eq` and `Ord` over `PartialEq(Rhs)` and `PartialOrd(Rhs)` with `partial_cmp`, after VBD, generation A being the `m1` fix. That fix is worth filing now for its own sake.

## 5. Q3. The other prelude traits

| Trait | Rust | Verdict |
| --- | --- | --- |
| `Index(Idx)`, `IndexMut(Idx)`, `Deref`, `DerefMut`, `Clone`, `Copy`, `Default`, `Drop`, `Hash`, `Hasher`, `Iterator`, `IntoIterator`, `DoubleEndedIterator`, `From`, `Into`, `TryFrom`, `TryInto`, `Send`, `Sync`, `Sized` | the same names | keep. Members match too: `index`, `index_mut`, `Output`, `deref`, `deref_mut`, `Target`, `clone`, `default`, `drop`, `hash`, `write`, `finish`, `next`, `Item`, `into_iter`, `IntoIter`, `next_back`, `from`, `into`, `try_from`, `try_into`, `Error` |
| `FromIterator` (`Elem`, `from_iter_new`, `from_iter_add`) | `FromIterator<A>::from_iter` | the name is Rust's; the shape is Yo's and S-1 already rewrites `from_iter_add`. Optional rider there: `Elem` → `Item`, so the three iterator traits use one word (0.6) |
| `RangeOp`, `RangeInclusiveOp` and twins | none: `..` is not overloadable in Rust, and `RangeBounds` is something else | keep. `Range` and `RangeInclusive` are the struct names, which are Rust's, so the operator trait needs another word |
| `IndexUnchecked`, `IndexUncheckedMut` | none (`get_unchecked` methods) | keep. A compiler protocol the verifier's elision calls; the compiler keys on both names, so a rename is a seed split with no Rust name to move to |
| `CloneInto` | `ToOwned::clone_into` is a different operation | keep. A compiler protocol (cloning through a `Dyn`), keyed by name, with a raw-pointer signature safe code cannot call |
| `Escapable` | roughly `T : 'static` | keep. Decision 43; a bound on origins has no Rust trait name, and the compiler keys on it |
| `Acyclic`, `Comptime`, `Runtime` | none | keep |
| `ComptimeToString` | none | keep, as VERDICTS-78 said. It yields a `comptime_str` and takes no `Formatter`; `ComptimeDisplay` would promise an `fmt` |
| `Comptime*` twins | none | keep the rule "`Comptime` + the runtime name"; four of them follow Q1 |
| `Integer`, `SignedInteger`, `UnsignedInteger`, `UnsignedCounterpart`, `ByteWidth` | none in std | keep |

## 6. Q4. Timing and PR shape

| PR | Release | Content | Gates beyond the usual |
| --- | --- | --- | --- |
| A | **v0.2.81, first PR after the v0.2.80 cut** | `v87-probes/rename.sh` over `std/`, `tests/`, `docs/`, `pack/`, `.github/instructions/`, `plans/reference/` and `STD_RUST_ALIGNMENT.md` §4, regenerated on the tip (read each `Mod` hit outside `std/`: the script renames the bare word). `src/diagnostics.yo`: delete the `Neg`, `Rem`, `Shl`, `Shr` rows; reword `Not` to "`!` is `LogicalNot` and yields `bool`; Rust's `!` on an integer is `~`, `BitNot`". `Rem`'s doc comment says "remainder, sign of the dividend; `rem_euclid` for the non-negative one". Comments in three `src/` files. AGENTS.md's historical-names table gains the row | `yo build` (`src/` changed); `prelude`, `parameter-modes` and the operator tests; `cli-diff-test.sh` with `a-rust-operator-trait-name-…` moved to `Not` and `lsp-analysis-resilience` re-recorded |
| B | v0.2.81 | std only: every `Ord`-bounded algorithm calls `cmp` (`sort`, `sort_unstable`, `sort_by_key`, `binary_search`, `BTreeMap`, `PriorityQueue`, `Iterator.min`/`max`); NaN rows in their tests; the `Ord` doc comment states the rule of §4 | the collection tests; `yo verify ./std/collections` |
| C | v0.2.81, with S-0's follow-ups | diagnostics: `derive` consults the Rust-name table (`d4`); a bare `Eq`/`Ord` in a derive or a bound says "write `Eq(P)`" (`d1`, `d3`); `!` at an integer slot names `~` (`r3`); a moved operand of a unary operator is E0901 (`u2`) | cli-cases; `diagnostics-registry` |
| D | v0.2.81 | prelude: the `(-)` and `(~)` dispatchers return `_Self.Output`, comptime twins included (`u3`); `BitNot` leaves `longdouble` (`r4`) | `prelude`, a test with `Output` ≠ `Self` |

- **Seed.** None of A–D needs a split. A was checked with the released v0.2.79 against the renamed std (§2), and v0.2.80 adds no name keying (develop was read). A is independent of VERDICTS-78's PR 1 and of S-1; all three edit the prelude, and A is a script, so it goes first and the others rebase over it.
- **`yo fix`: no.** Eight identifiers, no external users, and the in-tree sweep is the script. The example repositories get a grep and, if anything matches, a companion commit (five local checkouts have no match, §8).
- **No hint rows for the old names.** A stale `Mod` gets "did you mean `Add`" (`o1`). That is a cost only inside this tree during the sweep, and a row for a removed name is the shim the policy excludes (0.7).
- **Docs, both languages.** `DATA_TYPES.md`'s class-D row shrinks to `Not` → `LogicalNot`/`BitNot` with the reason "two operators where Rust has one"; `FUNCTIONS.md` and `TRAIT_OBJECTS.md` take the new names; the pack's row and `yo-design`'s row follow. The `Eq(T)`/`Ord(T)` row gains "code that needs a total order calls `cmp`".
- **The false sentence in v0.2.80.** If the tag is not cut yet, a docs-only fix replaces the cell "The compiler finds the operator traits by name" with "Yo's own names" in the four files. Otherwise v0.2.81's notes carry it under `### Retracted claims`, with PR A as the fix.

## 7. To file (the coordinator's; none was filed)

1. **S2.** std's `Ord`-bounded algorithms compare with `<` and never call `cmp`: `sort` leaves `0.5` after the NaNs (`e1`), `BTreeMap.insert(NaN, v)` overwrites another key's value (`e2`). Fixed by PR B.
2. **S2.** `~` on a `longdouble` passes `check` and emits C that clang rejects (`r4`).
3. **S2.** `Negate.Output` and `BitNot.Output` are ignored: an impl whose `Output` is not `Self` fails with an uncoded error raised inside the prelude (`u3`). Fixed by PR D.
4. **S2.** A supertrait clause that applies a parametric trait to `Self` is unsatisfiable (`m1`, `m2`).
5. **S3.** Four Rust-shaped spellings get no usable help (`d1`, `d3`, `d4`, `r3`), and a unary operator on a moved value is E0610 (`u2`). PR C.
6. **Question.** `!` on a number is C truthiness (`r2`): 22 prelude impls, on every integer and float type. Recommendation: delete them, so `!` is `bool`'s (explicit over implicit; `x == 0` is the spelling). The tree does not use them: std and 267 of 273 `src/` files check without them (§2). In the same question: unary `-` exists on the C-named unsigned types and not on `u8`–`u64` (`r5`); Rust has it on neither.

## 8. Not checked

- The example repositories: the local checkouts of `markdown-yo` (`0b57cce`), `3d_tetris`, `angry-birds`, `flappy-bird` and `hello-world-yo` name none of the four traits; their remote heads and the other repositories were not fetched.
- PR B's cost. `cmp` on an integer is the default (`<`, then `==`), so a `cmp`-based sort does up to two comparisons where it did one. Not timed.
- PR D was run on one probe (`u3`), not on `check ./std` or `./src`.
- `!` on a number in `tests/`, in `docs/` examples, in the six `src/` files of §2's last seed row, and in generic bodies no check instantiates.
- Stage 1 was not built on the renamed std. The evidence is the seed's `check`, the source reading of §2, and `n1`, which was compiled and run on it.
- The hint rows of #2084 are read from the source and the cli-case golden; the probe binary predates them.
- The `v0.2.80` tag does not exist yet; "v0.2.80 adds no name keying" is develop's source, not the cut.
- Rust's own definitions (`Rem`, `Not`, `total_cmp`, `ToOwned::clone_into`) are from memory, not fetched today.

---

## Adoption (coordinator, 2026-11-26 ~02:00)

The maintainer approved in advance ("Yes lets do what Fable will recommend", 2026-11-26 00:3x). Adopted as written:
- Q1: `Mod`→`Rem`, `Negate`→`Neg`, `BitLeftShift`→`Shl`, `BitRightShift`→`Shr` (+ `Comptime*` twins); members unchanged; `LogicalNot`/`BitNot` kept; `Not` unbound with its hint row.
- Q2: keep `Eq(Rhs)`/`Ord(Rhs)`, no rename, no split; std's `Ord` consumers call `cmp` (PR B).
- Q3: no other prelude renames; `FromIterator.Elem`→`Item` optional rider on S-1.
- Q4: PRs A (scripted rename, first in v0.2.81 after the cut), B (`cmp`), C (diagnostics), D (`Output` dispatch, `longdouble`); no `yo fix`, no old-name hint rows.
- Retraction: the false "compiler finds them by name" cell is fixed docs-only BEFORE the v0.2.80 tag (filing lane).
- `!` on numbers (to-file item 6): filed as an `issues/questions/` doc with Fable's Recommendation (delete the 22 impls, ride PR D); surfaced to the maintainer, who may veto.
- To-file items 1–5 filed by the filing lane.
