# VERDICTS-99 — derive or delete (Fable 5.2, 2026-12-06)

Status: decided. The maintainer answered §6 on 2026-12-06: option B (keep the builtin `derive` and the shape forms, unschedule RF-2), and Q3 to Q7 as recommended (`Error` and JSON leave the list, which is seven traits; JSON is J3; RF-1a and RF-1b are firm; the laws of a derived impl are a planned GCM-4 item; exact struct patterns are filed as a question). The plan edits of §5.1 and §5.2 are applied in `plans/backlog/EXTENSIBLE_DERIVE.md`, `plans/backlog/RF2_USER_DERIVE.md`, `plans/reference/REMOVE_MACROS.md`, `plans/backlog/GENERIC_CONTRACT_MODEL.md`, `plans/ROADMAP.md` and `plans/README.md`; Q7 is `issues/questions/2026-12-06-should-a-struct-pattern-name-every-field.md`. The text below is the consultation as delivered.

Question: should `derive` be deleted (A), kept as the builtin with shape forms and no RF-2 (B), or kept as adopted with RF-2 (C)?

## 1. Verdict

**B. Keep the builtin `derive`, keep the shape forms (RF-1), unschedule RF-2.** Two trims are recommended separately (§6 Q3, Q4): `Error` and JSON leave the list, which is then seven language-level traits.

**The decisive reason.** `derive(P, Eq(P))` is not a short way to write a body. It states that no body exists: no per-field decision a writer can get wrong and a reader must check. Text costs a model nothing, but each of those decisions needs a check that no tool makes today (`s02`, `s10`, `s13`), and a `Copy` type cannot be declared at all without `derive` (`s14b`, `s17a`). The premise "repetition is free" is true one level up, for RF-1's one-line impl, which holds no per-field decision. So the piece that is paid for convenience alone is RF-2 (about +1,250 lines, a new bound, a new receiver form), not `derive`.

### 1.1 How each claim held up

| Claim | Finding |
| --- | --- |
| Maintainer: "it will just be verbose" | True for most of this tree. 1,028 of 1,666 derivations are `Copy` markers and their `Clone`; 435 more are `Clone` bodies, which are verbose and caught when stale. False for 164 bodies in the silent class and for a wrong pair (`s10`), which is silent in every class. The cost is small for the tree (about +0.8%) and large where types are defined (+35% to +125% in four `src` files; 40 to 80 lines per record type in an application) |
| Coordinator: "handwritten impls go stale silently" | True for 164 of the 638 bodies. A written `Clone`, `Default` or `FromJson`, and an enum impl with positional patterns and no wildcard arm, are caught (`s01`, `s06`, `s08a`) |
| Coordinator: "reading 1,680 derivations as boilerplate costs context" | Small in total: about 109 KB of impl text, +0.8% in lines (estimated). It is concentrated in the files a reader opens first |
| Coordinator: "derived traits have a fixed meaning the verifier can use" | Not today. The verifier reads no struct receiver and assumes nothing about a derived impl (`s13`; `REMOVE_MACROS` Q5 is open). It is a reason only if Q6 is planned |
| Coordinator: "`Copy` is not a member body" | Stronger than stated. Today a `Copy` type needs `derive`: the marker alone is E0602 and a written `Clone` beside it is rejected. A must add a rule by which the compiler writes that `Clone`, which is a derivation under another name (§4.1) |
| Coordinator: "the real complexity is RF-2; B is the simplicity win" | Agreed, with the price named: a library's trait costs one line per type, not one word, and JSON is the first library (§4.4) |

### 1.2 Why not A

- **What A gets right.** It is the smallest compiler: about 3,150 lines less than the adopted plan, with no emit-diff gate. Most of what it expands in this tree is safe to write by hand.
- **What it costs.** 638 bodies here, and five per record type in an application. For `Eq`, `Hash`, `Ord`, `Debug` and `ToJson` no idiom makes a body safe, because Yo has no exact struct pattern, no unused-binding rule, and no verifier support for a struct receiver (§2). A stale `Eq` beside a full `Hash` breaks the type as a `HashMap` key with no diagnostic: `a == b` prints `true` and `contains_key(&b)` prints `false` (`s18`).
- **It does not remove the concept.** 62% of today's derivations are `Copy` and its `Clone`. A keeps them as an impl the compiler writes from the type's shape.
- **A model reads too.** The loop that makes model-written code reliable is "the compiler reports, the model fixes". A stale or mispaired body is the case where the compiler reports nothing.

### 1.3 Why not delete the word once shape forms exist

With RF-1b every listed trait could be a written impl whose body is a form, `impl(P, Clone(clone : (self -> Type.map_fields(self, clone_field))))`, and the compiler's table could go. That is one mechanism instead of two, and it cannot go stale. I do not recommend it:

- RM-3 would have to wait for RF-1b, whose form set is still open (`EXTENSIBLE_DERIVE` O1 to O3), and the freeze leaves no slack.
- Decision 36 depends on the compiler knowing that a `Clone` is the derived one (`s14b`). A form body would have to be recognized as such.
- The seven traits are used 1,631 times; the form line has three parts where the word has none. For the language's own traits the word is the more exact statement.

