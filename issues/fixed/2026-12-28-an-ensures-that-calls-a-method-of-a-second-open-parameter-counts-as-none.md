# An `ensures` that calls a method of a second open parameter counts as none

**Severity:** S2 — `yo check` and `yo build` refuse a valid generic function with E0953.

**Status:** fixed. The clause is still checked at run time, before and after.

## Reproducer

In a package with a `spec-baseline.tsv`, `yo check` of

```yo
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : usize, v : T));
impl(
  generic(T : Type),
  W(T),
  size : (fn(self : &Self) -> usize)(self.n),
  add_all : (fn(self : &mut Self, s : &[T], ensures(self.size() == (old(self.size()) + s.len()))) -> unit)({
    self.n = (self.n + s.len());
  })
);
```

prints

```
error[E0953]: `W.add_all` has no written spec: it takes a `&mut` parameter, and no `ensures` clause states what the call leaves there
```

`s : &ArrayList(T)` and `s : &W(T)` fail in the same way; `s : &str` and `s : &[u8]`
pass.

v0.2.95 prints the same, so it is no regression of v0.2.96. E0953 applies only in a
package that has a `spec-baseline.tsv`: as a file outside one, `yo check` accepts the
program. A line with a reason in that file is a way round.

## Cause

`_soft_evaluated_for_verify` (`src/evaluator/calls/function-type.yo`) evaluates the
clauses of a generic function once at its definition, for the verifier and for the
rule of E0953. The function's body is evaluated there as a trial; its clauses were
not. An impl's binder is bound to an open type variable only in a trial
(`_abstract_bindings_ok`), so `s.len()` was no method, the evaluation failed, and the
clause was left out of the task.

`ArrayList.extend_from_slice` of std has the same clause and passed: the method cache
gave it an answer from a trial, since its key does not say in which state an answer
was found. With that cache off, `yo check ./std` refused it.

## Fix

The clauses are evaluated as a trial too. Tests: `append_all` in the CLI case
`written-specs-are-checked-without-a-solver`, a package with a `spec-baseline.tsv`.
`a-clause-that-names-no-method-specifies-nothing` keeps a clause refused that no
instance could check: one calls a method that no bound provides (E0634), the other a
method that the type does not have (E0953).
