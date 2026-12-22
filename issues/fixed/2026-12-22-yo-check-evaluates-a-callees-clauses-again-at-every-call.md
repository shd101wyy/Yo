# `yo check` evaluates a callee's clauses again at every call, over every binding of the caller

**Severity:** S2 (v0.2.91: `yo check ./src` of a real project takes ten times as long as with v0.2.90; no result
changes)

Fixed in v0.2.92.

## Symptom

User CPU of `yo check` on markdown-yo, cold cache:

| input                                         | v0.2.90 | v0.2.91         |
| --------------------------------------------- | ------- | --------------- |
| `./src`                                       | 215 s   | 2,325 s         |
| `./src`, no solver                            | 236 s   | 2,547 s         |
| `src/common/entities.yo` (6,216 `push` calls) | 53 s    | 374 s           |
| `src/data/emoji-data.yo` (11,379 calls)       | 81 s    | over 900 s, cut |

The solver is not the cause: the gap is the same without one.

## Cause

For a function that will be verified, the evaluator walks the body once it has typed it and, at every call of a
contracted function, evaluates a fresh copy of that function's clauses at the call's types
(`_prepare_callsite_contracts` → `_stash_callsite_contracts` → `_contract_instance`,
`src/evaluator/builtins/contracts.yo`). Until v0.2.90 only a file with the verify pragma paid for that. Since
DEFAULT_ON_VERIFICATION S6a every file a command proves does, and `yo check <dir>` proves every file of it.

Two factors multiplied:

- **One instance per call.** `buf.*.push(u8(1))` written 6,216 times evaluated `push`'s two `ensures` 6,216 times.
- **Each instance walked the caller's bindings.** The clauses were evaluated in the caller's environment. `push`'s
  element clause holds a `cond`, the join after a `cond` visits every binding in scope
  (`merge_and_check_envs`), and each `_ := buf.*.push(...)` adds a binding. So the cost of a body was
  quadratic in its calls. Each operator probe in a clause visited every binding too
  (`2026-12-22-an-operator-probe-saves-the-move-state-of-every-binding-in-scope.md`).

A CPU profile of `entities.yo` (3,933 samples; v0.2.91 with the operator probe already fixed): 83.8% inside
`_contract_instance`, of which 59.3 points are the join. What is left, about 32 s, is what v0.2.90 took for the
whole file.

## Fix

User CPU, no solver, cold cache. markdown-yo's `./src`, both at the same time: v0.2.90 249 s, fixed 149 s. `entities.yo`,
back to back: v0.2.90 76 s, v0.2.91 785 s, fixed 40 s. (The machine was busy, and one command's user CPU varied by up to
2x between runs, as the table above shows for the same file.)

A body walk evaluates one instance for each distinct one and gives it to every call that needs it. (The second factor
went with
`2026-12-22-a-contract-clause-naming-an-imported-constant-is-resolved-in-the-callers-scope.md`: a clause is
evaluated in the scope that declares it, which does not grow with the caller.)

Nothing is proved or checked less: each call still has its clauses, and the verifier still discharges each call's
`requires` and assumes its `ensures` with that call's own argument terms.

### Why the key is complete

Two calls may share an instance only if nothing the instance depends on differs. Taking one instance for another
could prove a false claim, so the dependence is made visible in the types instead of being argued about:
`_contract_instance` is not given the call. It gets a `ClauseSite`, and `_clause_instance_key` renders every field
of it:

| the instance depends on                          | in the key as                                                       |
| ------------------------------------------------ | ------------------------------------------------------------------- |
| the clauses, parameter names, slots, label       | the callee's function id (a specialization has its own)             |
| a value binder (`N` in `Array(u8, N)`)           | the function id, and the id of its captures (`env_key`)             |
| the scope the clauses are read in                | the function id for a trait's clauses, else `env_key`               |
| `Self` (`Boxed(u8).width()`)                     | the type of `self` or of the static receiver                        |
| each argument's type, the receiver's included    | its structural key                                                  |
| a type passed for a `comptime(T) : Type`         | its structural key                                                  |
| the type of the call                             | its structural key                                                  |

- **Origins** are in the structural key: it is `type_intern_key`, by which the type table decides that two types are
  one node, and not `type_key`, which ignores them.
- **A compile-time value argument** is not in the key because it is not in the instance: `n` in
  `requires(i < n)` is bound as an unknown, and the verifier substitutes the call's own term.
- **The call's position** only marks where the names are declared, for an error. A clause that fails is an error at
  once and is never shared.
- **Impls, bounds in force and module bindings** can change what a clause means without changing any type. Within one
  walk they cannot change, because a walk evaluates clauses and nothing else. So the map lives for one walk and is not
  a global memo.
- **A callee whose captures have no id** gets no key, and its instances are not shared.

The verifier reads instances without writing to them and keeps no state by their node ids, and they are never
emitted, so several calls may hold the same nodes.

## Tests

- `tests/internal/verifier-generics.test.yo` counts the instances of two bodies that call `push` 2 and 24 times. The
  count does not depend on the machine. One instance per call would make it at least 26.
- `tests/spec/fixtures/valid/clause-instances.yo` calls one callee twice, the calls differing in one thing (argument
  type, static receiver, array length, explicit binder), and claims what the second call's clause says.
  `negative/clause-instances-false.yo` claims what the first call's says and must refute. They pass without sharing
  too: they guard the key. In these rows the callee is specialized, so its function id or its captures already tell
  the two calls apart; the types in the key are there because the instance reads them, and no row fails for the
  want of them alone.