### 1.4 Why not C

- C as adopted ends with three mechanisms for one job: the compiler's table, the shape forms, and derivation impls over `Fields(B)`.
- RF-2 has no user. The tree's 16 user-rule derivations are tests of the mechanism. Its work lands in the generic checker after the freeze.
- What can be wrong in RF-1's line is the start value or the helper. That is wrong for every value of the type, so the first test finds it. A per-field slip is wrong for one field and no test finds it. The risk RF-2 removes is the small kind.
- C is the better end state only if the table becomes transitional: after RF-2c the six structural traits move to std derivations and the compiler keeps `Copy`. Then there are two mechanisms, and `derive` means one thing for every trait. If the maintainer keeps RF-2, I recommend planning that step (Q2).

### 1.5 What would change this verdict

- **Toward C:** a named trait outside the list with many implementing types, in real code, where the one-line impl is shown to be the problem.
- **Toward A:** nothing found here. An exact struct pattern, an unused-binding rule and the verifier's struct subset would shrink the silent class to the wrong pair, and `Copy` would still need its rule.

## 2. The staleness question

Question: when a field or a variant is added to a type, does a written impl stop compiling? All rows are **measured** today on `yo-e3d-271e3ef99` with the tree's `std` (probes in `probes-derive-or-delete/stale/`).

| Written impl | Idiom | A field or variant is added | Probe |
| --- | --- | --- | --- |
| Struct `Clone`, `Default`, `FromJson` | Builds the value with the constructor | **Caught.** E0603 `Missing field "z"` | `s01` |
| Struct `Eq`, `Hash`, `Ord`, `Debug`, `ToJson` | Reads fields, `lhs.x == rhs.x` | **Silent.** Compiles; `a == b` prints `true` for values that differ in `z` | `s02` |
| The same | `{ x, y } := lhs` binder | **Silent.** The binder picks fields; it is not a check | `s03` |
| The same | `match(lhs, P(x, y) => …)` | **Silent.** A struct pattern is partial | `s04` |
| The same | An exact struct pattern | **Does not exist.** `P(x, y, ..)` is E0609 ("a struct pattern matches only the fields it names"); `P(a, b)` is E0406 (the names are labels, not positions) | `s05a`, `s05b` |
| Enum, any trait | Positional payload pattern `.Rect(w, h)` | **Caught.** E0626 `Variant "Rect" has 3 fields; the pattern has 2 sub-patterns` | `s06` |
| Enum, any trait | Labeled payload pattern `.Rect(w : w, h : h)` | **Silent.** Prints 3 for a payload that sums to 103 | `s07` |
| Enum, any trait | Positional pattern that binds the new field and does not use it | **Silent.** No unused-binding diagnostic exists | `s09` |
| Enum `Eq`, new variant | Outer `match` lists every variant (the shape `derive` generates) | **Caught.** E0607 `Match expression is not exhaustive. Missing case: .Tri(_)` | `s08a` |
| Enum `Eq`, new variant | Outer `match` ends in `_ => false` | **Silent.** Compiles; `Tri(1) == Tri(1)` prints `false` | `s08b` |
| Any `Eq` | Every field named, one pair wrong (`lhs.h == rhs.w`) | **Silent.** Two equal values print `false` | `s10` |
| Control: `derive(P, Eq(P))`, `derive(Shape, Eq(Shape))` after the same additions | | Correct: `false`, `true` | `s12` |
| `yo verify` on the stale struct `Eq` and on a caller that requires `a.z != b.z` | | **Says nothing.** Both are `outside-subset` / `subset-error` ("parameter outside the integer/bool/array subset"). No obligation is generated | `s13` |

What this shows:

1. **The coordinator's staleness claim is true for part of the list, not all of it.** A written `Clone`, `Default` or `FromJson` is safe today: the constructor is exact. A written enum impl is safe if it uses positional patterns and no wildcard arm. A written struct `Eq`, `Hash`, `Ord`, `Debug` or `ToJson` is not safe, and no idiom makes it safe, because Yo has no exact struct pattern.
2. **By count, most of the tree's derivations are in the safe class.** `Clone` and `Copy` are 1,463 of 1,666 (88%). The silent class (`Eq`, `Hash`, `Ord`, `Debug`, `ToJson`, 164 derivations) is 10%. This tree is a compiler; an application has more `Eq`, `Hash`, `Debug` and JSON.
3. **An exhaustive-destructuring idiom could be added, and it would still not make option A safe.** Rust's answer is an exact struct pattern (`let Point { x, y } = self;`). Yo could flip its struct patterns to exact with `..` as the opt-out. Three gaps remain:
   - It is a convention. Nothing makes a written `Eq` destructure. `lhs.x == rhs.x` still compiles. Enforcing the convention needs a lint that knows which impls are "structural", and that is the stale-impl lint M-4 rejected because it has no exact definition.
   - Naming a field is not using it (`s09`). A check that a bound name is used would be a second new rule.
   - It does not catch a wrong pair (`s10`). That bug is present when the impl is first written, type-checks whenever two fields share a type, and is the typical slip in repeated code.
