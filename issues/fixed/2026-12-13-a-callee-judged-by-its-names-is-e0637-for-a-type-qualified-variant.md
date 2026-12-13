# A callee judged by its names is E0637 for a type-qualified variant

**Severity:** S2: a valid program is rejected. An observer whose implementation calls a helper of another module fails with E0637 when the helper builds a variant of an enum qualified by it — `Option(i64).Some(x)`, `Option(i64).None`, `Result(i64, i64).Ok(n)`, a user generic enum's `Maybe(i64).Just(n)`, a non-generic `Shape.Circle(..)` — or applies a user type constructor (`Pair(i64)(..)`), because the by-name walk that judges the helper does not resolve the enum those names qualify. The same qualified form inside a generic `impl` member's body (`Option(T).Some(x)` for the member's own type binder `T`) fails the same way, and through a prelude generic member (`n.checked_add(i64(1))` reaching `Option(T).Some`) the whole chain is E0637.

Found on `d6654ea35` (the `v0288/lh2rss` fix tree) on 2026-12-13, by the lane's differential check against develop's CI stage-2 binary of `913dfa6b2`: probe `p13-variant.yo` and corpus programs `xp-07.yo` and `xp-14.yo` read `DIFF` where the branch is expected to agree with develop, and the failure reproduces with the branch's own stage-1 binary (`~/Workspace/Yo-wt/v88-lh2rss-logs/s1-d6654ea35`, sha256 `4fa4cd7a…`). `990eb69ac` added `_observer_is_a_variant` to fix the non-generic form; the generic-enum and type-application forms were the residual. The two rounds below are the coordinator's commits after that (`d3a4e2efb`, `c9884171b`).

## Reproducers

The `tests/cli-cases/` fixtures below are each a complete program with `main`:

| Shape | Fixture | Helper |
| --- | --- | --- |
| `Option(i64).Some(x)` built in another module (q17) | `an-observer-calling-an-impure-function-is-e0637/fixture/by-name-generic-variant.yo` | `variant-helpers.yo`'s `some_int` |
| `Result(i64, i64).Ok(n)` where the helper's signature names no enum (q24) | same case, `by-name-result-variant.yo` | `variant-helpers.yo`'s `ok_int` |
| a chain into a generic `impl` member that builds `Option(B).Some(..)` (`.map(..)`, q21/p3-list) | same case, `by-name-map-member.yo` | `variant-helpers.yo`'s `mapped` |
| a prelude generic member building `Option(T).Some(..)` (`n.checked_add(i64(1))`, q22) | same case, `by-name-prelude-member.yo` | `variant-helpers.yo`'s `checked` |
| a user generic enum's variant through its constructor (`Maybe(i64).Just(n)`, f2-5) | same case, `by-name-user-generic-variant.yo` | `variant-helpers.yo`'s `just` |
| a non-generic enum's variant with an argument (`Shape.Circle(..)`) | same case, `by-name-enum-variant.yo` | `variant-helpers.yo`'s `circle` |
| a user type constructor applied to its arguments (`Pair(i64)(..)`, q20) | same case, `by-name-type-application.yo` | `variant-helpers.yo`'s `pair` |

The minimal probes are `tmp/lh2rss-probe/fix/q-lib.yo` with `q-main-NN.yo` in the coordinator's worktree `~/Workspace/Yo-wt/v88-lh2rss-fix` (q17, q24, q21, q20) and `tmp/lh2rss-probe/fix2/f2-lib.yo` (f2-5) and `f3-lib.yo` (f3-5).

`check` on the unfixed binary, `by-name-generic-variant.yo`:

```text
error[E0637]: Type "Bag" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'some_int', which calls '(Option(i64).Some)', which is not resolved here
   --> tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-generic-variant.yo:18:45
```

`by-name-map-member.yo` fails deeper, in the generic `impl` member the helper calls:

```text
error[E0637]: Type "Bag" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'mapped', which calls '((xs.get)(usize(0)).map)', which calls '(Option(B).Some)', which is not resolved here
   --> tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-map-member.yo:18:45
```

## Root cause

The walk that judges a body by its names (`_observer_body_violation` in `src/evaluator/builtins/contracts.yo`) meets a callee with no `ExprInfo` and asks what it is. `990eb69ac` made `_observer_is_a_variant` accept `E.member(..)` when `member` was a variant of an enum the walked function's signature named: `_observer_note_enums` collected the signature's enum types and `_observer_enums_have_variant` compared the receiver's path head to `EnumT.name`. That fixed the non-generic form only. Two rounds then closed the rest:

- **Round 1 (`d3a4e2efb`), the type-qualified non-generic variant and a type application.** Three things the walk failed closed on. (a) `Shape.Circle(x)` where `Shape :: enum(..)` is a module-level binding the signature does not name: `_observer_receiver_is_a_variant_path` now resolves the head in the walk's environment, which binds it to the enum (a parameter spelled like the head stays a value). (b) A signature slot can hold a shell, a snapshot taken before the enum's variants existed, so `_observer_type_has_variant` reads the variants of its final form (`resolve_enum_shell`). (c) A type application met as a call — `Option(T).None`'s receiver, the callee `Pair(i64)(..)` — is a name the environment binds to a type, or to a function whose result is a type (`_observer_is_type_former`); `_observer_is_a_type_application` treats it as a compile-time application and no longer judges the type constructor's body. `YO_DEBUG_OBSWALK=1` prints what the walk knew when it still cannot resolve a callee.
- **Round 2 (`c9884171b`), the generic shape.** An enum a type constructor mints carries an EMPTY `name` (`Option(i64)`'s `EnumT.name` is `""`), so `_observer_enum_is_named` could never match `Option`, and the signature's `enums` held a shell whose `variant_names` was empty. The resolution missed both ways. `_observer_enum_ctor` (`src/evaluator/builtins/contracts.yo`) maps an enum to the `func_id` of the type constructor that produced it — by the enum's own id (`lookup_enum_cfid`), else by the id of the final a shell resolves to (`resolve_enum_shell`). `note_enum_cfid_variants`/`enum_cfid_has_variant` (`src/value.yo`) record and ask the variants of the enums each constructor produced; `evaluate_comptime_fn_call` (`src/evaluator/calls/comptime-fn.yo`) notes them where it already registers the constructor. `_observer_receiver_is_a_variant_path` then resolves a path head that is a type constructor (a call of it, `Option(i64)`/`Option(T)`) to the constructor's whole variant set — the walk cannot apply `Option` to a binder `T` of its own, and a variant list does not depend on the argument — and an enum the walked function's signature names that was produced by that constructor.

The `i64(self.n)` conversion is NOT one of these rounds: it is fixed by the lane's own `ca519980e` (`_observer_names_a_type`), the same change that made the ratchet fix (`issues/fixed/2026-12-13-a-generic-impls-observer-member-is-e0637-for-a-conversion.md`). `generic-impl.yo` is rc=0 under UNFIXED `s1-d6654ea35` and was rc=1 on develop `913dfa6b2` (`fixtures-unfixed.txt`, `fixtures-develop.txt`).

Two supporting rules the same walk needed, both pinned by the fixtures: a parameter of the walked function that is spelled like the head is a value the call is made on, not a type (`_observer_param_slot`), and the list model's reads (`len`/`is_empty`/`get`) are known by the receiver's type, else by the callee's own `self` slot (`_observer_self_is_array_list`).

## Fix

Round 1 (`d3a4e2efb`) and round 2 (`c9884171b`) as above, both by the coordinator (GLM-5.4). Files: `src/evaluator/builtins/contracts.yo` (`_observer_type_has_variant`, `_observer_receiver_is_a_variant_path`, `_observer_is_type_former`, `_observer_is_a_type_application`, `_observer_enum_ctor`, `_observer_enum_is_named`, `_observer_enums_have_variant`), `src/value.yo` (`note_enum_cfid_variants`, `enum_cfid_has_variant`), `src/evaluator/calls/comptime-fn.yo` (`evaluate_comptime_fn_call`). The `i64(self.n)` conversion was fixed earlier, by the lane's own `ca519980e` (`_observer_names_a_type`).

## Tests

`check <fixture> --std-path ./std` from the worktree root. The "before" column is rc=1 under UNFIXED `s1-d6654ea35` (`fixtures-unfixed.txt`); the "after" column is rc=0 under FIXED `s1fix2-yo` (`fixtures-after.txt`); DEVELOP (`yo-stage2-bin` of `913dfa6b2`) is the reference a valid program must pass under (`fixtures-develop.txt`).

| Fixture | UNFIXED | DEVELOP | FIXED |
| --- | --- | --- | --- |
| `by-name-generic-variant.yo` | rc=1 `calls '(Option(i64).Some)', which is not resolved here` | rc=0 | PENDING |
| `by-name-result-variant.yo` | rc=1 `calls '(Result(i64, i64).Ok)', which is not resolved here` | rc=0 | PENDING |
| `by-name-map-member.yo` | rc=1 `calls '(Option(B).Some)', which is not resolved here` | rc=0 | PENDING |
| `by-name-prelude-member.yo` | rc=1 `calls 'Option', which calls 'Some', which is not resolved here` | rc=0 | PENDING |
| `by-name-user-generic-variant.yo` | rc=1 `calls '(Maybe(i64).Just)', which is not resolved here` | rc=0 | PENDING |
| `by-name-enum-variant.yo` | rc=1 `calls '(Shape.Circle)', which is not resolved here` | rc=0 | PENDING |
| `by-name-type-application.yo` | rc=1 `calls 'Pair(i64)', which is not resolved here` | rc=0 | PENDING |
| `by-name-list.yo` / `by-name-variant.yo` (need `resolve_enum_shell`) | rc=1 `calls '(Option(A).Some)'` | rc=0 | PENDING (coverage: pre-existing fixtures) |
| soundness: `by-name-function-value.yo`, `by-name-chain.yo`, `impure-closure.yo` | rc=1 (must stay) | rc=1 | PENDING (must stay rc=1) |

The cli case's `cmd` defect that used to hide these is fixed here: the case `an-observer-calling-an-impure-function-is-e0637` stopped at `check impure-observer.yo` (the one command that must fail) and never ran the `by-name-*.yo` checks listed after it. Each check that must fail now has its own case, whose only command is that check: `an-observer-callee-passing-a-function-value-is-e0637`, `an-observers-impure-chain-across-modules-is-e0637`, `an-observer-callee-passing-an-impure-closure-to-a-generic-method-is-e0637`, `an-observer-callee-chaining-a-map-then-unwrap-or-to-an-impure-closure-is-e0637`. Every loading fixture is a `check` in the main case before the failing one.
