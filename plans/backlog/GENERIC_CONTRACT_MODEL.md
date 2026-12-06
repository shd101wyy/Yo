# Generic bodies are checked against their bounds (the contract model)

> **Status: ADOPTED 2026-12-04, GCM-0 landed (v0.2.84).** Answers
> `issues/fixed/2026-11-04-should-a-generic-body-be-checked-against-its-where-bounds.md`
> (`plans/backlog/ADA_SPARK_LESSONS.md` §4 item 4). Owner: lane A; GCM-4 is lane E's.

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
`logic` and `lemma` bodies. A `derive` rule's quoted code is checked when spliced.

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
| GCM-1 | v0.2.85 | the check behind a census knob; counts recorded below; `Integer` declares supertraits, `MIN`/`MAX`/`BITS`, `FromIntLiteral` (below); the verifier folds compile-time static trait calls |
| GCM-2 | v0.2.86 | std and src at zero; one coded diagnostic, severity warning, on by default; `duck` enforced; `yo fix --generic-bounds` |
| GCM-3 | v0.2.87 | Generation B: the same code is an error; the warning path is deleted; docs rewritten |
| GCM-4 | v0.2.88 | the verifier's abstract scope for a generic body covers bound members (today: equality only) |
| GCM-4 (derived laws) | planned, after RM-3 | the laws of a derived impl: a derived `Eq`, `Hash` or `Ord` has a fixed meaning the verifier can assume without reading the body ([`REMOVE_MACROS`](REMOVE_MACROS.md) Q5, [VERDICTS-99](../verdicts/VERDICTS-99.md) Q6); filed as a plan item when RM-3 lands |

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
`Hash`, `Copy`, `FromIntLiteral`. The ten `X(Self)` supertraits wait for
`issues/fixed/2026-11-26-a-supertrait-clause-applying-a-parametric-trait-to-self-is-unsatisfiable.md` and a
seed carrying its fix, because the seed evaluates the prelude; if the fix misses the v0.2.84 cut,
they slip to v0.2.86. `Integer` does not require `Shl(Self)` as well: two `Shl` bounds on one `T`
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
- A contracted generic body is verified once with `T` an opaque sort; scope: equality only.

GCM-1 fills in: missing-bound sites per operation class in std, src, tests; `duck` binders needed;
`check ./src` time before and after the `Integer` redesign.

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

- `issues/generic-trial-degrades-a-failed-evaluation-to-unit.md`: the trial's silent cases and false failure (GCM-1's fidelity work).
- `issues/fixed/2026-12-04-the-verifier-does-not-fold-a-static-trait-call-with-compile-time-arguments.md`: the verifier fold that gated `std/spec`'s move to `from_int_literal` (fixed in GCM-1a).
- `issues/2026-12-05-an-operator-impl-on-a-primitive-receiver-is-lowered-as-the-c-operator-not-its-body.md`: codegen lowers a primitive operator by its symbol, so an operator body on a primitive receiver never runs (GCM-1b's shift bodies call the builtin and agree with it).
- `issues/2026-12-05-an-impl-above-the-impl-of-its-supertrait-is-e0602.md`: why the ten `Integer` impls stay below the impls their supertraits need.
- `issues/questions/2026-12-04-should-a-spec-equality-on-a-type-variable-agree-with-a-hand-written-eq-impl.md`: `==` on an opaque type variable in a spec.
