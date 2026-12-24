# References as first-class types with origins: the `Origin` kind, `&(T, p)`, and declared place sets

> **Trued 2026-11-07 (plans audit after VBD):** Status: ACTIVE design of decision 43 (2026-11-07): O1–O10 are authoritative. Landed: N0, N1 (#1641–#1806), N2a/N2b/N2b-r, N2g-0, N3-0, N3-1. Remaining inside VBD: G1 (v0.2.76) and G2 (v0.2.77, landed except the blanket `&T` impls, v0.2.78 per VERDICTS-49), G3 (v0.2.78). **Re-placed 2026-11-13 (VERDICTS-58 decision 9; schedule §5g):** N2c–N2f never landed in v0.2.77 (the container/cell wall, E0909, stands), and N2c–N2f, P4 and P5 are now post-VBD, the first items of `POST_VBD_PLAN.md`'s lane A (v0.2.80–v0.2.81): the audit recommends no new accepted surface before its clusters close, each such surface multiplies their positions, and v0.2.79's evaluator is reserved for the three-tree retype. They are walls, not gaps in the claim. Enforcement completeness and Rust parity live in BORROW_CHECKER_COMPLETENESS.md. Examples spelled `View(T, p)` read as decision 49's `&([T], p)`, and `Dyn` as a cell reads as `Box(Dyn(T, p))`. Move to plans/reference/ once G3 lands.

**New accepted surface waits (2026-12-22, VERDICTS-130):** nothing widens what origins accept until step B3 of
VERDICTS-130 runs: a loan-facts pass, nightly beside the checker, as its second opinion. The rest of N2 (N2c–N2f) waits for
it, with P1b-2, P4 to P7 and the rest of P2 of `BORROW_CHECKER_COMPLETENESS.md`, and Origin projection (GitHub #2404).

**Status: BACKLOG — the design of VALUES_BY_DEFAULT decision 43, amended
2026-10-19 by the maintainer: references become FIRST-CLASS types
parameterized by origins.** (U0 of the v0.2.91 N2 work landed 2026-12-18:
the prelude's `UnsafeCell(T)`, the one interior-mutability primitive —
`REFERENCES_AND_ORIGINS.unsafe-cell` in `plans/DECISIONS.tsv`, §2 O3 step 3;
K1, N2d's cell half, landed in v0.2.91: an origin under an `UnsafeCell` payload
is invariant, not walled (O3 step 3, `REFERENCES_AND_ORIGINS.N2d-cell`), and
std's `Cell(T)` is inline over it; the std census gate landed with lane
`k1-census`, `tests/internal/std-interior-mutability-census.test.yo`
(`issues/fixed/2026-12-18-the-std-interior-mutability-census-gate-is-not-implemented.md`).)
(R0 landed 2026-12-20: a raw-pointer value carries no origin — `*T`/`?*T` is
the unsafe boundary, O4's `extern` row — while a nominal still carries its
type arguments' origins (O6) through `type_arguments`, never through a
pointee walk, so buffer containers over an origin-carrying element and every
cell stay walled (E0909);
`REFERENCES_AND_ORIGINS.raw-pointer-no-origin` in `plans/DECISIONS.tsv`.)
(B1, N2d's `Box` half, landed with v0.2.91: the unique `Box(T)` carries
exactly `T`'s origins, an inline position like a struct field (O4 row 4's
`Box` clause; `b.*` is a field step, O3-3 invariance under `&mut Box`), so
`Box(&(T, p))` is legal wherever `p` is in scope; `Rc`/`Arc` payloads,
`Dyn(Trait)` = `Dyn(Trait, ∅)` at `dyn(Box.new(v))`, spawn, module-level
bindings and `extern` stay no-origin positions (O10), and a `Box` over a
cell or a container that holds a reference stays walled through what it
holds; `REFERENCES_AND_ORIGINS.N2d-box` in `plans/DECISIONS.tsv`.)
(C1, N2c's first collection, landed with v0.2.91: `ArrayList(T)` carries its
element's origins (O6), so `ArrayList(&(T, p))` and
`s.split(",").collect(ArrayList(&str))` are values whose flow set freezes
what their elements point into; the allow-list is the std `ArrayList` shape,
every other buffer container stays walled (E0909) until its own rows land, and
a store outside a spelled union keeps C1's conservative E0909;
`REFERENCES_AND_ORIGINS.N2c-arraylist` in `plans/DECISIONS.tsv`.)
(This file was `NON_ESCAPABLE_TYPES.md` until
2026-10-20; the old name described the second-class design, and
"non-escapable" is now one bound, O10. `git log --follow` carries the
history.) An origin is a named set of places — a new
comptime kind beside `Type`, spelled `p : Origin` in `generic(...)`, and a
trailing argument of the reference types: `&(T, p)`, `&mut(T, p)`. Yo keeps
mutable value semantics for owned values (decision 42's spelling; decisions
18, 24, 25, 28, 33, 35, 37, 38, 47 unchanged) and keeps the freeze model —
`&` means unchanged, `&mut` exclusive — but a reference, and any type
containing one, may now stand anywhere its origins can follow, storage
included. The second-class caste of the 2026-10-10 decision becomes one
structural predicate: **this position accepts no origin parameters** (E0909
restated; the positions are §2 O4's list, the bound behind them O10's
`Escapable`, decided 2026-10-20). This amendment supersedes the
2026-10-13 `depends`-clause and root-joining-tracker design (this file
before the amending PR, in git history); the mapping from every clause form
to an origin spelling is §2 O7, and the reason each half was retired is
§6.

**Audited 2026-10-21** against decisions 18, 28, 38, 43, 44, 46 and 47 and
the N0 model's §7 findings. The corrections are dated in place (O1, O3,
O4, O6, O9, O10, §3.1, §5), each as an audit finding, not a maintainer
decision; the two that change what the checker accepts are O3's reborrow
origin and O4's `Send` rule for references.

**Audited 2026-11-11** against the built checker (develop `64f33c710`) by
the ownership / borrowing / origin audit: about 1,600 adversarial programs
over ten areas, each run through `yo check` and, when accepted, under
AddressSanitizer (`OWNERSHIP_BORROWING_ORIGINS_AUDIT.md`, which carries the
findings, the coverage map and the issue list). The design's rules held up:
no accepted-and-unsafe program needed a rule this document lacks in
substance. Six statements were one sentence short or described something
std does not have, and are corrected in place, each dated 2026-11-11: O2
(a nominal holder named with its origin elided), O3 step 2 (an argument's
value is a loan the call holds), O3-3 (which cells are invariant), the
return rule (owning handles; composite results), O7 (an impl against its
trait, both directions; a closure's by-value entries) and O9 (`RefCell` has
no guards). §7 "Found by the 2026-11-11 audit" lists them with the as-built
gaps; none is a maintainer decision.

