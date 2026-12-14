# `yo check tests/move-only.test.yo` fails E0401 at a demand-evaluated impl that names a later-registered module-level runtime binding

**Severity:** S3

Found by the USER_DEFINED_IO_EXECUTORS JH-B sweep (2026-12-13): `yo fix` refuses
the file because it does not evaluate, and `yo check` on the single file fails
the same way. The file is byte-identical to develop (`cf636d473`) and both the
v0.2.87 seed and a v0.2.88-content build fail identically, so nothing in the
sweep caused it; CI never checks an individual test file, which is why it went
unnoticed.

## Reproducer

```bash
yo check tests/move-only.test.yo --std-path ./std
```

The shape (a module-level RUNTIME binding used by an impl body that is
demand-evaluated at an earlier use site):

```yo ignore
impl(_MoFd, _mo_note : (fn(self : &Self) -> i32)({
  g_mo_seen.with_mut(xs => xs.push(self.n));   // E0401 here
  self.n
}));
(g_mo_seen : RefCell(ArrayList(i32))) = RefCell(ArrayList(i32)).new(ArrayList(i32).new());
// … the first call of `x._mo_note()` sits in a test body further down,
// but the demand evaluation runs before the binding is registered.
```

(In the real file the binding is the line BEFORE the impl; the use that forces
the impl's evaluation is further down, inside `test("a method call on a
move-only element borrows it: no copy is disposed", …)` at line 1064.)

## Verbatim error

```text
error[E0401]: Variable "g_mo_seen" not found.
     --> tests/move-only.test.yo:1060:5
     |
1060 |     g_mo_seen.with_mut(xs => xs.push(n));
     |     ^^^^^^^^^
help: did you mean "g_mo_sum"?
help: run `yo explain E0401` for more information
  note: `impl(_MoFd, …)` (line 1056) was evaluated here because a method or
  trait of `_MoFd` is used before that impl in the source
yo: error: check: 1 file(s) failed evaluator coverage
```

## Root cause

`impl` registration is order-independent (LAZY_TOPLEVEL_BINDINGS), so an impl
body can be demand-evaluated at the first use of one of its methods, wherever
that use sits. A module-level runtime binding (`(g : T) = v`, line 1055) is
registered only when the evaluator walks past it, and the demand evaluation of
the impl at line 1056 ran against an environment in which the binding did not
exist yet (the note's own text says the impl "was evaluated here because a
method or trait of `_MoFd` is used before that impl in the source" — the use
that forces it precedes the binding's registration). `yo test` on the file has
the same evaluator in front of it, so the language suite should be checked for
the same failure; if the suite passes, what differs is which bodies the two
commands evaluate eagerly, which is itself part of the bug.

A `::` constant in that position would be order-independent by design; the
surprise is limited to a runtime module-level binding referenced from an impl
body.

## Recommendation

Not fixed by the JH-B lane (pre-existing, outside its scope). The evaluator
should register module-level runtime binding NAMES (uninitialized) before the
demand evaluation of any impl body, or defer an impl-body evaluation that
names a not-yet-registered module-level binding to the walk's next pass.
Whoever fixes it adds the failing file to a gate (a single-file `yo check` of
`tests/move-only.test.yo`) so the per-file check path stays covered.
