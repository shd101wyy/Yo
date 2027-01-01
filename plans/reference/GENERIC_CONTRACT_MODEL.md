# Generic bodies are checked against their bounds (the contract model)

> **Landed; moved from `backlog/` on 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`).** GCM-0 to GCM-4 are built (v0.2.84 to v0.2.88), and the rule below is what the compiler enforces (E0634). Two things are not built: the derived-laws row of GCM-4 (a derived `Eq`, `Hash` or `Ord` has a meaning a prover may assume; its consumer is now [`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) K4 and later, not Z3), and trial fidelity as a whole (one case of it was `issues/fixed/generic-trial-degrades-a-failed-evaluation-to-unit.md`).

> **Status: ADOPTED 2026-12-04, GCM-0 landed (v0.2.84), GCM-1c's census landed (v0.2.85); GCM-2's std sweep, its warning E0634, `duck` contagion and `yo fix --generic-bounds` landed (v0.2.86, "GCM-2 progress" and "The warning" below); GCM-3 landed (v0.2.87): E0634 is an error ("The error" below); its Generation B (v0.2.88): the prelude's identity impls take their bounds and the seed bridge is deleted ("Generation B" below); GCM-4 (v0.2.88): a generic body is proved against its bounds' contracted members ("GCM-4" below).** Answers
> `issues/fixed/2026-11-04-should-a-generic-body-be-checked-against-its-where-bounds.md`
> (`plans/archive/ADA_SPARK_LESSONS.md` §4 item 4). Owner: lane A; GCM-4 is lane E's.

## The rule