The design follows Ante's place-based borrow checker
(<https://antelang.org/blog/safe_cyclic_mutability/>, read 2026-10-19):
places rather than abstract regions, a place parameter on `Rc`, union
places, place paths. §6 records what was adopted and what was rejected,
with reasons. One principle frames the surface language (maintainer,
2026-10-19): **Yo is written by LLMs, so contracts are explicit** — origins
are spelled in signatures and type declarations, and elided only to defaults
the checker still verifies (O2).

## 0. The gap this closes

Before decision 43 only two kinds of value could hold a borrow: a closure's
capture record (decision 35) and a future's capture slots (§3.13). The
consequences are catalogued in
[`RUST_REFERENCE_PATTERNS.md`](../archive/RUST_REFERENCE_PATTERNS.md): no stored or
returned borrowing iterator and no adapter chain over a borrowed container
(§5.1), no entry API (§4.5), no guard values (§3.2), no zero-copy view so
every sub-range is a copy (§2.4, and CODEGEN_PERFORMANCE §0.1's kernel), no
`Cow` (§4.4), no sink held in a struct (§3.5), parsers returning offsets
rather than remainders. The escape hatches — `Rc`/`RefCell`, indices,
closures, re-derivation — stay the right defaults; they are no longer the
whole answer. The origin amendment additionally opens **storage**: a
reference-holding value in a `Box` or a `RefCell` payload, behind an
owning pointer — the shapes the second-class wall (E0909) refused
outright —
become ordinary types whose origin parameters propagate outward to a frame
that owns the places.

## 1. What is reused unchanged

| Rule | Where | Used here as |
| --- | --- | --- |
| local borrows and their live ranges; freeze until last use; re-pointing | decisions 18, 25 | the intraprocedural half of checking (O3); origins replace only the interprocedural bookkeeping |
| transitive freezes; second-class escape positions | decision 38 A | restated as the no-origin positions (O4) |
| argument overlap and shared/exclusive conflict at a call | decision 28, 38 B | origin intersection (O3) |
| projections `-> &T` / `-> &mut T`; a `&mut` projection borrows its base | decision 24 | unchanged; the projection's result carries the base's origin |
| the call-site sigils `&x` / `&mut x` | decision 33 | unchanged; a construction site names its own origin — `&x`'s origin is `x`, self-describing, never spelled |
| capture lists | decision 35 | entries spell origins like fields (O7) |
| `Fn`/`FnMut`/`FnOnce` | decision 37 | unchanged; `Fn(...)` types carry origin parameters |
| the borrowed `for`; the pin on an `Rc`-rooted container | §3.10, decision 39 | unchanged as a rule (a loop, not a value); its lowering moves to `impl(&C, IntoIterator)` at N3 |
| a future may borrow when rooted at the body's `&`/`&mut` parameters | §3.13 A2 | the origin spelling of the same rule (O8); A2's wrapper-id registry is replaced by type-carried origins |
| `Rc` is read-only through the handle; the three doors | decision 46 | unchanged; a `&` borrow through a handle's deref carries the handle's place (O9), a `&mut` through one stays E0919 |
| `mut(G)`/`mut(x)` markers | decision 47 | unchanged; a marker grants writability of a binding, an origin names the places a borrow touches — orthogonal facts |

## 2. The design

### O1. The `Origin` kind and the reference types

`Origin` is a comptime kind beside `Type`: a value of the kind is a **set of
places**. Reference types take it as a trailing argument.

```yo ignore
// a function abstract over an origin:
next :: (fn(generic(T : Type, p : Origin), self : &mut(Cursor(T, p))) -> Option(&(T, p)))(...);
// a type constructor binding one (the comptime fn's parameter list grows by the kind):
Cursor :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(
  struct(xs : &(ArrayList(T), p), i : usize)
));
// unions are spelled as tuples in origin position; q and r are declared first:
longest :: (fn(generic(q : Origin, r : Origin), a : &(ArrayList(u8), q), b : &(ArrayList(u8), r)) -> View(u8, (q, r)))(...);
```

- **An origin value is one of** (each entry carries the MODE of the
  reference that put the place in, VERDICTS-18 §B; the empty origin is
  spelled `static`, decision 49): an origin parameter (`p`, abstract,
  instantiated at each application exactly as a `Type` argument is); **a
  reference-typed parameter's place** — a `&`/`&mut` parameter, whose
  place is the *caller's lent place*, spelled by the parameter's name
  (`self`, `xs`): `iter(self : &Self) -> Cursor(T, self)` names the
  receiver's lent place. A **by-value** parameter of reference-holding
  type contributes only the origin parameters its type carries, never its
  own place (that slot is the callee's frame; E0912's rule); or **a
  declared union** `(p, q)`. Field-path origins
  (`self._buf`) are designed (§7) and phased with the access clause. A
  local's place is an origin **inside bodies only** (flow-inferred, O2);
  it can never appear in a signature (O3's return rule rejects it).
  **Where a parameter's place may stand** (decided 2026-10-29, decision 43
  step 2 consultation Q5): in the RESULT type (and, flow-inferred, in
  bodies), never in another parameter's type — two parameters that must
  share an origin declare one origin parameter, as Rust writes one named
  lifetime. A parameter type naming a parameter is E0922; allowing an
  earlier reference parameter there is an additive extension if a counted
  need appears.
- **An origin parameter is declared before use** (maintainer, 2026-10-20):
  an abstract origin named in a signature must be declared in the
  `generic(...)` clause (`generic(q : Origin, r : Origin)`), exactly as a
  type name must be; a type constructor declares it among its `comptime`
  parameters. An undeclared origin name in a signature is an error naming
  the declaration site. A **reference-typed parameter's own place**
  (`self`, `a`, `b`) needs no declaration — it names a parameter the way
  a field path names a field.
- **The parse.** `&(A, B)` in type position is an origin-qualified reference
  iff `B` resolves to an `Origin`-kinded name. If `B` resolves to a type it
  is error E0922 naming `&Tuple(A, B)` (amended 2026-10-29, decision 43
  step 2 consultation Q3: the first text said "a reference to a tuple,
  exactly as today", but Yo spells a tuple type `Tuple(A, B)`, `(A, B)` in
  type position was never a type, and `&(i32, i32)` failed on the v0.2.72
  seed, so there was no reading to preserve; a misspelled origin that
  happens to name a type must not silently become a tuple reference). An
  origin is not a type, so `&(i32, p)` with `p : Origin` has exactly one
  well-formed parse. The rule is stated in the syntax documentation
  (`docs/*/DESIGN.md`, `docs/*/GRAMMAR.md`) since N1a. (`&mut(A, B)` is the
  same rule.) In value position `&(a, b)` stays the operator-call form of
  `a & b`. If
  parsing the pair ever proves friction in practice, the reserved fallback
  is a named slot (`&(i32, origin : p)`); it is designed, not adopted.
- **The pointee comes first** (`&(i32, p)`, not `&(p, i32)`): every other
  parameterized type takes the payload first and qualifiers after
  (`ArrayList(T, p)`, `Cursor(T, p)`), the origin slot of a reference is
  the same trailing position, and the pointee type keeps its fixed place —
  `&i32` extends to `&(i32, p)` without moving anything. Rust's
  origin-first `&'a T` habit is deliberately not matched; Yo diverges from
  Rust's spellings everywhere else and internal consistency wins.
- **Well-formedness — no self-origin.** A binding's type may not name the
  binding's own place, and a type definition may not name its own fields:
  `xs : ArrayList(&(T, xs))` and `struct(next : &(Node, self.field))` are
  errors. This one rule is what makes self-reference unrepresentable and
  keeps `Pin` out of Yo (O5). It covers flow-inferred sets too (added
  2026-10-21): a place write `a.y = &a.x` would put a place under `a` into
  `a`'s own set and is the same error.
- **A phantom origin parameter is legal.** A type constructor may declare
  `p : Origin` and use it in no field — Rust's `PhantomData<&'a T>` — so
  a `Copy` handle can be tied to an owner it does not point into:
  `Id(T, arena)` is an index that cannot outlive `arena` (the
  generational-arena harvest of `LIFETIME_REPLACEMENT_PATTERNS.md` §8
  becomes a type, 2026-10-20).
- **Origins are comptime values.** `TypeInfo` gains the `Origin` kind
  beside `Reference(T, mutable, origin)`; reflection reads them. Comptime
  algebra over them (an `overlaps` predicate for `where(...)` aliasing
  preconditions) is an open question (§7), not part of the first phases.
- **Codegen erases origins.** A reference is a `const T*` / `T*`; a
  reference-holding struct is a plain C struct of pointers, `RawSlice`'s
  shape; no count traffic, no header, no runtime mark. The only runtime
  borrow state in the language remains `RefCell`'s (§3.10).
- **Origins are erased from every identity but the checker's** (added
  2026-10-20, review of #1483). Two types that differ only in their origin
  arguments are ONE type for specialization (the memo and `type_key` keys
  V4 rebuilt in #1329, the clfid keys of `create_specialization_at_call`),
  for C type identity, for trait coherence (`impl(&(T, p), Tr)` quantifies
  over every origin; an impl may not name a concrete place) and for
  reflection equality (`type_of(&x) == type_of(&y)`); they differ only for
  the borrow checker. Without this rule every `f(&x)` / `f(&y)` pair would
  mint a specialization and `ArrayList(&(T, x))` and `ArrayList(&(T, y))`
  would be two C structs. Rust does the same: monomorphization sees erased
  regions. **So a body is checked with its origin parameters rigid** (added
  2026-10-21): a generic body is checked once per TYPE instantiation, with
  its declared and elided origin parameters abstract in that check — what
  O2 already states for a `Fn` literal's per-call origins, now for every
  body; substitution happens only at call sites (O3 step 1). Checking a
  body against its first caller's ground places, with the memo hiding
  every later caller, would accept whatever holds for that one
  substitution. **A reference receiver's coherence key is the pair (`&` or
  `&mut`, the pointee's key), with the origin erased** (added 2026-11-05,
  VERDICTS-25 Q2 §3; built by N1f-2, #1794). So `impl(C, Tr)`,
  `impl(&C, Tr)` and `impl(&mut C, Tr)` are three keys, and
  `impl(&(C, p), Tr)` is the same key as `impl(&(C, q), Tr)` and
  `impl(&C, Tr)` (E0612 on the second). Rule 3's blanket overlap
  (`TRAIT_COHERENCE.md`) covers reference patterns: both
  `impl(generic(T), &T, Tr)` and the bare-variable blanket
  `impl(generic(T), T, Tr)` overlap `impl(&C, Tr)`, which is E0612 in
  either order.
- **The empty origin.** A borrow that names no place — `str`'s view of
  static bytes (decision 36), a lend of a never-written module-level
  binding (decision 47: an unmarked module-level binding is never
  written after its initializer) — carries the empty set. The set
  algebra needs nothing new for it: `∅ ⊆ p`, so such a reference coerces
  into every origin position that widens — the covariant positions of
  O3-3, not an origin behind a `&mut` — which is Rust's `'static`.
  `&(T, ∅)` is `Escapable` (O10, Rust's `&'static T`) but `Send` only
  when `T <: Sync` (O4, added 2026-10-21).

### O2. Elision: defaults the checker verifies, never inference it trusts

Every origin may be elided; elision is a **default the checker still checks
the body against**, so it changes what is written, never what is proven
(the guarantee that does the work is O3's coercion rule: a body storing
`&(T, q)` into a `&(T, p)`-typed place checks `q ⊆ p`, so an elided
signature that lies fails in the callee, not at a caller far away).

| Position | Elided means |
| --- | --- |
| a reference parameter | a fresh anonymous origin, per occurrence: `f(xs : &ArrayList(T), key : &T)` is `f[p, q](...)`, two unrelated borrows |
| the result's origin | the union of every reference-holding parameter's origin (the conservative R3-era default): `longest(a, b) -> View(u8)` elided borrows both |
| a `&` field of a type definition | a fresh anonymous origin parameter per field: `struct(xs : &ArrayList(T), lo : usize)` binds one; spell them when fields must relate |
| a local binding or container in a body | flow-inferred by the intraprocedural checker; diagnostics print the inferred set. A future value's set includes the locals its body captures (N3-1, VERDICTS-18 §B), which the return rule then rejects |
| a reference nested in a parameter's type (`xs : &ArrayList(&T)`, a by-value `o : Option(&T)`) | a fresh anonymous origin per `&` occurrence, innermost included (Rust: every elided input lifetime is its own parameter; added 2026-11-07, VERDICTS-31). The fresh origins are per `&` token WRITTEN in the signature, rigid in the body of a named function, a closure literal and an `io.async` literal alike; a type parameter's instantiation carries one origin into all its occurrences (O-3, VERDICTS-37) |
| a nominal type's origin argument, the type named in a signature (`h : H`, `dst : &mut Option(H)` for `H :: struct(r : &T)`, whose `&` field is an elided origin parameter) | a fresh anonymous origin per OCCURRENCE of the type name, rigid in the body like the row above (Rust's `H<'_>`; added 2026-11-11, audit A29). The row above counts `&` tokens written in the signature; `H` writes none, and the first text therefore left its hidden parameter unconstrained: `stash(dst : &mut Option(H), h : H)` storing `h` into `dst.*` typed, and the caller's slot outlived what `h` borrowed. Two occurrences are two origins, so that body is now E0923 until the signature spells one shared `p` |
| a `ctl` operation's result | as a `fn`'s: the union of the operation's reference-holding parameters; a handler's `return(e)` is checked against it (O7; added 2026-11-07) |
| a closure literal bound without a slot (`c := … => …`) | its captures' origins (R-CLOSURE-LIT); its result's origin is R-CLOSURE-CALL's elided default: the closure's own place in the call's receiver mode, union the parameters' per-call origins (added 2026-11-07; `BORROW_CHECKER_COMPLETENESS.md` §3) |

- Elision is for simple signatures; the load-bearing ones spell. std's
  `Iterator` trait spells `next`'s origin so every impl is checked against
  the non-lending contract; an elided `next(self : &mut Cursor(T)) ->
  Option(&T)` is the conservative lending reading (the item's origin is
  the union of the ref parameters = the cursor's place), exactly the old
  default.
- **A `Fn(...)` type's elided parameter origins are per-call.**
  `f : Impl(Fn(&(T, q)) -> &(U, q))` with `q` elided is a fresh origin at
  EVERY call of `f`, universally quantified: a closure literal in that slot
  is checked with `q` rigid (abstract), so it may not return a captured
  `&(U, y)` (`y ⊆ q` fails for an abstract `q`), and each call inside the
  callee instantiates `q` with that call's argument. This is what Rust
  spells `for<'a>`; Yo has it, always elided, never spelled (§4's table
  says so).
- **std's `depends(self : ())` obligation disappears.** Distinct elided
  origins never unify: `map.remove(&k)` and `list.binary_search(&probe)`
  keep the key usable after the call with nothing spelled, because the
  key's fresh origin is unrelated to the container's. What `depends`
  existed to narrow is now the default, and spelling is what narrows
  further.

### O3. The checking rules: set algebra over declared places

Checking an origin-parameterized program is four mechanisms, none of them a
region solver:

1. **Application** substitutes origin arguments at every call, exactly as
   `Type` arguments are substituted today (the receiver's type fixes the
   method's origin args; the arguments must match the substituted
   signature).
2. **Conflict is a loan against an access, by origin intersection.** A
   `&mut(T, p)` live (decision 18's live ranges) conflicts with any
   **access** to a place in `p` — a read, write, move, drop, or the taking
   of a new borrow of that place **by name** (E0911); a `&(T, p)` conflicts
   with a write, move, drop or `&mut` borrow by name of one (places are
   paths and "a place in `p`" means prefix overlap with one, decision 18's
   rule, so `&mut x.f` beside a loan over `x.g` stays free; made precise
   2026-10-21); two arguments of one call conflict by decision 28's rule —
   by-name place overlap between a `&mut` or moved argument and any other
   argument — which is this same loan-against-access check applied at the
   call (E0910; §7's N0 finding states it as one rule for V2b and N1),
   never by origin intersection (corrected 2026-10-21: the first text said
   "two `&mut` arguments of one call with intersecting origins are E0910",
   which contradicts the sentence after it — under it `swap(a, b)` on
   `get2_mut`'s pair would be rejected); reads of `p`
   coexist with `&` loans — Ante's use-vs-mention distinction falls out of
   set algebra without an effect system. **The checker never compares two
   reference values to each other** (restated 2026-10-20, review round 2;
   the first text read as "two live `&mut` over one origin conflict", which
   made `iter_mut` items and `get2_mut`'s pair need an exception): holding
   two `&mut(T, p)` is not a conflict, obtaining a second one by an access
   to `p` is. A write through a reference is an access to its referent,
   not to `p`'s other paths. This is Rust's rule exactly, and it carries
   Rust's division of labour: safe code cannot manufacture two overlapping
   `&mut` into one place without an access conflict in its own body, so a
   call that lends `&mut xs` once and returns several `&mut(T, xs)` is
   accepted by construction, and the disjointness of what it returns is the
   **callee's** obligation — a safe callee is checked by this same rule, an
   `AllowUnsafe` std body (`get2_mut`, `split_at_mut`, a `&mut` cursor's
   `next`) carries it as a `requires` or an invariant, as Rust's `unsafe`
   does.
   **An argument's value is a loan the call holds** (added 2026-11-11,
   audit A1/A2; the first text gave decision 18's live ranges to bindings
   and decision 28's rule to arguments spelled `&x`/`&mut x`/`x`, and said
   nothing of a VALUE that carries an origin). Every origin-carrying
   argument value — a by-name lend, a named reference or holder passed
   bare, an `Option(&T)`, the result of a nested call, an inline
   constructor — is live from its evaluation until the call returns, in the
   mode its origin's places were borrowed in. Two consequences, both this
   step's loan-against-access rule and nothing new: (a) an access to a
   place by name inside a LATER argument's expression is checked against
   the loans the earlier argument values hold, so `f(g(&mut x), g(&mut x))`
   and `f(&mut xs, first(&xs))` are E0910; (b) the activation of a `&mut`
   or moved argument (decision 28's two-phase point, after every argument
   is evaluated) is an access checked against every OTHER argument value's
   loans, whichever side it stands on, so `f(&mut xs, h)` and
   `f(h, &mut xs)` with `h` holding `&xs(0)` are E0910. Decision 28's
   two-phase reading (`xs.push(xs.len())`) is untouched: a loan whose last
   use is a later argument has ended at the activation **only if that
   argument's value does not carry the loan's origin** — `xs.len()` is a
   `usize`, `first(&xs)` is a `&(T, xs)`. This is still not a comparison of
   two reference values: `swap(a, b)` over `get2_mut`'s pair makes no
   access by name and stays accepted.
   **A `&mut` argument is an exclusive access whatever the callee does with
   it** (added 2026-11-11, audit A6): the callee's body is never consulted
   to weaken it — a mutation summary may elide a runtime assert or feed
   D3, it may not turn a `&mut` lend into a read. O2's principle (defaults
   the checker verifies, never inference it trusts) applies to modes as it
   does to origins, and a `Dyn`, function-value or `Impl(Fn)` callee has no
   body to consult.
3. **Coercion is subset — in covariant positions only.** `&(T, p)` coerces
   into `&(T, (p, q))` (widening a union) and into a fresh-elided
   parameter's position; so does the OUTER origin of a `&mut(T, p)`, a
   `&`'s pointee, a result and an owned composite's field. **An origin
   reached through a `&mut` pointee, a `RefCell` payload or a `&mut`
   capture is invariant: it unifies exactly and never widens** (added
   2026-10-20, review of #1483 — the first text said "nothing else
   coerces; there is no variance lattice", one rule short). The hole it
   closes:

   ```yo ignore
   store :: (fn(generic(T : Type, r : Origin), dst : &mut(Option(&(T, r))), v : &(T, r)) -> unit)(dst.* = .Some(v));
   x := i32(1);
   mut(slot) := Option(&(i32, x)).Some(&x);
   {
     y := i32(2);
     store(&mut slot, &y);   // r := x from dst, so `&y : &(i32, y)` fails `y ⊆ x`: error.
   }                         // Were `&mut slot` allowed to widen to `&mut(Option(&(i32, (x, y))))`,
   slot                      // r := (x, y) would type and `slot` would hold `&y` past y's drop.
   ```

   A method call is safe by step 1 already (the receiver fixes the origin
   arguments before the other arguments are matched); the rule matters for
   free functions and for any `&mut`-lent argument whose origin a second
   argument would otherwise widen. These two rows are the whole subtyping
   story — no variance lattice beyond them.
   A function type's PARAMETER position (`Impl(Fn(v : &(T, p)))`,
   `Dyn(Fn(...), q)`'s parameters, a `ctl` operation's parameters, a trait
   method's parameters under `Dyn(Trait, p)`) is invariant: it never
   widens. Rust makes it contravariant; invariance is the sound subset of
   that and needs no third rule (added 2026-11-07, VERDICTS-30 D2).
   A type constructor's origin parameter takes its variance from its
   fields (added 2026-10-21): invariant iff some field places it under a
   `&mut` pointee, a `RefCell` payload or a `&mut` capture, covariant
   otherwise — `Cursor(T, p)` over `xs : &mut(ArrayList(T), p)` is
   covariant in `p` (the outer origin of a `&mut`), while
   `Slot(T, p) :: struct(dst : &mut(Option(&(T, p))))` is invariant.
   The rule holds wherever the type stands in a signature (restated
   2026-11-11, audit A24): a by-value `s : Slot(T, p)` argument, a tuple or
   `Option` wrapping a `&mut(Option(&(T, p)))`, and a user generic struct
   instantiated at one are checked exactly as the top-level `&mut`
   parameter of the example is.
   "A `RefCell` payload" stands for every cell a `&` path can write
   through (restated 2026-11-11, audit D6): `RefCell`, `Mutex`, `RwLock`,
   `OnceCell`, the atomics, and whatever std adds. Safe code cannot define
   one — a write through `&self` needs `AllowUnsafe` — so the set is std's,
   and the checker needs one way to recognize its members that a new cell
   cannot forget to opt into. **Decided 2026-12-18 (`unsafe-cell`, U0 of
   the v0.2.91 N2 work):** the prelude's `UnsafeCell(T)` is the one
   interior-mutability primitive, as Rust's. A type is interior-mutable
   iff it holds one in its own storage (a field, a variant payload, a
   tuple or array element, a unique `Box`'s payload), and a write through
   a `&` path that does not pass through one is undefined. An origin under
   an `UnsafeCell` payload is invariant (K1, N2d's cell half,
   `REFERENCES_AND_ORIGINS.N2d-cell`): a `&` lend of a value holding one
   fixes the origin the cell spells exactly at the call (another argument
   outside it is E0923); a holder whose origin is elided takes the flow
   write-back, so the caller's holder holds every place the call's other
   storable arguments carried (a later use after one died is E0911); a
   returned cell must spell the origin it holds (E0923); a `&mut` under a
   cell is a borrow like any other (its wall went with the reborrow rule
   for a store into a parameter's storage,
   `REFERENCES_AND_ORIGINS.param-store-reborrow`); the no-origin positions
   still reject it (E0909). A `&T` of a type holding one inline is
   passed as the caller's address; the cell is not `Sync`
   (`issues/fixed/2026-11-11-how-the-checker-knows-a-type-is-interior-mutable.md`).
4. **Liveness** is decision 18's, unchanged: freezes end at last use,
   re-pointing is decision 25's, moves and drops are accesses.

Around them:

- **The return rule** (R3's successor): an origin in a result type may name
  only origin parameters or reference-typed parameters' places (a by-value
  parameter contributes its type's origin parameters, never its own
  place). A local's place — or a by-value parameter's slot, which is one —
  in a result is a compile error at the `return`, naming the place —
  the caller-side mapping is the substitution of step 1 plus the freeze of
  step 2, so the "re-rooting" A2 could not do for futures becomes ordinary
  type application.
  Two readings the first text left open (made precise 2026-11-11, audit
  A10 and A30). The rule covers EVERY origin in the result type: an
  elided `-> Option(&T)` or `-> H` is the union of the reference-holding
  parameters exactly as `-> &T` is, and `.Some(&s)` over a by-value `s` is
  rejected like `&s`. And a `.*` on an OWNING handle is a field step, not
  a way out of the frame: `&b.*` over a local `b : Box(T)` and `&h.*.x`
  over a by-value `h : Rc(X)` are rooted at `b` and `h` (O9 gives the
  borrow the handle's place as its origin), so both name a local's place
  and are rejected. Only a `.*` on a reference or a raw pointer leaves the
  frame, and then the origin is the reference's. The same reading applies
  wherever a place's root is computed: a lend (`mkv(&long().*.s)` borrows
  the temporary `long()` returns) and a temporary's extent.
- **Place writes.** `v.xs = &y` requires `y`'s origin ⊆ `v`'s declared
  origin set; `v.xs.* = ys` writes through it (an error unless the field
  is `&mut`); `v.xs = ys` with `ys : ArrayList(T)` is a type error (a
  reference is a value; only `.field`/`.method()` auto-deref, decision
  43). No tracker state: the type of `v` is the whole contract.
- **What is read out of a parameter keeps its origin** (2026-12-22,
  `REFERENCES_AND_ORIGINS.param-held-origin`). The references a parameter
  holds point into the caller's places, which the body cannot name; their
  origins are the ones the parameter's declared type spells at the part read
  (rigid where elided, O2). A value made from them carries those origins
  wherever it goes: through a lend (`&b.*.*`), a wrapper (`.Some(b.*)`), a
  field, a payload, an element (`xs(i)`), a call's result, a local, a
  capture. A store, a result and a call compare them as they compare a named
  parameter's own origin (E0923), and nothing is frozen by them. The written
  side is read by its part too: `a.r = v` with `a : &mut S(p, q)` is checked
  against what the field `r` names. **What has no name is not nothing**
  (VERDICTS-134, `VERDICTS-134.unnamed-held-origin`): only the type of this
  instantiation says that a value holds no reference. A part the definition
  writes as a type parameter (`s.v` of `s : &Bx(A)`), and a read the checker
  could not follow, hold an origin without a name. A type parameter bound to
  a `static` reference holds none, in the instance over `static`, which has its
  own body (#2706). Such a value goes where the
  definition writes type parameters only (`-> Option(A)`, `a : &mut A`), or
  beside a value with a name where it writes both (`Option(&(T, p))`), and
  into a local or an elided result; at a spelled origin or `static` it is
  E0923. The other way round, an origin the definition writes
  (`x : Option(&T)`) never flows into a place written with a type parameter
  only. Which type parameter is not compared
  (`issues/2026-12-23-a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call.md`).
  A specialized body is compared under the names its definition writes. A
  written place the checker cannot follow is E0923. A capture-list copy of a
  parameter (`{ b }`, `{ c : b }`) holds what the parameter holds. The caller
  has the other half: two parameters whose definition writes the same type
  parameter, in their types or in a binder's bounds (`I <: Iterator(Item :=
  E)`), may exchange its values, so a `&mut` argument joins what the other one
  holds, for a method as for a free function
  (`issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`).
- **Containers declare their unions** (O6): a push outside the declared set
  is a local error naming both sets; `yo fix` widens the declaration.
- **`mut` markers stay orthogonal** (decision 47): writing through a
  `&mut(T, p)` requires the roots of `p` to be `mut`-marked at their
  bindings; an origin names where a borrow touches, a marker grants that a
  binding is writable.
- **Several `&mut` out of one lend** (step 2's consequence, no longer an
  exception): `get2_mut(&mut xs, i, j)` returns two `&mut(T, xs)` and
  `it.next()` on a `&mut` cursor returns a fresh `&mut(T, xs)` each call
  while earlier items are still held, because neither accesses `xs` by
  name again — `xs` is lent once, exclusively, for as long as any of them
  lives. The disjointness is the callee's: `requires(i != j)` on
  `get2_mut` (the verifier discharges it; the body's safety assert stays
  in every build), a monotone cursor index for `next`. A second
  `get2_mut(&mut xs, …)` while the first pair lives IS an access to `xs`
  and is E0911.
- **Reborrows** (decision 43): a `&mut` passed to a `&mut` slot is
  reborrowed (`&mut r.*`); read through a `&` path a `&mut` component
  yields a `&` reborrow whose origin is the UNION of the component's
  origin and the path's place — for `c : &Holder` over an element
  `&mut(T, xs)`, the reborrow is `&(T, (xs, c))`, Rust's
  `&'b &'a mut T → &'b T` (corrected 2026-10-21: the first text said
  "over the same origin", which named `xs` alone, so a projection
  returning it as `&(T, xs)` ended the caller's freeze of the holder at
  the call, and the holder could be lent `&mut` and written through its
  element while the reborrow lived). The union is what keeps the holder
  frozen while the reborrow lives; the first text asserted that in prose,
  the type now carries it.
  The same holds of a `&mut` read through a `&mut` path, and for a reborrow
  of either mode: `&mut x.*.*` through `x : &mut &mut(T, q)`, `&mut self.m.f`
  through `self : &mut Self`, a list element's `&mut xs(i).*` have `x`,
  `self` and `xs` in their origin (`REFERENCES_AND_ORIGINS.reborrow-outer`,
  2026-12-23). A shared reference on the way ends the walk: it is `Copy`, so
  what it points to is reached without the place that stores it. A holder of
  this body (a by-value `h`, `&mut h.m.f`) is frozen by the reborrow and does
  not bound it, unless its type has a `Drop` that may write through the
  reference.
  A reborrow STORED into a parameter's storage (`a.* = .Some(&mut b.*)`,
  a field store `a.r = …`, a store through a cell's `&` path) lands in the
  caller's storage and is for the origin the holder's type spells (`p`),
  which outlives the call: the parameter it reborrows is exclusive (a
  `&mut` reborrow) or frozen (a `&` one) from the store to the end of the
  body, Rust's "reborrowed for `'p`" (`REFERENCES_AND_ORIGINS.param-store-reborrow`,
  2026-12-21;
  `issues/fixed/2026-12-20-a-mut-reborrow-stored-through-another-mut-parameter-leaves-the-original-usable.md`).
- **Drops that use no root** (R4's `may_dangle` obligation; restated
  transitively 2026-11-07, VERDICTS-30 D1): a drop uses its roots iff the
  dropped type reaches, through fields, payloads, elements and cell
  payloads, a user `Drop` impl on an origin-carrying type
  (`type_reaches_user_drop`, transitive — Rust's dropck with
  `#[may_dangle]` on std's containers plus "the element's drop may use
  `'a`"). Only then is the holder live to its scope-end drop, and a root
  declared after it conflicts at the root's drop (E0911). `ArrayList(&T)`
  frees its buffer and uses no root; `ArrayList(H(p))` with a `Drop` on
  `H` that reads `self.r` uses them all.

### O4. First-classness: where origin-carrying types may stand

| Position | May carry origin parameters |
| --- | --- |
| locals, parameters, results, block and arm results | yes |
| fields of inline composites (named/anonymous structs, enums, tuples, `Array(T, N)`, `Option`, `Result`, any user constructor) | yes — the composite gains the origin parameters of its fields' types |
| buffer containers (`ArrayList`, `HashMap`, …) | yes, over a declared union (O6) |
| cells — `Box`, `RefCell`, `Dyn`, an escaping closure's capture, a spawned value | **`Box`, `RefCell` and `Dyn`: yes** (the pointer points outward; moving the cell moves the pointer, never its target — O5). `Dyn(Trait, p)` admits a payload whose origins are within `p` (Rust's `Box<dyn Trait + 'a>`), and `Dyn(Trait)` written without an origin is `Dyn(Trait, ∅)`, an `Escapable` payload (O10) — decided 2026-10-20, it was "initially no". An escaping closure's capture is the same thing: a closure whose capture list carries origins stands wherever they follow, including in a `Dyn(Fn(...), p)`. **`Rc` and `Arc`: no, pending the follow-up** (O9's second rule: the collector reason is retired by decision 48 W6b, 2026-11-03, and the bound stays until origin propagation through counted cells lands, §6's row). **Spawn: no** (E0909) |
| `Send` values, thread boundaries | no — structurally: a type with origin parameters is not `Send`, and a reference type is `Send` only when its pointee is `Sync` (`&(T, ∅) : Send ⇔ T <: Sync`, Rust's rule; corrected 2026-10-21 — the first text covered only origin PARAMETERS, so `&(Rc(X), ∅)`, a lend of an unmarked global holding an `Rc`, was `Send` and its non-atomic count could race) |
| module-level bindings | no, initially (§7) |
| `extern` signatures | no — FFI takes raw pointers, the existing unsafe boundary |
| self-referential (an origin naming the value's own fields or its own place) | never — the well-formedness rule of O1 |

E0909 is restated: **"this position accepts no origin parameters"** — one
structural check off the type, replacing the per-position enumeration of the
second-class wall; the bound a generic body writes to satisfy it is O10's
`Escapable`. A `Box(&(T, p))` is legal wherever `p` is in scope; a
`RefCell(&(T, p))` legal beside it (the cell's dynamic marks govern the
payload's mutation, the origin governs the borrow — orthogonal); a
`Dyn(Trait, p)` payload may carry them; an `Rc`/`Arc` payload accepts
none yet (O9's second rule; its collector reason is gone since decision
48 W6b, and the bound stays until origin propagation through counted
cells lands, §6's row).

### O5. No self-reference, therefore no `Pin`

Rust needs `Pin` because a value can contain a pointer into itself (an
async generator holding a borrow of its own saved local across an `await`),
so moving the value after construction would dangle the pointer. Yo's
design makes that state **unrepresentable**:

- A **declared** type — a signature, a type definition, a binding's
  spelled type — may only name places that exist **before** the value:
  parameters, enclosing bindings, earlier origins. A type definition cannot
  name its own fields and a binding's type cannot name its own place (O1's
  well-formedness rule). Every reference inside a value points **outward**,
  at a place owned by an enclosing frame. Inside a body, a flow-inferred
  set (O2; computed per expression, `BORROW_CHECKER_COMPLETENESS.md` §3) may come to hold a place declared LATER in the same or an inner
  scope (`out := ArrayList(&i32).new(); x := i32(5); out.push(&x);`); what
  keeps that sound is liveness, not scoping — a drop is an access
  (decision 18) and bindings drop in reverse declaration order, so `x`'s
  scope-end drop while `out` is still used is E0911, and `out`'s own later
  drop is O3's `may_dangle` obligation (made precise 2026-10-20, review of
  #1483; the first text stated the "exists before" rule for every origin,
  which O2 and O3 contradicted).
- Moving a value therefore never dangles anything it contains: the pointers
  aim at other frames' storage. This is the same trade Hylo and Swift make,
  and the same position the second-class design already had — nothing is
  lost relative to the landed baseline, and the escape it names is the
  existing one: a self-referential struct is not writable in safe Yo at all
  (Rust can, with `Pin` and `unsafe`).
- **Async.** §3.13 A2 already restricts what a borrowing future carries
  OUT of its body to borrows rooted at the body's `&`/`&mut` parameters;
  the origin spelling is `Future(T, p)` with `p` those parameters' places.
  The body's **own locals** are a different matter (corrected 2026-10-20,
  review of #1483 — the first text rejected a body-local borrow live at an
  `await`, which is legal today: an `io.async` body that lends `&mut c` of
  its own local `c` to an inner future and awaits it checks, compiles and
  runs under v0.2.66). They live in the state machine, which is HEAP
  storage allocated at `io.async` and never relocated (decision 40's
  invariant; `docs/en-US/ASYNC_AWAIT.md`), so a borrow of one across an
  `await` is an ordinary intraprocedural borrow (decision 18) over a
  stable place; it never reaches the future's type, because `Future(T, p)`
  names only what the body captures from the caller. The machine does
  contain pointers into itself in Rust's sense, and that is harmless for
  the reason decision 40 gives — a cell moves by its handle, never by its
  bytes. No `Pin`, no address-stability reasoning, no projection-safe
  move analysis.
- `Box` gives the stable-address escape hatch FFI-style code needs: the
  payload never moves when the handle does. Holding `&(T, box_place)`
  across a move of the box is rejected anyway (the move is an access,
  decision 18) — no aliasing subtlety reaches the user.

### O6. Containers: declared origin unions

A buffer container instantiated over a type containing a reference carries
the reference's origin parameter as its own — spelled as a declared union
at the instantiation:

```yo ignore
out := ArrayList(&(View(u8), self))(...);       // may ever hold views rooted at self
both := ArrayList(&(T, (x, y)))(...);           // two roots, declared up front
out.push(self.text.view(rng));                  // the view's origin is self ⊆ self: accepted
both.push(&z);                                  // error naming {x, y} and {z}; yo fix widens
```

- **Which set freezes** (made precise 2026-10-20, review of #1483): the
  declared union is the type-level BOUND — every stored origin must be a
  subset of it, and a callee receiving the container through `&mut` with
  the union abstract treats the whole union as frozen in the mode of the
  element reference. The LIVE freeze in a body is the flow-inferred actual
  set (O2): the places that have entered the container, unioned over
  reaching definitions, from the point each enters until the container's
  last use. The declared union itself freezes nothing — otherwise
  `both.push(&mut x)` would conflict with `both`'s own exclusive hold over
  `x` and no `&mut` could ever be pushed. What the caller knows AFTER
  lending the container `&mut` to a callee — its flow set joins the
  solved set, at a spelled position and a flow-inferred one alike, so
  `fill(&mut both, &mut y)` puts `y` into `both`'s live set — is §7's N0
  finding "A local's flow set after a `&mut` lend" (2026-10-21; the
  spelled half built 2026-11-30).
- Growth and reallocation are irrelevant to soundness: the elements are
  pointers and their roots are frozen (`&`) or exclusively borrowed
  (`&mut`) from entry to the container's last use (the elements never move
  within their buffer in a way the references could miss — realloc copies
  pointers, not referents).
- A push outside the declared union is a local, deterministic error — the
  friction of rigidity is accepted deliberately (maintainer, 2026-10-19:
  LLM authorship prefers a declaration to fix over an inference to
  understand), and a `yo fix` widening proposes the widened union.
- Returning the container is the return rule over the union:
  `words(self : &Doc) -> ArrayList(&(View(u8), self))` — every pushed
  view's origin ⊆ `self`, checked in the body, stated in the type.
- In a body, the union may be elided and flow-inferred (O2); the signature
  it must satisfy is still spelled or defaulted.
- Codegen: a buffer of `const T*` / `T*`, no per-element retain/release, no
  element drops.

### O7. What replaces `depends`: the mapping

Every clause form of the superseded design is an origin spelling now.
The clause grammar, its zone after `where`, its `Fn(...)-type` subtyping
order and its callee checks are **not built** — parametricity does their
work (the rows abbreviate the `generic` clause that declares each origin
parameter):

| Superseded clause | Origin spelling |
| --- | --- |
| `depends(view : a)` | `-> View(u8, a)` |
| the default (every ref-holding param) | the elided result origin (O2) |
| `depends(item : self.*)` | `self : &mut(Cursor(T, p)) -> Option(&(T, p))` — the origin `p` the cursor carries |
| a projection into the parameter's own storage (`p`, not `p.*`) | the parameter's place origin: `get(self : &Self, ...) -> Option(&(V, self))` |
| `depends(self : value)` on `push` | `self : &mut(ArrayList(&(T, r))), value : &(T, r)` — one shared variable; the caller's subset coercion is the join |
| `depends(self : ())` on a lookup | nothing — distinct elided origins never unify (O2) |
| `swap(a : &mut T, b : &mut T, depends(a : b.*, b : a.*))` | `swap(a : &mut(&(T, r), p), b : &mut(&(T, r), q))` — both referents typed `&(T, r)`, so exchanging values needs no flow clause: origins travel with values |
| a trait's clause binding every impl | the trait method's signature carries the origin parameters; an impl may instantiate narrower (subset), never wider. The check is on every origin of the RESULT type, a composite's included (`-> Option(&(T, self))` in the trait against an elided `-> Option(&T)` in the impl, whose default is the wider union), and on the PARAMETERS in the opposite direction: an impl may not require two parameters to share an origin the trait keeps apart, nor name a parameter's origin in a position the trait leaves unrelated (O3-3: a parameter position is invariant). Made explicit 2026-11-11, audit A8: `Dyn` and generic callers map from the trait's signature alone, so an impl the trait does not bound is an escape at every such call |

- **O7-b. A bound's elided origin is fresh at each call** (added 2026-12-01,
  GitHub #2215 Finding 1, ruled by the design advisor). In a bound
  `X <: Tr(A…)` (a `where`, an `Impl(…)`, a `Dyn(…)`) an elided origin
  inside a trait argument is fresh at each call of `Tr`'s members, as a
  `Fn(…)` type's is (O2); a spelled one is one origin in scope at the
  bound. O7's impl-vs-trait check runs against the trait as the BOUND
  instantiates it, not only as the impl does. An impl satisfies an elided
  position only if its origin there is free: elided, or an origin
  parameter of the impl that occurs nowhere else in the impl header (not
  in the receiver type, not in another parameter of the member, not in an
  associated type). Otherwise the bound is not satisfied (E0602, "this impl
  ties the argument's origin to `Keep`'s own; the bound asks for any origin
  at each call"): `impl(generic(p : Origin), Keep(p), Tr(&(T, p))(…))`,
  whose member stores its argument in `self`, would otherwise take a
  generic consumer's per-call borrow of a local and keep it. Origins stay
  out of trait identity (O1): such an impl is still usable on a concrete
  receiver (`k.resume(&a)` with `k : Keep(a)`), and one type cannot
  implement both `Tr(&T)` and `Tr(&(T, p))` (E0612). Against a bound that
  spells the origin (`where(C <: Tr(&(T, q)))`) a fixed-origin impl is
  E0602 too, until COROUTINES Q4's model rows land. As built: the check
  pairs each member of the bound's trait with the impl's, position by
  position (`impl_bound_origin_tie`, `src/evaluator/values/impl.yo`); a
  trait argument that occurs at two parameters of one member is two
  positions there, as two elided `&` in a `Fn(…)` are.
- **O7-c. A trait argument and an associated type belong to the impl, not to a call** (added 2026-12-22,
  VERDICTS-131).
  1. **Reading.** An impl member is checked against the trait's member read at the impl: `Self`, the trait's
     type arguments and every associated type of the entry are substituted, in whatever order the entry writes
     them. The two signatures are then compared position by position as O7 says: each origin of the impl's
     result is within the trait's at that position; a parameter position is equal.
  2. **What a substituted position names.** An origin that arrived by that substitution is an origin of the impl
     header: an origin parameter of the impl, the origins inside one of its type parameters, or `static`. It is
     never the place lent to `self` or to another parameter of the member. Only a reference the trait's member
     writes itself (`-> &T`, `-> Option(&(T, self))`) has a per-call origin (O2).
  3. **Elision in an impl header.** The header is read like a signature. `Self` and the trait's arguments are
     its inputs; the associated types are its outputs.
     - An elided reference in a trait argument (`Pull(&i32)`) is a fresh origin parameter of the impl, one per
       `&` written, that occurs nowhere else (O2's rule for a reference nested in a parameter; O7-b's "free"
       origin; Rust's `impl<'a> Pull<&'a i32> for P`). It is rigid while the members are checked.
     - An elided reference in an associated type (`Item : &i32`) names the union of the origins the inputs
       carry (O2's rule for a result). On a type that carries none, that is `static`.
     - An impl the compiler writes (a generator, a coroutine, a closure, a future) is an impl like any other:
       its associated types name the origins the generated type carries.
  4. **What a caller may assume.** Through a bound, a result position typed by a type variable or an associated
     type (`E`, `I.Item`, `Option(E)`, `Self.Item`) holds the origins of what that variable stands for, and
     nothing of the call: not the receiver's place, not another argument's. At a call of a generic function the
     variable's origins are unified from the arguments and from the trait arguments and associated types of the
     impls that satisfy its bounds, exactly where a member uses the variable in a parameter or under a `&mut` or
     a cell (O3-3), by subset where it is used in results only.
  5. **The diagnostic** is E0923 at the member: "the trait's `pull` returns `Option(E)`, and for this impl `E` is
     `&i32`, which names no origin of a call; this member returns a borrow of `self`." Help: name what the result
     borrows from in the header (`impl(generic(p : Origin), W(p), Tr(Item : &(i32, p), …))`), or return a value;
     a member that lends its receiver's own storage needs a trait whose member writes the reference.

  As built (v0.2.93): points 1 to 3 and 5, `_impl_member_header_origin_check`
  (`src/evaluator/values/impl.yo`), beside the older whole-result check. Point 4 is
  the call side, built with O3-tv below (v0.2.94). Under a reference the trait's member writes itself, over a
  receiver that alone carries an origin (`index : fn(self : &Self, i : usize) -> &Self.Output`,
  `Output : Option(&String)`), an elided origin in the member's result is read as the header's: the place
  lent lies in the receiver, so it holds what the receiver's type carries. Below a `&mut` this needs a header
  with at most one origin. Two elided origins inside `Self` itself compare equal; O7-d is the wall for them.
- **O7-d. A `Self` whose origin the header does not name** (added 2026-12-23, VERDICTS-135 §4). In a written impl of a
  trait, when the impl's `Self` type holds an origin the header does not name (a definition's hidden origin, reached
  directly, through a field's type or through an alias; or an elided `&` written in the header's `Self` type), a
  member whose result, as the trait writes it, mentions `Self` at any depth is refused when one of its parameters can
  lend: any parameter whose type is or holds a reference, or is a type variable of the member's own, except a
  by-value parameter typed exactly `Self`. E0923, at the member.
  - An origin inside one of the impl's type parameters is named by the parameter: `impl(generic(T), Option(T),
    Clone(…))` is not touched at any instantiation. The test is on the header as written.
  - A `derive` and every impl the compiler writes are exempt: their bodies read fields and call the components'
    members, which this rule and O7-c have checked.
  - Inherent members are not reachable through a bound and keep O2's union.

  The body check reads an unnamed origin in the result as O2's union of the parameters, and a caller typed by `T`
  reads the same result as holding what `T` holds. As built (v0.2.93): `_impl_self_result_origin_wall`
  (`src/evaluator/values/impl.yo`). It stays for a definition's hidden origin until O2-d removes those. A header that
  elides is covered by O3-tv too; the wall is not lifted there yet.
- **O3-tv. A result written with a type variable** (added 2026-12-24, VERDICTS-135 §5). A position a definition writes
  as a type variable (`T`, `Self`, `I.Item`, `Option(T)`, `Pair(Box(i32), T)`) is never an elided one, for the check of
  the body and for every caller alike. It holds what the variable stands for, whatever type a caller binds it to.
  - **The body.** A result that only type variables let hold an origin takes what was read at a type-variable part of a
    parameter, or a by-value parameter typed by the variable. A place of a parameter in it is E0923:
    `(fn(generic(E : Type), x : &i32, e : Option(E)) -> Option(E))(.Some(x))` at `E := &i32`.
  - **The caller.** The result holds the origins of what the arguments bound the variable to, and nothing of the call:
    `dst.* = v.pop()` with `dst : &mut Option(T)`, `v : &mut ArrayList(T)` holds what the elements hold, not `v`. A
    result that also writes an origin (`-> H(T, self)`) holds both.
  - **Tied variables.** A bound that mentions two variables turns one into the other, so the result holds both:
    `map(self : Option(T), f : Impl(Fn(v : T) -> U)) -> Option(U)` holds what `self` holds.
  - **Function values.** Nothing holds the body of a function or closure value to the variables of its slot, so its
    result, and that of a function that takes one which gives out the result's variable and borrows a parameter
    (`with(self : &Self, f : Impl(Fn(v : &T) -> R)) -> R`), may point into every reference argument, as an elided
    result may. This refuses right programs
    (`issues/2026-12-24-what-a-function-value-gives-out-at-a-type-parameter-counts-as-a-lend-of-every-argument.md`).
  - **What a specialization hides.** The definition is read, not the instance. An origin it writes counts where the
    instance elides it (`wrap(x : &(T, p)) -> W(T, p)` at `T := &Foo` still holds `x`'s place). An `impl`'s member
    whose own result leaves an origin open, because `Self` or an associated type does, is read as its trait writes it:
    `h.clone()` of a struct with a hidden origin and `it.next()` of a generator hold what `Self` and `Self.Item` hold.
    O7-c, O7-d and the `yield` rule have checked those members. A trait with type arguments keeps the member's own type.
  - **An opaque `Impl(...)`** is the callee's choice, not the caller's: one inside the result (`Option(Impl(...))`)
    leaves an origin open, as a bare one does.
  - As built: `_result_type_vars`, `_callable_may_lend_result`, `_callee_result_signature`,
    `generic_result_binder_modes` and `_reject_variable_result_place` (`src/evaluator/utils.yo`).
- **Closures.** A capture-list entry spells origins like a field:
  `{ y : &(T, y), z : &mut(T, z) }` — the closure's type carries them; a
  lent `Impl(Fn(...))` slot's own origin parameters must subsume the
  literal's (the coercion rule, O3-3). A closure's parameters are fresh
  origins like any function's. As built until P4-0 (`BORROW_CHECKER_COMPLETENESS.md` §7, audit C14): a bound capture-list closure holds its captures to the binding's scope end, not to its last use (E0910); the rule above is last use.
  A BY-VALUE entry whose type holds a reference (`{ last : Option(&T).None }`)
  has its origins fixed at the literal, from the initializer (the empty
  origin for `.None`); an `FnMut` body's write to the entry is a store
  through `&mut self` and is checked as one, so the body cannot store a
  per-call parameter or one of its own locals into its state (added
  2026-11-11, audit A35 — the first text spoke of `&`/`&mut` entries only).
  The same slot rule holds for a named function used as a value: passing
  `f` where `Fn(a : &T, b : &T) -> Option(&(T, a))` is expected checks
  `f`'s result origins against the slot's, as a literal's are (audit A48).
- **`Impl(Fn(...))` types carry origin parameters** in their argument and
  result positions; a `Dyn(Fn(...), p)` holds a closure whose captures'
  origins are within `p` (O4).
- **Effect handlers and `Dyn` dispatch:** a `ctl` handler body is a
  regular function: it names no runtime binding of the installing frame
  (the evaluator rejects the capture outright), so it holds no loan on the
  installer's places and cannot alias a place the operation's caller lent
  (stated 2026-11-07, VERDICTS-30). A handler's `return(expr)` resume
  value is checked against the operation's signature — its result origins
  may name the operation's own parameters, never the handler's captures;
  `unwind` at the enclosing function's return. `Dyn(Trait)` dispatch maps
  from the trait method's declared origins; every impl was checked against
  them.

### O8. Async and threads

- A borrowing future carries its origins in its type (`Future(T, p)`,
  `p` the body's `&`/`&mut` parameter places, §3.13 A2 unchanged in
  substance): the wrapper-id registry A2 built is replaced by the type, and
  **forwarding works** — `f(c : &mut C, io)` returning `bump(&mut c, io)`
  is ordinary substitution, closing A2's recorded "forwarding is not
  accepted yet" gap.
- **At an `await`:** a borrow of a body-local place may be live across
  it — the local sits in the heap state machine (O5, decision 40); no new
  rule. Module-level places follow decision 18 rule 3 (no call or `await`
  in the live range), now visible in the type as the named global.
- An origin-carrying type is not `Send` (structural), cannot be spawned,
  cannot be captured by an `io.spawn` body. `Arc` stays origin-free and
  read-only across threads (decision 46, D3).
- **An origin carries no mode** (VERDICTS-18 §B, 2026-11-04). An origin is a
  set of places; the mode of each borrow comes from the reference that put
  the place into it: a named `&`/`&mut` parameter's declared mode, a
  capture-list entry's `&`/`&mut`, or, for an abstract `p : Origin`, the
  caller's substituted entry. A place cannot enter one origin in two modes
  (E0910). Rejected: a pair of sets (it doubles the kind and breaks O3's
  subset lattice) and `mut(p)` (decision 42's deleted mode-word spelling).
- **`Future(T, p)` and `Future(T, E, p)`.** The origin is the trailing
  argument, recognized by kind, as in `&(T, p)`, `Cursor(T, p)` and
  `Dyn(Trait, p)`: `Future(T)`, `Future(T, p)`, `Future(T, E)` and
  `Future(T, E, p)` are all legal, and there is no `EmptyEffs` type.
- **As built (N3-1, 2026-11-05).** An `io.async` future's type carries the
  set of every place its body borrows, the enclosing function's parameters
  and its locals alike (O2's flow-inferred set for a value). A borrowing
  future is an origin-carrying value: a `:=` binding of one freezes those
  places, each in the mode it was lent in, until the future's last use
  (E0911 on a conflicting access, `async-cold-start-write`; awaiting first is
  accepted, `async-cold-start-await-first`), and the return rule rejects a
  local in it (E0912, `async-forward-local`). A call's result future names the
  callee's parameters, and the binding freeze and the return rule map them to
  the arguments that call lent, so forwarding is ordinary substitution
  (`async-forward-param`). The mapping covers every origin the result
  future names, not only the lent arguments (made precise 2026-11-11, audit
  A49 and A51): an origin parameter substituted through a BY-VALUE
  origin-carrying argument (`mk(H(x)(r : &x), io)` for `h : H(p)`) freezes
  `x` like any call result's origin, and a `{ s }` capture of a reference
  parameter contributes the parameter's origin, so the returned future is
  accepted and the caller's argument stays frozen (E0911 at its write) —
  for a future this is forwarding, where the same capture in a closure
  returned as `Dyn(Fn(...))` is E0909. A bound future handed by value to a call that
  makes a future (a combinator operand, `select(f, g, io)`) carries the places
  it froze into that call's future, so they stay frozen past the operand's own
  last use. The future half of A2's wrapper-id registry and
  its checked-call set are deleted; the closure half stays (VERDICTS-14 Q3).
  A parameter-level origin over-freezes a field capture, which is sound (O3's
  accepted over-freeze).

### O9. `Rc`/`Arc`: read-only, borrowable through the handle, never carrying origins inside

Decision 46 is the rule and the amendment leaves it intact (maintainer,
2026-10-20: Rust's split makes sense — the runtime exclusivity check
happens on `RefCell` only, and `Rc` stays read-only like Rust's). Two
consequences, one relaxed on 2026-10-20 (review round 2) to Rust's rule:

- **A `&` borrow through a read-only handle's deref has the handle's
  place as its origin** — `&h.*.x : &(X, h)`, `View(T)(xs : &h.*.items)`
  and `out.push(&h.*.x)` are legal, and `h` is frozen (not dropped,
  moved or reassigned) while the borrow lives. This is Rust's
  `let r = &*rc;`, and it is sound for the same reasons: the payload is
  never written through a handle (decision 46; a `&mut` lend through an
  `Rc`/`Arc` deref stays E0919), `Rc.get_mut`/`make_mut` take
  `h : &mut Rc(T)` and so conflict with the freeze, the frozen handle
  cannot be dropped, moved or reassigned, so its strong count is never
  decremented while the borrow lives — the payload is therefore never
  freed: not by `h`, and not by a collection some OTHER handle's drop
  triggers (`h2 := h; r := &h.*.x; drop(h2)` is legal), because the frozen
  `h` keeps the count above zero and nothing else frees a cell (decision
  48 W6b deleted the cycle collector, 2026-11-03) — and heap storage
  never relocates (decision 40). The
  first text kept R5's "no origin crosses an `Rc`/`Arc` deref; hold the
  handle and re-derive at each use", whose reason — a plain `Rc` holds no
  marks for a borrow to take — was the pre-decision-46 model, and the
  §3.13 A2 predicate `handle_payload_is_read_only` already made exactly
  this move for borrowing futures (#1421). The borrowed `for` over an
  `Rc`-rooted container keeps its pin until decision 39 is revisited on
  the same ground. A capture-list entry follows the same rule (added
  2026-10-21): `{ x : &h.*.x }` is a `&(X, h)` capture with `h` frozen
  while the closure lives, so decision 38 D's "closure borrow captures
  keep the rule whole" narrows with the predicate at N1 exactly as A2's
  future captures did at #1421.
- **`Rc(T)` and `Arc(T)` payloads accept no origin parameters — for now**
  (`where(T <: Escapable)`, O10). The reason was the cycle collector, not
  the borrow model: a leaked cycle in Rust never runs `Drop`, while Yo's
  collector ran the payloads' drops at an unbounded later time, after the
  places an inner reference names may have died. **Amended 2026-11-03
  (decision 48 W6b; VERDICTS-16 Q2) to Rust's rule — the reason is
  retired, the bound is kept:** the collector is deleted, so a counted
  cell's payload drops at its last strong handle, a deterministic point,
  or never (a leaked cycle, whose `Drop` never runs — Rust's `Rc<&'a T>`
  argument). The target is Rust's: an `Rc`/`Arc` payload may carry
  origins, and the cell then carries them as `Box` does (O4's cell row;
  an origin-carrying `Rc` is neither `Escapable` nor `Send`, and the
  deref carries flowability and E0911 through `h.*`). The bound stays
  enforced until origin propagation through counted cells lands (§6's
  row, post-campaign and unscheduled): lifting it is new type-system
  surface, not a deletion. A plain `Rc` carries no borrow marks
  (decision 41) and costs what Rust's `Rc<T>` costs (CP2d).
- **Shared mutation keeps the three doors**: `RefCell(T)` in the payload's
  type — the one spelling of the dynamic exclusivity check, unchanged —
  `Rc.get_mut` (`.None` unless the count is 1) and `Rc.make_mut`
  (clone-on-write). A `RefCell` payload may itself hold a reference
  (`RefCell(&(T, p))`, O4): the marks govern the payload's mutation, the
  origin governs the borrow — orthogonal. A borrow INTO a `RefCell`'s
  payload is scoped by a callback: std's `RefCell` has `with`, `with_mut`,
  `replace`, `replace_with`, `take` and `into_inner`, and the callback's
  parameter carries a per-call origin (O2), so nothing borrowed from the
  payload leaves the call (corrected 2026-11-11, audit D9: the first text
  said the borrow "goes through its guard and carries the guard's place",
  describing a `borrow()`/`borrow_mut()` API std does not have). A guard
  API would rest on the reborrow rule of O3 — a `&` read through the
  guard's `&mut` field carries the UNION of the field's origin and the
  guard's place — which the built checker applies to a holder's `&mut`
  field since #1906 (audit A31, both forms fixed).
- **Mutable cycles** stay `Rc(RefCell(Node))` with the runtime check, as
  in Rust and as today; an immutable cycle of plain `Rc` handles leaks
  unless a `Weak` breaks it (decision 48 W6b deleted the collector). The `Rc(T, p)` extension that would have made cycles
  writable without runtime checks was considered and rejected — §6's row
  records why.

### O10. `Escapable`: the no-origin positions as a bound

Decided 2026-10-20 (the maintainer delegated the point raised by the
review of #1483; the alternatives are in §6).

- **`Escapable` is a prelude marker trait, structurally derived like
  `Send`** (§3.8): a type holds it iff it carries no origin parameters.
  `&(T, p)`, any type containing one, a borrowing closure and a borrowing
  future are not `Escapable`; `Send` implies `Escapable`. `TypeInfo`
  answers it from the origin list; no impl is ever written by hand.
- **O4's no-origin positions are where the language requires it.** The
  payload parameter of `Rc` and `Arc` (kept until origin propagation
  through counted cells, O9), `io.spawn`'s task, an `extern`
  signature and a module-level binding carry `where(T <: Escapable)`;
  `Dyn(Trait, p)` bounds its payload's origins by `p` instead, and
  `Dyn(Trait)` is `Dyn(Trait, ∅)`, whose bound is the same `Escapable`
  (O4; made consistent 2026-10-21); E0909's message is "this position requires an
  `Escapable` type; `X` carries origin `p`".
- **No implicit bound.** A `generic(T : Type)` parameter admits
  origin-carrying arguments by default, exactly as it admits non-`Send`
  ones: the restrictive contract is the one spelled, and the permissive
  default costs nothing because every other position propagates origins
  structurally (O4). Yo checks a generic body per TYPE instantiation (the
  evaluator defers a `generic(...)` body to call time; origin parameters
  stay rigid in that check, O1), so the bound is
  what makes the error local: with `where(T <: Escapable)` on `f`, a
  caller's `f(&x)` fails at that call against `f`'s signature; without
  it, the specialization fails inside `f`'s body at the `Rc(T)` with the
  instantiation trace — the same shape as any missing trait bound in Yo
  today — and `yo fix` proposes the bound. `Rc`, `Arc`, `Dyn` and
  `io.spawn` carry it themselves, so `Rc(&(X, x))` always fails at the
  user's call naming `Rc`'s bound (corrected 2026-10-20: the first text
  said "at the declaration", which is Rust's abstract check, not Yo's).
- **Rust has this bound: it is `T : 'static`** — "`T` holds no reference
  shorter than the program", required by `thread::spawn`, implied by
  `Box<dyn Trait>` (`+ 'static` by default). Swift spells it `Escapable`.
  Yo needs it for the same positions and the same reason, and names the
  property rather than the lifetime.
- **Why not Swift's split** (implicit `Escapable`, `~Escapable` opt-in):
  Swift's default exists for source compatibility of pre-existing
  generics, which Yo has none of; a suppressed conformance is a negative
  bound Yo has no precedent for; and counted over std, the positive bound
  is written at a handful of cell constructors, spawn and the globals,
  where the opt-in would be written on every container, view and
  adapter. Rust's `T : 'static` is the same shape and reads the same way.

## 3. What it unlocks, mapped to the catalog

(The signatures abbreviate the `generic(...)` clause that declares each
origin parameter, as O7's table does.)

| Catalog gap | Now | Rust / Swift equivalent |
| --- | --- | --- |
| §2.4 sub-range arguments, `RUST_ADOPTION_CANDIDATES.md` L1 | `View(T, p)`: `&(xs, p)` + range, zero-copy, `len` + `Index` projections, a `for` source | `&[T]`, Swift `Span` |
| §2.2 `fn words(&self) -> Vec<&str>` | `words(self : &Doc) -> ArrayList(&(View(u8), self))` | `Vec<&'a str>` |
| §5.1 borrowing iterators, adapter chains | `iter(self : &Self) -> Cursor(T, self)` with `next(self : &mut(Cursor(T, p))) -> Option(&(T, p))`; adapters as inline structs holding the cursor | `impl Iterator<Item = &'a T> + 'a` |
| §4.5 the entry API | `entry(self : &mut(Self, p), k) -> Entry(K, V, p)`; `or_insert(self, v) -> &mut(V, p)` | `Entry<'a, K, V>` |
| §3.2 guards | `lock(self : &mut(Self, p)) -> LockGuard(T, p)` with `Drop` unlocking | `MutexGuard<'a, T>` |
| §3.5 sinks | `Serializer(out : &mut(StringBuilder, p), depth : usize)` | `Serializer<'a, W>` |
| §4.4 `Cow` | `StrArg :: enum(Borrowed(s : &(String, p)), Owned(s : String))` | `Cow<'a, str>` |
| §2.4 parser remainders | `parse_int(input : View(u8, p)) -> Result(((View(u8, p), T)), ParseError)` | nom's `IResult<&str, T>` |
| §3.4 two-phase loans | `begin(self : &mut(Self, p)) -> Txn(S, p)` | `Loan<'a>` |
| **storage behind owning pointers and dynamic cells** | `Box(View(T, p))`, `RefCell(&(T, p))` — the old E0909 wall | `Box<&'a T>` |
| §5.2 collecting `iter_mut` items, `split_at_mut` | `ArrayList(&mut(T, xs))` filled from a `&mut` cursor; `split_at_mut(&mut xs, mid) -> (View(T, xs), View(T, xs))`, two by-value mutable views each holding `&mut(…, xs)` (not `&mut(View(T), xs)`, a reference to a view nobody owns; corrected 2026-10-21; O3 step 2) | `Vec<&mut T>`, `split_at_mut` |
| §7.2 / §8 `Box<dyn Fn(&Event) + 'a>`, `Box<dyn Iterator<Item = &T> + 'a>` | `Dyn(Fn(Event), p)`, `Dyn(Iterator(Item := &(T, p)), p)` (O4) | `dyn Trait + 'a` |
| §4.1 / §5.1 a view or cursor into an `Rc`-held value | `&h.*.items : &(ArrayList(T), h)`, `h.*.items.iter()` with the handle's place as origin (O9) | `let r = &*rc;` |
| §4.6 a typed handle tied to its owner | `Id(T, arena)` by a phantom origin parameter (O1) | `PhantomData<&'a T>` |

Not unlocked, on purpose: a reference across threads, a reference in an
`extern` signature, a reference inside an `Rc`/`Arc` cell (O9), a
self-referential value (O5), mutable cycles without a runtime check
(`Rc(RefCell(Node))`, as Rust). They keep their catalog
answers (`RUST_REFERENCE_PATTERNS.md` §14, rewritten 2026-10-20 with
§3.1's verdicts).

### 3.1 Against Rust: what each expresses that the other does not

Audited 2026-10-20 (the maintainer's question "is there anything Rust can
express but Yo cannot, and can we fill the gap?"). The frame: Rust's
lifetime is an abstract region solved by constraints, Yo's origin is a
ground set of caller places substituted at the call; every Rust check has
a Yo mechanism — NLL liveness is decision 18, two-phase borrows decision
28, reborrows decision 43, `T : 'static` is `Escapable` (O10), variance
is O3-3's one invariance rule, `for<'a>` is O2's per-call origin, `'a: 'b`
is subset coercion into a union, `'static` is the empty origin.

| Rust can write | Yo | Verdict |
| --- | --- | --- |
| `Vec<&mut T>` out of `iter_mut`, `split_at_mut` | `ArrayList(&mut(T, xs))`, two `&mut(View(T), xs)` | **filled 2026-10-20** — O3 step 2 compares loans to accesses, never two reference values (the first text did) |
| `let r = &*rc;` held across calls | `&(X, h)` with the handle's place as origin | **filled 2026-10-20** — O9, sound under decision 46 |
| `Box<dyn Trait + 'a>`, `Box<dyn Fn(&E) + 'a>` | `Dyn(Trait, p)` | **filled 2026-10-20** — O4; `Dyn(Trait)` is `Dyn(Trait, ∅)` |
| `PhantomData<&'a T>` | a phantom origin parameter | **filled 2026-10-20** — O1 |
| `let r = &make();` (temporary lifetime extension to the block) | rejected today ("a root that is a temporary") | **fills at decision 18's phase** — §7: the temporary is bound to a hidden local of the enclosing block, Rust's rule |
| `Rc<&'a T>` | `Rc(T)` requires `T <: Escapable` | **closed pending the follow-up, reason retired by W6b** — amended 2026-11-03: the reason it stayed closed, the cycle collector running drops at an unbounded later time (O9), went with decision 48 W6b; the fill is origin propagation through counted cells (§6's row), the cell carrying its payload's origins as `Box` does **Scheduled 2026-11-07:** v0.2.78 (`BORROW_CHECKER_COMPLETENESS.md` §7 P5); **re-placed 2026-11-13: post-VBD** (VERDICTS-58 decision 9: P5 needs N2d, which did not land). |
| `thread::scope`, rayon over a local `Vec` | none: a borrow is never `Send` | **parked on decision 43's trigger 2** — the fill is a scoped spawn whose join is structural, with origins ⊆ the scope's lent places and `Sync` for `&`; a parallelism-runtime design, not a borrow-model one **Designed 2026-11-07:** `BORROW_CHECKER_COMPLETENESS.md` §7 P6, v0.2.79, approved 2026-11-07; **re-placed 2026-11-13: post-VBD, behind A41/A42** (VERDICTS-58 decision 10: it needs a Generation A in v0.2.78 that nobody scheduled, and it widens thread surface over a reach walk known to be unsound). |
| `type Item<'a>` (GATs) for lending iterators | not needed for an inherent `next`, or a trait whose `next` signature spells the origin: the elided `next(self : &mut Self) -> Option(&T)` IS the lending reading (O2) | **not a gap for inherent cursors**; a lending `next` dispatched through `Iterator`'s fixed `Self.Item` still needs §7's associated type constructor over `Origin` (narrowed 2026-10-21) **Designed 2026-11-07:** a trait member of kind `fn(Origin) -> Type`, `BORROW_CHECKER_COMPLETENESS.md` §7 P7, v0.2.78. |
| self-referential values via `Pin` + `unsafe` | unrepresentable in safe code (O5); `AllowUnsafe` raw pointers otherwise | **not a gap in safe code** — Rust's safe subset cannot either |
| `static mut` | `mut(G)`, a safe lend with decision 18 rule 3 (no call or `await` in the live range) | **Yo is safe where Rust is `unsafe`** — every access to a `static mut` is unsafe in Rust; the trade is the live-range restriction |
| `let r = if c { &x } else { &y };` | `&x` is not an expression of its own | **scheduled 2026-11-07:** `&x` as an expression, `BORROW_CHECKER_COMPLETENESS.md` §7 P2, v0.2.77; **re-placed 2026-11-13:** merges with negative rows for a holder over an inner local at a block tail and an arm tail, first merge of v0.2.78 if it misses the v0.2.77 cut (VERDICTS-58 decision 12) |
| `r = &y` for any `y` | re-point only to places reached from `cur` (decision 25) | **scheduled 2026-11-07:** decision 25 widened, P1, v0.2.77; **re-placed 2026-11-13:** v0.2.78 behind audit cluster 4 (the flow join), in the `flow` lane (VERDICTS-58 decisions 12, 20) |
| `&&T`, `swap(&mut a, &mut b)` on references | `&r` on a reference binding is rejected (E0926 kind 2) | **scheduled 2026-11-07:** P3, v0.2.77, without deref coercion (approved 2026-11-07) |
| `v.push(r.len())` with a named `r := &v` | E0911 | **scheduled 2026-11-07:** two-phase for loans, P9, v0.2.77 |
| closures returned or stored with borrows | second-class (decision 38 A) | **scheduled 2026-11-07:** P4, v0.2.77, with N2d/N2e; **re-placed 2026-11-13: post-VBD** (VERDICTS-58 decision 9, with N2c–N2f and P5; the closure wall stands until then) |

| Yo can write | Rust |
| --- | --- |
| a lending iterator with no GAT: `next(self : &mut Self) -> Option(&(T, self))` by elision (inherent, or a trait spelling it; the `Iterator`-dispatched form is §7) | needs `type Item<'a>` |
| a borrow of an async body's own local across an `await`, with no `Pin` (O5) | `Pin` + the self-referential generator |
| field-path origins in a signature, once §7 lands them (`-> &mut(V, self._buf)`) | view types, an RFC |
| a projection (`-> &T` whose body yields a place, decision 24) checked without a region | the same thing spelled through lifetimes |
| a declared union read off the type (`ArrayList(&(T, (x, y)))`) with a local, deterministic error on a push outside it | region inference, an error wherever the regions meet |

After the fills, safe Rust and safe Yo express the same borrowing patterns
except lending stack data across threads, and Yo adds lending iteration
and (later) field paths for free.

## 4. What it costs — and why the checker is not Rust's

The maintainer's question on adoption (2026-10-19) was whether this makes
Yo's borrow checker as hard to implement as Rust's. It does not; the
difficulty moves into places Yo already has machinery:

| Rust's cost | Yo's corresponding mechanism |
| --- | --- |
| region-variable solving (NLL constraints, the Polonius class of accept problems) | no INTERPROCEDURAL solving and no outlives lattice: at a call an origin is a ground set of places after substitution, and conflict is lookup. Per body, a flow-inferred set is an inference variable unified at a `&mut` lend (§7), joined at control-flow merges and iterated to a fixpoint over loops — the NLL-sized half, which Yo has as Rust does. The simplification against Rust is one lattice level (outlives becomes subset into a union) and the naming (a parameter's place instead of a region variable), not the per-body analysis. Enforcement is one point: `BORROW_CHECKER_COMPLETENESS.md` §3 (corrected 2026-11-07, VERDICTS-30/31; the first text said "none") |
| variance and the subtyping lattice | two rules: subset coercion in covariant positions; exact unification through a `&mut` pointee, a `RefCell` payload or a `&mut` capture (O3-3) |
| higher-ranked trait bounds (`for<'a>`) | present but never spelled — a `Fn(...)` type's elided parameter origin is universally quantified per call (O2), which is what `for<'a>` writes; a named origin parameter is an ordinary generic parameter instantiated at application like `T` |
| lifetime elision interacting with closures and traits | four stated defaults (O2), each checked against the body |

What actually remains to build:

- **Evaluator / checker.** The `TypeValue.Reference(T, mutable, origin)`
  variant and the `Origin` kind through the evaluator, specializer,
  verifier encoding and codegen — still the largest refactor in the plan,
  and unchanged in size by this amendment (it was step 1 before, it is
  step 1 now). The checking itself is application + set intersection +
  liveness; the per-value root-joining tracker of the superseded R7 — the
  one genuinely new analysis that design needed — is **deleted**, replaced
  by declared unions read off types.
- **Parser.** The `&(T, p)` pair with its kind-directed disambiguation;
  `generic(p : Origin)`; `Fn(...)` types with origin parameters. The
  `depends` zone is never built — a net deletion relative to the
  superseded design.
- **Diagnostics.** Every origin error names the two sets and the places in
  their intersection or difference; `yo doc` prints elided defaults (§7).
  New error codes: the self-origin well-formedness rule, the
  no-origin-position escape (and its generic form: the missing
  `where(T <: Escapable)` at a generic's declaration, O10), the return of
  a local origin, the union-violating push.
- **Tooling.** `yo fix` proposes widened unions; LSP hover shows a value's
  origin set; signature help shows a call's origin substitution.
- **Seed gating.** Generation A lands the kind, the parse and the rules in
  user code; the tree and std convert on the next seed (Generation B), as
  every phase of this plan does.
- **Every lowering is an escape route** (2026-10-20). The set algebra is
  the small part; the cost is applying O3 in every walk that creates or
  moves a value: lowerings (`ExprInfo.lowered_to`), closure
  capture structs, async state machines (captures and slots), effect
  handlers (`return`/`unwind`), `match` and `cond` arms, the specializer's
  per-instantiation bodies (Yo checks a generic body per specialization,
  so the checker runs per instantiation). A rule added to the evaluator
  without its closure-side and macro-side checks is silently swallowed
  there — the 2026-10 audits found 86 of 125 E0617 sites that way — so
  each phase's gate includes one corpus row per lowering.

## 5. Soundness argument

**The invariant (I1):** every live reference's origins resolve to places
whose owners are still alive, and every live `&mut` is exclusive over the
places its origin names. The mechanisms, and the escape routes they close:

1. **Through a return** — the return rule restricts result origins to
   origin parameters and reference-typed parameters' places; sound by
   induction on the call stack (a lent place's owner is the caller, one
   frame up — a by-value parameter's slot is the callee's own and is
   rejected as a local's), with the
   caller freezing the substituted places until the result's last use.
2. **Through storage** — origin parameters propagate through type
   application, so storing a reference-holding value grows the storing
   type's origin set by construction; a place write checks the subset
   relation, and an origin behind a `&mut` or a `RefCell` is invariant
   (O3-3), so a callee cannot slip a wider origin into a place the
   caller's type does not cover. There is no tracker to fall out of sync
   with the type.
3. **Through a copy** — copies carry identical origins (all-`&` values are
   `Copy`); a `&mut`-holding value is move-only, so a copy never
   duplicates an exclusive loan. Two `&mut(T, p)` values MAY coexist
   (O3 step 2: a callee returned both out of one lend); what the rule
   forbids is any further access to `p` by name while either lives, and
   their disjointness is the callee's obligation — safe code cannot
   produce overlapping ones without an access conflict in its own body.
4. **Through a closure** — capture entries spell origins into the
   closure's type; a slot's parameters subsume the literal's (coercion);
   an escaping closure's captures and a `Dyn(Trait, p)` payload must lie
   within the slot's origin parameters, `Dyn(Trait)` being
   `Dyn(Trait, ∅)` (O4; corrected 2026-10-21 — the first text listed both
   as no-origin positions, which O4 and O10 had already relaxed).
5. **Through an unknown callee** — a `Dyn`/function-value call is checked
   from the signature it dispatches on (traits carry origin parameters;
   every impl was checked against them, results and parameters both — O7;
   a function value was checked against its slot); the signature is ALL
   the caller uses: a `&mut` argument is exclusive whether or not some
   body writes it (O3 step 2); an `extern` takes no origins.
6. **Through a move or drop of a root** — moves and drops are accesses
   (decisions 18, 38 A); a drop that uses no root keeps its std obligation
   (O3).
7. **Through self-reference** — unrepresentable (O1's well-formedness
   rule); this is also what removes any need for `Pin` (O5).
8. **Through C, a thread, or a module-level binding** — no-origin
   positions, structural (`Escapable`, O10); a generic body cannot
   smuggle a `T` into one — the bound is checked at the call, and an
   unbounded `T` fails inside the specialization.

**Over-approximation is the safety margin, never a hazard:** declared
unions over-freeze (a container holding only `x`-borrows still freezes
`y`), elided defaults over-freeze, and disjointness is never guessed — it
is a contract the verifier discharges (`get2_mut`). Incompleteness here is
the deliberate trade for checkability; unsoundness would require a place
entering an origin set without passing through a spelled or defaulted
position, and every such position is one of the eight above.

**Shared cells:** a reference into a shared payload carries the handle it
went through (O9), and that handle is frozen while the reference lives —
so the payload cannot be freed (the handle's count is never decremented,
so it is not dropped, and another handle's drop leaves the count above
zero — O9) and cannot be written through any
handle (decision 46; `&mut` through a deref is E0919). Mutation of a
shared payload happens only through `RefCell`'s dynamic marks (§3.10),
inside a callback whose per-call origin bounds any borrow into it (O9). A payload never carries
origins of its own (`Escapable`) yet: the collector that ran drops at an
unbounded later time is deleted (decision 48 W6b), and the relaxation to
Rust's rule is pending (O9). Leaks stay possible, as before.

**Async:** what a future's type names (`p`, A2) are caller-frame places
the await site freezes for the future's life; the body's own locals, and
the borrows among them, live in the heap-allocated machine that never
relocates (decision 40), so a pointer into the machine is a pointer into
stable heap storage (O5).

The **negative-test corpus is written before the rules land** (N0) and
includes, beside the superseded design's rows restated in origin terms: a
binding whose type names its own place; a type naming its own field; a
result naming a local's origin **or a by-value parameter's own place**
(E0912's rule); a push outside the declared union; a
`Box`/`RefCell` carrying origins crossing a `Send`/spawn/`extern`/
module-level position; an elided `push` signature with unrelated fresh
origins (the body check must reject it); a widening through a `&mut`
pointee (`store(&mut slot, &y)`, O3-3) and through a lent
`&RefCell(&(T, p))`; a body-local borrow live across an `await` as a
POSITIVE control (O5); a second `get2_mut(&mut xs, …)` while the first
pair lives (an access to `xs`, E0911) beside the POSITIVE control of two
items from one `&mut` cursor held at once (O3 step 2); `&mut h.*.x`
through an `Rc` (E0919) and a handle dropped or reassigned while
`&(X, h)` lives (E0911), beside the POSITIVE `out.push(&h.*.x)` (O9);
`rc(v)` with a reference-holding `v` (the `Escapable` bound, O10);
`swap` on referents of different origin types (a type error); a closure
literal whose captures exceed a slot's origin parameters; a generic body
passing an unbounded `T` to `Rc(T)` (fails in the specialization naming
`where(T <: Escapable)`) and `Rc(&(X, x))` at a call (error at the call,
O10). Positive
controls mirror them, `words` and `get2_mut`'s pair among them. The
2026-10-21 audit adds rows, to be written into `tests/origins/corpus/`
with the model's support as N0's follow-up (`call-arg-overlap` and
`swap-declared-union` already pin O3 step 2's corrected reading): a `&`
reborrow of a `&mut` component returned through `c : &Holder`, with `c`
then lent `&mut` while it lives (E0911, the union origin); a generic body
that type-checks only under its first caller's origin substitution
(rejected in the body, origins rigid); `io.spawn` of a task holding
`&(Rc(X), ∅)` (not `Send`) beside the POSITIVE `Rc(&(T, ∅))`;
`a.y = &a.x` (the self-origin rule over an inferred set); `{ x : &h.*.x }`
as a closure capture with `h` frozen (O9).
The 2026-11-11 audit adds rows, each a shape the built checker accepted
and ran into freed memory (`OWNERSHIP_BORROWING_ORIGINS_AUDIT.md` §6 has
the full list with the model changes they need): two arguments that are
call results over `&mut x` (E0910) beside the POSITIVE `swap(a, b)` on
`get2_mut`'s pair; `f(&mut xs, h)` and `f(h, &mut xs)` with `h` holding
`&xs(0)` (E0910) beside the POSITIVE `xs.push(xs.len())`; a `&mut xs`
argument to a callee that does not write it while a `&` loan of `xs` lives
(E0911), through a direct, a `Dyn` and a function-value call; a by-value
`Slot(T, p)` argument beside a narrower `&y` (E0923, O3-3); `h : H` stored
through `dst : &mut Option(H)` (E0923, O2's nominal row); `&b.*` of a
local `Box` and `.Some(&s)` of a by-value `s` returned (E0912); a
reference typed `&(T, static)` initialized from `&local` (E0923) beside
the POSITIVE string literal; an impl whose elided composite result is
wider than its trait's, called through `Dyn` (rejected at the impl); the
`Option(&T)`-slot twin of `loop-join-push`, which today is rejected by the
container wall rather than by the loop join.

## 6. Alternatives considered

| Alternative | Verdict |
| --- | --- |
| Rust's lifetimes (`'a` as abstract regions, outlives, variance, HRTB) | **still rejected as regions** — the solving, the variance and the error-at-a-distance are what §4 refuses; the names-in-types half is now adopted as origins, which are ground place sets, not region variables |
| the 2025 `FUTURE_ORIGINS.md` sketch (`&(T, R)`, `forall(R : Origin)`, `where(R1 < R2)` constraints, a solver, no `&`/`&mut` split, second-classness inferred) — rejected then as "Rust lifetimes wearing Yo's clothes" | **its vocabulary is kept, its machinery is not** (the sketch was deleted 2026-10-20; `git log -- plans/backlog/FUTURE_ORIGINS.md` has it): the kind beside `Type` and the trailing-argument spelling are this design's; the ordering constraints and the solver are replaced by ground place sets with subset coercion, the missing `&mut` split by decision 42's freeze model, and inference by declaration with checked defaults — which is what answers the 2025 rejection |
| Mojo's origins (`ref [origin]`, parametric, inferred) | **adopted in modified form** — parametric origins with explicit spelling at contracts and checked defaults elsewhere; no inference at semantic distance |
| Austral's regions | **adopted in modified form** — declared and explicit; its linear types stay rejected (affine moves + `Drop` are lighter) |
| the 2026-10-13 `depends`-clause + root-joining-tracker design (this file's predecessor) | **superseded** — the clause grammar, its `Fn(...)` subtyping order and its per-value flow tracker (the design's one new analysis) all collapse into parametricity and declared unions (O7, O6); the mapping table shows nothing lost |
| inferring a callee's borrow behaviour from its body | still rejected — the contract would live in the body; an edit inside one function silently changes what callers may do, and a body edit re-checks every caller (the incremental checker) |
| proving element disjointness inside the borrow checker | still rejected — a second, weaker prover beside the verifier; disjointness is a `requires` (R4) |
| Ante's unstable-place invalidation (`!` — mutation kills outstanding borrows) | **rejected** — it contradicts "`&` means unchanged" (§3.10), which the verifier's alias reasoning leans on; Yo freezes the base instead, and last-use liveness already legalizes the stale-view-then-mutate patterns |
| Ante's shared-mutable `ref`/`mut` kinds (exclusivity dropped single-threaded) | **rejected** — Yo keeps exclusivity everywhere; shared mutation stays behind `RefCell` (decision 46), and `Rc` remains read-only like Rust's |
| `Rc(T, p)`: statically checked shared mutation through origin-tracked handles | **rejected** (maintainer, 2026-10-20: Rust's design makes sense — the runtime exclusivity check happens on `RefCell` only, and `Rc` stays read-only) — it would put a second mutation mechanism beside `RefCell` for the narrow statically-provable case `Rc.get_mut`'s count check already covers, while the genuinely shared cases (async channel and mutex states) are not statically provable and use `RefCell` anyway. Honest cost, recorded: mutable cycles keep the runtime check (`Rc(RefCell(Node))`), as in Rust |
| origin propagation through counted cells (`Rc(T)`/`Arc(T)` admitting a payload with origins, Rust's `Rc<&'a T>`) | **backlog, post-campaign, unscheduled** (VERDICTS-16 Q2, 2026-11-03) — its one obstacle, the cycle collector (O9), went with decision 48 W6b. The fill: `Rc(T)` propagates `T`'s origins (non-`Escapable`, non-`Send` when `T` carries `p`, as O4's `Box` row), the deref carries flowability and E0911 through `h.*`, and the corpus gains a row per lowering. Not a migration (no `--migrate` mode; nothing in std or src needs `Rc(&T)`) and not seed-gated: the std side deletes one `where` line |
| Ante's body-inferred `Mutate` effect | **rejected** — signature-based checking keeps `Dyn` dispatch, effect handlers and the incremental checker sound; Ante's own handler interaction is their experimental part |
| keeping R5's "no origin crosses an `Rc`/`Arc` deref; hold the handle, re-derive" | **rejected** (2026-10-20, review round 2) — its reason was the pre-decision-46 writable `Rc`; with the payload read-only through every handle the handle's place is a sound origin (O9), the A2 predicate already took that step for futures, and Rust's `&*rc` is the model |
| Swift's `~Escapable` split (implicit `Escapable` bound on every generic parameter, suppressed by opt-in) | **rejected** (2026-10-20) — O10 takes the positive bound instead: no negative-bound spelling, fewer annotations over std, `Send`'s and Rust's `'static` shape |
| elision-only surface (no explicit `Origin` kind) | **rejected** (maintainer, 2026-10-19) — LLM authorship wants contracts explicit; the failure mode of explicit systems is a local declaration mismatch, of implicit ones a distant inference surprise |
| goose's static roots (every reference and slice carries its inferred bounding variable; no exclusivity rules; all dynamic data on compiler-managed bump "data stacks") | **kept as validation, not machinery** (2026-10-25) — goose's root IS an origin, arrived at independently: Yo keeps declaration over inference (§2's LLM-authorship principle) and keeps the exclusivity the freeze model gives, where goose checks lifetime only. Goose's "growth never moves; a reference into a growing array stays valid" is the half Yo refuses — growth is an access, live loans freeze the container (decisions 18, 42; O6). Audit: [`GOOSE_ADOPTION_CANDIDATES.md`](../archive/GOOSE_ADOPTION_CANDIDATES.md) |

Adopted from the post beyond the foundation: union places (O1), place
paths (§7, phased). Considered and rejected: the `Rc` place parameter
(§6's row). Already Yo's by other means:
the no-Polonius claim (last-use liveness), `Send`/`Sync`, leaks as a
collection concern.

### Compared with Mojo, the other origin system

Mojo's origins (`ref[o] a : A`, `origin_of(x)`,
`Pointer(T, origin=...)`) are the closest relative, and the differences
are deliberate:

| | Mojo | Yo |
| --- | --- | --- |
| what an origin is | the owning variables a value came from, joined by union (`ref[a, b]`, `origin_of(a, b)`; a union is mutable only if every member is), split into `ImmOrigin`/`MutOrigin` kinds | a **set of places** (parameter places, spelled unions `(p, q)`, later field paths); mutability lives in the reference (`&`/`&mut`), not in the origin kind |
| who writes it | the compiler, transparently; a user writes it around pointer indirection, and `origin_of(x)` recovers one | the author, at every contract (`generic(p : Origin)`, `&(T, p)`), because Yo is written by LLMs; elision is four stated defaults the checker verifies |
| where it attaches | the argument-convention system (`ref[o]` beside the borrowed/mut conventions) and `origin=` slots on `Pointer` | the type itself: a reference is a type taking the origin as a trailing argument, uniform in every type position, container and cell |
| storage | a struct gains an origin parameter and threads it into each `Pointer`'s `origin=` slot | any composite or cell gains the origin parameters of its fields' types (O4) — the same capability with no per-pointer slot |
| what it drives | lifetime tracking and eager destruction at last use | the freeze/exclusivity checks (O3); Yo's last-use liveness is decision 18's and its drops decision 45's — both independent of origins |
| shared mutation | not covered by origins | `Rc` read-only, `RefCell` the one dynamic door (decision 46) — Rust's and, in effect, Mojo's answer too |

Both reject Rust's region machinery — no outlives lattice, no variance, no
higher-ranked bounds — and both make checking parametric. The name is
shared; the shape is not: Mojo's origin is provenance (a union of owning
variables) the compiler writes, Yo's is a declared place set the author writes.

### Is this still mutable value semantics? (maintainer's question, 2026-10-20)

Hylo's mutable value semantics has two halves: owned values are
independent (a copy is a new value, mutation is in place, no two names
reach one object), and there are **no first-class references** — the
second half is what keeps the first checkable without a borrow checker
(the JOT paper `docs/en-US/DESIGN.md` cites). Decision 43 as first
confirmed (2026-10-10) already stepped off that line to the point Swift's
`Span` and Mojo's `ref` reached (second-class references); this
amendment gives the second half up entirely, since `&(T, p)` is storable.
So, honestly: **Yo is no longer MVS in Hylo's sense.** It is unique
ownership with first-class, exclusivity-checked borrows — Rust's
discipline — with ground place sets where Rust has regions. What survives
is the half that carries the guarantees the language advertises: owned
values are independent (decision 19's no partial moves, V2b's explicit
copies), mutation is in place through `&mut` (decision 42), and the law of
exclusivity holds (`&` means unchanged, `&mut` exclusive, §3.10), so a
value read through one name is never changed through another — the
observable property MVS was adopted for, kept by the freeze model with
references first-class. The accurate phrase for the plan is "unique
ownership with first-class, exclusivity-checked borrows"; "mutable value
semantics for owned values" stays true as a description of the owned half
and is kept where the plan says it. `plans/ROADMAP.md`'s positioning says
it in those words (2026-10-20).

## 7. Open questions, with positions

- **Field-path origins and the access clause.** `self._buf` as an origin
  value, legal exactly where the path is (an `_`-prefixed field inside its
  private scope, `plans/reference/MEMBER_VISIBILITY.md`), with the
  companion access clause (`len` reads only `self._len`) that makes
  outside callers gain from the narrow borrow. A field path must root at
  a reference-typed parameter or an enclosing binding, never at a
  by-value parameter's slot — the callee-frame principle of O1/O3 and
  §5 route 1 covers field paths too. Positions unchanged from
  the superseded design: the scoping rule may land once the base does; the
  access clause waits for a counted need. Ante's convergence here (their
  motivating examples are the same cases) is a soft data point, not a
  counted need.
- **Temporary lifetime extension.** Adopted 2026-11-07 (VERDICTS-31 P2,
  O-5; first position: adopt Rust's rule at decision 18's phase): a
  temporary borrowed in a `:=` initializer's extending positions (the
  initializer itself, a constructor field, a tuple/array component, an arm
  tail of the initializer) is a hidden local of the enclosing block; any
  other borrowed temporary dies with its statement (the statement-end drop
  of `issues/fixed/2026-11-06-a-borrowed-temporary-is-dropped-at-its-blocks-end-not-its-statements.md`),
  and a loan that outlives it is rejected naming the temporary. The two
  land together: the drop fix without the rejection is a use-after-free
  (`issues/fixed/2026-11-07-a-holder-returned-over-a-borrowed-temporary-is-accepted-when-bound.md`).
- **Associated type constructors over `Origin`.** Rust's GATs
  (`type Item<'a>`) are not needed for an inherent lending `next` (elision
  gives the lending reading, O2); a trait-dispatched one needs the member below. Position: an associated type may be a
  comptime fn over `Origin` once a counted need appears; not in N1–N3.
  Scheduled 2026-11-07 for Rust parity: `LendingIterator` with a trait
  member of kind `fn(Origin) -> Type` (`BORROW_CHECKER_COMPLETENESS.md` §7 P7, v0.2.78).
- **Module-level origins.** A global's place as an origin is well-formed
  (`&(ArrayList(i32), COUNTS)`), and decision 18 rule 3 (no call or
  `await` in the live range) is the checking rule; the open question is
  whether a module-level *binding* may carry origin parameters at all.
  Position: no, initially — no frame owns the roots. Refined 2026-11-07
  (`BORROW_CHECKER_COMPLETENESS.md` §7 P12): only the empty origin `static`.
- **`[T]` as a builtin or `View(T, p)` in std.** *Reversed 2026-11-06 by
  `plans/reference/VALUES_AND_OWNERSHIP.md` decision 49: `[T]` is a builtin unsized type,
  and `&([T], p)` is the view `View(T, p)` described; the empty origin is
  spelled `static` (a literal is `&(str, static)`).* Position: std first,
  decided in L1's PR, unchanged from the superseded design.
- **`yo doc` printing elided defaults.** Position: yes, so a reader sees
  the effective origins without reading the body.
- **Comptime origin algebra.** `overlaps(p, q)` as a comptime predicate
  usable in `where(...)` (a static aliasing precondition) and the
  verifier consuming origins as its alias relation (admitting
  origin-carrying `Rc` into proofs). Position: the kind lands first; both
  wait for their consumers to exist.
- **The `&(A, B)` parse fallback.** The named slot `&(i32, origin : p)` is
  reserved if kind-directed disambiguation proves friction. Position: not
  adopted; the rule is stated in this document and will be stated in the
  syntax documentation when N1 lands it.

### Found by the N0 reference checker (2026-10-21)

Building the model (`tests/origins/model.yo`, §8 N0) forced the points
below. The model implements each position as stated, and each has corpus
rows that pin it.

- **Flow inference at a `&mut` lend.** O2 makes a body-local's origins
  flow-inferred, and O3-3 makes an origin behind a `&mut` invariant. The
  two meet when a local whose set was inferred is lent `&mut`:
  `ra := &x; rb := &y; swap(&mut ra, &mut rb)` fixes `r` to `{x}` through
  one pointee and to `{y}` through the other. Read literally, that is a
  type error Rust does not have, because Rust infers one region for both.
  Position: a flow-inferred position is an inference variable at a `&mut`
  lend in the same body. That covers any origin of an unannotated local
  and an elided union in a body (`ArrayList(&i32).new()`). It widens to
  what the callee's signature needs (`r := (x, y)`), and after the call
  the local's flow set is the solved one. A spelled position stays
  invariant: `(ra : &(i32, x))` makes the same `swap` an error, which is
  §5's row. Rows: `swap-inferred-locals`, `swap-different-origins`,
  `elided-container-lent-mut`, `elided-container-lent-mut-then-write`.
- **A local's flow set after a `&mut` lend.** O6 says what a callee
  assumes when it receives a container through `&mut` (the whole declared
  union). It does not say what the caller knows afterwards. Position: the
  callee may have written anything its parameter type allows. So the
  caller's flow set joins the solved set: what the call's other arguments
  over the same origin parameters carry. Without this rule, a callee that
  pushes `&x` through `&mut out` leaves `out`'s set empty, and a later
  write of `x` passes. The ablation tests show this is the rule
  `store-widen-mut-pointee` rests on once O3-3 is switched off.
  Built for a flow-inferred holder 2026-11-07 (O-2's `lend_through`) and
  for a spelled one 2026-11-30
  (`issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`).
  This position first said "the declared bound at a spelled position".
  The solved set replaces it there too: the callee is generic over the
  origin, so the arguments that carry it are all it can store
  (parametricity), and step 2 of the call rule keeps them inside the
  declared bound (E0923). The bound would freeze the whole place on every
  `&mut` lend, a lend to a method that stores nothing included. The join
  GENs and never kills: the callee may store conditionally, or into one
  member of several, and then the holder still holds what it held
  (`issues/fixed/2026-11-30-a-mut-lend-write-back-drops-what-the-holder-held-before-the-call.md`).
  G-B rows `spelled-holder-*-store`, `lend-write-back-*`.
- **A `&mut` capture of a flow-inferred container.** A closure literal
  (or an `io.async` body) that captures `out` `&mut` and pushes into it is
  invisible to the caller's flow inference, because the push runs inside
  whatever call runs the literal. Position: the literal is in the same
  body, so at the literal the container's flow set grows by its bound
  restricted to the literal's other captures' origins: everything the
  body can name. The literal's parameter has a per-call origin that cannot
  be stored, and the union rule rejects that store. Rows:
  `closure-push-capture`, `closure-push-capture-then-write`,
  `closure-param-into-capture`.
- **O9's "never a collection candidate" is too strong.** O9 and §5's
  "Shared cells" argue that a frozen handle's count is never decremented,
  so its payload is neither freed nor a collection candidate. But another
  handle to the same cell can still be dropped while `&(X, h)` lives:
  `h2 := h; r := &h.*.x; drop(h2)` is legal, since `h2` holds no loan.
  Decrementing a count to a non-zero value is exactly what makes an
  object a candidate (the cycle collector's rule then). The conclusion
  holds on a different premise: the frozen `h` is a reference from outside
  any cycle, so trial deletion leaves the payload's count above zero and
  ScanBlack restores it. Position: O9's argument is restated on that
  premise (done by the 2026-10-21 audit, O9 and §5 "Shared cells"). The
  model does not run a collector, so this is a correction to the prose,
  not something the model checks. Since decision 48 W6b (2026-11-03) no
  collector exists, and O9 states the premise alone: the frozen handle
  keeps the count above zero. Rows: `rc-guard-and-clone`, `rc-guard-handle-dropped`.
- **`f(&mut xs, &xs)` is accepted today because decision 28's value-root
  rule has not landed, not because decision 28 allows it.** Decision 28's
  "Value roots" makes a `&mut` argument that overlaps any other argument a
  compile error, and O3 step 2 agrees: the live `&mut` loan conflicts with
  taking a new borrow of `xs`. That rule is phased to V2b
  (`plans/reference/VALUES_AND_OWNERSHIP.md` decision 28 "Phase" and V2b's list) and is
  not built. What is built is the two-phase interim ("a read or a `&`
  relend in a later argument passes"), so `both(&mut xs, &xs)` passes
  today. The two arguments are observably aliased:
  - A value struct is passed to a `&` parameter by copy: a callee that
    writes `m.a` through the `&mut` and then reads `r.a` through the `&`
    sees the old value (measured on v0.2.67 with a four-field `i64`
    struct).
  - A collection is a reference type, so both parameters reach one heap
    object: a callee that pushes 1000 elements through `a` reads
    `b.len() == 1001`.
  - The call was also unsound. Phase 5.2's caller-owned `+1` on the `&`
    argument was cancelled by the dup/drop pair optimizer, so the
    collection leaked, and a callee replacing `a` read freed memory
    through `b`. Fixed on this branch:
    `issues/fixed/2026-10-21-an-argument-lent-both-mut-and-shared-to-one-call-loses-its-caller-owned-share.md`.
    Inside an `io.async` body the state-machine call path did not emit
    the `+1` either; fixed in
    `issues/fixed/2026-10-21-an-aliased-argument-in-an-async-body-gets-no-caller-owned-share.md`.

  Position: O3 step 2's overlap check and decision 28's value-root rule
  are one rule reached from two plans, E0910 at the call. Whichever of V2b
  and N1 lands first builds it, and its Generation A counts the tree's
  uses first; the other phase reuses it. The model implements it as O3's
  (`eval_call`), and row `call-arg-overlap` is an N1 row expecting E0910.
  When the rule lands, re-record that row's `today` column: it is the one
  row that today's compiler wrongly accepts.
- **The type-constructor spelling.** O1's example first spelled the
  constructor `(fn(comptime(T : Type, p : Origin) -> …))`, which does not
  parse. A comptime parameter is written `comptime(T) : Type`, as in the
  prelude's `Box`. The example above is corrected, and the corpus spells
  `(fn(comptime(p) : Origin) -> comptime(Type))`.

### Found by the 2026-11-11 audit

The audit attacked the BUILT checker, not the model
(`OWNERSHIP_BORROWING_ORIGINS_AUDIT.md`: method, the full finding list
with issue paths, the coverage map). What it means for this document:

- **Corrections made in place** (each dated 2026-11-11 where it stands):
  O2's row for a nominal holder named with its origin elided (A29); O3
  step 2's "an argument's value is a loan the call holds" and "a `&mut`
  argument is exclusive whatever the callee does" (A1, A2, A6); O3-3's
  reach — a `&mut` nested anywhere in an argument's type, and every
  interior-mutable cell, not `RefCell` alone (A24, D6); the return rule
  over composite results and owning handles (A10, A30); O7's impl-against-
  trait check in both directions, a named function at a slot, and a
  closure's by-value entries (A8, A35, A48); O8's mapping of a result
  future's origins (A49, A51); O9's `RefCell` sentence (D9); §5's item 5
  and corpus list.
- **The model shares two of the gaps.** `eval_call`
  (`tests/origins/model.yo`) checks a `&mut` argument's activation against
  the loans live AFTER the call only, so a holder passed by value beside
  `&mut xs` is accepted by the model as it was by the compiler (A1), and
  its pairwise E0910 check fires only for arguments whose own type is a
  reference, comparing two reference values — which step 2 says the
  checker never does, and which would reject `swap(a, b)` over
  `get2_mut`'s pair if a corpus row asked. Position: the model implements
  step 2 as now written (argument values are loans; activation against
  every other argument value's loans; no value-to-value comparison), and
  the corpus gains the rows §5 lists, `swap` on `get2_mut`'s pair as the
  positive control. Until then gate G-A (`origins-corpus.sh`) agrees with
  the compiler on these shapes for the wrong reason.
- **What the rules did not need.** Every accepted-and-unsafe program the
  audit found is a place where the checker does not compute an origin the
  rules assign (a block or arm value, a call result built from a field
  lend, a capture, a match binding over a reference binding, a value
  carried around a loop's back edge), does not apply a check the rules
  state (O3-3 under a by-value wrapper, the reborrow union through a
  `&mut` field, the impl check on composite results), or treats a mode as
  weaker than declared (a `&mut` lend as a read). None needed a new
  mechanism: no region solver, no variance lattice, no lifetime
  subtyping. The four mechanisms of O3 stand.
- **Open, with positions.** How an interior-mutable type is declared to
  the checker (`issues/fixed/2026-11-11-how-the-checker-knows-a-type-is-interior-mutable.md`;
  position: one std primitive cell every other cell is built from, so the
  predicate is structural; decided 2026-12-18, `unsafe-cell`). Whether a future's result may name the
  future's own origin (`Future(&(T, p), p)`; rejected today, no row —
  position: yes, it is O8's forwarding applied to the result, schedule
  with P4). Whether a `Drop` impl may perform an unwinding operation
  (accepted today; a second unwind replaces the first's value — position:
  reject at the impl, as a `ctl` call in `drop` has no handler frame the
  drop site can name).

## 8. Phases

| Phase | Lands | Gate |
| --- | --- | --- |
| N0 | the negative-test corpus (§5's rows) written and failing, AND a **reference checker**: an executable model of O1–O10 over a toy language, a few hundred lines, that the corpus runs through — the cheapest way to find rule interactions a prose argument cannot (2026-10-20). No prerequisite: N0 can start before V2b finishes. **Written 2026-10-21; see "N0 as built" below** | the tests fail for the right reason; the model accepts every positive control and rejects every negative row |
| N1 | the `Origin` kind and `TypeValue.Reference(T, mutable, origin)` (behavioral identity: every test, the fixpoint, an emit-diff with no C change); Generation A: the `&(T, p)` parse, `generic(p : Origin)`, the elision defaults, O3's checking rules (freeze/exclusivity by origin, the covariant/invariant coercion rule, the return rule, place writes), the `Escapable` marker and its bound at the no-origin positions (O10), the handle-origin rule for borrows through an `Rc`/`Arc` deref (O9), `.*`/auto-deref/auto-borrow, `impl(&T, ...)`, `FnMut`. The storage wall stays as it is today — origins are vocabulary and checking, first-class storage waits for N2, so no build accepts an escape it cannot see | the corpus minus its storage rows, the fast suite, fixpoint |
| N2 | first-class storage: O4's table — cells (`Box`, `RefCell`, `Dyn(Trait, p)`) and containers carry origin parameters, E0909 becomes the no-origin-position rule, O6's declared unions with the widening `yo fix`. PR split N2a–N2f and inventory: `plans/archive/D43_STEP3_N2_DESIGN.md` (2026-10-30) | the storage rows of the corpus |
| N3 | std and `src/` adopt (Generation B, on the next seed): `iter`, `slice`, `entry`, the borrowed `for` by `impl(&C, IntoIterator)`, the `FnMut` slots, the `Future(T, p)` spelling replacing A2's registry. **Split by what the seed must compile at stage 1** (VERDICTS-25 Q1, 2026-11-05; `plans/archive/VBD_RELEASE_SCHEDULE.md` §5f decision 31). The borrowing future (`Future(T, E, p)`) landed as N3-1 (#1786). **G1**, v0.2.76: the ~35 `FnMut` slots, with Q10's predicate deleted in the same PR (it needs N1f-1, which v0.2.75 carries). **G2**, v0.2.77, on a seed carrying N1e-2b and N1f-2: the holders (`iter`'s `Cursor(T, p)`, `entry`, the `RefCell` guards, `Rc.get_mut`, the `JsonValue` borrowed accessors; `slice` is decision 49's `&([T], p)`, §5f decision 30), then `impl(&C, IntoIterator)` and `impl(&mut C, IntoIterator)` with the borrowed-`for` desugar retarget as ONE PR, then the blanket `Eq`/`Ord`/`Hash`/`ToString` over `&T` (moved to v0.2.78 behind R3 and P3b, VERDICTS-49). **G3**, v0.2.78: `BorrowedWalk`/`BorrowedWalkMut`, `__borrow_guard` and `__yo_borrow_check` are deleted, once a seed's parse-time desugar calls `into_iter`. **R-FOR** (VERDICTS-25 Q3), from G2's retarget on: `for(&xs, x => …)` and `for(&mut xs, x => …)` lower to the value form over `(&xs).into_iter()` and `(&mut xs).into_iter()`. The cursor's binding freezes `xs` for the whole loop, so a write to `xs` in the body is E0911, and under `&mut` so is a read. The element is a reference binding `&(T, p)` (`&mut(T, p)` under `&mut`) whose origin is the lent place. A collection without the impl is E0610 naming it, and no built-in walk survives | the catalog's rewritten sections; CP0's rows for `slice` and `sort` |
| **C** (completeness, 2026-11-07) | `BORROW_CHECKER_COMPLETENESS.md`: `ExprInfo.origin` and the five functions, O-1…O-6, the gates G-A…G-E, Rust parity P1–P16 | the corpus `target` set, `tests/origins/unsound/`, totality 0 |

After decision 42's Generation B and V2b, as before (N0 excepted); each
phase is one PR or one stack with one battery, per AGENTS.md.

**N0 as built (2026-10-21, branch `test/decision43-n0-corpus`).**

- **The corpus** is 71 programs in `tests/origins/corpus/<id>.yo`: 44
  negative rows and 27 positive controls. They cover the items §5's list
  names, the eight routes, the five expected holes below, one row per
  lowering of §4 (below), and the points §7's "Found by the N0 reference
  checker" records. The superseded design's rows are restated or mapped in
  the table below. Each program is spelled in the syntax N1–N3 will land.
  They are plain `.yo` files, so `yo test ./tests` never runs them. The
  manifest `tests/origins/corpus.tsv` gives each row its plan anchor, its
  kind, the phase whose gate it joins (28 rows N1, 37 N2, 6 N3), the
  verdict expected once the rules land, and what today's `yo check` does
  with it. `scripts/origins-corpus.sh` is the gate. `today` mode is the N0
  gate: every row must still fail with the recorded code and the recorded
  text in its first error (or pass, if recorded so). `target` mode, with
  `PHASES=N1` and so on, is the later phases' gate. Both modes first
  cross-check the manifest against the fixtures and the model test.
- **One row per lowering (§4).** Macro expansions: `macro-ret-local`.
  Closure capture structs: the `closure-*` rows. Async state machines:
  the `async-*` rows. Effect handlers: `effect-resume-local`,
  `effect-resume-capture`, `effect-resume-param`. `match` and `cond` arms:
  `match-arm-binding-origin`, and `loop-join-push` for a `while` body.
  The specializer: `generic-unbounded-rc` (`E0909@spec`). The model has no
  macro or handler node: it checks a handler as the function literal or
  closure it is and a macro row as its expansion, so these rows test the
  rule. That the compiler applies the rule inside each lowering is N1's to
  show, with the fixture.
- **The reference checker** is `tests/origins/model.yo`. It models
  origin sets as bitmasks over places, unification at application, subset
  coercion with O3-3's invariance, loans against accesses with last-use
  liveness (loop fixpoint included; a loop that has not converged in 16
  rounds fails `MODEL_LIMIT` rather than pass), the return rule, declared
  unions, `may_dangle` drops, the handle-origin rule and `Escapable`. It is
  about 1160 lines of code after `yo fmt`'s one-argument-per-line layout,
  more than the few hundred planned, because every rule above had a row
  that needed it. `tests/origins/model_corpus.test.yo` encodes every row
  and is in the fast suite. It also runs five ablations: switching off
  invariance, the loop fixpoint, the user-`Drop` liveness, the capture
  widening or the handle origin flips the rows that rule is meant to
  reject to `ACCEPT`. So each of those rows tests its rule and is not
  rejected for an unrelated reason.
- **Gate result.** The model returns the manifest's verdict on all 71
  rows: it rejects each of the 44 negative rows with the rule the row
  names and accepts the 27 positive controls. The 9 ablation checks flip
  as expected, for 76 passing tests. Today's compiler behaves as recorded
  on all 71 rows:
  - 63 cannot be expressed yet. Mostly `Variable "Origin" not found`,
    "a borrow mode, not a type", "Expected a type for function return
    type", or a type argument `&(T, x)` read as a runtime tuple.
  - 6 are already rejected by today's second-class rule for the same
    hazard: `get2-mut-twice`, `drop-root-while-borrowed` and
    `dyn-call-elided-result` (E0911), `rc-mut-through-deref` (E0919),
    `ret-local` (decision 24's projection rule) and `async-forward-local`
    (A2's E0909).
  - 1 positive control is already accepted: `await-local-borrow`.
  - 1 negative row is wrongly accepted: `call-arg-overlap` (§7: decision
    28's value-root rule, V2b).
- **Two bugs found and fixed on the way.** Any `&mut(A, B)` crashed `yo
  check` with a stack overflow. That is the very spelling N1 adds, so it
  is now a diagnostic
  (`issues/fixed/2026-10-21-an-origin-qualified-mut-reference-overflows-the-checker-stack.md`).
  And `call-arg-overlap`'s program leaked, while a callee replacing its
  `&mut` argument read freed memory through the `&` one
  (`issues/fixed/2026-10-21-an-argument-lent-both-mut-and-shared-to-one-call-loses-its-caller-owned-share.md`).

**The superseded design's rows, restated.** §5's list begins with "the
superseded design's rows restated in origin terms" (its §5 corpus, `git
show 6ccddf25d^:plans/backlog/NON_ESCAPABLE_TYPES.md`). Each row is a
restated corpus row, folded into a row that tests the same mechanism, or
dropped with the reason. `View(T)` is `&(T, p)` or a struct holding one,
and a `depends` clause is the origin spelling of O7's table.

| Superseded row | Here |
| --- | --- |
| return a view of a local; return `.Some(&local)`; return a container with a non-parameter root | `ret-local`: the return rule reads the result's origins whatever wraps them |
| return a view of the wrong parameter under `depends` | `impl-wider-than-trait`: a body whose result exceeds its declared origin |
| store a view in a cell (`Rc(View(T))`, `Box(View(T))`); a `Dyn` over a tuple with a reference | `rc-of-ref-holder`, `spawn-box-origin`, `extern-box-origin`: `Dyn(Trait)` is `Dyn(Trait, ∅)`, the same no-origin position (O4, O10); N2 adds a `Dyn(Trait, p)` row when it gives `Dyn` its parameter |
| capture a view in an escaping closure; spawn one | `closure-caps-exceed-slot`, `spawn-box-origin`, `thread-send-origin` |
| re-point a component to a temporary; `set(&mut r, &y)` with `r := &x`, then `y` dropped | `store-widen-mut-pointee` (O3-3) |
| a `&mut` view and a `push` on its root in one expression | `call-arg-overlap` |
| a view whose place crosses an `Rc` deref; `out.push(&h.*.x)` | `rc-handle-dropped`, `rc-handle-reassigned`, `rc-push-handle-borrow` |
| store a `StrArg` whose live value is `.Owned` in a cell; move a `.Borrowed` payload out of a consumed scrutinee | `match-arm-binding-origin`: an enum payload carries its origins through a consuming `match`; `.Owned` carries none |
| `derive(Copy)` on an enum with a `&mut` payload | `copy-mut-holder`: route 3 makes a `&mut` holder move-only, and `derive(Copy)` already rejects a field that is not `Copy` |
| `ArrayList(&mut T)` with two pushes of one root; a read of `x` while it holds `&mut x` | `list-mut-two-pushes` (the read is the same access against the loan) |
| an `Rc`-rooted element in a container | `rc-push-handle-borrow` |
| a `&mut T` written through a `&` path; a bare `cur = v` with `v : T` | dropped: plain type errors (decision 42), no origin involved |
| `push_all(&mut out, &vals)` then `vals` dropped; `r := &mut out; r.push(&x)` then a write to `x`; `write(ser, &x)` with `ser` carrying the `&mut` list; `ser.out.push(&x)` then `ser` dies | `elided-container-lent-mut-then-write`, `push-spelled-shared`: a container's origins live in its type, so who pushed and through what does not matter |
| `r := cell.get_mut()` (error naming `with_mut`) | inverted: `get_mut(self : &mut Self) -> &mut(T, self)` is O2's default and sound, as Rust's `RefCell::get_mut`; its mechanism, a `&mut` result rooted at a `&mut` parameter, is `get2-mut-twice` and `cursor-two-items`. A row with the API waits for N3's std |
| a `depends(dst : ())` callee pushing its `&` argument; a callee pushing `&local` into a `&mut` parameter's container | `push-elided-unrelated`, `push-outside-union` |
| `out.push(local.view(r))` then a write to `local`; `s.emit()` pushing `self.prefix` into `self.out`, then `prefix` dropped | `words-then-write` (field paths are not modeled, §7) |
| `out(i) = &x` then a write to `x` | `place-write-join` |
| `v.xs = &y` with `y` scoped inside `v`'s life | `place-write-join` and `drop-root-while-borrowed` |
| `xs.for_each(_ => out.push(&ys))` then a write to `ys`; the closure moving `b`'s element into `a` and pushing `&z` into `b` | `closure-push-capture-then-write` |
| a closure pushing `&` of its own parameter into a captured container; `xs.for_each(x => out.push(x))` | `closure-param-into-capture` |
| a reference-holding module-level binding; an `extern` signature with a `&` parameter | `global-refcell-origin`, `extern-box-origin` |
| `View(i32)(xs : &COUNTS, …)` live across a call | not restated: §7's "Module-level origins" keeps decision 18 rule 3 (no call or `await` while a module-level place is lent) as the checking rule, and that rule is built and tested today (`tests/global_lend.test.yo`) |
| a handler resuming with a view of its own local | `effect-resume-local` (and `effect-resume-capture` for O7's capture rule) |
| `ArrayList(&T)` before N2 (error naming N2) | dropped: a phase-gate diagnostic, not a soundness row; the N2 rows fail before N2 by construction |
| `dst.push(f())` with `f : &Impl(Fn() -> &T)` and no clause | `closure-returns-capture` |
| a result with a `self.*` source projecting into `self`; `IterMut`'s `next` with a `self.*` source; `peek(h : &Holder) -> &i64` returning the `&mut` component | `ret-param-place`, `cursor-two-items`, `copy-mut-holder` (field paths are not modeled) |
| `next` with no clause and two items live (E0911) | `get2-mut-twice`: the elided result is the receiver's place |
| `&mut xs(i)` beside `&mut xs(j)` | `index-mut-twice` |
| `xs.get2_mut(i, i)` under `Pragma.Verify`, without it, and under `Pragma.NoContracts` | dropped: the verifier's and the runtime contract's, not an origin rule (§5: disjointness is a contract) |
| a use of `xs` while `a` or `b` of `get2_mut` lives | `get2-mut-twice` |
| **Positive controls:** a local `Array(&T, 3)` from three lends; `out.push(&x)` then `out.push(&y)` | `push-inside-union` |
| `(a, n) := t` re-borrowing | folded into `match-arm-binding-origin`: a destructuring binding carries the value's origins as an arm binding does; no separate positive |
| `-> Result((View(u8), T), E)` | `ret-param-place` |
| `f(v)` copying an all-`&` view | `copy-shared-holder` |
| `words` | `words` |
| `map.remove(&k)` then a use of `k`; `m.get(&k)` then a write to `k` | `dyn-call-spelled-result`: an argument outside the result's origin is not frozen |
| `out.retain(x => x.len() > n)` then a write to `n` | `closure-caps-within-slot` |
| `next` with a `self.*` source and two items live | `cursor-two-items` |
| `x := stack.pop(); stack.push(y)`; `dst.push(dst.pop())`; `a.append(&mut b)` then a use of `b` | `push-spelled-shared`, `elided-container-lent-mut` |
| `parse_int(input)` returning the remainder of a by-value view | `ret-byvalue-carried` |
| `entry(k).or_insert(v)` | N3 (`entry` is in N3's list) |
| `for(&xs, x => out.push(x.*))` | dropped: the pushed value is a copy and carries no origin |
| `(a, b) := xs.get2_mut(i, j)` both written; `swap(a, b)` on its halves | `get2-mut-pair`, `swap-declared-union` |
| `out := …; x := …; out.push(&x)` with `out`'s last use before `x`'s drop | `drop-order-may-dangle` |

**Where holes are expected first** (recorded 2026-10-20 so N0 writes rows
for them before N1 lands): flow-inferred origin sets at control-flow
joins (loops that push on one path only); the elision defaults meeting
closures (a literal's fresh parameter origins against captured ones);
drop order with O3's `may_dangle` obligation (a container declared before
its roots); the handle-origin rule beside a `RefCell` guard and a
collection in the same frame (O9); origin-carrying captures in an async
state machine across a cold start. Rust's own checker had its holes found
in exactly these kinds of interaction, years after shipping. The ctl-handler open point
and the `.*` / `str` decisions recorded under "Decision 43" in
`plans/archive/VALUES_BY_DEFAULT.md` §6 carry over unchanged.
