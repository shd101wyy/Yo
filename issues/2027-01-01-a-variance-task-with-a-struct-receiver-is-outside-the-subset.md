# An `impl` member that states its trait's clause itself is never proved when the receiver is a struct or an enum

**Severity:** S3: no wrong program is accepted and nothing is said to be proved. A clause that holds, word for word the trait's, is
counted `unchecked`: two of the three `unchecked` clauses of std are this, both in `std/encoding/json.yo`.

Found 2027-01-01 by lane prover-rules, while it ran the rule of written specs over the modules that no Z3 test covers. Seen with `yo-b2a`
(a build of batch 2 of v0.2.99).

## Reproducer

```yo
HasAt :: trait(
  has_at : (fn(self : &Self, i : usize) -> bool),
  at : (fn(self : &Self, i : usize, requires(self.has_at(i))) -> usize)
);
A :: struct(n : usize);
impl(
  A,
  HasAt(
    has_at : (fn(self : &Self, i : usize) -> bool)(i < self.n),
    at : (fn(self : &Self, i : usize, requires(self.has_at(i), "A: no such place")) -> usize)(i)
  )
);
```

`yo check --report` says:

```text
variance: cannot run (nothing checks it at run time, and no command proves it in this release)
```

The Z3 walk, which only the `tests/internal/verifier*.test.yo` files reach, gives the task
`begin(assert(self.has_at(i) ==> self.has_at(i)), ())` the outcome `subset-error`:

```text
parameter outside the integer/bool/array subset
```

`std/encoding/json.yo` has the same shape twice: `Index(usize)` and `IndexMut(usize)` of `JsonValue` write the trait's
`requires(self.has_index(&idx))` again, to give it a message of their own. Both tasks are `subset-error`. (The run
did not print which construct. That it is this one follows from the code: the receiver is an enum.) No test runs Z3 on that module, so CI is green.

## Root cause

An `impl` member that writes a clause owes a proof that the trait's `requires` implies its own
(`register_impl_variance_task`, `src/evaluator/builtins/contracts.yo`). The task's parameters are the member's, the receiver
included. The walk of `src/verifier/vc.yo` refuses a body as soon as one parameter has a type without a sort (`_type_sort`), whether
the body needs its value or not. An ordinary function that is refused there is `runtime-checked`: its clauses run. A variance task has no
check to fall back to, so it is `subset-error` and `unchecked`.

## Fix direction

- YIR's generator asks the question, as it does for a body: the trait's clause and the member's, both walked with the member's
  parameters. A receiver of any type is a value there. This goes with the end of the walk in `vc.yo` (`plans/backlog/PROOF_KERNEL.md`, K4).
- Not sound as a short cut: "the two clauses have the same text". The trait's names are read in the trait's scope and the member's in the
  `impl`'s, so one text can name two constants, and a parameter may stand at another place under the same name.

Related: [a generic `impl` runs no variance task](2026-12-06-a-generic-impls-member-runs-no-variance-task.md).