4. **No tool catches it later.** The verifier cannot read a struct receiver today (`s13`), and `Eq`, `Hash` and `Ord` carry no contract that says "structural". The only planned mechanism that closes the gap is the one that removes the written body: `derive` for the ten, a shape form for the rest (RF-1).

So staleness alone does not decide the question: it covers about a tenth of today's uses, and a language change could shrink it further. What decides it is in §1 and §3: every written per-field body is a body that can be wrong (`s10`), and `derive` is the statement that no such body exists.

## 3. Costs of each option

RM-1 and RM-3 are common to all three options: macro definitions, the quote layer and `derive_rule` go (read, `REMOVE_MACROS` §4: `src` about −3,650, `std` about −1,070). The options differ in what stands where the ten rules stood.

### 3.1 Source lines under A

| What | Count | Label |
| --- | --- | --- |
| `derive` calls; derivations of the ten | 1,126; 1,666 (`src` 387, `std` 286, `tests` 993) | measured (`census.py`) |
| Derivations that are `Clone` or `Copy` on a `Copy` type | 1,028 (517 + 511); 551 calls derive nothing else | measured (`census2.py`) |
| Derivations that need a written body | 638: 435 `Clone`, 78 `Eq`, 39 `Hash`, 29 `Error`, 23 `Debug`, 21 `Ord`, 7 `Default`, 6 JSON | measured |
| Of those, in the silent class of §2 | 164 (`src` 14, `std` 6, `tests` 144) | measured |
| Net lines added | About +5,200 on 631,000 (+0.8%): `src` +2,500, `std` +640, `tests` +2,050 | estimated |
| Text added | About 109 KB of impls; all 1,126 calls are 45.5 KB today | estimated; measured |

- **The 1,028 `Copy` rows cannot be written by hand today** (`s14b`, `s17a`). The estimate assumes the new rule of §4.1: `impl(T, Copy())` alone gives the type its `Clone`. Without that rule A is about +8,000 lines, 517 of them a `Clone` body that may only repeat the bitwise copy.
- **Lines per written impl after `yo fmt`** (measured, `calib`): a four-field struct is `Clone` 1, `Eq` 1, `Hash` 11, `Ord` 10, `Debug` 18; a four-variant enum is `Clone` 1, `Eq` 14, `Hash` 21, `Ord` 18, `Debug` 24. Five traits on the two types: 119 lines and 3,868 bytes, against 2 lines and 116 bytes derived.
- **The growth is small for the tree and large for the files that define types.** Estimated: `src/types/tags.yo` +165 on 133 lines, `src/doc/model.yo` +152 on 289, `src/token.yo` +140 on 378, `src/verifier/terms.yo` +127 on 363. Those are the files a reader opens first.
- **This tree understates an application.** A compiler's types are mostly `Copy` markers and `Clone`. A program with records that are compared, hashed, printed and serialized pays the `calib` numbers: about 40 lines per struct and 80 per enum, where it writes one line today.

Under B and C no source line changes (`REMOVE_MACROS` D10).

### 3.2 Compile time

| Form | `yo check` cost per impl | Label |
| --- | --- | --- |
| A written impl | About 0.4 ms | measured (`EXTENSIBLE_DERIVE` `t_*300`) |
| Today's `derive_rule` | About 24 ms for a struct; `issues/fixed/derive-clone-costs-17-ms-per-type.md` | measured there |
| RM-2's builtin `derive` | At most twice the written impl (its gate), so under 1 ms | read; not built |
| An impl whose body is a shape form (RF-1) | About 1.6 ms | measured there, hand-lowered |
| RF-2's `derive(T, MyTrait)` | About 2 ms | estimated (`RF2_USER_DERIVE` §2.3) |

Compile time does not separate A from B. On `yo check ./src` (387 derivations) the difference is at most 0.2 s (estimated). Both remove today's rule cost, which is 7 to 9 s there (estimated from the per-derivation measurements). I did not re-measure: the box ran at load 18 and the run was cut off (`timing/` has one row).

### 3.3 Compiler code

| Piece | A | B | C | Label |
| --- | --- | --- | --- | --- |
| RM-2a–c, the ten builtin generators | 0 | About +1,100 | About +1,100 | read (estimated in the plan) |
| `src/evaluator/builtins/derive.yo` (965 lines today) | Deleted whole | Keeps its entry point; the rule-calling part (about 280) goes | As B | measured; read |
| RF-1a, RF-1b, the shape forms | 0 | About +800 | About +800 | read (estimated) |
| RF-2a–c: `Fields(B)`, the `derive(T)` receiver, the second source | 0 | 0 | About +1,250 | read (estimated) |
| The `Copy` rule (§4.1): `Clone` from `Copy`, replacing E0602's check and decision 36's hand-written-`Clone` check | Small, new | 0 | 0 | estimated |
| A one-off expander for the tree | Small: today's rules already build each body as text, so a knob can print it. Deleted after use | 0 | 0 | estimated |
| **Against the adopted plan (C)** | About −3,150 | About −1,250 | 0 | |

