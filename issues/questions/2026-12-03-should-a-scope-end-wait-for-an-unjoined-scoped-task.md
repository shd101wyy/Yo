# Should a scope end wait for an un-joined scoped task?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-03
from the AFA-4c ruling (Fable 5.2, 2026-12-03, Q-D), which deferred it
(`plans/backlog/ALLOCATION_FREE_ASYNC.md` §2, `io.spawn_scoped`).

## The question

A scoped child (`io.spawn_scoped(f)`) may borrow its parent's frame, so
the child must be terminal before control leaves the block that started
it. AFA-4c enforces that with a static rule. A `ScopedJoinHandle` is
consumed on every path out of its block, other than an abort. The usual
form is `io.await(h.join(io))`, after `h.abort()` when the work is
unwanted. A path that would drop a live handle is an error at that exit
(the ruling's D3).

The alternative is Swift's `async let`. At a scope exit that still holds
a live handle, the compiler would abort the child and await its
retirement, so the frame suspends at a `}`, a `return`, a `break` or a
`try`.

## What the ruling found

- **Yo spells every suspension.** Today a task suspends only in an
  `io.await`. An implicit await at scope exits would be the one exception.
- **It is not complete on its own.** A handle can reach a drop where
  nothing can suspend: a sync generic combinator that drops its operand, or
  a cold future dropped un-awaited. Those sites need the static rule's
  diagnostic anyway.
- **The static rule is forward-compatible.** Every program it accepts joins
  on every path, so a waiting scope end would insert nothing into it.
  Adopting the static rule now does not rule out the waiting scope end
  later. Going the other way, from waiting scope ends back to the static
  rule, would reject programs that compile today.
- **Cost.** The waiting scope end adds a suspension that no `io.await` node
  carries. The await analysis, the cross-await liveness that places locals
  in the frame, and the `*_with_await` emitters would all have to learn it
  at every exit edge. A missed case there reads a local from a dead C
  frame.

## When to decide

Not before AFA-6 rewrites `select`, `timeout` and `both` on scoped
children. That rewrite shows how often the abort-and-join pair is written
in practice.

## What AFA-6 found

AFA-6 put std on scoped children. It has three `io.spawn_scoped` sites: `select`'s two operands, and `timeout`'s operand and deadline. `std/http/client`'s deadline is now a call to `timeout`.

- **Joins.** Every handle is joined once, at the end of its combinator: two `io.await(h.join(io))` lines in `select` and two in `timeout`.
- **Aborts before a join.** Three are written. In `select`, the loser is aborted under a condition, once per operand. In `timeout`, the deadline is aborted every time and the operand only when the deadline fired.
- **Early exits.** No site exits early with a live handle, so D3 never fired while the code was written.
- **Nested blocks.** A handle bound in a nested block did not compile until this cycle. It was an internal error, fixed in `issues/fixed/2026-12-05-a-scoped-handle-bound-in-a-nested-block-is-an-internal-compiler-error.md`. So std's code has seen only handles bound at the top of a body.

## Recommendation

No. Keep the static rule (D3). If the waiting scope end is ever adopted,
adopt it only in `io.async` frames, and only at the exits D3 reports
today. There it is a strict relaxation, and no accepted program changes
meaning.
