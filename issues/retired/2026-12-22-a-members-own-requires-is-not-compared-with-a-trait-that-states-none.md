# The variance task does not see a member's `requires` when its trait states none

**Severity:** S2: an implementation that demands more than its trait is accepted. A caller through the bound keeps every promise the trait asks for and meets a failing assert.

**Retired (2026-12-31):** no command proves a variance task now: with yo-b1c (961fe83f18) `yo check --report` lists it as "cannot run".

Found 2026-12-22 by lane v93-inherited-yields, with a tree compiler at `2b66e1e3ec`.

## Reproducer

```yo
T :: trait(m : (fn(self : &Self, d : i32, ensures(r >= d)) -> (r : i32)));
impl(i32, T(m : (fn(self : &Self, d : i32, requires(d > i32(0)), ensures(r >= d)) -> (r : i32))(d)));
```

```text
$ yo verify tmp/fixme.yo
  ok       fn@tmp/fixme.yo:1 [verify+] — 1 obligation(s) proved
  ok       impl-variance@tmp/fixme.yo:1:m [verify+] — 1 obligation(s) proved
```

One obligation is the `ensures`. With `requires(d > i32(-5))` in the trait the task owes the `requires` too, and the
same member is `refuted` with `d = 0`.

## Root cause

`register_impl_variance_task` (`src/evaluator/builtins/contracts.yo`) pushes the obligations `trait.requires ==>
impl.requires` inside `if(ev_t_reqs.len() > usize(0), …)`. No trait `requires` is the conjunction `true`, for which
the member's `requires` has to hold on its own.

## Fix direction

With no trait clause, owe each of the member's clauses unconditionally. Expect refutations in code that uses the gap;
`std` and `src` need a run of the FV job with it. After the proof kernel's K0 (`plans/backlog/PROOF_KERNEL.md`) nothing
at run time checks variance, so the rule could also be decided without a solver: a member may not state a `requires`
when its trait states none.