A is the smallest compiler. It also skips RM-2's hardest gate, the emit-diff of builtin against rules. B and C keep a closed table in the compiler that names four traits outside the prelude.

### 3.4 Migration and the seed

- **A:** two generations, the same two releases as RM-2 and RM-3. Generation A: the compiler accepts `impl(T, Copy())` with no `Clone`, and the 638 bodies are written and reviewed (the seed accepts a written impl today, `s15`, `s16`). Generation B, on a seed that has the `Copy` rule: the 551 `Clone`-and-`Copy` calls in `src` and `std` become one marker line each, and `derive` is deleted with RM-3. The example repositories are expanded by hand. A permanent `yo fix` is not needed, because nobody outside has code to migrate.
- **B:** as adopted. No source changes. One seed boundary (RM-3).
- **C:** as B, then RF-2 on v0.3.1–v0.3.2 and one more seed for RF-J.

### 3.5 Docs, pack, diagnostics

Measured in the main checkout: `docs/en-US` has 55 `derive(` calls in 11 files, and `docs/zh-CN` the same 55; `DERIVE_TRAITS.md` is 336 lines in each language; `pack/context.md` has 6; `yo-syntax.instructions.md` has 19 lines on it; about 30 lines of compiler diagnostics and `yo explain` examples in `src` write `derive(`; 49 cli-cases mention it.

- **A:** all of it is rewritten. The chapter becomes "the standard impl of each trait" and must show the body of each of the nine for a struct and for an enum, because a model now has to write them. The pack grows by the same bodies. The help of the most common ownership error ("give the type `derive(T, Copy, Clone)`") stays one line only for `Copy`; for a move-only type it becomes "write a `Clone` impl".
- **B:** the rewrite RM-3 already plans (the `derive_rule` chapter goes; "write the `impl`" for a trait outside the list), then RF-1's chapter on shape forms.
- **C:** B, plus RF-2c's chapter, `Fields(B)` and the `derive(T)` receiver in the pack and in `yo explain`.

### 3.6 What the lines buy

| | A | B | C |
| --- | --- | --- | --- |
| Per-field bodies a writer can get wrong and a reader must check | 638 in this tree; five per record in an application | 0 for the listed traits | 0 |
| For a user's trait, per type | A full body | One line: a form, a start value, a helper | One word |
| What can be wrong in that per-type text | Any field or pair (`s10`); found by no tool | The start value or the helper. Wrong for every value of the type, so the first test finds it | Nothing |
| Things to learn | `impl` | `impl`, `derive`, six forms | `impl`, `derive`, six forms, the derivation impl and `Fields(B)` |

## 4. Copy, Error, generic derives, JSON under each option

### 4.1 `Copy`

Today (measured):

- `derive(P, Copy, Clone)`, or `derive(P, Clone)` beside `impl(P, Copy())`, is accepted (`s14a`).
- `impl(P, Copy())` with no `Clone` is E0602: "Copy requires Clone … and the compiler never writes the Clone impl" (`s17a`–`s17c`).
- A written `Clone` beside `Copy` is rejected: "a Copy type's clone() is the bitwise copy, so a hand-written Clone impl can only repeat it or contradict it. Write derive(P, Clone) instead" (`s14b`, decision 36).

So **a `Copy` type cannot be declared without `derive` today.** That is 511 types and 1,028 of the 1,666 derivations (62%).

| Option | What happens to `Copy` |
| --- | --- |
| **A** | One of the two rules above must be reversed. (i) `impl(T, Copy())` alone gives the type its `Clone`, the bitwise copy. This is the exact choice: decision 36 already says a `Copy` type has only one legal `Clone`. It is also a derivation under another spelling: the compiler writes an impl that the line does not name. (ii) A written `clone : (self -> self.*)` is allowed. Then the compiler either checks that the body is that one body, which is a `derive` spelled as a body, or does not check, and a type's `clone()` can differ from its copy. I would pick (i). A type that is `Copy` for some instantiations and only `Clone` for others (the case E0602's help covers) then has a written `Clone` and a provided one for the same type; the rule "for a `Copy` instantiation `clone()` is the copy" has to cover it. Not probed |
| **B**, **C** | Unchanged. `Copy` stays in the compiler's list and never becomes a std derivation (`RF2_USER_DERIVE` M-e) |

A does not delete "the compiler provides an impl from the type's shape". It keeps it for 62% of today's uses and renames it.

### 4.2 `Error`

`` derive(E, Error(.NotFound => `not found ${code}`, .Closed => `closed`)) `` is enum-only. It writes `impl(E, Display(fmt : …), Error())`, where the `Display` body is a `match` on `self` whose arms are the user's (read, `std/error.yo`). The payload fields are bound under their own names without being written (`REMOVE_MACROS` D11). 29 uses: 18 in `std`, 11 in tests.

