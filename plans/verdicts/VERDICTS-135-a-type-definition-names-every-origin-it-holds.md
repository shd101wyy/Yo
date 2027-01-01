# VERDICTS-135 — a type definition names every origin it holds (O2-d); until it does, a wall at the impl (O7-d) (design advisor Fable, 2026-12-23)

> **Amended 2026-12-25** (the design adviser, at the maintainer's word "lets do what Fable would suggest"): O2-e and
> O2-d land in the first release after B4, as two PRs, and hold no release. Three of §6's conditions (P1, P5, P6) are
> right programs that the loan-facts pass accepts and the tree checker refuses, and a fix in the tree checker would be
> thrown away. `H(_)` is also new accepted origin surface, which waits for B3. §6's "v0.2.94" and its freeze no longer
> hold (`AGENTS.never-freeze`). Both diagnostics, for a definition and for a bare constructor, carry a `yo fix` repair,
> or the PR says why not.

Status: **Adopted 2026-12-23 by the coordinator, under the maintainer's standing delegation to Fable.** O7-d (§4) lands in v0.2.93 with this file. O2-d (§3) lands in v0.2.94 on the entry conditions of §6. The rules are in [`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) §2; the registry rows are `REFERENCES_AND_ORIGINS.O7-d` and `REFERENCES_AND_ORIGINS.O2-d`. The issue it answers is `issues/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.md`; the wider fault of §0 and §5 is `issues/fixed/2026-12-23-a-generic-body-may-return-its-parameters-place-as-a-type-variable-whose-argument-elides-its-origin.md`.

**Note, 2026-12-23, on §4 (what can lend).** "Any parameter whose type is or holds a reference" includes a parameter typed by a type variable of the member's own, or by an `Impl(…)`: `make : fn(self : Self, f : Impl(Fn() -> Self)) -> Self` can return what the closure lends. A type variable that the impl's `Self` mentions is not one of these: what it holds, `Self` names. Counted with the built rule (2026-12-23): `std`, `src` and markdown-yo have no refusal, and `tests/` has none
outside this rule's own rows, once the five sites it counts below are respelled. So this reading refuses nothing in them. One of
the five, the `Clone` in `tests/shape-forms.test.yo`, became a free function over the elided form, because the declared
form meets `issues/fixed/2026-12-23-a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.md`.

The ruling follows as delivered, except for two codes: E0953 was taken (`E_NO_WRITTEN_SPEC`), so O2-d's error is E0954 and the bare type constructor's is E0955. The probes it names (`p/a1-repro`, `p2/b1-header-elided`, …) and their scripts are outside the tree; the ones §7 lists are rows in `tests/origins/unsound/` or repros of the two issues.

**Decision.** (c), stated exactly as rule **O2-d** below, lands in **v0.2.94**, on four entry conditions (§6). For
**v0.2.93** the stop-gap is not (a): it is a wall at the impl, rule **O7-d** (§4), which refuses the filed program where
it is written, covers one shape (a) cannot, and costs five test sites by count. (b) is not built as a rule of its own.
The probes also show that the filed S1 is one of five shapes of a wider fault, and that three of the five need no
elided definition at all; they are §0, they are not closed by (a), (b), (c) or the wall, and they need their own S1.

Issue answered: `issues/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.md` (develop
`56fd0be277`). Nothing was built, compiled, run under a sanitizer, filed or edited.

**Binaries, all `yo check` of one small file.** I found no binary of develop's tip; the two lane binaries were only run, read-only, with their own std.

| Name | What it is |
| --- | --- |
| seed | released v0.2.92, with the std of develop `56fd0be277` |
| ao | lane assoc-origin's `yo-out` binary, built 08:04 from PR #2656's branch before its 13:00 merge of develop: O7-c as built. Its own std |
| n2 | lane deref-store-root's draft `bin-n2` (`0e547b0a9f` plus uncommitted step 5; no #2656). Its own std |

Probes, logs and counting scripts are outside the tree; the counts are over develop `56fd0be277`.

## 0. Unsound acceptances met (first)

Every row is accepted (`rc=0`) by `yo check`; each ends by reading through a reference after its referent's scope ended.
"Use after free" is by reading the program, except the filed one, which the lane ran under a sanitizer.

| Probe | Shape | seed | ao | n2 |
| --- | --- | --- | --- | --- |
| `p/a1-repro` | the filed program: `H :: struct(own, r : &i32)`, trait `-> Self`, generic `-> T` | accepts | accepts | accepts |
| `p2/b5-nested-elided` | the same with `r : Option(&i32)` | accepts | accepts | not run |
| `p2/b7-byname-elided` | `H :: struct(own, inner : R)`, `R :: struct(r : &i32)`: no `&` in `H` | accepts | accepts | accepts |
| `p3/g1-alias-field` | `R :: &i32; H :: struct(own, r : R)` | accepts | accepts | not run |
| `p4/e1b-enum-elided-lend` | an enum with an elided payload | accepts | accepts | not run |
| `p2/b1-header-elided` | **no definition elides**: `impl(Pair(Box(i32), &i32), Dupl(…))`, the `&` is in the impl header | accepts | accepts | accepts |
| `p5/f1-fn-slot-hidden`, `f3-closure-slot-hidden` | **no trait**: `apply(t : &T, f : Impl(Fn(x : &T) -> T)) -> T` with a function or a closure that lends `x`, `T := H` | accepts | accepts (f1) | accepts |
| `p5/f2-fn-slot-pair` | **no trait, no elided definition**: the same at `T := Pair(Box(i32), &i32)` | accepts | accepts | accepts |
| `p2/b3-generic-impl`, `b6-generic-free` | **no trait, no slot, no elided definition**: a generic body builds a `T`-typed field from `&t.a.*`, used at `T := &i32` | accepts | accepts | accepts |

The control that names the fault is `p5/b6n-generic-free-named-caller`: `b6` with the caller's local typed
`Pair(Box(i32), &(i32, n))` instead of `Pair(Box(i32), &i32)`. The same generic body is then **E0923** ("the result is
declared `Pair(Box(i32), &i32)`, whose origin does not name `t`"). So:

> **One body, two verdicts, chosen by how a caller spelled a local's type.** When the argument bound to a type variable
> names its origin, the instantiated body is checked exactly. When that origin is un-named (an elided `&` written in a
> body, in an impl header, or hidden in a definition), the instantiated signature's `-> T` is read as an *elided result*
> (O2's union of the parameters) and accepts a borrow of any parameter. The caller reads `-> T` by O-3 either way: it
> holds what `T` holds and nothing of the call. Two readings of one signature.

The filed issue is the instance of this where the un-named origin is a definition's hidden one and the provider is a
trait member. A hidden definition is behind two of the five shapes (a trait member, a function slot); the other three
(an impl header, a slot at `Pair`, a generic body) have none.

Right programs refused, measured, all caused by the hidden origin:

- `p/a6-elided-direct-pos`, `p2/c1-derive-elided-direct`: `keep = h.dupl()` and `keep = h.clone()` (a `derive`) with
  `h` dropped after: **E0911** on seed and ao. The declared twins (`a7`, `c2`) are accepted.
- `p6/g3-store-into-mut-self-param-direct`: `out.r = self.r` with `out : &mut Self`: E0923 (seed, ao); the help
  proposes `H(origin(self#1))`, which cannot be written.
- `p5/s1`, `p5/s2`: `xs.get(0).cloned()` and `xs.pop()` over `ArrayList(S)`, `S :: struct(s : &str)`, kept past `xs`:
  E0911 on seed and ao **today**. The cost the lane assigns to (a) is already paid for methods.

Right programs refused in the *declared* form, which bear on §6: `p6/r3`, `p3/t4` (a `static` field beside a named
origin in one holder: E0923; `t4` on seed and ao, `r3` on seed), `p6/r4` (`s.all.push(&n)` on a field `all : ArrayList(&(i32, p))` of
`Seen(n)`: E0909 on seed, while its elided twin `r5` is accepted), `p4/e1a`, `e2a` (a hand-written enum copy through
`match(self, .Ref(r) => E.Ref(r : r.*))`: E0912 in both spellings, cause not looked into).

## 1. The counts

Method: a counting script over the snapshot. Comments and string literals are blanked; every `struct(`, `enum(`,
`union(`, `newtype(` call is paren-matched and split into fields (an enum's variants into their payload fields); a
field type holds an elided reference when it writes `&` or `&mut` not followed by `(T, origin)`. A `&` inside a
`fn(…)`/`Fn*(…)` type is counted apart (12 definitions, not elided positions). Markdown `yo` blocks of `docs/`, `pack/`
and `README.md` are scanned the same way; string literals in a second pass. It is textual, not the compiler: an origin
that arrives through an alias defined in another file is not seen.

| Area | Definitions scanned | Write an elided `&` | of them nested only (`Option(&T)`, …) | Hold one only by naming another such type | Files |
| --- | --- | --- | --- | --- | --- |
| `src/` | 691 | **0** | 0 | 0 | 0 |
| `std/` | 447 | **4**: `FixedBufferAllocator`, `StackFallbackAllocator`, `TlsfAllocator` (`buf : &mut [u8]`), and `_Link` in `bump.test.yo` (`Option(&Self)`) | 1 | 0 | 4 |
| `docs/` (both languages) | 368 | 2 (one `Token` example, `Option(&Self)`, twice) | 2 | 0 | 2 |
| `pack/`, `README.md` | 5 | 0 | 0 | 0 | 0 |
| `tests/` outside `origins/` | 2,442 | 55 | 10 | 0 | 28 |
| `tests/origins/` | 1,375 | 192 | 41 | 138 (four depth-chain files, mostly) | 179 (173 in `unsound/`, of 1,176 rows; 105 expect an error) |
| string literals (`tests/internal`) | 160 | 2 | 0 | 0 | 1 |

- Of the 253: 245 structs, 8 enums; 199 write the `&` as a field's own type, 61 write one inside a holder (45 times
  `Option`, twice `UnsafeCell(Option(…))`, the rest a second `&`); 10 hold only `&str`; 69 hold a `&mut`.
- **Generic instantiations, separately.** A field typed by a type parameter (`v : T`, later `W(&i32)`) writes nothing
  and is not counted: under the rule it is not an elided position. 42 of the 253 sit inside a type-constructor
  function, and 41 of those already declare an `Origin` parameter and elide a second `&`.
- 343 definitions already spell every origin they hold (25 of them in std, among them every borrowing iterator and
  `HashMapEntry`); 41 definitions use `static`. `src/` writes `&(str, static)` in its two holders.
- Uses: the names of the 253 are mentioned about 1,000 more times in their own files (691 in `unsound/`), in 36
  `impl`/`derive` headers. The three allocators: 72 `.new(` calls and 251 mentions in up to 59 files, docs included.
- Impl headers whose `Self` type writes an elided `&` (`impl(generic(T), &T, …)`): 7 in std (`Eq`, `Ord`, `Hash`,
  `Display`, `Debug` over `&T`; `Option(&A).cloned/copied`), 41 in tests. None in std returns `Self`.
- What the §4 wall refuses (a second script): **5 sites**: `tests/shape-forms.test.yo:614` (a hand-written
  `clone` on `_SRef`) and four `tests/origins/unsound/ref-place-*` rows (`impl(&Foo, …)`, result `W(Self, p)`). Five
  `derive(…, Clone)` on such types are exempt. `src/` and `std/`: none.
- 5 aliases in tests and one helper in std (`_RefTo(A) = &A`) write an elided `&` in a `::` type binding.

What is already written down: `VALUES_AND_OWNERSHIP.md` §4 says "Origins are explicit in signatures and type
declarations and elided only to defaults the checker verifies"; `docs/en-US/OWNERSHIP_AND_BORROWING.md` ("Types that
hold references") and `pack/context.md` teach only the declared form. O2's table (`REFERENCES_AND_ORIGINS.md`) is the
one place that gives an elided field a meaning. No `DECISIONS.tsv` row decides it.

## 2. Why the others lose

- **(a), the call-side wall.** It makes the caller's reading as loose as the callee's check instead of making the
  check exact. Restricted to hidden nominals it closes `a1`, `b5`, `b7`, `g1`, `e1b`, `f1`, `f3` and leaves `b1`, `f2`,
  `b3`, `b6` open. Widened to every un-named origin it would close all of them and would make
  `names.get(i).copied()` hold `names` for every `ArrayList(&str)`: not acceptable. It reports E0911 at an innocent
  caller, and it changes `calls/function.yo` under lane deref-store-root. It is deleted when (c) lands.
- **(b), the body rule.** Its exact form is §5's O3-tv, and it is right. On develop it cannot be built for a hidden
  origin: a read out of `self` and a lend of `self` are both rooted at `self` (the issue's own words), and
  VERDICTS-134 already ruled that naming a variable's origins needs types the compiler does not have yet. With the
  origin *declared* nothing needs building: `a2`, `b2`, `e2b`, `d5` are E0923 at the member and `a3`, `a7`, `b2p`,
  `c2` are accepted, on every binary.
- **(c) alone.** It removes the hidden origin, which is the right end, and it does not close `b1`, `f2`, `b3`, `b6`.
  It is 213 files of migration and cannot land in a day.

## 3. The rule for v0.2.94: O2-d, a type definition names every origin it holds

Text for `REFERENCES_AND_ORIGINS.md` §2 O2. It replaces the table's row "a `&` field of a type definition" and leaves
the row "a nominal type's origin argument" with aliases as its only subject.

> **O2-d.**
>
> 1. **The rule.** In a `struct(…)`, `enum(…)`, `union(…)` or `newtype(…)`, wherever the form is written (module
>    level, a function body, inside a type constructor, inline in a signature), the type of every field, variant
>    payload field and newtype payload names each origin it holds. Every `&` and `&mut` in it, at any depth, is
>    `&(T, o)` or `&mut(T, o)`, where `o` is an `Origin` parameter of the enclosing type-constructor function, a union
>    of them `(p, q)`, or `static`. Otherwise E0954, at the `&`.
> 2. **Nested.** `Option(&T)`, `ArrayList(&str)`, `Tuple(&A, B)`, `Array(&T, 4)`, `[&T]`, `Box(&T)`,
>    `UnsafeCell(Option(&T))`, `*(&T)` and both `&` of `&mut &T` are the rule: the `&` is written in the definition.
>    A field that names another holder passes its origin on: `inner : H(p)`.
> 3. **Generic fields.** A field typed by a type parameter (`v : T`, `Option(T)`, `ArrayList(T)`) is not an elided
>    position. What it holds is what the instantiation's argument holds, and the origin belongs to the position that
>    wrote the argument: `x : W(&i32)` in a signature is O2's fresh origin per `&` written, in a body it is
>    flow-inferred, and in another definition's field it is point 2 (`w : W(&(i32, p))`).
> 4. **Not elided positions, unchanged.** A `&` inside a function type (`fn(x : &T) -> &U`, `Fn`/`FnMut`/`FnOnce`
>    under `Impl`, `Dyn` or `Box`): its origins are per call (O2). `Dyn(Trait)` with no origin: `Dyn(Trait, static)`
>    (O4). A raw pointer holds no origin.
> 5. **`static`.** `&(T, static)` holds no place; a definition whose references are all `static` declares no
>    parameter. `&(str, static)` and `&str` are two instances (the one bit of an origin that is in a type's identity),
>    so a `static` field takes only static values (E0923).
> 6. **Enums.** Every payload field of every variant. The enum has one parameter list, its constructor's.
> 7. **Aliases and type-level helpers are transparent.** `R :: &i32` and `_RefTo(A) = &A` stay legal: an alias is a
>    type value, and the position that uses it decides. In a signature the elided origin inside it is fresh per
>    occurrence of the alias (the old nominal row, now only this). In a definition's field it is E0954, naming the
>    alias.
> 8. **Tuples and records.** A tuple *type* written in a field is point 2. A tuple or record *value* in a body is not
>    a definition; its origins are flow-inferred as today.
> 9. **Compiler-written types.** A closure's capture struct, a generator or coroutine frame, a future and an
>    `Impl(…)` result are not definitions: their origins are their captures', inferred at the literal or spelled in
>    the capture list. Unchanged. No user-written member can be given to one except through a blanket impl, whose
>    body is over a type variable (O3-tv).
> 10. **Consequence.** No nominal type holds an origin its spelling does not show: a type that borrows is a
>     constructor, `H(p)`. In an impl, `Self` is the header's type with the header's origins, so `-> Self` names `p`
>     and nothing of a call; `h.clone()` no longer borrows `h`.

**Function signatures do not change.** A `&` written in a parameter is a fresh origin, an elided origin a result
writes (`-> &T`, `-> Option(&T)`, `-> Pair(Box(i32), &i32)`) is the union of the reference-holding parameters, a `&`
nested in a parameter is fresh per `&` written, a local is flow-inferred. A type variable was never an elided position
(O-3); §5 is about the checker not honouring that. An origin argument of a nominal has no elided spelling today
(`H(_)`); adding one later is additive and is not part of this ruling.

**How the check is built** (read from `src/types/utils.yo`, not built). `nominal_has_hidden_origin` is already the
predicate over an *instance*. It cannot be used as is: a constructor's body is evaluated per instantiation with `T`
already bound, so `Option`'s own definition at `T := &i32` would trip it. The check is on the field's type
*expression*:

1. a `&`/`&mut` node with no origin argument, outside a function type: E0954 at the node;
2. an identifier that is a comptime parameter of an enclosing constructor: accepted;
3. any other identifier bound by `::` to a type: E0954 if its value holds an elided origin (an alias);
4. an application: walk the arguments; if the head is a type-level helper and not a nominal constructor, also
   evaluate it once with `unit` for each `Type` parameter of the definition it mentions, and E0954 if that value
   holds an elided origin.

When no user nominal can have a hidden origin, `nominal_has_hidden_origin`, the hidden branch of
`_rigidify_nominal_args`, the hidden-nominal arm of `_type_origin_excess` (`impl.yo` 6352) and `one_header_origin`'s
`+ 1` are dead and go in the same PR or the next.

**Diagnostics.**

```text
error[E0954]: The field `r` of `H` holds a reference whose origin is not named. A type definition names every
origin it holds, so the type's spelling shows what a value of it borrows.
help: declare an origin parameter and name it:
      `H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(own : Box(i32), r : &(i32, p)));`
      then write `H(p)` where the type is named (`impl(generic(p : Origin), H(p), …)`, `h : &H(p)`) and
      `H(x)(own : …, r : &x)` where a value is built
help: a reference that only ever points at static data is `&(i32, static)` and needs no parameter
```

Through an alias the first line ends "… through the alias `R` (`&i32`)". The help prints the whole definition
rewritten; that is the mechanical part.

A second diagnostic is in scope, because it is the first mistake every writer will make. Today a constructor used
bare is uncoded: `get :: (fn(h : &H) -> i32)` prints "(3) Failed to evaluate type expression: H", and `impl(H, …)`
prints "Last expression in "begin" is not evaluated correctly" at the member (`p6/u1`, `u2`, seed). Both become one
coded error (E0955): "`H` is a type constructor, `fn(p : Origin) -> Type`: write `H(p)`, with `p` declared
by `generic(p : Origin)`, or a reference parameter's name, a local place, or `static`."

**The mechanical rewrite.** No `yo fix`: steps 3 and 4 need the checker's flow sets, the tree has 213 files, and
there is no outside user. If (c) lands after the freeze, ROADMAP's 0.3.x rule is met by the row and by E0954's help.

1. Definition. One parameter `p` for every elided `&` of the definition (as built, a nominal's hidden origin is one
   set, so this is the faithful translation; split into `p, q` by hand where fields must be independent). After the
   type parameters. `&Self` becomes `&(Self, p)` (`p6/r2`, accepted on seed). A field naming a migrated type becomes
   `inner : H(p)` and the outer type gains `p`. A reference that only takes literals becomes `&(T, static)`.
2. Headers. `impl(H, …)` → `impl(generic(p : Origin), H(p), …)`; `derive(H, Clone)` →
   `derive(generic(p : Origin), H(p), Clone)`. `Self` in members is unchanged.
3. Signatures. A parameter mentioning `H` gets its own declared name per occurrence (`h : &H(p)`); two that must
   share write one. A result `-> H` was the union: `-> H(x)` for one reference parameter `x`, `-> H((a, b))` for
   two, `-> H(p)` when it holds what a holder parameter holds.
4. Values. `H(r : &n)` → `H(n)(r : &n)`; `Option(H).None` → `Option(H(n)).None`. The argument is the place lent: a
   local, a parameter's name, an origin in scope, a union, or `static`. `X.new(&mut buf.*)` → `X(buf).new(&mut buf.*)`
   (`p3/t3`, accepted on seed).

**Cost.** §1: zero definitions in `src/`; three allocators in std with 72 constructor calls; one doc example in two
languages plus the docs that build those allocators; 213 files of tests, 179 of them origin rows. Rows whose subject
is the hidden origin itself (`elided-holder-*`, the depth chains) become E0954 rows or their declared twins. It also
buys back `a6`, `c1` and `g3` of §0.

## 4. The rule for v0.2.93: O7-d, a wall at the impl

> **O7-d.** In a written impl of a trait, when the impl's `Self` type holds an origin the header does not name (a
> hidden origin of a definition, reached directly, through a field's type or through an alias; or an elided `&`
> written in the header's `Self` type), a member whose result, as the trait writes it, mentions `Self` at any depth
> (`Self`, `Option(Self)`, `W(Self, p)`) is refused when one of its parameters can lend: any parameter whose type is
> or holds a reference, except a by-value parameter typed exactly `Self`. E0923, at the member.
>
> - An origin inside one of the impl's type parameters is named by the parameter: `impl(generic(T), Option(T),
>   Clone(…))` is not touched at any instantiation. The test is on the header as written.
> - A `derive` and every impl the compiler writes are exempt: their bodies read fields and call the components'
>   members, which this rule and O7-c have checked.
> - Inherent members are not reachable through a bound and keep O2's union (`TlsfAllocator.new(buf) -> Self`).
> - `default() -> Self`, `(+) : fn(lhs : Self, rhs : Self) -> Self` and `dup(self : Self) -> Self` have nothing to
>   lend and are accepted.

Where: `_origin_position_excess` in `src/evaluator/values/impl.yo` returns "no excess" for two elided origins when
`at.wanted_self` (line 6190 on develop). The wall is that acceptance made conditional on the member having no lending
parameter, in a result position. I read that code; I did not check that `_impl_member_header_origin_check` sees a
generic impl's header uninstantiated, which the first bullet needs: one row pins it (`Option(&str).clone()` accepted).

```text
error[E0923]: The trait's `dupl` returns `Self`, and for this impl `Self` is `H`, which holds a reference whose
origin the impl header does not name. A caller that knows only the trait takes the result to borrow nothing of the
call, and this member takes `self : &Self`, which it could lend.
help: name the origin: `H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(own : Box(i32), r : &(i32, p)));`
      and `impl(generic(p : Origin), H(p), Dupl(…))`. `Self` then names `p` and the member is checked against it
help: `derive(H, Clone)` is accepted as it is
```

For a header that elides: "… `Self` is `Pair(Box(i32), &i32)`, whose `&` the header leaves elided", help
`impl(generic(p : Origin), Pair(Box(i32), &(i32, p)), Dupl(…))`.

It closes `a1`, `b5`, `b7`, `g1`, `e1b`, `b1`, and the same family built from a parameter (`impl(H, From(&i32)(from
: (fn(x : &i32) -> Self)(H(r : x))))`, today E0911 at each caller: `p4/d3`, `d6`). It refuses honest hand-written
members too (`a4`, `b1p`): the repair is the spelling (c) requires anyway, so nothing is written twice. A hidden
nominal as an associated type or a trait argument is already E0923 at the impl on ao (`p3/d1`, `d2`: "member `next`'s
result holds the origin `self`", decided from the signature alone, so #2656 already walls those two positions the
same way, and O7-d is that wall for `Self`). The store sibling (`out : &mut Self`) is already walled (`p6/g2`).

It does not close `f1`, `f3` (closed by (c): the declared twin `f4` is E0923), nor `f2`, `b3`, `b6` (§5).

After (c) the wall's first trigger cannot occur. Its second (a header-elided `Self`) stays until O3-tv is built; lifting
a wall accepts more programs and is not a breaking change, so it may outlive the freeze. Elision in an impl header is
not refused in general: 7 std and 41 test impls use it soundly, and the header is read like a signature
(VERDICTS-131 point 3).

## 5. The wider fault: O3-tv, to be filed as its own S1

> **O3-tv.** A position a definition writes as a type variable (`T`, `Self`, `I.Item`, `Option(T)`,
> `Pair(Box(i32), T)`) is never an elided position, for the callee's check and for every caller alike. It holds what
> the variable's instantiation holds, one origin class per variable, the same in every occurrence (O2's own sentence,
> O-3, VERDICTS-37). O2's union applies only to an origin the signature writes and elides.

Today the caller honours it and the instantiated callee does not when the argument's origin is un-named (§0). The fix
is on the callee side, in VERDICTS-134's terms: the *result* is one more sink read from the definition's written type,
and a part written with type variables only accepts what was read at a type-variable part of a parameter, never a
parameter's lent place and never a named origin. For a function or closure filling an `Fn(x : &T) -> T` slot, an
elided result does not fit a slot position written as a type variable (VERDICTS-131 §4's `Fn`-slot paragraph, unbuilt:
`f4p`, an honest function in the declared form, is refused E0923 on seed and n2).

This ruling does not schedule it. File one S1, "a generic body is checked by O2's union when its type argument's
origin is elided, and exactly when it is named", with `b6` and `b6n` as the pair, `b3`, `f2`, and `f1`/`f3` until (c);
owner lane deref-store-root. Park the five as pending rows.

## 6. What lands where

**v0.2.93** (cut in a day):

1. O7-d, with the five test sites respelled in the declared form and the rows of §7.
2. The issue doc stays open, retitled to cover a header-elided `Self`, with the fix recorded as O7-d and the root as
   (c). The O3-tv S1 is filed with its repros.
3. Not (a). If (c) is later ruled out of v0.2.94, (a) restricted to hidden nominals lands in v0.2.94 in its place, for
   `f1` and `f3`.

**v0.2.94**: O2-d, when all four hold:

- **P1.** A `static` field beside a named origin in one holder is accepted (`p6/r3`, `p3/t4`; lane
  `v0293/static-in-holder`). Ten `&str` fields migrate to `&(str, static)` and meet it.
- **P2.** A container-of-references field of a declared holder works as a receiver (`p6/r4`, E0909 on seed; the elided
  twin works, so without this (c) takes a capability away). No elided definition in the tree nests an `ArrayList`,
  so the migration does not meet it; users will.
- **P3.** The bare-constructor diagnostic is coded (§3).
- **P4.** The migration census: every row of the 179 whose verdict changes for a reason other than E0954 is a finding
  and is filed, not re-baselined.
- **P5, P6** (added 2026-12-23 by the coordinator). Two right programs the declared form refuses today are accepted:
  a second assignment of a member's `Self` result
  (`issues/fixed/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.md`), and a returned
  copy of a holder read through a reference
  (`issues/fixed/2026-12-23-a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.md`).

If P1 or P2 is not fixed by the cut, (c) does not land in part. The choice is then the coordinator's: one more
release before the freeze, or v0.3.1 under ROADMAP's 0.3.x rule. My recommendation is not to freeze the surface with
hidden origins in it: after the freeze every program written with an elided field is one more to migrate, and
`h.clone()` borrowing `h` is a behaviour nobody wants to have promised.

## 7. Rows

In `tests/origins/unsound/`, each with its accept twin. The probe named is the program.

**v0.2.93, O7-d.**

| Row | Program | Verdict |
| --- | --- | --- |
| `o7d-self-result-hidden-origin` | `p/a1-repro` | E0923 at the member |
| `o7d-self-result-hidden-nested`, `-by-name`, `-alias`, `-enum` | `p2/b5`, `p2/b7`, `p3/g1`, `p4/e1b` | E0923 |
| `o7d-self-result-header-elided` | `p2/b1` | E0923 |
| `o7d-self-from-parameter` | `p4/d3` (`From(&i32)` building `Self` from `x`) | E0923 at the member (E0911 at the caller today) |
| `o7d-self-result-declared-pos` | `p/a3`, `p/a7`, `p2/b2p` | accepted |
| `o7d-self-result-declared` | `p/a2`, `p2/b2`, `p4/e2b`, `p3/d5` | E0923 (today's message) |
| `o7d-derive-clone-hidden-pos` | `p2/c3` (`derive(H, Clone)` through `T <: Clone`) | accepted |
| `o7d-by-value-self-pos` | `impl(H, Tr(dup : (fn(self : Self) -> Self)(self)))`, and a `default() -> Self` | accepted |
| `o7d-generic-header-pos` | `Option(&str).clone()` and `ArrayList(&str).clone()` through `T <: Clone` | accepted |
| `o7d-inherent-new-pos` | `p3/t1` reduced to its accepted half: `mk(&n)` used while `n` lives; and `TlsfAllocator.new` | accepted |
| pending, the O3-tv S1 | `p2/b3`, `p2/b6` (twin `p5/b6n`, E0923), `p5/f1`, `f2`, `f3` | must reject; accepted today |

**v0.2.94, O2-d.** None of these ran on any binary: no binary has the rule.

```yo ignore
// must reject, E0954
A :: struct(r : &i32);
B :: struct(r : &mut [u8], n : usize);
C :: struct(o : Option(&i32));
D :: struct(xs : ArrayList(&str));
E :: enum(One(r : &i32), Zero);
F :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, r : &i32));       // even when only F(&str) is used
G :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : &(i32, p), b : &i32));
R :: &i32;
H :: struct(r : R);                                                            // names the alias
I :: (fn(comptime(T) : Type) -> comptime(Type))(struct(r : _RefTo(T)));         // the helper writes the `&`
J :: struct(w : W(&i32));                                                      // W(T) = struct(v : T)
K :: struct(t : Tuple(&i32, i32));
L :: newtype(&i32);
M :: struct(next : Option(&Self));
```

```yo ignore
// must accept
A :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(i32, p)));
B :: struct(name : &(str, static));
C :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(i32, p), b : &mut(i32, q)));
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));                 // W(&i32) in a signature and in a body
D :: struct(f : fn(x : &i32) -> &i32, g : Box(Dyn(Fn(x : &i32) -> i32)));      // per-call origins
E :: struct(d : Box(Dyn(Display)));
M :: (fn(comptime(a) : Origin) -> comptime(Type))(struct(next : Option(&(Self, a))));
N :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(name : &(str, static), r : &(i32, p)));   // P1
S :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(all : ArrayList(&(i32, p))));             // P2: s.all.push(&n)
R :: &i32;                                                                      // the alias itself; `f :: (fn(x : R) -> i32)`
```

Plus, as behaviour: `keep = h.clone()` with `h : H(n)` dropped after is accepted (`p2/c2`), a closure literal
capturing `&y` is unchanged, a record literal `.{ r : &x }` and a tuple `(&x, &y)` in a body are unchanged, and a
CLI case for each of E0954 and the bare-constructor error.

## 8. Registry rows

Tab-separated.

```text
REFERENCES_AND_ORIGINS.O7-d	decided	origins,traits	A written trait impl whose `Self` type holds an origin the header does not name (a definition's hidden origin, or an elided `&` in the header's `Self` type) may not implement a member whose result mentions `Self` and one of whose parameters can lend (any reference-holding parameter but a by-value `Self`): E0923 at the member; a `derive`, an inherent member and an origin inside a type parameter are untouched	plans/backlog/REFERENCES_AND_ORIGINS.md §2 O7-d, plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md	E0923, tests/origins/unsound/o7d-self-result-hidden-origin.yo, tests/origins/unsound/o7d-self-result-header-elided.yo
REFERENCES_AND_ORIGINS.O2-d	decided	origins,types	A type definition names every origin it holds: each `&`/`&mut` in a field, payload or newtype type of a `struct`, `enum`, `union` or `newtype`, at any depth and through an alias, is `&(T, o)` with `o` an origin parameter of the definition's constructor, a union of them, or `static` (E0954); a field typed by a type parameter, a `&` inside a function type and `Dyn(Trait)` are not elided positions; signatures, impl headers and bodies elide as before; lands in v0.2.94 on P1 to P4	plans/backlog/REFERENCES_AND_ORIGINS.md §2 O2-d, plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md	E0954, tests/origins/unsound/o2d-*.yo, tests/cli-cases/check-an-elided-origin-in-a-type-definition
```

The O2-d row is added `decided` now, with "none: lands in v0.2.94" as its enforcement until E0954 exists (raising
`plans/DECISIONS.none-baseline` by one), or added with the PR that builds it; the coordinator's choice. O3-tv gets its
row with the PR that fixes its S1.

Also to change when each lands: O2's table and O7-c's last sentence ("Two elided origins inside `Self` itself still
compare equal") in `REFERENCES_AND_ORIGINS.md`; `docs/*/OWNERSHIP_AND_BORROWING.md` (one sentence: an elided `&` in
a definition is E0954; the section already teaches the declared form); `docs/*/EXPLICIT_ALLOCATORS.md` (`Token`, and
the allocators' constructors); `yo explain E0954`; the ROADMAP lines of v0.2.93 and v0.2.94.

## 9. Tested, read, and not verified

**Tested** (`yo check`): every verdict in §0 and §7's v0.2.93 table that names
a probe, on the binaries its row lists; `a2` to `a7`, `b2`, `b2p`, `c1` to `c3`, `d1` to `d6`, `e2b`, `f4`, `f4p`,
`g2`, `g3`, `r2` to `r6`, `s1`, `s2`, `t1` to `t4`, `u1`, `u2` on the seed; a subset on ao and on n2.

**Read, not run:** the O2, O4, O6, O7 texts, VERDICTS-131, VERDICTS-134 as delivered
`impl.yo` 6170 to 6360, `types/utils.yo` 1394 to 1473, `utils.yo` 14935
to 14975, the docs and the pack.

**Not verified:**

- Develop's tip. ao predates #2656's last merge of develop and n2 lacks #2656. The lane must re-run `p/` to `p6/` on a
  build of the tip before trusting §0's columns.
- No sanitizer run. Every "use after free" but the filed one is by reading.
- O7-d and O2-d are not built. The five sites of O7-d and the 213 files of O2-d are textual counts; the real numbers
  come from the lane's run. The script misses an alias imported from another file and reads Markdown only under
  `docs/`, `pack/` and `README.md` (`plans/` and `issues/` are records and are only fmt-checked). The example
  repositories (markdown-yo and the others) were not counted.
- That the impl check sees a generic header uninstantiated (§4), and that the four-step expression check of §3 is
  enough: the helper step is a design, and `_RefTo` is its only instance in the tree.
- (a)'s cost for free generic functions: not measured, since no binary has it. I measured only that methods already
  pay it (`s1`, `s2`).
- The `Fn`-slot channel with a separate result variable (`Fn(x : &T) -> U`): my two probes (`p5/f5`, `f6`) hit
  unrelated surface rules and prove nothing.
- Whether a memoized instantiation checked under an elided argument is reused for a later caller whose argument names
  its origin (an order dependence `b6`/`b6n` suggests): not probed.
- Why `e1a` and `e2a` are E0912, and whether P1 and P2 are already fixed on a lane.
- The Rust comparison (a struct must declare its lifetime; `Self` in an impl carries the header's) is from memory.
