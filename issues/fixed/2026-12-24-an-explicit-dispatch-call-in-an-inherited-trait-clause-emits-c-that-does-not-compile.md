# An explicit-dispatch call in an inherited trait clause emits C that does not compile

**Severity:** S2: `yo check` accepts the program and the C compiler refuses what `yo compile` emits.

Found 2026-12-24 beside
`issues/fixed/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md`, whose
documented way around is this spelling.

## Reproducer

`issues/repros/2026-12-24-an-explicit-dispatch-call-in-an-inherited-trait-clause-emits-c-that-does-not-compile.yo`:
the same trait, with the clause written `requires((Self <: Ix(Idx)).ok(self, &idx))`.

```text
$ yo check <the reproducer>      # passes
$ yo compile <the reproducer>
rb.c:2143:80: error: use of undeclared identifier '__yo_t_5426824529225484685'
rb.c:2143:125: error: operand of type '__yo_t_11026490010093268643' (aka 'struct …') where arithmetic or pointer type is required
```

The emitted check is `((bool (*)(void*, T))__yo_t_….__yo_v_ok)((void*)((*__yo_v_self)), …)`: the trait instance is
printed as a value with a member, and `self` is read through.

## Root cause

The lookup of `(Self <: Ix(Idx)).ok` read `Self`'s registered members of `Ix(Idx)`. While the impl was being
evaluated its default `ok` was not one of them, so the lookup answered with the trait's declaration, which has no
function, and the emitter printed the trait type as a value with a member.

## Fix

The lookup asks the impl in flight for the member, which evaluates the default there (with
[the sibling issue](2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md)).

Test: `tests/trait-instance-member.test.yo`, "a clause that names the instance".
