# An explicit-dispatch call in an inherited trait clause emits C that does not compile

**Severity:** S2: `yo check` accepts the program and the C compiler refuses what `yo compile` emits.

Found 2026-12-24 beside
`issues/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md`, whose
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

Not located. *Read from the C:* the `(Self <: Trait).m(self, …)` form inside a clause that an impl inherits is emitted
as a call through a table of the bound, as in a generic body, after `Self` is already concrete.

## Fix direction

Resolve the bound at the impl's `Self` when the clause is instantiated for the impl, so the call is the direct one.
The test is the reproducer, compiled and run.
