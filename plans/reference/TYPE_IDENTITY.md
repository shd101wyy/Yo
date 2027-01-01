# Type identity: when two types are the same type

**Status:** DECIDED and IMPLEMENTED 2026-09-25 (Phases 3.1, 3.2, 3.4, 3.5 and 3.6 of
`plans/backlog/TYPE_SYSTEM_SOUNDNESS.md`; the invariant relation split out 2026-09-26, Phase 3.8). The
code is `src/types/compatibility.yo` (`are_types_compatible_exact`, `are_types_compatible_invariant`
and `are_types_compatible`) and the CTFE memo in
`src/evaluator/calls/comptime-fn.yo` (`_ctfe_args_equal`, `_ctfe_types_era_equal`).

## Two relations, two jobs

The evaluator asks two different questions about a pair of types, and before this decision it
answered both with rules that were looser than either question:

| Relation | Asked by | Question |
| --- | --- | --- |
| **identity** (`are_types_compatible_exact`) | `Type.eq`, the CTFE instantiation memo, the specialization cache | Are these one type? Would codegen give them one C type? |
| **flow** (`are_types_compatible`) | argument checks, annotations, assignment, returns | May a value of the first type be used where the second is expected? |
| **invariant flow** (`are_types_compatible_invariant`) | a pointee inside flow, a receiver against a method's `*(Self)`, a closure body against its declared result | Flow with no coercion that changes a representation |

Invariant flow differs from identity in one rule: a `Dyn` satisfies a SomeT whose bounds its
traits cover (and the reverse). That is flow, not identity. Until 2026-09-26 the pointee position
and the identity callers shared one "exact" mode, so identity inherited it: an unconstrained `T`
was "exactly" `Dyn(ToString)`, and the specialization cache handed `Option(Dyn(ToString)).is_none()`
the prelude's hard-generic `Option(T)` spec, which codegen never emits
(`issues/fixed/option-of-a-trait-object-never-emits-its-inherent-methods.md`). A resolved SomeT
still stands for its resolution under both relations, because codegen's `type_key` keys a resolved
SomeT in an argument slot by its resolution (`_tk_resolve_arg_slot`), and identity must agree with
it. The resolution itself is Phase 3.7's to retire.

Identity must be an equivalence relation that agrees with codegen's type key
(`src/types/type_key.yo`): when identity says two types are one, the memo hands the second
question the first answer, so a false "same" is a miscompile, not a missed optimisation. Flow is
identity plus a short, listed set of coercions.

## Identity, per variant

**Nominal** variants are the same type only when they come from the same declaration:

