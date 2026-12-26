# `Ord`'s default `max` and `min` fail their definition-time trial when `Integer` declares `Ord(Self)`

**Severity:** S3. A swallowed definition-time trial failure: the trial of `Ord`'s default `max` and `min` bodies, applied as `Integer`'s supertrait `Ord(Self)`, fails with E0605 and is kept for call time (`site=dgc`). No program changes behaviour: every call resolves `max`/`min` on a concrete integer and checks there. It must be fixed before GCM-3 makes a failed definition-time trial an error (`plans/backlog/GENERIC_CONTRACT_MODEL.md`).

**Status:** OPEN. Found 2026-12-08 when `Integer` gained its ten `X(Self)` supertraits (GCM-2, `v0286/gcm2-integer`): the CLI case `check-generic-extern-called-with-a-callers-binder`, which runs `check` with `YO_DEBUG_SWALLOW=1` and pins every `Type mismatch for parameter` swallow, printed two new ones.

## Reproducer

Any file, checked with the tree's std (the swallow happens while the prelude is evaluated):

```yo
main :: (fn() -> unit)({});
export(main);
```

```sh
YO_DEBUG_SWALLOW=1 yo-out/x86_64-unknown-linux-gnu/bin/yo check tmp/fixme.yo --std-path ./std 2>&1 | grep -A3 'parameter "rhs"'
```

Verbatim (the `Integer` supertrait lists shortened to `…`):

```text
[anon-swallow] error[E0605]: Type mismatch for parameter "rhs":
- Expected: Self : ((Output : Type, + : fn(lhs : Self, rhs : Self) -> Output) + … + (== : fn(lhs : &Self, rhs : &Self) -> bool, != : fn(lhs : &Self, rhs : &Self) -> bool))
- Got     : Self : ((== : fn(lhs : &Self, rhs : &Self : ((Output : Type, + : …) + … + (== : …, != : …))) -> bool, != : fn(lhs : &Self, rhs : &Self) -> bool))
    --> std/prelude.yo:839:31
    |
839 |             Self.(<)(&other, &self) => self,
    |                               ^^^^
[kept] site=dgc code=E0605 owner=std/prelude.yo:837:10
```

and the same at `std/prelude.yo:849:31` (`min`). On develop before the change (`Integer` without `Ord(Self)`) the command prints nothing. A user trait declaring `where(Self <: (Eq(Self), Ord(Self)))` in its own module does not reproduce it; only the prelude's own application does.

## Update, 2026-12-26

In v0.2.94 every default of a trait was checked a second time, over a type parameter that the trait bounds, for each application of the trait (`issues/fixed/2026-12-23-a-trait-defaults-body-runs-the-types-own-member.md`). Since v0.2.95 only a default that can call a member on a value is, and `Ord`'s call none, so what that check met and swallowed in `cmp`, `max` and `min` (E0610, E0907) is no longer met.

The CLI case prints the two lines of this issue. The other `rhs` lines of its golden are not from `Ord`: fourteen come from the definition-time trials of the prelude's `Integer` members (`checked_mul` and its neighbours), where a `T : Integer` meets `Self`.

## Root cause

`Ord` is a trait function, `Ord(Rhs)`, whose trait has its own `Self` binder constrained by `Eq(Rhs)`. Its defaults `max` and `min` take `self : Self, other : Self` and call `Self.(<)(&other, &self)`, whose signature is `fn(lhs : &Self, rhs : &Rhs)`: the body is well-typed only when `Rhs` is `Self`, which is what the doc comment assumes ("For an `Ord(Self)` type: `other` is a `Self`").

In `Integer`'s `where(Self <: (…, Ord(Self), …))`, `Ord` is applied to `Integer`'s in-progress `Self` binder (the supertraits listed so far: the `Expected` line). The applied trait's `Self` is a second binder whose constraint is `Eq(Rhs)` with `Rhs` = the first binder (the `Got` line). The trial of `max` passes `&self` (the second binder) where `&Rhs` (the first) is expected, and two distinct type variables are different types, so the parameter check (`src/evaluator/calls/helper.yo`, the E0605 at `Type mismatch for parameter`) fails. With a concrete `Rhs` (`Ord(i32)`) the trial does not fail, so the two binders are the only mismatch. Moving `Ord(Self)` to the front of `Integer`'s list, or dropping the explicit `Eq(Self)`, gives the same two failures with a shorter `Expected`.

## Fix direction

When a trait applies a parametric trait to its own `Self` (`Ord(Self)`), the applied trait's `Self` and its `Rhs` argument are one type: the trial of the applied trait's defaults should bind the applied `Self` to the argument binder (or treat `Rhs` as `Self`), as the impl-site check already does since `issues/fixed/2026-11-26-a-supertrait-clause-applying-a-parametric-trait-to-self-is-unsatisfiable.md`.

## Test

`tests/cli-cases/check-generic-extern-called-with-a-callers-binder`: its golden records the two `rhs` lines while this is open (its `opts` says so). The fix re-records the golden without them.