Written by hand it is two statements (`s16`, same output):

```yo ignore
impl(E, Display(fmt : ((self, f) -> f.write(&match(self, .NotFound(code) => `not found ${code}`, .Closed => `closed`)))));
impl(E, Error());
```

- **The written form is in the caught class of §2.** A new variant is E0607 (`s08a`). A new payload field is E0626 with positional patterns (`s06`).
- **`Error` is the one member of the list that is not a derivation.** Its body is written at the site. The compiler adds only the pattern binders, and those are implicit. None of the reasons for `derive` in §1 applies to it: a body exists, and its meaning is not fixed by the type's shape.
- It has costs of its own: the open S2 (`issues/retired/derive-body-field-name-collides-with-a-builtin-type.md`: a field named `unit` breaks it), `REMOVE_MACROS` Q4 (arms by order or by name), "enums only", and no generic error enums.

| Option | `Error` |
| --- | --- |
| **A** | Written, as above |
| **B**, **C** as adopted | A builtin arm form in RM-2c (D11) |
| **Recommended under B and C** | `Error` leaves the list. The 29 sites become the two statements (about +100 lines, estimated). RM-2c loses its arm form and its field-name fix; the S2's reproducer has no form left to run; Q4 is void. The written pattern names the fields the message uses, which is the explicit spelling |

### 4.3 Generic derives

122 of the 1,126 calls are generic (41 in `std`, 81 in tests): `derive(generic(U : Type), where(U <: Clone), Wrapper(U), Clone)`.

- The user already writes the binders and the bounds in the `derive`. The compiler adds only the body. The written twin, `impl(generic(U : Type), where(U <: Clone), Wrapper(U), Clone(clone : …))`, is accepted and gives the same result (`s15`).
- So the generic form is neutral between the options. A missing bound is silent in both spellings today and a definition-time error in both under GCM-3 (`RF2_USER_DERIVE` `p8`).
- **A:** each generic call is expanded like any other. A generic `Copy` uses the rule of §4.1.
- **B:** unchanged (`REMOVE_MACROS` D10). A shape form is legal on `Wrapper(T)` inside a generic `impl` (`EXTENSIBLE_DERIVE` `f1`), so a user trait on a generic type is the same one line.
- **C:** the same surface for a user trait; the derivation is instantiated under the bounds the `derive` states.

### 4.4 JSON

Six derivations today (three `ToJson`, three `FromJson`), all in tests, structs only. An application is where it counts.

| Option | A serialized type writes | A new field |
| --- | --- | --- |
| **A** | Two bodies, one entry per field in each | `FromJson` is caught (it builds with the constructor, `s01`). `ToJson` is silent: the field is not written out and nothing reports it |
| **B** | A one-line impl per trait whose body is a shape form over std's per-field helper (from RF-1b). Whether the compiler also derives JSON before that is the choice below | Covered |
| **C** | `derive(T, ToJson, FromJson)` throughout; from RF-J it instantiates a std derivation | Covered |

Under B, RF-J cannot keep the word `derive` for JSON once it leaves the compiler. Three choices:

| | JSON under B | Cost |
| --- | --- | --- |
| **J1** | `ToJson` and `FromJson` stay in the compiler's list for good | The compiler names a data format. The next format (TOML, a database row) gets the one-line form anyway, so there are two spellings for one job |
| **J2** | RM-2c builds them; RF-J later moves them to forms | `derive(T, ToJson)` stops compiling at RF-J. After the v0.2.90 freeze that breaks 0.3 programs. About 150 compiler lines (estimated) are written to be deleted |
| **J3** | Never builtin. RM-3 rewrites the six test derivations as written impls. RF-J, right after RF-1b, adds std's per-field helpers and documents the one-line impls | Between RM-3 and RF-1b (v0.2.87 to v0.2.89) a JSON impl is a written body. If RF-1 slips past the freeze, 0.3.0 has no JSON derivation |

I recommend J3, with RF-1 made firm (Q4, Q5). It is M-2 as first recommended ("std code over the forms"), without building what is then removed. The visible price of B is here: a library's trait costs one line per type, not one word, and JSON is the first library.

Neither B nor C can rename or skip a field: Yo has no field annotations. A type that needs that writes the impl under every option.

## 5. Adopted decisions that change

The verdict is B (§1). §5.1 lists what B changes. §5.2 lists the extra rows if Q3 and Q4 of §6 are accepted. §5.3 lists what stays.

### 5.1 Under B: RF-2 is unscheduled