| Variant | Identity |
| --- | --- |
| `struct` with a name, `newtype`, `ref(struct ...)`, `atomic(struct ...)` | the same declaration (id), and pairwise-identical type arguments for an instantiation. A named declaration is never identical to an anonymous record, however alike the fields. "Named" is the declaration's `::` binding (`type_binding_name`), not the `name` field: a recursive struct's self-shell resolves to a registry final built before the binding stamped its name (`_struct_decls_differ`, `issues/fixed/2026-11-28-two-same-shaped-recursive-structs-share-one-generic-instance.md`) |
| `enum` with a name | the same declaration, identical recorded type arguments, and identical variant payloads. The id decides nothing: each constructor call mints a fresh id per instantiation (`stable_type_id`), and substitution keeps the id it rewrites, so `GKind(T)` at `T := i32` carries the definition-era id while `GKind(i32)` carries its own |
| `union` | the same declaration (a union's name is its id) and identical fields |
| trait | the same trait id; trait ids carry their module (`issues/fixed/trait-ids-omit-the-module-so-two-traits-can-share-one-id.md`) |

**Structural** variants are the same type when their parts are:

| Variant | Identity |
| --- | --- |
| anonymous record (`struct(x : i32)` as an expression, `{ x : ... }`) | the same kind (value, `ref`, atomic, `newtype` are four kinds), the same field labels in order, identical field types |
| anonymous `enum(...)` | the same variant names in order, identical payloads |
| tuple | the same arity, **the same labels**, identical field types |
| function | the same generic count and arity; identical parameter and result types, binders corresponding by position; the same mode for every parameter (`inout`, `own`, plain) and for the result (`-> inout(T)`); identical implicit (`using`) parameters, labels included |
| array | identical element type and length (a generic `U : usize` length matches any length) |
| pointer | identical pointee |
| `Dyn(...)` | **the same trait set**: every trait on each side is on the other side |
| SomeT | the same lineage: equal name and frame level, or binders that correspond inside two function types being compared. A **closure identity** (a resolved, non-`Future` `Impl` annotation wrapper, such as `(k : Impl(Fn() -> unit))` resolved to k's capture struct) is its resolution instead: every copy of one closure's wrapper is one type, and two closures are two types (`is_bound_closure_identity`, `issues/fixed/a-container-of-a-closure-type-does-not-compile.md`) |
| extern opaque (`ExternOpaqueT`) | the same C spelling: two bindings of `FILE` (an `extern("Yo", FILE : Type)` and a `c_include` member) are one type; `FILE` is not `fpos_t`, and no `Dyn` or type parameter is either |
| `never` | only `never` |

### Recursive types

A recursive declaration refers to itself through a self-shell (an empty enum or a fieldless
struct) that the finals registries resolve to the final its constructor registered
(`src/types/creators.yo`). Payload identity is read through that self-reference coinductively,
and two rules make it hold (VERDICTS-77):

- **Substitution commutes with the back-edge.** For a recursive instance `N` and a substitution
  `σ`, the self-reference inside `σ(N)` denotes `σ(N)`. `substitute` maps a shell to a copy that
  carries, in its `type_arguments` slot, the images of its final's recorded type arguments
  followed by the images of the final's free type variables those do not mention, and registers
  the substituted final for that list once (`g_shell_subst_finals`). The list covers every free
  variable, so two substitutions that agree on it give one type, and two that differ give two.
- **A key never reads the printed type.** `type_to_string` names a struct or a union by its
  name, and two declarations may share one. `_key_of_parts` (`src/types/type-key.yo`) gives each
  type without a declaration of its own its form and the keys of its parts; it lists the kinds,
  so a new one does not compile until it has a key
  (`issues/fixed/2027-01-01-two-unions-of-one-name-are-one-c-type.md`).
- **An evaluation-minted id never decides identity.** A substituted copy and the constructor's
  own instance are one type: `type_key` renders a recursion cut (and an enum past its depth cap)
  as the declaration identity and the keys of the instance's type arguments, never as the id.
  Only a recursive declaration (one that names `Self`) is a node of the cut: a non-recursive
  instance met twice on one path sits around a recursive type, and the recursive type inside it
  is where the key cuts, whichever presentation the walk entered through.

## Flow: identity plus these coercions, and nothing else

Flow is directional: `are_types_compatible(actual, expected)` asks whether a value of type
`actual` may be used where `expected` is required, and every caller passes the pair in that order
(`Type.is_compatible_with(A, B)`: A flows into B). A caller that passes (expected, actual) turns
every coercion below around (`issues/fixed/the-flow-relation-is-called-with-its-arguments-reversed.md`).

- The comptime literal family: `comptime_int` into any integer type it fits, `comptime_float`
  into a float type, `comptime_str` into `str` and `String` positions that accept it.
- A SomeT resolves: a concrete type flows into an unresolved type parameter that it satisfies,
  and, symmetrically, an unresolved type parameter flows into a concrete type that satisfies its
  bounds (call sites pass `(param, arg)` as often as `(arg, param)`). A resolved SomeT stands for its
  resolution. An extern opaque type is not a SomeT: no type-parameter rule reaches it.
- A C scalar (a `bool`, a number, a C integer type) flows into an extern opaque type by value, as
  C value-initialization does (`atomic_bool`'s cell is built as `Self(false)`). The coercion is an
  initialization rule for the slot the caller named and does not compose into a compound type:
  `Option(u64)` is not `Option(FILE)`, and `G(u64)` not `G(FILE)`; pointers to an extern opaque
  were always exact.
- A recursive struct's self-shell stands for its final.
- An anonymous record flows into a named struct of the same kind with the same field labels and
  compatible field types (`r := { x : i32(7) }; (a : A) = r;` for `A :: struct(x : i32)`).
  Different labels, a different count or a different kind is a type error.
- A tuple literal flows into a labelled tuple of the same arity: tuple labels are not compared
  for flow.
- Function types flow only between the same parameter modes: a `fn(inout(x) : i32)` is not a
  `fn(x : i32)` in either direction, an `own(x)` parameter is not a borrowing one, and the
  implicit parameters must agree. The one exception is an impl member's receiver, whose form is
  free (`self : Self` implements a trait's `inout(self) : Self`); see `_with_receiver_mode_of`.
- `never` flows into every type (Phase 3.6): a diverging expression fits any slot, and a `cond`/
  `match` arm of type `never` does not constrain the join. Nothing but `never` flows into `never`.
- A generic enum's instantiation reconstructed without its name (an empty-name copy the
  evaluator makes internally) flows into the named one when their variants agree.

What flow no longer accepts:

- an empty name as a wildcard: `struct(y : bool)` is not an `A :: struct(x : i32)`, and
  `enum(Blue)` is not an `E :: enum(Red, Green)`;
- an equal name as proof: two modules' `P` with different fields are two types;
- an equal name and an equal shape: two `::`-named `struct` or `newtype` declarations are two types
  whatever their names and fields, so one module's `Token :: newtype(_v : u64)` is not another's
  (`_named_struct_decls_differ`,
  `issues/fixed/2026-12-17-two-same-named-same-shaped-struct-or-newtype-declarations-in-two-modules-flow-into-each-other.md`);
- a `newtype` or a `ref` object in place of an anonymous value record, and the reverse;
- a union by name alone: its fields are compared.
- a `Dyn` with a different trait set, in either direction: `Dyn(A, B)` is not a `Dyn(A)` (no
  implicit upcast, Phase 2.7: the vtables differ, so the conversion is the explicit
  `upcast(d, Dyn(A))` of Phase 2.8) and `Dyn(A)` is not a `Dyn(A, B)`. The trait list is a set:
  every `Dyn` is built in one canonical order (`t_dyn`), so `Dyn(A, B)` and `Dyn(B, A)` are one
  type to flow, identity and codegen.

## Why the CTFE memo needed this

The memo reused an instantiation whenever its arguments were exactly compatible. With the loose
relation, `Type.eq(A, B)` returned whatever an earlier `Type.eq(struct(x : i32), struct(x : i32))`
had returned, and `Wrap(A)` received the `Wrap(struct(x : i32))` instance without `A`'s methods
(`issues/fixed/ctfe-memo-merges-an-anonymous-struct-with-a-named-struct.md`). The memo's own
raw-id fast paths had the same flaw one level down: `substitute()` keeps a generic declaration's
id on every instantiation, so equal ids decide identity only when the recorded type arguments
agree too (`issues/fixed/ctfe-memo-shared-struct-id-fast-path-smell.md`).

## Open

- A declaration's id no longer depends on its row and column (Phase 3.3: `_anchored_position`
  keys it by the enclosing top-level statement's label), but it still carries the module stem,
  so moving a file into another directory renames its C types.