In a body, a type variable provides only what its kind and its `where` bounds declare. An operator,
method, field, pattern, conversion, `T(...)` or `T.member` on a type variable, or on a value of that
type, must resolve through a bound; if none provides it, the definition is an error, whether or not
the function is ever called. Two type variables are different types. A parameter listed in `duck(T)`
is checked at each instantiation instead. Checks that depend on a compile-time value (an array
length, a literal's range, `comptime_assert`) stay at the instantiation.

```yo ignore
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Eq(T))) -> T)(x + y); // error: no bound of T provides `+`
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Add(T)(Output := T))) -> T)(x + y); // OK
gt0 :: (fn(generic(T : Type), x : T, where(T <: (Ord(T), FromIntLiteral))) -> bool)(x > T.from_int_literal(0));
dump :: (fn(generic(T : Type), x : &T, duck(T)) -> String)(...); // checked per instantiation
```

**Bodies covered:** `generic(...)` functions; functions and type constructors with a
`comptime(T) : K` type parameter, nested function literals included; `impl(generic(...), ...)`
members; trait default bodies (`Self` bounded by the trait); closures inside these; contracts,
`logic` and `lemma` bodies. A derived `impl` is checked like a written one.

**An operation on `T`:** (1) an operator on a `T` or `&T` operand; (2) a method, field or pattern on
such a value; (3) `T(...)`, which no trait provides; (4) `T.member`; (5) a numeric conversion of a
`T` value; (6) a copy (needs `Copy`); (7) passing `T` where bounds are required: the caller's bounds
must entail the callee's.

**Always available:** move, bind, pass, return, `&x`, `&mut x`, `.*`, drop, an unbounded
constructor, `size_of(T)`, `align_of(T)`, `typeof`, `T == U` at compile time, `Type.*` reflection.

**`duck(T)`:** a signature clause naming declared type binders. The body's use of `T` is checked at
each instantiation. Per binder; `where` bounds on it still apply; contagious (a checked type
variable cannot be passed to a `duck` binder); not allowed on a trait default's `Self`.

**Literals:** `FromIntLiteral(from_int_literal : (fn(comptime(value) : comptime_int) -> Self))`,
implemented by the ten integers, `f32` and `f64`. `T(0)` on a type variable is an error whose help
writes `T.from_int_literal(0)`.

## Generations

| Piece | Release | Content |
| --- | --- | --- |
| GCM-0a | v0.2.84 | `std/spec` families and gates declare `where(T <: Integer)`; `Bounded` adds `Ord(T)` |
| GCM-0b | v0.2.84 | `FromIntLiteral` in the prelude |
| GCM-0c | v0.2.84 | `duck(T)` accepted and name-checked, no other effect (the seed gate for std's sweep) |
| GCM-1 | v0.2.85 | the check behind a census knob, `YO_DEBUG_GENERIC_BOUNDS=census` (landed: the census below); `Integer` declares supertraits, `MIN`/`MAX`/`BITS`, `FromIntLiteral` (below); the verifier folds compile-time static trait calls |
| GCM-2 | v0.2.86 | std and src at zero; one coded diagnostic, severity warning, on by default; `duck` enforced; `yo fix --generic-bounds` |
| GCM-3 | v0.2.87 | Generation B: the same code is an error; the warning path is deleted; docs rewritten |
| GCM-4 | v0.2.88 | the verifier's abstract scope for a generic body covers bound members: a call of a bound's contracted member, or of one on a `&Dyn(Tr)`, is the trait's contract (landed, below) |
| GCM-4 (derived laws) | planned (filed when RM-3 landed, 2026-12-09) | the laws of a derived impl: a derived `Eq`, `Hash` or `Ord` has a fixed meaning the verifier can assume without reading the body ([`REMOVE_MACROS`](REMOVE_MACROS.md) Q5, [VERDICTS-99](../verdicts/VERDICTS-99.md) Q6). `derive` generates them from a closed list (D7), so the meaning is the compiler's, not a rule's |

Hard stop for GCM-3: the v0.2.90 freeze. The warning is a sweep instrument, not a deprecation window.

Seed gate: adding a `where` bound or using a prelude trait compiles with the previous seed. `duck(T)`
in std or src needs a seed that accepts it, which is GCM-0c's whole purpose.

## `Integer`'s declaration (GCM-1b)

`Integer` declares `MIN : Self`, `MAX : Self`, `BITS : u32` (inherent copies deleted) and the
supertraits `Add`, `Sub`, `Mul`, `Div`, `Rem`, `BitAnd`, `BitOr`, `BitXor` `(Self)(Output := Self)`,
`Shl(u32)`, `Shr(u32)` `(Output := Self)`, `BitNot(Output := Self)`, `Eq(Self)`, `Ord(Self)`, `Hash`,
`Copy`, `FromIntLiteral`; every integer implements `Shl(u32)`/`Shr(u32)`; no conversion member. The
`T`/`T.Unsigned`/`u64` casts of the bit and byte batteries are `UnsignedCounterpart`'s contract:
counted in the census, decided in GCM-2.

GCM-1b lands the constants, `Shl(u32)`/`Shr(u32)` (with their `Comptime` twins) on every integer,
and the supertraits a `where(Self <: ...)` clause accepts today: `BitNot`, `Shl(u32)`, `Shr(u32)`,
`Hash`, `Copy`, `FromIntLiteral`. The ten `X(Self)` supertraits waited for
`issues/fixed/2026-11-26-a-supertrait-clause-applying-a-parametric-trait-to-self-is-unsatisfiable.md` and a
seed carrying its fix, because the seed evaluates the prelude; the v0.2.84 seed rejected them (E0602),
so they landed in v0.2.86 on the v0.2.85 seed, with `SignedInteger`'s `Neg(Output := Self)`. `Integer` does not require `Shl(Self)` as well: two `Shl` bounds on one `T`
make `x << n` ambiguous (E0604). Whether the integers keep `Shl(Self)` at all is
`issues/questions/2026-12-05-should-the-integers-keep-shl-self-and-shr-self.md`.

## Measurements (seed v0.2.83, tree `d4f312586`)

- `Positive(bool)`: E0610 with a note inside `std/spec/numeric.yo:25`; with the bound, E0602 at the use.
- The definition-time trial is silent on `x > T(0)` with no bound, `x + y` under `Eq(T)`, `x.clone()`
  and `T.default()` with no bound, and fails on `T.BYTES` under `ByteWidth`.
- `check ./std` keeps 301 definition-time errors (253 `dg`, 47 `dgc`), 64 distinct, 198 in the
  prelude. Top: 78 `Expected compile-time value for "branch"`, 45 `Failed to call the function for
  compile-time`, 27 `TypeVal SomeT callee without FnTrait` (`T(...)` on a type variable), 22
  `Expected bool type for "and"/"or" argument`.
- `Integer :: trait();` (`std/prelude.yo:4886`) declares nothing; std has 122 `T(<literal>)` sites
  (104 in the prelude, 18 in `std/spec`), src none. `generic(`: 767 lines in std, 333 in src.
- `T.from_int_literal(0)` type-checks but is not spec-transparent to the v0.2.83 verifier; a trait
  constant is.
- A contracted generic body is verified once with `T` an opaque sort; scope: passed through, never compared (DEFAULT_ON_VERIFICATION.D18; `==` on a value of a type parameter is outside the subset since 2026-12-18).

### The census (GCM-1c, v0.2.85)

The check sits in the evaluator behind `YO_DEBUG_GENERIC_BOUNDS=census` (the core is "The generic-bounds
census", `src/evaluator/utils.yo`: a frame per definition-time trial — `_trial_eval_fn_body`,
`_trial_eval_anon_body` — holding the signature's type binders with their declared bounds; a hook at
each evaluator site that resolves such a member). With the knob off nothing is computed, printed or
changed: every hook reads one module-level bool, `check ./src` takes the same instructions as the
base's stage 1 and `src/main.yo` emits byte-identical C (below). `scripts/soundness/generic-bounds-census.sh`
runs it over a tree.

**Method.** `YO_DEBUG_GENERIC_BOUNDS=census <stage 1> check <dir> --std-path ./std`: std and src in one
process each; the language tests as `check --test-bodies`, 25 files per process (their generic bodies sit
in `test(...)` bodies). Tree `a57aff7f8` (base `001e9ae2d`), stage 1 built by the v0.2.84 seed. One line
per site; a site whose receiver IS the type variable (`direct=1`) is judged against the binder's declared
bounds and their supertraits.

| class | std | src | tests |
| --- | --- | --- | --- |
| `op` | 59 / 62 | 0 / 0 | 4 / 17 |
| `method` | 21 / 309 | 1 / 0 | 11 / 84 |
| `field` | 1 / 0 | 0 / 0 | 5 / 0 |
| `smember` | 3 / 102 | 1 / 0 | 0 / 36 |
| `ctor` | 24 / 0 | 0 / 0 | 1 / 0 |
| `conv` | 0 / 0 | 0 / 0 | 0 / 0 |
| `copy` | 85 / 1 | 11 / 0 | 58 / 1 |
| `callee` | 32 / 57 | 0 / 0 | 9 / 3 |
| **total** | **225 / 531** | **13 / 0** | **88 / 141** |

Not judged, counted apart: 6534 sites on a type built from a type variable (`direct=0`; std 1285, src 2388, tests 2861), 15 `callee` sites with a compound argument (`indirect`) and 18 unary operators whose operand's type the trial had not resolved (`untyped`).

src prints no `op`, `field`, `ctor` or `conv` line: its generic signatures are bounded by `Clone`,
`Trait`, `Iterator`, `Drop`, `Send`, `Copy`, `Display` and the like, none an operator trait, and their
bodies reach a type variable through the methods of types built from it (all 2,388 of its built-from
sites are `method`).

**`duck` candidates** (a signature with a missing-bound site): std 179 signatures (most: `std/prelude.yo` 88, `std/collections/hash-map.yo` 26, `std/collections/ordered-map.yo` 14, `std/collections/btree-map.yo` 13, `std/spec/numeric.yo` 12); src 5 signatures (most: `src/evaluator/shared/suspension-analysis.yo` 2, `src/evaluator/async/await-analysis.yo` 1, `src/evaluator/exprs/assignment.yo` 1, `src/types/definitions.yo` 1); tests 77 signatures (most: `tests/async/combinators.test.yo` 9, `tests/algebraic-effects.test.yo` 7, `tests/async-await.test.yo` 5, `tests/async-future-parameter.test.yo` 3, `tests/closure.test.yo` 3). No `duck(...)` clause exists in std, src or the language tests, so the census prints no `duck` line; the sweep turns these signatures into bounds where a bound can say it and needs `duck` for the rest.

**Fidelity** (one probe per class and verdict; the fixture of `tests/internal/generic-bounds-census.test.yo`):

| class | probe (missing case / bounded case) | verdict |
| --- | --- | --- |
| `op`, binary, a `T` operand | `x + y` under `Eq(T)` / under `Add(T)(Output := T)` | Exact. `x > y` and `x == y` under `Integer` are `missing` until `Integer` declares `Ord` and `Eq` (question 3). |
| `op`, binary, a `&T` operand | `x == y` with no bound | Only `==` and `!=` reach the lookup: the other operators on `&T` fail the trial with E0926 first and are not counted. |
| `op`, unary | `-x` with no bound / under `Neg(Output := T)` | Exact by declared member (`neg`, `(!)`, `(~)`); the trial never resolves a unary operator on a type variable, so `resolved` is 0 there. Over-reports one shape: a `!` whose operand's type the trial had not resolved (`!woken` for a local) prints `missing` naming no type variable; the script keeps those lines out of the counts (`untyped`, 18 sites). |
| `method` on `T` | `x.clone()` with no bound / under `Clone` | Exact. A `bound` line with `resolved=0` (19 sites in std: 15 `method`, 4 `op`) is a bounded use the trial cannot resolve: a trial fix GCM-2 owes. |
| `method` on a type built from a `T` | `xs.len()` on an `ArrayList(T)` | Not judged (`direct=0`): the method's own `where` decides at its instantiation (question 2). |
| `field` | `p.count` on a `T` value | Exact: no trait provides a field. |
| `smember` | `T.default()` with no bound / under `Default`; `T.MAX` under `Integer` | Exact, except a `generic(T)` binder no parameter mentions: the trial drops its where-bounds and the line says `missing bounds=-` (such a function is uncallable: E0603 at every call). |
| `ctor` | `T(0)` under `Integer` | Exact by rule. Under-reports reach (below). |
| `conv` | `u64(x)`, with and without `Integer` | Exact by rule (question 1); reach as `ctor`. |
| `copy` | `y := x`, `x` read again after: with no bound / under `Copy` | Exact by the copy audit's judgment (under `Integer` too: it declares `Copy`). Not counted: a move, and a copy whose source is a field of a type built from a type variable (`s.v`). |
| `callee` | `needs_clone(x)` with no bound / under `Clone` | Exact since GCM-2. Before it, a plain call of a `where`-bounded function printed nothing (the per-function where table held no `generic(T : Type)` binder's bounds), so the counts below are a lower bound for this row: issues/fixed/2026-12-06-the-generic-bounds-census-prints-no-callee-line-for-a-plain-call-of-a-where-bounded-generic-function.md. |
| pattern | — | Not instrumented: not in the brief's class list. |

**Reach.** A trial abandons an expression at its first failure, so a site behind it is not seen: `x > T(0)`
prints the `>` and not the `T(0)`; the census reaches 24 of the 122 textual `T(<literal>)` sites in
std. GCM-2's diagnostic must not stop at the first site of a body.

**DESIGN QUESTIONs** for GCM-2:

1. **A numeric conversion of a `T` value** (`u64(x)`): no trait provides one, so every such site is
   `missing` by rule (0 in std, src and the tests together). Does a bound provide conversions, or do these sites take `duck`?
   **Decided (GCM-2):** a bound provides them. `UnsignedCounterpart` declares `cast_unsigned`
   (`Self` to `Self.Unsigned`, Rust's name), `to_bits_u64` and `from_bits_u64` (the receiver's own
   bits zero-extended, and truncated back); the bit and byte batteries use them and cast no type
   variable.
2. **Sites on a type built from a type variable** (6,534 sites, `method` nearly all): whether
   `xs.push(x)` needs `T`'s bounds is `ArrayList(T)`'s own `where`, decided where it is defined. The
   recommendation is that GCM-2's zero does not include them.
3. **`Integer` and the comparison operators**: `Integer` does not declare `Eq` and `Ord` (the ten
   `X(Self)` supertraits wait on a seed fix), so 51 `op` sites in std, src and the tests compare under
   `where(T <: Integer)` and count as `missing`; the count falls when GCM-1b declares them.
   **Done (GCM-2, v0.2.86):** `Integer` declares them with the other eight `X(Self)` supertraits.
4. **`copy` needs `Copy`, not `Clone`**: 134 sites in std, src and the tests pass a `T` by value where the signature
   declares `Clone`, `Eq`, `Ord` or a marker (Risk 3). Passing by value is a copy when the source is read
   again; GCM-2 decides whether those signatures take `Copy` or the parameter takes `&T`.

**Cost of `check ./src`** (instruction counts are the measure: two seed runs on one tree repeat to
1.2e-7. The wall column follows the box's load: the base stage 1's row ran on a much quieter box than
the two rows of this stage 1. One run per stage-1 binary.):

| compiler | tree | instructions | wall |
| --- | --- | --- | --- |
| seed v0.2.84 | v0.2.84, before the `Integer` redesign | 7,591,056,746,793; 7,591,057,692,420 | 2715 s; 2825 s |
| seed v0.2.84 | batch-1 union with this census, knob off | 7,639,430,083,040 | 2482 s |
| base stage 1 (`001e9ae2d`) | this tree, knob off | 6,434,437,353,180 | 1241.916 s |
| this stage 1 (`a57aff7f8`) | this tree, knob off | 6,434,426,143,163 | 2205.568 s |
| this stage 1 | this tree, knob on | 6,450,065,277,199 | 2414.371 s |

The `Integer` redesign, measured with one compiler (the seed) on two trees: +0.637% instructions. The
second tree is the batch-1 union, which carried the redesign together with every other batch-1 row and
this census, so the number is the union's and not the redesign's alone; the redesign on its own was not
measured. The knob, off: 11.2 million instructions fewer than the base's stage 1 on the same tree, 0.0002%
(noise); on: +0.243% against the same binary with it off.

`yo build` compiles with `--optimize 2` (`build.Optimize.ReleaseSafe`), so the seed and every stage-1
binary here is the `-O2` build; the `-O0` pair of Risk 2 would be two more two-hour builds each way and
was not run.

### GCM-2 progress

std, first pieces (v0.2.86): the HashMap, HashSet and OrderedMap iterator, entry and key/value view
constructors declare the `K <: (Eq(K), Hash)` their map field's constructor requires; every impl over
`Rc(T)`, `Arc(T)` and `ArcWeak(T)` declares the payload's `Escapable`; std's 112
`T(<literal>)` code sites are `T.from_int_literal(<literal>)`; the batteries convert through
`UnsignedCounterpart` (question 1). `Integer` declares its ten `X(Self)` supertraits (`+ - * / %`,
`& | ^`, `Eq(Self)`, `Ord(Self)`) and `SignedInteger` declares `Neg(Output := Self)` (question 3, on
the v0.2.85 seed): std's `op` missing sites go from 61 to 0 (all missing sites 242 to 181, signatures
193 to 152). The 61 sites are now `bound`, 60 of them with `resolved=0`: the trial still cannot resolve an
operator through `Integer`'s supertraits (66 such `op` sites in std), the trial fix GCM-2 owes.

Not reachable by bounds: eight shapes the census prints `missing` for bounded code
(`issues/fixed/2026-12-07-the-generic-bounds-census-reports-bounded-sites-as-missing.md`: a lent operand,
a `.*` operand of a borrowing operator, a moved-and-reassigned accumulator, an applied trait such as
`Eq(K)` at a callee, a type variable reached through the receiver's own field type, a binder only an
`Impl(Fn ...)` parameter mentions, a future captured by an `io.async` closure and awaited once, an associated-type binding read as a type variable), and the calls between the integer batteries' blanket impls
(`issues/fixed/2026-12-07-does-a-blanket-impl-entailed-by-a-bound-provide-its-members-to-a-generic-body.md`).
std's zero waited on those census fixes, which are src's: the warning's PR fixed the applied trait,
the `Impl(Fn ...)`-only binder and the blanket impls, and the other shapes are copies or `direct=0`
receivers, which the census lists and E0634 does not warn
(`issues/2026-12-08-the-generic-bounds-census-lists-copies-and-type-variables-of-built-receivers-in-bounded-code-as-missing.md`).

## The warning (GCM-2, v0.2.86)

The census's hooks are the check. `check`, `compile`, `build` and the LSP run it
(`generic_bounds_check_on()`, `src/evaluator/utils.yo`); `yo test` does not, and
`YO_DEBUG_GENERIC_BOUNDS=off` turns it off. Each site below is warning **E0634**
(`E_GENERIC_BOUND_MISSING`), which never changes the exit code and is the error of GCM-3:

- a `missing` site whose receiver is one of the trial's own binders (or a trait's `Self` in its
  own body): `op`, `method`, `field`, `smember`, `ctor`, `conv`; the message names the binder and
  its declared bounds, and the help the bound that provides the use when one trait does
  (`Add(T)(Output := T)` for `+`, `Eq(T)`, `Ord(T)`, a named trait in scope that alone declares the
  member), or `T.from_int_literal(...)` with `FromIntLiteral` for `T(<integer literal>)`;
- a `callee` site whose callee's bound the caller's bounds do not entail, for a plain call and a
  call through the method path alike (the callee's where-traits are its per-function table entry,
  which held no `generic(T : Type)` binder's bounds before GCM-2: the census's missing `callee`
  class);
- `duck` contagion: a checked type variable passed to a callee's `duck(...)` binder;
- a member two blanket impls provide (`verdict=ambiguous`).

Not warned: the `copy` class (the census's alone, below); a type built from a type variable
(question 2's recommendation); a type variable that is not one of the trial's binders (a struct
constructor's `V` reached through a field's type, an associated type a `where` binds).

**Decisions taken here.**

- **One code**, `E0634`, for the missing bound and for `duck` contagion: both say the body uses `T`
  beyond what its signature declares.
- **The `copy` class waits.** The copy audit's judgment over-reports four shapes (a lent operand,
  a `.*` comparison, a reassigned or disjoint-arm move, a closure's own capture), so a copy is
  counted by the census and not warned; making it a warning (and in GCM-3 an error) needs that
  judgment fixed first.
- **Blanket impls** (the 2026-12-08 verdict on
  `issues/fixed/2026-12-07-does-a-blanket-impl-entailed-by-a-bound-provide-its-members-to-a-generic-body.md`):
  a member of a blanket impl over a bare type variable, every `where` bound of which the declared
  bounds entail, is a bound use (`verdict=bound via=impl@<site>`), and such a trait impl entails its
  trait (recursively, depth 8). Visibility is registration order: the impl counts once its module has
  loaded, so an impl only in a caller's module does not. A `duck` blanket impl provides nothing.
  The inherent overlap it exposes is
  `issues/fixed/2026-12-08-two-inherent-blanket-impls-may-define-one-member-and-a-concrete-member-may-shadow-a-blanket.md` (S2, fixed in GCM-3, below).
- **An applied trait entails by its members**: the declared `Eq(K)` entails a callee's `Eq(K)`.
- **The LSP publishes the document's coded warnings** (E0634); the uncoded families stay the CLI's.
- **`yo fix --generic-bounds`** (`src/fix-generic-bounds.yo`) writes each bound the warning names
  into the `where(...)` of the `fn(...)` or `impl(...)` that declares the binder, rewrites
  `T(<literal>)`, adds `duck(T)` for contagion, and reports the rest (rc 1).

## The error (GCM-3, v0.2.87)

E0634 is an error. Nothing else about the check changed: the same hooks, the same classes (the
`copy` class still the census's alone), the same messages and helps.

- **The trial goes on past it.** `_gbc_error` (`src/evaluator/utils.yo`) does not throw: a trial
  swallows what it throws, and the rule is that every site of a body is reported. It records a
  coded Error diagnostic in a deferred-error stash (`emit_deferred_error`, `src/diagnostics.yo`),
  deduped by span and message. `mm_eval_entry_exprs` (`src/module-manager.yo`) takes the stash when
  the entry's evaluation ends and fails the entry with it, ahead of the evaluator's own error if
  there is one, on both channels (the rendered text and the typed diagnostics). The env and ctx are
  kept, so the LSP still serves hover from the failed document. A watch round's revalidation
  (`mm_revalidate_apply`) reports the stash as its failures.
- **Where it runs:** `check`, `compile`, `build`, `test` (its compile children, and its in-process
  batches) and the LSP; not `verify`, `doc` or the other subcommands. It covers every module the
  program reaches: std's and a dependency's sites are errors too (the warning's std and cache
  filter was the warnings channel's, which E0634 no longer uses). The LSP publishes it as an error
  through the typed channel; its coded-warning path and `set_warnings_enabled(true)` in the LSP arm
  are deleted.
- **No switch:** `YO_DEBUG_GENERIC_BOUNDS=off` is deleted (no deprecation window: the plan named no
  knob that stays). `YO_DEBUG_GENERIC_BOUNDS=census` stays: it is the census instrument
  (`scripts/soundness/generic-bounds-census.sh`), and prints its lines beside the errors.
- **`yo fix --generic-bounds`** records each site for the rewrite instead of raising it, so a file
  with missing bounds still evaluates for the fix.
- **The inherent blanket-impl overlap** (the S2 above) is fixed first: an inherent blanket impl over a
  bare type variable may not define a member that (a) another such impl defines when one impl's
  bounds entail the other's, (b) a concrete inherent impl of a type it covers defines, in either
  order, or (c) one of its own `where` traits or their supertraits declares; each is E0612
  (`_check_inherent_blanket_coherence`, `_check_concrete_inherent_coherence`,
  `src/evaluator/values/impl.yo`). Rule (a) is narrowed from "whatever the bounds": std's `Iterator`
  and `Stream` combinators are two inherent blanket impls over unrelated bounds that both define
  `map` (`std/async/stream.yo`), and a type may be both. Such a call is ambiguous at the use, never
  the first-registered impl's member: a concrete receiver that meets both bounds is E0616 naming both
  impls (`_select_matching_overload`, `inherent_blanket_providers`), and a generic body whose bounds
  entail both is E0634 `ambiguous` (the Fable consult `BLANKET_IMPL_BOUNDS` §3, amended 2026-12-10). Moving
  `Stream`'s combinators to a `StreamExt` trait would restore registration-time coherence
  (`plans/backlog/STD_RUST_ALIGNMENT.md`). The `ambiguous` verdict also stays for two blanket TRAIT
  impls whose traits declare one member name.
- **An overload candidate's trial reports nothing of its own.** A `Call` tuple's candidates and a
  method's are tried on clones before the real call; each trial's sites are rolled back
  (`gbc_mark`, `gbc_rollback_to`), so a rejected candidate's are not errors and an accepted one's
  are raised again by the real call. A candidate whose trial recorded a site is one the body's bounds
  do not admit, and it is chosen only when no other candidate applies: `~x` under `T <: BitNot`
  dispatches to `bit_not`, not to `comptime_bit_not` (whose `_Self <: (Comptime, ComptimeBitNot)`
  the body does not declare).
- **A closure trait entails the one it serves:** a bound `F <: FnMut(A) -> B` provides a callee's
  `F <: FnOnce(A) -> B` (`fn_trait_base_serves`, same arity).
- **A parameterized where clause of a blanket impl's own binder is judged**
  (`_param_clause_holds`): `where(T <: Eq(T))` was stored with the binder-specific trait id and was
  never met (issues/fixed/2026-12-07-a-blanket-impl-whose-where-names-a-parameterized-trait-of-its-binder-is-never-met.md).
  The prelude's `Equivalent` and `Comparable` identity impls were `duck(T)` until `SEED_VERSION`
  carried the fix; Generation B gives them `where(T <: Eq(T))` and `where(T <: Ord(T))` (below).
- **GCM-2's rule stands: a `duck` blanket impl provides nothing to a checked body**
  ([VERDICTS-107](../verdicts/VERDICTS-107-gcm3-duck-blanket.md)). In v0.2.87 the prelude's two
  identities were `duck` behind a seed bridge scoped to `std/prelude.yo`: without it, `HashMap`'s and
  `BTreeMap`'s own `K`-keyed lookups (`Q := K` into `where(Q <: Equivalent(K))`) lacked
  `K <: Equivalent(K)`, 18 E0634 sites in std. Generation B deleted the bridge.
- **Cost:** `check ./src` 6,370,055,250,170 → 6,442,515,356,278 instructions (+1.14%), `check ./std`
  287,378,066,640 → 291,649,072,037 (+1.49%): a stage 1 of develop `231ff12e0` (which already runs the
  check, as a warning) against one of GCM-3 `54d5b5a6c`, both built by the v0.2.86 seed. Accepted
  (VERDICTS-107 §6); an attribution profile is owed by Generation B. Allocation calls of
  `check src/main.yo` (the work ratchet) rose 6,107,833,527 → 6,344,182,903 (+3.9%), past the ratchet's
  ceiling. A sampling allocation profile put about 209M of the +236M in `inherent_blanket_providers`, which
  copied the whole unit-key generic-impl bucket for every method call with two inherent candidates.
  `_inherent_blankets_defining` now tests the entries in place, and the count on develop `db07e2db7` went
  6,348,439,284 → 6,130,701,774. The instruction profile is still owed.
- **Still open, not GCM-3's:** a bounded use the trial cannot resolve (`bound` with `resolved=0`,
  a member of a blanket impl among them) stops the body's trial there, so a missing site after it in
  the same expression is not reached; the copy class (above).

## Generation B (v0.2.88)

The first GCM piece on the v0.2.87 seed (`plans/backlog/SEED_VERSION_AUTOMATION.md`, "the prelude's identity impls
take their bounds"), merged before GCM-4.

- **The identities take their bounds:** `impl(generic(T : Type), where(T <: Eq(T)), T, Equivalent(T)(...))` and
  `where(T <: Ord(T))` for `Comparable`. `std/` has no `duck(` left. A body generic over a map's key type entails
  `K <: Equivalent(K)` through its own `Eq(K)`; a body that names `Equivalent(K)` and declares no `Eq(K)` is E0634 at
  its definition, no longer an instantiation-time failure inside the prelude's identity body (VERDICTS-107 F6, F9).
- **The seed bridge is deleted:** `g_gbc_duck_bridge`, `gbc_note_duck_impl`'s `bridge` parameter and
  `_impl_in_prelude`. `_gbc_blanket_is_duck` is GCM-2's predicate again.
- **E0634 spells a parameterized trait as written** (`issues/fixed/2026-12-10-e0634-names-a-trait-constructors-bound-by-its-member-set.md`):
  `this call needs \`K <: Same(K)\` (the callee's \`Q <: Same(Q)\`)`, not `{same}`. The trait mint records its
  constructor's written name by trait id (`register_trait_ctor_head`, beside `register_trait_type_args`);
  `_gbc_applied_text` spells `Head(args)(assoc := T)`, the caller's half through the call's bindings.
  `yo fix --generic-bounds` writes that spelling.
- **Cost:** `check ./src` 6,449,798,069,387 → 6,436,828,829,028 instructions (−0.20%), `check ./std`
  290,598,729,434 → 291,021,402,336 (+0.15%): a stage 1 of develop `bf7cca380` against one of `33e9a867e`, both built
  by the v0.2.87 seed. `_param_clause_holds` on every identity match costs nothing measurable. VERDICTS-107 §6's
  attribution profile was recorded (`perf record -e instructions:u` of `check ./std`), but a stage-1 binary's symbols
  are hash-mangled (`__yo_fs_<n>`, `yo_id_<n>`) with no map back to Yo names, so the bounds-check, coherence and
  overload-trial shares could not be read off it; with Generation B's delta inside ±0.2% the action threshold
  ("one site carries more than half of the delta") has nothing to act on, and the item is closed with these numbers.

## GCM-4 (v0.2.88)

The contracted-member slice ([`LEXICAL_HANDLERS`](../backlog/LEXICAL_HANDLERS.md) LH-1, §7.2). A generic body's method call
that one trait member answers through a bound is the same member for every instantiation (the rule above), so a
contracted body is proved against the member's contract once, in its own task.

- **The record:** the method dispatch (`_find_receiver_method_of`, `src/evaluator/calls/function.yo`) records a call
  on a type-variable receiver, or on a `Dyn(Tr)` one, that a single trait member with a clause answers
  (`BoundMemberCall`, `src/evaluator/builtins/contracts.yo`: the trait, the member, its function type, its
  parameter labels and return label), keyed by the callee node.
- **The clauses at the call:** after the abstract trial, `prepare_bound_member_contracts` evaluates the trait's
  clauses at each recorded call, the member's parameters unknowns of the call's types (the receiver a type
  variable of the body), and stashes them as the call's `CallsiteContracts`; a concrete body's stash takes the same
  path for a `Dyn` call (`_stash_bound_member_contracts`). A `requires` that does not evaluate leaves the call
  unstashed: the walk reports it, a precondition is never skipped.
- **The walk:** `_bound_member_call_term` (`src/verifier/vc.yo`) proves each `requires` with the member's parameters
  bound to the arguments, rebinds each argument the member may write (a `&mut` parameter, the receiver included) to
  a fresh term that `old(...)` reads before the call, and assumes each `ensures` over a fresh result bound to the
  member's return label. No implementation is read; each `impl` answers in its own tasks (the variance and
  inheritance tasks). Since DEFAULT_ON_VERIFICATION.D18 the frame of a call is its `&mut` arguments: a
  member call rebinds only its `&mut` arguments. A trait object behind a
  reference is an uninterpreted sort, like a boxed one.
- **A clause that does not evaluate is reported** (VERDICTS-114
  F3): a generic function's clause is soft-evaluated at its own types, and one that fails was dropped, so a
  function whose only clause read a supertrait's member through a subtrait bound was `ok — no obligations`. The
  failure now rides the task (`VerifyTask.clause_failure`) and the driver reports `subset-error` with the error;
  `tests/spec/fixtures/negative/generic-supertrait-clause-false.yo`. Since v0.2.94 that clause evaluates, and a clause
  that uses a member no bound provides is E0634, so no fixture reaches the report any more.
- **What stays outside:** a member whose trait declares no clause; a `duck(...)` body, now reported as "checked at
  each instantiation, not proved at its definition" instead of an untyped body; laws a bound states without a
  member call; a struct handler (the struct subset, S5).
- **Tests:** `tests/spec/fixtures/valid/generic-bound-member.yo` (a performer over `C <: Clock`, the same over
  `&Dyn(Clock)`, two `&mut` operations where the second's `requires` follows from the first's `ensures`, the
  installer), `negative/generic-bound-member-false.yo` (an `ensures` the member does not give; a call outside the
  member's `requires`), `negative/generic-duck-performer.yo`, and three tests in
  `tests/internal/verifier-generics.test.yo`.

## Risks

1. **The trial is not a checker yet.** GCM-1 must make it exact both ways (the silent cases, the
   false failures, rigid binders) before any diagnostic is shown. The kept `dg`/`dgc` errors of
   `TYPE_SYSTEM_SOUNDNESS.md` Phase 6 stop being legitimate deferrals: each becomes a bound, a trial
   fix or a `duck`.
2. **The `Integer` redesign is in the hottest file.** 104 literal sites and seven blanket impls in
   `std/prelude.yo`, on the compiler's own hash path. Measure `check ./src` at `-O0` and `-O2`.
3. **Copy becomes a bound.** Members that copy an element out are instantiation-time E0901 today;
   under the rule they need `Copy` at the definition. This class may reshape std APIs.
4. **`duck` may spread through contagion.** The census decides; if more than a handful of std
   signatures need it, revisit refining bounds inside a compile-time `(T <: Tr)` arm.
5. **The `tests/` sweep is the long pole**, not std. Size it in GCM-1 and raise it then.
6. **Bound verbosity** (`Add(T)(Output := T)`): accepted. Explicit beats cheap.

## Related records

- `issues/fixed/generic-trial-degrades-a-failed-evaluation-to-unit.md`: the trial's silent cases and false failure (GCM-1's fidelity work).
- `issues/fixed/2026-12-04-the-verifier-does-not-fold-a-static-trait-call-with-compile-time-arguments.md`: the verifier fold that gated `std/spec`'s move to `from_int_literal` (fixed in GCM-1a).
- `issues/fixed/2026-12-05-an-operator-impl-on-a-primitive-receiver-is-lowered-as-the-c-operator-not-its-body.md`: codegen lowers a primitive operator by its symbol, so an operator body on a primitive receiver never runs (GCM-1b's shift bodies call the builtin and agree with it).
- `issues/fixed/2026-12-05-an-impl-above-the-impl-of-its-supertrait-is-e0602.md`: why the ten `Integer` impls stay below the impls their supertraits need.
- `issues/questions/2026-12-04-should-a-spec-equality-on-a-type-variable-agree-with-a-hand-written-eq-impl.md`: `==` on an opaque type variable in a spec.
