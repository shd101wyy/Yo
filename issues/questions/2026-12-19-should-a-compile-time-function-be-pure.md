# Should a compile-time function be pure?

**Kind:** design question — an open decision, not a defect.

**Status:** OPEN. Asked by the maintainer on 2026-12-19, in this form: if Yo built a theorem prover in its
compile-time context, "should we also make comptime in Yo purely functional without side effects?" The audit that
answers the first half ([`RATTLE_ADOPTION_CANDIDATES.md`](../../plans/backlog/RATTLE_ADOPTION_CANDIDATES.md) §13)
finds that no prover belongs in compile-time evaluation, so purity is not owed to one. The question stands on its
own ground, and one bug already rests on it:
`issues/fixed/2026-12-19-a-definition-that-calls-a-compile-time-function-takes-its-value-from-where-it-is-first-used.md`,
fixed on its own (option 3 below); the write case and the memo are what stays open.

## What depends on it

Three mechanisms assume that a compile-time function's result depends on its arguments alone.

- **Order-independent definitions.** A `::` definition is forced by its first use
  ([`LAZY_TOPLEVEL_BINDINGS.md`](../../plans/reference/LAZY_TOPLEVEL_BINDINGS.md)). If a function it calls reads
  state that statements change, its value depends on where that use stands. The bug above is this.
- **The call memo.** A compile-time call is cached "keyed by func_id + arg values"
  (`src/evaluator/calls/comptime-fn.yo:6`). A function that reads or writes anything else makes the cache wrong
  or the function's effect happen once.
- **Folding in the verifier.** A ground obligation is folded by compile-time evaluation with no solver query. A
  folded value that depends on evaluation order is a proof that depends on it.

Parallel and incremental compilation would assume the same.

## What compile-time code can do today

| Effect | Today |
| --- | --- |
| Assign a `mut ::` local of its own body | allowed |
| Loop, with a cap of 10,000 turns (`src/evaluator/exprs/while.yo:59`) | allowed |
| Read a module-level `mut ::` binding | allowed, and order-dependent (the bug) |
| Assign a module-level `mut ::` binding | allowed; the values involved become unknown, with no diagnostic |
| Read a file | `comptime_read_file` only, inside the package root, recorded as a build input |
| Print | `comptime_print` |
| Clock, random numbers, `extern` calls, `async`, an `Io` value | not available |
| Recurse without bound | allowed, and hangs (`issues/fixed/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md`) |

The manual lists "The function accesses mutable global state" among what CTFE cannot do
(`docs/en-US/CTFE.md:296`). The evaluator does not enforce it. A module-level `mut(x) ::` occurs nowhere in `std/`
or `src/`, and twice in `tests/` (`tests/comptime.test.yo:3660`, `tests/mut-bindings.test.yo:372`), both tests of
the feature.

## The options

1. **Purely functional comptime:** no `mut`, no assignment and no `while` in a body evaluated at compile time.
   It makes every compile-time function pure by construction. It also makes compile-time Yo a second dialect:
   every loop becomes recursion, `comptime_fn` can no longer promote an ordinary function that has a loop, and
   the formatter, the manual and every model writing Yo carry two styles. A local that no caller can observe is
   not a side effect, so the dialect buys nothing a caller could see.
2. **Pure functions with imperative bodies (recommended).** A function evaluated at compile time may assign only
   bindings its own body declares, and may read a module-level binding only if that binding is immutable. This is
   Zig's line, which `LAZY_TOPLEVEL_BINDINGS.md` already follows for statements.
3. **Leave it, and fix the bug alone** by extending rule 7 to reject a definition whose forcing reads a
   module-level `mut ::`. The write case and the memo stay as they are.

## Recommendation

Option 2, as two rules, in any release: it narrows what is accepted, so it lands as a breaking change
(`AGENTS.never-freeze`).

1. **A function evaluated at compile time assigns only what its own body declares, and reads a module-level
   binding only if it is immutable.** A violation is a compile error at the read or the write, under a new
   E-code. The simpler form of the same rule is to delete the module-level `mut(x) ::` binding: it has no use in
   the tree outside two tests of itself, and a compile-time value that changes between statements is what rule 7
   of `LAZY_TOPLEVEL_BINDINGS.md` exists to keep out of definitions. A module that wants a counter passes it as
   an argument.
2. **Compile-time evaluation has fuel:** E1106 on compile-time call depth, as the open recursion issue already
   decides.

`comptime_read_file` and `comptime_print` stay: the first is an input the build records, the second writes
nothing a program can read back. Local `mut ::` and `while` stay.

What it does not do: it does not make compile-time evaluation a proof checker. A compile-time call still
computes one instance, and a contract is still discharged by the solver
([`DEPENDENT_TYPES_POSITION.md`](../../plans/reference/DEPENDENT_TYPES_POSITION.md)).

Confidence 80%. What would change it: a use of module-level compile-time state that an argument cannot replace.
