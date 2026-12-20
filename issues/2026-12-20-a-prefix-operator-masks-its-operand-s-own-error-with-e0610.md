# A prefix operator whose operand fails reports the operator as unmatched (E0610), not the operand's error

**Severity:** S3 — a misleading diagnostic: `!f(...)` where the operand's call has an error of its own (a wrong argument count, or a call a specification may not make) is reported as "No matching call found with arguments: !(…)", which sends the reader to the operator and to its `Not` impl; the same operand alone, or under a binary operator, reports its own error.

- Filed: 2026-12-20 (the coordinator, while giving the functions of the [`VERDICTS-123`](../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md) implementation their written specs — [`DEFAULT_ON_VERIFICATION`](../plans/backlog/DEFAULT_ON_VERIFICATION.md) §2.4: a clause may not call a function that has a contract).
- Status: open.

## Reproducer

Ordinary code: `one` takes one argument.

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

one :: (fn(x : i32) -> bool)(x >= i32(0));
main :: (fn() -> unit)({
  println((!one(i32(1), i32(2))).to_string());
});
export(main);
```

```text
$ yo check tmp/fixme.yo --std-path ./std
error[E0610]: No matching call found with arguments:
!(one(i32(1), i32(2)))
   --> tmp/fixme.yo:7:35
   |
 7 | main :: (fn() -> unit)({ println((!one(i32(1), i32(2))).to_string()); });
   |                                   ^
```

The operand's own error, which the two forms beside it do report:

| The expression | Reported |
| --- | --- |
| `one(i32(1), i32(2))` | `error[E0603]: Argument count mismatch: expected 1, got 2` |
| `(one(i32(1), i32(2)) == false)` | `error[E0603]`, at the call |
| `(!one(i32(1), i32(2)))` | `error[E0610]`, at the `!` |

The same under a contract clause. `ctr` has a contract, so a specification cannot call it (E0928):

```yo
ctr :: (fn(x : i32, ensures(r == (x >= i32(0)))) -> (r : bool))(x >= i32(0));
q2 :: (fn(x : i32, ensures(!ctr(x) || (r == x))) -> (r : i32))(x);
```

| The clause's operand | Reported |
| --- | --- |
| `(ctr(x) == false) \|\| (r == x)` | `error[E0928]: 'ctr' has a contract, … a specification cannot call it` |
| `ctr(x) && (r == x)` | `error[E0928]` |
| `(ctr(x) \|\| (r == x)) && (r == x)` | `error[E0928]` |
| `(!ctr(x)) \|\| (r == x)` | `error[E0610]: No matching call found with arguments: !(ctr(x))` |
| `(!ctr(i32(1)))` in `main`, no clause | checks: `ok` |

Measured 2026-12-20 with a stage 1 built from the `feat/loop-clauses-in-the-head` branch at `0934fb473b` (`yo 0.2.90`); the operator path it goes through is develop's.

## Root cause

Traced by reading the code path, not by instrumenting it.

A prefix operator is a call of an operator module: `!(operand)` has the prelude's `Not` candidates. `src/evaluator/calls/function.yo` trials them with `_trial_call_overload_candidates(…, &mut trial_errs)`; the operand is evaluated inside a trial, so when the operand's own call fails, every candidate fails and the operand's error is one entry of `trial_errs`. With no success, the path throws "No matching call found" (E0610) — unless `_moved_operand_trial_error(&trial_errs, ctx)` finds that the operand was a use of a moved value, the one class of operand error it re-raises in place (E0901, `-b` after `take(b)`). Any other operand error, here E0603 and E0928 (`check_spec_context_call`, `src/evaluator/builtins/contracts.yo`, thrown where a call reaches its callee), is dropped.

A binary operator evaluates its operands before its candidates are trialed, so the operand's error propagates: that is the whole difference between `(!one(1, 2))` and `(one(1, 2) == false)`.

## Fix shape

When every candidate failed and the trials hold one operand error that is not about matching a candidate, raise that error instead of E0610 — the rule `_moved_operand_trial_error` already applies to E0901, widened to the operand's own evaluator errors. A regression test belongs with it: `!one(i32(1), i32(2))` reports E0603 at the call, and `!ctr(x)` in a clause reports E0928.

## Related

Two open docs hold the same root cause with other operand errors; one dispatcher fix closes all three, and the older one's severity (S2) is the defect's:

- `issues/2026-12-19-an-ordered-global-read-under-a-unary-not-is-e0610-not-e0906.md` — the operand error is an `E0906` forward reference through a lazily forced callee.
- `issues/2026-11-03-an-error-in-a-lazily-forced-callee-under-a-unary-not-is-reported-as-e0610-at-the-caller.md` — an `E0914` two calls down.

This doc adds what neither shows: the operand's error needs no lazy forcing (a plain `E0603` at the operand's own call, an `E0928` where a clause calls a contracted function), so the selector must tell "the argument expression failed to evaluate" from "the argument does not fit this candidate" in general, not by a list of forced-definition codes.
