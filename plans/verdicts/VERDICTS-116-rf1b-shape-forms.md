# VERDICTS-116 — RF-1b's shape forms: one arity per form, a context operand on every constructing form, `try_build` is a value (Fable 5.2, 2026-12-12)

Status: the verdict as delivered. The question, from the RF-1b lane: the exact spelling of `fold_fields2`, `map_fields` and `build`, with `plans/backlog/EXTENSIBLE_DERIVE.md` O2 and O3 never settled. No repo file is edited: the edits are listed at the end for the coordinator. The probes are in `v116-probes/` beside this file.

Fact base: `origin/develop` `0ec2648e9` (read in the worktree `v89-rf1b`, which is clean at that commit); RF-1a is `919076ef3` (#2426). **measured** = run today. Two binaries: the installed seed `yo 0.2.87` (no RF-1a; it ran the hand-lowered forms) and the develop-built binary of the worktree `v88-sicpfix` with its own `std` (it has RF-1a; `v116-probes/dev.sh`). **read** = from the source. *Judgment* = an assessment.

## Verdict

**Five spellings. Four are RF-1b; the enum build is RF-J's.**

| Form | Value | Helper | Stage |
| --- | --- | --- | --- |
| `Type.fold_fields2(a, b, init, helper, mismatch)` | `A` | `(fn(generic(F : Type), acc : A, name : &str, x : &F, y : &F, where(F <: Tr)) -> A)` | RF-1b |
| `Type.map_fields(x, ctx, helper)` | the type of `x`, the same variant | `(fn(generic(F : Type), ctx : C, name : &str, field : &F, where(F <: Tr)) -> F)` | RF-1b |
| `Type.build(T, ctx, helper)` | `T`, a struct | `(fn(generic(F : Type), ctx : C, name : &str, where(F <: Tr)) -> F)` | RF-1b |
| `Type.try_build(T, ctx, helper)` | `Result(T, E)`, `T` a struct | `(fn(generic(F : Type), ctx : C, name : &str, where(F <: Tr)) -> Result(F, E))` | RF-1b |
| `Type.build_variant(E, index, ctx, helper, otherwise)` and `Type.try_build_variant(…)` | `E`; `Result(E, Err)` | as `build`; as `try_build` | RF-J, with its first client |

| Question | Ruling | Confidence |
| --- | --- | --- |
| `fold_fields2`'s arity | Always five operands, for a struct and for an enum. Not four for a struct and five for an enum | 80% |
| `mismatch` | An expression of the fold's type `A`, evaluated only when `a` and `b` are different variants. Exactly one of `init` and `mismatch` is evaluated, once. For a struct it is checked and no code is emitted for it | 90% |
| `map_fields` | As recommended, plus a context operand: `Type.map_fields(x, ctx, helper)` | 80% |
| `build`'s source operand | Adopted: `Type.build(T, ctx, helper)`. `Type.build(T, helper)` is rejected | 90% |
| The enum index form | Its own name, `Type.build_variant`, not a fourth operand of `build`. Not in RF-1b | 85% |
| An index past the last variant | A fifth operand, `otherwise`, evaluated only then. No implicit panic | 70% |
| `try_build` or a flag | The name `Type.try_build`. No flag | 95% |
| What `try_build` evaluates to | `Result(T, E)`. It does not return from the enclosing function | 80% |

**One invariant covers all of it. A shape form has one arity, evaluates to a value for every input, and never panics or returns from the enclosing function on its own. A case that has no field to walk is an operand the writer supplies.** `mismatch`, `otherwise` and `try_build`'s `Result` are that rule applied three times.

Operand order is the same in every form: the subject (values, or a type), then the state (`init` or `ctx`), then the helper, then the case operand if there is one. The helper's parameters are the state, the field's name, then the field references.

## 1. `Type.fold_fields2(a, b, init, helper, mismatch)`

```yo ignore
// struct P(x, y):
helper(helper(init, "x", &a.x, &b.x), "y", &a.y, &b.y)
// enum S(Dot, Seg(p, q)):
match(a,
  .Dot => match(b, .Dot => init, _ => mismatch),
  .Seg(ap, aq) => match(b, .Seg(bp, bq) => helper(helper(init, "p", ap, bp), "q", aq, bq), _ => mismatch)
)
```

```yo ignore
eq_field :: (fn(generic(F : Type), acc : bool, name : &str, x : &F, y : &F, where(F <: Eq(F))) -> bool)(acc && (x == y));
ord_field :: (fn(generic(F : Type), acc : Ordering, name : &str, x : &F, y : &F, where(F <: Ord(F))) -> Ordering)(match(acc, .Equal => x.cmp(y), o => o));

(==) : ((lhs, rhs) -> Type.fold_fields2(lhs, rhs, true, eq_field, false))
cmp : ((lhs, rhs) -> Type.fold_fields2(lhs, rhs, Ordering.Equal, ord_field, Type.variant_index(lhs).cmp(&Type.variant_index(rhs))))
```

- `a` and `b` are lent as `fold_fields`'s operand is (`&x`, a field path, or a reference binding) and have the same type; two different types are E0636.
- Hand-lowered, both impls compile and give the right answers for a struct, an enum with a payload-free variant, and two different variants (`p1`, measured). A one-variant enum with the inner `_ => mismatch` arm is accepted with no warning, as the builtin `derive` writes it (`p2`, measured).

**Why one arity.**

1. Yo has no dispatch by arity. `FUNCTION_OVERLOADING_POLICY` filed "different arity: both callable, dispatch by arity" as a bug. A form that takes four operands for one type and five for another is that with the type as the selector. RF-1a's forms each have one count, and E0636 states it.
2. `fold_fields` already set the rule: one spelling for a struct and an enum. The per-type line is then the same text for every type. That is what VERDICTS-99 priced ("a form, a start value, a helper"), what a `duck(T)` function needs today (the form is folded at each instantiation, and a body cannot pick an arity per instantiation), and what RF-2's parked template needs if it is reopened.
3. A struct that becomes an enum keeps a line that compiles and already holds the decision.

**The cost, and why it is accepted.** A struct's line carries an operand that cannot run: `false` for `Eq`, `Ordering.Equal` for `Ord` (`Type.variant_index` on a struct stays E0636, as RF-1a built it). Operands the shape makes dead already exist: the helper of a fold over a struct without fields, and `mismatch` on a one-variant enum under the lane's own rule. Whether an operand is reached depends on the shape in every form. The count of operands does not have to.

**Rejected.**

- *Four for a struct, five for an enum (the lane's R).* Exact about what can run, and an arity error is a clear diagnostic. It loses on the three points above.
- *No operand; the result is `Option(A)`.* A struct would always give `.Some`, and every `Eq` line would unwrap it.
- *No operand; the form calls the helper on the two variant indexes first.* It gives `Eq` and `Ord` for free and one arity. It is the clever one: `usize` must then meet every helper's bound, and E0602 would name a field that is not in the type.
- *No operand; a mismatch panics, and the writer tests the indexes first.* A forgotten test compiles and fails at run time. The operand makes it a compile error.

**Not a goal: short-circuit.** The fold calls the helper for every field. `acc && (x == y)` skips the comparison after the first difference, not the call. The forms have no early exit, and RF-1b adds none.

## 2. `Type.map_fields(x, ctx, helper)`

```yo ignore
// struct: { c := ctx; T(a : helper(c, "a", &x.a), b : helper(c, "b", &x.b)) }
// enum:   { c := ctx; match(x, .Dot => T.Dot, .Seg(p, q) => T.Seg(p : helper(c, "p", p), q : helper(c, "q", q))) }
clone_field :: (fn(generic(F : Type), ctx : unit, name : &str, field : &F, where(F <: Clone)) -> F)(field.clone());
clone : (self -> Type.map_fields(self, (), clone_field))
```

The lane's shape is right: the same type, the same variant, one helper call per field in declaration order. **The addition is `ctx`.** The lane's own argument for `build` applies here unchanged: O1 rules out a capturing closure, so a helper has no other way to receive anything. Without it the form expresses `Clone`, which is already in the `derive` list, and little else. With it the form expresses the class a user actually writes: `substitute(&self, &Subst) -> Self`, `clone_in(&self, alloc) -> Self`, a rewrite pass with a `&mut` folder (rustc's `TypeFoldable`). `fold_fields` does not need one because `acc` carries it (`Hash` threads its `&mut H` through `acc` and checks on the RF-1a binary with a two-binder helper: `p7`, measured).

Hand-lowered, `Clone` with `ctx = ()` and a `Shift` trait with `ctx : &Table` compile and run for a struct and an enum (`p3`, measured).

**No per-field special case.** A reference field is `F = &U` and the helper's bound decides. The builtin `derive(P, Clone)` special-cases reference fields; a form does not. This meets a compiler bug today (F1 below).

## 3. `Type.build(T, ctx, helper)` and `Type.try_build(T, ctx, helper)`

```yo ignore
// Type.build(P, ctx, helper):
{ c := ctx; P(a : helper(generic(A), c, "a"), b : helper(generic(B), c, "b")) }
// Type.try_build(P, ctx, helper), value Result(P, E):
{ c := ctx;
  match(helper(generic(A), c, "a"), .Err(e) => .Err(e), .Ok(a) =>
    match(helper(generic(B), c, "b"), .Err(e) => .Err(e), .Ok(b) => .Ok(P(a : a, b : b)))) }

default_field :: (fn(generic(F : Type), ctx : unit, name : &str, where(F <: Default)) -> F)(F.default());
default : (() -> Type.build(Self, (), default_field))
from_json : (v -> Type.try_build(Self, v, from_json_field))
```

**The context operand** (the lane calls it `src`; it is `ctx` in every form):

- It is evaluated once, before the first helper call, also for a type without fields, and the same value is passed to every call. Fields are built in declaration order.
- Its type is `unit`, a `Copy` type or a reference (`&C`, `&mut C`). Anything else is E0636 ("the context is passed to every helper call: lend it"), whatever the field count, so adding a field never breaks the line.
- A `&mut` context works: a cursor passed to three helper calls through one local compiles and runs (`p5`, measured). A stream decoder needs it, so "a reference or `()`" in the lane's text includes `&mut`.
- No context is `()`. `Type.build(T, helper)` is rejected: RF-J would need closures, and a form with an optional operand has two arities.

**`F` is the helper's first type binder**, and the form passes it: `helper(generic(<field type>), c, "a")`. The constructor alone infers `F` from the field (`p4`, measured), but through `match` or `try` it is E0613 (`p5`, measured), so both forms pass it and the rule is one. Other binders (the context's type) follow and are inferred (`p4b`, measured: `generic(F : Type, C : Type)` called with `generic(i32)`). The field's type is named as the builtin `Default` names it (`Type.get_struct_fields(Self).get(i).field_type`), never by its display.

**`T` is a struct.** An enum is E0636. The builtin agrees: `derive(S, Default)` on an enum is rejected, "an enum has no canonical default variant" (`p9`, measured).

**`try_build`: a second name, and a value.**

- *Not a flag.* A flag operand would change the helper's required type and the form's result type. That is two forms under one name.
- *Not `build` that folds a `Result` when the helper returns one* (O3's second option). The same objection: the form's type would follow the helper's.
- *Not `try(helper(…))` per field.* O3's recommendation lowered it that way, and the lane repeats it. I withdraw that part. A `try` inside the form returns from the function that encloses the form, from an operand position, with no `try` written at the site. The form would be usable only where the enclosing function returns a `Result` whose error converts from `E`. Every `try_*` name in std returns its outcome as a value (`try_send`, `try_recv`, `try_substring`). With `Result(T, E)` the writer decides: return it, `try(Type.try_build(…))` for the `From` conversion (`try` requires `From`, E0935: `p10`, measured), or `.map_err`.
- Both lowerings compile and run hand-written (`p5`, measured). The observable is fixed: the first `.Err` is the result and no later helper is called. The nested `match` is one lowering that gives it; its depth is the field count, as `Ord`'s `cmp` chain is today.
- `E` is read from the helper's result type. A helper whose result is not a `Result` is E0636 at the helper.

## 4. The enum build: `Type.build_variant`, in RF-J

```yo ignore
Type.build_variant(E, index, ctx, helper, otherwise)
// { c := ctx; match(index, usize(0) => E.Dot, usize(1) => E.Seg(p : helper(generic(P), c, "p"), …), _ => otherwise) }
Type.try_build_variant(E, index, ctx, helper, otherwise)   // value Result(E, Err); otherwise : Result(E, Err)
```

- **Its own name.** The lane's `Type.build(E, src, helper, index)` is `build` with an arity that depends on the type. Unlike `fold_fields2`, there is no reading that covers both kinds: an enum needs an input a struct cannot supply. `variant_index` and `variant_name` are already enum-only names.
- **`index`** is a run-time `usize` in declaration order, the numbering of `Type.variant_index`: `Type.variant_index(&Type.build_variant(E, i, …)) == i` (`p6`, measured hand-lowered). The count is `Type.get_enum_variants(E).len()`, which exists.
- **Out of range is `otherwise`, not a panic.** The lane's panic matches indexing, and it is right when the index comes from a lookup that cannot miss. But this form is the only generic way from an integer to a variant, and its second client is a decoder that reads a tag from input. A hidden panic there is a crash on bad input that no compile error asks the writer to consider. With the operand the writer decides at the site: `.Err(BadTag(tag))`, or a written `panic(…)` when it is a bug. It is the same rule as `mismatch`.
- **Not in RF-1b.** None of the seven traits uses it: `Default` is struct-only, and VERDICTS-99 counted the tree's JSON derivations as structs only. Its first client is `FromJson` for an enum, which needs RF-J's encoding decision first. Building it now would be a form with no caller to check it against. This row is the spelling RF-J starts from. If RF-J's client shows `otherwise` is always dead, that is a question for RF-J's own round.

## 5. O1 to O3, settled

| # | Settled as |
| --- | --- |
| **O1** | The helper is a named bounded generic function (built in RF-1a). No inline body |
| **O2** | `fold_fields2` takes the result for two different variants as its fifth operand, `mismatch`, for every type. Building a chosen variant is `Type.build_variant(E, index, ctx, helper, otherwise)`, a separate form with a run-time index in declaration order, built in RF-J |
| **O3** | A separate form, `Type.try_build(T, ctx, helper)`: the helper returns `Result(F, E)` and the form evaluates to `Result(T, E)`. Not lowered to `try` per field, not a flag, not selected by the helper's type |

## 6. RF-1b and later

**RF-1b (v0.2.89):**

1. The four forms of the table, with E0636 for each malformed use (the arity, stated once per form; an operand not lent; two operand types; a helper that is not a named function; `build` on an enum; a context that is neither `Copy` nor a reference; a `try_build` helper that does not return a `Result`), E0634 on a type variable, E0602 at the form naming the field, and E0405 for a `_`-private field (all four read or build every field).
2. **Every operand is checked at every form, whether or not the shape uses it.** A helper the shape never calls is still resolved to a function with the form's parameter count. A `mismatch` on a struct is still an expression of type `A`. RF-1a does not do this (F2).
3. The acceptance test, restated. "The same C modulo names" as the builtin derivation cannot hold: a form calls a helper per field and the builtin inlines `==`. The test is: for `Clone`, `Eq`, `Hash`, `Ord`, `Default` and `Debug` (`Copy` has no body), a written shape-form impl and `derive` give the same observable results over one battery of types (a struct, a struct without fields, an enum with payload-free and payload variants, a one-variant enum, `Wrapper(T)`, a nested type). RF-1's existing gates stay: the form's C equals the hand-lowered impl's, and `yo verify` gives the same per-function outcome for both.
4. `TYPE_REFLECTION.md` in both languages, the pack, and the plan edits below.

**RF-J:** `Type.build_variant`, `Type.try_build_variant`, std's JSON helpers, the enum encoding.

**Not planned, no client:** `try_map_fields` (the name is reserved by the rule "a constructing form's fallible twin is `try_<form>`"); a `&mut` walk (`Zeroize`) and a consuming walk. No spelling is ruled for the last two.

## 7. Findings (measured; for the lane to file)

| # | Finding | Probe | Severity (*judgment*) |
| --- | --- | --- | --- |
| **F1** | A bound admits a type whose instantiation then fails. `dup :: (fn(generic(F : Type), f : &F, where(F <: Clone)) -> F)(f.clone())` called with `F = &i32` passes the `where` and is E0610 in the body, "No method "clone" on &i32". Outside a generic, `rr.clone()` on a `&&i32` is the same E0610. Either `&T` is not `Clone` and the bound is wrong, or it is and the method lookup is. It blocks `map_fields` with a `Clone` helper over a struct that has a `&T` field, which `derive(P, Clone)` accepts. Same on the seed and on develop | `p3e`, `p3f`, `p3b` | S2 |
| **F2** | RF-1a does not check a helper the shape never calls. `Type.fold_fields(&e, i32(7), no_such_function)` on a struct without fields, and on an enum without payloads, is accepted; so is a function of another shape | `p8` | S3 |
| **F3** | Not a bug: a `&mut T` field is E0602 through a `Clone` helper, and `derive(M, Clone)` on the same struct is E0908. Both reject; the form's message is the clearer one | `p3c`, `p3d` | none |

## 8. Probe log

Seed = `yo 0.2.87` installed, its bundled `std`. Dev = the binary of worktree `v88-sicpfix` (`db6e8dbfb`, contains `919076ef3`) with that tree's `std`. All **measured** today.

| Probe | Binary | Question | Result |
| --- | --- | --- | --- |
| `p1-fold2` | seed | `fold_fields2` hand-lowered: `Eq` and `Ord`, struct and enum, lazy `mismatch` | Compiles; prints `ok` |
| `p2-single-variant` | seed | A one-variant enum with the inner `_ => false` arm, written and derived | Accepted, no warning; prints `ok` |
| `p3-map` | seed | `map_fields` hand-lowered with `ctx = ()` (`Clone`) and `ctx : &Table` (`Shift`), struct and enum | Compiles; prints `ok` |
| `p3b`, `p3e`, `p3f` | seed, dev | A `Clone` helper at `F = &i32` | E0610 in the helper's body (F1) |
| `p3c`, `p3d` | seed | A `&mut i32` field: through a `Clone` helper; through `derive` | E0602; E0908 |
| `p4-build` | seed | `build` hand-lowered; `F` only in the helper's result type | Inferred from the field; prints `ok` |
| `p4b-generic-arg` | dev | A helper with binders `(F, C)` called with `generic(i32)` | Accepted. `generic(F := i32)` is a parse error: the argument is positional |
| `p5-try-build` | seed | `try_build` both ways, a `&mut Cursor` context passed to three calls | Without `generic(…)` each is E0613. With it both compile; prints `ok` |
| `p6-build-variant` | seed | `build_variant` hand-lowered, round trip with `variant_index`; index 3 of 3 | Prints `ok`; the written `panic` arm exits 134 |
| `p7-hash-fold` | dev | RF-1a: `Hash` as a fold, helper with binders `(H, F)`, `acc : &mut H` | `yo check` passes |
| `p8-unused-helper` | dev | RF-1a: an unbound helper on a struct without fields | Accepted (F2) |
| `p9-default-enum` | dev | `derive(S, Default)` on an enum | Rejected: "`Default` derives for a struct only" |
| `p10-try-from` | dev | `try` across two error types with no `From` | E0935 |

Not probed: the forms themselves (they are not built), the verifier on the new lowerings, and `Debug` as a fold.

## 9. Edits for the coordinator

- `plans/verdicts/VERDICTS-116-rf1b-shape-forms.md`: this file.
- `plans/backlog/EXTENSIBLE_DERIVE.md`: §3 "Forms" lists the five spellings and drops "names provisional"; §4 row RF-1b takes §6's content and the restated acceptance test; row RF-J adds `Type.build_variant` and `Type.try_build_variant`; §8 O1 to O3 take §5's text.
- `issues/`: F1 and F2, each with its probe as the reproducer and a test.
