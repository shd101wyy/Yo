# Does `Future(T, E)` keep an effect row once every row is `Io`?

**Kind:** design question — an open decision, not a defect. Filed 2026-11-28 with the adoption of VERDICTS-96, as E-6 of [`plans/reference/ERRORS_AS_VALUES.md`](../../plans/reference/ERRORS_AS_VALUES.md). To be answered by v0.2.84, before AFA-5 declares `BoxFuture(T, E)`.

## The question

A future's type carries an effect row: `Future(T, E)` with `E : Type.Struct`, and `io.await(f, e)` / `io.spawn(f, e)` inject the bundle `e` into the frame (`plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md` §2, "The effect row `E : Type.Struct` is unchanged"). The row exists so that a handler, which is bound to its install frame, can reach a task without being stored in the future.

After E-3 (v0.2.84) std has no `exn` parameter and `IoExn` is deleted, so every std row is `Io`. After E-5 (v0.2.86) no handler type exists. Should `Future(T, E)` keep its second parameter, or become `Future(T)` with `io` passed as an ordinary value?

## What depends on it

- **Bucket B of VERDICTS-94 §3**: about 2,100 lines (`Future(T, E)` parsing and compatibility, `io.async` binder pre-binding, the bundle layout check, injection at await and spawn, the effect setters in state machines). It is deletable only if the row goes.
- **ALLOCATION_FREE_ASYNC.** AFA-3 stores the bundle in each embedded frame (`Io bundle;` in §3's C sketch), and AFA-5 declares `BoxFuture(T, E)` in the prelude, so the answer fixes BoxFuture's arity.
- **Two open bundle issues**: `issues/retired/2026-10-20-an-effect-binder-bound-only-through-a-future-parameter-resolves-to-io.md` and `issues/retired/an-io-await-with-the-wrong-effect-bundle-passes-check.md`. Both disappear with the row.
- **User capabilities.** A user record of closures (a logger, a clock) can ride in the row today. Without the row it is a capture of the `io.async` body or an ordinary parameter.

## Options

1. **Drop the row.** `Future(T)`, `BoxFuture(T)`; `io.await(f)` and `io.spawn(f)` take no bundle, and the task's `io` is the awaiter's `Io`, passed at start as today's injection does for the `Io` field.
2. **Keep the row, fixed to `Io`.** The surface stays and every instance is `Future(T, Io)`. It keeps the code of bucket B for no second instance.
3. **Keep a general row** for user capability records. It keeps bucket B and the two issues, for a use the tree does not have.

## Recommendation

Option 1, at about 70% (VERDICTS-96 §6, E-6). The row's reason was the frame-bound handler, and E-5 deletes it. `Io` is an interface value (IO-1b), so it can be passed like any other value. Decide it with the AFA lane before AFA-5, so that `BoxFuture` is declared once with its final arity, and schedule the deletion of bucket B after E-5.

## Decision

Decided 2026-12-02 by the coordinator's design advisor: **option 1, drop the effect row of `Future`.**

**Why.** The row only exists to carry a frame-bound handler to a task. E-5 deletes handlers, `Io` is a `Copy` value, and no second use justifies about 2,100 lines and two open defects. A user capability becomes a capture or a parameter.

### Final surface (v0.2.86)

- `Future(T)` and `Future(T, p)`; `BoxFuture(T)` and `BoxFuture(T, p)`.
- `io.await(f)` and `io.spawn(f)`, plus AFA-4's `alloc`. The receiver is the `Io` the task runs under.
- `io.async((io : Io) => …)` keeps one binder, fixed to `Io`. The body's `io` is the starter's, not a capture, so a cold future stays `Send`.

### Frames

- An embedded AFA-3 frame still stores the `Io`: `Io bundle;` becomes `Io io;`. One typed assignment from the await's receiver writes it when the child starts.
- It is not passed at resume. The receiver can be a decorated `Io` that differs from the parent's, so the frame needs a slot anyway.
- AFA-3 embeds only bodies whose row is exactly `Io`. Any other row takes the cell fallback until AFA-7 (this widens amendment 4 of `plans/reference/ERRORS_AS_VALUES.md`).
- `set_effect` and `bundle_size` are removed in E-6c.
- Whether an erased `BoxFuture` start keeps a per-type `io_offset` is AFA-4's choice.

### Schedule

| PR | Release | Seed | Content |
| --- | --- | --- | --- |
| E-6a | v0.2.84, AFA lane, with AFA-4 | A | Both spellings accepted. `Future(T)` means row `Io`; E0605 "Name the bundle" fires only for other rows; a raw `IoFuture` still fits any row. `io.await(f)` and `io.spawn(f)` inject the receiver. The `BoxFuture` builtins take one type parameter. `yo fix` rewrites `Future(X, Io)` → `Future(X)` and `a.await(f, b)` → `b.await(f)`. The `fix-names-a-futures-io-bundle` migration and its cli-case are deleted. |
| E-6b | v0.2.85, with AFA-5/6 | B | The tool migrates std, src, tests, docs (both languages) and the pack. The prelude declares `BoxFuture(T)`. Capability-row tests become captures. |
| E-6c | v0.2.86, last PR, after E-5 and AFA-7 | C | Bucket B is deleted; the row leaves the future type and the prelude signatures. |

- E-3 writes `Future(Result(T, E), Io)` and `try(io.await(f, io))` as planned: its seed, v0.2.83, rejects the one-argument forms, and E-3 takes no new dependency. The only v0.2.84 work is E-6a.
- If E-6a misses v0.2.84, E-6b and E-6c each slip one release. AFA-5 declares `BoxFuture(T)` regardless.
- If AFA-7 slips, E-6c lands anyway and leaves the cell path as a fixed `Io` store.

### Bundle issues

Both stay open and unfixed. Their "Not fixed" line names E-6c (v0.2.86) and this doc's path. E-6c moves both to `issues/retired/`.

### Diagnostics after E-6c

No new code and no migration help:

- `Future(T, E)` gets the existing origin message, moved to the second argument: "The second argument of `Future(T, p)` is an origin … not a type."
- `io.await(f, e)` gets the ordinary argument-count error.