| Document | Row or sentence | Becomes |
| --- | --- | --- |
| `EXTENSIBLE_DERIVE` | Status line ("M-1 amended: user traits get the one-word `derive(T, MyTrait)` via RF-2") | M-1 as first recommended: the `derive` list is closed, a user's trait gets a written `impl` whose body is a shape form, RF-2 is a design record with no release |
| | §1 item 4, last sentence ("RF-2 later abstracts that impl over the type") and item 5 | Deleted; item 5 says the one-word spelling for a user trait is not planned |
| | §4, row **RF-2** and the paragraph "Gates for RF-2" | Out of the staged pieces |
| | §4, row **RF-J** | Depends on RF-1b, not RF-2c. Content per Q4 |
| | §5, bullet RM-2 ("A second derivation source is needed only by RF-2") and bullet §9.1 ("true until RF-2 lands") | No second source. The `PHILOSOPHY.md` clause "for a fixed list of traits" stays true |
| | §6, row v0.3.1–v0.3.2 | Deleted. Row v0.2.88–v0.2.89 loses "if a lane is free" (Q5) |
| | §9, **M-1** "Decided" cell | Re-decided, as recommended |
| `RF2_USER_DERIVE` | Status line ("Adopted … RF-2a to RF-2c are scheduled for v0.3.1 to v0.3.2") | "Design record, not scheduled." It stays in `backlog/` as parked. M-a to M-f remain the design if a real trait reopens it; M-g is moot |
| | §7 schedule; §2.4's row for `ToJson` and `FromJson`; M-e | Void |
| | §5 "What changes elsewhere" (the additions to `GENERIC_CONTRACT_MODEL`: the derivation impl under "Bodies covered", a shape form "provided by a `derive(T)` receiver") | Not made. `GENERIC_CONTRACT_MODEL` has no such text yet (read) |
| | **M-h** and §9's three findings | **Unchanged.** The privacy rule and the filed issues do not depend on RF-2 |
| `REMOVE_MACROS` | Status line; §2.2 row `derive_rule`; §3.2 (the hint's third stage); §3.3 last paragraph; §3.5 heading, its third bullet and its status paragraph; **D6**; §8 row **RM-F**; §9 row v0.2.88–v0.2.89; §10 **Q1**; §11 **M3** "Decided" cell; §12; §13 fourth bullet | Each drops "then the one-word `derive(T, MyTrait)`" or "RF-2". User derivation is the shape-form `impl` |
| | §3.3 "Structure (D-M3)": "selecting a *derivation source* … The 'closed list' of D7 is the content of the table, not a property of the entry point" | The entry point resolves the trait's identity and indexes the table. The list is closed. The shared field and variant walker stays, because RF-1 lowers through it |
| | **D7** ("until EXTENSIBLE_DERIVE RF-2 lets a user trait be derived … RF-J later moves `ToJson` and `FromJson` out, leaving eight") | The list is closed. Its content per Q3 and Q4 |
| | **D-M3** ("A user derives their own trait as `derive(T, MyTrait)` …") | "A user derives their own trait with a written `impl` whose body is a shape form (RF-1)" |
| | **D15** ("for every derivation source") | Same rule, same release (RM-2a). The words "for every derivation source" go: there is one |
| | §9.1 ("is revised in the PR that lands RF-2") | The sentence is final as RM-3 writes it |
| | **RM-2 scope** (RM-2a, RM-2b, RM-2c; v0.2.86) | Unchanged under B alone |
| `ROADMAP.md` | Lane A, "No macros" paragraph: "and then the one-word `derive(T, MyTrait)` (RF-2, `RF2_USER_DERIVE`, adopted 2026-12-06: a `derive(T)` impl beside the trait over the `Fields(B)` bound, v0.3.1–v0.3.2; neither gates the freeze)" | Ends at "user derivation returns as shape forms (EXTENSIBLE_DERIVE RF-1, v0.2.88–89)" |
| | Row v0.2.86 ("RM-2 (`derive` a compiler builtin over ten traits …)") | Unchanged under B alone |
| | Rows v0.2.88 and v0.2.89 (RF-1a, RF-1b "if a lane is free") | Firm, if Q5 is accepted |
| `plans/README.md` | The "VBD leftover" row: "user derivation after it: `EXTENSIBLE_DERIVE`, `RF2_USER_DERIVE`" | `RF2_USER_DERIVE` is named as parked |

### 5.2 Extra rows if `Error` and JSON leave the list (Q3, Q4)

| Document | Row | Becomes |
| --- | --- | --- |
| `REMOVE_MACROS` | **D7**, §3.3 "The list", **M2** | Seven: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (prelude) and `Debug` (`std/fmt`) |
| | **D8** ("the four traits outside the prelude … extend it to three more std modules") | One trait outside the prelude, one module |
| | **D11** and §3.3 "`Error`'s arms" | Void. An error enum writes its `Display` impl and `impl(E, Error())` |
| | **Q2** ("Should JSON derivation live in the compiler? Yes") | No. JSON derivation is std code over RF-1b's forms |
| | **Q4** (arms by name) | Void |
| | §8 row **RM-2c** | Deleted. RM-2 is RM-2a and RM-2b, about +850 |
| | §5.6, the row for `issues/retired/derive-body-field-name-collides-with-a-builtin-type.md` ("fixed in RM-2c") | Its reproducer is a `derive(E, Error(…))`, so it has no form left to run and is retired at RM-3. RM-2a keeps a field named `unit` as a test of the seven |
| | RM-3's content | Also rewrites the 29 `Error` sites and the 6 JSON derivations as written impls |
| `EXTENSIBLE_DERIVE` | §9 **M-2**; §4 row **RF-J** | RF-J is std's per-field JSON helpers and the documented one-line impls. It adds surface and removes none, so it can follow RF-1b in any release |
| `ROADMAP.md` | Row v0.2.86 | "over seven traits" |

### 5.3 What does not change

- RM-1, RM-3, RM-4, RM-5 and their releases. D1 to D5, D9, D10, D12 to D14.
- RF-1's design, its open questions O1 to O5 and its gates.
- M-4 (no `yo generate`, no `yo fix --write-impl`, no stale-impl lint).
- The `derive` surface for the listed traits, the generic form included. No source file changes under B alone.

## 6. Maintainer questions

| # | Question | Recommendation | Decided (maintainer, 2026-12-06) |
| --- | --- | --- | --- |
| **Q1** | Delete `derive` and write every impl (A)? | **No.** A adds 638 bodies to this tree, 164 of them in a class no tool checks (§2). It needs a new `Copy` rule that is itself a derivation (§4.1). It saves about 1,900 compiler lines against B, none of them written yet | No: `derive` stays (B) |
| **Q2** | RF-2 (`derive(T, MyTrait)`, `Fields(B)`, the `derive(T)` receiver): keep it scheduled for v0.3.1–v0.3.2 (C), or unschedule it (B)? | **Unschedule it.** Keep `RF2_USER_DERIVE` as the design record and reopen it when a named trait with many implementing types shows that one line per type is too heavy. The premise of today's question, "repetition is free for a model", is true for RF-1's line, which holds no per-field decision. It is false for a per-field body. So the premise removes RF-2, not `derive`. **If RF-2 is kept**, then plan M-e instead of "revisit": after RF-2c the six structural traits become std derivations and the compiler's table shrinks to `Copy`. Otherwise Yo ends with three mechanisms for one job (a table, the forms, derivation impls) | Unscheduled: `RF2_USER_DERIVE` is a parked design record |
| **Q3** | Does `Error` leave the `derive` list? | **Yes**, under B and under C. It is the one entry whose body is written at the site, and the compiler adds only implicit binders (§4.2). The written form is two statements and is in the caught class. RM-2c loses its arm form; one open S2 is retired | Yes: error enums write `impl(E, Display(...))` and `impl(E, Error())` |
| **Q4** | JSON under B: J1 (builtin for good), J2 (builtin, then moved), or J3 (never builtin; forms from RF-1b)? | **J3**, if Q5 is yes. If RF-1 may slip past the freeze, J1, so that 0.3.0 has a JSON derivation and nothing breaks later. Never J2 | J3 |
| **Q5** | Under B, is RF-1 still "if a lane is free"? | **No. Make RF-1a and RF-1b firm for v0.2.88 and v0.2.89.** Under B they are the only way to derive anything outside the list. They add surface and remove none, so they still do not gate the freeze; but a 0.3.0 without them has a closed list and nothing else | Firm: RF-1a in v0.2.88, RF-1b in v0.2.89; still not freeze gates |
| **Q6** | Should the laws of a derived impl become a planned item (`REMOVE_MACROS` Q5)? | **Yes, file it under GCM-4 when RM-3 lands.** "A derived trait has a fixed meaning the verifier can use" is a promise today, not a fact: the verifier reads no struct receiver (`s13`) and assumes nothing about a derived impl. The plan item is what makes it a reason | Yes: a planned GCM-4 item, filed when RM-3 lands |
| **Q7** | Should a struct pattern be exact, with `..` to opt out (§2, point 3)? Today `P(x, y)` is partial and `P(x, y, ..)` is E0609 | **Not as part of this decision.** File it in `issues/questions/`. It would let a hand-written `Eq` or `Debug` that chooses to destructure be caught when a field is added. Custom impls remain under every option, so the question stands on its own | Filed on its own: `issues/questions/2026-12-06-should-a-struct-pattern-name-every-field.md` |

## 7. Probe log

Binary `yo-e3d-271e3ef99` (v0.2.83, develop-built), `--std-path ~/Workspace/Yo/std` (main checkout `8dcba322d` for `s01`–`s16`; `4d0e1d15c` for `s17`, `s18` and the two censuses). Plans read from `origin/develop` `43210cd42`. The probes were in `~/Workspace/Yo-wt/v0273/fable/probes-derive-or-delete/` on the consultation's machine; they are not in the tree, and their paths are kept as historical references. Each `stale/` probe was compiled and, when it compiled, run. Labels: **measured** unless stated.

| Probe | Question | Result |
| --- | --- | --- |
| `stale/s01_clone_ctor` | Written struct `Clone` through the constructor, one field missing | E0603 `Missing field "z" in the call to P` |
| `stale/s02_eq_field_access` | Written struct `Eq` over two of three fields | Accepted; prints `true` for values that differ in `z` |
| `stale/s03_eq_binder` | The same with `{ x, y } := lhs` | Accepted; prints `true` |
| `stale/s04_eq_match_struct` | The same with `match(lhs, P(x, y) => …)` | Accepted; prints `true` |
| `stale/s05a_struct_rest` | `P(x, y, ..)` | E0609: "a struct pattern matches only the fields it names" |
| `stale/s05b_struct_positional` | `P(a, b)` on a struct with fields `x`, `y`, `z` | E0406 `Label "a" not found in struct P` |
| `stale/s06_enum_positional` | Written enum `Clone`, positional pattern one field short | E0626 |
| `stale/s07_enum_labeled` | A labeled payload pattern that omits the new field | Accepted; prints `3` (the payload sums to 103) |
| `stale/s08a_enum_eq_nested` | Written enum `Eq` with an exhaustive outer `match` and nested `match(rhs, …, _ => false)`; a variant `Tri` added | E0607 `Match expression is not exhaustive. Missing case: .Tri(_)` |
| `stale/s08b_enum_eq_wildcard` | The same with a closing `_ => false` on the outer `match` | Accepted; `Tri(1) == Tri(1)` prints `false` |
| `stale/s08t_enum_eq_tuple` | Enum `Eq` as `match((lhs, rhs), …)` over two references | E0926: the tuple needs values; the pair form is not available for a non-`Copy` enum behind `&` |
| `stale/s09_unused_binding` | `.Rect(w, h, d)` with `d` never used | Accepted, no diagnostic; prints `3` |
| `stale/s10_mispair` | `(lhs.w == rhs.w) && (lhs.h == rhs.w)` | Accepted; prints `false` for two equal values |
| `stale/s12_derive_control` | The same types with `derive` | Prints `false`, `true` (correct) |
| `stale/s13_verify_stale` | `yo verify` on the stale `Eq` and a caller with `requires(a.z != b.z)` | 3 functions: 2 `outside-subset`, 1 `subset-error`; 0 obligations |
| `stale/s14a_copy_marker` | `derive(P, Clone); impl(P, Copy());` | Accepted; prints `3` |
| `stale/s14b_copy_hand_clone` | A written `Clone` beside `impl(P, Copy())` | Rejected (uncoded): "Type "P" implements Copy, so its Clone may not be hand-written … Write derive(P, Clone) instead" |
| `stale/s14c_copy_noncopy_field` | `impl(P, Copy())` with a `String` field | Rejected at the impl, naming the field chain |
| `stale/s15_generic_hand` | `derive(generic(U : Type), where(U <: Clone), Wrapper(U), Clone)` and the `Eq` twin, written by hand | Accepted; prints `true` |
| `stale/s16_error_hand` | `derive(E, Error(.NotFound => …, .Closed => …))` beside its written form: `impl(E, Display(fmt : ((self, f) -> f.write(&match(self, .NotFound(code) => …, .Closed => …)))))` and `impl(E, Error())` | Accepted; both print `not found 4` |
| `stale/s17a_copy_alone`, `s17b`, `s17c` | `impl(P, Copy())` with no `Clone` impl: with a `.clone()` call, under a `where(T <: Clone)` bound, and with only a `:=` copy | All three rejected, E0602: "Type "P" cannot implement "Copy" without "Clone": Copy requires Clone, as Rust's Copy: Clone, and the compiler never writes the Clone impl. Write derive(P, Copy, Clone), or derive(P, Clone) beside impl(P, Copy())" |
| `stale/s18_eq_hash_mismatch` | A struct with `derive(P, Clone, Copy, Hash)` and a written `Eq` that misses `z`, used as a `HashMap` key | Accepted; `a == b` prints `true`, `m.contains_key(&b)` prints `false` after `m.insert(a, …)` |
| `calib/c_derive`, `calib/c_hand` | One four-field struct and one four-variant enum with `Clone`, `Eq`, `Hash`, `Ord`, `Debug`: derived, and the ten impls written by hand and run through `yo fmt` | Both print the same 13 lines. The derived form is 2 lines and 116 bytes; the written form is 119 lines and 3,868 bytes |
| `tools/census.py` | Every `derive(` call at line start in `src`, `std`, `tests` of the main checkout (`4d0e1d15c`), parsed; target shapes read from the same file; lines and bytes of the written impl estimated per trait and shape, fitted to `calib` | 1,126 calls, 1,666 derivations of the ten: 952 `Clone`, 511 `Copy`, 78 `Eq`, 39 `Hash`, 29 `Error`, 23 `Debug`, 21 `Ord`, 7 `Default`, 6 JSON; 16 more name a user rule (tests). By directory: `src` 387, `std` 286, `tests` 993. 122 calls are generic. The calls are 45.5 KB today |
| `tools/census2.py` | The same calls, split by whether the target is a `Copy` type | 517 of the 952 `Clone` derivations are on a `Copy` type; 551 calls derive nothing but `Clone` and `Copy`. 638 derivations would need a written body: 435 `Clone`, 78 `Eq`, 39 `Hash`, 29 `Error`, 23 `Debug`, 21 `Ord`, 7 `Default`, 6 JSON; 164 of them are in the silent class of §2 |
